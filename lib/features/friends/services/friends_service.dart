import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/auth/services/user_profile_service.dart';
import 'package:sunshine_life_hub/features/friends/models/friend_models.dart';

class FriendsService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get _uid => _auth.currentUser?.uid;

  CollectionReference<Map<String, dynamic>> get _requests =>
      _db.collection('friend_requests');

  CollectionReference<Map<String, dynamic>> _friendsList(String uid) =>
      _db.collection('friends').doc(uid).collection('list');

  Stream<List<FriendEntry>> watchFriends() {
    final uid = _uid;
    if (uid == null) return const Stream.empty();
    return _friendsList(uid).orderBy('displayNameLower').snapshots().map(
          (snap) => snap.docs.map(FriendEntry.fromFirestore).toList(),
        );
  }

  Stream<List<FriendRequest>> watchIncomingRequests() {
    final uid = _uid;
    if (uid == null) return const Stream.empty();
    return _requests
        .where('toUid', isEqualTo: uid)
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(FriendRequest.fromFirestore).toList());
  }

  Stream<List<FriendRequest>> watchOutgoingRequests() {
    final uid = _uid;
    if (uid == null) return const Stream.empty();
    return _requests
        .where('fromUid', isEqualTo: uid)
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(FriendRequest.fromFirestore).toList());
  }

  Future<bool> areFriends(String otherUid) async {
    final uid = _uid;
    if (uid == null) return false;
    final doc = await _friendsList(uid).doc(otherUid).get();
    return doc.exists;
  }

  /// null = başarı, aksi halde hata mesajı.
  Future<String?> sendRequestByUsername(String rawUsername) async {
    final user = _auth.currentUser;
    if (user == null) return 'Giriş yapılmamış';

    final profile = await UserProfileService.findByUsername(rawUsername);
    if (profile == null) return 'Kullanıcı bulunamadı';
    if (profile.uid == user.uid) return 'Kendinize istek gönderemezsiniz';

    if (await areFriends(profile.uid)) {
      return 'Zaten arkadaşsınız';
    }

    final existing = await _requests
        .where('fromUid', isEqualTo: user.uid)
        .where('toUid', isEqualTo: profile.uid)
        .where('status', isEqualTo: 'pending')
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) return 'İstek zaten gönderildi';

    final reverse = await _requests
        .where('fromUid', isEqualTo: profile.uid)
        .where('toUid', isEqualTo: user.uid)
        .where('status', isEqualTo: 'pending')
        .limit(1)
        .get();
    if (reverse.docs.isNotEmpty) {
      await acceptRequest(reverse.docs.first.id);
      return null;
    }

    final myUsername = await UserProfileService.getUsername(user.uid);
    await _requests.add({
      'fromUid': user.uid,
      'toUid': profile.uid,
      'fromDisplayName': user.displayName ?? '',
      'fromPhotoUrl': user.photoURL,
      'fromUsername': myUsername,
      'toDisplayName': profile.displayName,
      'toPhotoUrl': profile.photoUrl,
      'toUsername': profile.username,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
    return null;
  }

  Future<String?> acceptRequest(String requestId) async {
    final user = _auth.currentUser;
    if (user == null) return 'Giriş yapılmamış';

    final ref = _requests.doc(requestId);
    final snap = await ref.get();
    if (!snap.exists) return 'İstek bulunamadı';
    final data = snap.data()!;
    if (data['toUid'] != user.uid) return 'Bu isteği kabul edemezsiniz';
    if (data['status'] != 'pending') return 'İstek artık beklemede değil';

    final fromUid = data['fromUid'] as String;
    final fromDisplayName = data['fromDisplayName'] as String? ?? '';
    final fromPhotoUrl = data['fromPhotoUrl'] as String?;
    final fromUsername = data['fromUsername'] as String?;

    final myUsername = await UserProfileService.getUsername(user.uid);
    final batch = _db.batch();
    batch.update(ref, {
      'status': 'accepted',
      'respondedAt': FieldValue.serverTimestamp(),
    });
    batch.set(_friendsList(user.uid).doc(fromUid), {
      'displayName': fromDisplayName,
      'displayNameLower': fromDisplayName.toLowerCase(),
      'photoUrl': fromPhotoUrl,
      'username': fromUsername,
      'since': FieldValue.serverTimestamp(),
    });
    batch.set(_friendsList(fromUid).doc(user.uid), {
      'displayName': user.displayName ?? '',
      'displayNameLower': (user.displayName ?? '').toLowerCase(),
      'photoUrl': user.photoURL,
      'username': myUsername,
      'since': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    return null;
  }

  Future<String?> declineRequest(String requestId) async {
    final user = _auth.currentUser;
    if (user == null) return 'Giriş yapılmamış';
    final ref = _requests.doc(requestId);
    final snap = await ref.get();
    if (!snap.exists) return 'İstek bulunamadı';
    if (snap.data()?['toUid'] != user.uid) return 'Bu isteği reddedemezsiniz';
    await ref.update({
      'status': 'declined',
      'respondedAt': FieldValue.serverTimestamp(),
    });
    return null;
  }

  Future<String?> removeFriend(String friendUid) async {
    final uid = _uid;
    if (uid == null) return 'Giriş yapılmamış';
    final batch = _db.batch();
    batch.delete(_friendsList(uid).doc(friendUid));
    batch.delete(_friendsList(friendUid).doc(uid));
    await batch.commit();
    return null;
  }

  Future<List<String>> friendUids() async {
    final uid = _uid;
    if (uid == null) return [];
    final snap = await _friendsList(uid).get();
    return snap.docs.map((d) => d.id).toList();
  }
}
