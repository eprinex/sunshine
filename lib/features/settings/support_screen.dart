import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/features/team_collab/services/support_ticket_service.dart';

/// Genel destek — yeni talep + taleplerim (sohbet).
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _messageController = TextEditingController();
  String _subject = 'Genel destek';
  bool _sending = false;
  String? _error;

  static const _subjects = [
    'Genel destek',
    'Hesap / giriş sorunu',
    'Takım / sohbet',
    'Yedekleme',
    'Öneri',
    'Diğer',
  ];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Lütfen mesajınızı yazın.');
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      final ticketId = await SupportTicketService.instance.submitTicket(
        message: text,
        subject: _subject,
        openMailClient: false,
      );
      if (!mounted) return;
      _messageController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Destek talebiniz açıldı. Sohbetten yazışabilirsiniz.'),
        ),
      );
      context.push('/support/ticket/$ticketId');
    } catch (e) {
      final raw = e.toString();
      setState(() {
        _error = raw.contains('permission-denied')
            ? 'Talep gönderilemedi. Lütfen internet bağlantınızı kontrol edip tekrar deneyin.'
            : 'Talep gönderilemedi. Lütfen tekrar deneyin.';
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Destek',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Yeni talep'),
            Tab(text: 'Taleplerim'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _buildNewTicket(isDark),
          _buildMyTickets(),
        ],
      ),
    );
  }

  Widget _buildNewTicket(bool isDark) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.support_agent_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Talep açtığınızda destek sohbeti oluşur. '
                    'Admin yanıtlayabilir; talep kapatılınca yazamazsınız.',
                    style: TextStyle(height: 1.35),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          DropdownButtonFormField<String>(
            value: _subject,
            decoration: const InputDecoration(
              labelText: 'Konu',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final s in _subjects)
                DropdownMenuItem(value: s, child: Text(s)),
            ],
            onChanged: _sending
                ? null
                : (v) => setState(() => _subject = v ?? _subject),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _messageController,
            maxLines: 6,
            enabled: !_sending,
            decoration: const InputDecoration(
              labelText: 'Mesajınız',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _sending ? null : _submit,
            child: _sending
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Talep aç ve sohbete git'),
          ),
        ],
      ),
    );
  }

  Widget _buildMyTickets() {
    return StreamBuilder<List<SupportTicket>>(
      stream: SupportTicketService.instance.watchMyTickets(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting &&
            !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final tickets = snap.data ?? const [];
        if (tickets.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Henüz destek talebiniz yok.\nYeni talep sekmesinden oluşturabilirsiniz.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: tickets.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final t = tickets[index];
            final closed = t.isClosed;
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: closed
                      ? Colors.orange.withValues(alpha: 0.2)
                      : Colors.teal.withValues(alpha: 0.2),
                  child: Icon(
                    closed ? Icons.lock_outline : Icons.chat_bubble_outline,
                    color: closed ? Colors.orange : Colors.teal,
                  ),
                ),
                title: Text(
                  t.subject,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  closed
                      ? 'Kapalı — admin tarafından kapatıldı'
                      : '${t.statusLabel} · ${t.message}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/support/ticket/${t.id}'),
              ),
            );
          },
        );
      },
    );
  }
}
