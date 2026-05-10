import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/sync/backup_service.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/work/controllers/task_controller.dart';
import 'package:sunshine_life_hub/features/auth/providers/auth_provider.dart';
import 'package:intl/intl.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  final _backupService = BackupService();
  final _projectStorage = AnnotationStorageService();

  bool _isLoading = false;
  String? _statusMessage;
  double _progress = 0.0;
  DateTime? _lastBackup;

  @override
  void initState() {
    super.initState();
    _loadLastBackupTime();
  }

  Future<void> _loadLastBackupTime() async {
    final time = await _backupService.getLastBackupTime();
    if (mounted) {
      setState(() => _lastBackup = time);
    }
  }

  Future<void> _startRestore() async {
    final user = ref.read(authProvider).user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen önce Google ile giriş yapın')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _statusMessage = 'Buluttan veriler indiriliyor...';
      _progress = 0.0;
    });

    try {
      // 1. Download all user data
      final downloadResult = await _backupService.downloadAllUserData(
        onProgress: (progress, message) {
          if (mounted) {
            setState(() {
              _progress = progress * 0.5; // First half of progress
              _statusMessage = message;
            });
          }
        },
      );

      if (!downloadResult.success) {
        throw BackupException('Download failed: ${downloadResult.errors.join(', ')}');
      }

      if (!mounted) return;
      setState(() => _statusMessage = 'Veriler yerel sisteme aktarılıyor...');

      // 2. Restore projects if any
      if (downloadResult.projects.isNotEmpty) {
        final restoreProjectsResult = await _backupService.restoreProjects(
          downloadResult.projects,
          onProgress: (progress, message) {
            if (mounted) {
              setState(() {
                _progress = 0.5 + (progress * 0.3); // 50-80% of total progress
                _statusMessage = message;
              });
            }
          },
        );
        
        if (!restoreProjectsResult.success) {
          downloadResult.errors.addAll(restoreProjectsResult.errors);
        }
      }

      // 3. Restore tasks if any
      if (downloadResult.tasks.isNotEmpty) {
        final restoreTasksResult = await _backupService.restoreTasksWithProgress(
          onProgress: (progress, message) {
            if (mounted) {
              setState(() {
                _progress = 0.8 + (progress * 0.2); // 80-100% of total progress
                _statusMessage = message;
              });
            }
          },
        );
        
        if (!restoreTasksResult.success) {
          downloadResult.errors.addAll(restoreTasksResult.errors);
        }
      }

      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = null;
          _progress = 0.0;
        });

        if (downloadResult.errors.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Geri yükleme tamamlandı! ${downloadResult.projects.length} proje, ${downloadResult.tasks.length} görev, ${downloadResult.imageIds.length} resim, profil ve ayarlar geri yüklendi.',
              ),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          _showErrorDialog(downloadResult.errors);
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
          SnackBar(content: Text('Geri yükleme hatası: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _startBackup() async {
    final user = ref.read(authProvider).user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen önce Google ile giriş yapın')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _statusMessage = 'Veriler hazırlanıyor...';
      _progress = 0.0;
    });

    try {
      // 1. Projeleri çek
      final projects = await _projectStorage.listProjects();
      final projectsData = <Map<String, dynamic>>[];
      final imagePaths = <String>[];

      for (final project in projects) {
        projectsData.add({
          'id': project.id,
          'name': project.name,
          'type': project.type.name,
          'imagePath': project.imagePath,
          'createdAt': project.createdAt.toIso8601String(),
        });

        if (project.imagePath != null) {
          imagePaths.add(project.imagePath!);
        }
      }

      // 2. Görevleri çek
      final taskState = ref.read(taskControllerProvider);
      final tasksData = taskState.tasks.map((task) => task.toJson()).toList();

      // 3. Kullanıcı profil bilgilerini hazırla
      final authState = ref.read(authProvider);
      final userProfile = authState.user != null ? {
        'id': authState.user!.id,
        'email': authState.user!.email,
        'displayName': authState.user!.displayName,
        'photoUrl': authState.user!.photoUrl,
        'signInTime': authState.user!.signInTime.toIso8601String(),
      } : null;

      // 4. Uygulama ayarlarını hazırla (örnek - gerçek ayarları buraya ekleyin)
      final appSettings = {
        'theme': 'system', // Tema ayarları
        'language': 'tr',  // Dil ayarları
        'notifications': true, // Bildirim ayarları
        'autoBackup': false, // Otomatik yedekleme
        'backupFrequency': 'weekly', // Yedekleme sıklığı
      };

      // 5. Ölçüm verilerini hazırla (örnek - gerçek ölçümleri buraya ekleyin)
      final measurements = <Map<String, dynamic>>[];
      // TODO: Gerçek ölçüm verilerini buradan alın

      // 6. Belge dosyalarını hazırla (örnek - gerçek belgeleri buraya ekleyin)
      final documentPaths = <String>[];
      // TODO: Gerçek belge dosyalarının yollarını buradan alın

      // 7. Çizim dosyalarını hazırla (örnek - gerçek çizimleri buraya ekleyin)
      final drawingPaths = <String>[];
      // TODO: Gerçek çizim dosyalarının yollarını buradan alın

      // 8. Comprehensive yedeklemeyi başlat
      if (!mounted) return;
      setState(() => _statusMessage = 'Tüm veriler buluta yükleniyor...');

      final result = await _backupService.fullBackup(
        projects: projectsData,
        tasks: tasksData,
        imagePaths: imagePaths,
        userProfile: userProfile,
        appSettings: appSettings,
        measurements: measurements,
        documentPaths: documentPaths,
        drawingPaths: drawingPaths,
        onProgress: (progress, message) {
          if (mounted) {
            setState(() {
              _progress = progress;
              _statusMessage = message;
            });
          }
        },
      );

      if (mounted) {
        setState(() {
          _lastBackup = result.timestamp;
          _isLoading = false;
          _statusMessage = null;
        });

        if (result.success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Yedekleme başarıyla tamamlandı'),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          _showErrorDialog(result.errors);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hata: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _showErrorDialog(List<String> errors) async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Yedekleme Uyarıları'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: errors.length,
            itemBuilder: (context, index) => ListTile(
              leading: const Icon(Icons.warning, color: Colors.orange),
              title: Text(errors[index]),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tamam'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('Yedekleme & Geri Yükleme')),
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
                const SizedBox(height: 24),
                _buildActionCard(
                  context,
                  title: 'Buluta Yedekle',
                  subtitle:
                      'Projeleri, resimleri, görevleri, çizimleri, belgeleri, ölçümleri, ayarları ve profil bilgilerini Google hesabınıza yedekleyin.',
                  icon: Icons.cloud_upload_rounded,
                  color: Colors.blue,
                  onTap: _startBackup,
                ),
                const SizedBox(height: 16),
                _buildActionCard(
                  context,
                  title: 'Geri Yükle',
                  subtitle: 'Google Drive\'dan yedeklenen tüm verileri (projeler, görevler, resimler, çizimler, belgeler, ölçümler, ayarlar, profil) geri yükleyin.',
                  icon: Icons.cloud_download_rounded,
                  color: Colors.green,
                  onTap: _startRestore,
                ),
                const SizedBox(height: 16),
                _buildActionCard(
                  context,
                  title: 'Bulut Verilerini Sil',
                  subtitle: 'Yedeklenen tüm verileri kalıcı olarak silin.',
                  icon: Icons.delete_forever_rounded,
                  color: Colors.red,
                  onTap: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Emin misiniz?'),
                        content: const Text(
                          'Bu işlem geri alınamaz. Buluttaki tüm yedekleriniz silinecektir.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('İptal'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.red,
                            ),
                            child: const Text('Sil'),
                          ),
                        ],
                      ),
                    );

                    if (confirm == true && mounted) {
                      await _backupService.deleteAllCloudData();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Bulut verileri silindi'),
                          ),
                        );
                        _loadLastBackupTime();
                      }
                    }
                  },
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
            const Icon(Icons.backup_rounded, size: 48, color: Colors.indigo),
            const SizedBox(height: 16),
            Text(
              'Son Yedekleme',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Text(
              _lastBackup != null
                  ? DateFormat(
                      'd MMMM yyyy, HH:mm',
                      'tr_TR',
                    ).format(_lastBackup!)
                  : 'Henüz yedekleme yapılmadı',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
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
}