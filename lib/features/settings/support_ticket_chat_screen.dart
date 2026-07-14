import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/team_collab/services/support_ticket_service.dart';

class SupportTicketChatScreen extends StatefulWidget {
  final String ticketId;

  const SupportTicketChatScreen({super.key, required this.ticketId});

  @override
  State<SupportTicketChatScreen> createState() =>
      _SupportTicketChatScreenState();
}

class _SupportTicketChatScreenState extends State<SupportTicketChatScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  bool _sending = false;

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send(SupportTicket ticket) async {
    if (_sending || !ticket.canReply) return;
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await SupportTicketService.instance.sendUserMessage(ticket.id, text);
      _textController.clear();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return StreamBuilder<SupportTicket?>(
      stream: SupportTicketService.instance.watchTicket(widget.ticketId),
      builder: (context, ticketSnap) {
        final ticket = ticketSnap.data;
        if (ticketSnap.connectionState == ConnectionState.waiting &&
            ticket == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (ticket == null || (uid != null && ticket.uid != uid)) {
          return Scaffold(
            appBar: AppBar(title: const Text('Destek')),
            body: const Center(child: Text('Talep bulunamadı')),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              ticket.subject,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          body: Column(
            children: [
              if (ticket.isClosed)
                Material(
                  color: Colors.orange.withValues(alpha: 0.15),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.lock_outline, color: Colors.orange.shade700),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Destek talebiniz admin tarafından kapatıldı. '
                            'Bu sohbete yeni mesaj yazamazsınız.',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Material(
                  color: theme.colorScheme.primary.withValues(alpha: 0.08),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.support_agent_rounded,
                          size: 18,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Durum: ${ticket.statusLabel}',
                          style: TextStyle(
                            fontSize: 13,
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: StreamBuilder<List<SupportTicketMessage>>(
                  stream: SupportTicketService.instance
                      .watchMessages(widget.ticketId),
                  builder: (context, msgSnap) {
                    final messages = msgSnap.data ?? const [];
                    if (messages.isEmpty) {
                      return const Center(
                        child: Text('Henüz mesaj yok'),
                      );
                    }
                    return ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final m = messages[index];
                        final isMe = m.senderId == uid && !m.isSupport;
                        return Align(
                          alignment: isMe
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            constraints: BoxConstraints(
                              maxWidth:
                                  MediaQuery.of(context).size.width * 0.78,
                            ),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isMe
                                  ? theme.colorScheme.primary
                                      .withValues(alpha: 0.15)
                                  : theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.isSupport
                                      ? 'Destek'
                                      : (m.senderName ?? 'Siz'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: m.isSupport
                                        ? Colors.teal
                                        : theme.colorScheme.primary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(m.text),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          enabled: ticket.canReply && !_sending,
                          decoration: InputDecoration(
                            hintText: ticket.isClosed
                                ? 'Talep kapalı'
                                : 'Destek ekibine yazın…',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                            filled: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                          ),
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(ticket),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: ticket.canReply && !_sending
                            ? () => _send(ticket)
                            : null,
                        icon: _sending
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
