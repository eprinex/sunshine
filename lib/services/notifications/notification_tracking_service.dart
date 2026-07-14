import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Admin kampanya bildirimleri — alındı / açıldı izleme.
class NotificationTrackingService {
  NotificationTrackingService._();
  static final instance = NotificationTrackingService._();

  static const _kLastUid = 'notif_tracking_last_uid';
  static const _kPendingReceived = 'notif_tracking_pending_received';
  static const _kPendingOpened = 'notif_tracking_pending_opened';

  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  /// Giriş sonrası / arka plan isolate için uid çözümle.
  Future<String?> resolveUid() async {
    final current = _auth.currentUser?.uid;
    if (current != null && current.isNotEmpty) {
      await _persistUid(current);
      return current;
    }

    // Auth state henüz yüklenmemiş olabilir (özellikle background isolate).
    try {
      final user = await _auth
          .authStateChanges()
          .first
          .timeout(const Duration(seconds: 5));
      final uid = user?.uid;
      if (uid != null && uid.isNotEmpty) {
        await _persistUid(uid);
        return uid;
      }
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kLastUid);
  }

  Future<void> _persistUid(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLastUid, uid);
  }

  /// Token kaydı / login sonrası çağır.
  Future<void> rememberUid(String? uid) async {
    if (uid == null || uid.isEmpty) return;
    await _persistUid(uid);
    await flushPending();
  }

  DocumentReference<Map<String, dynamic>>? _recipientRef(
    String campaignId,
    String uid,
  ) {
    if (campaignId.isEmpty || uid.isEmpty) return null;
    return _db
        .collection('notification_campaigns')
        .doc(campaignId)
        .collection('recipients')
        .doc(uid);
  }

  Future<void> markReceived(String? campaignId) async {
    final id = campaignId?.trim();
    if (id == null || id.isEmpty) return;

    final uid = await resolveUid();
    if (uid == null) {
      await _queuePending(_kPendingReceived, id);
      return;
    }

    final ok = await _writeReceived(id, uid);
    if (!ok) await _queuePending(_kPendingReceived, id);
  }

  Future<void> markOpened(String? campaignId, {String from = 'tap'}) async {
    final id = campaignId?.trim();
    if (id == null || id.isEmpty) return;

    final uid = await resolveUid();
    if (uid == null) {
      await _queuePending(_kPendingOpened, '$id|$from');
      return;
    }

    final ok = await _writeOpened(id, uid, from);
    if (!ok) await _queuePending(_kPendingOpened, '$id|$from');
  }

  Future<bool> _writeReceived(String campaignId, String uid) async {
    final ref = _recipientRef(campaignId, uid);
    if (ref == null) return false;

    try {
      var alreadyDone = false;
      var didUpdate = false;
      await _db.runTransaction((tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists) return;
        final status = snap.data()?['status'] as String?;
        if (status == 'opened' || status == 'received') {
          alreadyDone = true;
          return;
        }
        tx.update(ref, {
          'status': 'received',
          'receivedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        didUpdate = true;
      });

      if (alreadyDone) return true;
      if (!didUpdate) return false;

      await _db.collection('notification_user_stats').doc(uid).set({
        'totalReceived': FieldValue.increment(1),
        'lastReceivedAt': FieldValue.serverTimestamp(),
        'lastStatus': 'received',
        'lastCampaignId': campaignId,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      return true;
    } catch (e) {
      debugPrint('[NotificationTracking] markReceived failed: $e');
      return false;
    }
  }

  Future<bool> _writeOpened(String campaignId, String uid, String from) async {
    final ref = _recipientRef(campaignId, uid);
    if (ref == null) return false;

    try {
      var alreadyOpened = false;
      var countedReceived = false;
      var didUpdate = false;
      await _db.runTransaction((tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists) return;
        final data = snap.data()!;
        final status = data['status'] as String?;
        if (status == 'opened') {
          alreadyOpened = true;
          return;
        }
        countedReceived = data['receivedAt'] == null && status != 'received';
        final patch = <String, dynamic>{
          'status': 'opened',
          'openedAt': FieldValue.serverTimestamp(),
          'openedFrom': from,
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (data['receivedAt'] == null) {
          patch['receivedAt'] = FieldValue.serverTimestamp();
        }
        tx.update(ref, patch);
        didUpdate = true;
      });

      if (alreadyOpened) return true;
      if (!didUpdate) return false;

      await _db.collection('notification_user_stats').doc(uid).set({
        'totalOpened': FieldValue.increment(1),
        if (countedReceived) 'totalReceived': FieldValue.increment(1),
        'lastOpenedAt': FieldValue.serverTimestamp(),
        'lastStatus': 'opened',
        'lastCampaignId': campaignId,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      return true;
    } catch (e) {
      debugPrint('[NotificationTracking] markOpened failed: $e');
      return false;
    }
  }

  Future<void> _queuePending(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(key) ?? <String>[];
    if (!list.contains(value)) {
      list.add(value);
      // En fazla 30 bekleyen
      while (list.length > 30) {
        list.removeAt(0);
      }
      await prefs.setStringList(key, list);
    }
  }

  /// Auth hazır olunca kuyruktaki alındı/okundu kayıtlarını yazar.
  Future<void> flushPending() async {
    final uid = await resolveUid();
    if (uid == null) return;

    final prefs = await SharedPreferences.getInstance();
    final received = List<String>.from(
      prefs.getStringList(_kPendingReceived) ?? const [],
    );
    final opened = List<String>.from(
      prefs.getStringList(_kPendingOpened) ?? const [],
    );

    final remainingReceived = <String>[];
    for (final id in received) {
      final ok = await _writeReceived(id, uid);
      if (!ok) remainingReceived.add(id);
    }

    final remainingOpened = <String>[];
    for (final raw in opened) {
      final parts = raw.split('|');
      final id = parts.first;
      final from = parts.length > 1 ? parts.sublist(1).join('|') : 'tap';
      final ok = await _writeOpened(id, uid, from);
      if (!ok) remainingOpened.add(raw);
    }

    await prefs.setStringList(_kPendingReceived, remainingReceived);
    await prefs.setStringList(_kPendingOpened, remainingOpened);
  }

  static String? campaignIdFromMap(Map<String, dynamic> data) {
    final direct = data['campaignId']?.toString();
    if (direct != null && direct.isNotEmpty) return direct;
    final payload = data['payload'];
    if (payload is String && payload.contains('campaignId')) {
      final match =
          RegExp(r'"campaignId"\s*:\s*"([^"]+)"').firstMatch(payload);
      return match?.group(1);
    }
    return null;
  }
}
