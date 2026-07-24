import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_folder_item.dart';
import 'package:sunshine_life_hub/features/team_collab/services/team_folder_service.dart';

class TeamFolderState {
  final List<TeamFolderItem> allItems;
  final String? currentParentId;
  final List<String> breadcrumb;
  final bool isLoading;
  final String? error;

  const TeamFolderState({
    this.allItems = const [],
    this.currentParentId,
    this.breadcrumb = const [],
    this.isLoading = false,
    this.error,
  });

  TeamFolderState copyWith({
    List<TeamFolderItem>? allItems,
    String? currentParentId,
    List<String>? breadcrumb,
    bool? isLoading,
    String? error,
    bool clearParent = false,
    bool clearError = false,
  }) {
    return TeamFolderState(
      allItems: allItems ?? this.allItems,
      currentParentId: clearParent ? null : (currentParentId ?? this.currentParentId),
      breadcrumb: breadcrumb ?? this.breadcrumb,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }

  List<TeamFolderItem> get currentItems {
    return allItems
        .where((item) =>
            item.parentId == currentParentId && item.deletedAt == null)
        .toList()
      ..sort((a, b) {
        if (a.isFolder && !b.isFolder) return -1;
        if (!a.isFolder && b.isFolder) return 1;
        return a.name.compareTo(b.name);
      });
  }

  /// Doğrudan çöp kutusuna taşınmış öğeler (iç içe alt öğeler hariç).
  List<TeamFolderItem> get trashedItems {
    final byId = {for (final i in allItems) i.id: i};
    return allItems.where((item) {
      if (item.deletedAt == null) return false;
      final parent = item.parentId != null ? byId[item.parentId] : null;
      return parent == null || parent.deletedAt == null;
    }).toList()
      ..sort((a, b) => b.deletedAt!.compareTo(a.deletedAt!));
  }

  List<TeamFolderItem> visibleItems(String uid, {required bool isCaptain}) {
    return currentItems.where((i) => i.canAccess(uid, isCaptain: isCaptain)).toList();
  }
}

class TeamFolderController extends Notifier<TeamFolderState> {
  final TeamFolderService _service = TeamFolderService();
  StreamSubscription? _foldersSub;
  String? _watchingTeamId;

  @override
  TeamFolderState build() {
    ref.onDispose(() {
      _foldersSub?.cancel();
    });
    return const TeamFolderState();
  }

  void watchTeamFolders(String teamId) {
    _watchingTeamId = teamId;
    _foldersSub?.cancel();
    state = state.copyWith(isLoading: true, clearParent: true, breadcrumb: []);
    // 30 günden eski çöp öğelerini arka planda temizle
    unawaited(_service.purgeExpiredTrash(teamId));
    _foldersSub = _service.watchFolders(teamId).listen(
      (items) {
        state = state.copyWith(allItems: items, isLoading: false, clearError: true);
      },
      onError: (e) {
        state = state.copyWith(error: e.toString(), isLoading: false);
      },
    );
  }

  /// Klasör konumunu bozmadan, sadece izleme yoksa başlatır.
  /// (Ör. DM ekranından # dosya seçici için öğe listesi gerekince.)
  void ensureWatching(String teamId) {
    if (_watchingTeamId == teamId && _foldersSub != null) return;
    watchTeamFolders(teamId);
  }

  /// Verilen klasörü aç ve kök -> hedef zincirini breadcrumb olarak kur.
  void revealFolder(String folderId) {
    final byId = {for (final i in state.allItems) i.id: i};
    if (!byId.containsKey(folderId)) return;
    final chain = <String>[];
    String? current = folderId;
    final guard = <String>{};
    while (current != null && guard.add(current)) {
      chain.insert(0, current);
      current = byId[current]?.parentId;
    }
    state = state.copyWith(currentParentId: folderId, breadcrumb: chain);
  }

  /// Bir öğenin bulunduğu klasörü aç (öğe klasörse kendisini açar).
  void revealItemLocation(String itemId) {
    final byId = {for (final i in state.allItems) i.id: i};
    final item = byId[itemId];
    if (item == null) return;
    if (item.isFolder) {
      revealFolder(item.id);
    } else if (item.parentId != null) {
      revealFolder(item.parentId!);
    } else {
      navigateToRoot();
    }
  }

  void navigateToFolder(String folderId, String folderName) {
    final newBreadcrumb = [...state.breadcrumb, folderId];
    state = state.copyWith(currentParentId: folderId, breadcrumb: newBreadcrumb);
  }

  void navigateBack() {
    if (state.breadcrumb.isEmpty) return;
    final newBreadcrumb = List<String>.from(state.breadcrumb)..removeLast();
    final parentId = newBreadcrumb.isEmpty ? null : newBreadcrumb.last;
    state = state.copyWith(
      currentParentId: parentId,
      breadcrumb: newBreadcrumb,
      clearParent: parentId == null,
    );
  }

