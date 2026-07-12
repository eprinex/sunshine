import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/features/auth/services/account_access_service.dart';
import 'package:sunshine_life_hub/features/team_collab/services/support_ticket_service.dart';
import 'package:sunshine_life_hub/core/config/app_bootstrap.dart';
import 'package:sunshine_life_hub/core/config/google_config.dart';
import '../services/authentication_guard.dart';
import '../services/auth_error_handler.dart';
import 'package:sunshine_life_hub/services/backup/restore_service.dart';
import 'package:sunshine_life_hub/services/backup/backup_logger.dart';
import 'package:sunshine_life_hub/widgets/backup_dialogs.dart';
import 'package:sunshine_life_hub/features/work/controllers/task_controller.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sunshine_life_hub/core/auth/desktop_google_auth.dart';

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
  bool _accountLocked = false;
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
      _loadLockedState();
    });
  }

  Future<void> _loadLockedState() async {
    final locked = await AccountAccessService.isLocked();
    if (locked && mounted) {
      setState(() => _accountLocked = true);
    }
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
        final active = await AccountAccessService.ensureActive();
        if (!active) {
          if (mounted) setState(() => _accountLocked = true);
          return;
        }
        await AccountAccessService.clearLockedState();
        if (mounted) setState(() => _accountLocked = false);
        await _handleReinstallationCheck();
      } else {
        final err = (result.error ?? '').toLowerCase();
        if (err.contains('user-disabled') || err.contains('disabled')) {
          await _handleDisabledSignIn();
        } else {
          setState(() {
            _errorMessage = result.error ?? 'Giriş başarısız';
          });
        }
      }
    } on AuthError catch (authError) {
      final msg = AuthErrorHandler.getUserFriendlyMessage(authError);
      final raw = authError.toString().toLowerCase();
      if (raw.contains('user-disabled') || raw.contains('disabled')) {
        await _handleDisabledSignIn();
      } else {
        setState(() => _errorMessage = msg);
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-disabled') {
        await _handleDisabledSignIn();
      } else {
        setState(() => _errorMessage = 'Giriş hatası: ${e.message ?? e.code}');
      }
    } catch (e) {
      final raw = e.toString().toLowerCase();
      if (raw.contains('user-disabled') || raw.contains('disabled')) {
        await _handleDisabledSignIn();
      } else {
        setState(() => _errorMessage = 'Giriş hatası: ${e.toString()}');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleDisabledSignIn() async {
    String? email;
    String? name;
    try {
      final google = DesktopGoogleAuth.isDesktop
          ? DesktopGoogleAuth.createGoogleSignIn()
          : GoogleSignIn(serverClientId: GoogleConfig.firebaseWebClientId);
      final account = google.currentUser ?? await google.signInSilently();
      email = account?.email;
      name = account?.displayName;
    } catch (_) {}

    if (email != null && email.isNotEmpty) {
      await AccountAccessService.markLockedFromEmail(email, displayName: name);
    } else {
      await AccountAccessService.markLocked();
    }

    if (mounted) {
      setState(() {
        _accountLocked = true;
        _errorMessage = null;
      });
    }
  }

  Future<void> _openLockedSupportDialog() async {
    final identity = await AccountAccessService.lockedInfo();
    if (!mounted) return;

    final appEmailController =
        TextEditingController(text: identity?.email ?? '');
    final contactEmailController =
        TextEditingController(text: identity?.email ?? '');
    final messageController = TextEditingController();
    var sameContact = true;
    var sending = false;
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            return AlertDialog(
              title: const Text('Destek ekibine yaz'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Mesajınız destek ekibine iletilir. '
                      'Uygulamada kullandığınız e-posta ve size dönüş '
                      'yapılacak iletişim e-postasını yazın '
                      '(aynı da olabilir).',
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: appEmailController,
                      enabled: !sending,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Uygulama e-postası',
                        hintText: 'ornek@gmail.com',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (v) {
                        if (sameContact) {
                          contactEmailController.text = v;
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: contactEmailController,
                      enabled: !sending && !sameContact,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'İletişim e-postası',
                        hintText: 'Size dönüş yapılacak adres',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: sameContact,
                      title: const Text('İletişim e-postası aynı'),
                      onChanged: sending
                          ? null
                          : (v) {
                              setLocal(() {
                                sameContact = v ?? true;
                                if (sameContact) {
                                  contactEmailController.text =
                                      appEmailController.text;
                                }
                              });
                            },
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: messageController,
                      enabled: !sending,
                      maxLines: 5,
                      maxLength: 2000,
                      decoration: const InputDecoration(
                        labelText: 'Mesaj',
                        hintText: 'Sorununuzu kısaca yazın...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 8),
                      Text(error!, style: TextStyle(color: Colors.red.shade700)),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: sending ? null : () => Navigator.pop(ctx),
                  child: const Text('Kapat'),
                ),
                FilledButton(
                  onPressed: sending
                      ? null
                      : () async {
                          final appEmail = appEmailController.text.trim();
                          final contactEmail = sameContact
                              ? appEmail
                              : contactEmailController.text.trim();
                          final text = messageController.text.trim();

                          if (appEmail.isEmpty) {
                            setLocal(
                              () => error = 'Uygulama e-postasını yazın.',
                            );
                            return;
                          }
                          if (contactEmail.isEmpty) {
                            setLocal(
                              () => error = 'İletişim e-postasını yazın.',
                            );
                            return;
                          }
                          if (text.isEmpty) {
                            setLocal(() => error = 'Lütfen mesajınızı yazın.');
                            return;
                          }

                          setLocal(() {
                            sending = true;
                            error = null;
                          });
                          try {
                            await SupportTicketService.instance
                                .submitLockedAccountTicket(
                              message: text,
                              appEmail: appEmail,
                              contactEmail: contactEmail,
                              displayName: identity?.displayName,
                              knownUid: identity?.uid,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Mesajınız iletildi. Teşekkürler.',
                                  ),
                                ),
                              );
                            }
                          } catch (e) {
                            setLocal(() {
                              sending = false;
                              final raw = e.toString();
                              error = raw.contains('Geçerli')
                                  ? raw.replaceFirst('Exception: ', '')
                                  : 'Gönderilemedi. Lütfen internetinizi kontrol edip tekrar deneyin.';
                            });
                          }
                        },
                  child: sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Gönder'),
                ),
              ],
            );
          },
        );
      },
    );

    appEmailController.dispose();
    contactEmailController.dispose();
    messageController.dispose();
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
        child: SingleChildScrollView(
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

              if (_accountLocked) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.lock_outline, color: Colors.orange.shade800),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Hesabınız kilitlenmiş',
                              style: TextStyle(
                                color: Colors.orange.shade900,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Uygulamaya şu an giriş yapamazsınız. '
                        'Yardım için destek ekibine yazabilirsiniz.',
                        style: TextStyle(
                          color: Colors.orange.shade900,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _openLockedSupportDialog,
                          icon: const Icon(Icons.support_agent_rounded),
                          label: const Text('Destek ekibine yaz'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.orange.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              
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
