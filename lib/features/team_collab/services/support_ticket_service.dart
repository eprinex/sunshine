import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';

/// Destek talepleri — Firestore'a yazılır; admin panelinde görünür.
/// İsteğe bağlı mailto ile admin e-postasına da gider.
class SupportTicketService {
  SupportTicketService._();
  static final instance = SupportTicketService._();

  static const adminEmail = 'yusufseker.vg@gmail.com';

  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  Future<void> submitTicket({
    required String message,
    String subject = 'Takım erişim desteği',
    String? teamId,
    String? teamName,
    bool openMailClient = true,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Giriş yapılmamış');

    final text = message.trim();
    if (text.isEmpty) throw Exception('Mesaj boş olamaz');

    await _firestore.collection('support_tickets').add({
      'uid': user.uid,
      'email': user.email,
      'displayName': user.displayName,
      'teamId': teamId,
      'teamName': teamName,
      'subject': subject,
      'message': text,
      'status': 'open',
      'source': 'app',
      'createdAt': FieldValue.serverTimestamp(),
    });

    if (openMailClient) {
      final uri = Uri(
        scheme: 'mailto',
        path: adminEmail,
        queryParameters: {
          'subject': subject,
          'body':
              'Kullanıcı: ${user.displayName ?? ''} (${user.email ?? user.uid})\n'
              'Takım: ${teamName ?? '-'} (${teamId ?? '-'})\n\n'
              '$text',
        },
      );
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      }
    }
  }

  /// Kilitli hesap — uygulama e-postası + iletişim e-postası + mesaj.
  Future<void> submitLockedAccountTicket({
    required String message,
    required String appEmail,
    required String contactEmail,
    String? displayName,
    String? knownUid,
  }) async {
    final text = message.trim();
    final app = appEmail.trim().toLowerCase();
    final contact = contactEmail.trim().toLowerCase();

    if (text.isEmpty) throw Exception('Mesaj boş olamaz');
    if (!_looksLikeEmail(app)) {
      throw Exception('Geçerli bir uygulama e-postası girin.');
    }
    if (!_looksLikeEmail(contact)) {
      throw Exception('Geçerli bir iletişim e-postası girin.');
    }

    String uid = knownUid?.trim() ?? '';
    if (uid.isEmpty) {
      try {
        final snap =
            await _firestore.collection('locked_accounts').doc(app).get();
        uid = (snap.data()?['uid'] as String?)?.trim() ?? '';
      } catch (_) {}
    }

    await _firestore.collection('support_tickets').add({
      'uid': uid,
      'email': app,
      'appEmail': app,
      'contactEmail': contact,
      'displayName': displayName,
      'subject': 'Kilitli hesap desteği',
      'message': text,
      'status': 'open',
      'source': 'locked_account',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static bool _looksLikeEmail(String value) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
  }
}