  /// Breadcrumb'taki bir klasöre zıpla (o seviye dahil kalır).
  void navigateToBreadcrumbIndex(int index) {
    if (index < 0) {
      navigateToRoot();
      return;
    }
    if (index >= state.breadcrumb.length) return;
    final newBreadcrumb = state.breadcrumb.sublist(0, index + 1);
    state = state.copyWith(
      currentParentId: newBreadcrumb.last,
      breadcrumb: newBreadcrumb,
    );
  }

  void navigateToRoot() {
    state = state.copyWith(clearParent: true, breadcrumb: []);
  }

  Future<void> createFolder(
    String teamId, {
    required String name,
    String? note,
    int? colorValue,
    bool accessAll = true,
    List<String> viewerIds = const [],
    List<String> editorIds = const [],
  }) async {
    await _service.createFolder(
      teamId: teamId,
      name: name,
      parentId: state.currentParentId,
      note: note,
      colorValue: colorValue,
      accessAll: accessAll,
      viewerIds: viewerIds,
      editorIds: editorIds,
    );
  }

  Future<void> createImageProject(
    String teamId,
    String name,
    String imageUrl, {
    DateTime? projectDate,
    String? projectNote,
  }) async {
    await _service.createImageProject(
      teamId: teamId,
      name: name,
      imageUrl: imageUrl,
      parentId: state.currentParentId,
      projectDate: projectDate,
      projectNote: projectNote,
    );
  }

  Future<TeamFolderItem> createPdfProject(
    String teamId,
    String name,
    String imageUrl, {
    String? pdfUrl,
    int pageIndex = 0,
    int? pageCount,
    DateTime? projectDate,
    String? projectNote,
  }) async {
    return _service.createPdfProject(
      teamId: teamId,
      name: name,
      imageUrl: imageUrl,
      pdfUrl: pdfUrl,
      pageIndex: pageIndex,
      pageCount: pageCount,
      parentId: state.currentParentId,
      projectDate: projectDate,
      projectNote: projectNote,
    );
  }

  Future<void> createCanvasProject(
    String teamId,
    String name, {
    DateTime? projectDate,
    String? projectNote,
  }) async {
    await _service.createCanvasProject(
      teamId: teamId,
      name: name,
      parentId: state.currentParentId,
      projectDate: projectDate,
      projectNote: projectNote,
    );
  }

  Future<void> createCanvas3dProject(
    String teamId,
    String name, {
    DateTime? projectDate,
    String? projectNote,
  }) async {
    await _service.createCanvas3dProject(
      teamId: teamId,
      name: name,
      parentId: state.currentParentId,
      projectDate: projectDate,
      projectNote: projectNote,
    );
  }

  Future<void> updateFolderAccess(
    String teamId,
    String itemId, {
    required bool accessAll,
    required List<String> viewerIds,
    required List<String> editorIds,
  }) async {
    await _service.updateFolderAccess(
      teamId,
      itemId,
      accessAll: accessAll,
      viewerIds: viewerIds,
      editorIds: editorIds,
    );
  }

  Future<void> moveToTrash(String teamId, String itemId) async {
    await _service.moveToTrash(teamId, itemId);
  }

  Future<void> restoreItem(String teamId, String itemId) async {
    await _service.restore(teamId, itemId);
  }

  Future<void> permanentlyDeleteItem(String teamId, String itemId) async {
    await _service.permanentlyDelete(teamId, itemId);
  }

  Future<void> emptyTrash(String teamId) async {
    final ids = state.trashedItems.map((i) => i.id).toList();
    for (final id in ids) {
      await _service.permanentlyDelete(teamId, id);
    }
  }

  Future<void> purgeExpiredTrash(String teamId) async {
    await _service.purgeExpiredTrash(teamId);
  }

  Future<void> deleteItem(String teamId, String itemId) async {
    await _service.moveToTrash(teamId, itemId);
  }

  Future<void> renameItem(String teamId, String itemId, String name) async {
    await _service.renameItem(teamId, itemId, name);
  }

  Future<void> moveItem(
    String teamId,
    String itemId, {
    String? newParentId,
  }) async {
    await _service.moveItem(teamId, itemId, newParentId: newParentId);
  }

  Future<void> copyItem(
    String teamId,
    String itemId, {
    String? newParentId,
  }) async {
    await _service.copyItem(teamId, itemId, newParentId: newParentId);
  }
}

final teamFolderControllerProvider =
    NotifierProvider<TeamFolderController, TeamFolderState>(TeamFolderController.new);
