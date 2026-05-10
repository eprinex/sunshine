import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../services/data_sync_engine.dart';
import '../services/data_restoration_service.dart';
import '../services/authentication_guard.dart';
import '../services/cache_manager.dart';
import '../services/app_data_collector.dart';
import '../interfaces/cloud_interfaces.dart';

/// Cloud tabanlı yedekleme ve geri yükleme ekranı
class CloudBackupScreen extends ConsumerStatefulWidget {
  const CloudBackupScreen({super.key});

  @override
  ConsumerState<CloudBackupScreen> createState() => _CloudBackupScreenState();
}

class _CloudBackupScreenState extends ConsumerState<CloudBackupScreen> {
  bool _isLoading = false;
  String? _statusMessage;
  double _progress = 0.0;
  DateTime? _lastSync;

  @override
  void initState() {
    super.initState();
    _loadLastSyncTime();
  }

  Future<void> _loadLastSyncTime() async {
    // Cache'den son sync zamanını al
    final cacheManager = ref.read(cacheManagerProvider);
    final lastSyncStr = await cacheManager.get<String>('last_sync_time');
    
    if (lastSyncStr != null && mounted) {
      setState(() {
        _lastSync = DateTime.tryParse(lastSyncStr);
      });
    }
  }

  /// Manuel yedekleme başlat
  Future<void> _startManualBackup() async {
    final authGuard = ref.read(authenticationGuardProvider);
    
    if (!await authGuard.isAuthenticated()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lütfen önce Google ile giriş yapın')),
        );
      }
      return;
    }

    setState(() {
      _isLoading = true;
      _statusMessage = 'Veriler toplanıyor...';
      _progress = 0.0;
    });

    try {
      // 1. Önce tüm verileri topla
      final dataCollector = AppDataCollector();
      final allData = await dataCollector.collectAllData();
      
      if (allData.isEmpty) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _statusMessage = null;
          });
          
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Yedeklenecek veri bulunamadı'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }
      
      setState(() {
        _statusMessage = '${allData.length} kategori yedekleniyor...';
      });
      
      // 2. Verileri sync engine'e ekle
      final syncEngine = ref.read(dataSyncEngineProvider);
      for (final item in allData) {
        await syncEngine.scheduleSync(item);
      }
      
      // 3. Progress listener
      final progressSubscription = syncEngine.syncProgressStream.listen((progress) {
        if (mounted) {
          setState(() {
            _progress = progress.percentage;
            _statusMessage = 'Yedekleniyor: ${progress.currentItem}';
          });
        }
      });

      // 4. Manuel sync başlat
      final result = await syncEngine.performManualSync();

      await progressSubscription.cancel();

      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = null;
          _progress = 0.0;
        });

        if (result.success) {
          // Son sync zamanını kaydet
          final cacheManager = ref.read(cacheManagerProvider);
          await cacheManager.set('last_sync_time', DateTime.now().toIso8601String());
          
          await _loadLastSyncTime();
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${result.syncedItems.length} kategori başarıyla yedeklendi'),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Yedekleme hatası: ${result.error}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = null;
          _progress = 0.0;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Yedekleme hatası: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Geri yükleme başlat
  Future<void> _startRestore() async {
    final authGuard = ref.read(authenticationGuardProvider);
    
    if (!await authGuard.isAuthenticated()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lütfen önce Google ile giriş yapın')),
        );
      }
      return;
    }

    setState(() {
      _isLoading = true;
      _statusMessage = 'Veriler buluttan geri yükleniyor...';
      _progress = 0.0;
    });

    try {
      final restorationService = ref.read(dataRestorationServiceProvider);
      
      // Progress listener
      final progressSubscription = restorationService.progressStream.listen((progress) {
        if (mounted) {
          setState(() {
            _progress = progress.percentage;
            _statusMessage = progress.message;
          });
        }
      });

      // Auto restore başlat
      final result = await restorationService.performAutoRestore();

      await progressSubscription.cancel();

      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = null;
          _progress = 0.0;
        });

        if (result.success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${result.restoredItems.length} öğe başarıyla geri yüklendi. Uygulama yeniden başlatılıyor...'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
          
          // Uygulamayı yeniden başlat
          await Future.delayed(Duration(seconds: 2));
          if (mounted) {
            // Ana sayfaya git ve tüm stack'i temizle
            Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Geri yükleme hatası: ${result.error}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = null;
          _progress = 0.0;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Geri yükleme hatası: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Belirli veri tipini geri yükle
  Future<void> _restoreDataType(DataType dataType) async {
    setState(() {
      _isLoading = true;
      _statusMessage = '${_getDataTypeName(dataType)} geri yükleniyor...';
      _progress = 0.0;
    });

    try {
      final restorationService = ref.read(dataRestorationServiceProvider);
      final result = await restorationService.restoreDataType(dataType);

      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = null;
          _progress = 0.0;
        });

        if (result.success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${result.restoredItems.length} ${_getDataTypeName(dataType)} geri yüklendi. Uygulama yeniden başlatılıyor...'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
          
          // Uygulamayı yeniden başlat
          await Future.delayed(Duration(seconds: 2));
          if (mounted) {
            // Ana sayfaya git ve tüm stack'i temizle
            Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Geri yükleme hatası: ${result.error}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = null;
          _progress = 0.0;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Geri yükleme hatası: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _getDataTypeName(DataType dataType) {
    switch (dataType) {
      case DataType.project:
        return 'Proje';
      case DataType.image:
        return 'Resim';
      case DataType.measurement:
        return 'Ölçüm';
      case DataType.canvas:
        return 'Canvas';
      case DataType.settings:
        return 'Ayar';
    }
  }

  /// Cache temizle
  Future<void> _clearCache() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cache Temizle'),
        content: const Text('Yerel cache temizlenecek. Bu işlem geri alınamaz.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Temizle'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final cacheManager = ref.read(cacheManagerProvider);
      await cacheManager.clear();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cache temizlendi'),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final syncStatus = ref.watch(syncStatusProvider);
    final cacheStats = ref.watch(cacheStatsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bulut Yedekleme'),
        actions: [
          // Sync status indicator
          syncStatus.when(
            data: (status) => Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Icon(
                status == SyncStatus.syncing 
                    ? Icons.sync 
                    : status == SyncStatus.completed
                        ? Icons.cloud_done
                        : Icons.cloud_off,
                color: status == SyncStatus.syncing 
                    ? Colors.blue 
                    : status == SyncStatus.completed
                        ? Colors.green
                        : Colors.grey,
              ),
            ),
            loading: () => const Padding(
              padding: EdgeInsets.only(right: 16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
            error: (_, __) => const Icon(Icons.error, color: Colors.red),
          ),
        ],
      ),
      body: _isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(
                    value: _progress > 0 ? _progress : null,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    _statusMessage ?? 'İşlem yapılıyor...',
                    style: TextStyle(
                      fontSize: 16,
                      color: isDark ? Colors.white70 : Colors.grey[700],
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (_progress > 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      '%${(_progress * 100).toInt()}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildInfoCard(context),
                const SizedBox(height: 16),
                _buildCacheStatsCard(context, cacheStats),
                const SizedBox(height: 24),
                
                // Ana işlemler
                _buildActionCard(
                  context,
                  title: 'Manuel Yedekleme',
                  subtitle: 'Tüm verileri hemen buluta yedekle',
                  icon: Icons.cloud_upload_rounded,
                  color: Colors.blue,
                  onTap: _startManualBackup,
                ),
                const SizedBox(height: 16),
                _buildActionCard(
                  context,
                  title: 'Tüm Verileri Geri Yükle',
                  subtitle: 'Buluttaki tüm verileri geri yükle',
                  icon: Icons.cloud_download_rounded,
                  color: Colors.green,
                  onTap: _startRestore,
                ),
                
                const SizedBox(height: 24),
                Text(
                  'Seçici Geri Yükleme',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                
                // Seçici geri yükleme
                _buildDataTypeCard(context, DataType.project, Icons.folder, Colors.orange),
                const SizedBox(height: 8),
                _buildDataTypeCard(context, DataType.image, Icons.image, Colors.purple),
                const SizedBox(height: 8),
                _buildDataTypeCard(context, DataType.measurement, Icons.straighten, Colors.teal),
                const SizedBox(height: 8),
                _buildDataTypeCard(context, DataType.canvas, Icons.brush, Colors.indigo),
                const SizedBox(height: 8),
                _buildDataTypeCard(context, DataType.settings, Icons.settings, Colors.grey),
                
                const SizedBox(height: 24),
                
                // Cache yönetimi
                _buildActionCard(
                  context,
                  title: 'Cache Temizle',
                  subtitle: 'Yerel cache\'i temizle (veriler bulutta kalır)',
                  icon: Icons.cleaning_services,
                  color: Colors.orange,
                  onTap: _clearCache,
                ),
              ],
            ),
    );
  }

  Widget _buildInfoCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Icon(Icons.cloud_sync, size: 48, color: Colors.indigo),
            const SizedBox(height: 16),
            Text(
              'Son Senkronizasyon',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Text(
              _lastSync != null
                  ? DateFormat('d MMMM yyyy, HH:mm', 'tr_TR').format(_lastSync!)
                  : 'Henüz senkronizasyon yapılmadı',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCacheStatsCard(BuildContext context, AsyncValue<CacheStats> cacheStats) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.memory, color: Colors.blue),
                const SizedBox(width: 8),
                Text(
                  'Cache Durumu',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            cacheStats.when(
              data: (stats) => Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Bellek Kullanımı:'),
                      Text('${stats.memoryUsageFormatted} / ${stats.maxMemoryUsageFormatted}'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: stats.memoryUsagePercentage,
                    backgroundColor: Colors.grey[300],
                    valueColor: AlwaysStoppedAnimation<Color>(
                      stats.memoryUsagePercentage > 0.8 ? Colors.red : Colors.blue,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Öğe Sayısı:'),
                      Text('${stats.totalItems}'),
                    ],
                  ),
                ],
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => const Text('Cache bilgisi alınamadı'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 32),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey[400]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDataTypeCard(BuildContext context, DataType dataType, IconData icon, Color color) {
    return InkWell(
      onTap: () => _restoreDataType(dataType),
      borderRadius: BorderRadius.circular(12),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${_getDataTypeName(dataType)} Verilerini Geri Yükle',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Icon(Icons.download, color: Colors.grey[400], size: 20),
            ],
          ),
        ),
      ),
    );
  }
}