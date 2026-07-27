import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/meal_menu/models/external_food_order_models.dart';

class ExternalFoodOrderService {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  ExternalFoodOrderService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  DocumentReference<Map<String, dynamic>> _orderDoc(
    String teamId,
    String dateKey,
  ) =>
      _db
          .collection('teams')
          .doc(teamId)
          .collection('external_food_orders')
          .doc(dateKey);

  CollectionReference<Map<String, dynamic>> _participants(
    String teamId,
    String dateKey,
  ) =>
      _orderDoc(teamId, dateKey).collection('participants');

  CollectionReference<Map<String, dynamic>> _ordersCol(String teamId) =>
      _db.collection('teams').doc(teamId).collection('external_food_orders');

  Stream<ExternalFoodOrder?> watchOpenOrder(String teamId) {
    return _ordersCol(teamId)
        .where('status', isEqualTo: ExternalOrderStatus.open.name)
        .limit(5)
        .snapshots()
        .asyncMap((snap) async {
      QueryDocumentSnapshot<Map<String, dynamic>>? doc;
      for (final d in snap.docs) {
        if (d.data()['firmOrdered'] != true) {
          doc = d;
          break;
        }
      }
      if (doc == null) return null;
      final partSnap = await _participants(teamId, doc.id).get();
      final parts = partSnap.docs
          .map((d) => OrderParticipant.fromMap(d.id, d.data()))
          .toList();
      return ExternalFoodOrder.fromFirestore(
        teamId: teamId,
        dateKey: doc.id,
        doc: doc,
        participants: parts,
      );
    });
  }

  Future<ExternalFoodOrder?> findOpenOrder(String teamId) async {
    final snap = await _ordersCol(teamId)
        .where('status', isEqualTo: ExternalOrderStatus.open.name)
        .limit(5)
        .get();
    for (final doc in snap.docs) {
      if (doc.data()['firmOrdered'] == true) continue;
      return ExternalFoodOrder.fromFirestore(
        teamId: teamId,
        dateKey: doc.id,
        doc: doc,
      );
    }
    return null;
  }

  Stream<ExternalFoodOrder?> watchOrderLive(String teamId, String dateKey) {
    return _orderDoc(teamId, dateKey).snapshots().asyncExpand((orderSnap) {
      if (!orderSnap.exists) {
        return Stream<ExternalFoodOrder?>.value(null);
      }
      return _participants(teamId, dateKey).snapshots().map((partSnap) {
        final parts = partSnap.docs
            .map((d) => OrderParticipant.fromMap(d.id, d.data()))
            .toList()
          ..sort((a, b) => a.displayName.compareTo(b.displayName));
        return ExternalFoodOrder.fromFirestore(
          teamId: teamId,
          dateKey: dateKey,
          doc: orderSnap,
          participants: parts,
        );
      });
    });
  }

  String _organizerDisplayName() {
    final user = _auth.currentUser;
    final name = user?.displayName?.trim();
    if (name != null && name.isNotEmpty) return name;
    return user?.email ?? 'Üye';
  }

