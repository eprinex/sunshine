import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/core/config/app_bootstrap.dart';
import 'package:sunshine_life_hub/core/config/google_config.dart';
import '../services/authentication_guard.dart';
import '../services/auth_error_handler.dart';
import 'package:sunshine_life_hub/services/backup/restore_service.dart';
import 'package:sunshine_life_hub/services/backup/backup_logger.dart';
import 'package:sunshine_life_hub/widgets/backup_dialogs.dart';
import 'package:sunshine_life_hub/features/work/controllers/task_controller.dart';

/// Zorunlu Google Authentication ekranı
class CloudAuthScreen extends ConsumerStatefulWidget {
  const CloudAuthScreen({super.key});

  @override
  ConsumerState<CloudAuthScreen> createState() => _CloudAuthScreenState();
}

class _CloudAuthScreenState extends ConsumerState<CloudAuthScreen> {
  bool _isLoading = false;
  bool _isCheckingAuth = true; // Başlangıçta auth kontrolü yapılıyor
  String? _errorMessage;
  StreamSubscription<User?>? _authSubscription;

  @override
  void initState() {
    super.initState();
    if (AppBootstrap.firebaseReady) {
      _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user == null && mounted) {
          setState(() {
            _isCheckingAuth = false;
            _isLoading = false;
          });
        }
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkExistingAuth();
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  void _showLoginForm() {
    if (!mounted) return;
    setState(() {
      _isCheckingAuth = false;
      _isLoading = false;
    });
  }

  /// Oturum yalnızca Firebase Auth ile doğrulanır (Google guard çıkış sonrası yanıltıcı olabilir).
  Future<void> _checkExistingAuth() async {
    if (!AppBootstrap.firebaseReady) {
      if (mounted) {
        setState(() {
          _isCheckingAuth = false;
          final detail = AppBootstrap.firebaseInitError;
          _errorMessage = detail != null
              ? 'Firebase yapılandırılamadı: $detail'
              : 'Firebase yapılandırılamadı. Giriş yapılamaz; lütfen uygulamayı yeniden başlatın.';
        });
      }
      return;
    }

    try {
      // Firebase Auth, önceki oturumu asenkron yükler.
      // currentUser hemen null döner; asıl değer authStateChanges'tan gelir.
      // İlk event'i bekleyerek oturum bilgisini doğru şekilde alıyoruz.
      final firebaseUser = await FirebaseAuth.instance
          .authStateChanges()
          .first
          .timeout(const Duration(seconds: 5), onTimeout: () => null);
      
      if (firebaseUser == null) {
        _showLoginForm();
        return;
      }
      await _handleReinstallationCheck();
    } catch (e) {
      BackupLogger.error('Auth check error', e);
      _showLoginForm();
    }
  }

  /// Reinstallation kontrolü ve restore process
  Future<void> _handleReinstallationCheck() async {
    // İlk olarak yeni backup sistemini kontrol et
    await _checkForCloudBackup();
  }

  /// Yeni backup sistemi ile bulut yedeği kontrolü (Task 14.1)
  Future<void> _checkForCloudBackup() async {
    if (FirebaseAuth.instance.currentUser == null) {
      _showLoginForm();
      return;
    }

    try {
      // Daha önce restore yapıldıysa tekrar sorma
      final prefs = await SharedPreferences.getInstance();
      final hasRestoredBefore = prefs.getBool('backup_restore_checked') ?? false;
      
      if (hasRestoredBefore) {
        if (mounted && FirebaseAuth.instance.currentUser != null) {
          context.go('/');
        } else {
          _showLoginForm();
        }
        return;
      }
      
      final restoreService = RestoreService.getInstance();
      
      // Bulutta yedek var mı kontrol et
      final hasBackup = await restoreService
          .hasCloudBackup()
          .timeout(const Duration(seconds: 15), onTimeout: () => false);
      
      if (hasBackup) {
        // Yedek metadata'sını al
        final backupMetadata = await restoreService.getBackupMetadata();
        
        if (backupMetadata != null && mounted) {
          // FirstTimeBackupFoundDialog göster (Task 14.2)
          final shouldRestore = await FirstTimeBackupFoundDialog.show(
            context,
            backupMetadata,
          );
          
          if (shouldRestore == true) {
            // Kullanıcı "Evet, Geri Yükle" seçti
            await _performBackupRestore();
          } else {
            // Kullanıcı "Hayır, Boş Başla" seçti
            // Flag'i set et - bir daha sorma
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool('backup_restore_checked', true);
            if (mounted && FirebaseAuth.instance.currentUser != null) {
              context.go('/');
            } else {
              _showLoginForm();
            }
          }
          return;
        }
      }
      
      // Yedek yoksa flag'i set et ve ana ekrana git
      final prefsNoBackup = await SharedPreferences.getInstance();
      await prefsNoBackup.setBool('backup_restore_checked', true);
      if (mounted && FirebaseAuth.instance.currentUser != null) {
        context.go('/');
      } else {
        _showLoginForm();
      }
    } catch (e) {
      BackupLogger.error('Backup check error', e);
      if (mounted && FirebaseAuth.instance.currentUser != null) {
        context.go('/');
      } else {
        _showLoginForm();
      }
    }
  }

  /// Yeni backup sistemi ile geri yükleme işlemi
  Future<void> _performBackupRestore() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final restoreService = RestoreService.getInstance();
      
      final result = await restoreService.restoreAll(
        onProgress: (progress) {
          // İlerleme gösterimi için kullanılabilir
          print('Restore progress: ${progress.percentage.toStringAsFixed(0)}% - ${progress.currentItem ?? ""}');
        },
        clearLocalData: false,
      );

      if (result.success) {
        if (mounted) {
          ref.invalidate(taskControllerProvider);
          // Flag'i set et - bir daha sorma
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('backup_restore_checked', true);
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${result.projectsRestored} proje, ${result.tasksRestored} görev, ${result.photosRestored} fotoğraf geri yüklendi',
              ),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 3),
            ),
          );
          // Ana sayfaya git - projeler /annotate'de görünecek
          context.go('/');
        }
      } else {
        setState(() {
          _errorMessage = result.errorMessage ?? 'Geri yükleme başarısız';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Geri yükleme hatası: ${e.toString()}';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// Google ile giriş yap
  Future<void> _signInWithGoogle() async {
    if (!AppBootstrap.firebaseReady) {
      setState(() {
        _errorMessage = 'Firebase başlatılamadı. Google girişi şu an kullanılamıyor.';
      });
      return;
    }

    if (AppBootstrap.desktopOAuthMisconfigured) {
      setState(() {
        _errorMessage = GoogleConfig.desktopOAuthSetupHint;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authGuard = ref.read(authenticationGuardProvider);
      final result = await authGuard.signInWithGoogle();

      if (result.success) {
        // Giriş başarılı, reinstallation kontrolü yap
        await _handleReinstallationCheck();
      } else {
        setState(() {
          _errorMessage = result.error ?? 'Giriş başarısız';
        });
      }
    } on AuthError catch (authError) {
      setState(() {
        _errorMessage = AuthErrorHandler.getUserFriendlyMessage(authError);
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Giriş hatası: ${e.toString()}';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Auth kontrolü yapılıyorsa loading göster
    if (_isCheckingAuth) {
      return Scaffold(
        backgroundColor: Theme.of(context).brightness == Brightness.dark 
            ? const Color(0xFF0A0E27) 
            : const Color(0xFFE3F2FD),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }
    
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark 
          ? const Color(0xFF0A0E27) 
          : const Color(0xFFE3F2FD),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Logo ve başlık
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Colors.amber.shade200,
                      Colors.amber.shade400,
                      Colors.amber.shade600,
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.amber.withValues(alpha: 0.6),
                      blurRadius: 30,
                      spreadRadius: 10,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.wb_sunny,
                  size: 60,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 32),
              
              Text(
                'SUNSHINE LIFE HUB',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white
                      : const Color(0xFF1565C0),
                ),
                textAlign: TextAlign.center,
              ),
              
              const SizedBox(height: 16),
              
              Text(
                'Verileriniz güvenli bir şekilde bulutta saklanır',
                style: TextStyle(
                  fontSize: 16,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white70
                      : const Color(0xFF42A5F5),
                ),
                textAlign: TextAlign.center,
              ),
              
              const SizedBox(height: 48),
              
              // Giriş butonu
              if (_isLoading)
                const CircularProgressIndicator()
              else
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                    onPressed: AppBootstrap.firebaseReady ? _signInWithGoogle : null,
                    icon: Image.asset(
                      'assets/images/google_logo.png',
                      height: 24,
                      width: 24,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.login,
                        color: Colors.white,
                      ),
                    ),
                    label: const Text(
                      'Google ile Giriş Yap',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4285F4),
                      foregroundColor: Colors.white,
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              
              const SizedBox(height: 24),
              
              // Hata mesajı
              if (_errorMessage != null)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: Colors.red.shade600),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(
                            color: Colors.red.shade700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              
              const SizedBox(height: 32),
              
              // Bilgi metni
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.blue.shade900.withValues(alpha: 0.3)
                      : Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.cloud_outlined,
                      color: Colors.blue.shade600,
                      size: 32,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Bulut Tabanlı Veri Yönetimi',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.blue.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '• Verileriniz Firebase ile güvenle yedeklenir\n'
                      '• Cihaz değiştirdiğinizde yedekleriniz geri yüklenebilir\n'
                      '• Çevrimdışı değişiklikler bağlantı gelince senkronize edilir',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.blue.shade600,
                        height: 1.4,
                      ),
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
}
