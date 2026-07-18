import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'package:sunshine_life_hub/core/utils/text_sanitizer.dart';
import 'package:sunshine_life_hub/features/annotate/folder_model.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/services/pdf_page_renderer.dart';
import 'package:sunshine_life_hub/services/backup/firestore_service.dart';
import 'package:sunshine_life_hub/services/backup/storage_service.dart';
import 'package:sunshine_life_hub/services/backup/backup_logger.dart';
import 'package:sunshine_life_hub/services/backup/backup_service.dart';
import 'package:sunshine_life_hub/models/backup/backup_enums.dart';

class FolderStorageService {
  static const _foldersFile = 'folders.json';
  final _uuid = const Uuid();
  final AnnotationStorageService _storage = AnnotationStorageService();

  Future<Directory> get _appDir async {
    final dir = await getApplicationDocumentsDirectory();
    final appDir = Directory('${dir.path}/sunshine_annotations');
    if (!await appDir.exists()) {
      await appDir.create(recursive: true);
    }
    return appDir;
  }

  Future<File> get _file async {
    final dir = await _appDir;
    return File('${dir.path}/$_foldersFile');
  }

  Future<Map<String, FolderItem>> loadAll() async {
    try {
      final f = await _file;
      if (!await f.exists()) return {};
      final bytes = await f.readAsBytes();
      final text = utf8.decode(bytes, allowMalformed: true);
      final data = jsonDecode(text) as Map<String, dynamic>;
      final items = data.map(
        (k, v) => MapEntry(k, FolderItem.fromJson(v as Map<String, dynamic>)),
      );
      return _migrateSanitizedNames(items);
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, FolderItem>> _migrateSanitizedNames(
    Map<String, FolderItem> items,
  ) async {
    var changed = false;
    final migrated = <String, FolderItem>{};
    for (final entry in items.entries) {
      final sanitized = entry.value.copyWith(
        name: sanitizeDisplayText(entry.value.name),
      );
      if (sanitized.name != entry.value.name) {
        changed = true;
      }
      migrated[entry.key] = sanitized;
    }
    if (changed) {
      await saveAll(migrated);
    }
    return migrated;
  }

  Future<void> saveAll(Map<String, FolderItem> items) async {
    final f = await _file;
    final data = items.map((k, v) => MapEntry(k, v.toJson()));
    await f.writeAsString(jsonEncode(data), encoding: utf8);
  }

  Future<FolderItem> createFolder({
    required String name,
    String? parentId,
    int? colorValue,
    String? note,
    DateTime? date,
  }) async {
    final items = await loadAll();
    final id = _uuid.v4();
    final safeName = sanitizeDisplayText(name);
    final folder = FolderItem(
      id: id,
      name: safeName,
      type: FolderItemType.folder,
      parentId: parentId,
      createdAt: date ?? DateTime.now(),
      childIds: const [],
      colorValue: colorValue,
    );
    items[id] = folder;
    if (parentId != null && items.containsKey(parentId)) {
      final parent = items[parentId]!;
      items[parentId] = parent.copyWith(childIds: [...parent.childIds, id]);
    }
    await saveAll(items);
    return folder;
  }

  Future<FolderItem> createImageProject({
    required String name,
    String? parentId,
    required File image,
  }) async {
    final items = await loadAll();
    final projectId = _uuid.v4();
    final safeName = sanitizeDisplayText(name);
    final copiedPath = await _storage.copyImageToAppDir(image, projectId);
    final project = ProjectItem(
      id: projectId,
      name: safeName,
      type: ProjectType.image,
      imagePath: copiedPath,
      createdAt: DateTime.now(),
    );
    await _storage.saveProject(project, const []);

    final id = _uuid.v4();
    final item = FolderItem(
      id: id,
      name: safeName,
      type: FolderItemType.image,
      parentId: parentId,
      createdAt: DateTime.now(),
      imagePath: copiedPath,
      projectId: projectId,
    );
    items[id] = item;
    if (parentId != null && items.containsKey(parentId)) {
      final parent = items[parentId]!;
      items[parentId] = parent.copyWith(childIds: [...parent.childIds, id]);
    }
    await saveAll(items);
    return item;
  }

  Future<FolderItem> createPdfProject({
    required String name,
    String? parentId,
    required File pdfFile,
    int pageIndex = 0,
    int? pageCount,
    List<int>? pages,
  }) async {
    // When multiple pages are imported, render the first included page for the
    // thumbnail; remaining pages are rendered lazily in the editor.
    final firstPage =
        (pages != null && pages.isNotEmpty) ? pages.first : pageIndex;
    final render = await PdfPageRenderer.renderPage(
      pdfFile: pdfFile,
      pageIndex: firstPage,
      knownPageCount: pageCount,
    );
    final items = await loadAll();
    final projectId = _uuid.v4();
    final safeName = sanitizeDisplayText(name);
    final project = ProjectItem(
      id: projectId,
      name: safeName,
      type: ProjectType.pdf,
      imagePath: render.imagePath,
      createdAt: DateTime.now(),
      pdfPath: render.pdfPath,
      pdfPageIndex: render.pageIndex,
      pdfPageCount: render.pageCount,
      pdfPages: (pages != null && pages.length > 1) ? pages : null,
    );
    await _storage.saveProject(project, const []);

    final id = _uuid.v4();
    final item = FolderItem(
      id: id,
      name: safeName,
      type: FolderItemType.pdf,
      parentId: parentId,
      createdAt: DateTime.now(),
      imagePath: render.imagePath,
      projectId: projectId,
    );
    items[id] = item;
    if (parentId != null && items.containsKey(parentId)) {
      final parent = items[parentId]!;
      items[parentId] = parent.copyWith(childIds: [...parent.childIds, id]);
    }
    await saveAll(items);
    return item;
  }

  Future<FolderItem> createCanvasProject({
    required String name,
    String? parentId,
  }) async {
    final items = await loadAll();
    final projectId = _uuid.v4();
    final safeName = sanitizeDisplayText(name);
    final project = ProjectItem(
      id: projectId,
      name: safeName,
      type: ProjectType.canvas,
      imagePath: null,
      createdAt: DateTime.now(),
    );
    await _storage.saveProject(project, const []);

    final id = _uuid.v4();
    final item = FolderItem(
      id: id,
      name: safeName,
      type: FolderItemType.canvas,
      parentId: parentId,
      createdAt: DateTime.now(),
      projectId: projectId,
    );
    items[id] = item;
    if (parentId != null && items.containsKey(parentId)) {
      final parent = items[parentId]!;
      items[parentId] = parent.copyWith(childIds: [...parent.childIds, id]);
    }
    await saveAll(items);
    return item;
  }

  Future<void> deleteItem(String id) async {
    final items = await loadAll();
    void deleteRec(String rid) {
      final it = items[rid];
      if (it == null) return;
      if (it.type == FolderItemType.folder) {
        for (final cid in it.childIds) {
          deleteRec(cid);
        }
      }
      // Note: We do not delete project files here to avoid data loss.
      items.remove(rid);
    }

    deleteRec(id);
    await saveAll(items);
  }

  // Trash functionality
  Future<void> moveToTrash(String itemId) async {
    final items = await loadAll();
    final item = items[itemId];
    if (item == null) return;

    // Mark item as deleted
    items[itemId] = item.copyWith(deletedAt: DateTime.now());

    // Remove from parent's childIds so it disappears from the folder view
    if (item.parentId != null && items.containsKey(item.parentId)) {
      final parent = items[item.parentId!]!;
      items[item.parentId!] = parent.copyWith(
        childIds: parent.childIds.where((c) => c != itemId).toList(),
      );
    }

    // If it's a folder, also mark all children as deleted
    if (item.type == FolderItemType.folder) {
      void markChildrenDeleted(String id) {
        final it = items[id];
        if (it == null) return;
        if (it.deletedAt == null) {
          items[id] = it.copyWith(deletedAt: DateTime.now());
        }
        if (it.type == FolderItemType.folder) {
          for (final childId in it.childIds) {
            markChildrenDeleted(childId);
          }
        }
      }
      for (final childId in item.childIds) {
        markChildrenDeleted(childId);
      }
    }

    await saveAll(items);
  }

  Future<void> restore(String itemId) async {
    final items = await loadAll();
    final item = items[itemId];
    if (item == null) return;

    // Restore item
    items[itemId] = item.copyWith(deletedAt: null);

    // Re-add to parent's childIds
    if (item.parentId != null && items.containsKey(item.parentId)) {
      final parent = items[item.parentId!]!;
      if (!parent.childIds.contains(itemId)) {
        items[item.parentId!] = parent.copyWith(
          childIds: [...parent.childIds, itemId],
        );
      }
    }

    // If it's a folder, restore all children too
    if (item.type == FolderItemType.folder) {
      void restoreChildren(String id) {
        final it = items[id];
        if (it == null) return;
        items[id] = it.copyWith(deletedAt: null);
        if (it.type == FolderItemType.folder) {
          for (final childId in it.childIds) {
            restoreChildren(childId);
          }
        }
      }
      for (final childId in item.childIds) {
        restoreChildren(childId);
      }
    }

    await saveAll(items);
  }

  Future<void> permanentlyDelete(String itemId) async {
    final items = await loadAll();
    final item = items[itemId];
    if (item == null) return;

    // Collect all item IDs to delete (recursive for folders)
    final toDelete = <String>[];
    void collectIds(String id) {
      final it = items[id];
      if (it == null) return;
      toDelete.add(id);
      if (it.type == FolderItemType.folder) {
        for (final childId in it.childIds) {
          collectIds(childId);
        }
      }
    }
    collectIds(itemId);

    final firestoreService = FirestoreService();
    final storageService = StorageService();
    final userId = FirebaseAuth.instance.currentUser?.uid;

    for (final id in toDelete) {
      final it = items[id];
      if (it == null) continue;

      // 1. Delete local project JSON
      if (it.projectId != null) {
        try {
          final dir = await _appDir;
          final projectFile = File('${dir.path}/${it.projectId}.json');
          if (await projectFile.exists()) {
            await projectFile.delete();
            BackupLogger.info('Deleted local project file: ${it.projectId}');
          }
        } catch (e) {
          BackupLogger.error('Error deleting local project file', e);
        }
      }

      // 2. Delete local image file
      if (it.imagePath != null) {
        try {
          final imageFile = File(it.imagePath!);
          if (await imageFile.exists()) {
            await imageFile.delete();
            BackupLogger.info('Deleted local image: ${it.imagePath}');
          }
        } catch (e) {
          BackupLogger.error('Error deleting local image', e);
        }
      }

      // 3. Delete from Firestore (project + annotations)
      if (it.projectId != null) {
        try {
          await firestoreService.deleteProject(it.projectId!);
        } catch (e) {
          BackupLogger.error('Error deleting project from Firestore: ${it.projectId}', e);
        }
      }

      // 4. Delete photo + raw PDF from Firebase Storage
      if (userId != null && it.projectId != null) {
        try {
          await storageService.deletePhotoByPath(userId, it.projectId!);
        } catch (e) {
          BackupLogger.error('Error deleting photo from Storage: ${it.projectId}', e);
        }
        if (it.type == FolderItemType.pdf) {
          try {
            await storageService.deletePdfByPath(userId, it.projectId!);
          } catch (e) {
            BackupLogger.error('Error deleting PDF from Storage: ${it.projectId}', e);
          }
        }
      }

      // 5. Remove from local folder map
      items.remove(id);
    }

    // Remove itemId from parent's childIds
    if (item.parentId != null && items.containsKey(item.parentId)) {
      final parent = items[item.parentId!]!;
      items[item.parentId!] = parent.copyWith(
        childIds: parent.childIds.where((c) => c != itemId).toList(),
      );
    }

    await saveAll(items);
    BackupLogger.info('Permanently deleted $itemId and ${toDelete.length - 1} children');

    // Trigger backup so cloud is updated
    try {
      final backupService = await BackupService.getInstance();
      backupService.scheduleBackup(
        type: BackupType.delta,
        debounceDelay: const Duration(seconds: 2),
      );
    } catch (e) {
      BackupLogger.error('Failed to schedule backup after deletion', e);
    }
  }

  // Color assignment
  Future<void> setFolderColor(String folderId, int colorValue) async {
    final items = await loadAll();
    final item = items[folderId];
    if (item == null) return;

    final updated = item.copyWith(colorValue: colorValue);
    items[folderId] = updated;
    await saveAll(items);
  }

  // Move items
  Future<void> moveItem(String itemId, String? newParentId) async {
    final items = await loadAll();
    final item = items[itemId];
    if (item == null) return;

    // Remove from old parent
    if (item.parentId != null) {
      final oldParent = items[item.parentId];
      if (oldParent != null) {
        final updatedChildren = List<String>.from(oldParent.childIds)
          ..remove(itemId);
        items[item.parentId!] = oldParent.copyWith(childIds: updatedChildren);
      }
    }

    // Add to new parent
    if (newParentId != null) {
      final newParent = items[newParentId];
      if (newParent != null) {
        final updatedChildren = List<String>.from(newParent.childIds)
          ..add(itemId);
        items[newParentId] = newParent.copyWith(childIds: updatedChildren);
      }
    }

    // Update item
    final updated = item.copyWith(parentId: newParentId);
    items[itemId] = updated;
    await saveAll(items);
  }

  // Bulk operations
  Future<void> bulkMoveToTrash(List<String> itemIds) async {
    for (final id in itemIds) {
      await moveToTrash(id);
    }
  }

  Future<void> bulkMove(List<String> itemIds, String? newParentId) async {
    for (final id in itemIds) {
      await moveItem(id, newParentId);
    }
  }
}
