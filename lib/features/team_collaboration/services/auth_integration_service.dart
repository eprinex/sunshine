import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/user_model.dart';
import 'package:sunshine_life_hub/features/auth/models/google_user_model.dart';

/// Firebase Authentication ile takım işbirliği sistemini entegre eden servis
class AuthIntegrationService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  AuthIntegrationService(this._firestore, this._auth);

  // ─── USER MANAGEMENT ────────────────────────────────────────────────────────

  /// Mevcut Google kullanıcısını takım işbirliği sistemine kaydeder
  Future<UserModel> registerUserForTeamCollaboration(GoogleUserModel googleUser) async {
    try {
      final firebaseUid = _auth.currentUser?.uid;
      if (firebaseUid == null) {
        throw Exception('Firebase oturumu yok');
      }
      final userRef = _firestore.collection('users').doc(firebaseUid);
      
      // Kullanıcı zaten var mı kontrol et
      final existingUser = await userRef.get();
      
      if (existingUser.exists) {
        // Mevcut kullanıcıyı güncelle
        await userRef.update({
          'displayName': googleUser.displayName,
          'photoUrl': googleUser.photoUrl,
          'lastSeen': FieldValue.serverTimestamp(),
          'isOnline': true,
        });
        
        return UserModel.fromFirestore(await userRef.get());
      } else {
        // Yeni kullanıcı oluştur
        final newUser = UserModel(
          uid: firebaseUid,
          email: googleUser.email,
          displayName: googleUser.displayName,
          photoUrl: googleUser.photoUrl,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          lastSeen: DateTime.now(),
          isOnline: true,
        );
        
        await userRef.set(newUser.toFirestore());
        return newUser;
      }
    } catch (e) {
      throw Exception('Kullanıcı kaydedilemedi: ${e.toString()}');
    }
  }

  /// Kullanıcının online durumunu günceller
  Future<void> updateUserOnlineStatus(String userId, bool isOnline) async {
    try {
      final userRef = _firestore.collection('users').doc(userId);
      
      await userRef.update({
        'isOnline': isOnline,
        'lastSeen': FieldValue.serverTimestamp(),
      });

      // Offline olduğunda presence temizle
      if (!isOnline) {
        await _clearUserPresence(userId);
      }
    } catch (e) {
      print('Online durum güncellenemedi: ${e.toString()}');
    }
  }

  /// Kullanıcının presence bilgilerini temizler
  Future<void> _clearUserPresence(String userId) async {
    try {
      // Tüm projelerdeki presence bilgilerini temizle
      final projectsSnapshot = await _firestore.collection('projects').get();
      
      final batch = _firestore.batch();
      
      for (final project in projectsSnapshot.docs) {
        final presenceRef = _firestore
            .collection('projects')
            .doc(project.id)
            .collection('presence')
            .doc(userId);
        
        batch.delete(presenceRef);
      }
      
      await batch.commit();
    } catch (e) {
      print('Presence temizlenemedi: ${e.toString()}');
    }
  }

  /// Kullanıcı profilini günceller
  Future<void> updateUserProfile({
    required String userId,
    String? displayName,
    String? photoUrl,
    String? department,
    String? title,
    Map<String, dynamic>? preferences,
  }) async {
    try {
      final userRef = _firestore.collection('users').doc(userId);
      
      final updates = <String, dynamic>{
        'lastSeen': FieldValue.serverTimestamp(),
      };
      
      if (displayName != null) updates['displayName'] = displayName;
      if (photoUrl != null) updates['photoUrl'] = photoUrl;
      if (department != null) updates['department'] = department;
      if (title != null) updates['title'] = title;
      if (preferences != null) updates['preferences'] = preferences;
      
      await userRef.update(updates);
    } catch (e) {
      throw Exception('Profil güncellenemedi: ${e.toString()}');
    }
  }

  // ─── SESSION MANAGEMENT ─────────────────────────────────────────────────────

  /// Kullanıcı oturumu başlatır
  Future<void> startUserSession(String userId) async {
    try {
      await updateUserOnlineStatus(userId, true);
      
      // Session tracking için
      await _firestore.collection('user_sessions').doc(userId).set({
        'userId': userId,
        'startTime': FieldValue.serverTimestamp(),
        'lastActivity': FieldValue.serverTimestamp(),
        'isActive': true,
      });
    } catch (e) {
      print('Session başlatılamadı: ${e.toString()}');
    }
  }

  /// Kullanıcı oturumunu sonlandırır
  Future<void> endUserSession(String userId) async {
    try {
      await updateUserOnlineStatus(userId, false);
      
      // Session'ı sonlandır
      await _firestore.collection('user_sessions').doc(userId).update({
        'endTime': FieldValue.serverTimestamp(),
        'isActive': false,
      });
    } catch (e) {
      print('Session sonlandırılamadı: ${e.toString()}');
    }
  }

  /// Session aktivitesini günceller
  Future<void> updateSessionActivity(String userId) async {
    try {
      await _firestore.collection('user_sessions').doc(userId).update({
        'lastActivity': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Session aktivitesi güncellenemedi: ${e.toString()}');
    }
  }

  // ─── TOKEN MANAGEMENT ───────────────────────────────────────────────────────

  /// Kullanıcının Firebase ID token'ını alır
  Future<String?> getCurrentUserIdToken() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;
      
      return await user.getIdToken();
    } catch (e) {
      print('ID token alınamadı: ${e.toString()}');
      return null;
    }
  }

  /// Token'ı yeniler
  Future<String?> refreshUserIdToken() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;
      
      return await user.getIdToken(true); // Force refresh
    } catch (e) {
      print('Token yenilenemedi: ${e.toString()}');
      return null;
    }
  }

  // ─── USER QUERIES ───────────────────────────────────────────────────────────

  /// Kullanıcıyı ID ile getirir
  Future<UserModel?> getUserById(String userId) async {
    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();
      
      if (userDoc.exists) {
        return UserModel.fromFirestore(userDoc);
      }
      return null;
    } catch (e) {
      print('Kullanıcı getirilemedi: ${e.toString()}');
      return null;
    }
  }

  /// Kullanıcıları email ile arar
  Future<List<UserModel>> searchUsersByEmail(String email) async {
    try {
      final usersQuery = await _firestore
          .collection('users')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();

      return usersQuery.docs
          .map((doc) => UserModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      print('Email ile arama başarısız: ${e.toString()}');
      return [];
    }
  }

  /// Kullanıcıları isim ile arar
  Future<List<UserModel>> searchUsersByName(String name) async {
    try {
      final usersQuery = await _firestore
          .collection('users')
          .where('displayName', isGreaterThanOrEqualTo: name)
          .where('displayName', isLessThan: name + 'z')
          .limit(20)
          .get();

      return usersQuery.docs
          .map((doc) => UserModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      print('İsim ile arama başarısız: ${e.toString()}');
      return [];
    }
  }

  /// Online kullanıcıları getirir
  Future<List<UserModel>> getOnlineUsers() async {
    try {
      final usersQuery = await _firestore
          .collection('users')
          .where('isOnline', isEqualTo: true)
          .orderBy('lastSeen', descending: true)
          .limit(50)
          .get();

      return usersQuery.docs
          .map((doc) => UserModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      print('Online kullanıcılar getirilemedi: ${e.toString()}');
      return [];
    }
  }

  // ─── CUSTOM CLAIMS INTEGRATION ──────────────────────────────────────────────

  /// Kullanıcının custom claims'lerini getirir
  Future<Map<String, dynamic>> getUserCustomClaims(String userId) async {
    try {
      final claimsDoc = await _firestore
          .collection('user_claims')
          .doc(userId)
          .get();

      if (claimsDoc.exists) {
        return claimsDoc.data() ?? {};
      }
      return {};
    } catch (e) {
      print('Custom claims getirilemedi: ${e.toString()}');
      return {};
    }
  }

  /// Kullanıcının takım rollerini getirir
  Future<Map<String, String>> getUserTeamRoles(String userId) async {
    try {
      final claims = await getUserCustomClaims(userId);
      final roles = <String, String>{};
      
      if (claims['teamCaptain'] == true && claims['teamId'] != null) {
        roles[claims['teamId']] = 'teamCaptain';
      }
      
      if (claims['admin'] == true && claims['teamId'] != null) {
        roles[claims['teamId']] = 'admin';
      }
      
      if (claims['teamMember'] == true && claims['teamId'] != null) {
        roles[claims['teamId']] = 'teamMember';
      }
      
      return roles;
    } catch (e) {
      print('Takım rolleri getirilemedi: ${e.toString()}');
      return {};
    }
  }

  // ─── UTILITY METHODS ────────────────────────────────────────────────────────

  /// Mevcut kullanıcının ID'sini getirir
  String? getCurrentUserId() {
    return _auth.currentUser?.uid;
  }

  /// Mevcut kullanıcının email'ini getirir
  String? getCurrentUserEmail() {
    return _auth.currentUser?.email;
  }

  /// Kullanıcının kimlik doğrulaması yapılmış mı kontrol eder
  bool isUserAuthenticated() {
    return _auth.currentUser != null;
  }

  /// Firebase Auth state değişikliklerini dinler
  Stream<User?> watchAuthStateChanges() {
    return _auth.authStateChanges();
  }

  /// Kullanıcı verilerini senkronize eder
  Future<void> syncUserData() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return;

      final userRef = _firestore.collection('users').doc(currentUser.uid);
      
      await userRef.update({
        'email': currentUser.email,
        'displayName': currentUser.displayName,
        'photoUrl': currentUser.photoURL,
        'lastSeen': FieldValue.serverTimestamp(),
        'isOnline': true,
      });
    } catch (e) {
      print('Kullanıcı verileri senkronize edilemedi: ${e.toString()}');
    }
  }
}

// Provider
final authIntegrationServiceProvider = Provider<AuthIntegrationService>((ref) {
  return AuthIntegrationService(
    FirebaseFirestore.instance,
    FirebaseAuth.instance,
  );
});

// Current user provider for team collaboration
final currentTeamUserProvider = FutureProvider<UserModel?>((ref) async {
  final authIntegrationService = ref.watch(authIntegrationServiceProvider);
  final userId = authIntegrationService.getCurrentUserId();
  
  if (userId == null) return null;
  
  return await authIntegrationService.getUserById(userId);
});

// Online users provider
final onlineUsersProvider = FutureProvider<List<UserModel>>((ref) async {
  final authIntegrationService = ref.watch(authIntegrationServiceProvider);
  return await authIntegrationService.getOnlineUsers();
});