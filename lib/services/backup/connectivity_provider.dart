import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/services/backup/connectivity_service.dart';
import 'package:sunshine_life_hub/services/backup/offline_queue_manager.dart';

/// Provider for connectivity service
final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  throw UnimplementedError(
    'ConnectivityService must be initialized with SharedPreferences. '
    'Use connectivityServiceFutureProvider instead.',
  );
});

/// Future provider for connectivity service initialization
final connectivityServiceFutureProvider = FutureProvider<ConnectivityService>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  final offlineQueue = OfflineQueueManager(prefs);
  final service = ConnectivityService(offlineQueue: offlineQueue);
  
  // Initialize connectivity monitoring
  await service.initialize();
  
  return service;
});

/// Provider for connectivity status
final connectivityStatusProvider = StreamProvider<bool>((ref) async* {
  final service = await ref.watch(connectivityServiceFutureProvider.future);
  
  // Emit initial status
  yield service.isOnline;
  
  // Note: For real-time updates, you would need to expose a stream from ConnectivityService
  // For now, this provides the initial status
});
