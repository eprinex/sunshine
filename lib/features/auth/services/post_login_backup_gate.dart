import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/services/backup/restore_service.dart';
import 'package:sunshine_life_hub/services/backup/restore_signal.dart';
import 'package:sunshine_life_hub/widgets/backup_dialogs.dart';
import 'package:uuid/uuid.dart';

/// Ana menüye gelmeden önce bulut yedeği varsa geri yükleme sorar.
///
/// Ayrıca uygulama yeniden yüklenince (fresh install) local veriler
/// temizlenerek cloud restore ekranı tetiklenir.
class PostLoginBackupGate {
  static const _kRestoreChecked = 'backup_restore_checked';
  static const _kInstallId = 'app_install_id';

  /// Fresh install tespiti: SharedPreferences'daki install_id her yüklemede
  /// sıfırlandığından değişirse local veriyi sil ve restore sor.
  static Future<void> clearLocalDataOnFreshInstall() async {
    final prefs = await SharedPreferences.getInstance();

    // install_id SharedPreferences'da yoksa bu fresh install.
    // (flutter run --uninstall veya tam silip yükleme durumunda da çalışır)
    final existingId = prefs.getString(_kInstallId);
    if (existingId == null) {
      // Fresh install — local annotasyon dosyalarını sil
      await _clearLocalAnnotationFiles();
      // restore bayrağını da sıfırla ki cloud restore sorulsun
      await prefs.remove(_kRestoreChecked);
      // Yeni install ID kaydet
      await prefs.setString(_kInstallId, const Uuid().v4());
      debugPrint('[PostLoginBackupGate] Fresh install detected — local data cleared');
    }
  }

  static Future<void> _clearLocalAnnotationFiles() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final annotationsDir = Directory('${dir.path}/sunshine_annotations');
      if (await annotationsDir.exists()) {
        await annotationsDir.delete(recursive: true);
        debugPrint('[PostLoginBackupGate] Cleared sunshine_annotations directory');
      }

      // SharedPreferences'daki task verilerini de sil
      final prefs = await SharedPreferences.getInstance();
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        await prefs.remove('tasks_storage_$uid');
        await prefs.remove('folders_storage_$uid');
      }
      await prefs.remove('tasks_storage_guest');
      await prefs.remove('folders_storage_guest');
      await prefs.remove('tasks_v2');
      await prefs.remove('task_folders');
      debugPrint('[PostLoginBackupGate] Cleared task data from SharedPreferences');
    } catch (e) {
      debugPrint('[PostLoginBackupGate] Error clearing local data: $e');
    }
  }

  static Future<void> maybePrompt(BuildContext context) async {
    if (FirebaseAuth.instance.currentUser == null) return;

    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_kRestoreChecked) == true) return;

    try {
      final restoreService = RestoreService.getInstance();
      final hasBackup = await restoreService
          .hasCloudBackup()
          .timeout(const Duration(seconds: 15), onTimeout: () => false);

      if (!context.mounted) return;

      if (hasBackup) {
        final metadata = await restoreService.getBackupMetadata();
        if (metadata != null && context.mounted) {
          final shouldRestore = await FirstTimeBackupFoundDialog.show(
            context,
            metadata,
          );
          if (shouldRestore == true && context.mounted) {
            await restoreService.restoreAll(onProgress: (_) {});
            RestoreSignal.notifyDataRestored();
          }
        }
      }
    } catch (_) {}

    await prefs.setBool(_kRestoreChecked, true);
  }
}
