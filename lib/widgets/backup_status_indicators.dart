import 'package:flutter/material.dart';

/// Otomatik yedekleme durumu göstergesi
class AutoBackupStatusIndicator extends StatelessWidget {
  final bool isEnabled;
  final DateTime? lastBackupTime;
  final VoidCallback? onTap;

  const AutoBackupStatusIndicator({
    super.key,
    required this.isEnabled,
    this.lastBackupTime,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isEnabled
              ? Colors.green.withValues(alpha: 0.1)
              : Colors.grey.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isEnabled
                ? Colors.green.withValues(alpha: 0.3)
                : Colors.grey.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isEnabled ? Icons.cloud_done : Icons.cloud_off,
              size: 20,
              color: isEnabled ? Colors.green : Colors.grey,
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEnabled ? 'Otomatik Yedekleme Açık' : 'Otomatik Yedekleme Kapalı',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isEnabled ? Colors.green[700] : Colors.grey[700],
                  ),
                ),
                if (lastBackupTime != null && isEnabled)
                  Text(
                    _getTimeAgo(lastBackupTime!),
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey[600],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _getTimeAgo(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);

    if (difference.inMinutes < 1) {
      return 'Az önce yedeklendi';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} dakika önce';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} saat önce';
    } else {
      return '${difference.inDays} gün önce';
    }
  }
}

/// Başarı göstergesi (animasyonlu yeşil tik)
class SuccessIndicator extends StatefulWidget {
  final String message;
  final Duration displayDuration;
  final VoidCallback? onDismiss;

  const SuccessIndicator({
    super.key,
    required this.message,
    this.displayDuration = const Duration(seconds: 3),
    this.onDismiss,
  });

  @override
  State<SuccessIndicator> createState() => _SuccessIndicatorState();
}

class _SuccessIndicatorState extends State<SuccessIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );

    _controller.forward();

    // Otomatik kapat
    Future.delayed(widget.displayDuration, () {
      if (mounted) {
        widget.onDismiss?.call();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.green,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.green.withValues(alpha: 0.3),
                blurRadius: 12,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.check_circle,
                color: Colors.white,
                size: 24,
              ),
              const SizedBox(width: 12),
              Text(
                widget.message,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Çevrimdışı durum göstergesi
class OfflineStatusIndicator extends StatelessWidget {
  final int pendingChanges;
  final VoidCallback? onTap;

  const OfflineStatusIndicator({
    super.key,
    this.pendingChanges = 0,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.orange.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.orange.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off,
              size: 20,
              color: Colors.orange,
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Çevrimdışı',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.orange[700],
                  ),
                ),
                if (pendingChanges > 0)
                  Text(
                    '$pendingChanges değişiklik bekliyor',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey[600],
                    ),
                  )
                else
                  Text(
                    'Yedekleme beklemede',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey[600],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Yedekleme durumu badge'i (küçük gösterge)
class BackupStatusBadge extends StatelessWidget {
  final BackupStatus status;
  final VoidCallback? onTap;

  const BackupStatusBadge({
    super.key,
    required this.status,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: _getBackgroundColor(),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: _getBorderColor(),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (status == BackupStatus.syncing)
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(_getIconColor()),
                ),
              )
            else
              Icon(
                _getIcon(),
                size: 14,
                color: _getIconColor(),
              ),
            const SizedBox(width: 6),
            Text(
              _getLabel(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _getTextColor(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getBackgroundColor() {
    switch (status) {
      case BackupStatus.synced:
        return Colors.green.withValues(alpha: 0.1);
      case BackupStatus.syncing:
        return Colors.blue.withValues(alpha: 0.1);
      case BackupStatus.offline:
        return Colors.orange.withValues(alpha: 0.1);
      case BackupStatus.error:
        return Colors.red.withValues(alpha: 0.1);
    }
  }

  Color _getBorderColor() {
    switch (status) {
      case BackupStatus.synced:
        return Colors.green.withValues(alpha: 0.3);
      case BackupStatus.syncing:
        return Colors.blue.withValues(alpha: 0.3);
      case BackupStatus.offline:
        return Colors.orange.withValues(alpha: 0.3);
      case BackupStatus.error:
        return Colors.red.withValues(alpha: 0.3);
    }
  }

  Color _getIconColor() {
    switch (status) {
      case BackupStatus.synced:
        return Colors.green;
      case BackupStatus.syncing:
        return Colors.blue;
      case BackupStatus.offline:
        return Colors.orange;
      case BackupStatus.error:
        return Colors.red;
    }
  }

  Color _getTextColor() {
    switch (status) {
      case BackupStatus.synced:
        return Colors.green[700]!;
      case BackupStatus.syncing:
        return Colors.blue[700]!;
      case BackupStatus.offline:
        return Colors.orange[700]!;
      case BackupStatus.error:
        return Colors.red[700]!;
    }
  }

  IconData _getIcon() {
    switch (status) {
      case BackupStatus.synced:
        return Icons.cloud_done;
      case BackupStatus.syncing:
        return Icons.cloud_sync;
      case BackupStatus.offline:
        return Icons.cloud_off;
      case BackupStatus.error:
        return Icons.error;
    }
  }

  String _getLabel() {
    switch (status) {
      case BackupStatus.synced:
        return 'Yedeklendi';
      case BackupStatus.syncing:
        return 'Yedekleniyor';
      case BackupStatus.offline:
        return 'Çevrimdışı';
      case BackupStatus.error:
        return 'Hata';
    }
  }
}

enum BackupStatus {
  synced,
  syncing,
  offline,
  error,
}
