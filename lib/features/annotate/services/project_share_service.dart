import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/folder_model.dart';
import 'package:sunshine_life_hub/features/annotate/folder_storage_service.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_folder_item.dart';
import 'package:sunshine_life_hub/features/team_collab/services/team_folder_service.dart';
import 'package:sunshine_life_hub/features/team_collab/services/team_storage_service.dart';

/// Kullanıcılar arası proje paylaşım servisi.
class ProjectShareService {
  static final _firestore = FirebaseFirestore.instance;
  static final _storage = FirebaseStorage.instance;
  static final _auth = FirebaseAuth.instance;

  static String? get _currentUid => _auth.currentUser?.uid;

  // ─── KULLANICI KAYIT ──────────────────────────────────────────────────────

  /// Kullanıcı profilini Firestore'a kaydet (aranabilir olması için).
  /// Giriş yapıldığında ve uygulama açılışında çağrılır.
  ///
  /// [displayName]/[photoUrl] verilirse Auth'taki eski değer yerine bunlar yazılır
  /// (Google hesap adı değişince Auth güncellenmeyebilir).
  static Future<String?> registerCurrentUser({
    String? displayName,
    String? photoUrl,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return 'Giriş yapılmamış';
    try {
      final name = (displayName != null && displayName.trim().isNotEmpty)
          ? displayName.trim()
          : (user.displayName ?? '');
      final photo = photoUrl ?? user.photoURL;
      await _firestore.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'displayName': name,
        'displayNameLower': name.toLowerCase(),
        'email': user.email ?? '',
        'emailLower': (user.email ?? '').toLowerCase(),
        'photoUrl': photo,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return null; // başarılı
    } catch (e) {
      return 'Kayıt hatası: $e';
    }
  }

  // ─── KULLANICI ARAMA ──────────────────────────────────────────────────────

  /// İsim veya e-posta ile kullanıcı ara.
  /// Index gerektirmez - client-side filtreleme yapar.
  static Future<SearchResult> searchUsers(String query) async {
    final q = query.trim().toLowerCase();
    if (q.length < 2) return SearchResult.empty();

    try {
      // Tüm kullanıcıları çek (max 200), client-side filtrele
      // Bu yöntem index gerektirmez
      final snapshot = await _firestore
          .collection('users')
          .limit(200)
          .get();

      final users = snapshot.docs
          .where((doc) => doc.id != _currentUid) // Kendini gösterme
          .map((doc) => ShareableUser.fromFirestore(doc))
          .where((user) =>
              user.displayName.toLowerCase().contains(q) ||
              user.email.toLowerCase().contains(q) ||
              (user.username?.toLowerCase().contains(q) ?? false))
          .toList();

      return SearchResult.success(users);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return SearchResult.error(
          'Erişim reddedildi.\n'
          'Firebase Console → Firestore → Kurallar bölümünden\n'
          'users koleksiyonu için okuma iznini kontrol edin.',
        );
      }
      return SearchResult.error('Firebase hatası: ${e.message}');
    } catch (e) {
      return SearchResult.error('Arama hatası: $e');
    }
  }

  // ─── PROJE PAYLAŞ ─────────────────────────────────────────────────────────

