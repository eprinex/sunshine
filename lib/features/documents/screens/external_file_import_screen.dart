import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/annotate/folder_model.dart';
import 'package:sunshine_life_hub/features/annotate/folder_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/services/pdf_page_renderer.dart';
import 'package:sunshine_life_hub/features/documents/services/external_file_import_service.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_folder_item.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/services/team_folder_service.dart';
import 'package:sunshine_life_hub/features/team_collab/services/team_storage_service.dart';

enum _ImportDestination { personal, team }

class ExternalFileImportScreen extends ConsumerStatefulWidget {
  final List<ExternalImportFile> files;

  const ExternalFileImportScreen({super.key, required this.files});

  @override
  ConsumerState<ExternalFileImportScreen> createState() =>
      _ExternalFileImportScreenState();
}

class _ExternalFileImportScreenState
    extends ConsumerState<ExternalFileImportScreen> {
  final _folderStorage = FolderStorageService();
  final _teamFolderService = TeamFolderService();
  _ImportDestination _destination = _ImportDestination.personal;
  Map<String, FolderItem>? _personalFolders;
  String? _personalParentId;
  String? _teamId;
  String? _teamParentId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadPersonalFolders();
  }

  Future<void> _loadPersonalFolders() async {
    final folders = await _folderStorage.loadAll();
    if (mounted) setState(() => _personalFolders = folders);
  }

  String _displayName(ExternalImportFile file) {
    final dot = file.name.lastIndexOf('.');
    return dot > 0 ? file.name.substring(0, dot) : file.name;
  }

  Future<void> _import() async {
    if (_destination == _ImportDestination.team && _teamId == null) {
      _showError('Aktarmak için bir takım seçin.');
      return;
    }
    setState(() => _isSaving = true);
    try {
      if (_destination == _ImportDestination.personal) {
        for (final file in widget.files) {
          if (file.kind == ExternalFileKind.pdf) {
            await _folderStorage.createPdfProject(
              name: _displayName(file),
              parentId: _personalParentId,
              pdfFile: file.file,
            );
          } else {
            await _folderStorage.createImageProject(
              name: _displayName(file),
              parentId: _personalParentId,
              image: file.file,
            );
          }
        }
      } else {
        await _importIntoTeam(_teamId!);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${widget.files.length} dosya eklendi.')),
      );
      Navigator.of(context).pop();
    } catch (error) {
      _showError('Dosyalar aktarılamadı: $error');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _importIntoTeam(String teamId) async {
    final storage = TeamStorageService();
    for (final file in widget.files) {
      if (file.kind == ExternalFileKind.image) {
        final imageUrl = await storage.uploadImage(teamId, file.file);
        await _teamFolderService.createImageProject(
          teamId: teamId,
          name: _displayName(file),
          imageUrl: imageUrl,
          parentId: _teamParentId,
        );
      } else {
        final render = await PdfPageRenderer.renderPage(pdfFile: file.file);
        final imageUrl = await storage.uploadImage(
          teamId,
          File(render.imagePath),
        );
        final pdfUrl = await storage.uploadPdf(teamId, File(render.pdfPath));
        await _teamFolderService.createPdfProject(
          teamId: teamId,
          name: _displayName(file),
          imageUrl: imageUrl,
          pdfUrl: pdfUrl,
          pageIndex: render.pageIndex,
          pageCount: render.pageCount,
          parentId: _teamParentId,
        );
      }
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    final teams = ref.watch(teamControllerProvider).teams;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final editableTeams = teams
        .where((team) => team.getMember(uid)?.canEdit ?? false)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('SunDraw’a aktar')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '${widget.files.length} dosya aktarılacak',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            ...widget.files.map(
              (file) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  file.kind == ExternalFileKind.pdf
                      ? Icons.picture_as_pdf_outlined
                      : Icons.image_outlined,
                ),
                title: Text(
                  file.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(file.mimeType),
              ),
            ),
            const Divider(height: 32),
            SegmentedButton<_ImportDestination>(
              segments: const [
                ButtonSegment(
                  value: _ImportDestination.personal,
                  label: Text('Kişisel alan'),
                  icon: Icon(Icons.person_outline),
                ),
                ButtonSegment(
                  value: _ImportDestination.team,
                  label: Text('Takım'),
                  icon: Icon(Icons.groups_outlined),
                ),
              ],
              selected: {_destination},
              onSelectionChanged: _isSaving
                  ? null
                  : (value) => setState(() => _destination = value.first),
            ),
            const SizedBox(height: 20),
            if (_destination == _ImportDestination.personal)
              _PersonalFolderPicker(
                folders: _personalFolders,
                selectedId: _personalParentId,
                onChanged: (value) => setState(() => _personalParentId = value),
              )
            else
              _TeamFolderPicker(
                teams: editableTeams,
                selectedTeamId: _teamId,
                selectedFolderId: _teamParentId,
                uid: uid,
                onTeamChanged: (value) => setState(() {
                  _teamId = value;
                  _teamParentId = null;
                }),
                onFolderChanged: (value) =>
                    setState(() => _teamParentId = value),
              ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _isSaving ? null : _import,
              icon: _isSaving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_to_photos_outlined),
              label: Text(_isSaving ? 'Aktarılıyor...' : 'Ekle'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonalFolderPicker extends StatelessWidget {
  final Map<String, FolderItem>? folders;
  final String? selectedId;
  final ValueChanged<String?> onChanged;

  const _PersonalFolderPicker({
    required this.folders,
    required this.selectedId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (folders == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final items =
        folders!.values
            .where(
              (item) =>
                  item.type == FolderItemType.folder && item.deletedAt == null,
            )
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    return DropdownButtonFormField<String?>(
      initialValue: selectedId,
      decoration: const InputDecoration(
        border: OutlineInputBorder(),
        labelText: 'Kişisel hedef klasör',
      ),
      items: [
        const DropdownMenuItem<String?>(value: null, child: Text('Kök klasör')),
        ...items.map(
          (item) =>
              DropdownMenuItem<String?>(value: item.id, child: Text(item.name)),
        ),
      ],
      onChanged: onChanged,
    );
  }
}

class _TeamFolderPicker extends StatelessWidget {
  final List<Team> teams;
  final String? selectedTeamId;
  final String? selectedFolderId;
  final String uid;
  final ValueChanged<String?> onTeamChanged;
  final ValueChanged<String?> onFolderChanged;

  const _TeamFolderPicker({
    required this.teams,
    required this.selectedTeamId,
    required this.selectedFolderId,
    required this.uid,
    required this.onTeamChanged,
    required this.onFolderChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (teams.isEmpty) {
      return const Text('Dosya ekleyebileceğiniz bir takım bulunamadı.');
    }
    final selectedTeam = teams
        .where((team) => team.id == selectedTeamId)
        .firstOrNull;
    return Column(
      children: [
        DropdownButtonFormField<String>(
          initialValue: selectedTeamId,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            labelText: 'Takım',
          ),
          items: teams
              .map(
                (team) =>
                    DropdownMenuItem(value: team.id, child: Text(team.name)),
              )
              .toList(),
          onChanged: onTeamChanged,
        ),
        if (selectedTeam != null) ...[
          const SizedBox(height: 12),
          StreamBuilder<List<TeamFolderItem>>(
            stream: TeamFolderService().watchFolders(selectedTeam.id),
            builder: (context, snapshot) {
              final isCaptain = selectedTeam.getMember(uid)?.isCaptain ?? false;
              final folders =
                  (snapshot.data ?? const <TeamFolderItem>[])
                      .where(
                        (item) =>
                            item.isFolder &&
                            !item.isTrashed &&
                            item.canEditFolder(uid, isCaptain: isCaptain),
                      )
                      .toList()
                    ..sort((a, b) => a.name.compareTo(b.name));
              return DropdownButtonFormField<String?>(
                key: ValueKey(selectedTeam.id),
                initialValue: selectedFolderId,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Takım hedef klasörü',
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Takım kökü'),
                  ),
                  ...folders.map(
                    (folder) => DropdownMenuItem<String?>(
                      value: folder.id,
                      child: Text(folder.name),
                    ),
                  ),
                ],
                onChanged: snapshot.hasData ? onFolderChanged : null,
              );
            },
          ),
        ],
      ],
    );
  }
}
