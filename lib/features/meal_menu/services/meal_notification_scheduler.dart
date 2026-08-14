import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:sunshine_life_hub/features/meal_menu/models/meal_menu_models.dart';
import 'package:sunshine_life_hub/features/meal_menu/services/meal_menu_service.dart';
import 'package:sunshine_life_hub/services/notifications/push_notification_service.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Cihazda yedek planlama: Cloud Function kaçırırsa bile hatırlatma gider.
///
/// Uygulama kapalıyken çalışması için:
/// - [PushNotificationService.localPlugin] (initialize edilmiş) kullanılır
/// - exact alarm izni istenir
/// - BOOT_COMPLETED sonrası yeniden planlama için syncTeams gerekir
class MealNotificationScheduler {
  MealNotificationScheduler._();

  static FlutterLocalNotificationsPlugin get _plugin =>
      PushNotificationService.localPlugin;
  static bool _tzReady = false;

  static const _eveningBaseId = 710000;
  static const _morningBaseId = 720000;

  static Future<void> ensureInitialized() async {
    if (kIsWeb || !Platform.isAndroid) return;
    if (!_tzReady) {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Europe/Istanbul'));
      _tzReady = true;
    }
    final android = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestExactAlarmsPermission();
  }

  static Future<void> rescheduleForMenu(TeamMealMenu menu) async {
    if (kIsWeb || !Platform.isAndroid) return;
    if (!menu.published || menu.days.isEmpty) {
      await cancelForTeam(menu.teamId);
      return;
    }
    if (!await PushNotificationService.notificationsEnabled()) return;

    await ensureInitialized();
    await cancelForTeam(menu.teamId);

    final now = tz.TZDateTime.now(tz.local);
    final teamHash = menu.teamId.hashCode.abs() % 1000;
    final mode = await _scheduleMode();

    for (var i = 0; i < menu.days.length; i++) {
      final day = menu.days[i];
      final date = day.date;
      if (date == null) continue;
      final food = day.foodItems.map((e) => e.name).join(' · ');
      if (food.isEmpty) continue;

      final dayDate = DateTime(date.year, date.month, date.day);

      // Bir gün önce akşam (varsayılan 17:56) → yarının menüsü
      final eveDay = dayDate.subtract(const Duration(days: 1));
      final evening = tz.TZDateTime(
        tz.local,
        eveDay.year,
        eveDay.month,
        eveDay.day,
        menu.eveningHour,
        menu.eveningMinute,
      );
      if (evening.isAfter(now)) {
        final payload = jsonEncode({
          'type': 'meal_menu',
          'teamId': menu.teamId,
          'mode': 'evening',
          'dateKey': day.dateKey,
        });
        try {
          await _plugin.zonedSchedule(
            _eveningBaseId + teamHash + i,
            'Yarınki yemek menüsü',
            '${day.label}: $food — istemezseniz evden getirmeyi unutmayın.',
            evening,
            _details(),
            androidScheduleMode: mode,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
            payload: payload,
          );
        } catch (e) {
          debugPrint('[MealNotificationScheduler] evening schedule: $e');
        }
      }

      // Günün kendisi sabah 10:00 → öğlen menüsü
      final morning = tz.TZDateTime(
        tz.local,
        dayDate.year,
        dayDate.month,
        dayDate.day,
        menu.morningHour,
        menu.morningMinute,
      );
      if (morning.isAfter(now)) {
        final payload = jsonEncode({
          'type': 'meal_menu',
          'teamId': menu.teamId,
          'mode': 'morning',
          'dateKey': day.dateKey,
        });
        try {
          await _plugin.zonedSchedule(
            _morningBaseId + teamHash + i,
            'Öğlen yemek menüsü',
            '${day.label}: $food',
            morning,
            _details(),
            androidScheduleMode: mode,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
            payload: payload,
          );
        } catch (e) {
          debugPrint('[MealNotificationScheduler] morning schedule: $e');
        }
      }
    }
  }

  static Future<AndroidScheduleMode> _scheduleMode() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    final canExact = await android?.canScheduleExactNotifications() ?? false;
    if (canExact) {
      return AndroidScheduleMode.exactAllowWhileIdle;
    }
    // Exact yoksa yine de idle iken çalışsın (gecikebilir).
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  static Future<void> cancelForTeam(String teamId) async {
    if (kIsWeb || !Platform.isAndroid) return;
    final teamHash = teamId.hashCode.abs() % 1000;
    for (var i = 0; i < 14; i++) {
      await _plugin.cancel(_eveningBaseId + teamHash + i);
      await _plugin.cancel(_morningBaseId + teamHash + i);
    }
  }

  /// Uygulama açılışında / takım listesi yüklendiğinde tüm takımlar için planla.
  static Future<void> syncTeams(Iterable<String> teamIds) async {
    if (kIsWeb || !Platform.isAndroid) return;
    if (!await PushNotificationService.notificationsEnabled()) return;
    await ensureInitialized();

    for (final teamId in teamIds) {
      try {
        final menu = await MealMenuService().getMenu(teamId);
        if (menu != null && menu.published && menu.days.isNotEmpty) {
          await rescheduleForMenu(menu);
        } else {
          await cancelForTeam(teamId);
        }
      } catch (e) {
        debugPrint('[MealNotificationScheduler] sync $teamId: $e');
      }
    }
  }

  static NotificationDetails _details() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        PushNotificationService.channelId,
        PushNotificationService.channelName,
        channelDescription: 'Yemek menüsü hatırlatmaları',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(
          PushNotificationService.soundResource,
        ),
      ),
    );
  }
}
