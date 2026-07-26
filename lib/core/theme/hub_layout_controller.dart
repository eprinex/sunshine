import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum HubLayoutMode { simple, professional }

final hubLayoutControllerProvider =
    NotifierProvider<HubLayoutController, HubLayoutMode>(
  HubLayoutController.new,
);

class HubLayoutController extends Notifier<HubLayoutMode> {
  SharedPreferences? _prefs;

  static const prefsKey = 'hub_layout_mode';

  @override
  HubLayoutMode build() {
    _init();
    return HubLayoutMode.professional;
  }

  Future<void> _init() async {
    _prefs = await SharedPreferences.getInstance();
    final val = _prefs?.getString(prefsKey);
    if (val == null) return;
    try {
      final mode = HubLayoutMode.values.firstWhere((m) => m.name == val);
      if (state != mode) {
        Future.microtask(() => state = mode);
      }
    } catch (_) {
      // Keep default professional.
    }
  }

  Future<void> set(HubLayoutMode mode) async {
    state = mode;
    final p = _prefs ??= await SharedPreferences.getInstance();
    await p.setString(prefsKey, mode.name);
  }
}
