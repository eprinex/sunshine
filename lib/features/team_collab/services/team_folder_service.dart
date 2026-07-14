import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_folder_item.dart';

class TeamFolderService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String? get _currentUid => _auth.currentUser?.uid;

  CollectionReference _foldersRef(String teamId) =>
      _firestore.collection('teams/$teamId/folders');

  CollectionReference _projectsRef(String teamId) =>
      _firestore.collection('teams/$teamId/projects');

  Stream<List<TeamFolderItem>> watchFolders(String teamId) {
    return _foldersRef(teamId).snapshots().map((snap) =>
        snap.docs.map((d) => TeamFolderItem.fromFirestore(d, teamId)).toList());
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

  Future<void> deleteItem(String teamId, String itemId) async {
    final doc = await _foldersRef(teamId).doc(itemId).get();
    if (!doc.exists) return;
    final item = TeamFolderItem.fromFirestore(doc, teamId);

    if (item.parentId != null) {
      await _foldersRef(teamId).doc(item.parentId!).update({
        'childIds': FieldValue.arrayRemove([itemId]),
      });
    }

    if (item.isFolder) {
      for (final childId in item.childIds) {
        await deleteItem(teamId, childId);
      }
    }

    if (item.projectId != null) {
      await _projectsRef(teamId).doc(item.projectId!).delete();
    }

    await _foldersRef(teamId).doc(itemId).delete();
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

  Future<void> saveProjectAnnotations(
    String teamId,
    String projectId,
    List<Map<String, dynamic>> annotations,
  ) async {
    await _projectsRef(teamId).doc(projectId).update({
      'annotations': annotations,
    });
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
