import 'package:cloud_firestore/cloud_firestore.dart';

enum FriendRequestStatus { pending, accepted, declined }

class FriendRequest {
  final String id;
  final String fromUid;
  final String toUid;
  final String fromDisplayName;
  final String? fromPhotoUrl;
  final String? fromUsername;
  final String toDisplayName;
  final FriendRequestStatus status;
  final DateTime? createdAt;

  const FriendRequest({
    required this.id,
    required this.fromUid,
    required this.toUid,
    required this.fromDisplayName,
    this.fromPhotoUrl,
    this.fromUsername,
    this.toDisplayName = '',
    required this.status,
    this.createdAt,
  });

  factory FriendRequest.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    final statusRaw = d['status'] as String? ?? 'pending';
    return FriendRequest(
      id: doc.id,
      fromUid: d['fromUid'] as String? ?? '',
      toUid: d['toUid'] as String? ?? '',
      fromDisplayName: d['fromDisplayName'] as String? ?? '',
      fromPhotoUrl: d['fromPhotoUrl'] as String?,
      fromUsername: d['fromUsername'] as String?,
      toDisplayName: d['toDisplayName'] as String? ?? '',
      status: FriendRequestStatus.values.firstWhere(
        (e) => e.name == statusRaw,
        orElse: () => FriendRequestStatus.pending,
      ),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class FriendEntry {
  final String uid;
  final String displayName;
  final String? photoUrl;
  final String? username;
  final DateTime? since;

  const FriendEntry({
    required this.uid,
    required this.displayName,
    this.photoUrl,
    this.username,
    this.since,
  });

  factory FriendEntry.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return FriendEntry(
      uid: doc.id,
      displayName: d['displayName'] as String? ?? '',
      photoUrl: d['photoUrl'] as String?,
      username: d['username'] as String?,
      since: (d['since'] as Timestamp?)?.toDate(),
    );
  }
}
