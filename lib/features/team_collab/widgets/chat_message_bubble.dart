import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/team_collab/models/chat_message.dart';

class ChatMessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMe;

  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.isMe,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: isMe
              ? theme.colorScheme.primary.withAlpha(30)
              : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: isMe ? const Radius.circular(16) : Radius.zero,
            bottomRight: isMe ? Radius.zero : const Radius.circular(16),
          ),
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isMe)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      message.senderName,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: message.isAdminSupport
                            ? Colors.teal
                            : theme.colorScheme.primary,
                      ),
                    ),
                    if (message.isAdminSupport) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.teal.withAlpha(40),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Destek',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.teal,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            if (message.type == ChatMessageType.image &&
                message.imageUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  message.imageUrl!,
                  width: 200,
                  fit: BoxFit.cover,
                ),
              ),
            if (message.text != null && message.text!.isNotEmpty)
              _MentionText(
                text: message.text!,
                mentions: message.mentions,
                accent: theme.colorScheme.primary,
              ),
            const SizedBox(height: 4),
            Text(
              _formatTime(message.createdAt),
              style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

class _MentionText extends StatelessWidget {
  final String text;
  final List<ChatMention> mentions;
  final Color accent;

  const _MentionText({
    required this.text,
    required this.mentions,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final labels = <String>{
      for (final m in mentions)
        if (m.display != null && m.display!.isNotEmpty) '@${m.display}',
      '@herkes',
      '@kaptanlar',
      '@kıdemliler',
      '@kidemliler',
    };

    final pattern = RegExp(
      r'@(herkes|kaptanlar|kıdemliler|kidemliler|[^\s@]+)',
      caseSensitive: false,
      unicode: true,
    );

    final spans = <InlineSpan>[];
    var start = 0;
    for (final match in pattern.allMatches(text)) {
      if (match.start > start) {
        spans.add(TextSpan(text: text.substring(start, match.start)));
      }
      final token = match.group(0)!;
      final lower = token.toLowerCase();
      final isKnown = labels.any((l) => l.toLowerCase() == lower) ||
          lower == '@herkes' ||
          lower == '@kaptanlar' ||
          lower == '@kıdemliler' ||
          lower == '@kidemliler' ||
          mentions.any((m) =>
              m.display != null &&
              '@${m.display}'.toLowerCase() == lower);
      spans.add(
        TextSpan(
          text: token,
          style: TextStyle(
            color: isKnown ? accent : null,
            fontWeight: isKnown ? FontWeight.w700 : FontWeight.normal,
          ),
        ),
      );
      start = match.end;
    }
    if (start < text.length) {
      spans.add(TextSpan(text: text.substring(start)));
    }

    return Text.rich(TextSpan(children: spans));
  }
}