  static Future<ShareResult> shareProject({
    required ProjectItem project,
    required List<Annotation> annotations,
    required String targetUserId,
    String? message,
  }) async {
    if (_currentUid == null) {
      return ShareResult.error('Giriş yapmanız gerekiyor');
    }

    try {
      final shareId = _firestore.collection('shared_projects').doc().id;

      final projectData = {
        'id': project.id,
        'name': project.name,
        'type': project.type.name,
        'createdAt': project.createdAt.toIso8601String(),
        'description': project.description,
      };

      final annotationsData = annotations.map((a) => a.toJson()).toList();

      // Resimli / PDF proje ise resmi Storage'a yükle
      String? imageStorageUrl;
      if ((project.type == ProjectType.image || project.type == ProjectType.pdf) &&
          project.imagePath != null) {
        final imageFile = File(project.imagePath!);
        if (await imageFile.exists()) {
          final ref = _storage.ref('shared_projects/$shareId/image.jpg');
          await ref.putFile(imageFile);
          imageStorageUrl = await ref.getDownloadURL();
        }
      }

      await _firestore.collection('shared_projects').doc(shareId).set({
        'shareId': shareId,
        'fromUserId': _currentUid,
        'fromUserName': _auth.currentUser?.displayName ?? 'Bilinmeyen',
        'fromUserPhoto': _auth.currentUser?.photoURL,
        'toUserId': targetUserId,
        'project': projectData,
        'annotations': annotationsData,
        'imageUrl': imageStorageUrl,
        'message': message,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      return ShareResult.success(shareId);
    } on FirebaseException catch (e) {
      return ShareResult.error('Firebase hatası: ${e.message}');
    } catch (e) {
      return ShareResult.error('Paylaşım başarısız: $e');
    }
  }

  // ─── GELEN PAYLAŞIMLAR ────────────────────────────────────────────────────

  static Stream<List<SharedProjectItem>> getIncomingShares() {
    if (_currentUid == null) return Stream.value([]);
    return _firestore
        .collection('shared_projects')
        .where('toUserId', isEqualTo: _currentUid)
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .handleError((_) => [])
        .map((snap) =>
            snap.docs.map((d) => SharedProjectItem.fromFirestore(d)).toList());
  }

  static Stream<List<SharedProjectItem>> getOutgoingShares() {
    if (_currentUid == null) return Stream.value([]);
    return _firestore
        .collection('shared_projects')
        .where('fromUserId', isEqualTo: _currentUid)
        .orderBy('createdAt', descending: true)
        .limit(20)
        .snapshots()
        .handleError((_) => [])
        .map((snap) =>
            snap.docs.map((d) => SharedProjectItem.fromFirestore(d)).toList());
  }

  /// Paylaşımı kabul et - projeyi hem AnnotationStorage hem FolderStorage'a kaydet
  static Future<bool> acceptShare(
    SharedProjectItem share,
    AnnotationStorageService storage,
  ) async {
    try {
      final projectId = 'shared_${share.shareId}';
      final projectName = '${share.projectName} (${share.fromUserName})';

      // 1. Resimli / PDF proje ise Storage'dan resmi indir
      String? localImagePath;
      if ((share.projectType == ProjectType.image ||
              share.projectType == ProjectType.pdf) &&
          share.imageUrl != null) {
        localImagePath = await _downloadImage(share.imageUrl!, projectId);
      }

      // 2. Annotation'ları AnnotationStorageService'e kaydet
      final project = ProjectItem(
        id: projectId,
        name: projectName,
        type: share.projectType,
        imagePath: localImagePath,
        createdAt: DateTime.now(),
        description: 'Paylaşan: ${share.fromUserName}',
      );

      final annotations = share.annotations
          .map((a) => Annotation.fromJson(a as Map<String, dynamic>))
          .toList();

      await storage.saveProject(project, annotations);

      // 3. FolderStorageService'e kaydet - proje listesinde görünsün
      final folderService = FolderStorageService();
      final items = await folderService.loadAll();
      final folderItemId = 'fi_$projectId';

      final folderItem = FolderItem(
        id: folderItemId,
        name: projectName,
        type: share.projectType == ProjectType.pdf
            ? FolderItemType.pdf
            : share.projectType == ProjectType.image
                ? FolderItemType.image
                : FolderItemType.canvas,
        parentId: null,
        createdAt: DateTime.now(),
        projectId: projectId,
        imagePath: localImagePath, // İndirilen resim yolu
      );

      items[folderItemId] = folderItem;
      await folderService.saveAll(items);

      // 4. Yerel kopya hazır — buluttaki paylaşım kopyasını sil (doc + Storage)
      await _purgeShare(share.shareId, fallbackStatus: 'accepted');

      return true;
    } catch (e) {
      return false;
    }
  }

  /// Paylaşım Storage + Firestore doc temizliği.
  /// Doc silinemezse [fallbackStatus] ile güncellenir (inbox pending kalmasın).
  static Future<void> _purgeShare(
    String shareId, {
    String fallbackStatus = 'rejected',
  }) async {
    try {
      final folderRef = _storage.ref('shared_projects/$shareId');
      try {
        final listed = await folderRef.listAll();
        for (final item in listed.items) {
          try {
            await item.delete();
          } catch (_) {}
        }
        for (final prefix in listed.prefixes) {
          try {
            final nested = await prefix.listAll();
            for (final item in nested.items) {
              try {
                await item.delete();
              } catch (_) {}
            }
          } catch (_) {}
        }
      } catch (_) {
        try {
          await _storage.ref('shared_projects/$shareId/image.jpg').delete();
        } catch (_) {}
      }

      try {
        await _firestore.collection('shared_projects').doc(shareId).delete();
      } catch (_) {
        await _firestore
            .collection('shared_projects')
            .doc(shareId)
            .update({'status': fallbackStatus});
      }
    } catch (_) {
      try {
        await _firestore
            .collection('shared_projects')
            .doc(shareId)
            .update({'status': fallbackStatus});
      } catch (_) {}
    }
  }

  /// Storage'dan resmi indir ve yerel dosyaya kaydet
  static Future<String?> _downloadImage(String url, String projectId) async {
    try {
      // path_provider yerine doğrudan Storage ref'ten indir
      final ref = _storage.refFromURL(url);
      
      // Geçici dizine kaydet
      final tempDir = await _getTempDir();
      final localPath = '$tempDir/${projectId}_image.jpg';
      final localFile = File(localPath);
      
      await ref.writeToFile(localFile);
      return localPath;
    } catch (e) {
      // URL'den HTTP ile dene
      try {
        return await _downloadImageFromUrl(url, projectId);
      } catch (_) {
        return null;
      }
    }
  }

  static Future<String> _getTempDir() async {
    // path_provider import olmadan geçici dizin
    final dir = Directory.systemTemp;
    final appDir = Directory('${dir.path}/sunshine_shared');
    if (!await appDir.exists()) {
      await appDir.create(recursive: true);
    }
    return appDir.path;
  }

  static Future<String?> _downloadImageFromUrl(String url, String projectId) async {
    // HTTP ile indir
    final uri = Uri.parse(url);
    final client = HttpClient();
    try {
      final request = await client.getUrl(uri);
      final response = await request.close();
      
      final tempDir = await _getTempDir();
      final localPath = '$tempDir/${projectId}_image.jpg';
      final localFile = File(localPath);
      
      final bytes = await response.fold<List<int>>(
        [],
        (prev, element) => prev..addAll(element),
      );
      await localFile.writeAsBytes(bytes);
      return localPath;
    } finally {
      client.close();
    }
  }

  static Future<void> rejectShare(String shareId) async {
    // Reddedilen paylaşımın Storage + Firestore kopyasını da temizle
    await _purgeShare(shareId, fallbackStatus: 'rejected');
  }

  static Stream<int> getPendingShareCount() {
    if (_currentUid == null) return Stream.value(0);
    return _firestore
        .collection('shared_projects')
        .where('toUserId', isEqualTo: _currentUid)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .handleError((_) => null)
        .map((s) => s.docs.length);
  }

  /// Yerel projeyi üye olunan takıma kopyalar (klasör + proje + ölçümler).
  static Future<ShareResult> shareProjectToTeam({
    required ProjectItem project,
    required List<Annotation> annotations,
    required String teamId,
    String? parentFolderId,
  }) async {
    if (_currentUid == null) {
      return ShareResult.error('Giriş yapmanız gerekiyor');
    }

    try {
      final storage = TeamStorageService();
      String? imageUrl;
      String? pdfUrl;

      if ((project.type == ProjectType.image || project.type == ProjectType.pdf) &&
          project.imagePath != null) {
        final imageFile = File(project.imagePath!);
        if (await imageFile.exists()) {
          imageUrl = await storage.uploadImage(teamId, imageFile);
        }
      }

      if (project.type == ProjectType.pdf && project.pdfPath != null) {
        final pdfFile = File(project.pdfPath!);
        if (await pdfFile.exists()) {
          pdfUrl = await storage.uploadPdf(teamId, pdfFile);
        }
      }

      final folderService = TeamFolderService();
      final TeamFolderItem item;
      if (project.type == ProjectType.pdf) {
        if (imageUrl == null) {
          return ShareResult.error('PDF görüntüsü bulunamadı');
        }
        item = await folderService.createPdfProject(
          teamId: teamId,
          name: project.name,
          imageUrl: imageUrl,
          pdfUrl: pdfUrl,
          pageIndex: project.pdfPageIndex ?? 0,
          pageCount: project.pdfPageCount,
          parentId: parentFolderId,
        );
      } else if (project.type == ProjectType.image) {
        if (imageUrl == null) {
          return ShareResult.error('Proje görseli bulunamadı');
        }
        item = await folderService.createImageProject(
          teamId: teamId,
          name: project.name,
          imageUrl: imageUrl,
          parentId: parentFolderId,
        );
      } else {
        item = await folderService.createCanvasProject(
          teamId: teamId,
          name: project.name,
          parentId: parentFolderId,
        );
      }

      if (item.projectId != null && annotations.isNotEmpty) {
        await folderService.saveProjectAnnotations(
          teamId,
          item.projectId!,
          annotations.map((a) => a.toJson()).toList(),
        );
      }

      return ShareResult.success(item.id);
    } on FirebaseException catch (e) {
      return ShareResult.error('Firebase hatası: ${e.message}');
    } catch (e) {
      return ShareResult.error('Takıma paylaşım başarısız: $e');
    }
  }
}

// ─── ARAMA SONUCU ─────────────────────────────────────────────────────────

class SearchResult {
  final List<ShareableUser> users;
  final String? error;
  final bool isEmpty;

  const SearchResult._({
    this.users = const [],
    this.error,
    this.isEmpty = false,
  });

  factory SearchResult.success(List<ShareableUser> users) =>
      SearchResult._(users: users);

  factory SearchResult.empty() => const SearchResult._(isEmpty: true);

  factory SearchResult.error(String message) =>
      SearchResult._(error: message);

  bool get hasError => error != null;
  bool get hasResults => users.isNotEmpty;
}

// ─── MODELLER ─────────────────────────────────────────────────────────────

class ShareableUser {
  final String uid;
  final String displayName;
  final String email;
  final String? photoUrl;
  final String? username;

  const ShareableUser({
    required this.uid,
    required this.displayName,
    required this.email,
    this.photoUrl,
    this.username,
  });

  factory ShareableUser.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return ShareableUser(
      uid: doc.id,
      displayName: d['displayName'] ?? '',
      email: d['email'] ?? '',
      photoUrl: d['photoUrl'],
      username: d['username'] as String?,
    );
  }
}

class SharedProjectItem {
  final String shareId;
  final String fromUserId;
  final String fromUserName;
  final String? fromUserPhoto;
  final String toUserId;
  final String projectName;
  final ProjectType projectType;
  final List<dynamic> annotations;
  final String? imageUrl;
  final String? message;
  final String status;
  final DateTime? createdAt;

