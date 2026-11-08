import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/token_store.dart';
import 'auth_repository.dart';

/// Who is using the app right now.
///
/// A visitor and a guest can both read public content, but a guest has made a
/// deliberate choice to stay anonymous for this install, which is worth
/// remembering across restarts so the UI can greet them by name.
enum SessionKind { visitor, guest, registered }

class SessionState {
  const SessionState({required this.kind, this.username, this.avatarUrl});

  const SessionState.visitor() : this(kind: SessionKind.visitor);

  final SessionKind kind;

  /// Only set for [SessionKind.registered].
  final String? username;

  /// The signed-in member's profile picture. Kept on the session so a freshly
  /// updated avatar can appear on every screen at once, without each one
  /// re-fetching the profile.
  final String? avatarUrl;

  bool get isRegistered => kind == SessionKind.registered;

  bool get isGuest => kind == SessionKind.guest;

  /// Everything that writes — posting, commenting, voting, joining, following
  /// and any personalised surface. Guests and visitors are read-only.
  bool get canParticipate => isRegistered;

  /// Label shown in the UI. Guests browse under a fixed identity.
  String get displayName =>
      isGuest ? 'guest' : (username?.trim().isNotEmpty == true ? username! : 'you');
}

final sessionProvider =
    StateNotifierProvider<SessionController, SessionState>((ref) {
      return SessionController(ref.watch(authRepositoryProvider));
    });

/// The signed-in member's id, decoded from the access token.
///
/// [SessionState] only carries a username, but chat messages are stamped with
/// the sender's UUID, so "is this mine?" needs the id. Re-resolves whenever
/// the session kind changes so a fresh sign-in cannot inherit the previous
/// member's id.
final currentUserIdProvider = FutureProvider<String?>((ref) {
  final session = ref.watch(sessionProvider);
  if (!session.isRegistered) return Future<String?>.value(null);
  return TokenStore.currentUserId();
});

class SessionController extends StateNotifier<SessionState> {
  SessionController(this._auth) : super(const SessionState.visitor()) {
    // Kick off the restore immediately; [restored] lets callers await it.
    _restored = _restore();
    // When the tokens are rejected for good the API layer wipes them; the
    // session has to hear about it or every authorised call keeps 401ing.
    _expired = TokenStore.sessionExpired.listen((_) {
      if (mounted && state.isRegistered) {
        state = const SessionState.visitor();
      }
    });
  }

  final AuthRepository _auth;
  late final Future<void> _restored;
  late final StreamSubscription<void> _expired;

  /// Completes once the persisted session state has been read back. Safe to
  /// await repeatedly.
  Future<void> get restored => _restored;

  @override
  void dispose() {
    _expired.cancel();
    super.dispose();
  }

  Future<void> _restore() async {
    final snapshot = await _auth.restoreSession();
    if (!mounted) return;
    state = snapshot;
  }

  /// Anonymous browse mode: no account, no tokens, nothing persisted beyond the
  /// guest flag itself.
  Future<void> continueAsGuest() async {
    await _auth.startGuestSession();
    if (!mounted) return;
    state = const SessionState(kind: SessionKind.guest);
  }

  /// Called after a successful login or signup.
  Future<void> adoptRegistered(String username) async {
    await _auth.persistUsername(username);
    if (!mounted) return;
    state = SessionState(kind: SessionKind.registered, username: username);
  }

  /// Records the signed-in member's avatar so every self-referencing avatar can
  /// pick it up at once, without each screen re-fetching the profile.
  void setAvatarUrl(String? url) {
    if (!state.isRegistered || state.avatarUrl == url) return;
    state = SessionState(
      kind: state.kind,
      username: state.username,
      avatarUrl: url,
    );
  }

  Future<void> signOut() async {
    await _auth.logout();
    if (!mounted) return;
    state = const SessionState.visitor();
  }
}