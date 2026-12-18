import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/api_client.dart';
import '../../core/token_store.dart';
import 'biometric_auth.dart';
import 'session.dart';

const _storage = FlutterSecureStorage();

const _kAccessToken = 'access_token';
const _kRefreshToken = 'refresh_token';
const _kGuest = 'guest_mode';
const _kUsername = 'session_username';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(dioProvider));
});

class AuthRepository {
  AuthRepository(this._dio);

  final Dio _dio;

  /// Starts registration. No tokens are issued yet — the account is created in
  /// `pending_verification` and a one-time code is emailed. Returns the email
  /// so the caller can take the user into the verification step.
  Future<String> signup(String email, String password) async {
    final res = await _dio.post(
      '/auth/signup',
      data: {'email': email, 'password': password},
    );
    final data = res.data as Map<String, dynamic>;
    return (data['email'] as String?) ?? email;
  }

  /// Checks the emailed code and returns the short-lived registration token
  /// that alone can set the account's username.
  Future<String> verifyEmail(String email, String otp) async {
    final res = await _dio.post(
      '/auth/verify-email',
      data: {'email': email, 'otp': otp},
    );
    return (res.data as Map<String, dynamic>)['registrationToken'] as String;
  }

  /// Re-sends the verification code. The server answers the same regardless
  /// of whether the address is awaiting verification, so this is safe to call
  /// from the OTP screen without leaking account existence.
  Future<void> resendVerification(String email) async {
    await _dio.post('/auth/resend-verification', data: {'email': email});
  }

  /// Chooses the public username with the registration token from
  /// [verifyEmail] as proof. Finishes registration and returns the resolved
  /// username from the issued access token.
  Future<String?> setUsername(String registrationToken, String username) async {
    final res = await _dio.post(
      '/auth/username',
      data: {'username': username},
      options: Options(headers: {'Authorization': 'Bearer $registrationToken'}),
    );
    return _persistTokens(res.data as Map<String, dynamic>);
  }
  /// Asks the API for a playful username that is not already taken. Uniqueness
  /// is resolved server-side because only the database knows what is free.
  Future<String> suggestUsername() async {
    final res = await _dio.get('/auth/suggest-username');
    return (res.data as Map<String, dynamic>)['username'] as String;
  }

  /// Signs in with whichever identifier the user has to hand. Pass [username]
  /// normally; pass [email] when they have forgotten it.
  ///
  /// Returns the account's real username, read from the access token, so an
  /// email sign-in does not leave the session displaying an email address.
  Future<String?> login({
    String? username,
    String? email,
    required String password,
  }) async {
    final res = await _dio.post(
      '/auth/login',
      data: {
        'username': ?username,
        'email': ?email,
        'password': password,
      },
    );
    return _persistTokens(res.data as Map<String, dynamic>);
  }

  Future<void> logout() async {
    final hook = TokenStore.beforeLogout;
    if (hook != null) {
      try {
        await hook().timeout(const Duration(seconds: 4));
      } catch (_) {}
    }
    final refresh = await _storage.read(key: _kRefreshToken);
    if (refresh != null) {
      try {
        await _dio.post('/auth/logout', data: {'refreshToken': refresh});
      } catch (_) {
        // Signing out locally must succeed even if the server is unreachable.
      }
    }
    await _storage.deleteAll();
  }

  /// Enrolls this install for biometric sign-in. The id must come from
  /// [newDeviceId] in `biometric_auth.dart`; the returned secret is shown
  /// once, kept in secure storage, and never sent again.
  Future<String?> enrollBiometric({
    required String deviceId,
    required String deviceName,
  }) async {
    final res = await _dio.post(
      '/auth/devices/enroll',
      data: {'id': deviceId, 'deviceName': deviceName},
    );
    final data = res.data as Map<String, dynamic>;
    final secret = data['deviceSecret'] as String?;
    if (secret != null) {
      await storeEnrolledDevice(deviceId, secret);
    }
    return secret;
  }

  /// Signs in with an enrolled device's secret (unlocked by biometrics).
  Future<String?> biometricLogin(String deviceId, String deviceSecret) async {
    final res = await _dio.post(
      '/auth/devices/login',
      data: {'id': deviceId, 'deviceSecret': deviceSecret},
    );
    return _persistTokens(res.data as Map<String, dynamic>);
  }

  Future<bool> hasSession() async {
    final token = await _storage.read(key: _kAccessToken);
    if (token == null) return false;
    final remaining = TokenStore.secondsUntilExpiry(token);
    if (remaining != null && remaining <= 0) {
      final refresh = await _storage.read(key: _kRefreshToken);
      if (refresh == null) {
        await _storage.deleteAll();
        return false;
      }
    }
    return true;
  }

  /// Rebuilds the session from disk on cold start.
  Future<SessionState> restoreSession() async {
    if (await hasSession()) {
      final username = await _storage.read(key: _kUsername);
      return SessionState(
        kind: SessionKind.registered,
        username: username,
      );
    }
    if (await _storage.read(key: _kGuest) == 'true') {
      return const SessionState(kind: SessionKind.guest);
    }
    return const SessionState.visitor();
  }

  Future<void> startGuestSession() async {
    await _storage.write(key: _kGuest, value: 'true');
    await _storage.delete(key: _kUsername);
  }

  Future<void> persistUsername(String username) async {
    await _storage.write(key: _kUsername, value: username);
    await _storage.delete(key: _kGuest);
  }

  Future<String?> _persistTokens(Map<String, dynamic> data) async {
    final accessToken = data['accessToken'] as String;    await _storage.write(key: _kAccessToken, value: accessToken);
    await _storage.write(
      key: _kRefreshToken,
      value: data['refreshToken'] as String,
    );
    // Recover the real username from the token and persist it straight away, so
    // a cold start cannot fall back to whatever identifier was typed.
    final username = _usernameFromToken(accessToken);
    if (username != null) await persistUsername(username);
    return username;
  }

  /// Reads the public `username` claim out of an access token.
  ///
  /// A JWT payload is base64url-encoded and signed, not encrypted, and usernames
  /// are public by design, so decoding it client-side is safe. The token is
  /// treated as untrusted input here: a malformed or unexpected payload yields
  /// null rather than throwing, and the value is never used for authorization,
  /// only for display.
  static String? _usernameFromToken(String accessToken) {
    try {
      final parts = accessToken.split('.');
      if (parts.length != 3) return null;
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is! Map<String, dynamic>) return null;
      final username = payload['username'];
      if (username is! String || username.isEmpty) return null;
      return username;
    } catch (_) {
      return null;
    }
  }
}