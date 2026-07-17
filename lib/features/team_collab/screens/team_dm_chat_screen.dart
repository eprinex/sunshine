import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/direct_chat_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_folder_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/chat_message.dart';
import 'package:sunshine_life_hub/features/team_collab/models/dm_conversation.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_folder_item.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_draw_screen.dart';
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
  final _textFocus = FocusNode();
  final List<ChatFileTag> _pendingFileTags = [];
  String? _fileTagQuery;
  int? _fileTagStart;

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onTextChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(directChatControllerProvider.notifier).watchConversation(
            widget.teamId,
            widget.conversation.id,
          );
      // # dosya seçici için klasör listesini hazır tut (konumu bozmadan).
      ref
          .read(teamFolderControllerProvider.notifier)
          .ensureWatching(widget.teamId);
    });
    ChatNotificationListener.instance.setActiveChat(
      teamId: widget.teamId,
      conversationId: widget.conversation.id,
    );
  }

  @override
  void dispose() {
    ChatNotificationListener.instance.setActiveChat();
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _textFocus.dispose();
    super.dispose();
  }

  void _keepKeyboard() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_textFocus.hasFocus) {
        _textFocus.requestFocus();
      }
    });
  }

  void _onTextChanged() {
    final text = _textController.text;
    final cursor = _textController.selection.baseOffset;
    if (cursor < 0 || cursor > text.length) {
      if (_fileTagQuery != null) setState(() => _fileTagQuery = null);
      return;
    }
    final before = text.substring(0, cursor);
    final fileMatch = RegExp(r'(^|[\s])#([^\s#]*)$').firstMatch(before);
    if (fileMatch != null) {
      setState(() {
        _fileTagStart = fileMatch.start + fileMatch.group(1)!.length;
        _fileTagQuery = fileMatch.group(2) ?? '';
      });
      _keepKeyboard();
    } else if (_fileTagQuery != null) {
      setState(() {
        _fileTagQuery = null;
        _fileTagStart = null;
      });
    }
  }

  List<TeamFolderItem> _fileTagOptions(List<TeamFolderItem> items) {
    final q = (_fileTagQuery ?? '').toLowerCase();
    final list = items.where((i) => i.name.isNotEmpty).toList()
      ..sort((a, b) {
        if (a.isFolder && !b.isFolder) return -1;
        if (!a.isFolder && b.isFolder) return 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    if (q.isEmpty) return list;
    return list.where((i) => i.name.toLowerCase().contains(q)).toList();
  }

  void _insertFileTag(TeamFolderItem item) {
    final text = _textController.text;
    final cursor = _textController.selection.baseOffset;
    final start = _fileTagStart ?? cursor;
    final before = text.substring(0, start);
    final after = text.substring(cursor);
    final insert = '#${item.name} ';
    final newText = '$before$insert$after';
    _textController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: before.length + insert.length),
    );
    _pendingFileTags.removeWhere((t) => t.itemId == item.id);
    _pendingFileTags.add(
      ChatFileTag(
        itemId: item.id,
        projectId: item.projectId,
        name: item.name,
        type: item.type.name,
        imagePath: item.imagePath,
      ),
    );
    setState(() {
      _fileTagQuery = null;
      _fileTagStart = null;
    });
    _keepKeyboard();
  }

  Widget _buildFileTagPanel(ThemeData theme, List<TeamFolderItem> options) {
    return Material(
      elevation: 6,
      color: theme.colorScheme.surface,
      child: ExcludeFocus(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 200),
          child: ListView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
            itemCount: options.length.clamp(0, 8),
            itemBuilder: (context, index) {
              final item = options[index];
              return ListTile(
                dense: true,
                leading: Icon(_fileTagIcon(item), size: 20),
                title: Text('#${item.name}'),
                subtitle: Text(_fileTagSubtitle(item)),
                onTap: () => _insertFileTag(item),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(directChatControllerProvider);
    final theme = Theme.of(context);
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    final otherName = widget.conversation.otherDisplayName(currentUid ?? '');
    final otherUsername = widget.conversation.otherUsername(currentUid ?? '');
    final folderItems = ref.watch(teamFolderControllerProvider).allItems;
    final fileTagOptions = _fileTagQuery != null
        ? _fileTagOptions(folderItems)
        : const <TeamFolderItem>[];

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
            child: Stack(
              children: [
                state.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : state.messages.isEmpty
                        ? const Center(child: Text('Henüz mesaj yok'))
                        : ListView.builder(
                            reverse: true,
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.manual,
                            padding: const EdgeInsets.all(16),
                            itemCount: state.messages.length,
                            itemBuilder: (context, index) {
                              final msg = state.messages[index];
                              return ChatMessageBubble(
                                message: msg,
                                isMe: msg.senderId == currentUid,
                                onTapFileTag: _openFileTag,
                              );
                            },
                          ),
                if (fileTagOptions.isNotEmpty)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: _buildFileTagPanel(theme, fileTagOptions),
                  ),
              ],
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
                      focusNode: _textFocus,
                      decoration: InputDecoration(
                        hintText: 'Mesaj yazın... #dosya',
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

  IconData _fileTagIcon(TeamFolderItem item) {
    if (item.isFolder) return Icons.folder_rounded;
    if (item.isCanvas || item.isCanvas3d) return Icons.draw_rounded;
    if (item.isPdf) return Icons.picture_as_pdf_rounded;
    return Icons.image_rounded;
  }

  String _fileTagSubtitle(TeamFolderItem item) {
    if (item.isFolder) return 'Klasör';
    if (item.isCanvas) return '2D kanvas';
    if (item.isCanvas3d) return '3D kanvas';
    if (item.isPdf) return 'PDF projesi';
    return 'Resim projesi';
  }

  void _openFileTag(ChatFileTag tag) {
    final folderCtrl = ref.read(teamFolderControllerProvider.notifier);
    if (tag.isFolder) {
      folderCtrl.revealFolder(tag.itemId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('“${tag.name}” klasörü Dosyalar sekmesinde açıldı')),
      );
      return;
    }
    if (tag.projectId != null) {
      final teamState = ref.read(teamControllerProvider);
      final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
      final role = teamState.activeTeam?.getRole(uid) ?? TeamRole.member;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TeamDrawScreen(
            teamId: widget.teamId,
            projectId: tag.projectId!,
            projectName: tag.name,
            imagePath: tag.imagePath,
            role: role,
          ),
        ),
      );
    } else {
      folderCtrl.revealItemLocation(tag.itemId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('“${tag.name}” Dosyalar sekmesinde açıldı')),
      );
    }
  }

  Future<void> _send() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    final lower = text.toLowerCase();
    final fileTags = _pendingFileTags
        .where((t) => lower.contains('#${t.name.toLowerCase()}'))
        .toList();
    _textController.clear();
    _pendingFileTags.clear();
    setState(() {
      _fileTagQuery = null;
      _fileTagStart = null;
    });
    try {
      await ref
          .read(directChatControllerProvider.notifier)
          .sendText(text, fileTags: fileTags);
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
