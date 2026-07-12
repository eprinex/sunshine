import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/services/support_ticket_service.dart';

/// Pasif takımda erişim engeli + admine destek mesajı.
Future<void> showInactiveTeamDialog(
  BuildContext context, {
  required Team team,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _InactiveTeamDialog(team: team),
  );
}

class _InactiveTeamDialog extends StatefulWidget {
  final Team team;
  const _InactiveTeamDialog({required this.team});

  @override
  State<_InactiveTeamDialog> createState() => _InactiveTeamDialogState();
}

class _InactiveTeamDialogState extends State<_InactiveTeamDialog> {
  final _controller = TextEditingController();
  bool _sending = false;
  String? _error;
  bool _showForm = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await SupportTicketService.instance.submitTicket(
        message: _controller.text,
        teamId: widget.team.id,
        teamName: widget.team.name,
        subject: 'Pasif takım desteği — ${widget.team.name}',
      );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Destek talebiniz iletildi. Teşekkürler.'),
        ),
      );
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Takım erişimi kısıtlı'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '"${widget.team.name}" şu an pasif. İçeriğe erişim kapalı.',
            ),
            if (widget.team.maintenanceNote != null &&
                widget.team.maintenanceNote!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                widget.team.maintenanceNote!,
                style: TextStyle(color: Colors.orange.shade800),
              ),
            ],
            const SizedBox(height: 12),
            if (!_showForm)
              const Text(
                'Yardım için desteğe yazabilirsiniz. Mesajınız ekibimize iletilir.',
              ),
            if (_showForm) ...[
              TextField(
                controller: _controller,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: 'Sorununuzu yazın...',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.pop(context),
          child: const Text('Kapat'),
        ),
        if (!_showForm)
          FilledButton(
            onPressed: () => setState(() => _showForm = true),
            child: const Text('Desteğe yazın'),
          )
        else
          FilledButton(
            onPressed: _sending ? null : _send,
            child: _sending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Gönder'),
          ),
      ],
    );
  }
}
