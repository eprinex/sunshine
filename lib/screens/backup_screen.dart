import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/services/backup/backup_service.dart';
import 'package:sunshine_life_hub/services/backup/restore_service.dart';
import 'package:sunshine_life_hub/models/backup/progress_info.dart';
import 'package:sunshine_life_hub/models/backup/backup_metadata.dart';
import 'package:sunshine_life_hub/widgets/backup_progress_indicator.dart';
import 'package:sunshine_life_hub/widgets/backup_dialogs.dart';
import 'package:intl/intl.dart';
import 'package:sunshine_life_hub/features/annotate/folder_storage_service.dart';
import 'package:sunshine_life_hub/services/backup/firestore_service.dart';
import 'package:sunshine_life_hub/features/work/controllers/task_controller.dart';
import 'package:sunshine_life_hub/services/backup/backup_preferences.dart';
import 'package:sunshine_life_hub/services/backup/backup_run_tracker.dart';
import 'dart:async';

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
  int _backupFrequency = BackupPreferences.defaultFrequencySeconds;
  bool _wifiOnly = true;

  @override
  void initState() {
    super.initState();
    _initServices();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _backupFrequency = prefs.getInt(BackupPreferences.frequencyKey) ??
          BackupPreferences.defaultFrequencySeconds;
      _wifiOnly = prefs.getBool(BackupPreferences.wifiOnlyKey) ?? true;
    });
  }

  Future<void> _initServices() async {
    final backupService = await BackupService.getInstance();
    final restoreService = RestoreService.getInstance();
    
    if (mounted) {
      setState(() {
        _backupService = backupService;
        _restoreService = restoreService;
      });
      _loadLastBackupInfo();
    }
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

    if (BackupRunTracker.instance.isRunning || _isLoading) {
      _showSnackBar('Yedekleme zaten devam ediyor…', isError: true);
      return;
    }

    // Güvenlik Kontrolü: 0 proje varken yedekleme yapıp bulutu silmeyi engelle
    final folderService = FolderStorageService();
    final localProjects = await folderService.loadAll();
    
    if (localProjects.isEmpty) {
      final restoreService = RestoreService.getInstance();
      final hasBackup = await restoreService.hasCloudBackup().timeout(
        const Duration(seconds: 15),
        onTimeout: () => false,
      );
      
      if (hasBackup && mounted) {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Dikkat! Veri Kaybı Riski', style: TextStyle(color: Colors.red)),
            content: const Text(
              'Cihazınızda hiç çizim/proje bulunmuyor ancak bulutta yedeğiniz var.\n\n'
              'Şimdi yedekleme yaparsanız buluttaki verileriniz boş bir yedekle silinecektir.\n'
              'Bunu yapmak istediğinize emin misiniz?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('İptal'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Evet, Yedekle (Verileri Sil)', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        );
        if (confirm != true) return;
      }
    }

    if (!mounted) return;
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Arka planda yedekleme'),
        content: const Text(
          'Yedekleme arka planda sürer; bu sayfadan çıkabilirsiniz.\n\n'
          'Uygulamayı tamamen kapatırsanız (görev yöneticisinden silerseniz) '
          'yedekleme durabilir.\n\n'
          'Bitince “Yedekleme tamamlandı” bildirimi gelecek.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yedeklemeyi başlat'),
          ),
        ],
      ),
    );
    if (proceed != true || !mounted) return;

    setState(() {
      _isLoading = true;
      _currentProgress = null;
    });

    _showSnackBar(
      'Yedekleme arka planda başladı. Bitince bildirim gelecek.',
      isError: false,
    );

    // Sayfa kapanmış olsa da devam etsin
    unawaited(_runBackupInBackground());
  }

  Future<void> _runBackupInBackground() async {
    try {
      final result = await _backupService!.backupAll(
        notifyUser: true,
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
      await BackupRunTracker.instance.completeFailure(e.toString());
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

    setState(() => _isLoading = true);
    final snapshots = await _restoreService!.getAvailableSnapshots();
    setState(() => _isLoading = false);

    CloudBackupData? snapshotData;

    if (snapshots.isEmpty) {
      // Eskiden kalan sadece Firestore yedeği varsa veya hiç yedek yoksa
      final confirmed = await RestoreConfirmDialog.show(
        context,
        backupInfo: _lastBackupInfo,
      );
      if (confirmed != true) return;
    } else {
      // Yeni versiyon yedekleme noktaları var
      final selectedSnapshot = await showDialog<Reference?>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Geri Yükleme Noktası Seçin'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'En üstteki kayıt en güncel yedek noktasıdır.',
                style: TextStyle(fontSize: 13, color: Colors.grey[700]),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.maxFinite,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: snapshots.length,
                  itemBuilder: (context, index) {
                    final ref = snapshots[index];
                    final rawName =
                        ref.name.replaceAll('backup_', '').replaceAll('.json', '');
                    return ListTile(
                      leading: Icon(
                        index == 0 ? Icons.star : Icons.history,
                        color: index == 0 ? Colors.amber : Colors.blue,
                      ),
                      title: Text(rawName.replaceAll('_', ' ')),
                      subtitle: index == 0
                          ? const Text('En güncel yedek noktası')
                          : null,
                      onTap: () => Navigator.pop(ctx, ref),
                    );
                  },
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              child: const Text('İptal'),
            ),
          ],
        ),
      );
      if (selectedSnapshot == null) return;

      setState(() {
        _isLoading = true;
        _currentProgress = ProgressInfo(operation: 'restore', current: 0, total: 10, currentItem: 'İndiriliyor...');
      });

      snapshotData = await _restoreService!.downloadSnapshot(selectedSnapshot);
      if (snapshotData == null) {
        if (!mounted) return;
        setState(() => _isLoading = false);
        final useFirestore = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('JSON yedeği indirilemedi'),
            content: const Text(
              'Seçilen yedekleme noktası Storage\'dan okunamadı.\n\n'
              'Firestore\'daki canlı yedekten geri yüklemeyi denemek ister misiniz?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('İptal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Firestore\'dan devam et'),
              ),
            ],
          ),
        );
        if (useFirestore != true) return;
        // snapshotData stays null → restoreAll uses Firestore
      }
    }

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
        snapshotData: snapshotData,
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _currentProgress = null;
      });

      if (result.success) {
        ref.invalidate(taskControllerProvider);
        final photoNote = result.photosRestored == 0 && result.projectsRestored > 0
            ? ' (Görseller Storage\'dan inemedi — kuralları kontrol edin)'
            : '';
        _showSnackBar(
          '✓ Geri yükleme tamamlandı! ${result.projectsRestored} proje, '
          '${result.tasksRestored} görev, ${result.photosRestored} fotoğraf$photoNote',
          isError: result.photosRestored == 0 && result.projectsRestored > 0,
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
    return PopScope(
      canPop: !_isLoading,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_isLoading) return;
        final leave = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Yedekleme sürüyor'),
            content: const Text(
              'Sayfadan çıkabilirsiniz; yedekleme arka planda devam eder.\n\n'
              'Uygulamayı tamamen kapatmayın — bitince bildirim gelecek.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Sayfada kal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Çık (arka planda sürsün)'),
              ),
            ],
          ),
        );
        if (leave == true && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: const Text('Yedekleme ve Geri Yükleme'),
      ),
      body: _isLoading && _currentProgress != null
          ? Column(
              children: [
                Expanded(
                  child: BackupProgressIndicator(progress: _currentProgress!),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: Text(
                    'Arka planda yedekleniyor. Sayfadan çıkabilirsiniz; '
                    'uygulamayı tamamen kapatmayın. Bitince bildirim gelecek.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            )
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
                              const SizedBox(height: 8),
                              Text(
                                _lastBackupInfo!.typeLabel,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Colors.grey[600],
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Divider(),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceAround,
                                children: [
                                  Expanded(
                                    child: _buildStatItem(
                                      context,
                                      Icons.folder,
                                      '${_lastBackupInfo!.projectCount}',
                                      'Proje',
                                    ),
                                  ),
                                  Expanded(
                                    child: _buildStatItem(
                                      context,
                                      Icons.photo,
                                      '${_lastBackupInfo!.photoCount}',
                                      'Fotoğraf',
                                    ),
                                  ),
                                  Expanded(
                                    child: _buildStatItem(
                                      context,
                                      Icons.storage,
                                      _formatSize(_lastBackupInfo!.totalSizeBytes),
                                      'Boyut',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    
                    // Yedekleme Ayarları
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Yedekleme Ayarları',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 16),
                            
                            // Otomatik yedekleme sıklığı
                            Row(
                              children: [
                                const Icon(Icons.schedule, size: 20),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Otomatik Yedekleme Sıklığı',
                                    style: Theme.of(context).textTheme.bodyMedium,
                                  ),
                                ),
                                DropdownButton<int>(
                                  value: _backupFrequency,
                                  items: const [
                                    DropdownMenuItem(value: 15, child: Text('15 sn')),
                                    DropdownMenuItem(value: 60, child: Text('1 dk')),
                                    DropdownMenuItem(value: 300, child: Text('5 dk')),
                                    DropdownMenuItem(value: -1, child: Text('Manuel')),
                                  ],
                                  onChanged: (value) async {
                                    if (value != null) {
                                      await BackupPreferences.setFrequencySeconds(value);
                                      setState(() => _backupFrequency = value);
                                      _showSnackBar(
                                        value == -1 
                                          ? 'Otomatik yedekleme kapatıldı'
                                          : 'Yedekleme sıklığı güncellendi: ${value}s',
                                        isError: false,
                                      );
                                    }
                                  },
                                ),
                              ],
                            ),
                            const Divider(height: 24),
                            
                            // WiFi-only option
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              secondary: const Icon(Icons.wifi),
                              title: const Text('Sadece WiFi\'de Yedekle'),
                              subtitle: const Text('Mobil veri kullanımını engelle'),
                              value: _wifiOnly,
                              onChanged: (value) async {
                                final prefs = await SharedPreferences.getInstance();
                                await prefs.setBool(BackupPreferences.wifiOnlyKey, value);
                                setState(() => _wifiOnly = value);
                                _showSnackBar(
                                  value 
                                    ? 'WiFi-only modu aktif'
                                    : 'Tüm ağlarda yedekleme aktif',
                                  isError: false,
                                );
                              },
                            ),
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
