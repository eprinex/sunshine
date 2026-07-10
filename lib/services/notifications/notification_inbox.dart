import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppNotificationItem {
  final String id;
  final String title;
  final String body;
  final String? payload;
  final DateTime createdAt;
  final bool read;

  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    this.payload,
    required this.createdAt,
    this.read = false,
  });

  AppNotificationItem copyWith({bool? read}) => AppNotificationItem(
        id: id,
        title: title,
        body: body,
        payload: payload,
        createdAt: createdAt,
        read: read ?? this.read,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        if (payload != null) 'payload': payload,
        'createdAt': createdAt.toIso8601String(),
        'read': read,
      };

  factory AppNotificationItem.fromJson(Map<String, dynamic> json) =>
      AppNotificationItem(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        body: json['body'] as String? ?? '',
        payload: json['payload'] as String?,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        read: json['read'] as bool? ?? false,
      );
}

/// Persists in-app notification history for the hub bell icon.
class NotificationInbox {
  NotificationInbox._();

  static const _kKey = 'app_notification_inbox_v1';
  static const _maxItems = 50;

  static final ValueNotifier<List<AppNotificationItem>> items =
      ValueNotifier<List<AppNotificationItem>>(const []);

  static bool _loaded = false;

  static int get unreadCount =>
      items.value.where((e) => !e.read).length;

  static Future<void> ensureLoaded({bool force = false}) async {
    if (_loaded && !force) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kKey);
    if (raw == null || raw.isEmpty) {
      items.value = const [];
      _loaded = true;
      return;
    }
    try {
      final list = (jsonDecode(raw) as List<dynamic>)
          .map((e) => AppNotificationItem.fromJson(e as Map<String, dynamic>))
          .toList();
      items.value = list;
    } catch (_) {
      items.value = const [];
    }
    _loaded = true;
  }

  /// Arka planda gelen bildirimleri ana menüye yansıtmak için.
  static Future<void> refreshFromDisk() => ensureLoaded(force: true);

  static Future<void> add({
    required String title,
    required String body,
    String? payload,
    String? id,
  }) async {
    await ensureLoaded();
    final item = AppNotificationItem(
      id: id ??
          '${DateTime.now().millisecondsSinceEpoch}_${title.hashCode}',
      title: title,
      body: body,
      payload: payload,
      createdAt: DateTime.now(),
    );

    // Aynı id varsa güncelleme / atlama
    final existing = List<AppNotificationItem>.from(items.value);
    if (existing.any((e) => e.id == item.id)) return;

    existing.insert(0, item);
    while (existing.length > _maxItems) {
      existing.removeLast();
    }
    items.value = existing;
    await _persist(existing);
  }

  static Future<void> markRead(String id) async {
    await ensureLoaded();
    final updated = items.value
        .map((e) => e.id == id ? e.copyWith(read: true) : e)
        .toList();
    items.value = updated;
    await _persist(updated);
  }

  static Future<void> markAllRead() async {
    await ensureLoaded();
    final updated = items.value.map((e) => e.copyWith(read: true)).toList();
    items.value = updated;
    await _persist(updated);
  }

  static Future<void> clear() async {
    items.value = const [];
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kKey);
  }

  static Future<void> _persist(List<AppNotificationItem> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }
}
