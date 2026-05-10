import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/audit_log_model.dart';

class AuditService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final Uuid _uuid = const Uuid();

  /// Sistemde meydana gelen herhangi bir kritik değişikliği loglar
  Future<void> logAction({
    required String action,
    required AuditOperation operation,
    required String resourceType,
    required String resourceId,
    AuditSeverity severity = AuditSeverity.info,
    Map<String, dynamic> metadata = const {},
    String userRole = 'member',
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return; // İzinsiz girişleri loglamak için Cloud Functions kullanılmalıdır

      final log = AuditLog(
        id: _uuid.v4(),
        userId: user.uid,
        userRole: userRole,
        action: action,
        operation: operation,
        severity: severity,
        resourceType: resourceType,
        resourceId: resourceId,
        metadata: metadata,
        timestamp: DateTime.now(),
      );

      // Loglar asla silinmemeli veya değiştirilmemelidir. 
      // Firestore kuralları (Rules) üzerinden sadece 'create' (oluşturma) yetkisi verilmelidir.
      await _firestore.collection('audit_logs').doc(log.id).set(log.toFirestore());
      
      // Kritik işlemlerde ek güvenlik bildirimleri eklenebilir
      if (severity == AuditSeverity.critical) {
        _notifyAdmins(log);
      }
    } catch (e) {
      print('Audit logging failed: $e');
    }
  }

  void _notifyAdmins(AuditLog log) {
    // Burada kritik loglar için bir notification (Cloud Messaging) tablosuna kayıt atılır
    _firestore.collection('admin_notifications').add({
      'type': 'CRITICAL_AUDIT',
      'message': 'Kritik sistem işlemi: ${log.action}',
      'logId': log.id,
      'createdAt': FieldValue.serverTimestamp(),
      'isRead': false,
    });
  }

  /// Belirli bir kaynağa (örn: proje veya çizim) ait geçmiş hareketleri getirir
  Stream<List<AuditLog>> watchResourceAuditLogs(String resourceId) {
    return _firestore
        .collection('audit_logs')
        .where('resourceId', isEqualTo: resourceId)
        .orderBy('timestamp', descending: true)
        .limit(100)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
              final data = doc.data();
              return AuditLog(
                id: doc.id,
                userId: data['userId'] ?? '',
                userRole: data['userRole'] ?? '',
                action: data['action'] ?? '',
                operation: AuditOperation.values.firstWhere((e) => e.name == data['operation'], orElse: () => AuditOperation.update),
                severity: AuditSeverity.values.firstWhere((e) => e.name == data['severity'], orElse: () => AuditSeverity.info),
                resourceType: data['resourceType'] ?? '',
                resourceId: data['resourceId'] ?? '',
                metadata: data['metadata'] ?? {},
                ipAddress: data['ipAddress'] ?? 'unknown',
                timestamp: (data['timestamp'] as Timestamp).toDate(),
              );
            }).toList());
  }
}

final auditServiceProvider = Provider<AuditService>((ref) {
  return AuditService();
});
