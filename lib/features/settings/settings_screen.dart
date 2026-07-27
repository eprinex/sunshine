import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sunshine_life_hub/core/auth/auth_session.dart';
import 'package:sunshine_life_hub/core/theme/theme_controller.dart';
import 'package:sunshine_life_hub/core/theme/accent_controller.dart';
import 'package:sunshine_life_hub/core/theme/hub_layout_controller.dart';
import 'package:sunshine_life_hub/features/auth/providers/auth_provider.dart';
import 'package:sunshine_life_hub/features/auth/services/user_profile_service.dart';
import 'package:sunshine_life_hub/features/cloud/screens/sync_details_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/services/diagnostics/app_error_reporter.dart';
import 'package:sunshine_life_hub/services/updates/app_update_service.dart';
import 'package:sunshine_life_hub/widgets/app_update_dialog.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with SingleTickerProviderStateMixin {
  bool _notificationsEnabled = true;
  bool _hapticFeedback = true;
  String _versionLabel = '…';
  bool _checkingUpdate = false;
  bool _updatingPhoto = false;

  late AnimationController _animController;
  late List<Animation<double>> _sectionAnimations;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    _loadVersion();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    // 5 bölüm için stagger animasyonu
    _sectionAnimations = List.generate(5, (i) {
      final start = i * 0.1;
      final end = (start + 0.5).clamp(0.0, 1.0);
      return Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
          parent: _animController,
          curve: Interval(start, end, curve: Curves.easeOut),
        ),
      );
    });

    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _notificationsEnabled = prefs.getBool('pref_notifications') ?? true;
        _hapticFeedback = prefs.getBool('pref_haptic') ?? true;
      });
    });
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _versionLabel = '${info.version}+${info.buildNumber}';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _versionLabel = '—');
    }
  }

  Future<void> _checkForUpdate() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    try {
      await AppUpdateChecker.maybePrompt(
        context,
        forceRefresh: true,
        showUpToDateSnack: true,
      );
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pref_notifications', _notificationsEnabled);
    await prefs.setBool('pref_haptic', _hapticFeedback);
  }

  Widget _animated(int index, Widget child) {
    return AnimatedBuilder(
      animation: _sectionAnimations[index],
      builder: (context, _) {
        final v = _sectionAnimations[index].value;
        return Transform.translate(
          offset: Offset(0, 20 * (1 - v)),
          child: Opacity(opacity: v, child: child),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = ref.watch(accentControllerProvider);
    final themeMode = ref.watch(themeControllerProvider);
    final hubLayout = ref.watch(hubLayoutControllerProvider);
    final authState = ref.watch(authProvider);
    final size = MediaQuery.of(context).size;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        title: const Text(
          'Ayarlar',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          // ─── GÜNEŞ ARKA PLAN (navigation hub ile aynı stil) ──────────
          Positioned(
            right: -80,
            top: size.height * 0.1,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    accentColor.withValues(alpha: 0.25),
                    accentColor.withValues(alpha: 0.1),
                    accentColor.withValues(alpha: 0.03),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.4, 0.7, 1.0],
                ),
              ),
            ),
          ),
          Positioned(
            right: -60,
            top: size.height * 0.1 + 20,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    accentColor.withValues(alpha: 0.15),
                    accentColor.withValues(alpha: 0.05),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),

          // ─── İÇERİK ──────────────────────────────────────────────────
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 0 — Profil kartı
                _animated(0, _buildProfileCard(authState, accentColor, isDark)),

                const SizedBox(height: 24),

                // 1 — Görünüm
                _animated(
                  1,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionTitle('Görünüm', Icons.palette, accentColor),
                      const SizedBox(height: 12),
                      _buildSettingsCard(isDark, [
                        _buildThemeSelector(themeMode, accentColor, isDark),
                        const Divider(height: 1),
                        _buildAccentColorSelector(accentColor, isDark),
                        const Divider(height: 1),
                        _buildHubLayoutSelector(
                          hubLayout,
                          accentColor,
                          isDark,
                        ),
                      ]),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // 2 — Bildirimler ve Takım İşbirliği
                _animated(
                  2,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionTitle('Tercihler', Icons.tune_rounded, accentColor),
                      const SizedBox(height: 12),
                      _buildSettingsCard(isDark, [
                        _buildSwitchTile(
                          title: 'Bildirimler',
                          subtitle: 'Uygulama bildirimleri al',
                          icon: Icons.notifications_outlined,
                          value: _notificationsEnabled,
                          accentColor: accentColor,
                          onChanged: (v) {
                            setState(() => _notificationsEnabled = v);
                            _savePrefs();
                          },
                        ),
                        const Divider(height: 1),
                        _buildSwitchTile(
                          title: 'Dokunuş Geri Bildirimi',
                          subtitle: 'Titreşimle dokunuş onayı',
                          icon: Icons.vibration,
                          value: _hapticFeedback,
                          accentColor: accentColor,
                          onChanged: (v) {
                            setState(() => _hapticFeedback = v);
                            _savePrefs();
                          },
                        ),
                        const Divider(height: 1),
                      ]),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // 3 — Yedekleme
                _animated(
                  3,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionTitle('Yedekleme & Senkronizasyon', Icons.backup_rounded, accentColor),
                      const SizedBox(height: 12),
                      _buildGradientActionCard(
                        icon: Icons.settings_backup_restore_rounded,
                        title: 'Yedekleme Ayarları',
                        subtitle: 'Otomatik yedekleme ve kurtarma',
                        color: const Color(0xFF3B82F6),
                        secondaryColor: const Color(0xFF1D4ED8),
                        onTap: () => context.push('/backup'),
                      ),
                      const SizedBox(height: 12),
                      // Hata ve sistem doğrulama durumu
                      _buildErrorStatusCard(accentColor, isDark),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // 4 — Destek + Hakkında + Çıkış
                _animated(
                  4,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionTitle('Destek', Icons.support_agent_rounded, accentColor),
                      const SizedBox(height: 12),
                      _buildGradientActionCard(
                        icon: Icons.support_agent_rounded,
                        title: 'Destek talebi',
                        subtitle: 'Sorun bildir veya yardım iste',
                        color: const Color(0xFF0EA5E9),
                        secondaryColor: const Color(0xFF0369A1),
                        onTap: () => context.push('/support'),
                      ),
                      const SizedBox(height: 20),
                      _buildSectionTitle('Hakkında', Icons.info_outline, accentColor),
                      const SizedBox(height: 12),
                      _buildSettingsCard(isDark, [
                        ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(Icons.info_rounded, color: accentColor, size: 20),
                          ),
                          title: const Text(
                            'Sürüm',
                            style: TextStyle(fontWeight: FontWeight.w500),
                          ),
                          subtitle: Text(_versionLabel),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.system_update_alt_rounded,
                              color: Color(0xFF059669),
                              size: 20,
                            ),
                          ),
                          title: const Text(
                            'Güncelleme kontrol',
                            style: TextStyle(fontWeight: FontWeight.w500),
                          ),
                          subtitle: const Text('Son sürüme güncelle'),
                          trailing: _checkingUpdate
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.chevron_right),
                          onTap: _checkingUpdate ? null : _checkForUpdate,
                        ),
                      ]),

                      if (authState.isAuthenticated) ...[
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.logout_rounded, color: Colors.red),
                            label: const Text(
                              'Çıkış Yap',
                              style: TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            onPressed: () => _confirmSignOut(),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: Colors.red.withValues(alpha: 0.6),
                                width: 1.5,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── GRADİENT AKSİYON KARTI (games screen stili) ────────────────────────

  Widget _buildGradientActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required Color secondaryColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 80,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [color, secondaryColor],
          ),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Dekoratif daire
            Positioned(
              right: -30,
              top: -30,
              child: Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3),
                        width: 1.5,
                      ),
                    ),
                    child: Icon(icon, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Colors.white,
                      size: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── HATA DURUM KARTI ────────────────────────────────────────────────────

  Widget _buildErrorStatusCard(Color accentColor, bool isDark) {
    return ValueListenableBuilder<List<AppErrorEntry>>(
      valueListenable: AppErrorReporter.entries,
      builder: (context, entries, _) {
        final fatalErrors = entries.where((e) => e.fatal).toList();
        final warnings = entries.where((e) => !e.fatal).toList();
        final hasErrors = entries.isNotEmpty;

        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: hasErrors
                  ? (fatalErrors.isNotEmpty ? Colors.red.withValues(alpha: 0.4) : Colors.orange.withValues(alpha: 0.4))
                  : Colors.green.withValues(alpha: 0.4),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Başlık
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: hasErrors
                            ? (fatalErrors.isNotEmpty ? Colors.red.withValues(alpha: 0.1) : Colors.orange.withValues(alpha: 0.1))
                            : Colors.green.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        hasErrors
                            ? (fatalErrors.isNotEmpty ? Icons.error_rounded : Icons.warning_rounded)
                            : Icons.check_circle_rounded,
                        color: hasErrors
                            ? (fatalErrors.isNotEmpty ? Colors.red : Colors.orange)
                            : Colors.green,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sistem Durumu',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: isDark ? Colors.white : Colors.grey[900],
                            ),
                          ),
                          Text(
                            hasErrors
                                ? '${fatalErrors.length} hata, ${warnings.length} uyarı'
                                : 'Tüm sistemler normal',
                            style: TextStyle(
                              fontSize: 12,
                              color: hasErrors
                                  ? (fatalErrors.isNotEmpty ? Colors.red : Colors.orange)
                                  : Colors.green,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (hasErrors)
                      TextButton(
                        onPressed: () => AppErrorReporter.clear(),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          'Temizle',
                          style: TextStyle(
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              if (hasErrors) ...[
                Divider(height: 1, color: isDark ? Colors.white12 : Colors.black12),
                // Son 5 hata
                ...entries.reversed.take(5).map((e) => _buildErrorItem(e, isDark)),
                if (entries.length > 5)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Text(
                      '+ ${entries.length - 5} daha fazla kayıt',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.grey[500] : Colors.grey[500],
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 8),
              ] else
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(
                    'Herhangi bir hata veya başarısız doğrulama tespit edilmedi.',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildErrorItem(AppErrorEntry e, bool isDark) {
    return InkWell(
      onTap: () => _showErrorDetail(e),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              e.fatal ? Icons.error_outline : Icons.info_outline,
              size: 16,
              color: e.fatal ? Colors.red : Colors.orange,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.message,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.white70 : Colors.grey[800],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        e.source == 'restore_tasks'
                            ? 'Görev geri yükleme'
                            : e.source,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: e.source == 'restore_tasks'
                              ? FontWeight.w600
                              : FontWeight.normal,
                          color: e.source == 'restore_tasks'
                              ? Colors.orange
                              : (isDark ? Colors.grey[500] : Colors.grey[500]),
                        ),
                      ),
                      Text(
                        ' • ${_formatErrorTime(e.timestamp)}',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? Colors.grey[500] : Colors.grey[500],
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
    );
  }

  String _formatErrorTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Az önce';
    if (diff.inMinutes < 60) return '${diff.inMinutes} dk önce';
    if (diff.inHours < 24) return '${diff.inHours} sa önce';
    return '${dt.day}.${dt.month} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
  }

  void _showErrorDetail(AppErrorEntry e) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Row(
          children: [
            Icon(e.fatal ? Icons.error : Icons.warning, color: e.fatal ? Colors.red : Colors.orange),
            const SizedBox(width: 8),
            const Expanded(child: Text('Hata Detayı')),
          ],
        ),
        content: SingleChildScrollView(
          child: SelectableText(
            [
              'Tarih: ${e.timestamp.toLocal()}',
              'Kaynak: ${e.source}',
              'Mesaj: ${e.message}',
              if (e.error != null) 'Hata: ${e.error}',
              if (e.stackTrace != null) 'Stack:\n${e.stackTrace}',
            ].join('\n\n'),
            style: const TextStyle(fontSize: 12),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }

  // ─── PROFİL KARTI ─────────────────────────────────────────────────────────

  Future<void> _showPhotoEditSheet() async {
    if (_updatingPhoto) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Galeriden seç'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadPhoto(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Kamera ile çek'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadPhoto(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: const Text('Google fotoğrafımı kullan'),
                onTap: () {
                  Navigator.pop(ctx);
                  _useGooglePhoto();
                },
              ),
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: const Text('Kullanıcı adını düzenle'),
                onTap: () {
                  Navigator.pop(ctx);
                  context.push('/profile');
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickAndUploadPhoto(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final xFile = await picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (xFile == null) return;
      setState(() => _updatingPhoto = true);
      final err =
          await UserProfileService.uploadAndSetProfilePhoto(File(xFile.path));
      if (!mounted) return;
      if (err != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err), backgroundColor: Colors.red.shade700),
        );
      } else {
        await ref.read(authProvider.notifier).refreshCurrentUser();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profil fotoğrafı güncellendi')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Fotoğraf seçilemedi: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _updatingPhoto = false);
    }
  }

  Future<void> _useGooglePhoto() async {
    setState(() => _updatingPhoto = true);
    try {
      final err = await UserProfileService.useGoogleProfilePhoto();
      if (!mounted) return;
      if (err != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err), backgroundColor: Colors.red.shade700),
        );
      } else {
        await ref.read(authProvider.notifier).refreshCurrentUser();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Google fotoğrafı uygulandı')),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingPhoto = false);
    }
  }

  Widget _buildProfileCard(AuthState authState, Color accentColor, bool isDark) {
    final googleUser = authState.user;
    final displayName = googleUser?.displayName ?? 'Kullanıcı';
    final email = googleUser?.email ?? '';
    final initials = displayName
        .split(' ')
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0])
        .join('')
        .toUpperCase();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accentColor.withValues(alpha: 0.8),
            accentColor.withValues(alpha: 0.5),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: authState.isAuthenticated ? _showPhotoEditSheet : null,
                child: Stack(
                  children: [
                    Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: _updatingPhoto
                            ? const ColoredBox(
                                color: Colors.black26,
                                child: Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              )
                            : googleUser?.photoUrl != null
                                ? Image.network(
                                    googleUser!.photoUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        _buildInitialsAvatar(
                                      initials,
                                      accentColor,
                                    ),
                                  )
                                : _buildInitialsAvatar(initials, accentColor),
                      ),
                    ),
                    if (authState.isAuthenticated)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: accentColor, width: 1.5),
                          ),
                          child: Icon(
                            Icons.camera_alt_rounded,
                            size: 14,
                            color: accentColor,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (email.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.email,
                            size: 14,
                            color: Colors.white70,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              email,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Colors.white70,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: authState.isAuthenticated
                            ? Colors.green.withValues(alpha: 0.3)
                            : Colors.grey.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: authState.isAuthenticated
                              ? Colors.green
                              : Colors.grey,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: authState.isAuthenticated
                                  ? Colors.green
                                  : Colors.grey,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            authState.isAuthenticated
                                ? 'Çevrimiçi'
                                : 'Çevrimdışı',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: authState.isAuthenticated
                                  ? Colors.green
                                  : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (authState.isAuthenticated) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _updatingPhoto ? null : _showPhotoEditSheet,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white70),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    icon: const Icon(Icons.edit_rounded, size: 18),
                    label: const Text('Profili düzenle'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/profile'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white70),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    icon: const Icon(Icons.badge_outlined, size: 18),
                    label: const Text('Kullanıcı adı'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInitialsAvatar(String initials, Color color) {
    return Container(
      color: color.withValues(alpha: 0.3),
      alignment: Alignment.center,
      child: Text(
        initials.isEmpty ? '?' : initials,
        style: const TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
    );
  }

  // ─── TEMA SEÇİCİ ──────────────────────────────────────────────────────────

  Widget _buildThemeSelector(ThemeMode themeMode, Color accentColor, bool isDark) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.dark_mode, color: accentColor, size: 22),
              const SizedBox(width: 12),
              const Text(
                'Tema',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildThemeOption(
                icon: Icons.wb_sunny,
                label: 'Açık',
                selected: themeMode == ThemeMode.light,
                accentColor: accentColor,
                onTap: () => ref
                    .read(themeControllerProvider.notifier)
                    .set(ThemeMode.light),
              ),
              const SizedBox(width: 12),
              _buildThemeOption(
                icon: Icons.dark_mode,
                label: 'Koyu',
                selected: themeMode == ThemeMode.dark,
                accentColor: accentColor,
                onTap: () => ref
                    .read(themeControllerProvider.notifier)
                    .set(ThemeMode.dark),
              ),
              const SizedBox(width: 12),
              _buildThemeOption(
                icon: Icons.brightness_auto,
                label: 'Sistem',
                selected: themeMode == ThemeMode.system,
                accentColor: accentColor,
                onTap: () => ref
                    .read(themeControllerProvider.notifier)
                    .set(ThemeMode.system),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildThemeOption({
    required IconData icon,
    required String label,
    required bool selected,
    required Color accentColor,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? accentColor.withValues(alpha: 0.15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? accentColor : Colors.grey.withValues(alpha: 0.3),
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: selected ? accentColor : Colors.grey,
                size: 24,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.normal,
                  color: selected ? accentColor : Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── VURGU RENGİ SEÇİCİ ──────────────────────────────────────────────────

  Widget _buildHubLayoutSelector(
    HubLayoutMode mode,
    Color accentColor,
    bool isDark,
  ) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.dashboard_customize_rounded,
                  color: accentColor, size: 22),
              const SizedBox(width: 12),
              const Text(
                'Ana menü',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Kolay: kısayollar, yemek listesi ve arama. Profesyonel: son hareketler ve arama.',
            style: TextStyle(
              fontSize: 12,
              color: isDark ? Colors.grey[400] : Colors.grey[600],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildThemeOption(
                icon: Icons.grid_view_rounded,
                label: 'Kolay',
                selected: mode == HubLayoutMode.simple,
                accentColor: accentColor,
                onTap: () => ref
                    .read(hubLayoutControllerProvider.notifier)
                    .set(HubLayoutMode.simple),
              ),
              const SizedBox(width: 12),
              _buildThemeOption(
                icon: Icons.view_agenda_rounded,
                label: 'Profesyonel',
                selected: mode == HubLayoutMode.professional,
                accentColor: accentColor,
                onTap: () => ref
                    .read(hubLayoutControllerProvider.notifier)
                    .set(HubLayoutMode.professional),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAccentColorSelector(Color accentColor, bool isDark) {
    final accentColors = [
      const Color(0xFFF59E0B), // Amber
      const Color(0xFF3B82F6), // Blue
      const Color(0xFF10B981), // Emerald
      const Color(0xFFEF4444), // Red
      const Color(0xFF8B5CF6), // Violet
      const Color(0xFFEC4899), // Pink
      const Color(0xFF06B6D4), // Cyan
      const Color(0xFF84CC16), // Lime
      const Color(0xFF6366F1), // Indigo
      const Color(0xFFFF5722), // Deep Orange
    ];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.palette, color: accentColor, size: 22),
              const SizedBox(width: 12),
              const Text(
                'Vurgu Rengi',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: accentColors.map((color) {
              final isSelected = (accentColor.toARGB32() == color.toARGB32());
              return GestureDetector(
                onTap: () => ref
                    .read(accentControllerProvider.notifier)
                    .set(color),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: isSelected ? 48 : 42,
                  height: isSelected ? 48 : 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    border: Border.all(
                      color: isSelected ? Colors.white : Colors.transparent,
                      width: 3,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: color.withValues(alpha: 0.5),
                              blurRadius: 12,
                              spreadRadius: 2,
                            ),
                          ]
                        : [],
                  ),
                  child: isSelected
                      ? const Icon(
                          Icons.check,
                          color: Colors.white,
                          size: 20,
                        )
                      : null,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ─── YARDIMCI WİDGET'LAR ──────────────────────────────────────────────────

  Widget _buildSectionTitle(String title, IconData icon, Color accentColor) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: accentColor, size: 18),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: accentColor,
          ),
        ),
      ],
    );
  }

  Widget _buildSettingsCard(bool isDark, List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: isDark ? const Color(0xFF1C2340) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(children: children),
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: Colors.grey[500]),
      ),
      secondary: Icon(icon, color: accentColor, size: 22),
      value: value,
      activeThumbColor: accentColor,
      onChanged: onChanged,
    );
  }

  // ─── İŞLEMLER ─────────────────────────────────────────────────────────────

  Future<void> _confirmSignOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Çıkış Yap'),
        content: const Text(
          'Hesabınızdan çıkış yapmak istediğinizden emin misiniz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text(
              'Çıkış Yap',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await performFullSignOut(ref);
      if (mounted) {
        context.go('/cloud-auth');
      }
    }
  }

}
