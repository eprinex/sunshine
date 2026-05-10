import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/team_action.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/team_management_service.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/audit_service.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/audit_log_model.dart';

class UndoHistoryService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final TeamManagementService _teamService;
  final AuditService _auditService;

  UndoHistoryService(this._firestore, this._auth, this._teamService, this._auditService);

  /// Çizim geçmişini Firestore'a kaydeder
  Future<void> saveChangeToHistory(DrawingChange change) async {
    try {
      final docRef = _firestore
          .collection('drawings')
          .doc(change.drawingId)
          .collection('history')
          .doc(change.id);

      final changeData = change.toMap();
      changeData['isUndone'] = false;

      await docRef.set(changeData);
    } catch (e) {
      throw Exception('Değişiklik geçmişe kaydedilemedi: $e');
    }
  }

  /// Belirli bir değişikliği geri alır (Sadece Takım Kaptanı yapabilir)
  Future<void> undoChange({
    required String drawingId,
    required String changeId,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Kullanıcı girişi yapılmamış');

    // Drawing ve Project üzerinden TeamID bulma
    final drawingDoc = await _firestore.collection('drawings').doc(drawingId).get();
    if (!drawingDoc.exists) throw Exception('Çizim bulunamadı');
    
    final projectId = drawingDoc.data()?['projectId'];
    if (projectId == null) throw Exception('Proje ID bulunamadı');

    final projectDoc = await _firestore.collection('projects').doc(projectId).get();
    if (!projectDoc.exists) throw Exception('Proje bulunamadı');
    
    final teamId = projectDoc.data()?['teamId'];
    if (teamId == null) throw Exception('Takım ID bulunamadı');

    // Takım kaptanı kontrolü
    final teamDoc = await _firestore.collection('teams').doc(teamId).get();
    if (!teamDoc.exists) throw Exception('Takım bulunamadı');
    final team = TeamModel.fromFirestore(teamDoc);

    if (!team.canUserPerformAction(user.uid, TeamAction.undoChanges)) {
      throw Exception('Bu işlem için takım kaptanı yetkisi gerekiyor');
    }

    final changeRef = _firestore
        .collection('drawings')
        .doc(drawingId)
        .collection('history')
        .doc(changeId);

    final changeDoc = await changeRef.get();
    if (!changeDoc.exists) throw Exception('Değişiklik bulunamadı');

    await changeRef.update({
      'isUndone': true,
      'undoneBy': user.uid,
      'undoneAt': FieldValue.serverTimestamp(),
    });

    // Basic team log
    await _teamService.logTeamAction(
      teamId: teamId,
      action: 'undo_change',
      userId: user.uid,
      details: {
        'drawingId': drawingId,
        'changeId': changeId,
        'type': 'individual',
      },
    );

    // Critical Audit log
    await _auditService.logAction(
      action: 'TEAM_CAPTAIN_UNDO',
      operation: AuditOperation.update,
      severity: AuditSeverity.warning,
      resourceType: 'drawing_history',
      resourceId: drawingId,
      userRole: 'Team_Captain',
      metadata: {
        'drawingId': drawingId,
        'changeId': changeId,
        'teamId': teamId,
        'type': 'individual_undo',
      },
    );
  }

  /// Bir kullanıcının belirli bir zamandan sonraki tüm değişikliklerini geri alır
  Future<List<DrawingChange>> undoBlockChanges({
    required String drawingId,
    required String targetUserId,
    required DateTime since,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Kullanıcı girişi yapılmamış');

    // Drawing ve Project üzerinden TeamID bulma
    final drawingDoc = await _firestore.collection('drawings').doc(drawingId).get();
    if (!drawingDoc.exists) throw Exception('Çizim bulunamadı');
    
    final projectId = drawingDoc.data()?['projectId'];
    if (projectId == null) throw Exception('Proje ID bulunamadı');

    final projectDoc = await _firestore.collection('projects').doc(projectId).get();
    if (!projectDoc.exists) throw Exception('Proje bulunamadı');
    
    final teamId = projectDoc.data()?['teamId'];
    if (teamId == null) throw Exception('Takım ID bulunamadı');

    // Takım kaptanı kontrolü
    final teamDoc = await _firestore.collection('teams').doc(teamId).get();
    if (!teamDoc.exists) throw Exception('Takım bulunamadı');
    final team = TeamModel.fromFirestore(teamDoc);

    if (!team.canUserPerformAction(user.uid, TeamAction.undoChanges)) {
      throw Exception('Bu işlem için takım kaptanı yetkisi gerekiyor');
    }

    final historyRef = _firestore
        .collection('drawings')
        .doc(drawingId)
        .collection('history');

    final querySnapshot = await historyRef
        .where('userId', isEqualTo: targetUserId)
        .where('isUndone', isEqualTo: false)
        .where('timestamp', isGreaterThanOrEqualTo: since.millisecondsSinceEpoch)
        .orderBy('timestamp', descending: true)
        .get();

    final batch = _firestore.batch();
    final undoneChanges = <DrawingChange>[];

    for (var doc in querySnapshot.docs) {
      batch.update(doc.reference, {
        'isUndone': true,
        'undoneBy': user.uid,
        'undoneAt': FieldValue.serverTimestamp(),
      });
      undoneChanges.add(DrawingChange.fromMap(doc.data()));
    }

    await batch.commit();

    // Basic team log
    await _teamService.logTeamAction(
      teamId: teamId,
      action: 'undo_block_changes',
      userId: user.uid,
      details: {
        'drawingId': drawingId,
        'targetUserId': targetUserId,
        'since': since.toIso8601String(),
        'undoneCount': undoneChanges.length,
        'type': 'block',
      },
    );

    // Critical Audit log
    await _auditService.logAction(
      action: 'TEAM_CAPTAIN_BLOCK_UNDO',
      operation: AuditOperation.update,
      severity: AuditSeverity.critical,
      resourceType: 'drawing_history',
      resourceId: drawingId,
      userRole: 'Team_Captain',
      metadata: {
        'drawingId': drawingId,
        'targetUserId': targetUserId,
        'since': since.toIso8601String(),
        'undoneCount': undoneChanges.length,
        'teamId': teamId,
        'type': 'block_undo',
      },
    );

    return undoneChanges;
  }
}

// Provider
final undoHistoryServiceProvider = Provider<UndoHistoryService>((ref) {
  return UndoHistoryService(
    FirebaseFirestore.instance,
    FirebaseAuth.instance,
    ref.read(teamManagementServiceProvider),
    ref.read(auditServiceProvider),
  );
});
