import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kilitli hesap bilgisi — giriş ekranında destek için saklanır.
class LockedAccountInfo {
  const LockedAccountInfo({
    required this.uid,
    this.email,
    this.displayName,
  });

  final String uid;
  final String? email;
  final String? displayName;

  bool get hasIdentity => uid.isNotEmpty;
}

/// Kilitli / iptal hesapları uygulamada hemen düşürür.
class AccountAccessService {
  AccountAccessService._();

  static const _lockedFlag = 'account_locked';
  static const _lockedUid = 'account_locked_uid';
  static const _lockedEmail = 'account_locked_email';
  static const _lockedName = 'account_locked_name';

  /// true = oturum geçerli; false = çıkış yapıldı (hesap kilitli / geçersiz).
  static Future<bool> ensureActive() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;

    try {
      final doc =
          await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      if (doc.data()?['accountDisabled'] == true) {
        await _signOutDisabled(user);
        return false;
      }

      await user.reload();
      final refreshed = FirebaseAuth.instance.currentUser;
      if (refreshed == null) {
        await _signOutDisabled(user);
        return false;
      }

      await refreshed.getIdToken(true);
      return true;
    } on FirebaseAuthException catch (e) {
      if (_isDisabledCode(e.code)) {
        final current = FirebaseAuth.instance.currentUser;
        if (current != null) {
          await _signOutDisabled(current);
        } else {
          await markLocked();
        }
        return false;
      }
      rethrow;
    } catch (_) {
      return true;
    }
  }

  static bool _isDisabledCode(String code) {
    return code == 'user-disabled' ||
        code == 'user-token-expired' ||
        code == 'invalid-user-token' ||
        code == 'user-not-found';
  }

  static Future<void> _signOutDisabled(User user) async {
    await saveLockedIdentity(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
    );
    await FirebaseAuth.instance.signOut();
  }

  static Future<void> saveLockedIdentity({
    required String uid,
    String? email,
    String? displayName,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_lockedFlag, true);
    await prefs.setString(_lockedUid, uid);
    if (email != null && email.isNotEmpty) {
      await prefs.setString(_lockedEmail, email);
    }
    if (displayName != null && displayName.isNotEmpty) {
      await prefs.setString(_lockedName, displayName);
    }
  }

  /// Giriş denemesinde user-disabled — Google e-postasından kimliği bul.
  static Future<bool> markLockedFromEmail(String email, {String? displayName}) async {
    final emailLower = email.trim().toLowerCase();
    if (emailLower.isEmpty) {
      await markLocked();
      return false;
    }

    try {
      final snap = await FirebaseFirestore.instance
          .collection('locked_accounts')
          .doc(emailLower)
          .get();
      final uid = snap.data()?['uid'] as String?;
      if (uid != null && uid.isNotEmpty) {
        await saveLockedIdentity(
          uid: uid,
          email: email,
          displayName: displayName,
        );
        return true;
      }
    } catch (_) {}

    await markLocked();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lockedEmail, email);
    if (displayName != null) {
      await prefs.setString(_lockedName, displayName);
    }
    return false;
  }

  static Future<void> markLocked() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_lockedFlag, true);
  }

  /// Giriş ekranında kalıcı kilit durumu (silinmez; başarılı girişte temizlenir).
  static Future<bool> isLocked() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_lockedFlag) == true;
  }

  static Future<LockedAccountInfo?> lockedInfo() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_lockedFlag) != true) return null;
    final uid = prefs.getString(_lockedUid) ?? '';
    return LockedAccountInfo(
      uid: uid,
      email: prefs.getString(_lockedEmail),
      displayName: prefs.getString(_lockedName),
    );
  }

  static Future<void> clearLockedState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_lockedFlag);
    await prefs.remove(_lockedUid);
    await prefs.remove(_lockedEmail);
    await prefs.remove(_lockedName);
  }
}
