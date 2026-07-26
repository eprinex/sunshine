import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/meal_menu/models/meal_menu_models.dart';

class MealMenuService {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  MealMenuService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  DocumentReference<Map<String, dynamic>> _doc(String teamId) => _db
      .collection('teams')
      .doc(teamId)
      .collection('meal_menu')
      .doc('current');

  Stream<TeamMealMenu?> watchMenu(String teamId) {
    return _doc(teamId).snapshots().map((snap) {
      if (!snap.exists) return null;
      return TeamMealMenu.fromFirestore(teamId, snap);
    });
  }

  Future<TeamMealMenu?> getMenu(String teamId) async {
    final snap = await _doc(teamId).get();
    if (!snap.exists) return null;
    return TeamMealMenu.fromFirestore(teamId, snap);
  }

  /// Taslak veya yayınlanmış menüyü kaydeder.
  Future<void> saveMenu(TeamMealMenu menu, {required bool publish}) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('Oturum gerekli');

    final payload = menu
        .copyWith(published: publish)
        .toFirestore(publishedBy: uid);

    // Yayınlanınca bildirim dedupe alanlarını sıfırlama — CF kendi yazar.
    await _doc(menu.teamId).set(payload, SetOptions(merge: true));
  }

  Future<void> unpublish(String teamId) async {
    await _doc(teamId).set({
      'published': false,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
