import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserProfileService {
  static final _firestore = FirebaseFirestore.instance;
  static final _auth = FirebaseAuth.instance;

  static final usernamePattern = RegExp(r'^[a-zA-Z0-9_]{3,20}$');

  /// Kullanıcı @ ile yazarsa temizle.
  static String normalizeUsername(String raw) {
    var s = raw.trim();
    if (s.startsWith('@')) s = s.substring(1).trim();
    return s;
  }

  static Future<String?> getUsername(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (!doc.exists) return null;
      final username = doc.data()?['username'] as String?;
      if (username == null || username.trim().isEmpty) return null;
      return username.trim();
    } catch (_) {
      return null;
    }
  }

  static Future<String?> getCurrentUsername() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;
    return getUsername(uid);
  }

  /// null = başarı, aksi halde hata mesajı.
  static Future<String?> setUsername(String rawUsername) async {
    final user = _auth.currentUser;
    if (user == null) return 'Giriş yapılmamış';

    final username = normalizeUsername(rawUsername);
    final usernameLower = username.toLowerCase();

    if (!usernamePattern.hasMatch(username)) {
      return 'Kullanıcı adı 3-20 karakter olmalı (harf, rakam, _)';
    }

    try {
      await _firestore.runTransaction((tx) async {
        final usernameRef =
            _firestore.collection('usernames').doc(usernameLower);
        final userRef = _firestore.collection('users').doc(user.uid);

        final existingSnap = await tx.get(usernameRef);
        if (existingSnap.exists) {
          final ownerUid = existingSnap.data()?['uid'] as String?;
          if (ownerUid != null && ownerUid != user.uid) {
            throw StateError('Bu kullanıcı adı zaten alınmış');
          }
        }

        final currentDoc = await tx.get(userRef);
        final oldLower = currentDoc.data()?['usernameLower'] as String?;
        if (oldLower != null &&
            oldLower != usernameLower &&
            oldLower.isNotEmpty) {
          tx.delete(_firestore.collection('usernames').doc(oldLower));
        }

        tx.set(usernameRef, {
          'uid': user.uid,
          'username': username,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.set(
          userRef,
          {
            'uid': user.uid,
            'username': username,
            'usernameLower': usernameLower,
            'displayName': user.displayName ?? '',
            'displayNameLower': (user.displayName ?? '').toLowerCase(),
            'email': user.email ?? '',
            'emailLower': (user.email ?? '').toLowerCase(),
            'photoUrl': user.photoURL,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      });

      // Doğrula
      final saved = await getUsername(user.uid);
      if (saved == null || saved.toLowerCase() != usernameLower) {
        return 'Kayıt doğrulanamadı. İnternet bağlantınızı kontrol edip tekrar deneyin.';
      }
      return null;
    } on StateError catch (e) {
      return e.message;
    } catch (e) {
      return 'Kullanıcı adı kaydedilemedi: $e';
    }
  }

  static Future<UserProfile?> findByUsername(String username) async {
    final usernameLower = normalizeUsername(username).toLowerCase();
    if (usernameLower.length < 3) return null;

    try {
      final usernameDoc =
          await _firestore.collection('usernames').doc(usernameLower).get();
      if (!usernameDoc.exists) return null;

      final uid = usernameDoc.data()?['uid'] as String?;
      if (uid == null) return null;

      final userDoc = await _firestore.collection('users').doc(uid).get();
      if (!userDoc.exists) return null;

      return UserProfile.fromFirestore(userDoc);
    } catch (_) {
      return null;
    }
  }
}

class UserProfile {
  final String uid;
  final String displayName;
  final String email;
  final String? photoUrl;
  final String? username;

  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    this.photoUrl,
    this.username,
  });

  factory UserProfile.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return UserProfile(
      uid: doc.id,
      displayName: d['displayName'] ?? '',
      email: d['email'] ?? '',
      photoUrl: d['photoUrl'],
      username: d['username'] as String?,
    );
  }
}
