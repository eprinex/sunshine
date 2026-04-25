import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/core/theme/theme_controller.dart';
import 'package:sunshine_life_hub/core/theme/accent_controller.dart';
import 'package:sunshine_life_hub/features/auth/providers/auth_provider.dart';
import 'package:sunshine_life_hub/features/cloud/screens/sync_details_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/services/backup/backup_service.dart';
import 'package:sunshine_life_hub/services/backup/restore_service.dart';
import 'package:sunshine_life_hub/models/backup/backup_enums.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Profile form
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _bioController = TextEditingController();
  final _companyController = TextEditingController();
  final _phoneController = TextEditingController();

  // App preferences
  String _measurementUnit = 'cm';
  int _decimalPrecision = 2;
  bool _autoSave = true;
  bool _showGrid = true;
  bool _hapticFeedback = true;
  bool _keepScreenOn = true;
  bool _analytics = false;
  bool _notificationsEnabled = true;
  String _appLanguage = 'tr';
  String _dateFormat = 'dd/MM/yyyy';

  bool _profileLoading = false;
  bool _profileSaved = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _measurementUnit = prefs.getString('pref_unit') ?? 'cm';
      _decimalPrecision = prefs.getInt('pref_decimal') ?? 2;
      _autoSave = prefs.getBool('pref_autosave') ?? true;
      _showGrid = prefs.getBool('pref_showgrid') ?? true;
      _hapticFeedback = prefs.getBool('pref_haptic') ?? true;
      _keepScreenOn = prefs.getBool('pref_screenon') ?? true;
      _analytics = prefs.getBool('pref_analytics') ?? false;
      _notificationsEnabled = prefs.getBool('pref_notifications') ?? true;
      _appLanguage = prefs.getString('pref_language') ?? 'tr';
      _dateFormat = prefs.getString('pref_dateformat') ?? 'dd/MM/yyyy';
      _nameController.text = prefs.getString('profile_name') ?? '';
      _emailController.text = prefs.getString('profile_email') ?? '';
      _bioController.text = prefs.getString('profile_bio') ?? '';
      _companyController.text = prefs.getString('profile_company') ?? '';
      _phoneController.text = prefs.getString('profile_phone') ?? '';
    });
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pref_unit', _measurementUnit);
    await prefs.setInt('pref_decimal', _decimalPrecision);
    await prefs.setBool('pref_autosave', _autoSave);
    await prefs.setBool('pref_showgrid', _showGrid);
    await prefs.setBool('pref_haptic', _hapticFeedback);
    await prefs.setBool('pref_screenon', _keepScreenOn);
    await prefs.setBool('pref_analytics', _analytics);
    await prefs.setBool('pref_notifications', _notificationsEnabled);
    await prefs.setString('pref_language', _appLanguage);
    await prefs.setString('pref_dateformat', _dateFormat);
    
    // Kullanıcıya geri bildirim göster
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white),
              const SizedBox(width: 12),
              const Text('Ayarlar kaydedildi'),
            ],
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
    
    // Trigger automatic backup after preferences change
    _scheduleBackup();
  }
  
  void _scheduleBackup() {
    // Schedule backup asynchronously without blocking the save operation
    BackupService.getInstance().then((backupService) {
      backupService.scheduleBackup(type: BackupType.delta);
    }).catchError((error) {
      // Silently fail - backup is not critical for preferences operations
      if (error is! UnimplementedError) {
        // Log error in production
      }
    });
  }

  Future<void> _saveProfile() async {
    setState(() => _profileLoading = true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('profile_name', _nameController.text);
    await prefs.setString('profile_email', _emailController.text);
    await prefs.setString('profile_bio', _bioController.text);
    await prefs.setString('profile_company', _companyController.text);
    await prefs.setString('profile_phone', _phoneController.text);
    await Future.delayed(const Duration(milliseconds: 600));
    if (mounted) {
      setState(() {
        _profileLoading = false;
        _profileSaved = true;
      });
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) setState(() => _profileSaved = false);
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _bioController.dispose();
    _companyController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = ref.watch(accentControllerProvider);
    final themeMode = ref.watch(themeControllerProvider);
    final authState = ref.watch(authProvider);

    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverAppBar(
            expandedHeight: 200,
            floating: false,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: _buildProfileHeader(
                accentColor: accentColor,
                isDark: isDark,
                authState: authState,
              ),
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(48),
              child: Container(
                color: isDark ? const Color(0xFF1C1C2E) : Colors.white,
                child: TabBar(
                  controller: _tabController,
                  indicatorColor: accentColor,
                  labelColor: accentColor,
                  unselectedLabelColor: Colors.grey,
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  indicatorWeight: 3,
                  tabs: const [
                    Tab(icon: Icon(Icons.tune, size: 20), text: 'Uygulama'),
                    Tab(icon: Icon(Icons.palette, size: 20), text: 'Görünüm'),
                    Tab(icon: Icon(Icons.person, size: 20), text: 'Profil'),
                    Tab(icon: Icon(Icons.security, size: 20), text: 'Hesap'),
                  ],
                ),
              ),
            ),
          ),
        ],
        body: Container(
          margin: const EdgeInsets.only(top: 8), // TabBar ile içerik arası boşluk
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildAppSettingsTab(accentColor, isDark),
              _buildAppearanceTab(accentColor, isDark, themeMode),
              _buildProfileTab(accentColor, isDark),
              _buildAccountTab(accentColor, isDark, authState),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader({
    required Color accentColor,
    required bool isDark,
    required AuthState authState,
  }) {
    final googleUser = authState.user;
    final displayName = googleUser?.displayName.isNotEmpty == true
        ? googleUser!.displayName
        : (_nameController.text.isNotEmpty
              ? _nameController.text
              : 'Kullanıcı');
    final initials = displayName
        .split(' ')
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0])
        .join('')
        .toUpperCase();

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accentColor.withOpacity(0.9),
            accentColor.withOpacity(0.6),
            isDark ? const Color(0xFF1C1C2E) : const Color(0xFFF8F9FF),
          ],
          stops: const [0.0, 0.5, 1.0],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16), // Üst padding artırıldı
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center, // Dikey hizalama
            children: [
              // Avatar
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: accentColor.withOpacity(0.4),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: googleUser?.photoUrl != null
                      ? Image.network(
                          googleUser!.photoUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              _buildInitialsAvatar(initials, accentColor),
                        )
                      : _buildInitialsAvatar(initials, accentColor),
                ),
              ),
              const SizedBox(width: 16),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min, // Minimum boyut
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                            offset: Offset(0, 1),
                            blurRadius: 4,
                            color: Colors.black38,
                          ),
                        ],
                      ),
                      maxLines: 1, // Tek satır
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (googleUser != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.verified,
                            size: 14,
                            color: Colors.white70,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              googleUser.email,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white70,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ] else if (_emailController.text.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        _emailController.text,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white70,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (_companyController.text.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(
                            Icons.business,
                            size: 12,
                            color: Colors.white60,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              _companyController.text,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.white60,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Online status badge
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: authState.isAuthenticated
                      ? Colors.green.withOpacity(0.2)
                      : Colors.grey.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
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
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: authState.isAuthenticated
                            ? Colors.green
                            : Colors.grey,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      authState.isAuthenticated ? 'Çevrimiçi' : 'Çevrimdışı',
                      style: TextStyle(
                        fontSize: 10,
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
      ),
    );
  }

  Widget _buildInitialsAvatar(String initials, Color color) {
    return Container(
      color: color.withOpacity(0.3),
      alignment: Alignment.center,
      child: Text(
        initials.isEmpty ? '?' : initials,
        style: const TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
    );
  }

  // ─── PROFIL TAB ─────────────────────────────────────────────────────────────

  Widget _buildProfileTab(Color accentColor, bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(Icons.person_outline, 'Kişisel Bilgiler', accentColor),
          const SizedBox(height: 16),
          _proTextField(
            controller: _nameController,
            label: 'Ad Soyad',
            icon: Icons.person,
            accentColor: accentColor,
            isDark: isDark,
          ),
          const SizedBox(height: 12),
          _proTextField(
            controller: _emailController,
            label: 'E-posta',
            icon: Icons.email,
            accentColor: accentColor,
            isDark: isDark,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 12),
          _proTextField(
            controller: _phoneController,
            label: 'Telefon',
            icon: Icons.phone,
            accentColor: accentColor,
            isDark: isDark,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 12),
          _proTextField(
            controller: _companyController,
            label: 'Şirket / Kuruluş',
            icon: Icons.business,
            accentColor: accentColor,
            isDark: isDark,
          ),
          const SizedBox(height: 12),
          _proTextField(
            controller: _bioController,
            label: 'Hakkımda',
            icon: Icons.info_outline,
            accentColor: accentColor,
            isDark: isDark,
            maxLines: 3,
          ),
          const SizedBox(height: 24),
          _sectionHeader(Icons.star_outline, 'İstatistikler', accentColor),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _statCard(
                  'Proje',
                  '12',
                  Icons.folder,
                  accentColor,
                  isDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _statCard(
                  'Ölçüm',
                  '247',
                  Icons.straighten,
                  Colors.green,
                  isDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _statCard(
                  'Kanvas',
                  '8',
                  Icons.grid_view,
                  Colors.purple,
                  isDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 30),
          // Save button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _profileLoading ? null : _saveProfile,
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 4,
                shadowColor: accentColor.withOpacity(0.4),
              ),
              child: _profileLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _profileSaved ? Icons.check_circle : Icons.save,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _profileSaved ? 'Kaydedildi!' : 'Profili Kaydet',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard(
    String label,
    String value,
    IconData icon,
    Color color,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: isDark ? Colors.grey[400] : Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  // ─── UYGULAMA AYARLARI TAB ──────────────────────────────────────────────────

  Widget _buildAppSettingsTab(Color accentColor, bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(Icons.straighten, 'Ölçüm Ayarları', accentColor),
          const SizedBox(height: 12),
          _settingsCard(isDark, [
            _dropdownTile(
              title: 'Varsayılan Birim',
              subtitle: 'Ölçümler için kullanılacak birim',
              icon: Icons.straighten,
              accentColor: accentColor,
              value: _measurementUnit,
              items: {
                'mm': 'Milimetre (mm)',
                'cm': 'Santimetre (cm)',
                'm': 'Metre (m)',
                'in': 'İnç (in)',
                'ft': 'Feet (ft)',
              },
              onChanged: (v) {
                setState(() => _measurementUnit = v!);
                _savePrefs();
              },
            ),
            const Divider(height: 1),
            _sliderTile(
              title: 'Ondalık Hassasiyet',
              subtitle: 'Ölçüm değerlerindeki ondalık basamak sayısı',
              icon: Icons.precision_manufacturing,
              accentColor: accentColor,
              value: _decimalPrecision.toDouble(),
              min: 0,
              max: 4,
              divisions: 4,
              label: '$_decimalPrecision basamak',
              onChanged: (v) {
                setState(() => _decimalPrecision = v.round());
                _savePrefs();
              },
            ),
          ]),
          const SizedBox(height: 20),
          _sectionHeader(Icons.tune, 'Kanvas Ayarları', accentColor),
          const SizedBox(height: 12),
          _settingsCard(isDark, [
            _switchTile(
              title: 'Otomatik Kaydet',
              subtitle: 'Değişiklikler anında kaydedilir',
              icon: Icons.save,
              accentColor: accentColor,
              value: _autoSave,
              onChanged: (v) {
                setState(() => _autoSave = v);
                _savePrefs();
              },
            ),
            const Divider(height: 1),
            _switchTile(
              title: 'Varsayılan Izgarayı Göster',
              subtitle: 'Kanvas açılışında ızgara görünsün',
              icon: Icons.grid_4x4,
              accentColor: accentColor,
              value: _showGrid,
              onChanged: (v) {
                setState(() => _showGrid = v);
                _savePrefs();
              },
            ),
          ]),
          const SizedBox(height: 20),
          _sectionHeader(Icons.phone_android, 'Cihaz Ayarları', accentColor),
          const SizedBox(height: 12),
          _settingsCard(isDark, [
            _switchTile(
              title: 'Dokunuş Geri Bildirimi',
              subtitle: 'Titreşimle dokunuş onayı',
              icon: Icons.vibration,
              accentColor: accentColor,
              value: _hapticFeedback,
              onChanged: (v) {
                setState(() => _hapticFeedback = v);
                _savePrefs();
              },
            ),
            const Divider(height: 1),
            _switchTile(
              title: 'Ekranı Uyutma',
              subtitle: 'Çizim sırasında ekran kapanmasın',
              icon: Icons.screen_lock_portrait,
              accentColor: accentColor,
              value: _keepScreenOn,
              onChanged: (v) {
                setState(() => _keepScreenOn = v);
                _savePrefs();
              },
            ),
            const Divider(height: 1),
            _switchTile(
              title: 'Bildirimler',
              subtitle: 'Uygulama bildirimleri al',
              icon: Icons.notifications_outlined,
              accentColor: accentColor,
              value: _notificationsEnabled,
              onChanged: (v) {
                setState(() => _notificationsEnabled = v);
                _savePrefs();
              },
            ),
          ]),
          const SizedBox(height: 20),
          _sectionHeader(Icons.language, 'Dil & Format', accentColor),
          const SizedBox(height: 12),
          _settingsCard(isDark, [
            _dropdownTile(
              title: 'Uygulama Dili',
              subtitle: 'Arayüz dili',
              icon: Icons.language,
              accentColor: accentColor,
              value: _appLanguage,
              items: {'tr': '🇹🇷 Türkçe', 'en': '🇺🇸 English'},
              onChanged: (v) {
                setState(() => _appLanguage = v!);
                _savePrefs();
              },
            ),
            const Divider(height: 1),
            _dropdownTile(
              title: 'Tarih Formatı',
              subtitle: 'Tarihlerin görüntülenme biçimi',
              icon: Icons.date_range,
              accentColor: accentColor,
              value: _dateFormat,
              items: {
                'dd/MM/yyyy': 'GG/AA/YYYY',
                'MM/dd/yyyy': 'AA/GG/YYYY',
                'yyyy-MM-dd': 'YYYY-AA-GG',
              },
              onChanged: (v) {
                setState(() => _dateFormat = v!);
                _savePrefs();
              },
            ),
          ]),
          const SizedBox(height: 20),
          _sectionHeader(Icons.bar_chart, 'Gizlilik', accentColor),
          const SizedBox(height: 12),
          _settingsCard(isDark, [
            _switchTile(
              title: 'Kullanım Analitiği',
              subtitle: 'Anonim kullanım verisi gönder',
              icon: Icons.analytics_outlined,
              accentColor: accentColor,
              value: _analytics,
              onChanged: (v) {
                setState(() => _analytics = v);
                _savePrefs();
              },
            ),
          ]),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  // ─── GÖRÜNÜM TAB ─────────────────────────────────────────────────────────────

  Widget _buildAppearanceTab(
    Color accentColor,
    bool isDark,
    ThemeMode themeMode,
  ) {
    final accent = ref.watch(accentControllerProvider);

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
      const Color(0xFF795548), // Brown
      const Color(0xFF607D8B), // Blue Grey
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(Icons.dark_mode, 'Tema', accentColor),
          const SizedBox(height: 12),
          Row(
            children: [
              _themeCard(
                icon: Icons.wb_sunny,
                label: 'Açık',
                selected: themeMode == ThemeMode.light,
                accentColor: accentColor,
                isDark: isDark,
                onTap: () => ref
                    .read(themeControllerProvider.notifier)
                    .set(ThemeMode.light),
              ),
              const SizedBox(width: 12),
              _themeCard(
                icon: Icons.dark_mode,
                label: 'Koyu',
                selected: themeMode == ThemeMode.dark,
                accentColor: accentColor,
                isDark: isDark,
                onTap: () => ref
                    .read(themeControllerProvider.notifier)
                    .set(ThemeMode.dark),
              ),
              const SizedBox(width: 12),
              _themeCard(
                icon: Icons.brightness_auto,
                label: 'Sistem',
                selected: themeMode == ThemeMode.system,
                accentColor: accentColor,
                isDark: isDark,
                onTap: () => ref
                    .read(themeControllerProvider.notifier)
                    .set(ThemeMode.system),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _sectionHeader(Icons.palette, 'Vurgu Rengi', accentColor),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1C2340) : const Color(0xFFF8F9FF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent.withOpacity(0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: accentColors.map((color) {
                    final isSelected = (accent.value == color.value);
                    return GestureDetector(
                      onTap: () => ref
                          .read(accentControllerProvider.notifier)
                          .set(color),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: isSelected ? 50 : 44,
                        height: isSelected ? 50 : 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color,
                          border: Border.all(
                            color: isSelected
                                ? Colors.white
                                : Colors.transparent,
                            width: 3,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: color.withOpacity(0.6),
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
                                size: 22,
                              )
                            : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                // Color preview bar
                Container(
                  height: 8,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        accent,
                        accent.withOpacity(0.5),
                        accent.withOpacity(0.2),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Seçili renk: #${accent.value.toRadixString(16).substring(2).toUpperCase()}',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _sectionHeader(Icons.format_size, 'Uygulama Önizleme', accentColor),
          const SizedBox(height: 12),
          // Mini UI preview with selected accent
          Container(
            height: 160,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0D1117) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent.withOpacity(0.3)),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.wb_sunny,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Sunshine Life Hub',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black87,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _miniPreviewItem(accent, isDark, Icons.folder, 'Projeler'),
                    const SizedBox(width: 8),
                    _miniPreviewItem(
                      accent.withOpacity(0.7),
                      isDark,
                      Icons.straighten,
                      'Ölçüm',
                    ),
                    const SizedBox(width: 8),
                    _miniPreviewItem(
                      accent.withOpacity(0.4),
                      isDark,
                      Icons.radio,
                      'Radyo',
                    ),
                  ],
                ),
                const Spacer(),
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: 0.66,
                      child: Container(
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _miniPreviewItem(
    Color color,
    bool isDark,
    IconData icon,
    String label,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _themeCard({
    required IconData icon,
    required String label,
    required bool selected,
    required Color accentColor,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: selected
                ? accentColor.withOpacity(0.15)
                : (isDark ? const Color(0xFF1C2340) : const Color(0xFFF8F9FF)),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? accentColor : Colors.grey.withOpacity(0.2),
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, color: selected ? accentColor : Colors.grey, size: 26),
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

  // ─── HESAP TAB ────────────────────────────────────────────────────────────────

  Widget _buildAccountTab(Color accentColor, bool isDark, AuthState authState) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!authState.isAuthenticated) ...[
            _sectionHeader(Icons.login, 'Google ile Giriş', accentColor),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1C2340)
                    : const Color(0xFFF8F9FF),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: accentColor.withOpacity(0.2)),
              ),
              child: Column(
                children: [
                  Icon(Icons.cloud_off, size: 56, color: Colors.grey[400]),
                  const SizedBox(height: 12),
                  Text(
                    'Hesabınıza giriş yaparak verilerinizi yedekleyin ve farklı cihazlarda erişin.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      icon: Image.network(
                        'https://www.gstatic.com/firebasejs/ui/2.0.0/images/auth/google.svg',
                        width: 20,
                        height: 20,
                        errorBuilder: (_, __, ___) =>
                            const Icon(Icons.g_mobiledata, size: 22),
                      ),
                      label: const Text(
                        'Google ile Bağlan',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      onPressed: authState.isLoading
                          ? null
                          : () => ref.read(authProvider.notifier).signIn(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black87,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 2,
                      ),
                    ),
                  ),
                  if (authState.isLoading) ...[
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      backgroundColor: accentColor.withOpacity(0.2),
                      valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                    ),
                  ],
                  if (authState.error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline,
                            color: Colors.red,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              authState.error!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.red,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ] else ...[
            _sectionHeader(
              Icons.account_circle,
              'Hesap Detayları',
              accentColor,
            ),
            const SizedBox(height: 12),
            _settingsCard(isDark, [
              ListTile(
                leading: CircleAvatar(
                  backgroundImage: authState.user?.photoUrl != null
                      ? NetworkImage(authState.user!.photoUrl!)
                      : null,
                  backgroundColor: accentColor.withOpacity(0.2),
                  child: authState.user?.photoUrl == null
                      ? Icon(Icons.person, color: accentColor)
                      : null,
                ),
                title: Text(
                  authState.user?.displayName ?? 'Google Kullanıcısı',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(authState.user?.email ?? ''),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Bağlı',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.green,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ]),
          ],
          const SizedBox(height: 20),
          _sectionHeader(Icons.backup, 'Yedekleme', accentColor),
          const SizedBox(height: 12),
          _settingsCard(isDark, [
            _actionTile(
              icon: Icons.sync,
              title: 'Senkronizasyon Detayları',
              subtitle: 'Bulut senkronizasyon durumu ve ayarları',
              accentColor: Colors.blue,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SyncDetailsScreen(),
                ),
              ),
            ),
            const Divider(height: 1),
            _actionTile(
              icon: Icons.cloud_upload,
              title: 'Verileri Yedekle',
              subtitle: 'Tüm proje ve ölçümleri buluta yükle',
              accentColor: Colors.blue,
              onTap: () => _backupData(),
            ),
            const Divider(height: 1),
            _actionTile(
              icon: Icons.cloud_download,
              title: 'Verileri Geri Yükle',
              subtitle: 'Buluttan yerel cihaza indir',
              accentColor: Colors.teal,
              onTap: () => _restoreData(),
            ),
            const Divider(height: 1),
            _actionTile(
              icon: Icons.share,
              title: 'Verileri Dışa Aktar',
              subtitle: 'JSON veya PDF olarak kaydet',
              accentColor: Colors.orange,
              onTap: () => _exportData(),
            ),
          ]),
          const SizedBox(height: 20),
          _sectionHeader(Icons.info_outline, 'Uygulama Hakkında', accentColor),
          const SizedBox(height: 12),
          _settingsCard(isDark, [
            _actionTile(
              icon: Icons.bug_report_outlined,
              title: 'Hata Raporu',
              subtitle: 'Son hataları görüntüle ve paylaş',
              accentColor: Colors.deepOrange,
              onTap: () => context.push('/error-report'),
            ),
            _actionTile(
              icon: Icons.star_outline,
              title: 'Uygulamayı Değerlendir',
              subtitle: 'App Store / Play Store\'da puan ver',
              accentColor: accentColor,
              onTap: () => _rateApp(),
            ),
            const Divider(height: 1),
            ListTile(
              leading: Icon(Icons.info, color: accentColor),
              title: const Text(
                'Sürüm',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              subtitle: const Text('1.0.0+1'),
              trailing: Text(
                'Güncel',
                style: TextStyle(
                  fontSize: 12,
                  color: accentColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ]),
          const SizedBox(height: 20),
          if (authState.isAuthenticated) ...[
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.logout, color: Colors.red),
                label: const Text(
                  'Çıkış Yap',
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                onPressed: () => _confirmSignOut(),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.red, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.delete_forever, color: Colors.red),
              label: const Text(
                'Hesabı Sil',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              onPressed: () => _confirmDeleteAccount(),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.red, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  // ─── HELPERS ─────────────────────────────────────────────────────────────────

  Widget _sectionHeader(IconData icon, String title, Color accentColor) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: accentColor.withOpacity(0.15),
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
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }

  Widget _settingsCard(bool isDark, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4), // Kartlar arası boşluk
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C2340) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(children: children),
      ),
    );
  }

  Widget _switchTile({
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
      activeColor: accentColor,
      onChanged: onChanged,
    );
  }

  Widget _dropdownTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required String value,
    required Map<String, String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return ListTile(
      leading: Icon(icon, color: accentColor, size: 22),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: Colors.grey[500]),
      ),
      trailing: DropdownButton<String>(
        value: value,
        underline: const SizedBox(),
        items: items.entries
            .map(
              (e) => DropdownMenuItem(
                value: e.key,
                child: Text(e.value, style: const TextStyle(fontSize: 13)),
              ),
            )
            .toList(),
        onChanged: onChanged,
      ),
    );
  }

  Widget _sliderTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required String label,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 22),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                    ),
                  ],
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: accentColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: accentColor,
              inactiveTrackColor: accentColor.withOpacity(0.3),
              thumbColor: accentColor,
              overlayColor: accentColor.withOpacity(0.2),
              trackHeight: 4,
            ),
            child: Slider(
              value: value,
              min: min,
              max: max,
              divisions: divisions,
              label: label,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color accentColor,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: accentColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: accentColor, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: Colors.grey[500]),
      ),
      trailing: const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
      onTap: onTap,
    );
  }

  Widget _proTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required Color accentColor,
    required bool isDark,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C2340) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withOpacity(0.25), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(
            color: accentColor,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
          prefixIcon: Icon(icon, color: accentColor, size: 20),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
      ),
    );
  }

  void _showComingSoon() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Bu özellik yakında eklenecek! 🚀'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _backupData() async {
    // Loading dialog göster
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('Yedekleniyor...'),
          ],
        ),
      ),
    );

    try {
      final backupService = await BackupService.getInstance();
      final result = await backupService.backupAll(
        onProgress: (_) {},
      );

      if (mounted) Navigator.of(context, rootNavigator: true).pop();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(
                  result.success ? Icons.check_circle : Icons.error,
                  color: Colors.white,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    result.success
                        ? '${result.metadata?.projectCount ?? 0} proje yedeklendi! ✅'
                        : 'Yedekleme hatası: ${result.errorMessage}',
                  ),
                ),
              ],
            ),
            backgroundColor: result.success ? Colors.green : Colors.red,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Yedekleme hatası: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _restoreData() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Verileri Geri Yükle'),
        content: const Text(
          'Buluttaki veriler yerel cihaza indirilecek. Devam etmek istiyor musunuz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Geri Yükle'),
          ),
        ],
      ),
    );
    
    if (confirm != true || !mounted) return;

    // Loading dialog göster
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('Geri yükleniyor...'),
          ],
        ),
      ),
    );

    try {
      final restoreService = RestoreService.getInstance();
      final result = await restoreService.restoreAll(
        onProgress: (_) {},
        clearLocalData: false,
      );

      if (mounted) Navigator.of(context, rootNavigator: true).pop();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(
                  result.success ? Icons.refresh : Icons.error,
                  color: Colors.white,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    result.success
                        ? '${result.projectsRestored} proje geri yüklendi! 🔄'
                        : 'Geri yükleme hatası: ${result.errorMessage}',
                  ),
                ),
              ],
            ),
            backgroundColor: result.success ? Colors.blue : Colors.red,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
        
        // Restore başarılıysa uygulamayı yeniden başlat
        if (result.success && result.projectsRestored > 0) {
          await Future.delayed(const Duration(seconds: 1));
          if (mounted) {
            // Ana sayfaya dön ve yenile
            Navigator.of(context).popUntil((route) => route.isFirst);
          }
        }
      }
    } catch (e) {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Geri yükleme hatası: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _exportData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final allData = <String, dynamic>{};
      
      // Tüm verileri topla
      final keys = prefs.getKeys();
      for (final key in keys) {
        final value = prefs.get(key);
        allData[key] = value;
      }
      
      // Export bilgilerini ekle
      allData['export_timestamp'] = DateTime.now().toIso8601String();
      allData['app_version'] = '1.0.0+1';
      allData['device_info'] = 'Android Device';
      
      // JSON formatında string oluştur
      final jsonString = '''
{
  "sunshine_life_hub_export": {
    "timestamp": "${DateTime.now().toIso8601String()}",
    "version": "1.0.0+1",
    "total_settings": ${keys.length},
    "data": ${allData.toString()}
  }
}''';
      
      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('📄 Dışa Aktarma Tamamlandı'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${keys.length} ayar dışa aktarıldı'),
                const SizedBox(height: 8),
                const Text('Veriler JSON formatında hazırlandı.'),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    jsonString.length > 200 
                        ? '${jsonString.substring(0, 200)}...'
                        : jsonString,
                    style: const TextStyle(
                      fontSize: 10,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Tamam'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Dışa aktarma hatası: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _rateApp() async {
    try {
      // Android için Play Store URL'si
      const playStoreUrl = 'https://play.google.com/store/apps/details?id=com.superapp';
      
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('⭐ Uygulamayı Değerlendir'),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Uygulamayı beğendiniz mi?'),
              SizedBox(height: 8),
              Text(
                'Play Store\'da 5 yıldız vererek bizi destekleyebilirsiniz!',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Belki Sonra'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Play Store açılıyor... 🚀'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              child: const Text('⭐ Değerlendir'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Hata: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _confirmSignOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Çıkış Yap'),
        content: const Text(
          'Google hesabınızdan çıkış yapmak istediğinizden emin misiniz?',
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
      await ref.read(authProvider.notifier).signOut();
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('⚠️ Hesabı Sil'),
        content: const Text(
          'Bu işlem geri alınamaz! Tüm verileriniz silinecek. Devam etmek istiyor musunuz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text(
              'Evet, Sil',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      _showComingSoon();
    }
  }
}
