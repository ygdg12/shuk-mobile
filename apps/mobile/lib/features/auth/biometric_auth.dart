import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Biometric (fingerprint / face) gate for sign-in.
///
/// The device id + secret produced by enrollment live in secure storage. On a
/// fresh install there is nothing to unlock, so biometric sign-in only ever
/// re-opens a device that explicitly enrolled during a password login — which
/// is exactly the point: it replaces the password for THIS device only.
const _deviceIdKey = 'biometric_device_id';
const _deviceSecretKey = 'biometric_device_secret';

/// Remembered once the user declines the "enable biometrics?" prompt, so it
/// does not nag on every single password sign-in.
const _promptDismissedKey = 'biometric_prompt_dismissed';

const _storage = FlutterSecureStorage();
final LocalAuthentication _auth = LocalAuthentication();

/// Whether the hardware has a usable biometric and it is currently enrolled.
Future<bool> isBiometricAvailable() async {
  try {
    final canCheck = await _auth.canCheckBiometrics;
    if (!canCheck) return false;
    final enrolleds = await _auth.getAvailableBiometrics();
    return enrolleds.isNotEmpty;
  } catch (_) {
    return false;
  }
}

/// Prompts the OS biometric dialog. Returns true only on a verified match.
Future<bool> authenticateBiometric({
  String reason = 'Unlock Shuk to sign in securely',
  bool biometricOnly = true,
}) async {
  try {
    return await _auth.authenticate(
      localizedReason: reason,
      biometricOnly: biometricOnly,
    );
  } catch (_) {
    return false;
  }
}

/// Generates the client-owned install id used to enroll this device. Stays
/// stable across re-enrolls while secure storage survives (i.e. until the
/// app is reinstalled), which is what makes enrollment idempotent server-side.
String newDeviceId() {
  final rng = Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // RFC 4122 variant
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-'
      '${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-'
      '${hex.substring(16, 20)}-'
      '${hex.substring(20)}';
}

Future<bool> hasEnrolledDevice() async {
  final id = await _storage.read(key: _deviceIdKey);
  final secret = await _storage.read(key: _deviceSecretKey);
  return id != null && secret != null;
}

Future<String?> storedDeviceId() => _storage.read(key: _deviceIdKey);

Future<String?> storedDeviceSecret() => _storage.read(key: _deviceSecretKey);

Future<void> storeEnrolledDevice(String deviceId, String secret) async {
  await _storage.write(key: _deviceIdKey, value: deviceId);
  await _storage.write(key: _deviceSecretKey, value: secret);
  await _storage.delete(key: _promptDismissedKey);
}

Future<bool> biometricPromptDismissed() async =>
    await _storage.read(key: _promptDismissedKey) == 'true';

Future<void> dismissBiometricPrompt() =>
    _storage.write(key: _promptDismissedKey, value: 'true');