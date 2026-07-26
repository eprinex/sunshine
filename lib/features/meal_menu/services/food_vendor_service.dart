import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:sunshine_life_hub/features/meal_menu/models/external_food_order_models.dart';

class FoodVendorService {
  final FirebaseFirestore _db;

  FoodVendorService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _col(String teamId) => _db
      .collection('teams')
      .doc(teamId)
      .collection('food_vendors');

  Stream<List<FoodVendor>> watchVendors(String teamId) {
    return _col(teamId).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => FoodVendor.fromMap(d.id, d.data()))
          .toList()
        ..sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      return list;
    });
  }

  Future<void> upsert({
    required String teamId,
    String? id,
    required String name,
    required String phone,
    String? note,
  }) async {
    final trimmedName = name.trim();
    final trimmedPhone = phone.trim();
    if (trimmedName.isEmpty) throw Exception('Firma adı gerekli');
    if (trimmedPhone.isEmpty) throw Exception('Telefon gerekli');

    final data = FoodVendor(
      id: id ?? '',
      name: trimmedName,
      phone: trimmedPhone,
      note: note?.trim(),
    ).toMap();

    if (id == null || id.isEmpty) {
      await _col(teamId).add(data);
    } else {
      await _col(teamId).doc(id).set(data, SetOptions(merge: true));
    }
  }

  Future<void> delete({required String teamId, required String id}) async {
    await _col(teamId).doc(id).delete();
  }
}