  const SharedProjectItem({
    required this.shareId,
    required this.fromUserId,
    required this.fromUserName,
    this.fromUserPhoto,
    required this.toUserId,
    required this.projectName,
    required this.projectType,
    required this.annotations,
    this.imageUrl,
    this.message,
    required this.status,
    this.createdAt,
  });

  factory SharedProjectItem.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    final projectData = d['project'] as Map<String, dynamic>? ?? {};
    return SharedProjectItem(
      shareId: doc.id,
      fromUserId: d['fromUserId'] ?? '',
      fromUserName: d['fromUserName'] ?? 'Bilinmeyen',
      fromUserPhoto: d['fromUserPhoto'],
      toUserId: d['toUserId'] ?? '',
      projectName: projectData['name'] ?? 'Proje',
      projectType: ProjectType.values.firstWhere(
        (e) => e.name == projectData['type'],
        orElse: () => ProjectType.canvas,
      ),
      annotations: d['annotations'] as List<dynamic>? ?? [],
      imageUrl: d['imageUrl'],
      message: d['message'],
      status: d['status'] ?? 'pending',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class ShareResult {
  final bool success;
  final String? shareId;
  final String? errorMessage;

  const ShareResult._({required this.success, this.shareId, this.errorMessage});

  factory ShareResult.success(String shareId) =>
      ShareResult._(success: true, shareId: shareId);

  factory ShareResult.error(String message) =>
      ShareResult._(success: false, errorMessage: message);
}
