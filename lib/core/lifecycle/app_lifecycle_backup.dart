import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/core/config/app_bootstrap.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_draw_controller.dart';
import 'package:sunshine_life_hub/models/backup/backup_enums.dart';
import 'package:sunshine_life_hub/services/backup/backup_logger.dart';
import 'package:sunshine_life_hub/services/backup/backup_service.dart';

class AppLifecycleBackup extends ConsumerStatefulWidget {
  final Widget child;
  const AppLifecycleBackup({super.key, required this.child});

  @override
  ConsumerState<AppLifecycleBackup> createState() => _AppLifecycleBackupState();
}

class _AppLifecycleBackupState extends ConsumerState<AppLifecycleBackup>
    with WidgetsBindingObserver {
  DateTime? _lastBackgroundBackup;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      unawaited(_onBackground());
    }
  }

  Future<void> _onBackground() async {
    if (!AppBootstrap.firebaseReady) return;
    if (FirebaseAuth.instance.currentUser == null) return;

    final now = DateTime.now();
    if (_lastBackgroundBackup != null &&
        now.difference(_lastBackgroundBackup!) < const Duration(seconds: 5)) {
      return;
    }
    if (_running) return;

    _running = true;
    _lastBackgroundBackup = now;

    try {
      await ref.read(annotateControllerProvider.notifier).flushPendingSave();

      final team = ref.read(teamDrawControllerProvider);
      if (team.teamId != null && team.projectId != null) {
        await ref.read(teamDrawControllerProvider.notifier).saveAnnotations();
      }

      final backup = await BackupService.getInstance();
      await backup
          .runBackupNow(type: BackupType.delta)
          .timeout(const Duration(seconds: 25), onTimeout: () {
        BackupLogger.warning('Background backup timed out');
      });
    } catch (e, st) {
      BackupLogger.error('Background backup failed', e, st);
    } finally {
      _running = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