  Future<ExternalFoodOrder> createDraft({
    required String teamId,
    required String dateKey,
    required String organizerName,
    List<CatalogItem>? catalogFromPrevious,
    String? ibanFromPrevious,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('Oturum gerekli');

    final open = await findOpenOrder(teamId);
    if (open != null) {
      throw Exception(
        'Takımda zaten açık bir talep var (${open.dateKey}). '
        'Önce ona katılın veya organizatör kapatsın.',
      );
    }

    final existing = await _orderDoc(teamId, dateKey).get();
    if (existing.exists) {
      final data = existing.data() ?? {};
      final status = data['status'] as String?;
      // Kapalı talep — aynı organizatör yeni taslak açabilir.
      if (status == ExternalOrderStatus.closed.name &&
          data['organizerUid'] == uid) {
        await _resetClosedToDraft(
          teamId: teamId,
          dateKey: dateKey,
          organizerName: organizerName,
          catalogFromPrevious: catalogFromPrevious,
          ibanFromPrevious: ibanFromPrevious,
        );
      } else if (status == ExternalOrderStatus.draft.name &&
          data['organizerUid'] == uid) {
        // Zaten taslak — dokunma.
      } else {
        throw Exception('Bu gün için zaten bir talep var — açıp katılın');
      }
    } else {
      final catalog = catalogFromPrevious ?? ExternalFoodOrder.defaultCatalog();
      await _orderDoc(teamId, dateKey).set({
        'status': ExternalOrderStatus.draft.name,
        'organizerUid': uid,
        'organizerName': organizerName,
        'iban': ibanFromPrevious ?? '',
        'firmOrdered': false,
        'catalog': catalog.map((e) => e.toMap()).toList(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    final snap = await _orderDoc(teamId, dateKey).get();
    return ExternalFoodOrder.fromFirestore(
      teamId: teamId,
      dateKey: dateKey,
      doc: snap,
    );
  }

  Future<void> _resetClosedToDraft({
    required String teamId,
    required String dateKey,
    required String organizerName,
    List<CatalogItem>? catalogFromPrevious,
    String? ibanFromPrevious,
  }) async {
    final parts = await _participants(teamId, dateKey).get();
    final batch = _db.batch();
    for (final d in parts.docs) {
      batch.delete(d.reference);
    }
    final catalog = catalogFromPrevious ?? ExternalFoodOrder.defaultCatalog();
    batch.set(
      _orderDoc(teamId, dateKey),
      {
        'status': ExternalOrderStatus.draft.name,
        'organizerName': organizerName,
        'iban': ibanFromPrevious ?? '',
        'firmOrdered': false,
        'catalog': catalog.map((e) => e.toMap()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  /// Taslak yoksa oluşturur; kaydet/aç işlemleri buna güvenir.
  Future<void> _ensureDraftExists({
    required String teamId,
    required String dateKey,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('Oturum gerekli');

    final snap = await _orderDoc(teamId, dateKey).get();
    if (!snap.exists) {
      await createDraft(
        teamId: teamId,
        dateKey: dateKey,
        organizerName: _organizerDisplayName(),
      );
      return;
    }

    final data = snap.data() ?? {};
    if (data['organizerUid'] != uid) {
      throw Exception('Sadece talep sahibi düzenleyebilir');
    }
  }

  Future<void> saveCatalog({
    required String teamId,
    required String dateKey,
    required List<CatalogItem> catalog,
    required String iban,
  }) async {
    await _ensureDraftExists(teamId: teamId, dateKey: dateKey);
    await _orderDoc(teamId, dateKey).set({
      'catalog': ExternalFoodOrder.normalizeCatalog(catalog)
          .map((e) => e.toMap())
          .toList(),
      'iban': iban.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Talebi aç — IBAN şart değil (sipariş verildikten sonra paylaşılır).
  Future<void> saveAndOpen({
    required String teamId,
    required String dateKey,
    required List<CatalogItem> catalog,
    String iban = '',
  }) async {
    await _ensureDraftExists(teamId: teamId, dateKey: dateKey);

    final normalized = ExternalFoodOrder.normalizeCatalog(catalog);
    final priced = normalized.where((c) => c.hasAnyPrice).toList();
    if (priced.isEmpty) {
      throw Exception(
        'En az bir ürüne fiyat girin. Fiyat girilmeyen ürünler listede görünmez.',
      );
    }

    final open = await findOpenOrder(teamId);
    if (open != null && open.dateKey != dateKey) {
      throw Exception(
        'Takımda başka bir açık talep var (${open.dateKey}). '
        'Önce onu kapatın veya iptal edin.',
      );
    }

    final uid = _auth.currentUser!.uid;
    await _orderDoc(teamId, dateKey).set({
      'catalog': normalized.map((e) => e.toMap()).toList(),
      'iban': iban.trim(),
      'firmOrdered': false,
      'status': ExternalOrderStatus.open.name,
      'organizerUid': uid,
      'organizerName': _organizerDisplayName(),
      'updatedAt': FieldValue.serverTimestamp(),
      'openedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> closeToDraft({
    required String teamId,
    required String dateKey,
  }) async {
    await _assertOrganizer(teamId, dateKey);
    await _orderDoc(teamId, dateKey).set({
      'status': ExternalOrderStatus.draft.name,
      'firmOrdered': false,
      'updatedAt': FieldValue.serverTimestamp(),
      'lastClosedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> cancelAndDelete({
    required String teamId,
    required String dateKey,
  }) async {
    await _assertOrganizer(teamId, dateKey);
    final parts = await _participants(teamId, dateKey).get();
    final batch = _db.batch();
    for (final d in parts.docs) {
      batch.delete(d.reference);
    }
    batch.delete(_orderDoc(teamId, dateKey));
    await batch.commit();
  }

  Future<void> updateIban({
    required String teamId,
    required String dateKey,
    required String iban,
    String ibanHolderName = '',
  }) async {
    await _assertOrganizer(teamId, dateKey);
    await _orderDoc(teamId, dateKey).set({
      'iban': iban.trim(),
      'ibanHolderName': ibanHolderName.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Firmaya sipariş verildi: fiyatları kilitle + IBAN paylaş.
  Future<void> markFirmOrdered({
    required String teamId,
    required String dateKey,
    String? iban,
    String? ibanHolderName,
  }) async {
    await _assertOrganizer(teamId, dateKey);
    final snap = await _orderDoc(teamId, dateKey).get();
    if (!snap.exists) throw Exception('Talep yok');
    final data = snap.data() ?? {};
    if (data['status'] != ExternalOrderStatus.open.name) {
      throw Exception('Talep açık olmalı');
    }
    if (data['firmOrdered'] == true) {
      throw Exception('Sipariş zaten kilitli');
    }

    final resolvedIban = (iban ?? data['iban'] as String? ?? '').trim();
    final resolvedHolder =
        (ibanHolderName ?? data['ibanHolderName'] as String? ?? '').trim();
    if (resolvedIban.isEmpty) {
      throw Exception('IBAN girin (hesap numarası boş olamaz).');
    }
    if (resolvedHolder.isEmpty) {
      throw Exception('IBAN hesap sahibi ad soyad girin.');
    }

    // Önce siparişi kilitle + IBAN yaz + talebi kapat
    // (yeni gün için yeni talep açılabilir; eski sipariş görüntülenmeye devam eder).
    await _orderDoc(teamId, dateKey).set({
      'iban': resolvedIban,
      'ibanHolderName': resolvedHolder,
      'firmOrdered': true,
      'firmOrderedAt': FieldValue.serverTimestamp(),
      'status': ExternalOrderStatus.closed.name,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // Sonra katılımcı kotalarını kilitle (hata olsa bile IBAN paylaşılmış olur).
    try {
      final partSnap = await _participants(teamId, dateKey).get();
      final parts = partSnap.docs
          .map((d) => OrderParticipant.fromMap(d.id, d.data()))
          .toList();
      final order = ExternalFoodOrder.fromFirestore(
        teamId: teamId,
        dateKey: dateKey,
        doc: snap,
        participants: parts,
      );

      final batch = _db.batch();
      var ops = 0;
      for (final p in parts.where((e) => e.isComplete)) {
        final q = order.quoteFor(p);
        batch.set(
          _participants(teamId, dateKey).doc(p.uid),
          {
            'lockedFood': q.food,
            'lockedAyran': q.ayran,
            'lockedColaShare': q.colaShare,
            'lockedTotal': q.total,
            'lockedColaCount': q.colaCount,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
        ops++;
      }
      if (ops > 0) await batch.commit();
    } catch (_) {
      // Kilit yazımı başarısız olsa da firmOrdered + IBAN zaten yazıldı.
    }
  }

  /// Takımda olmayan kişi için organizatör sipariş ekler.
  Future<void> addGuestParticipant({
    required String teamId,
    required String dateKey,
    required OrderParticipant participant,
  }) async {
    await _assertOrganizer(teamId, dateKey);
    final snap = await _orderDoc(teamId, dateKey).get();
    if (!snap.exists) throw Exception('Talep yok');
    final data = snap.data() ?? {};
    if (data['status'] != ExternalOrderStatus.open.name) {
      throw Exception('Talep açık olmalı');
    }
    if (data['firmOrdered'] == true) {
      throw Exception('Firma siparişi verildi — yeni ekleme yok.');
    }
    final name = participant.displayName.trim();
    if (name.isEmpty) throw Exception('Misafir adı soyadı girin');
    if (participant.foodItemId == null || participant.foodItemId!.isEmpty) {
      throw Exception('Yemek seçin');
    }
    final id = participant.uid.startsWith('guest_')
        ? participant.uid
        : OrderParticipant.newGuestId();
    final guest = OrderParticipant(
      uid: id,
      displayName: name,
      foodItemId: participant.foodItemId,
      ekmekSize: participant.ekmekSize,
      ayranSize: participant.ayranSize,
      wantsCola: participant.wantsCola,
      paymentMethod: participant.paymentMethod,
      paid: participant.paid,
      isGuest: true,
    );
    await _participants(teamId, dateKey)
        .doc(id)
        .set(guest.toMap(), SetOptions(merge: true));
  }

  Future<void> upsertParticipation({
    required String teamId,
    required String dateKey,
    required OrderParticipant participant,
  }) async {
    final snap = await _orderDoc(teamId, dateKey).get();
    if (!snap.exists) throw Exception('Talep yok');
    final data = snap.data() ?? {};
    if (data['status'] != ExternalOrderStatus.open.name) {
      throw Exception('Talep kapalı / taslak — katılım alınmıyor');
    }
    if (data['firmOrdered'] == true) {
      throw Exception(
        'Firma siparişi verildi — siparişler kilitli, güncelleme yok.',
      );
    }
    if (participant.foodItemId == null || participant.foodItemId!.isEmpty) {
      throw Exception('Yemek seçin');
    }
    await _participants(teamId, dateKey)
        .doc(participant.uid)
        .set(participant.toMap(), SetOptions(merge: true));
  }

  Future<void> leaveOrder({
    required String teamId,
    required String dateKey,
    required String uid,
  }) async {
    final snap = await _orderDoc(teamId, dateKey).get();
    if (snap.data()?['firmOrdered'] == true) {
      throw Exception('Firma siparişi verildi — çıkılamaz');
    }
    await _participants(teamId, dateKey).doc(uid).delete();
  }

  Future<void> setPaid({
    required String teamId,
    required String dateKey,
    required String uid,
    required bool paid,
  }) async {
    await _assertOrganizer(teamId, dateKey);
    await _participants(teamId, dateKey).doc(uid).set({
      'paid': paid,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _assertOrganizer(String teamId, String dateKey) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('Oturum gerekli');
    final snap = await _orderDoc(teamId, dateKey).get();
    if (!snap.exists) throw Exception('Talep yok');
    if (snap.data()?['organizerUid'] != uid) {
      throw Exception('Sadece talep sahibi düzenleyebilir');
    }
  }
}
