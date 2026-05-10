import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/message_model.dart';
import 'package:url_launcher/url_launcher.dart';

class ChatMessageBubble extends StatelessWidget {
  final MessageModel message;
  final bool isMe;
  final bool showAvatar;
  final String? userName;

  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.isMe,
    this.showAvatar = true,
    this.userName,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEdited = message.isEdited;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
      child: Row(
        mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe && showAvatar) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Text(
                userName?.isNotEmpty == true ? userName![0].toUpperCase() : '?',
                style: TextStyle(
                  color: theme.colorScheme.onPrimaryContainer,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ] else if (!isMe && !showAvatar) ...[
            const SizedBox(width: 40),
          ],
          
          Flexible(
            child: Column(
              crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (!isMe && showAvatar && userName != null) ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 2),
                    child: Text(
                      userName!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: isMe 
                        ? theme.colorScheme.primary 
                        : theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(isMe || !showAvatar ? 16 : 4),
                      bottomRight: Radius.circular(!isMe ? 16 : 4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Text Content
                      if (message.content.isNotEmpty)
                        Text(
                          message.content,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: isMe 
                                ? theme.colorScheme.onPrimary 
                                : theme.colorScheme.onSurface,
                          ),
                        ),
                      
                      // Attachments
                      if (message.fileUrls.isNotEmpty)
                        _buildAttachments(context, isMe),
                      
                      const SizedBox(height: 4),
                      
                      // Timestamp & Status
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isEdited)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Text(
                                '(düzenlendi)',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: isMe 
                                      ? theme.colorScheme.onPrimary.withValues(alpha: 0.7) 
                                      : theme.colorScheme.onSurfaceVariant,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          Text(
                            DateFormat('HH:mm').format(message.createdAt),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: isMe 
                                  ? theme.colorScheme.onPrimary.withValues(alpha: 0.7) 
                                  : theme.colorScheme.onSurfaceVariant,
                              fontSize: 10,
                            ),
                          ),
                          if (isMe) ...[
                            const SizedBox(width: 4),
                            Icon(
                              message.readBy.length > 1 ? Icons.done_all : Icons.check,
                              size: 14,
                              color: theme.colorScheme.onPrimary.withValues(alpha: 0.7),
                            ),
                          ]
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          if (isMe && showAvatar) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 16,
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Text(
                'Ben',
                style: TextStyle(
                  color: theme.colorScheme.onPrimaryContainer,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ] else if (isMe && !showAvatar) ...[
            const SizedBox(width: 40),
          ],
        ],
      ),
    );
  }

  Widget _buildAttachments(BuildContext context, bool isMe) {
    return Padding(
      padding: const EdgeInsets.only(top: 8.0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: message.fileUrls.map((url) {
          final isImage = url.contains('.jpg') || url.contains('.png') || url.contains('.jpeg') || url.contains('images%2F');
          
          return InkWell(
            onTap: () async {
              final uri = Uri.parse(url);
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri);
              }
            },
            child: Container(
              width: isImage ? 150 : null,
              height: isImage ? 150 : null,
              padding: isImage ? null : const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isMe ? Colors.white.withValues(alpha: 0.2) : Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(8),
              ),
              child: isImage
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        url,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          url.contains('.pdf') ? Icons.picture_as_pdf : Icons.insert_drive_file,
                          color: isMe ? Colors.white : Colors.black54,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Dosya Eki',
                          style: TextStyle(color: isMe ? Colors.white : Colors.black87),
                        ),
                      ],
                    ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
