import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/services/backup/backup_service.dart';
import 'package:sunshine_life_hub/services/backup/connectivity_service.dart';
import 'package:sunshine_life_hub/services/backup/offline_queue_manager.dart';

/// Firebase yedekleme altyapısını uygulama başlangıcında hazırlar.
class BackupBootstrap {
  BackupBootstrap._();

  static ConnectivityService? connectivityService;

  static Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final offlineQueue = OfflineQueueManager(prefs);
    connectivityService = ConnectivityService(offlineQueue: offlineQueue);
    await connectivityService!.initialize();
    await BackupService.getInstance();
  }
}
