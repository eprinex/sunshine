import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/sync/simple_backup_service.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/work/controllers/task_controller.dart';
import 'package:sunshine_life_hub/features/auth/providers/auth_provider.dart';
import 'package:intl/intl.dart';

class SimpleBackupScreen extends ConsumerStatefulWidget {
  const SimpleBackupScreen({super.key});

  @override
  ConsumerState<SimpleBackupScreen> createState() => _SimpleBackupScreenState();
}

class _SimpleBackupScreenState extends ConsumerState<SimpleBackupScreen> {
  final _backupService = SimpleBackupService();
  final _projectStorage = AnnotationStorageService();

  bool _isLoading = false;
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

  Future<void> _startBackup() async {
    final user = ref.read(authProvider).user;
    if (user == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen önce Google ile giriş yapın')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 1. Projeleri topla
      final projects = await _projectStorage.listProjects();
      final projectsData = projects.map((p) => {
        'id': p.id,
        'name': p.name,
        'type': p.type.name,
        'imagePath': p.imagePath,
        'createdAt': p.createdAt.toIso8601String(),
      }).toList();

      // 2. Görevleri topla
      final taskState = ref.read(taskControllerProvider);
      final tasksData = taskState.tasks.map((t) => t.toJson()).toList();

      // 3. Kullanıcı bilgilerini topla
      final authState = ref.read(authProvider);
      final userProfile = authState.user != null ? {
        'id': authState.user!.id,
        'email': authState.user!.email,
        'displayName': authState.user!.displayName,
        'photoUrl': authState.user!.photoUrl,
      } : null;

      // 4. Tüm verileri tek bir map'te topla
      final allData = {
        'projects': projectsData,
        'tasks': tasksData,
        'userProfile': userProfile,
        'version': '1.0',
        'timestamp': DateTime.now().toIso8601String(),
      };

      // Debug: Veriyi konsola yazdır
      print('🔵 YEDEKLEME BAŞLIYOR...');
      print('🔵 Proje sayısı: ${projectsData.length}');
      print('🔵 Görev sayısı: ${tasksData.length}');
      print('🔵 Kullanıcı: ${userProfile?['email']}');

      // 5. Firestore'a yedekle
      await _backupService.backupAllData(allData);

      print('✅ YEDEKLEME BAŞARILI!');

      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _lastBackup = DateTime.now();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✓ ${projectsData.length} proje ve ${tasksData.length} görev yedeklendi'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 5),
        ),
      );
    } catch (e, stackTrace) {
      print('❌ YEDEKLEME HATASI: $e');
      print('❌ Stack trace: $stackTrace');
      
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Hata: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 10),
        ),
      );
    }
  }

  Future<void> _startRestore() async {
    final user = ref.read(authProvider).user;
    if (user == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen önce Google ile giriş yapın')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      print('🔵 GERİ YÜKLEME BAŞLIYOR...');
      
      // 1. Firestore'dan verileri çek
      final allData = await _backupService.restoreAllData();

      if (allData == null) {
        print('⚠️ Bulutta yedek bulunamadı');
        if (!mounted) return;
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bulutta yedek bulunamadı. Önce yedekleme yapın.'),
            duration: Duration(seconds: 5),
          ),
        );
        return;
      }

      print('✅ Buluttan veri indirildi');
      print('🔵 Veri içeriği: ${allData.keys}');

      // 2. Projeleri geri yükle
      final projectsData = (allData['projects'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      print('🔵 Proje sayısı: ${projectsData.length}');
      
      // 3. Görevleri geri yükle
      final tasksData = (allData['tasks'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      print('🔵 Görev sayısı: ${tasksData.length}');

      // 4. Kullanıcı profili
      final userProfile = allData['userProfile'] as Map<String, dynamic>?;
      print('🔵 Kullanıcı: ${userProfile?['email']}');

      // TODO: Burada projeleri ve görevleri yerel veritabanına kaydet
      // Şimdilik sadece sayıları gösterelim

      print('✅ GERİ YÜKLEME TAMAMLANDI');

      if (!mounted) return;
      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✓ ${projectsData.length} proje ve ${tasksData.length} görev bulundu'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 5),
        ),
      );
    } catch (e, stackTrace) {
      print('❌ GERİ YÜKLEME HATASI: $e');
      print('❌ Stack trace: $stackTrace');
      
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Hata: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 10),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Basit Yedekleme')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const Icon(Icons.backup, size: 48, color: Colors.blue),
                        const SizedBox(height: 16),
                        Text(
                          'Son Yedekleme',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _lastBackup != null
                              ? DateFormat('d MMMM yyyy, HH:mm', 'tr_TR').format(_lastBackup!)
                              : 'Henüz yedekleme yapılmadı',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _startBackup,
                  icon: const Icon(Icons.cloud_upload),
                  label: const Text('Buluta Yedekle'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.all(16),
                    backgroundColor: Colors.blue,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _startRestore,
                  icon: const Icon(Icons.cloud_download),
                  label: const Text('Geri Yükle'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.all(16),
                    backgroundColor: Colors.green,
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Emin misiniz?'),
                        content: const Text('Buluttaki tüm yedekler silinecek.'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('İptal'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            style: FilledButton.styleFrom(backgroundColor: Colors.red),
                            child: const Text('Sil'),
                          ),
                        ],
                      ),
                    );

                    if (confirm == true && mounted) {
                      await _backupService.deleteCloudData();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Bulut verileri silindi')),
                        );
                        _loadLastBackupTime();
                      }
                    }
                  },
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
}
