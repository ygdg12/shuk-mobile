import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_error.dart';
import '../auth/session.dart';
import 'preferences_repository.dart';

final preferencesProvider =
    StateNotifierProvider<PreferencesController, PreferencesState>((ref) {
      late final PreferencesController controller;
      controller = PreferencesController(
        ref.watch(preferencesRepositoryProvider),
        () => ref.read(sessionProvider),
      );
      // Signing in has to trigger a fetch and signing out has to clear the
      // cached interests, otherwise one member's topics could greet another.
      ref.listen<SessionState>(sessionProvider, (_, _) => controller.sync());
      controller.sync();
      return controller;
    });

class PreferencesState {
  const PreferencesState({
    this.catalog = const [],
    this.selected = const [],
    this.minSelections = defaultMinSelections,
    this.onboardingCompleted = false,
    this.loading = false,
    this.loaded = false,
    this.saving = false,
    this.error,
  });

  final List<InterestTopic> catalog;
  final List<String> selected;
  final int minSelections;

  /// True once the member has been through interest onboarding. The picker
  /// refuses back-navigation until this is set; nothing else gates the app
  /// on it, so sign-in never forces the screen.
  final bool onboardingCompleted;

  final bool loading;
  final bool loaded;
  final bool saving;
  final String? error;

  bool get hasEnough => selected.length >= minSelections;

  int get remaining => (minSelections - selected.length).clamp(0, minSelections);

  bool isSelected(String slug) => selected.contains(slug);

  /// Label for a stored slug, falling back to the slug when the catalog does
  /// not carry it (for example a topic added server-side after this cached).
  String labelFor(String slug) {
    for (final topic in catalog) {
      if (topic.slug == slug) return topic.label;
    }
    return slug;
  }

  PreferencesState copyWith({
    List<InterestTopic>? catalog,
    List<String>? selected,
    int? minSelections,
    bool? onboardingCompleted,
    bool? loading,
    bool? loaded,
    bool? saving,
    String? error,
    bool clearError = false,
  }) {
    return PreferencesState(
      catalog: catalog ?? this.catalog,
      selected: selected ?? this.selected,
      minSelections: minSelections ?? this.minSelections,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      loading: loading ?? this.loading,
      loaded: loaded ?? this.loaded,
      saving: saving ?? this.saving,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class PreferencesController extends StateNotifier<PreferencesState> {
  PreferencesController(this._repo, this._readSession)
    : super(const PreferencesState());

  final PreferencesRepository _repo;
  final SessionState Function() _readSession;

  SessionKind _lastKind = SessionKind.visitor;
  Future<void>? _inFlight;

  /// Bumped whenever the account behind a request may have changed. A load that
  /// finishes against a stale generation is dropped, so one member's topics can
  /// never land in another member's session.
  int _generation = 0;

  /// Loads the interest catalog and the current session's saved topics if they
  /// are not already here.
  ///
  /// The catalog is a public endpoint, so it is fetched for
  /// every session; only `/preferences/me` is skipped without an account.
  /// Always hands back the same future while a load is running, so the session
  /// listener that fires this repeatedly cannot fan out into a burst of
  /// duplicate requests.
  Future<void> ensureLoaded() {
    if (state.loaded && state.catalog.isNotEmpty) return Future<void>.value();
    return _inFlight ??= _load();
  }

  /// Called whenever the session changes, and once at start-up.
  void sync() {
    final session = _readSession();
    if (session.isRegistered) {
      // Already registered earlier and loaded: nothing new to fetch. Without the
      // `_inFlight` check this re-fires on every session notification the app
      // emits, which the router redirect then multiplies. A load that came back
      // with an error is not "loaded", so the next notification retries it.
      final settled = state.loaded && state.error == null && state.catalog.isNotEmpty;
      if (_lastKind == SessionKind.registered && (settled || _inFlight != null)) {
        return;
      }
      _lastKind = SessionKind.registered;
      ensureLoaded();
      return;
    }
    if (_lastKind == session.kind && _inFlight == null) return;
    _lastKind = session.kind;
    _inFlight = null;
    // Invalidates anything still in flight for the account that just left.
    _generation++;
    if (state.loaded || state.catalog.isNotEmpty) {
      state = const PreferencesState();
    }
  }

  Future<void> reload() {
    _generation++;
    return _inFlight = _load();
  }

  void toggle(String slug) {
    if (slug.isEmpty || state.saving) return;
    final next = [...state.selected];
    if (!next.remove(slug)) next.add(slug);
    state = state.copyWith(selected: next, clearError: true);
  }

  /// Persists the current selection. Returns false and leaves [state.error] set
  /// when the save fails, so the screen can stay put and explain itself.
  Future<bool> save() async {
    if (state.saving) return false;
    if (!state.hasEnough) {
      state = state.copyWith(
        error: 'Pick at least ${state.minSelections} topics',
      );
      return false;
    }
    state = state.copyWith(saving: true, clearError: true);
    try {
      final saved = await _repo.save(state.selected);
      state = state.copyWith(
        selected: saved.topics,
        onboardingCompleted: saved.onboardingCompleted,
        saving: false,
        loaded: true,
        clearError: true,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        saving: false,
        error: describeError(e, fallback: 'Could not save your interests'),
      );
      return false;
    }
  }

  Future<void> _load() async {
    final generation = ++_generation;
    state = state.copyWith(loading: true, clearError: true);
    try {
      // The catalog is public and the entire picker is built from it, so it is
      // the one request that decides whether this screen can render at all.
      final catalog = await _repo.catalog();
      if (!mounted || generation != _generation) return;

      // `/preferences/me` needs a bearer token. A member who just signed up can
      // land here before their token is attached to the request, and one 401
      // from here used to fail the whole load and replace the topic grid with an
      // error page. A missing saved-selection is recoverable — it just means
      // "pick some" — so it must never blank the catalog out.
      Object? savedError;
      UserPreferences? saved;
      if (_readSession().isRegistered) {
        try {
          saved = await _repo.me();
        } catch (e) {
          savedError = e;
        }
      }
      if (!mounted || generation != _generation) return;

      state = state.copyWith(
        catalog: catalog.topics,
        minSelections: catalog.minSelections,
        selected: saved?.topics ?? state.selected,
        onboardingCompleted:
            saved?.onboardingCompleted ?? state.onboardingCompleted,
        loading: false,
        loaded: true,
        clearError: savedError == null,
        error: savedError == null
            ? null
            : describeError(
                savedError,
                fallback: 'Could not load your saved interests',
              ),
      );
    } catch (e) {
      if (!mounted || generation != _generation) return;
      state = state.copyWith(
        loading: false,
        loaded: true,
        error: describeError(e, fallback: 'Could not load your interests'),
      );
    } finally {
      // Never leave a settled future behind: `ensureLoaded` short-circuits on it,
      // so a stale entry would silently freeze every later load.
      if (generation == _generation) _inFlight = null;
    }
  }
}
