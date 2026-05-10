import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/sync/sync_service.dart';
import 'package:sunshine_life_hub/features/sync/models/sync_status_model.dart';

/// Sync State
class SyncState {
  final bool isSyncing;
  final DateTime? lastSyncTime;
  final int pendingChanges;
  final String? error;
  final double? progress;

  const SyncState({
    this.isSyncing = false,
    this.lastSyncTime,
    this.pendingChanges = 0,
    this.error,
    this.progress,
  });

  SyncState copyWith({
    bool? isSyncing,
    DateTime? lastSyncTime,
    int? pendingChanges,
    String? error,
    double? progress,
  }) =>
      SyncState(
        isSyncing: isSyncing ?? this.isSyncing,
        lastSyncTime: lastSyncTime ?? this.lastSyncTime,
        pendingChanges: pendingChanges ?? this.pendingChanges,
        error: error ?? this.error,
        progress: progress ?? this.progress,
      );
}

/// Sync Notifier (Riverpod 3.0)
class SyncNotifier extends Notifier<SyncState> {
  SyncService? _syncService;

  @override
  SyncState build() {
    // Sync service will be initialized when needed
    // For now, return initial state
    return const SyncState();
  }

  void _listenToSyncStatus() {
    if (_syncService == null) return;
    
    _syncService!.syncStatusStream.listen((status) {
      switch (status.type) {
        case SyncStatusType.syncing:
          state = state.copyWith(isSyncing: true, error: null);
          break;
        case SyncStatusType.success:
          state = state.copyWith(
            isSyncing: false,
            lastSyncTime: DateTime.now(),
            error: null,
          );
          break;
        case SyncStatusType.error:
          state = state.copyWith(
            isSyncing: false,
            error: status.message,
          );
          break;
        case SyncStatusType.idle:
          state = state.copyWith(isSyncing: false);
          break;
      }
    });
  }

  Future<void> manualSync() async {
    if (_syncService == null) {
      state = state.copyWith(error: 'Sync service not initialized');
      return;
    }
    
    try {
      await _syncService!.fullSync();
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }
}

/// Sync Provider (Riverpod 3.0)
final syncProvider = NotifierProvider<SyncNotifier, SyncState>(() {
  return SyncNotifier();
});
