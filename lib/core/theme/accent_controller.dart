import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final accentControllerProvider = NotifierProvider<AccentController, Color>(
  AccentController.new,
);

class AccentController extends Notifier<Color> {
  static const _key = 'accent_seed';
  SharedPreferences? _prefs;

  @override
  Color build() {
    _loadColor();
    return const Color(0xFFF59E0B); // default amber
  }

  Future<void> _loadColor() async {
    _prefs = await SharedPreferences.getInstance();
    final v = _prefs?.getInt(_key);
    if (v != null) {
      final newColor = Color(v);
      if (state != newColor) {
        Future.microtask(() => state = newColor);
      }
    }
  }

  Future<void> set(Color color) async {
    state = color;
    final p = _prefs ??= await SharedPreferences.getInstance();
    await p.setInt(_key, color.toARGB32());
  }

  Future<void> setAccentColor(Color color) => set(color);
}
