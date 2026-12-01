import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/services/backup/delta_sync_manager.dart';
import 'sync_status_indicator.dart';
import 'sync_progress_bar.dart';
import 'offline_status_indicator.dart';
import '../services/data_sync_engine.dart';

/// Comprehensive sync status widget for status bar
class SyncStatusWidget extends ConsumerWidget {
  final bool compact;
  final bool showProgressBar;
  
  const SyncStatusWidget({
    super.key,
    this.compact = false,
    this.showProgressBar = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (compact) {
      return _buildCompactView(context, ref);
    } else {
      return _buildFullView(context, ref);
    }
  }

  Widget _buildCompactView(BuildContext context, WidgetRef ref) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const OfflineStatusIndicator(
          showLabel: false,
          size: 16,
        ),
        const SizedBox(width: 8),
        const SyncStatusIndicator(
          showLabel: false,
          size: 16,
        ),
      ],
    );
  }

  Widget _buildFullView(BuildContext context, WidgetRef ref) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Expanded(
              child: SyncStatusIndicator(
                showLabel: true,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            const OfflineStatusIndicator(
              showLabel: true,
              size: 18,
            ),
          ],
        ),
        if (showProgressBar)
          const SyncProgressBar(
            showDetails: true,
            padding: EdgeInsets.only(top: 8),
          ),
      ],
    );
  }
}

/// Last sync time widget
class LastSyncTimeWidget extends ConsumerWidget {
  const LastSyncTimeWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lastSyncTime = ref.watch(lastSyncTimeProvider);
    
    return lastSyncTime.when(
      data: (time) {
        if (time == null) {
          return const Text(
            'Henüz senkronize edilmedi',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 12,
            ),
          );
        }
        
        final now = DateTime.now();
        final difference = now.difference(time);
        
        String timeText;
        if (difference.inMinutes < 1) {
          timeText = 'Az önce';
        } else if (difference.inHours < 1) {
          timeText = '${difference.inMinutes} dakika önce';
        } else if (difference.inDays < 1) {
          timeText = '${difference.inHours} saat önce';
        } else {
          timeText = '${difference.inDays} gün önce';
        }
        
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.access_time,
              size: 14,
              color: Colors.grey[600],
            ),
            const SizedBox(width: 4),
            Text(
              'Son senkronizasyon: $timeText',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 12,
              ),
            ),
          ],
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (error, stack) => const SizedBox.shrink(),
    );
  }
}

/// Manual sync button
class ManualSyncButton extends ConsumerWidget {
  final bool showLabel;
  
  const ManualSyncButton({
    super.key,
    this.showLabel = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncStatusAsync = ref.watch(syncStatusProvider);
    
    return syncStatusAsync.when(
      data: (status) {
        final isLoading = status == SyncStatus.syncing;
        
        return ElevatedButton.icon(
          onPressed: isLoading ? null : () => _performManualSync(ref),
          icon: isLoading
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Colors.grey[400]!,
                    ),
                  ),
                )
              : const Icon(Icons.sync, size: 16),
          label: showLabel
              ? Text(isLoading ? 'Senkronize ediliyor...' : 'Manuel Senkronizasyon')
              : const SizedBox.shrink(),
          style: ElevatedButton.styleFrom(
            padding: showLabel 
                ? const EdgeInsets.symmetric(horizontal: 16, vertical: 8)
                : const EdgeInsets.all(8),
          ),
        );
      },
      loading: () => const CircularProgressIndicator(),
      error: (error, stack) => const Icon(Icons.error),
    );
  }

  Future<void> _performManualSync(WidgetRef ref) async {
    try {
      final syncEngine = ref.read(dataSyncEngineProvider);
      await syncEngine.performManualSync();
    } catch (e) {
      // Error handling will be done by the sync engine
    }
  }
}

/// Last sync time provider
final lastSyncTimeProvider = FutureProvider<DateTime?>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  return DeltaSyncManager(prefs).getLastSyncTime();
});