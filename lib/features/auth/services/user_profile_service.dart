import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:sunshine_life_hub/firebase_options.dart';

class UserProfileService {
  static final _firestore = FirebaseFirestore.instance;
  static final _auth = FirebaseAuth.instance;
  static final _storage = FirebaseStorage.instanceFor(
    bucket: DefaultFirebaseOptions.currentPlatform.storageBucket,
  );

  static final usernamePattern = RegExp(r'^[a-zA-Z0-9_]{3,20}$');

  /// Auth + Firestore fotoğraf URL'sini güncelle.
  static Future<String?> updatePhotoUrl(String photoUrl) async {
    final user = _auth.currentUser;
    if (user == null) return 'Giriş yapılmamış';

    try {
      await user.updatePhotoURL(photoUrl);
      await user.reload();
      final current = _auth.currentUser ?? user;
      await _firestore.collection('users').doc(current.uid).set({
        'uid': current.uid,
        'photoUrl': photoUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return null;
    } catch (e) {
      return 'Fotoğraf güncellenemedi: $e';
    }
  }

  /// Galeri/kameradan seçilen dosyayı Storage'a yükle ve profil fotoğrafı yap.
  static Future<String?> uploadAndSetProfilePhoto(File file) async {
    final user = _auth.currentUser;
    if (user == null) return 'Giriş yapılmamış';

    try {
      final ref = _storage.ref('users/${user.uid}/photos/avatar.jpg');
      await ref.putFile(
        file,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      final url = await ref.getDownloadURL();
      return updatePhotoUrl(url);
    } catch (e) {
      return 'Fotoğraf yüklenemedi: $e';
    }
  }

  /// Google hesabındaki profil fotoğrafını kullan.
  static Future<String?> useGoogleProfilePhoto() async {
    final user = _auth.currentUser;
    if (user == null) return 'Giriş yapılmamış';

    String? googlePhoto;
    for (final p in user.providerData) {
      if (p.providerId == 'google.com') {
        googlePhoto = p.photoURL;
        break;
      }
    }
    googlePhoto ??= user.photoURL;
    if (googlePhoto == null || googlePhoto.isEmpty) {
      return 'Google profil fotoğrafı bulunamadı';
    }

    await syncProviderProfile(photoUrl: googlePhoto);
    return null;
  }

  /// Google (veya diğer provider) profilini Auth + Firestore ile senkronize et.
  ///
  /// Firebase Auth, Google hesap adı değişince displayName'i otomatik
  /// güncellemez; Firestore `users/{uid}` da Auth kopyasını tutar.
  /// Bu metod, taze provider verisini Auth profiline yazar ve Firestore'u günceller.
  static Future<void> syncProviderProfile({
    String? displayName,
    String? photoUrl,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;

    String? freshName = displayName?.trim();
    String? freshPhoto = photoUrl;

    if ((freshName == null || freshName.isEmpty) || freshPhoto == null) {
      for (final p in user.providerData) {
        if (p.providerId == 'google.com') {
          freshName ??= p.displayName?.trim();
          freshPhoto ??= p.photoURL;
          break;
        }
      }
    }

    freshName ??= user.displayName?.trim();
    freshPhoto ??= user.photoURL;

    try {
      final nameChanged =
          freshName != null &&
          freshName.isNotEmpty &&
          freshName != (user.displayName ?? '');
      final photoChanged =
          freshPhoto != null && freshPhoto != (user.photoURL ?? '');

      if (nameChanged) {
        await user.updateDisplayName(freshName);
      }
      if (photoChanged) {
        await user.updatePhotoURL(freshPhoto);
      }
      if (nameChanged || photoChanged) {
        await user.reload();
      }

      final current = _auth.currentUser ?? user;
      final name = (freshName != null && freshName.isNotEmpty)
          ? freshName
          : (current.displayName ?? '');
      final photo = freshPhoto ?? current.photoURL;

      await _firestore.collection('users').doc(current.uid).set({
        'uid': current.uid,
        'displayName': name,
        'displayNameLower': name.toLowerCase(),
        'email': current.email ?? '',
        'emailLower': (current.email ?? '').toLowerCase(),
        'photoUrl': photo,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      // Senkron hatası oturumu bozmasın
    }
  }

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

  static Future<String?> _getReservedUsernameForUid(String uid) async {
    try {
      final snap = await _firestore
          .collection('usernames')
          .where('uid', isEqualTo: uid)
          .limit(1)
          .get();
      if (snap.docs.isEmpty) return null;
      final data = snap.docs.first.data();
      final username = data['username'] as String?;
      final fallback = snap.docs.first.id;
      final resolved = (username == null || username.trim().isEmpty)
          ? fallback
          : username.trim();
      return resolved.isEmpty ? null : resolved;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> _usernameReservedByCurrentUser(
    String usernameLower,
    String uid,
  ) async {
    try {
      final doc = await _firestore.collection('usernames').doc(usernameLower).get();
      return doc.exists && doc.data()?['uid'] == uid;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _repairUserUsername({
    required String uid,
    required String username,
  }) async {
    try {
      await _firestore.collection('users').doc(uid).set({
        'uid': uid,
        'username': username,
        'usernameLower': username.toLowerCase(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  static Future<String?> getCurrentUsername() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;
    final username = await getUsername(uid);
    if (username != null && username.isNotEmpty) return username;

    // Uygulama verisi sıfırlandıktan sonra `users/{uid}` geç dolabilir.
    // Rezerve edilmiş kullanıcı adını `usernames` koleksiyonundan geri yükle.
    final reserved = await _getReservedUsernameForUid(uid);
    if (reserved != null && reserved.isNotEmpty) {
      await _repairUserUsername(uid: uid, username: reserved);
    }
    return reserved;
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
        final reservedByMe = await _usernameReservedByCurrentUser(
          usernameLower,
          user.uid,
        );
        if (reservedByMe) {
          await _repairUserUsername(uid: user.uid, username: username);
          return null;
        }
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
