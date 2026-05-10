import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/error_recovery_manager.dart';

/// Error recovery notification widget
class ErrorRecoveryWidget extends ConsumerWidget {
  const ErrorRecoveryWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final errorEventsAsync = ref.watch(errorRecoveryEventsProvider);
    
    return errorEventsAsync.when(
      data: (event) => _buildErrorNotification(context, event, ref),
      loading: () => const SizedBox.shrink(),
      error: (error, stack) => const SizedBox.shrink(),
    );
  }

  Widget _buildErrorNotification(
    BuildContext context, 
    ErrorRecoveryEvent event,
    WidgetRef ref,
  ) {
    // Only show notifications for events that require user attention
    if (!event.actionRequired && event.severity != ErrorSeverity.critical) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _getBackgroundColor(event.severity),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _getBorderColor(event.severity),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: _getBorderColor(event.severity).withValues(alpha: 0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                _getIcon(event.type),
                color: _getIconColor(event.severity),
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _getTitle(event.type),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: _getIconColor(event.severity),
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _dismissNotification(context),
                icon: const Icon(Icons.close, size: 20),
                color: Colors.grey[600],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            event.message,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[700],
            ),
          ),
          if (event.suggestedActions != null && event.suggestedActions!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Önerilen çözümler:',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.grey[800],
              ),
            ),
            const SizedBox(height: 4),
            ...event.suggestedActions!.map((action) => Padding(
              padding: const EdgeInsets.only(left: 8, top: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '• ',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                  Expanded(
                    child: Text(
                      action,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                ],
              ),
            )),
          ],
          if (event.actionRequired) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (event.type == ErrorRecoveryEventType.quotaExceeded)
                  TextButton(
                    onPressed: () => _openGoogleDrive(),
                    child: const Text('Google Drive\'ı Aç'),
                  ),
                if (event.type == ErrorRecoveryEventType.authenticationFailed)
                  ElevatedButton(
                    onPressed: () => _retryAuthentication(ref),
                    child: const Text('Tekrar Giriş Yap'),
                  ),
                if (event.type == ErrorRecoveryEventType.emergencyRecoveryFailed)
                  ElevatedButton(
                    onPressed: () => _retryEmergencyRecovery(ref),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Tekrar Dene'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Color _getBackgroundColor(ErrorSeverity severity) {
    switch (severity) {
      case ErrorSeverity.info:
        return Colors.blue[50]!;
      case ErrorSeverity.medium:
        return Colors.orange[50]!;
      case ErrorSeverity.high:
        return Colors.red[50]!;
      case ErrorSeverity.critical:
        return Colors.red[100]!;
    }
  }

  Color _getBorderColor(ErrorSeverity severity) {
    switch (severity) {
      case ErrorSeverity.info:
        return Colors.blue[300]!;
      case ErrorSeverity.medium:
        return Colors.orange[300]!;
      case ErrorSeverity.high:
        return Colors.red[300]!;
      case ErrorSeverity.critical:
        return Colors.red[400]!;
    }
  }

  Color _getIconColor(ErrorSeverity severity) {
    switch (severity) {
      case ErrorSeverity.info:
        return Colors.blue[700]!;
      case ErrorSeverity.medium:
        return Colors.orange[700]!;
      case ErrorSeverity.high:
        return Colors.red[700]!;
      case ErrorSeverity.critical:
        return Colors.red[800]!;
    }
  }

  IconData _getIcon(ErrorRecoveryEventType type) {
    switch (type) {
      case ErrorRecoveryEventType.quotaExceeded:
        return Icons.storage;
      case ErrorRecoveryEventType.authenticationFailed:
        return Icons.lock_outline;
      case ErrorRecoveryEventType.networkError:
      case ErrorRecoveryEventType.networkDisconnected:
        return Icons.wifi_off;
      case ErrorRecoveryEventType.emergencyRecoveryFailed:
        return Icons.healing;
      default:
        return Icons.error_outline;
    }
  }

  String _getTitle(ErrorRecoveryEventType type) {
    switch (type) {
      case ErrorRecoveryEventType.quotaExceeded:
        return 'Depolama Alanı Doldu';
      case ErrorRecoveryEventType.authenticationFailed:
        return 'Kimlik Doğrulama Hatası';
      case ErrorRecoveryEventType.networkError:
        return 'Ağ Bağlantı Hatası';
      case ErrorRecoveryEventType.networkDisconnected:
        return 'İnternet Bağlantısı Yok';
      case ErrorRecoveryEventType.emergencyRecoveryFailed:
        return 'Acil Durum Geri Yükleme Hatası';
      default:
        return 'Sistem Hatası';
    }
  }

  void _dismissNotification(BuildContext context) {
    // Notification'ı kapat
    // Bu gerçek implementasyonda state management ile yapılır
  }

  void _openGoogleDrive() {
    // Google Drive'ı aç
    // Bu gerçek implementasyonda url_launcher ile yapılır
  }

  void _retryAuthentication(WidgetRef ref) {
    // Authentication'ı yeniden dene
    // Bu gerçek implementasyonda AuthenticationGuard kullanılır
  }

  void _retryEmergencyRecovery(WidgetRef ref) {
    // Emergency recovery'yi yeniden dene
    final errorManager = ref.read(errorRecoveryManagerProvider);
    errorManager.performEmergencyRecovery();
  }
}

