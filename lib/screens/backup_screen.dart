import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/services/backup/backup_service.dart';
import 'package:sunshine_life_hub/services/backup/restore_service.dart';
import 'package:sunshine_life_hub/models/backup/progress_info.dart';
import 'package:sunshine_life_hub/models/backup/backup_metadata.dart';
import 'package:sunshine_life_hub/widgets/backup_progress_indicator.dart';
import 'package:sunshine_life_hub/widgets/backup_dialogs.dart';
import 'package:intl/intl.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  BackupService? _backupService;
  RestoreService? _restoreService;
  
  bool _isLoading = false;
  ProgressInfo? _currentProgress;
  BackupMetadata? _lastBackupInfo;

  @override
  void initState() {
    super.initState();
    _initServices();
  }

  Future<void> _initServices() async {
    _backupService = await BackupService.getInstance();
    _restoreService = RestoreService.getInstance();
    await _loadLastBackupInfo();
  }

  Future<void> _loadLastBackupInfo() async {
    if (_backupService == null) return;
    
    final info = await _backupService!.getLastBackupInfo();
    if (mounted) {
      setState(() => _lastBackupInfo = info);
    }
  }

  Future<void> _startBackup() async {
    if (_backupService == null) {
      _showSnackBar('Servis başlatılıyor, lütfen bekleyin...', isError: true);
      return;
    }

    setState(() {
      _isLoading = true;
      _currentProgress = null;
    });

    try {
      final result = await _backupService!.backupAll(
        onProgress: (progress) {
          if (mounted) {
            setState(() => _currentProgress = progress);
          }
        },
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _currentProgress = null;
      });

      if (result.success) {
        await _loadLastBackupInfo();
        _showSnackBar(
          '✓ Yedekleme başarılı! ${result.metadata?.projectCount ?? 0} proje, '
          '${result.metadata?.photoCount ?? 0} fotoğraf yedeklendi',
          isError: false,
        );
      } else {
        _showSnackBar('Yedekleme başarısız: ${result.errorMessage}', isError: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _currentProgress = null;
      });
      _showSnackBar('Hata: $e', isError: true);
    }
  }

  Future<void> _startRestore() async {
    if (_restoreService == null) {
      _showSnackBar('Servis başlatılıyor, lütfen bekleyin...', isError: true);
      return;
    }

    // Onay dialog'u göster
    final confirmed = await RestoreConfirmDialog.show(
      context,
      backupInfo: _lastBackupInfo,
    );
    if (confirmed != true) return;

    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _currentProgress = null;
    });

    try {
      final result = await _restoreService!.restoreAll(
        onProgress: (progress) {
          if (mounted) {
            setState(() => _currentProgress = progress);
          }
        },
        clearLocalData: false,
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _currentProgress = null;
      });

      if (result.success) {
        _showSnackBar(
          '✓ Geri yükleme başarılı! ${result.projectsRestored} proje, '
          '${result.photosRestored} fotoğraf geri yüklendi',
          isError: false,
        );
      } else {
        _showSnackBar('Geri yükleme başarısız: ${result.errorMessage}', isError: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _currentProgress = null;
      });
      _showSnackBar('Hata: $e', isError: true);
    }
  }

  Future<void> _deleteCloudData() async {
    if (_backupService == null) {
      _showSnackBar('Servis başlatılıyor, lütfen bekleyin...', isError: true);
      return;
    }

    // Onay dialog'u göster
    final confirmed = await DeleteCloudDataDialog.show(context);
    if (confirmed != true) return;

    if (!mounted) return;

    setState(() => _isLoading = true);

    try {
      await _backupService!.deleteCloudData();

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _lastBackupInfo = null;
      });

      _showSnackBar('✓ Bulut verileri silindi', isError: false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showSnackBar('Hata: $e', isError: true);
    }
  }

  void _showSnackBar(String message, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        duration: Duration(seconds: isError ? 5 : 3),
      ),
    );
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Henüz yedekleme yapılmadı';
    return DateFormat('d MMMM yyyy, HH:mm', 'tr_TR').format(date);
  }

  String _formatSize(int? bytes) {
    if (bytes == null || bytes == 0) return '0 MB';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(2)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Yedekleme ve Geri Yükleme'),
      ),
      body: _isLoading && _currentProgress != null
          ? BackupProgressIndicator(progress: _currentProgress!)
          : _isLoading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Son yedekleme bilgisi kartı
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.backup,
                              size: 48,
                              color: Colors.blue,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Son Yedekleme',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _formatDate(_lastBackupInfo?.timestamp),
                              style: Theme.of(context).textTheme.bodyLarge,
                              textAlign: TextAlign.center,
                            ),
                            if (_lastBackupInfo != null) ...[
                              const SizedBox(height: 16),
                              const Divider(),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceAround,
                                children: [
                                  _buildStatItem(
                                    context,
                                    Icons.folder,
                                    '${_lastBackupInfo!.projectCount}',
                                    'Proje',
                                  ),
                                  _buildStatItem(
                                    context,
                                    Icons.photo,
                                    '${_lastBackupInfo!.photoCount}',
                                    'Fotoğraf',
                                  ),
                                  _buildStatItem(
                                    context,
                                    Icons.storage,
                                    _formatSize(_lastBackupInfo!.totalSizeBytes),
                                    'Boyut',
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    
                    // Şimdi Yedekle butonu
                    FilledButton.icon(
                      onPressed: _isLoading ? null : _startBackup,
                      icon: const Icon(Icons.cloud_upload),
                      label: const Text('Şimdi Yedekle'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.all(16),
                        backgroundColor: Colors.blue,
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Geri Yükle butonu
                    FilledButton.icon(
                      onPressed: _isLoading ? null : _startRestore,
                      icon: const Icon(Icons.cloud_download),
                      label: const Text('Geri Yükle'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.all(16),
                        backgroundColor: Colors.green,
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Bulut Verilerini Sil butonu
                    OutlinedButton.icon(
                      onPressed: _isLoading ? null : _deleteCloudData,
                      icon: const Icon(Icons.delete_forever),
                      label: const Text('Bulut Verilerini Sil'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.all(16),
                        foregroundColor: Colors.red,
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildStatItem(
    BuildContext context,
    IconData icon,
    String value,
    String label,
  ) {
    return Column(
      children: [
        Icon(icon, size: 32, color: Colors.blue),
        const SizedBox(height: 8),
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
