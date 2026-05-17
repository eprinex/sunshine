import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_home_screen.dart';

class TeamCreateDialog extends ConsumerStatefulWidget {
  const TeamCreateDialog({super.key});

  @override
  ConsumerState<TeamCreateDialog> createState() => _TeamCreateDialogState();
}

class _TeamCreateDialogState extends ConsumerState<TeamCreateDialog> {
  final _nameController = TextEditingController();
  bool _creating = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Yeni Takım Oluştur'),
      content: TextField(
        controller: _nameController,
        autofocus: true,
        enabled: !_creating,
        decoration: const InputDecoration(
          labelText: 'Takım adı',
          hintText: 'örn. Proje Alpha Ekibi',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _creating ? null : () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        FilledButton(
          onPressed: _creating ? null : _create,
          child: _creating
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Oluştur'),
        ),
      ],
    );
  }

  Future<void> _create() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    setState(() => _creating = true);
    try {
      final team = await ref.read(teamControllerProvider.notifier).createTeam(name);
      if (!mounted) return;
      Navigator.pop(context);
      ref.read(teamControllerProvider.notifier).selectTeam(team);
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => TeamHomeScreen(teamId: team.id)),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _creating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Hata: $e')),
      );
    }
  }
}
