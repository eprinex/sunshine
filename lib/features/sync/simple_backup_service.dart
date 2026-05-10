import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Basit ve Çalışan Yedekleme Servisi
/// 
/// Firestore kullanarak tüm verileri yedekler ve geri yükler
class SimpleBackupService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get _userId => _auth.currentUser?.uid;
  bool get isAuthenticated => _auth.currentUser != null;

  /// Tüm verileri yedekle
  Future<void> backupAllData(Map<String, dynamic> allData) async {
    if (!isAuthenticated || _userId == null) {
      throw Exception('Kullanıcı giriş yapmamış');
    }

    try {
      print('🔵 Firestore yazma başlıyor...');
      print('🔵 User ID: $_userId');
      print('🔵 Veri boyutu: ${allData.toString().length} karakter');
      
      await _firestore
          .collection('user_backups')
          .doc(_userId!)
          .set({
        'data': allData,
        'lastBackup': FieldValue.serverTimestamp(),
      });
      
      print('✅ Firestore yazma başarılı!');
    } catch (e) {
      print('❌ Firestore yazma hatası: $e');
      throw Exception('Yedekleme hatası: $e');
    }
  }

  /// Tüm verileri geri yükle
  Future<Map<String, dynamic>?> restoreAllData() async {
    if (!isAuthenticated || _userId == null) {
      throw Exception('Kullanıcı giriş yapmamış');
    }

    try {
      print('🔵 Firestore okuma başlıyor...');
      print('🔵 User ID: $_userId');
      
      final doc = await _firestore
          .collection('user_backups')
          .doc(_userId!)
          .get();

      print('🔵 Doküman var mı: ${doc.exists}');

      if (!doc.exists) {
        print('⚠️ Doküman bulunamadı');
        return null;
      }

      final data = doc.data();
      print('🔵 Doküman veri anahtarları: ${data?.keys}');
      
      final result = data?['data'] as Map<String, dynamic>?;
      print('✅ Firestore okuma başarılı!');
      
      return result;
    } catch (e) {
      print('❌ Firestore okuma hatası: $e');
      throw Exception('Geri yükleme hatası: $e');
    }
  }

  /// Son yedekleme zamanını al
  Future<DateTime?> getLastBackupTime() async {
    if (!isAuthenticated || _userId == null) return null;

    try {
      final doc = await _firestore
          .collection('user_backups')
          .doc(_userId!)
          .get();

      if (!doc.exists) return null;

      final data = doc.data();
      final timestamp = data?['lastBackup'] as Timestamp?;
      return timestamp?.toDate();
    } catch (e) {
      return null;
    }
  }

  /// Buluttaki verileri sil
  Future<void> deleteCloudData() async {
    if (!isAuthenticated || _userId == null) return;

    try {
      await _firestore.collection('user_backups').doc(_userId!).delete();
    } catch (e) {
      throw Exception('Silme hatası: $e');
    }
  }
}
