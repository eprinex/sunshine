import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';

class RoleBadge extends StatelessWidget {
  final TeamRole role;
  const RoleBadge({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    String label;
    IconData icon;

    switch (role) {
      case TeamRole.captain:
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFD97706);
        label = 'Kaptan';
        icon = Icons.star_rounded;
        break;
      case TeamRole.senior:
        bg = const Color(0xFFDBEAFE);
        fg = const Color(0xFF2563EB);
        label = 'Kıdemli';
        icon = Icons.shield_rounded;
        break;
      case TeamRole.member:
        bg = const Color(0xFFF3F4F6);
        fg = const Color(0xFF6B7280);
        label = 'Üye';
        icon = Icons.person_rounded;
        break;
      case TeamRole.support:
        bg = const Color(0xFFCCFBF1);
        fg = const Color(0xFF0F766E);
        label = 'Destek';
        icon = Icons.support_agent_rounded;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: fg),
          ),
        ],
      ),
    );
  }
}
