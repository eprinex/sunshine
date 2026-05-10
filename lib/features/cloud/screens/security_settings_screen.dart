import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/security_manager.dart';

/// Security settings and audit screen
class SecuritySettingsScreen extends ConsumerWidget {
  const SecuritySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final securityStatusAsync = ref.watch(securityStatusProvider);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Güvenlik Ayarları'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            onPressed: () => _performSecurityAudit(context, ref),
            icon: const Icon(Icons.security),
            tooltip: 'Güvenlik Denetimi',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Security Status Card
            securityStatusAsync.when(
              data: (status) => _buildSecurityStatusCard(context, status),
              loading: () => const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
              error: (error, stack) => _buildErrorCard(context, error.toString()),
            ),
            
            const SizedBox(height: 16),
            
            // Security Features Card
            _buildSecurityFeaturesCard(context),
            
            const SizedBox(height: 16),
            
            // OAuth Scopes Card
            _buildOAuthScopesCard(context),
            
            const SizedBox(height: 16),
            
            // Security Actions Card
            _buildSecurityActionsCard(context, ref),
          ],
        ),
      ),
    );
  }

  Widget _buildSecurityStatusCard(BuildContext context, SecurityStatus status) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  status.error == null ? Icons.security : Icons.warning,
                  color: status.error == null ? Colors.green : Colors.red,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'Güvenlik Durumu',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            if (status.error != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red[200]!),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error, color: Colors.red),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Güvenlik hatası: ${status.error}',
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            
            _buildStatusRow(
              'Güvenli Depolama',
              status.isSecureStorageAvailable,
              'Kimlik bilgileri güvenli bir şekilde saklanıyor',
            ),
            _buildStatusRow(
              'Kimlik Doğrulama Token\'ı',
              status.hasValidAuthToken,
              'Google API erişimi için geçerli token mevcut',
            ),
            _buildStatusRow(
              'Yenileme Token\'ı',
              status.hasValidRefreshToken,
              'Otomatik token yenileme için gerekli',
            ),
            _buildStatusRow(
              'Kullanıcı Bilgileri',
              status.hasUserCredentials,
              'Kullanıcı kimlik bilgileri güvenli şekilde saklanıyor',
            ),
            _buildStatusRow(
              'Veri Şifreleme',
              status.encryptionEnabled,
              'Hassas veriler şifrelenerek korunuyor',
            ),
            _buildStatusRow(
              'HTTPS Zorunluluğu',
              status.httpsEnforced,
              'Tüm bağlantılar güvenli HTTPS protokolü kullanıyor',
            ),
            
            const SizedBox(height: 12),
            Text(
              'Son kontrol: ${_formatDateTime(status.lastSecurityCheck)}',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusRow(String title, bool status, String description) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            status ? Icons.check_circle : Icons.cancel,
            color: status ? Colors.green : Colors.red,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityFeaturesCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Güvenlik Özellikleri',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            
            _buildFeatureItem(
              Icons.lock,
              'End-to-End Şifreleme',
              'Verileriniz cihazınızda şifrelenir ve Google Drive\'da güvenli şekilde saklanır',
              Colors.green,
            ),
            _buildFeatureItem(
              Icons.https,
              'HTTPS Bağlantıları',
              'Tüm veri transferleri SSL/TLS şifreleme ile korunur',
              Colors.blue,
            ),
            _buildFeatureItem(
              Icons.security,
              'OAuth 2.0 Kimlik Doğrulama',
              'Google\'ın güvenli kimlik doğrulama sistemi kullanılır',
              Colors.orange,
            ),
            _buildFeatureItem(
              Icons.storage,
              'Güvenli Yerel Depolama',
              'Kimlik bilgileri cihazın güvenli depolama alanında saklanır',
              Colors.purple,
            ),
            _buildFeatureItem(
              Icons.verified_user,
              'Minimal İzinler',
              'Sadece gerekli Google Drive izinleri istenir',
              Colors.teal,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureItem(IconData icon, String title, String description, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOAuthScopesCard(BuildContext context) {
    const scopes = [
      {
        'scope': 'drive.file',
        'description': 'Uygulama tarafından oluşturulan dosyalara erişim',
        'required': true,
      },
      {
        'scope': 'userinfo.email',
        'description': 'E-posta adresinizi görüntüleme',
        'required': true,
      },
      {
        'scope': 'userinfo.profile',
        'description': 'Temel profil bilgilerinizi görüntüleme',
        'required': true,
      },
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'OAuth 2.0 İzinleri',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Uygulama sadece aşağıdaki minimal izinleri kullanır:',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 16),
            
            ...scopes.map((scope) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    scope['required'] as bool ? Icons.check_circle : Icons.info,
                    color: scope['required'] as bool ? Colors.green : Colors.blue,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          scope['scope'] as String,
                          style: const TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          scope['description'] as String,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (scope['required'] as bool)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.red[100],
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'Gerekli',
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.red[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                ],
              ),
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildSecurityActionsCard(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Güvenlik İşlemleri',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _performSecurityAudit(context, ref),
                icon: const Icon(Icons.security),
                label: const Text('Güvenlik Denetimi Yap'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
            
            const SizedBox(height: 12),
            
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _clearSecureStorage(context, ref),
                icon: const Icon(Icons.delete_forever),
                label: const Text('Güvenli Depolamayı Temizle'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
            
            const SizedBox(height: 12),
            
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _refreshSecurityStatus(ref),
                icon: const Icon(Icons.refresh),
                label: const Text('Güvenlik Durumunu Yenile'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorCard(BuildContext context, String error) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Icon(Icons.error, color: Colors.red, size: 48),
            const SizedBox(height: 16),
            Text(
              'Güvenlik durumu yüklenemedi',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.red,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error,
              style: TextStyle(color: Colors.grey[600]),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  String _formatDateTime(DateTime dateTime) {
    return '${dateTime.day}/${dateTime.month}/${dateTime.year} '
           '${dateTime.hour.toString().padLeft(2, '0')}:'
           '${dateTime.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _performSecurityAudit(BuildContext context, WidgetRef ref) async {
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
            Text('Güvenlik denetimi yapılıyor...'),
          ],
        ),
      ),
    );

    try {
      final securityManager = ref.read(securityManagerProvider);
      final auditResult = await securityManager.performSecurityAudit();
      
      if (context.mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Row(
              children: [
                Icon(
                  auditResult.passed ? Icons.check_circle : Icons.warning,
                  color: auditResult.passed ? Colors.green : Colors.red,
                ),
                const SizedBox(width: 8),
                Text(auditResult.passed ? 'Denetim Başarılı' : 'Güvenlik Sorunları'),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (auditResult.issues.isNotEmpty) ...[
                    const Text(
                      'Güvenlik Sorunları:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    ...auditResult.issues.map((issue) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _getSeverityColor(issue.severity).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: _getSeverityColor(issue.severity).withValues(alpha: 0.3),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              issue.message,
                              style: const TextStyle(fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Öneri: ${issue.recommendation}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                    )),
                  ],
                  if (auditResult.warnings.isNotEmpty) ...[
                    const Text(
                      'Uyarılar:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    ...auditResult.warnings.map((warning) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('• $warning'),
                    )),
                  ],
                  if (auditResult.passed) ...[
                    const Text('Tüm güvenlik kontrolleri başarıyla geçildi.'),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Tamam'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Denetim hatası: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Color _getSeverityColor(SecuritySeverity severity) {
    switch (severity) {
      case SecuritySeverity.low:
        return Colors.blue;
      case SecuritySeverity.medium:
        return Colors.orange;
      case SecuritySeverity.high:
        return Colors.red;
      case SecuritySeverity.critical:
        return Colors.red[800]!;
    }
  }

  Future<void> _clearSecureStorage(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Güvenli Depolamayı Temizle'),
        content: const Text(
          'Bu işlem tüm kimlik bilgilerini silecek ve yeniden giriş yapmanız gerekecek. '
          'Devam etmek istediğinizden emin misiniz?'
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Temizle'),
          ),
        ],
      ),
    );

    if (confirm == true && context.mounted) {
      try {
        final securityManager = ref.read(securityManagerProvider);
        await securityManager.clearAllCredentials();
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Güvenli depolama temizlendi'),
            backgroundColor: Colors.green,
          ),
        );
        
        // Refresh security status
        ref.invalidate(securityStatusProvider);
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Temizleme hatası: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _refreshSecurityStatus(WidgetRef ref) {
    ref.invalidate(securityStatusProvider);
  }
}