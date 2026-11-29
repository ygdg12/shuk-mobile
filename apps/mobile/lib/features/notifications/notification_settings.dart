import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme.dart';

class NotificationSettingsNotifier extends StateNotifier<bool> {
  NotificationSettingsNotifier([this._prefs]) : super(true) {
    _load();
  }

  SharedPreferences? _prefs;
  static const _key = 'notifications_enabled';

  Future<void> _load() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      state = _prefs?.getBool(_key) ?? true;
    } catch (_) {}
  }

  Future<void> setEnabled(bool value) async {
    state = value;
    try {
      _prefs ??= await SharedPreferences.getInstance();
      await _prefs?.setBool(_key, value);
    } catch (_) {}
  }
}

final notificationSettingsProvider =
    StateNotifierProvider<NotificationSettingsNotifier, bool>((ref) {
      return NotificationSettingsNotifier(ref.watch(sharedPreferencesProvider));
    });