/// Error logs screen
class ErrorLogsScreen extends ConsumerWidget {
  const ErrorLogsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final errorManager = ref.watch(errorRecoveryManagerProvider);
    final errorStats = ref.watch(errorStatisticsProvider);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hata Günlükleri'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            onPressed: () => _clearLogs(ref, context),
            icon: const Icon(Icons.clear_all),
            tooltip: 'Günlükleri Temizle',
          ),
        ],
      ),
      body: Column(
        children: [
          // Statistics Card
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue[200]!),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hata İstatistikleri',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue[800],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildStatItem(
                        'Toplam',
                        '${errorStats.totalErrors}',
                        Icons.error_outline,
                        Colors.grey[700]!,
                      ),
                    ),
                    Expanded(
                      child: _buildStatItem(
                        'Son 24 Saat',
                        '${errorStats.errorsLast24Hours}',
                        Icons.access_time,
                        Colors.orange[700]!,
                      ),
                    ),
                    Expanded(
                      child: _buildStatItem(
                        'Son Hafta',
                        '${errorStats.errorsLastWeek}',
                        Icons.date_range,
                        Colors.blue[700]!,
                      ),
                    ),
                  ],
                ),
                if (errorStats.mostCommonError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'En Sık Hata: ${_getErrorTypeName(errorStats.mostCommonError!)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.blue[600],
                    ),
                  ),
                ],
              ],
            ),
          ),
          
          // Error Logs List
          Expanded(
            child: errorManager.errorLogs.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          size: 64,
                          color: Colors.green[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Henüz hata kaydı yok',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Sistem sorunsuz çalışıyor',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: errorManager.errorLogs.length,
                    itemBuilder: (context, index) {
                      final log = errorManager.errorLogs[
                          errorManager.errorLogs.length - 1 - index]; // Reverse order
                      return _buildErrorLogItem(log);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  Widget _buildErrorLogItem(ErrorLog log) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _getErrorTypeColor(log.type).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _getErrorTypeColor(log.type).withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _getErrorTypeIcon(log.type),
                color: _getErrorTypeColor(log.type),
                size: 16,
              ),
              const SizedBox(width: 8),
              Text(
                _getErrorTypeName(log.type),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _getErrorTypeColor(log.type),
                ),
              ),
              const Spacer(),
              Text(
                _formatTimestamp(log.timestamp),
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            log.message,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (log.details.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              log.details,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey[600],
                fontStyle: FontStyle.italic,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  Color _getErrorTypeColor(ErrorType type) {
    switch (type) {
      case ErrorType.quotaExceeded:
        return Colors.orange;
      case ErrorType.authenticationExpired:
        return Colors.red;
      case ErrorType.networkError:
        return Colors.blue;
      case ErrorType.emergencyRecovery:
        return Colors.purple;
      case ErrorType.generic:
        return Colors.grey;
    }
  }

  IconData _getErrorTypeIcon(ErrorType type) {
    switch (type) {
      case ErrorType.quotaExceeded:
        return Icons.storage;
      case ErrorType.authenticationExpired:
        return Icons.lock_outline;
      case ErrorType.networkError:
        return Icons.wifi_off;
      case ErrorType.emergencyRecovery:
        return Icons.healing;
      case ErrorType.generic:
        return Icons.error_outline;
    }
  }

  String _getErrorTypeName(ErrorType type) {
    switch (type) {
      case ErrorType.quotaExceeded:
        return 'Depolama Kotası';
      case ErrorType.authenticationExpired:
        return 'Kimlik Doğrulama';
      case ErrorType.networkError:
        return 'Ağ Hatası';
      case ErrorType.emergencyRecovery:
        return 'Acil Durum Geri Yükleme';
      case ErrorType.generic:
        return 'Genel Hata';
    }
  }

  String _formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inMinutes < 1) {
      return 'Az önce';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes}dk önce';
    } else if (difference.inDays < 1) {
      return '${difference.inHours}sa önce';
    } else {
      return '${timestamp.day}/${timestamp.month} ${timestamp.hour}:${timestamp.minute.toString().padLeft(2, '0')}';
    }
  }

  void _clearLogs(WidgetRef ref, BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Günlükleri Temizle'),
        content: const Text('Tüm hata günlüklerini silmek istediğinizden emin misiniz?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () {
              ref.read(errorRecoveryManagerProvider).clearErrorLogs();
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Hata günlükleri temizlendi'),
                  backgroundColor: Colors.green,
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Temizle'),
          ),
        ],
      ),
    );
  }
}