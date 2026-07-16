import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/team_collab/models/chat_message.dart';

class ChatMessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMe;
  final void Function(ChatFileTag tag)? onTapFileTag;

  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.isMe,
    this.onTapFileTag,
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
                fileTags: message.fileTags,
                accent: theme.colorScheme.primary,
                onTapFileTag: onTapFileTag,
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
  final List<ChatFileTag> fileTags;
  final Color accent;
  final void Function(ChatFileTag tag)? onTapFileTag;

  const _MentionText({
    required this.text,
    required this.mentions,
    this.fileTags = const [],
    required this.accent,
    this.onTapFileTag,
  });

  @override
  Widget build(BuildContext context) {
    // Bilinen etiket sözlükleri (küçük harfe göre eşleştirilir).
    final fileTokens = <String, ChatFileTag>{};
    for (final t in fileTags) {
      if (t.name.isNotEmpty) fileTokens['#${t.name}'.toLowerCase()] = t;
    }
    final mentionTokens = <String>{
      for (final m in mentions)
        if (m.display != null && m.display!.isNotEmpty)
          '@${m.display}'.toLowerCase(),
      '@herkes',
      '@kaptanlar',
      '@kıdemliler',
      '@kidemliler',
    };

    // Uzun eşleşmeleri önce dene (çok kelimeli dosya adları için).
    final tokens = <String>[...fileTokens.keys, ...mentionTokens]
      ..sort((a, b) => b.length.compareTo(a.length));

    final spans = <InlineSpan>[];
    final buffer = StringBuffer();
    void flush() {
      if (buffer.isNotEmpty) {
        spans.add(TextSpan(text: buffer.toString()));
        buffer.clear();
      }
    }

    var i = 0;
    while (i < text.length) {
      String? matched;
      for (final tok in tokens) {
        if (tok.isEmpty) continue;
        final end = i + tok.length;
        if (end <= text.length &&
            text.substring(i, end).toLowerCase() == tok) {
          matched = tok;
          break;
        }
      }

      if (matched != null) {
        flush();
        final actual = text.substring(i, i + matched.length);
        final tag = fileTokens[matched];
        if (tag != null) {
          spans.add(
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: GestureDetector(
                onTap: onTapFileTag == null ? null : () => onTapFileTag!(tag),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_iconFor(tag), size: 15, color: accent),
                    const SizedBox(width: 2),
                    Text(
                      actual.substring(1), // baştaki # yerine ikon
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                        decorationColor: accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        } else {
          spans.add(
            TextSpan(
              text: actual,
              style: TextStyle(color: accent, fontWeight: FontWeight.w700),
            ),
          );
        }
        i += matched.length;
      } else {
        buffer.write(text[i]);
        i++;
      }
    }
    flush();

    return Text.rich(TextSpan(children: spans));
  }

  IconData _iconFor(ChatFileTag tag) {
    switch (tag.type) {
      case 'folder':
        return Icons.folder_rounded;
      case 'canvas':
      case 'canvas3d':
        return Icons.draw_rounded;
      case 'pdf':
        return Icons.picture_as_pdf_rounded;
      default:
        return Icons.image_rounded;
    }
  }
}
