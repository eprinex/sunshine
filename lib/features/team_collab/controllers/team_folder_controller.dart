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
        .where((item) => item.parentId == currentParentId)
        .toList()
      ..sort((a, b) {
        if (a.isFolder && !b.isFolder) return -1;
        if (!a.isFolder && b.isFolder) return 1;
        return a.name.compareTo(b.name);
      });
  }

  List<TeamFolderItem> visibleItems(String uid, {required bool isCaptain}) {
    return currentItems.where((i) => i.canAccess(uid, isCaptain: isCaptain)).toList();
  }
}

class TeamFolderController extends Notifier<TeamFolderState> {
  final TeamFolderService _service = TeamFolderService();
  StreamSubscription? _foldersSub;

  @override
  TeamFolderState build() {
    ref.onDispose(() {
      _foldersSub?.cancel();
    });
    return const TeamFolderState();
  }

  void watchTeamFolders(String teamId) {
    _foldersSub?.cancel();
    state = state.copyWith(isLoading: true, clearParent: true, breadcrumb: []);
    _foldersSub = _service.watchFolders(teamId).listen(
      (items) {
        state = state.copyWith(allItems: items, isLoading: false, clearError: true);
      },
      onError: (e) {
        state = state.copyWith(error: e.toString(), isLoading: false);
      },
    );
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

  Future<void> createPdfProject(
    String teamId,
    String name,
    String imageUrl, {
    String? pdfUrl,
    int pageIndex = 0,
    int? pageCount,
    DateTime? projectDate,
    String? projectNote,
  }) async {
    await _service.createPdfProject(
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

  Future<void> deleteItem(String teamId, String itemId) async {
    await _service.deleteItem(teamId, itemId);
  }

  Future<void> renameItem(String teamId, String itemId, String name) async {
    await _service.renameItem(teamId, itemId, name);
  }
}

final teamFolderControllerProvider =
    NotifierProvider<TeamFolderController, TeamFolderState>(TeamFolderController.new);
