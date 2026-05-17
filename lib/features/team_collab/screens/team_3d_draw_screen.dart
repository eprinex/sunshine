import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_draw_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/canvas_3d_workspace_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/widgets/drawing_users_bar.dart';
import 'package:sunshine_life_hub/features/team_collab/widgets/freeze_button.dart';
import 'package:sunshine_life_hub/features/team_collab/widgets/role_badge.dart';
import 'package:sunshine_life_hub/features/annotate/widgets/video_call_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/widgets/industrial_templates.dart';

class Team3dDrawScreen extends ConsumerStatefulWidget {
  final String teamId;
  final String projectId;
  final String projectName;
  final TeamRole role;

  const Team3dDrawScreen({
    super.key,
    required this.teamId,
    required this.projectId,
    required this.projectName,
    required this.role,
  });

  @override
  ConsumerState<Team3dDrawScreen> createState() => _Team3dDrawScreenState();
}

class _Team3dDrawScreenState extends ConsumerState<Team3dDrawScreen> {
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
    ref.read(teamDrawControllerProvider.notifier).leaveProject();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final drawState = ref.watch(teamDrawControllerProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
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
          if (drawState.canFreeze)
            FreezeButton(teamId: widget.teamId, projectId: widget.projectId),
          if (drawState.canEdit)
            IconButton(
              icon: const Icon(Icons.storefront_rounded),
              tooltip: '3D Mağaza',
              onPressed: () => showIndustrialTemplatesSheet(context),
            ),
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
                'Salt okunur mod',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.orange),
              ),
            ),
          Expanded(
            child: Canvas3dWorkspaceScreen(
              teamId: widget.teamId,
              projectId: widget.projectId,
              canEdit: drawState.canEdit,
            ),
          ),
        ],
      ),
    );
  }
}
