import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_screen.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_draw_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/widgets/drawing_users_bar.dart';
import 'package:sunshine_life_hub/features/team_collab/widgets/freeze_button.dart';
import 'package:sunshine_life_hub/features/team_collab/widgets/role_badge.dart';
import 'package:sunshine_life_hub/features/annotate/widgets/video_call_screen.dart';

class TeamDrawScreen extends ConsumerStatefulWidget {
  final String teamId;
  final String projectId;
  final String projectName;
  final String? imagePath;
  final TeamRole role;

  const TeamDrawScreen({
    super.key,
    required this.teamId,
    required this.projectId,
    required this.projectName,
    this.imagePath,
    required this.role,
  });

  @override
  ConsumerState<TeamDrawScreen> createState() => _TeamDrawScreenState();
}

class _TeamDrawScreenState extends ConsumerState<TeamDrawScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(teamDrawControllerProvider.notifier).joinProject(
            teamId: widget.teamId,
            projectId: widget.projectId,
            role: widget.role,
          );
    });
  }

  @override
  void dispose() {
    final notifier = ref.read(teamDrawControllerProvider.notifier);
    super.dispose();
    notifier.saveAnnotations();
    notifier.leaveProject();
  }

  @override
  Widget build(BuildContext context) {
    final drawState = ref.watch(teamDrawControllerProvider);
    final annotateState = ref.watch(annotateControllerProvider);
    final annotateCtrl = ref.read(annotateControllerProvider.notifier);

    final projectItem = ProjectItem(
      id: widget.projectId,
      name: widget.projectName,
      type: widget.imagePath != null ? ProjectType.image : ProjectType.canvas,
      createdAt: DateTime.now(),
      imagePath: widget.imagePath,
    );

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            ref.read(teamDrawControllerProvider.notifier).saveAnnotations();
            Navigator.pop(context);
          },
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.circle,
              size: 8,
              color: drawState.isConnected ? Colors.green : Colors.red,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                widget.projectName,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            RoleBadge(role: widget.role),
          ],
        ),
        actions: [
          if (drawState.isFrozen)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Chip(
                label: Text('DONDURULDU', style: TextStyle(fontSize: 10)),
                backgroundColor: Color(0xFFEF4444),
                labelStyle: TextStyle(color: Colors.white),
                padding: EdgeInsets.zero,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          if (drawState.canFreeze) FreezeButton(teamId: widget.teamId, projectId: widget.projectId),
          IconButton(
            icon: const Icon(Icons.video_call_rounded),
            tooltip: 'Video Konferans',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => VideoCallScreen(teamId: widget.teamId),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Geri Al',
            onPressed: annotateState.undoStack.isNotEmpty && !drawState.isViewOnly ? annotateCtrl.undo : null,
            icon: const Icon(Icons.undo),
          ),
          IconButton(
            tooltip: 'İleri Al',
            onPressed: annotateState.redoStack.isNotEmpty && !drawState.isViewOnly ? annotateCtrl.redo : null,
            icon: const Icon(Icons.redo),
          ),
          if (annotateState.selectedAnnotationId != null && !drawState.isViewOnly)
            IconButton(
              tooltip: 'Seçili Ölçümü Sil',
              onPressed: () =>
                  annotateCtrl.softDeleteAnnotation(annotateState.selectedAnnotationId!),
              icon: const Icon(Icons.delete, color: Colors.red),
            ),
        ],
      ),
      body: Column(
        children: [
          DrawingUsersBar(users: drawState.activeUsers),
          if (drawState.isViewOnly && !drawState.isFrozen)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 6),
              color: Colors.orange.shade100,
              child: const Text(
                'Salt okunur mod – gezinebilir ve ölçüm detaylarını görebilirsiniz',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.orange),
              ),
            ),
          if (drawState.isFrozen && !drawState.canFreeze)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 6),
              color: Colors.red.shade50,
              child: const Text(
                'Proje donduruldu – salt okunur görüntüleme modu',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.red),
              ),
            ),
          Expanded(
            child: AnnotateScreen(
              projectItem: projectItem,
              teamCollaborationMode: true,
              readOnly: drawState.isViewOnly,
            ),
          ),
        ],
      ),
    );
  }
}

