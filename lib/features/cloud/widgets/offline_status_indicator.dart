import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../interfaces/cloud_interfaces.dart';
import '../services/offline_queue_manager.dart';

/// Offline status indicator widget
class OfflineStatusIndicator extends ConsumerWidget {
  final bool showLabel;
  final double size;
  
  const OfflineStatusIndicator({
    super.key,
    this.showLabel = true,
    this.size = 20.0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queueStatusAsync = ref.watch(queueStatusProvider);
    
    return queueStatusAsync.when(
      data: (status) => _buildStatusIndicator(context, status),
      loading: () => const SizedBox.shrink(),
      error: (error, stack) => const SizedBox.shrink(),
    );
  }

  Widget _buildStatusIndicator(BuildContext context, QueueStatus status) {
    if (status == QueueStatus.idle) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: status == QueueStatus.processing ? Colors.orange[100] : Colors.red[100],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: status == QueueStatus.processing ? Colors.orange[300]! : Colors.red[300]!,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            status == QueueStatus.processing ? Icons.cloud_sync : Icons.cloud_off,
            size: size,
            color: status == QueueStatus.processing ? Colors.orange[700] : Colors.red[700],
          ),
          if (showLabel) ...[
            const SizedBox(width: 6),
            Text(
              status == QueueStatus.processing 
                  ? 'Senkronizasyon'
                  : 'Çevrimdışı',
              style: TextStyle(
                color: status == QueueStatus.processing ? Colors.orange[700] : Colors.red[700],
                fontSize: size * 0.7,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

