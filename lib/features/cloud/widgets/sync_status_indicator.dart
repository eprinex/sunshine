import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/data_sync_engine.dart';

/// Animated sync status indicator widget
class SyncStatusIndicator extends ConsumerWidget {
  final bool showLabel;
  final double size;
  
  const SyncStatusIndicator({
    super.key,
    this.showLabel = true,
    this.size = 24.0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncStatusAsync = ref.watch(syncStatusProvider);
    final syncProgressAsync = ref.watch(syncProgressProvider);
    
    return syncStatusAsync.when(
      data: (status) => _buildStatusIndicator(
        context, 
        status, 
        syncProgressAsync.value,
      ),
      loading: () => _buildLoadingIndicator(),
      error: (error, stack) => _buildErrorIndicator(context),
    );
  }

  Widget _buildStatusIndicator(
    BuildContext context, 
    SyncStatus status, 
    SyncProgress? progress,
  ) {
    switch (status) {
      case SyncStatus.idle:
        return _buildIdleIndicator(context);
      case SyncStatus.syncing:
        return _buildSyncingIndicator(context, progress);
      case SyncStatus.completed:
        return _buildCompletedIndicator(context);
      case SyncStatus.error:
        return _buildErrorIndicator(context);
    }
  }

  Widget _buildIdleIndicator(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.cloud_done,
          size: size,
          color: Colors.green,
        ),
        if (showLabel) ...[
          const SizedBox(width: 8),
          Text(
            'Senkronize',
            style: TextStyle(
              color: Colors.green,
              fontSize: size * 0.6,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSyncingIndicator(BuildContext context, SyncProgress? progress) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            value: progress?.percentage,
            valueColor: AlwaysStoppedAnimation<Color>(
              Theme.of(context).primaryColor,
            ),
          ),
        ),
        if (showLabel) ...[
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Senkronize ediliyor...',
                style: TextStyle(
                  color: Theme.of(context).primaryColor,
                  fontSize: size * 0.6,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (progress != null && progress.total > 0)
                Text(
                  '${progress.current}/${progress.total}',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: size * 0.5,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildCompletedIndicator(BuildContext context) {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 500),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.scale(
          scale: 1.0 + (value * 0.2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle,
                size: size,
                color: Colors.green,
              ),
              if (showLabel) ...[
                const SizedBox(width: 8),
                Text(
                  'Tamamlandı',
                  style: TextStyle(
                    color: Colors.green,
                    fontSize: size * 0.6,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildErrorIndicator(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.error_outline,
          size: size,
          color: Colors.red,
        ),
        if (showLabel) ...[
          const SizedBox(width: 8),
          Text(
            'Hata',
            style: TextStyle(
              color: Colors.red,
              fontSize: size * 0.6,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildLoadingIndicator() {
    return SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        valueColor: AlwaysStoppedAnimation<Color>(Colors.grey[400]!),
      ),
    );
  }
}