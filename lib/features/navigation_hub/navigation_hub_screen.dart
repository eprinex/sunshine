import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/core/theme/app_theme.dart';
import 'package:sunshine_life_hub/core/widgets/app_drawer.dart';
import 'package:sunshine_life_hub/features/annotate/services/project_share_service.dart';
import 'package:sunshine_life_hub/features/auth/providers/auth_provider.dart';
import 'package:sunshine_life_hub/features/cloud/widgets/sync_status_widget.dart';
import 'package:sunshine_life_hub/services/notifications/notification_inbox.dart';
import 'package:sunshine_life_hub/features/auth/widgets/username_setup_gate.dart';
import 'package:sunshine_life_hub/widgets/app_update_dialog.dart';

class NavigationHubScreen extends ConsumerStatefulWidget {
  const NavigationHubScreen({super.key});

  @override
  ConsumerState<NavigationHubScreen> createState() => _NavigationHubScreenState();
}

class _NavigationHubScreenState extends ConsumerState<NavigationHubScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _animController;
  late List<Animation<double>> _cardAnimations;

  final List<_HubMenuItem> _menuItems = [
    _HubMenuItem(
      title: 'Ölçüm & Notlar',
      subtitle: 'Projeler ve ölçümler',
      icon: Icons.straighten_rounded,
      route: '/annotate',
      color: Color(0xFF6366F1),
    ),
    _HubMenuItem(
      title: 'Team',
      subtitle: 'Takım çalışması ve sohbet',
      icon: Icons.groups_rounded,
      route: '/team-collaboration',
      color: Color(0xFF06B6D4),
    ),
    _HubMenuItem(
      title: 'Görevler',
      subtitle: 'Yapılacaklar listesi',
      icon: Icons.task_alt_rounded,
      route: '/work',
      color: Color(0xFF10B981),
    ),
    _HubMenuItem(
      title: 'Akıl Oyunları',
      subtitle: 'Günlük beyin egzersizi',
      icon: Icons.psychology_rounded,
      route: '/games',
      color: Color(0xFFF59E0B),
    ),

    _HubMenuItem(
      title: 'Ayarlar',
      subtitle: 'Uygulama tercihleri',
      icon: Icons.settings_rounded,
      route: '/settings',
      color: Color(0xFF8B5CF6),
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _cardAnimations = List.generate(_menuItems.length, (index) {
      final startInterval = index * 0.08;
      final endInterval = startInterval + 0.4;
      return Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
          parent: _animController,
          curve: Interval(
            startInterval.clamp(0.0, 1.0),
            endInterval.clamp(0.0, 1.0),
            curve: Curves.easeOut,
          ),
        ),
      );
    });

    _animController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await NotificationInbox.refreshFromDisk();
      if (!mounted) return;
      // İlk giriş / kullanıcı adı yoksa bir kez sor (Google ve diğer yöntemler)
      await UsernameSetupGate.maybePrompt(context);
      if (!mounted) return;
      AppUpdateChecker.maybePrompt(context);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      NotificationInbox.refreshFromDisk();
      // Uygulama öne gelince güncellemeyi yeniden kontrol et
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        AppUpdateChecker.maybePrompt(context, forceRefresh: true);
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.of(context).size;
    final authState = ref.watch(authProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text('Çıkış'),
            content: const Text(
              'Uygulamadan çıkmak istediğinize emin misiniz?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('İptal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Çık'),
              ),
            ],
          ),
        );
        if (!context.mounted) return;
        if (ok == true) {
          // Use exit(0) from dart:io for reliable forceful exit when SystemNavigator.pop fails
          exit(0);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          elevation: 0,
          backgroundColor: Colors.transparent,
          title: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Profil resmi veya güneş logosu
              GestureDetector(
                onTap: () => context.push('/profile'),
                child: authState.user?.photoUrl != null
                    ? CircleAvatar(
                        radius: 18,
                        backgroundImage: NetworkImage(authState.user!.photoUrl!),
                        backgroundColor: AppTheme.sunPrimary,
                      )
                    : Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppTheme.sunPrimary,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            authState.user?.displayName.isNotEmpty == true
                                ? authState.user!.displayName[0].toUpperCase()
                                : 'S',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  authState.user?.displayName.isNotEmpty == true
                      ? 'Merhaba, ${authState.user!.displayName.split(' ').first}'
                      : 'Sunshine Hub',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: isDark ? Colors.white : Colors.grey[900],
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          centerTitle: true,
          iconTheme: IconThemeData(
            color: isDark ? Colors.white : Colors.grey[800],
          ),
          actions: [
            ValueListenableBuilder<List<AppNotificationItem>>(
              valueListenable: NotificationInbox.items,
              builder: (context, list, _) {
                final unread = list.where((e) => !e.read).length;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.notifications_rounded),
                      tooltip: 'Bildirimler',
                      onPressed: () => context.push('/notifications'),
                    ),
                    if (unread > 0)
                      Positioned(
                        right: 6,
                        top: 6,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              unread > 9 ? '9+' : '$unread',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),

            // Gelen paylaşım bildirimi
            StreamBuilder<int>(
              stream: ProjectShareService.getPendingShareCount(),
              builder: (context, snapshot) {
                final count = snapshot.data ?? 0;
                return Stack(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.inbox_rounded),
                      tooltip: 'Gelen Paylaşımlar',
                      onPressed: () => context.push('/incoming-shares'),
                    ),
                    if (count > 0)
                      Positioned(
                        right: 6,
                        top: 6,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              count > 9 ? '9+' : '$count',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: SyncStatusWidget(compact: true),
            ),
          ],
        ),
        drawer: const AppDrawer(),
        body: Stack(
          children: [
            // ─── GÜNEŞ ARKA PLAN ───────────────────────────────────────
            Positioned(
              left: -100,
              top: size.height * 0.15,
              child: Container(
                width: 350,
                height: 350,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFFDB813).withValues(alpha: 0.4),
                      const Color(0xFFFDB813).withValues(alpha: 0.2),
                      const Color(0xFFFDB813).withValues(alpha: 0.05),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.4, 0.7, 1.0],
                  ),
                ),
              ),
            ),
            // Güneş ışınları efekti
            Positioned(
              left: -80,
              top: size.height * 0.15 + 20,
              child: Container(
                width: 310,
                height: 310,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFFDB813).withValues(alpha: 0.3),
                      const Color(0xFFFDB813).withValues(alpha: 0.1),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.5, 1.0],
                  ),
                ),
              ),
            ),
            // ─── İÇERİK ────────────────────────────────────────────────
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: GridView.builder(
              physics: const BouncingScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: size.width > 600 ? 3 : 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.95,
              ),
              itemCount: _menuItems.length,
              itemBuilder: (context, index) {
                final item = _menuItems[index];
                return AnimatedBuilder(
                  animation: _cardAnimations[index],
                  builder: (context, child) {
                    final value = _cardAnimations[index].value;
                    return Transform.translate(
                      offset: Offset(0, 20 * (1 - value)),
                      child: Opacity(
                        opacity: value,
                        child: _CleanMenuCard(
                          item: item,
                          isDark: isDark,
                          onTap: () => context.push(item.route),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
          ],
        ),
      ),
    );
  }
}

class _HubMenuItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
  final Color color;

  const _HubMenuItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
    required this.color,
  });
}

class _CleanMenuCard extends StatefulWidget {
  final _HubMenuItem item;
  final bool isDark;
  final VoidCallback onTap;

  const _CleanMenuCard({
    required this.item,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_CleanMenuCard> createState() => _CleanMenuCardState();
}

class _CleanMenuCardState extends State<_CleanMenuCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedScale(
        scale: _isPressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 100),
        child: Container(
          decoration: BoxDecoration(
            color: widget.isDark ? const Color(0xFF1E1E1E) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: widget.isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.grey.withValues(alpha: 0.15),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.isDark
                    ? Colors.black.withValues(alpha: 0.3)
                    : Colors.grey.withValues(alpha: 0.1),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icon
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: widget.item.color,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(widget.item.icon, color: Colors.white, size: 24),
                ),
                const Spacer(),
                // Title
                Text(
                  widget.item.title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: widget.isDark ? Colors.white : Colors.grey[900],
                  ),
                ),
                const SizedBox(height: 4),
                // Subtitle
                Text(
                  widget.item.subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: widget.isDark ? Colors.grey[500] : Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
