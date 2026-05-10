import 'package:cloud_firestore/cloud_firestore.dart';

enum AuditOperation { create, read, update, delete, adminAction, auth }
enum AuditSeverity { info, warning, critical }

class AuditLog {
  final String id;
  final String userId;
  final String userRole;
  final String action;
  final AuditOperation operation;
  final AuditSeverity severity;
  final String resourceType; // örn: 'drawing', 'project', 'team'
  final String resourceId;
  final Map<String, dynamic> metadata;
  final String ipAddress;
  final DateTime timestamp;

  const AuditLog({
    required this.id,
    required this.userId,
    required this.userRole,
    required this.action,
    required this.operation,
    this.severity = AuditSeverity.info,
    required this.resourceType,
    required this.resourceId,
    this.metadata = const {},
    this.ipAddress = 'unknown',
    required this.timestamp,
  });

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'userRole': userRole,
      'action': action,
      'operation': operation.name,
      'severity': severity.name,
      'resourceType': resourceType,
      'resourceId': resourceId,
      'metadata': metadata,
      'ipAddress': ipAddress,
      'timestamp': Timestamp.fromDate(timestamp),
    };
  }
}
