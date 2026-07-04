import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final themeControllerProvider = NotifierProvider<ThemeController, ThemeMode>(
  ThemeController.new,
);

class ThemeController extends Notifier<ThemeMode> {
  SharedPreferences? _prefs;

  @override
  ThemeMode build() {
    _init();
    return ThemeMode.system;
  }

  Future<void> _init() async {
    _prefs = await SharedPreferences.getInstance();
    final val = _prefs?.getString('theme_mode');
    if (val != null) {
      try {
        final newMode = ThemeMode.values.firstWhere((m) => m.name == val);
        if (state != newMode) {
          Future.microtask(() => state = newMode);
        }
      } catch (_) {
        if (state != ThemeMode.system) {
          Future.microtask(() => state = ThemeMode.system);
        }
      }
    }
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    final p = _prefs ??= await SharedPreferences.getInstance();
    await p.setString('theme_mode', mode.name);
  }

  Future<void> setThemeMode(ThemeMode mode) => set(mode);
}
