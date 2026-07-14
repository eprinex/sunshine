import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';

class SupportTicket {
  final String id;
  final String uid;
  final String? email;
  final String? displayName;
  final String? teamId;
  final String? teamName;
  final String subject;
  final String message;
  final String status; // open | replied | closed
  final String? adminReply;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? closedAt;

  const SupportTicket({
    required this.id,
    required this.uid,
    this.email,
    this.displayName,
    this.teamId,
    this.teamName,
    required this.subject,
    required this.message,
    required this.status,
    this.adminReply,
    this.createdAt,
    this.updatedAt,
    this.closedAt,
  });

  bool get isClosed => status == 'closed';
  bool get canReply => status == 'open' || status == 'replied';

  String get statusLabel {
    switch (status) {
      case 'closed':
        return 'Kapalı';
      case 'replied':
        return 'Yanıtlandı';
      default:
        return 'Açık';
    }
  }

  factory SupportTicket.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return SupportTicket(
      id: doc.id,
      uid: data['uid'] as String? ?? '',
      email: data['email'] as String?,
      displayName: data['displayName'] as String?,
      teamId: data['teamId'] as String?,
      teamName: data['teamName'] as String?,
      subject: data['subject'] as String? ?? 'Destek',
      message: data['message'] as String? ?? '',
      status: data['status'] as String? ?? 'open',
      adminReply: data['adminReply'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      closedAt: (data['closedAt'] as Timestamp?)?.toDate(),
    );
  }
}

class SupportTicketMessage {
  final String id;
  final String senderId;
  final String senderRole; // user | support
  final String? senderName;
  final String text;
  final DateTime? createdAt;

  const SupportTicketMessage({
    required this.id,
    required this.senderId,
    required this.senderRole,
    this.senderName,
    required this.text,
    this.createdAt,
  });

  bool get isSupport => senderRole == 'support';

  factory SupportTicketMessage.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return SupportTicketMessage(
      id: doc.id,
      senderId: data['senderId'] as String? ?? '',
      senderRole: data['senderRole'] as String? ?? 'user',
      senderName: data['senderName'] as String?,
      text: data['text'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// Destek talepleri — Firestore'a yazılır; admin panelinde görünür.
class SupportTicketService {
  SupportTicketService._();
  static final instance = SupportTicketService._();

  static const adminEmail = 'yusufseker.vg@gmail.com';

  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _tickets =>
      _firestore.collection('support_tickets');

  Stream<List<SupportTicket>> watchMyTickets() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(const []);
    return _tickets
        .where('uid', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final list =
          snap.docs.map((d) => SupportTicket.fromFirestore(d)).toList();
      list.sort((a, b) {
        final at = a.updatedAt ?? a.createdAt ?? DateTime(1970);
        final bt = b.updatedAt ?? b.createdAt ?? DateTime(1970);
        return bt.compareTo(at);
      });
      return list;
    });
  }

  Stream<SupportTicket?> watchTicket(String ticketId) {
    return _tickets.doc(ticketId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return SupportTicket.fromFirestore(doc);
    });
  }

  Stream<List<SupportTicketMessage>> watchMessages(String ticketId) {
    return _tickets
        .doc(ticketId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map(
          (snap) =>
              snap.docs.map((d) => SupportTicketMessage.fromFirestore(d)).toList(),
        );
  }

  Future<String> submitTicket({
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

    final ref = _tickets.doc();
    await ref.set({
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
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await ref.collection('messages').add({
      'senderId': user.uid,
      'senderRole': 'user',
      'senderName': user.displayName ?? 'Kullanıcı',
      'text': text,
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

    return ref.id;
  }

  Future<void> sendUserMessage(String ticketId, String text) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Giriş yapılmamış');
    final trimmed = text.trim();
    if (trimmed.isEmpty) throw Exception('Mesaj boş olamaz');

    final ticketRef = _tickets.doc(ticketId);
    final ticketSnap = await ticketRef.get();
    if (!ticketSnap.exists) throw Exception('Talep bulunamadı');
    final ticket = SupportTicket.fromFirestore(ticketSnap);
    if (ticket.uid != user.uid) throw Exception('Yetkisiz');
    if (!ticket.canReply) {
      throw Exception('Bu destek talebi kapatıldı. Yeni mesaj yazamazsınız.');
    }

    await ticketRef.collection('messages').add({
      'senderId': user.uid,
      'senderRole': 'user',
      'senderName': user.displayName ?? 'Kullanıcı',
      'text': trimmed,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await ticketRef.update({
      'updatedAt': FieldValue.serverTimestamp(),
      'status': 'open',
    });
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

    final ref = _tickets.doc();
    await ref.set({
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
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // Oturum yoksa mesaj alt koleksiyonu yazılamayabilir; ticket.message yeterli.
    try {
      await ref.collection('messages').add({
        'senderId': uid.isNotEmpty ? uid : 'locked',
        'senderRole': 'user',
        'senderName': displayName ?? app,
        'text': text,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  static bool _looksLikeEmail(String value) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
  }
}
