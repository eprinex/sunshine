import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_draw_controller.dart';

class FreezeButton extends ConsumerWidget {
  final String teamId;
  final String projectId;

  const FreezeButton({
    super.key,
    required this.teamId,
    required this.projectId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drawState = ref.watch(teamDrawControllerProvider);

    return IconButton(
      icon: Icon(
        drawState.isFrozen ? Icons.lock_rounded : Icons.lock_open_rounded,
        color: drawState.isFrozen ? Colors.red : null,
      ),
      tooltip: drawState.isFrozen ? 'Kilidi Aç' : 'Dondur',
      onPressed: () {
        ref.read(teamDrawControllerProvider.notifier).toggleFreeze();
      },
    );
  }
}
