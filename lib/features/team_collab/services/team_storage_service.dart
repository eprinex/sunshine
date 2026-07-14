import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:uuid/uuid.dart';

class TeamStorageService {
  final _storage = FirebaseStorage.instance;
  final _uuid = const Uuid();

  Future<String> uploadImage(String teamId, File file) async {
    final ext = file.path.split('.').last;
    final fileName = '${_uuid.v4()}.$ext';
    final ref = _storage.ref('teams/$teamId/images/$fileName');
    await ref.putFile(file);
    return await ref.getDownloadURL();
  }

  Future<String> uploadPdf(String teamId, File file) async {
    final fileName = '${_uuid.v4()}.pdf';
    final ref = _storage.ref('teams/$teamId/pdfs/$fileName');
    await ref.putFile(file);
    return await ref.getDownloadURL();
  }

  Future<String> uploadChatImage(String teamId, File file) async {
    final ext = file.path.split('.').last;
    final fileName = '${_uuid.v4()}.$ext';
    final ref = _storage.ref('teams/$teamId/chat_images/$fileName');
    await ref.putFile(file);
    return await ref.getDownloadURL();
  }
}
