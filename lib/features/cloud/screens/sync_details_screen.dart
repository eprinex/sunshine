import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../widgets/sync_status_widget.dart';
import '../widgets/sync_status_indicator.dart';
import '../widgets/offline_status_indicator.dart';
import '../widgets/error_recovery_widget.dart';
import 'system_validation_screen.dart';
import '../services/data_sync_engine.dart';
import '../services/offline_queue_manager.dart' as offline;
import '../services/error_recovery_manager.dart';
import '../interfaces/cloud_interfaces.dart';

/// Detailed sync information screen
class SyncDetailsScreen extends ConsumerWidget {
  const SyncDetailsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Senkronizasyon Detayları'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Current Status Card
            _buildCurrentStatusCard(context, ref),
            const SizedBox(height: 16),
            
            // Sync Statistics Card
            _buildSyncStatisticsCard(context, ref),
            const SizedBox(height: 16),
            
            // Offline Queue Card
            _buildOfflineQueueCard(context, ref),
            const SizedBox(height: 16),
            
            // Manual Actions Card
            _buildManualActionsCard(context, ref),
            const SizedBox(height: 16),
            
            // Sync History Card
            _buildSyncHistoryCard(context, ref),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentStatusCard(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mevcut Durum',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            
            const SyncStatusWidget(
              compact: false,
              showProgressBar: true,
            ),
            
            const SizedBox(height: 12),
            const LastSyncTimeWidget(),
          ],
        ),
      ),
    );
  }

  Widget _buildSyncStatisticsCard(BuildContext context, WidgetRef ref) {
    final syncStatsAsync = ref.watch(syncStatisticsProvider);
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Senkronizasyon İstatistikleri',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            
            syncStatsAsync.when(
              data: (stats) => Column(
                children: [
                  _buildStatRow('Toplam Senkronize Edilen', '${stats.totalSynced}'),
                  _buildStatRow('Başarılı İşlemler', '${stats.successful}'),
                  _buildStatRow('Başarısız İşlemler', '${stats.failed}'),
                  _buildStatRow('Çakışma Sayısı', '${stats.conflicts}'),
                  _buildStatRow('Ortalama Süre', '${stats.averageDuration.inSeconds}s'),
                ],
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Text('Hata: $error'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOfflineQueueCard(BuildContext context, WidgetRef ref) {
    final queueStatusAsync = ref.watch(offline.queueStatusProvider);
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Çevrimdışı Kuyruk',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                const OfflineStatusIndicator(
                  showLabel: true,
                  size: 18,
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            queueStatusAsync.when(
              data: (status) => Column(
                children: [
                  _buildStatRow('Durum', status == QueueStatus.idle ? 'Boşta' : status == QueueStatus.processing ? 'İşleniyor' : 'Hata'),
                  const SizedBox(height: 8),
                  Text(
                    status == QueueStatus.processing 
                        ? 'Veriler senkronize ediliyor...'
                        : status == QueueStatus.error
                            ? 'Senkronizasyon hatası'
                            : 'Tüm veriler senkronize',
                    style: TextStyle(
                      color: status == QueueStatus.error ? Colors.red : Colors.grey[600],
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Text('Hata: $error'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManualActionsCard(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Manuel İşlemler',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            
            Row(
              children: [
                Expanded(
                  child: ManualSyncButton(showLabel: true),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _clearCache(ref),
                    icon: const Icon(Icons.clear_all),
                    label: const Text('Önbelleği Temizle'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            
            const SizedBox(height: 12),
            
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const SystemValidationScreen(),
                  ),
                ),
                icon: const Icon(Icons.verified_user),
                label: const Text('Sistem Doğrulaması'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purple,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
            
            const SizedBox(height: 12),
            
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ErrorLogsScreen(),
                  ),
                ),
                icon: const Icon(Icons.bug_report),
                label: const Text('Hata Günlüklerini Görüntüle'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey[700],
                  foregroundColor: Colors.white,
                ),
              ),
            ),
            
            const SizedBox(height: 12),
            
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _showEmergencyRecovery(context, ref),
                icon: const Icon(Icons.healing),
                label: const Text('Acil Durum Geri Yükleme'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSyncHistoryCard(BuildContext context, WidgetRef ref) {
    final syncHistoryAsync = ref.watch(syncHistoryProvider);
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Son Senkronizasyon Geçmişi',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            
            syncHistoryAsync.when(
              data: (history) => Column(
                children: history.take(5).map((entry) => 
                  _buildHistoryEntry(context, entry)
                ).toList(),
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Text('Hata: $error'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryEntry(BuildContext context, SyncHistoryEntry entry) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: entry.success ? Colors.green[50] : Colors.red[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: entry.success ? Colors.green[200]! : Colors.red[200]!,
        ),
      ),
      child: Row(
        children: [
          Icon(
            entry.success ? Icons.check_circle : Icons.error,
            color: entry.success ? Colors.green : Colors.red,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${entry.itemCount} öğe senkronize edildi',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                Text(
                  _formatDateTime(entry.timestamp),
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${entry.duration.inSeconds}s',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  String _formatLastAttempt(DateTime? lastAttempt) {
    if (lastAttempt == null) return 'Hiç';
    
    final now = DateTime.now();
    final difference = now.difference(lastAttempt);
    
    if (difference.inMinutes < 1) {
      return 'Az önce';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes} dakika önce';
    } else {
      return '${difference.inHours} saat önce';
    }
  }

  String _formatDateTime(DateTime dateTime) {
    return '${dateTime.day}/${dateTime.month}/${dateTime.year} '
           '${dateTime.hour.toString().padLeft(2, '0')}:'
           '${dateTime.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _clearCache(WidgetRef ref) async {
    // Implementation would clear cache
  }

  Future<void> _showEmergencyRecovery(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.healing, color: Colors.red),
            SizedBox(width: 8),
            Text('Acil Durum Geri Yükleme'),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Bu işlem şunları yapar:',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 8),
            Text('• Tüm yerel verileri temizler'),
            Text('• Cloud\'dan tüm verileri yeniden indirir'),
            Text('• Bozuk dosyaları düzeltir'),
            Text('• Senkronizasyon sorunlarını çözer'),
            SizedBox(height: 12),
            Text(
              'Bu işlem geri alınamaz ve internet bağlantısı gerektirir.',
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text(
              'Geri Yükle',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (result == true && context.mounted) {
      await _performEmergencyRecovery(ref, context);
    }
  }

  Future<void> _performEmergencyRecovery(WidgetRef ref, BuildContext context) async {
    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Acil durum geri yükleme işlemi devam ediyor...'),
            SizedBox(height: 8),
            Text(
              'Bu işlem birkaç dakika sürebilir.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );

    try {
      final errorManager = ref.read(errorRecoveryManagerProvider);
      final result = await errorManager.performEmergencyRecovery();
      
      if (context.mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        
        if (result.success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Acil durum geri yükleme tamamlandı! ${result.restoredItemCount ?? 0} öğe geri yüklendi.',
              ),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 5),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Geri yükleme başarısız: ${result.error}'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Hata: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

// Mock data classes and providers
class SyncStatistics {
  final int totalSynced;
  final int successful;
  final int failed;
  final int conflicts;
  final Duration averageDuration;

  const SyncStatistics({
    required this.totalSynced,
    required this.successful,
    required this.failed,
    required this.conflicts,
    required this.averageDuration,
  });
}

class SyncHistoryEntry {
  final DateTime timestamp;
  final bool success;
  final int itemCount;
  final Duration duration;

  const SyncHistoryEntry({
    required this.timestamp,
    required this.success,
    required this.itemCount,
    required this.duration,
  });
}

final syncStatisticsProvider = FutureProvider<SyncStatistics>((ref) async {
  // Mock implementation
  return const SyncStatistics(
    totalSynced: 156,
    successful: 152,
    failed: 4,
    conflicts: 2,
    averageDuration: Duration(seconds: 3),
  );
});

final syncHistoryProvider = FutureProvider<List<SyncHistoryEntry>>((ref) async {
  // Mock implementation
  return [
    SyncHistoryEntry(
      timestamp: DateTime.now().subtract(const Duration(minutes: 5)),
      success: true,
      itemCount: 3,
      duration: const Duration(seconds: 2),
    ),
    SyncHistoryEntry(
      timestamp: DateTime.now().subtract(const Duration(hours: 1)),
      success: true,
      itemCount: 7,
      duration: const Duration(seconds: 4),
    ),
    SyncHistoryEntry(
      timestamp: DateTime.now().subtract(const Duration(hours: 3)),
      success: false,
      itemCount: 0,
      duration: const Duration(seconds: 1),
    ),
  ];
});