import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/env.dart';

/// The one place the session tokens are read and written, so the REST
/// interceptor and the realtime client cannot end up holding different pairs.
const secureStorage = FlutterSecureStorage();

/// How an attempt to swap the refresh token for a new pair ended.
enum RefreshOutcome {
  /// New tokens were stored.
  refreshed,

  /// The server saw the refresh token and rejected it: the session is gone.
  rejected,

  /// Nothing to refresh with, or the refresh call never got a definitive
  /// answer (offline, server down). The existing session is left alone.
  unavailable,
}

class TokenStore {
  TokenStore._();

  static const accessKey = 'access_token';
  static const refreshKey = 'refresh_token';

  /// Fires when the stored session tokens are wiped for good, so anything
  /// holding onto a signed-in state can fall back to the visitor view
  /// instead of sending authorised requests that are doomed to 401.
  static final _expired = StreamController<void>.broadcast();
  static Stream<void> get sessionExpired => _expired.stream;
  static void reportSessionExpired() => _expired.add(null);

  /// Optional cleanup hook (e.g. detaching the FCM device token while the
  /// bearer token is still valid) invoked right before logout wipes storage.
  static Future<void> Function()? beforeLogout;

  static Future<RefreshOutcome>? _refreshing;

  /// Exchanges the refresh token for a fresh pair.
  ///
  /// [RefreshOutcome.unavailable] keeps whatever access token the caller
  /// already had, rather than wiping a session over a failed request.
  static Future<RefreshOutcome> refresh() async {
    if (_refreshing != null) return _refreshing!;
    final future = _doRefresh();
    _refreshing = future;
    try {
      return await future;
    } finally {
      if (identical(_refreshing, future)) _refreshing = null;
    }
  }

  static Future<RefreshOutcome> _doRefresh() async {
    final refreshToken = await secureStorage.read(key: refreshKey);
    if (refreshToken == null) return RefreshOutcome.unavailable;
    try {
      final res = await Dio().post(
        '${Env.apiBaseUrl}/api/v1/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      final data = res.data as Map<String, dynamic>;
      final access = data['accessToken'] as String?;
      final next = data['refreshToken'] as String?;
      if (access == null || next == null) return RefreshOutcome.unavailable;
      await secureStorage.write(key: accessKey, value: access);
      await secureStorage.write(key: refreshKey, value: next);
      return RefreshOutcome.refreshed;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      return status != null && status >= 400 && status < 500
          ? RefreshOutcome.rejected
          : RefreshOutcome.unavailable;
    } catch (_) {
      return RefreshOutcome.unavailable;
    }
  }

  /// The access token, refreshed ahead of time when it is missing or stale.
  ///
  /// The REST layer can afford to discover an expired token from its own 401;
  /// a socket handshake cannot. The gateway verifies the JWT while accepting
  /// the connection and drops it when verification fails, and socket.io never
  /// retries a server-initiated drop — so a stale token here would silently
  /// leave chat dead until the next cold start.
  static Future<String?> freshAccess() async {
    final token = await secureStorage.read(key: accessKey);
    if (token == null) return null;
    final remaining = secondsUntilExpiry(token);
    if (remaining != null && remaining > 30) return token;
    final outcome = await refresh();
    if (outcome == RefreshOutcome.refreshed) {
      return secureStorage.read(key: accessKey);
    }
    if (remaining != null && remaining <= 0) {
      await secureStorage.deleteAll();
      reportSessionExpired();
      return null;
    }
    return token;
  }

  /// Seconds until the JWT's `exp`, or null when it cannot be read.
  static int? secondsUntilExpiry(String jwt) {
    final claims = decodeClaims(jwt);
    final exp = claims?['exp'];
    final seconds = exp is int ? exp : int.tryParse('$exp');
    if (seconds == null) return null;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return seconds - now;
  }

  /// The signed-in member's id, taken from the access token's `sub`.
  ///
  /// The session state only carries a username, but every chat message is
  /// stamped with the sender's UUID — deciding whether a bubble is the
  /// member's own needs the real id, and the token already holds it.
  static Future<String?> currentUserId() async {
    final token = await secureStorage.read(key: accessKey);
    final sub = decodeClaims(token ?? '')?['sub'];
    return sub is String && sub.isNotEmpty ? sub : null;
  }

  /// The JWT payload, or null when the string is not a readable token.
  static Map<String, dynamic>? decodeClaims(String jwt) {
    final parts = jwt.split('.');
    if (parts.length != 3) return null;
    try {
      final payload = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      );
      return jsonDecode(payload) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }
}
