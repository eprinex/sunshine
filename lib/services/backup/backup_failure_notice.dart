import 'package:flutter/material.dart';

/// Otomatik yedek hatasını bir kez gösterir. Latch BackupService'tedir.
class BackupFailureNotice {
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static void show(String message, void Function() onMissed) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final messenger = messengerKey.currentState;
      if (messenger == null) {
        onMissed();
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 4),
        ),
      );
    });
  }
}
