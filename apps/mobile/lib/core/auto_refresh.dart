import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const kSilentRefreshInterval = Duration(seconds: 1);

/// Deep structural equality for decoded JSON maps, lists, and primitives so
/// background refreshes can skip UI rebuilds when server data has not changed.
bool jsonDataEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null) return a == b;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key)) return false;
      if (!jsonDataEquals(entry.value, b[entry.key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!jsonDataEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

/// Refreshes the newest page of a list while keeping any older items the user
/// already paged into below the boundary intact when [preserveTail] is true.
List<Map<String, dynamic>> mergeNewestPage(
  List<Map<String, dynamic>> existing,
  List<Map<String, dynamic>> freshPage, {
  String idKey = 'id',
  bool preserveTail = false,
}) {
  if (!preserveTail || existing.isEmpty) return freshPage;
  final freshIds = {
    for (final item in freshPage)
      if (item[idKey] != null) item[idKey],
  };
  final preservedTail = [
    for (final item in existing)
      if (item[idKey] == null || !freshIds.contains(item[idKey])) item,
  ];
  if (preservedTail.isEmpty) return freshPage;
  return [...freshPage, ...preservedTail];
}

/// Runs [onRefresh] periodically while the app is active in the foreground.
///
/// Uses a sequential one-shot timer scheduled after each completed run so a
/// slow network request never queues overlapping refreshes.
class SilentPoller with WidgetsBindingObserver {
  SilentPoller({
    required this.onRefresh,
    this.shouldPoll,
    this.interval = kSilentRefreshInterval,
  });

  final Future<void> Function() onRefresh;
  final bool Function()? shouldPoll;
  final Duration interval;

  Timer? _timer;
  bool _disposed = false;
  bool _inFlight = false;
  bool _started = false;
  AppLifecycleState? _lifecycle;

  void start() {
    if (_disposed || _started) return;
    _started = true;
    _lifecycle = WidgetsBinding.instance.lifecycleState;
    WidgetsBinding.instance.addObserver(this);
    _schedule();
  }

  void stop() {
    if (_disposed || !_started) return;
    _started = false;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycle = state;
    if (state == AppLifecycleState.resumed) {
      unawaited(triggerNow());
    } else {
      _timer?.cancel();
    }
  }

  bool get _isAppForeground =>
      _lifecycle == null || _lifecycle == AppLifecycleState.resumed;

  void _schedule() {
    _timer?.cancel();
    if (_disposed || !_started || !_isAppForeground) return;
    _timer = Timer(interval, () {
      unawaited(_tick());
    });
  }

  Future<void> triggerNow() async {
    _timer?.cancel();
    await _tick();
  }

  Future<void> _tick() async {
    if (_disposed || !_isAppForeground) return;
    if (_inFlight) {
      _schedule();
      return;
    }
    if (shouldPoll != null && !shouldPoll!()) {
      _schedule();
      return;
    }
    _inFlight = true;
    try {
      await onRefresh();
    } catch (_) {
      // Silent background sync must never surface transient network errors.
    } finally {
      _inFlight = false;
      _schedule();
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _timer?.cancel();
    if (_started) {
      WidgetsBinding.instance.removeObserver(this);
    }
  }
}

/// Automatically polls [silentRefresh] every second while this widget is
/// mounted, its route/tab is active, and the app is in the foreground.
mixin SilentRefreshMixin<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  SilentPoller? _poller;
  bool _wasActive = false;
  bool _depsInitialized = false;

  Duration get silentRefreshInterval => kSilentRefreshInterval;

  bool get silentRefreshEnabled => true;

  /// Fetches fresh data silently without showing spinners or clearing views.
  Future<void> silentRefresh();

  bool _isScreenActive() {
    if (!mounted || !silentRefreshEnabled) return false;
    if (!TickerMode.valuesOf(context).enabled) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;
    return true;
  }

  @override
  void initState() {
    super.initState();
    _poller = SilentPoller(
      onRefresh: silentRefresh,
      shouldPoll: _isScreenActive,
      interval: silentRefreshInterval,
    )..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = _isScreenActive();
    if (!_depsInitialized) {
      _depsInitialized = true;
      _wasActive = active;
      return;
    }
    if (active && !_wasActive && _poller != null) {
      // When switching tabs or returning from a pushed screen, refresh once
      // without waiting a full tick.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isScreenActive()) {
          unawaited(_poller!.triggerNow());
        }
      });
    }
    _wasActive = active;
  }

  @override
  void dispose() {
    _poller?.dispose();
    super.dispose();
  }
}
