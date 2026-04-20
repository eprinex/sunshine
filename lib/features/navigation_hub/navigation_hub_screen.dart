import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/core/theme/app_theme.dart';
import 'package:sunshine_life_hub/core/widgets/app_drawer.dart';
import 'package:sunshine_life_hub/features/cloud/widgets/sync_status_widget.dart';

class NavigationHubScreen extends StatefulWidget {
  const NavigationHubScreen({super.key});

  @override
  State<NavigationHubScreen> createState() => _NavigationHubScreenState();
}

class _NavigationHubScreenState extends State<NavigationHubScreen>
    with SingleTickerProviderStateMixin {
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
      title: 'Görevler',
      subtitle: 'Yapılacaklar listesi',
      icon: Icons.task_alt_rounded,
      route: '/work',
      color: Color(0xFF10B981),
    ),
    _HubMenuItem(
      title: 'Radyo',
      subtitle: 'Müzik ve podcast',
      icon: Icons.radio_rounded,
      route: '/radio',
      color: Color(0xFFEC4899),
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
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.of(context).size;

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
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: isDark
            ? const Color(0xFF121212)
            : const Color(0xFFF5F5F5),
        appBar: AppBar(
          elevation: 0,
          backgroundColor: isDark
              ? const Color(0xFF121212)
              : const Color(0xFFF5F5F5),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.sunPrimary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.wb_sunny_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Sunshine Hub',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                  color: isDark ? Colors.white : Colors.grey[900],
                ),
              ),
            ],
          ),
          centerTitle: true,
          iconTheme: IconThemeData(
            color: isDark ? Colors.white : Colors.grey[800],
          ),
          actions: [
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: SyncStatusWidget(compact: true),
            ),
          ],
        ),
        drawer: const AppDrawer(),
        body: SafeArea(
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
