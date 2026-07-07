import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppPreferences {
  static const _sunBuddyKey = 'sun_buddy_visible';
  static const _toolbarAutoHideKey = 'toolbar_auto_hide';
  static const _defaultUnitKey = 'default_unit';

  final SharedPreferences _prefs;

  AppPreferences(this._prefs);

  bool get sunBuddyVisible => _prefs.getBool(_sunBuddyKey) ?? true;
  Future<void> setSunBuddyVisible(bool value) => _prefs.setBool(_sunBuddyKey, value);

  bool get toolbarAutoHide => _prefs.getBool(_toolbarAutoHideKey) ?? false;
  Future<void> setToolbarAutoHide(bool value) => _prefs.setBool(_toolbarAutoHideKey, value);

  String get defaultUnit => _prefs.getString(_defaultUnitKey) ?? 'cm';
  Future<void> setDefaultUnit(String value) => _prefs.setString(_defaultUnitKey, value);
}

final appPreferencesProvider = FutureProvider<AppPreferences>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  return AppPreferences(prefs);
});

final sunBuddyVisibleProvider = Provider<bool>((ref) {
  final prefsAsync = ref.watch(appPreferencesProvider);
  return prefsAsync.when(
    data: (prefs) => prefs.sunBuddyVisible,
    loading: () => true,
    error: (_, __) => true,
  );
});

final toolbarAutoHideProvider = Provider<bool>((ref) {
  final prefsAsync = ref.watch(appPreferencesProvider);
  return prefsAsync.when(
    data: (prefs) => prefs.toolbarAutoHide,
    loading: () => false,
    error: (_, __) => false,
  );
});
