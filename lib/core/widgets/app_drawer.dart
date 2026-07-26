import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/core/theme/accent_controller.dart';
import 'package:sunshine_life_hub/features/auth/providers/auth_provider.dart';

class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = ref.watch(accentControllerProvider);
    final authState = ref.watch(authProvider);
    final user = authState.user;

    return Drawer(
      backgroundColor: isDark ? const Color(0xFF121212) : Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            GestureDetector(
              onTap: () {
                Navigator.pop(context);
                context.push('/settings');
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                child: Row(
                  children: [
                    user?.photoUrl != null
                        ? CircleAvatar(
                            radius: 32,
                            backgroundImage: NetworkImage(user!.photoUrl!),
                            backgroundColor: accent,
                          )
                        : CircleAvatar(
                            radius: 32,
                            backgroundColor: accent,
                            child: Text(
                              user?.displayName.isNotEmpty == true
                                  ? user!.displayName[0].toUpperCase()
                                  : 'S',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 24,
                              ),
                            ),
                          ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.displayName.isNotEmpty == true
                                ? user!.displayName
                                : 'Sunshine Hub',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : Colors.grey[900],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Ayarlar ve profil',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? Colors.grey[500] : Colors.grey[600],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.settings_rounded,
                      color: isDark ? Colors.grey[600] : Colors.grey[400],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Divider(
                color: isDark ? Colors.grey[800] : Colors.grey[200],
                thickness: 1,
              ),
            ),
            const SizedBox(height: 12),
            _DrawerMenuItem(
              icon: Icons.home_rounded,
              title: 'Ana Sayfa',
              color: accent,
              isDark: isDark,
              onTap: () {
                Navigator.pop(context);
                context.go('/');
              },
            ),
            _DrawerMenuItem(
              icon: Icons.restaurant_menu_rounded,
              title: 'Yemek Listesi',
              color: accent,
              isDark: isDark,
              onTap: () {
                Navigator.pop(context);
                context.push('/meal-menu');
              },
            ),
            _DrawerMenuItem(
              icon: Icons.straighten_rounded,
              title: 'Ölçüm & Notlar',
              color: accent,
              isDark: isDark,
              onTap: () {
                Navigator.pop(context);
                context.push('/annotate');
              },
            ),
            _DrawerMenuItem(
              icon: Icons.groups_rounded,
              title: 'Takım',
              color: accent,
              isDark: isDark,
              onTap: () {
                Navigator.pop(context);
                context.push('/team-collaboration');
              },
            ),
            _DrawerMenuItem(
              icon: Icons.note_alt_rounded,
              title: 'Notlarım',
              color: accent,
              isDark: isDark,
              onTap: () {
                Navigator.pop(context);
                context.push('/work');
              },
            ),
            _DrawerMenuItem(
              icon: Icons.sports_esports_rounded,
              title: 'Oyunlar',
              color: accent,
              isDark: isDark,
              onTap: () {
                Navigator.pop(context);
                context.push('/games');
              },
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Divider(
                color: isDark ? Colors.grey[800] : Colors.grey[200],
                thickness: 1,
              ),
            ),
            _DrawerMenuItem(
              icon: Icons.support_agent_rounded,
              title: 'Destek',
              color: accent,
              isDark: isDark,
              onTap: () {
                Navigator.pop(context);
                context.push('/support');
              },
            ),
            _DrawerMenuItem(
              icon: Icons.settings_rounded,
              title: 'Ayarlar',
              color: accent,
              isDark: isDark,
              onTap: () {
                Navigator.pop(context);
                context.push('/settings');
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _DrawerMenuItem extends StatefulWidget {
  final IconData icon;
  final String title;
  final Color color;
  final bool isDark;
  final VoidCallback onTap;

  const _DrawerMenuItem({
    required this.icon,
    required this.title,
    required this.color,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_DrawerMenuItem> createState() => _DrawerMenuItemState();
}

class _DrawerMenuItemState extends State<_DrawerMenuItem> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) {
          setState(() => _isPressed = false);
          widget.onTap();
        },
        onTapCancel: () => setState(() => _isPressed = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: _isPressed
                ? (widget.isDark ? Colors.grey[850] : Colors.grey[100])
                : Colors.transparent,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(widget.icon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  widget.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: widget.isDark ? Colors.white : Colors.grey[800],
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: widget.isDark ? Colors.grey[600] : Colors.grey[400],
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
