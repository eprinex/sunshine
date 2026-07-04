import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/models/backup/progress_info.dart';

class BackupProgressIndicator extends StatelessWidget {
  final ProgressInfo progress;

  const BackupProgressIndicator({
    super.key,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Card(
        margin: const EdgeInsets.all(24),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Animasyonlu ikon
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 1500),
                builder: (context, value, child) {
                  return Transform.scale(
                    scale: 0.8 + (value * 0.2),
                    child: Icon(
                      _getOperationIcon(),
                      size: 64,
                      color: Colors.blue.withValues(alpha: 0.5 + (value * 0.5)),
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),
              
              // İşlem başlığı
              Text(
                _getOperationTitle(),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              
              // Mevcut işlem bilgisi
              if (progress.currentItem != null)
                Text(
                  progress.currentItem!,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.grey[600],
                      ),
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: 24),
              
              // İlerleme çubuğu
              SizedBox(
                width: double.infinity,
                child: Column(
                  children: [
                    LinearProgressIndicator(
                      value: progress.percentage / 100,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                      backgroundColor: Colors.grey[200],
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _getProgressColor(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${progress.current} / ${progress.total}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          '${progress.percentage.toStringAsFixed(0)}%',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _getOperationIcon() {
    switch (progress.operation) {
      case 'backup':
        return Icons.cloud_upload;
      case 'restore':
        return Icons.cloud_download;
      case 'upload':
        return Icons.upload;
      case 'download':
        return Icons.download;
      default:
        return Icons.sync;
    }
  }

  String _getOperationTitle() {
    switch (progress.operation) {
      case 'backup':
        return 'Yedekleniyor...';
      case 'restore':
        return 'Geri Yükleniyor...';
      case 'upload':
        return 'Yükleniyor...';
      case 'download':
        return 'İndiriliyor...';
      default:
        return 'İşleniyor...';
    }
  }

  Color _getProgressColor() {
    switch (progress.operation) {
      case 'backup':
      case 'upload':
        return Colors.blue;
      case 'restore':
      case 'download':
        return Colors.green;
      default:
        return Colors.orange;
    }
  }
}

/// Küçük ilerleme göstergesi (otomatik yedekleme için)
class CompactBackupIndicator extends StatelessWidget {
  final String message;
  final bool isSuccess;

  const CompactBackupIndicator({
    super.key,
    required this.message,
    this.isSuccess = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isSuccess ? Colors.green.withValues(alpha: 0.1) : Colors.blue.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isSuccess ? Colors.green : Colors.blue,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isSuccess)
            const Icon(Icons.check_circle, size: 16, color: Colors.green)
          else
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
              ),
            ),
          const SizedBox(width: 8),
          Text(
            message,
            style: TextStyle(
              fontSize: 12,
              color: isSuccess ? Colors.green : Colors.blue,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// Başarı göstergesi (yeşil tik)
class BackupSuccessIndicator extends StatefulWidget {
  final VoidCallback? onDismiss;

  const BackupSuccessIndicator({
    super.key,
    this.onDismiss,
  });

  @override
  State<BackupSuccessIndicator> createState() => _BackupSuccessIndicatorState();
}

class _BackupSuccessIndicatorState extends State<BackupSuccessIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );

    _controller.forward();

    // 2 saniye sonra otomatik kapat
    Future.delayed(const Duration(seconds: 2), () {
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
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.green,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.green.withValues(alpha: 0.3),
                blurRadius: 12,
                spreadRadius: 4,
              ),
            ],
          ),
          child: const Icon(
            Icons.check,
            color: Colors.white,
            size: 32,
          ),
        ),
      ),
    );
  }
}

/// Çevrimdışı durum göstergesi
class OfflineIndicator extends StatelessWidget {
  const OfflineIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.orange,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off, size: 16, color: Colors.orange),
          const SizedBox(width: 8),
          Text(
            'Çevrimdışı - Yedekleme beklemede',
            style: TextStyle(
              fontSize: 12,
              color: Colors.orange[700],
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
