import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_folder_item.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/services/team_storage_service.dart';

class TeamFolderService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String? get _currentUid => _auth.currentUser?.uid;

  /// Uploads the raw (full-size) PDF in the background and attaches it to the
  /// project once done. This lets the UI open the project immediately using the
  /// already-uploaded page render, while the original PDF finishes uploading.
  void attachRawPdfInBackground({
    required String teamId,
    required String projectId,
    required File pdfFile,
  }) {
    unawaited(() async {
      try {
        final url = await TeamStorageService().uploadPdf(teamId, pdfFile);
        await _projectsRef(teamId).doc(projectId).update({'pdfPath': url});
      } catch (e) {
        // Non-fatal: the page render is already usable; the raw PDF simply
        // won't be attached this time.
        debugPrint('Background raw PDF upload failed ($projectId): $e');
      }
    }());
  }

  CollectionReference _foldersRef(String teamId) =>
      _firestore.collection('teams/$teamId/folders');

  CollectionReference _projectsRef(String teamId) =>
      _firestore.collection('teams/$teamId/projects');

  /// UI visibility is not an authorization boundary. Validate the member's role
  /// and the selected folder again immediately before writing.
  Future<void> _ensureCanCreateInFolder(String teamId, String? parentId) async {
    final uid = _currentUid;
    if (uid == null) throw Exception('Giriş yapılmamış');
    final teamDoc = await _firestore.collection('teams').doc(teamId).get();
    if (!teamDoc.exists) throw Exception('Takım bulunamadı');
    final team = Team.fromFirestore(teamDoc);
    final member = team.getMember(uid);
    if (member == null || !member.canEdit) {
      throw Exception('Bu takıma dosya ekleme yetkiniz yok');
    }
    if (parentId == null) return;
    final parentDoc = await _foldersRef(teamId).doc(parentId).get();
    if (!parentDoc.exists) throw Exception('Hedef klasör bulunamadı');
    final parent = TeamFolderItem.fromFirestore(parentDoc, teamId);
    if (!parent.isFolder ||
        parent.isTrashed ||
        !parent.canEditFolder(uid, isCaptain: member.isCaptain)) {
      throw Exception('Bu klasöre dosya ekleme yetkiniz yok');
    }
  }

  Stream<List<TeamFolderItem>> watchFolders(String teamId) {
    return _foldersRef(teamId).snapshots().map(
      (snap) => snap.docs
          .map((d) => TeamFolderItem.fromFirestore(d, teamId))
          .toList(),
    );
  }

  Future<TeamFolderItem> createFolder({
    required String teamId,
    required String name,
    String? parentId,
    String? note,
    int? colorValue,
    bool accessAll = true,
    List<String> viewerIds = const [],
    List<String> editorIds = const [],
  }) async {
    final uid = _currentUid;
    if (uid == null) throw Exception('Giriş yapılmamış');
    await _ensureCanCreateInFolder(teamId, parentId);

    final doc = _foldersRef(teamId).doc();
    final item = TeamFolderItem(
      id: doc.id,
      teamId: teamId,
      name: name,
      type: TeamFolderItemType.folder,
      parentId: parentId,
      createdAt: DateTime.now(),
      createdBy: uid,
      note: note,
      colorValue: colorValue,
      accessAll: accessAll,
      viewerIds: viewerIds,
      editorIds: editorIds,
    );
    await doc.set(item.toFirestore());

    if (parentId != null) {
      await _foldersRef(teamId).doc(parentId).update({
        'childIds': FieldValue.arrayUnion([doc.id]),
      });
    }
    return item;
  }

  Future<TeamFolderItem> createImageProject({
    required String teamId,
    required String name,
    required String imageUrl,
    String? parentId,
    DateTime? projectDate,
    String? projectNote,
  }) async {
    final uid = _currentUid;
    if (uid == null) throw Exception('Giriş yapılmamış');
    await _ensureCanCreateInFolder(teamId, parentId);

    final projectDoc = _projectsRef(teamId).doc();
    await projectDoc.set({
      'name': name,
      'type': 'image',
      'imagePath': imageUrl,
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': uid,
      'annotations': [],
      if (projectDate != null) 'projectDate': Timestamp.fromDate(projectDate),
      if (projectNote != null) 'projectNote': projectNote,
    });

    final folderDoc = _foldersRef(teamId).doc();
    final item = TeamFolderItem(
      id: folderDoc.id,
      teamId: teamId,
      name: name,
      type: TeamFolderItemType.image,
      parentId: parentId,
      createdAt: DateTime.now(),
      createdBy: uid,
      imagePath: imageUrl,
      projectId: projectDoc.id,
      projectDate: projectDate,
      projectNote: projectNote,
    );
    await folderDoc.set(item.toFirestore());

    if (parentId != null) {
      await _foldersRef(teamId).doc(parentId).update({
        'childIds': FieldValue.arrayUnion([folderDoc.id]),
      });
    }
    return item;
  }

  Future<TeamFolderItem> createPdfProject({
    required String teamId,
    required String name,
    required String imageUrl,
    String? pdfUrl,
    int pageIndex = 0,
    int? pageCount,
    String? parentId,
    DateTime? projectDate,
    String? projectNote,
  }) async {
    final uid = _currentUid;
    if (uid == null) throw Exception('Giriş yapılmamış');
    await _ensureCanCreateInFolder(teamId, parentId);

    final projectDoc = _projectsRef(teamId).doc();
    await projectDoc.set({
      'name': name,
      'type': 'pdf',
      'imagePath': imageUrl,
      if (pdfUrl != null) 'pdfPath': pdfUrl,
      'pdfPageIndex': pageIndex,
      if (pageCount != null) 'pdfPageCount': pageCount,
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': uid,
      'annotations': [],
      if (projectDate != null) 'projectDate': Timestamp.fromDate(projectDate),
      if (projectNote != null) 'projectNote': projectNote,
    });

    final folderDoc = _foldersRef(teamId).doc();
    final item = TeamFolderItem(
      id: folderDoc.id,
      teamId: teamId,
      name: name,
      type: TeamFolderItemType.pdf,
      parentId: parentId,
      createdAt: DateTime.now(),
      createdBy: uid,
      imagePath: imageUrl,
      projectId: projectDoc.id,
      projectDate: projectDate,
      projectNote: projectNote,
    );
    await folderDoc.set(item.toFirestore());

    if (parentId != null) {
      await _foldersRef(teamId).doc(parentId).update({
        'childIds': FieldValue.arrayUnion([folderDoc.id]),
      });
    }
    return item;
  }

  Future<TeamFolderItem> createCanvas3dProject({
    required String teamId,
    required String name,
    String? parentId,
    DateTime? projectDate,
    String? projectNote,
  }) async {
    final uid = _currentUid;
    if (uid == null) throw Exception('Giriş yapılmamış');

    final projectDoc = _projectsRef(teamId).doc();
    await projectDoc.set({
      'name': name,
      'type': 'canvas3d',
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': uid,
      'annotations': [],
      if (projectDate != null) 'projectDate': Timestamp.fromDate(projectDate),
      if (projectNote != null) 'projectNote': projectNote,
    });

    final folderDoc = _foldersRef(teamId).doc();
    final item = TeamFolderItem(
      id: folderDoc.id,
      teamId: teamId,
      name: name,
      type: TeamFolderItemType.canvas3d,
      parentId: parentId,
      createdAt: DateTime.now(),
      createdBy: uid,
      projectId: projectDoc.id,
      projectDate: projectDate,
      projectNote: projectNote,
    );
    await folderDoc.set(item.toFirestore());

    if (parentId != null) {
      await _foldersRef(teamId).doc(parentId).update({
        'childIds': FieldValue.arrayUnion([folderDoc.id]),
      });
    }
    return item;
  }

  Future<TeamFolderItem> createCanvasProject({
    required String teamId,
    required String name,
    String? parentId,
    DateTime? projectDate,
    String? projectNote,
  }) async {
    final uid = _currentUid;
    if (uid == null) throw Exception('Giriş yapılmamış');

    final projectDoc = _projectsRef(teamId).doc();
    await projectDoc.set({
      'name': name,
      'type': 'canvas',
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': uid,
      'annotations': [],
      if (projectDate != null) 'projectDate': Timestamp.fromDate(projectDate),
      if (projectNote != null) 'projectNote': projectNote,
    });

    final folderDoc = _foldersRef(teamId).doc();
    final item = TeamFolderItem(
      id: folderDoc.id,
      teamId: teamId,
      name: name,
      type: TeamFolderItemType.canvas,
      parentId: parentId,
      createdAt: DateTime.now(),
      createdBy: uid,
      projectId: projectDoc.id,
      projectDate: projectDate,
      projectNote: projectNote,
    );
    await folderDoc.set(item.toFirestore());

    if (parentId != null) {
      await _foldersRef(teamId).doc(parentId).update({
        'childIds': FieldValue.arrayUnion([folderDoc.id]),
      });
    }
    return item;
  }

  Future<void> moveToTrash(String teamId, String itemId) async {
    final doc = await _foldersRef(teamId).doc(itemId).get();
    if (!doc.exists) return;
    final item = TeamFolderItem.fromFirestore(doc, teamId);
    if (item.isTrashed) return;

    final now = Timestamp.fromDate(DateTime.now());

    if (item.parentId != null) {
      await _foldersRef(teamId).doc(item.parentId!).update({
        'childIds': FieldValue.arrayRemove([itemId]),
      });
    }

    await _foldersRef(teamId).doc(itemId).update({'deletedAt': now});

    if (item.isFolder) {
      await _markDescendantsDeleted(teamId, item.childIds, now);
    }
  }

  Future<void> _markDescendantsDeleted(
    String teamId,
    List<String> childIds,
    Timestamp now,
  ) async {
    for (final childId in childIds) {
      final doc = await _foldersRef(teamId).doc(childId).get();
      if (!doc.exists) continue;
      final child = TeamFolderItem.fromFirestore(doc, teamId);
      if (!child.isTrashed) {
        await _foldersRef(teamId).doc(childId).update({'deletedAt': now});
      }
      if (child.isFolder) {
        await _markDescendantsDeleted(teamId, child.childIds, now);
      }
    }
  }

  Future<void> restore(String teamId, String itemId) async {
    final doc = await _foldersRef(teamId).doc(itemId).get();
    if (!doc.exists) return;
    final item = TeamFolderItem.fromFirestore(doc, teamId);
    if (!item.isTrashed) return;

    await _foldersRef(
      teamId,
    ).doc(itemId).update({'deletedAt': FieldValue.delete()});

    if (item.parentId != null) {
      final parentDoc = await _foldersRef(teamId).doc(item.parentId!).get();
      if (parentDoc.exists) {
        final parent = TeamFolderItem.fromFirestore(parentDoc, teamId);
        if (!parent.isTrashed) {
          await _foldersRef(teamId).doc(item.parentId!).update({
            'childIds': FieldValue.arrayUnion([itemId]),
          });
        }
      }
    }

    if (item.isFolder) {
      await _clearDescendantsDeleted(teamId, item.childIds);
    }
  }

  Future<void> _clearDescendantsDeleted(
    String teamId,
    List<String> childIds,
  ) async {
    for (final childId in childIds) {
      final doc = await _foldersRef(teamId).doc(childId).get();
      if (!doc.exists) continue;
      final child = TeamFolderItem.fromFirestore(doc, teamId);
      if (child.isTrashed) {
        await _foldersRef(
          teamId,
        ).doc(childId).update({'deletedAt': FieldValue.delete()});
      }
      if (child.isFolder) {
        await _clearDescendantsDeleted(teamId, child.childIds);
      }
    }
  }

  /// Kalıcı silme (çöp kutusundan veya doğrudan).
  Future<void> permanentlyDelete(String teamId, String itemId) async {
    final doc = await _foldersRef(teamId).doc(itemId).get();
    if (!doc.exists) return;
    final item = TeamFolderItem.fromFirestore(doc, teamId);

    if (item.parentId != null && !item.isTrashed) {
      await _foldersRef(teamId).doc(item.parentId!).update({
        'childIds': FieldValue.arrayRemove([itemId]),
      });
    }

    if (item.isFolder) {
      for (final childId in List<String>.from(item.childIds)) {
        await permanentlyDelete(teamId, childId);
      }
    }

    if (item.projectId != null) {
      await _projectsRef(teamId).doc(item.projectId!).delete();
    }

    await _foldersRef(teamId).doc(itemId).delete();
  }

  /// 30 günden eski çöp öğelerini kalıcı siler.
  Future<int> purgeExpiredTrash(String teamId) async {
    final snap = await _foldersRef(teamId).get();
    final now = DateTime.now();
    final expiredIds = <String>[];

    for (final doc in snap.docs) {
      final item = TeamFolderItem.fromFirestore(doc, teamId);
      if (item.deletedAt != null &&
          now.difference(item.deletedAt!).inDays >= 30) {
        expiredIds.add(item.id);
      }
    }

    // Önce kök çöp öğelerini sil (alt öğeler cascade ile gider)
    final byId = {
      for (final doc in snap.docs)
        doc.id: TeamFolderItem.fromFirestore(doc, teamId),
    };
    final roots = expiredIds.where((id) {
      final item = byId[id];
      if (item == null) return false;
      final parent = item.parentId != null ? byId[item.parentId] : null;
      return parent == null || parent.deletedAt == null;
    }).toList();

    for (final id in roots) {
      await permanentlyDelete(teamId, id);
    }

    // Kök olmayan ama süresi dolmuş artıklar (üst zaten silinmiş olabilir)
    for (final id in expiredIds) {
      final still = await _foldersRef(teamId).doc(id).get();
      if (still.exists) {
        await permanentlyDelete(teamId, id);
      }
    }

    return expiredIds.length;
  }

  /// Kalıcı silme — geriye dönük uyumluluk için.
  Future<void> deleteItem(String teamId, String itemId) async {
    await permanentlyDelete(teamId, itemId);
  }

  Future<void> renameItem(String teamId, String itemId, String name) async {
    await _foldersRef(teamId).doc(itemId).update({'name': name});
  }

  Future<void> updateFolderAccess(
    String teamId,
    String itemId, {
    required bool accessAll,
    required List<String> viewerIds,
    required List<String> editorIds,
  }) async {
    await _foldersRef(teamId).doc(itemId).update({
      'accessAll': accessAll,
      'viewerIds': viewerIds,
      'editorIds': editorIds,
    });
  }

  Stream<Map<String, dynamic>?> watchProject(String teamId, String projectId) {
    return _projectsRef(teamId).doc(projectId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return doc.data() as Map<String, dynamic>;
    });
  }

  Future<Map<String, dynamic>?> getProject(
    String teamId,
    String projectId,
  ) async {
    final doc = await _projectsRef(teamId).doc(projectId).get();
    if (!doc.exists) return null;
    return doc.data() as Map<String, dynamic>;
  }

  Future<void> saveProjectAnnotations(
    String teamId,
    String projectId,
    List<Map<String, dynamic>> annotations,
  ) async {
    await _projectsRef(
      teamId,
    ).doc(projectId).update({'annotations': annotations});
  }

  Future<List<Map<String, dynamic>>> loadProjectAnnotations(
    String teamId,
    String projectId,
  ) async {
    final doc = await _projectsRef(teamId).doc(projectId).get();
    if (!doc.exists) return [];
    final data = doc.data() as Map<String, dynamic>;
    final list = data['annotations'] as List<dynamic>? ?? [];
    return list.cast<Map<String, dynamic>>();
  }
}
