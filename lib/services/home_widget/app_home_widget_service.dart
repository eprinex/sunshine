import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

/// Keeps the Android home-screen quick-actions widget in sync.
class AppHomeWidgetService {
  AppHomeWidgetService._();

  static const androidWidgetName = 'SunshineQuickActionsWidgetProvider';
  static const appGroupId = 'group.com.superapp.homewidget';

  /// Pending deep-link from the home widget. Splash (and auth) may navigate to
  /// `/` after we first apply the route; call [consumePendingRoute] once the
  /// app is ready to land on the intended screen.
  static String? _pendingRoute;

  static String? get pendingRoute => _pendingRoute;

  static String? consumePendingRoute() {
    final route = _pendingRoute;
    _pendingRoute = null;
    return route;
  }

  static void rememberRoute(String route) {
    _pendingRoute = route;
  }

  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      await HomeWidget.setAppGroupId(appGroupId);
      await update();
    } catch (e) {
      debugPrint('Home widget init failed: $e');
    }
  }

  static Future<void> update({
    String teamLabel = 'Takıma gir',
    String measureLabel = 'Ölçüm',
    String notesLabel = 'Notlar',
  }) async {
    if (kIsWeb) return;
    try {
      await HomeWidget.saveWidgetData<String>('title', 'Sunshine');
      await HomeWidget.saveWidgetData<String>('team_label', teamLabel);
      await HomeWidget.saveWidgetData<String>('measure_label', measureLabel);
      await HomeWidget.saveWidgetData<String>('notes_label', notesLabel);
      await HomeWidget.saveWidgetData<String>('friends_label', 'Arkadaşlar');
      await HomeWidget.saveWidgetData<String>('games_label', 'Oyunlar');
      await HomeWidget.saveWidgetData<String>('chat_label', 'Sohbetler');
      await HomeWidget.updateWidget(
        name: androidWidgetName,
        androidName: androidWidgetName,
      );
    } catch (e) {
      debugPrint('Home widget update failed: $e');
    }
  }

  /// Routes launched from the home-screen widget (`sunshine://...`).
  static String? routeFromUri(Uri? uri) {
    if (uri == null) return null;
    if (uri.scheme != 'sunshine') return null;
    switch (uri.host) {
      case 'team':
        return '/team-collaboration';
      case 'measure':
        return '/annotate';
      case 'notes':
        return '/work';
      case 'friends':
        return '/friends';
      case 'games':
        return '/games';
      case 'chat':
        return '/conversations';
      case 'home':
      default:
        return '/';
    }
  }
}
