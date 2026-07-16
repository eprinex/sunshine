import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/auth/services/user_profile_service.dart';
import 'package:sunshine_life_hub/features/annotate/services/project_share_service.dart';

/// Ana menüye ilk girişte kullanıcı adı yoksa bir kez sorar (kapatılamaz).
class UsernameSetupGate {
  static bool _prompting = false;

  static Future<void> maybePrompt(BuildContext context) async {
    if (_prompting || !context.mounted) return;

    // Uygulama verisi sıfırlandıktan sonra Auth/Firestore biraz gecikebilir.
    String? existing;
    for (var i = 0; i < 4; i++) {
      existing = await UserProfileService.getCurrentUsername();
      if (existing != null && existing.isNotEmpty) return;
      await Future<void>.delayed(Duration(milliseconds: 250 * (i + 1)));
      if (!context.mounted) return;
    }
    if (!context.mounted) return;

    _prompting = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => const _UsernameSetupDialog(),
      );
    } finally {
      _prompting = false;
    }
  }
}

class _UsernameSetupDialog extends StatefulWidget {
  const _UsernameSetupDialog();

  @override
  State<_UsernameSetupDialog> createState() => _UsernameSetupDialogState();
}

class _UsernameSetupDialogState extends State<_UsernameSetupDialog> {
  final _controller = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });

    final err = await UserProfileService.setUsername(_controller.text);
    if (!mounted) return;

    if (err != null) {
      setState(() {
        _saving = false;
        _error = err;
      });
      return;
    }

    await ProjectShareService.registerCurrentUser().catchError((_) => null);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: const Text('Kullanıcı adı seç'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Takım sohbeti ve kişisel mesajlar için bir kullanıcı adı gerekli. '
              'Bunu daha sonra profilinden değiştirebilirsin.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              enabled: !_saving,
              autofocus: true,
              decoration: InputDecoration(
                prefixText: '@',
                hintText: 'ornek_kullanici',
                helperText: '3-20 karakter (harf, rakam, _)',
                errorText: _error,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              autocorrect: false,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _saving ? null : _save(),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Kaydet ve devam et'),
          ),
        ],
      ),
    );
  }
}
