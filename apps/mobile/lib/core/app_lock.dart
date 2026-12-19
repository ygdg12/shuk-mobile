import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/auth/biometric_auth.dart';
import 'theme.dart';
import 'token_store.dart';

const _pinEnabledPrefKey = 'app_lock_pin_enabled';
const _bioEnabledPrefKey = 'app_lock_bio_enabled';
const _pinDigestStorageKey = 'shuk_app_lock_pin_digest';

const _maxAttempts = 5;
const _lockoutDuration = Duration(seconds: 30);

@visibleForTesting
String sha256Hex(String input) {
  const k = <int>[
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
    0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
    0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
    0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
    0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
    0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];
  final h = Uint32List.fromList([
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
  ]);
  final bytes = utf8.encode(input);
  final bitLength = bytes.length * 8;
  final paddedLen = ((bytes.length + 9 + 63) ~/ 64) * 64;
  final padded = Uint8List(paddedLen)..setAll(0, bytes);
  padded[bytes.length] = 0x80;
  final bd = ByteData.sublistView(padded);
  bd.setUint32(paddedLen - 8, (bitLength >> 32) & 0xffffffff);
  bd.setUint32(paddedLen - 4, bitLength & 0xffffffff);

  int rotr(int x, int n) =>
      ((x & 0xffffffff) >>> n) | ((x << (32 - n)) & 0xffffffff);

  final w = Uint32List(64);
  for (var offset = 0; offset < paddedLen; offset += 64) {
    for (var i = 0; i < 16; i++) {
      w[i] = bd.getUint32(offset + i * 4);
    }
    for (var i = 16; i < 64; i++) {
      final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
      final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }
    var a = h[0], b = h[1], c = h[2], d = h[3];
    var e = h[4], f = h[5], g = h[6], hh = h[7];
    for (var i = 0; i < 64; i++) {
      final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
      final ch = (e & f) ^ ((~e & 0xffffffff) & g);
      final temp1 = (hh + s1 + ch + k[i] + w[i]) & 0xffffffff;
      final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final temp2 = (s0 + maj) & 0xffffffff;
      hh = g;
      g = f;
      f = e;
      e = (d + temp1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (temp1 + temp2) & 0xffffffff;
    }
    h[0] = (h[0] + a) & 0xffffffff;
    h[1] = (h[1] + b) & 0xffffffff;
    h[2] = (h[2] + c) & 0xffffffff;
    h[3] = (h[3] + d) & 0xffffffff;
    h[4] = (h[4] + e) & 0xffffffff;
    h[5] = (h[5] + f) & 0xffffffff;
    h[6] = (h[6] + g) & 0xffffffff;
    h[7] = (h[7] + hh) & 0xffffffff;
  }
  return h.map((v) => v.toRadixString(16).padLeft(8, '0')).join();
}

bool _constantTimeEquals(String a, String b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return diff == 0;
}

class AppLockState {
  const AppLockState({
    this.initialized = false,
    this.pinEnabled = false,
    this.biometricsEnabled = false,
    this.biometricAvailable = false,
    this.isLocked = false,
    this.failedAttempts = 0,
    this.lockoutUntil,
  });

  final bool initialized;
  final bool pinEnabled;
  final bool biometricsEnabled;
  final bool biometricAvailable;
  final bool isLocked;
  final int failedAttempts;
  final DateTime? lockoutUntil;

  bool get isEnabled => pinEnabled || biometricsEnabled;

  int get remainingLockoutSeconds {
    final until = lockoutUntil;
    if (until == null) return 0;
    final diff = until.difference(DateTime.now()).inSeconds;
    return diff > 0 ? diff + 1 : 0;
  }

  AppLockState copyWith({
    bool? initialized,
    bool? pinEnabled,
    bool? biometricsEnabled,
    bool? biometricAvailable,
    bool? isLocked,
    int? failedAttempts,
    Object? lockoutUntil = _noValue,
  }) {
    return AppLockState(
      initialized: initialized ?? this.initialized,
      pinEnabled: pinEnabled ?? this.pinEnabled,
      biometricsEnabled: biometricsEnabled ?? this.biometricsEnabled,
      biometricAvailable: biometricAvailable ?? this.biometricAvailable,
      isLocked: isLocked ?? this.isLocked,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockoutUntil: identical(lockoutUntil, _noValue)
          ? this.lockoutUntil
          : lockoutUntil as DateTime?,
    );
  }

  static const Object _noValue = Object();
}

/// Manages optional PIN and biometric app lock without interrupting when disabled.
class AppLockController extends StateNotifier<AppLockState> {
  AppLockController({
    SharedPreferences? prefs,
    FlutterSecureStorage? storage,
    Future<bool> Function()? checkBiometricAvailable,
    Future<bool> Function({String reason, bool biometricOnly})? promptBiometric,
  })  : _prefs = prefs,
        _storage = storage ?? secureStorage,
        _checkBiometricAvailable =
            checkBiometricAvailable ?? isBiometricAvailable,
        _promptBiometric = promptBiometric ?? authenticateBiometric,
        super(
          AppLockState(
            pinEnabled: prefs?.getBool(_pinEnabledPrefKey) ?? false,
            biometricsEnabled: prefs?.getBool(_bioEnabledPrefKey) ?? false,
            isLocked: (prefs?.getBool(_pinEnabledPrefKey) ?? false) ||
                (prefs?.getBool(_bioEnabledPrefKey) ?? false),
          ),
        ) {
    unawaited(initialize());
  }

  SharedPreferences? _prefs;
  final FlutterSecureStorage _storage;
  final Future<bool> Function() _checkBiometricAvailable;
  final Future<bool> Function({String reason, bool biometricOnly})
      _promptBiometric;

  bool _authInProgress = false;

  Future<SharedPreferences?> _ensurePrefs() async {
    if (_prefs != null) return _prefs;
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {}
    return _prefs;
  }

  Future<void> initialize() async {
    final prefs = await _ensurePrefs();
    var pinOn = prefs?.getBool(_pinEnabledPrefKey) ?? state.pinEnabled;
    final bioOn = prefs?.getBool(_bioEnabledPrefKey) ?? state.biometricsEnabled;

    String? digest;
    try {
      digest = await _storage.read(key: _pinDigestStorageKey);
    } catch (_) {
      digest = null;
    }
    if (pinOn && (digest == null || !digest.contains(':'))) {
      // Never lock a device out if secure storage lost the PIN digest (e.g.
      // backup restore). Fall back safely until user sets a new PIN.
      pinOn = false;
      await prefs?.setBool(_pinEnabledPrefKey, false);
    }

    final available = await _checkBiometricAvailable().catchError((_) => false);
    if (!mounted) return;
    final shouldBeLocked = pinOn || bioOn;
    state = state.copyWith(
      initialized: true,
      pinEnabled: pinOn,
      biometricsEnabled: bioOn,
      biometricAvailable: available,
      isLocked: shouldBeLocked && (state.isLocked || !state.initialized),
    );
  }

  Future<void> refreshBiometricAvailability() async {
    final available = await _checkBiometricAvailable().catchError((_) => false);
    if (!mounted) return;
    state = state.copyWith(biometricAvailable: available);
  }

  void onAppPaused() {
    if (_authInProgress || !state.isEnabled) return;
    if (!state.isLocked) {
      state = state.copyWith(isLocked: true);
    }
  }

  Future<T> runWithoutRelock<T>(Future<T> Function() action) async {
    _authInProgress = true;
    try {
      return await action();
    } finally {
      _authInProgress = false;
    }
  }

  void lockNow() {
    if (!state.isEnabled) return;
    state = state.copyWith(isLocked: true);
  }

  Future<void> setPin(String pin) async {
    final trimmed = pin.trim();
    if (!RegExp(r'^\d{4,6}$').hasMatch(trimmed)) {
      throw ArgumentError('PIN must be 4 to 6 digits');
    }
    final rng = Random.secure();
    final saltBytes = List<int>.generate(16, (_) => rng.nextInt(256));
    final saltHex =
        saltBytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    final digest = '$saltHex:${sha256Hex('$saltHex:$trimmed')}';

    await _storage.write(key: _pinDigestStorageKey, value: digest);
    final prefs = await _ensurePrefs();
    await prefs?.setBool(_pinEnabledPrefKey, true);
    if (!mounted) return;
    state = state.copyWith(
      pinEnabled: true,
      isLocked: false,
      failedAttempts: 0,
      lockoutUntil: null,
    );
  }

  Future<bool> checkPin(String pin) async {
    final trimmed = pin.trim();
    final stored = await _storage.read(key: _pinDigestStorageKey);
    if (stored == null) return false;
    final parts = stored.split(':');
    if (parts.length != 2) return false;
    final candidate = sha256Hex('${parts[0]}:$trimmed');
    return _constantTimeEquals(candidate, parts[1]);
  }

  Future<bool> verifyPin(String pin) async {
    final until = state.lockoutUntil;
    if (until != null && DateTime.now().isBefore(until)) {
      return false;
    }
    final ok = await checkPin(pin);
    if (!mounted) return ok;
    if (ok) {
      state = state.copyWith(
        isLocked: false,
        failedAttempts: 0,
        lockoutUntil: null,
      );
      return true;
    }
    final nextFailures = state.failedAttempts + 1;
    state = state.copyWith(
      failedAttempts: nextFailures,
      lockoutUntil: nextFailures >= _maxAttempts
          ? DateTime.now().add(_lockoutDuration)
          : null,
    );
    return false;
  }

  Future<bool> disablePin({String? currentPin}) async {
    if (currentPin != null && !(await checkPin(currentPin))) {
      return false;
    }
    await _storage.delete(key: _pinDigestStorageKey);
    final prefs = await _ensurePrefs();
    await prefs?.setBool(_pinEnabledPrefKey, false);
    if (!mounted) return true;
    state = state.copyWith(
      pinEnabled: false,
      isLocked: state.biometricsEnabled ? state.isLocked : false,
      failedAttempts: 0,
      lockoutUntil: null,
    );
    return true;
  }

  Future<bool> toggleBiometrics(bool enable) async {
    if (enable) {
      final available =
          await _checkBiometricAvailable().catchError((_) => false);
      if (!available) return false;
      _authInProgress = true;
      bool granted;
      try {
        granted = await _promptBiometric(
          reason: 'Verify biometrics to enable App Lock',
          biometricOnly: true,
        );
      } finally {
        _authInProgress = false;
      }
      if (!granted) return false;
    }
    final prefs = await _ensurePrefs();
    await prefs?.setBool(_bioEnabledPrefKey, enable);
    if (!mounted) return true;
    state = state.copyWith(
      biometricsEnabled: enable,
      biometricAvailable: enable ? true : state.biometricAvailable,
      isLocked: false,
    );
    return true;
  }

  Future<bool> unlockWithBiometrics() async {
    if (!state.biometricsEnabled || _authInProgress) return false;
    _authInProgress = true;
    try {
      final granted = await _promptBiometric(
        reason: 'Unlock Shuk',
        // Allow device passcode fallback when biometrics is the sole lock method
        // so the user is never stranded if the sensor fails.
        biometricOnly: state.pinEnabled,
      );
      if (!mounted) return granted;
      if (granted) {
        state = state.copyWith(
          isLocked: false,
          failedAttempts: 0,
          lockoutUntil: null,
        );
      }
      return granted;
    } finally {
      _authInProgress = false;
    }
  }

  Future<void> clearAll() async {
    try {
      await _storage.delete(key: _pinDigestStorageKey);
    } catch (_) {}
    final prefs = await _ensurePrefs();
    await prefs?.setBool(_pinEnabledPrefKey, false);
    await prefs?.setBool(_bioEnabledPrefKey, false);
    if (!mounted) return;
    state = state.copyWith(
      pinEnabled: false,
      biometricsEnabled: false,
      isLocked: false,
      failedAttempts: 0,
      lockoutUntil: null,
    );
  }
}

final appLockProvider = StateNotifierProvider<AppLockController, AppLockState>(
  (ref) {
    return AppLockController(prefs: ref.watch(sharedPreferencesProvider));
  },
);
