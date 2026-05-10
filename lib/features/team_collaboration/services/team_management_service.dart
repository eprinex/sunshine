import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/user_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/team_member_info.dart' as team_member;

class TeamManagementService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  TeamManagementService(this._firestore, this._auth);

  // ─── TEAM CRUD OPERATIONS ──────────────────────────────────────────────────

  /// Takım oluşturur
  Future<TeamModel> createTeam(TeamModel team) async {
    try {
      // Firestore'a kaydet
      final docRef = await _firestore.collection('teams').add(team.toFirestore());
      
      // ID ile birlikte döndür
      final createdTeam = team.copyWith(id: docRef.id);
      
      // Custom Claims güncelle (Team_Captain için)
      await _updateUserCustomClaims(team.teamCaptainId, {
        'teamCaptain': true,
        'teamId': docRef.id,
      });

      // Admin'ler için custom claims
      for (final adminId in team.adminIds) {
        await _updateUserCustomClaims(adminId, {
          'admin': true,
          'teamId': docRef.id,
        });
      }

      return createdTeam;
    } catch (e) {
      throw Exception('Takım oluşturulamadı: ${e.toString()}');
    }
  }

  /// Takım günceller
  Future<void> updateTeam(String teamId, Map<String, dynamic> updates) async {
    try {
      await _firestore.collection('teams').doc(teamId).update(updates);
    } catch (e) {
      throw Exception('Takım güncellenemedi: ${e.toString()}');
    }
  }

  /// Takım siler
  Future<void> deleteTeam(String teamId) async {
    try {
      // İlgili tüm verileri sil
      final batch = _firestore.batch();
      
      // Takımı sil
      batch.delete(_firestore.collection('teams').doc(teamId));
      
      // İlgili projeleri sil
      final projects = await _firestore
          .collection('projects')
          .where('teamId', isEqualTo: teamId)
          .get();
      
      for (final project in projects.docs) {
        batch.delete(project.reference);
      }
      
      // İlgili çizimleri sil
      final drawings = await _firestore
          .collection('drawings')
          .where('projectId', whereIn: projects.docs.map((p) => p.id).toList())
          .get();
      
      for (final drawing in drawings.docs) {
        batch.delete(drawing.reference);
      }
      
      await batch.commit();
    } catch (e) {
      throw Exception('Takım silinemedi: ${e.toString()}');
    }
  }

  /// Kullanıcının takımlarını getirir
  Future<List<TeamModel>> getUserTeams(String userId) async {
    try {
      final teamsQuery = await _firestore
          .collection('teams')
          .where('teamCaptainId', isEqualTo: userId)
          .get();

      final adminTeamsQuery = await _firestore
          .collection('teams')
          .where('adminIds', arrayContains: userId)
          .get();

      final memberTeamsQuery = await _firestore
          .collection('teams')
          .where('memberIds', arrayContains: userId)
          .get();

      final allTeamDocs = <QueryDocumentSnapshot<Map<String, dynamic>>>[
        ...teamsQuery.docs,
        ...adminTeamsQuery.docs,
        ...memberTeamsQuery.docs,
      ];

      // Duplicate'ları kaldır
      final uniqueTeams = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
      for (final doc in allTeamDocs) {
        uniqueTeams[doc.id] = doc;
      }

      return uniqueTeams.values
          .map((doc) => TeamModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Takımlar getirilemedi: ${e.toString()}');
    }
  }

  /// Mevcut kullanıcıları getirir
  Future<List<UserModel>> getAvailableUsers() async {
    try {
      final usersQuery = await _firestore
          .collection('users')
          .orderBy('displayName')
          .limit(50) // Performans için limit
          .get();

      return usersQuery.docs
          .map((doc) => UserModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Kullanıcılar getirilemedi: ${e.toString()}');
    }
  }

  /// Kullanıcı arar
  Future<List<UserModel>> searchUsers(String query) async {
    try {
      if (query.isEmpty) return [];

      final usersQuery = await _firestore
          .collection('users')
          .where('displayName', isGreaterThanOrEqualTo: query)
          .where('displayName', isLessThan: query + 'z')
          .limit(20)
          .get();

      return usersQuery.docs
          .map((doc) => UserModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Kullanıcı araması başarısız: ${e.toString()}');
    }
  }

  // ─── ROLE MANAGEMENT ────────────────────────────────────────────────────────

  /// Kullanıcıya rol atar
  Future<void> assignUserRole(String teamId, String userId, UserRole role) async {
    try {
      final teamRef = _firestore.collection('teams').doc(teamId);
      final teamDoc = await teamRef.get();
      
      if (!teamDoc.exists) {
        throw Exception('Takım bulunamadı');
      }

      final team = TeamModel.fromFirestore(teamDoc);
      
      // Mevcut rolü kaldır
      List<String> adminIds = List.from(team.adminIds);
      List<String> memberIds = List.from(team.memberIds);
      
      adminIds.remove(userId);
      memberIds.remove(userId);

      // Yeni rolü ekle
      switch (role) {
        case UserRole.admin:
          adminIds.add(userId);
          break;
        case UserRole.teamMember:
          memberIds.add(userId);
          break;
        case UserRole.teamCaptain:
          // Team_Captain değişikliği ayrı method ile yapılır
          throw Exception('Team_Captain rolü transfer method ile yapılmalıdır');
      }

      // Güncelle
      await teamRef.update({
        'adminIds': adminIds,
        'memberIds': memberIds,
      });

      // Custom Claims güncelle
      await _updateUserCustomClaims(userId, {
        'admin': role == UserRole.admin,
        'teamMember': role == UserRole.teamMember,
        'teamId': teamId,
      });

    } catch (e) {
      throw Exception('Rol atanamadı: ${e.toString()}');
    }
  }

  /// Team_Captain rolünü transfer eder
  Future<void> transferCaptainRole(String teamId, String newCaptainId) async {
    try {
      final teamRef = _firestore.collection('teams').doc(teamId);
      final teamDoc = await teamRef.get();
      
      if (!teamDoc.exists) {
        throw Exception('Takım bulunamadı');
      }

      final team = TeamModel.fromFirestore(teamDoc);
      final oldCaptainId = team.teamCaptainId;

      // Yeni kaptanı admin listesinden çıkar
      List<String> adminIds = List.from(team.adminIds);
      List<String> memberIds = List.from(team.memberIds);
      
      adminIds.remove(newCaptainId);
      memberIds.remove(newCaptainId);

      // Eski kaptanı admin yap
      if (!adminIds.contains(oldCaptainId)) {
        adminIds.add(oldCaptainId);
      }

      // Güncelle
      await teamRef.update({
        'teamCaptainId': newCaptainId,
        'adminIds': adminIds,
        'memberIds': memberIds,
      });

      // Custom Claims güncelle
      await _updateUserCustomClaims(newCaptainId, {
        'teamCaptain': true,
        'admin': false,
        'teamId': teamId,
      });

      await _updateUserCustomClaims(oldCaptainId, {
        'teamCaptain': false,
        'admin': true,
        'teamId': teamId,
      });

    } catch (e) {
      throw Exception('Kaptan rolü transfer edilemedi: ${e.toString()}');
    }
  }

  /// Kullanıcıyı takımdan çıkarır
  Future<void> removeUserFromTeam(String teamId, String userId) async {
    try {
      final teamRef = _firestore.collection('teams').doc(teamId);
      final teamDoc = await teamRef.get();
      
      if (!teamDoc.exists) {
        throw Exception('Takım bulunamadı');
      }

      final team = TeamModel.fromFirestore(teamDoc);
      
      // Listelerden çıkar
      List<String> adminIds = List.from(team.adminIds);
      List<String> memberIds = List.from(team.memberIds);
      
      adminIds.remove(userId);
      memberIds.remove(userId);

      // Güncelle
      await teamRef.update({
        'adminIds': adminIds,
        'memberIds': memberIds,
      });

      // Custom Claims temizle
      await _updateUserCustomClaims(userId, {
        'teamCaptain': false,
        'admin': false,
        'teamMember': false,
        'teamId': null,
      });

    } catch (e) {
      throw Exception('Kullanıcı takımdan çıkarılamadı: ${e.toString()}');
    }
  }

  // ─── AUDIT LOGGING ──────────────────────────────────────────────────────────

  /// Takım işlemlerini loglar
  Future<void> logTeamAction({
    required String teamId,
    required String action,
    required String userId,
    required Map<String, dynamic> details,
  }) async {
    try {
      await _firestore.collection('audit_logs').add({
        'teamId': teamId,
        'action': action,
        'userId': userId,
        'details': details,
        'timestamp': FieldValue.serverTimestamp(),
        'ipAddress': 'mobile_app', // Mobile app için
      });
    } catch (e) {
      // Audit log hatası ana işlemi etkilemez
      print('Audit log hatası: ${e.toString()}');
    }
  }

  // ─── HELPER METHODS ─────────────────────────────────────────────────────────

  /// Custom Claims günceller (Firebase Cloud Functions gerektirir)
  Future<void> _updateUserCustomClaims(String userId, Map<String, dynamic> claims) async {
    try {
      // Bu gerçek implementasyonda Firebase Cloud Functions ile yapılacak
      // Şimdilik local bir koleksiyon kullanıyoruz
      await _firestore.collection('user_claims').doc(userId).set(claims, SetOptions(merge: true));
    } catch (e) {
      print('Custom claims güncellenemedi: ${e.toString()}');
    }
  }

  /// Takım istatistiklerini getirir
  Future<Map<String, dynamic>> getTeamStats(String teamId) async {
    try {
      // Proje sayısı
      final projectsQuery = await _firestore
          .collection('projects')
          .where('teamId', isEqualTo: teamId)
          .get();

      // Aktif çizim sayısı
      final drawingsQuery = await _firestore
          .collection('drawings')
          .where('projectId', whereIn: projectsQuery.docs.map((p) => p.id).toList())
          .get();

      // Son aktivite
      final recentActivity = await _firestore
          .collection('audit_logs')
          .where('teamId', isEqualTo: teamId)
          .orderBy('timestamp', descending: true)
          .limit(10)
          .get();

      return {
        'projectCount': projectsQuery.docs.length,
        'drawingCount': drawingsQuery.docs.length,
        'recentActivityCount': recentActivity.docs.length,
        'lastActivity': recentActivity.docs.isNotEmpty 
            ? recentActivity.docs.first.data()['timestamp']
            : null,
      };
    } catch (e) {
      throw Exception('Takım istatistikleri getirilemedi: ${e.toString()}');
    }
  }

  /// Takım üyelerinin detaylı bilgilerini getirir
  Future<List<TeamMemberInfo>> getTeamMembersInfo(String teamId) async {
    try {
      final teamDoc = await _firestore.collection('teams').doc(teamId).get();
      if (!teamDoc.exists) {
        throw Exception('Takım bulunamadı');
      }

      final team = TeamModel.fromFirestore(teamDoc);
      final allMemberIds = [
        team.teamCaptainId,
        ...team.adminIds,
        ...team.memberIds,
      ];

      final memberInfos = <TeamMemberInfo>[];

      for (final memberId in allMemberIds) {
        try {
          final userDoc = await _firestore.collection('users').doc(memberId).get();
          if (userDoc.exists) {
            final user = UserModel.fromFirestore(userDoc);
            final role = team.getUserRole(memberId);
            
            memberInfos.add(TeamMemberInfo.fromUser(
              user,
              role.name,
              team.createdAt, // Gerçek implementasyonda ayrı takip edilecek
            ));
          }
        } catch (e) {
          print('Üye bilgisi alınamadı ($memberId): ${e.toString()}');
        }
      }

      return memberInfos;
    } catch (e) {
      throw Exception('Takım üye bilgileri getirilemedi: ${e.toString()}');
    }
  }
}

// Provider
final teamManagementServiceProvider = Provider<TeamManagementService>((ref) {
  return TeamManagementService(
    FirebaseFirestore.instance,
    FirebaseAuth.instance,
  );
});