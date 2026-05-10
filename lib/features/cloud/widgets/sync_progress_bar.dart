import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/data_sync_engine.dart';

/// Progress bar for large upload operations
class SyncProgressBar extends ConsumerWidget {
  final bool showDetails;
  final EdgeInsets padding;
  
  const SyncProgressBar({
    super.key,
    this.showDetails = true,
    this.padding = const EdgeInsets.all(16.0),
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncStatusAsync = ref.watch(syncStatusProvider);
    final syncProgressAsync = ref.watch(syncProgressProvider);
    
    return syncStatusAsync.when(
      data: (status) {
        if (status != SyncStatus.syncing) {
          return const SizedBox.shrink();
        }
        
        return syncProgressAsync.when(
          data: (progress) => _buildProgressBar(context, progress),
          loading: () => _buildLoadingBar(context),
          error: (error, stack) => const SizedBox.shrink(),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (error, stack) => const SizedBox.shrink(),
    );
  }

  Widget _buildProgressBar(BuildContext context, SyncProgress progress) {
    if (progress.total == 0) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showDetails) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Senkronizasyon',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${progress.current}/${progress.total}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          
          // Progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress.percentage,
              backgroundColor: Colors.grey[300],
              valueColor: AlwaysStoppedAnimation<Color>(
                Theme.of(context).primaryColor,
              ),
              minHeight: 6,
            ),
          ),
          
          if (showDetails && progress.currentItem.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'İşleniyor: ${_formatItemType(progress.currentItem)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey[600],
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLoadingBar(BuildContext context) {
    return Container(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDetails) ...[
            Text(
              'Senkronizasyon hazırlanıyor...',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
          ],
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              backgroundColor: Colors.grey[300],
              valueColor: AlwaysStoppedAnimation<Color>(
                Theme.of(context).primaryColor,
              ),
              minHeight: 6,
            ),
          ),
        ],
      ),
    );
  }

  String _formatItemType(String itemType) {
    switch (itemType.toLowerCase()) {
      case 'datatype.project':
        return 'Proje';
      case 'datatype.image':
        return 'Görsel';
      case 'datatype.measurement':
        return 'Ölçüm';
      case 'datatype.canvas':
        return 'Çizim';
      case 'datatype.settings':
        return 'Ayarlar';
      default:
        return itemType;
    }
  }
}