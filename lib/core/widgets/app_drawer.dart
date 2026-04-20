import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/core/theme/app_theme.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Drawer(
      backgroundColor: isDark ? const Color(0xFF121212) : Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Column(
                children: [
                  // Logo
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: AppTheme.sunPrimary,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      Icons.wb_sunny_rounded,
                      size: 42,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'SUNSHINE',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : Colors.grey[900],
                      letterSpacing: 3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'LIFE HUB',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: isDark ? Colors.grey[500] : Colors.grey[600],
                      letterSpacing: 2,
                    ),
                  ),
                ],
              ),
            ),

            // Divider
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Divider(
                color: isDark ? Colors.grey[800] : Colors.grey[200],
                thickness: 1,
              ),
            ),

            const SizedBox(height: 16),

            // Navigation Items
            _DrawerMenuItem(
              icon: Icons.home_rounded,
              title: 'Ana Sayfa',
              color: const Color(0xFF6366F1),
              isDark: isDark,
              onTap: () {
                Navigator.pop(context);
                context.go('/');
              },
            ),

            _DrawerMenuItem(
              icon: Icons.task_alt_rounded,
              title: 'Görevler',
              color: const Color(0xFF10B981),
              isDark: isDark,
              onTap: () {
                Navigator.pop(context);
                context.push('/work');
              },
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'DİĞER',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.grey[600] : Colors.grey[400],
                    letterSpacing: 2,
                  ),
                ),
              ),
            ),

            _DrawerMenuItem(
              icon: Icons.sports_esports_rounded,
              title: 'Oyunlar',
              color: const Color(0xFFF59E0B),
              isDark: isDark,
              onTap: () {
                Navigator.pop(context);
                context.push('/games');
              },
            ),

            _DrawerMenuItem(
              icon: Icons.group_rounded,
              title: 'Sosyal',
              color: const Color(0xFF3B82F6),
              isDark: isDark,
              onTap: () {
                Navigator.pop(context);
                context.push('/social');
              },
            ),

            _DrawerMenuItem(
              icon: Icons.radio_rounded,
              title: 'Radyo',
              color: const Color(0xFFEC4899),
              isDark: isDark,
              onTap: () {
                Navigator.pop(context);
                context.push('/radio');
              },
            ),

            const Spacer(),

            // Bottom divider
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Divider(
                color: isDark ? Colors.grey[800] : Colors.grey[200],
                thickness: 1,
              ),
            ),

            _DrawerMenuItem(
              icon: Icons.settings_rounded,
              title: 'Ayarlar',
              color: const Color(0xFF8B5CF6),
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
              // Icon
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
              // Title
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
