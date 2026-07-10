import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/direct_chat_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/dm_conversation.dart';
import 'package:sunshine_life_hub/features/team_collab/widgets/chat_message_bubble.dart';
import 'package:sunshine_life_hub/services/notifications/chat_notification_listener.dart';

class TeamDmChatScreen extends ConsumerStatefulWidget {
  final String teamId;
  final DmConversation conversation;

  const TeamDmChatScreen({
    super.key,
    required this.teamId,
    required this.conversation,
  });

  @override
  ConsumerState<TeamDmChatScreen> createState() => _TeamDmChatScreenState();
}

class _TeamDmChatScreenState extends ConsumerState<TeamDmChatScreen> {
  final _textController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(directChatControllerProvider.notifier).watchConversation(
            widget.teamId,
            widget.conversation.id,
          );
    });
    ChatNotificationListener.instance.setActiveChat(
      teamId: widget.teamId,
      conversationId: widget.conversation.id,
    );
  }

  @override
  void dispose() {
    ChatNotificationListener.instance.setActiveChat();
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(directChatControllerProvider);
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    final otherName = widget.conversation.otherDisplayName(currentUid ?? '');
    final otherUsername = widget.conversation.otherUsername(currentUid ?? '');

    ref.listen(directChatControllerProvider, (prev, next) {
      if (next.error != null && next.error != prev?.error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.error!),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    });

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(otherName, style: const TextStyle(fontSize: 16)),
            if (otherUsername != null)
              Text(
                '@$otherUsername',
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: state.isLoading
                ? const Center(child: CircularProgressIndicator())
                : state.messages.isEmpty
                    ? const Center(child: Text('Henüz mesaj yok'))
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(16),
                        itemCount: state.messages.length,
                        itemBuilder: (context, index) {
                          final msg = state.messages[index];
                          return ChatMessageBubble(
                            message: msg,
                            isMe: msg.senderId == currentUid,
                          );
                        },
                      ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      decoration: InputDecoration(
                        hintText: 'Mesaj yazın...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  IconButton(
                    icon: state.isSending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                    onPressed: state.isSending ? null : _send,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _send() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    _textController.clear();
    try {
      await ref.read(directChatControllerProvider.notifier).sendText(text);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Mesaj gönderilemedi: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }
}
