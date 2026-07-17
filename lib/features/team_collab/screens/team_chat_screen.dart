import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_chat_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_folder_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/chat_message.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_folder_item.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/screens/team_draw_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/widgets/chat_message_bubble.dart';

class TeamChatScreen extends ConsumerStatefulWidget {
  final String teamId;

  /// Klasör etiketine dokununca Dosyalar sekmesine geçmek için.
  final VoidCallback? onOpenFolderTab;

  const TeamChatScreen({
    super.key,
    required this.teamId,
    this.onOpenFolderTab,
  });

  @override
  ConsumerState<TeamChatScreen> createState() => _TeamChatScreenState();
}

class _TeamChatScreenState extends ConsumerState<TeamChatScreen> {
  final _textController = TextEditingController();
  final _textFocus = FocusNode();
  final _scrollController = ScrollController();
  final _picker = ImagePicker();
  final List<ChatMention> _pendingMentions = [];
  final List<ChatFileTag> _pendingFileTags = [];
  String? _mentionQuery;
  int? _mentionStart;
  String? _fileTagQuery;
  int? _fileTagStart;

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _textFocus.dispose();
    _scrollController.dispose();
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
      if (_mentionQuery != null || _fileTagQuery != null) {
        setState(() {
          _mentionQuery = null;
          _fileTagQuery = null;
        });
      }
      return;
    }
    final before = text.substring(0, cursor);
    final mentionMatch = RegExp(r'(^|[\s])@([^\s@]*)$').firstMatch(before);
    final fileMatch = RegExp(r'(^|[\s])#([^\s#]*)$').firstMatch(before);

    if (mentionMatch != null) {
      setState(() {
        _mentionStart = mentionMatch.start + mentionMatch.group(1)!.length;
        _mentionQuery = mentionMatch.group(2) ?? '';
        _fileTagQuery = null;
        _fileTagStart = null;
      });
      _keepKeyboard();
    } else if (fileMatch != null) {
      setState(() {
        _fileTagStart = fileMatch.start + fileMatch.group(1)!.length;
        _fileTagQuery = fileMatch.group(2) ?? '';
        _mentionQuery = null;
        _mentionStart = null;
      });
      _keepKeyboard();
    } else if (_mentionQuery != null || _fileTagQuery != null) {
      setState(() {
        _mentionQuery = null;
        _mentionStart = null;
        _fileTagQuery = null;
        _fileTagStart = null;
      });
    }
  }

  List<_MentionOption> _mentionOptions(List<TeamMember> members) {
    final q = (_mentionQuery ?? '').toLowerCase();
    final options = <_MentionOption>[
      const _MentionOption(
        label: 'herkes',
        subtitle: 'Tüm üyeler',
        mention: ChatMention(type: 'everyone', display: 'herkes'),
      ),
      const _MentionOption(
        label: 'kaptanlar',
        subtitle: 'Kaptanlar',
        mention: ChatMention(type: 'captains', display: 'kaptanlar'),
      ),
      const _MentionOption(
        label: 'kıdemliler',
        subtitle: 'Kıdemliler',
        mention: ChatMention(type: 'seniors', display: 'kıdemliler'),
      ),
      ...members.map(
        (m) => _MentionOption(
          label: m.displayName.isNotEmpty ? m.displayName : m.uid,
          subtitle: m.roleLabel,
          mention: ChatMention(
            type: 'user',
            uid: m.uid,
            display: m.displayName.isNotEmpty ? m.displayName : m.uid,
          ),
        ),
      ),
    ];
    if (q.isEmpty) return options;
    return options.where((o) => o.label.toLowerCase().contains(q)).toList();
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

  void _insertMention(_MentionOption option) {
    final text = _textController.text;
    final cursor = _textController.selection.baseOffset;
    final start = _mentionStart ?? cursor;
    final before = text.substring(0, start);
    final after = text.substring(cursor);
    final insert = '@${option.label} ';
    final newText = '$before$insert$after';
    _textController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: before.length + insert.length),
    );
    _pendingMentions.removeWhere((m) {
      if (m.type != option.mention.type) return false;
      if (m.type == 'user') return m.uid == option.mention.uid;
      return true;
    });
    _pendingMentions.add(option.mention);
    setState(() {
      _mentionQuery = null;
      _mentionStart = null;
    });
    _keepKeyboard();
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

  Widget _buildSuggestionPanel({
    required ThemeData theme,
    required List<_MentionOption> mentionOptions,
    required List<TeamFolderItem> fileTagOptions,
  }) {
    if (mentionOptions.isEmpty && fileTagOptions.isEmpty) {
      return const SizedBox.shrink();
    }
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
            itemCount: mentionOptions.isNotEmpty
                ? mentionOptions.length.clamp(0, 8)
                : fileTagOptions.length.clamp(0, 8),
            itemBuilder: (context, index) {
              if (mentionOptions.isNotEmpty) {
                final opt = mentionOptions[index];
                return ListTile(
                  dense: true,
                  leading: Icon(
                    opt.mention.isUser
                        ? Icons.person_outline
                        : Icons.alternate_email,
                    size: 20,
                  ),
                  title: Text('@${opt.label}'),
                  subtitle: Text(opt.subtitle),
                  onTap: () => _insertMention(opt),
                );
              }
              final item = fileTagOptions[index];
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
    final chatState = ref.watch(teamChatControllerProvider);
    final team = ref.watch(teamControllerProvider).activeTeam;
    final members = team?.members.values.toList() ?? [];
    final folderItems = ref.watch(teamFolderControllerProvider).allItems;
    final theme = Theme.of(context);
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    final mentionOptions = _mentionQuery != null
        ? _mentionOptions(members)
        : const <_MentionOption>[];
    final fileTagOptions =
        _fileTagQuery != null ? _fileTagOptions(folderItems) : const <TeamFolderItem>[];

    if (chatState.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final showSuggestions =
        mentionOptions.isNotEmpty || fileTagOptions.isNotEmpty;

    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              chatState.messages.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.chat_bubble_outline,
                              size: 64, color: Colors.grey.shade400),
                          const SizedBox(height: 12),
                          Text(
                            'Henüz mesaj yok',
                            style: TextStyle(
                                fontSize: 16, color: Colors.grey.shade600),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '@ ile üye/rol, # ile dosya etiketleyin',
                            style: TextStyle(
                                fontSize: 13, color: Colors.grey.shade500),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      reverse: true,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.manual,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      itemCount: chatState.messages.length,
                      itemBuilder: (context, index) {
                        final msg = chatState.messages[index];
                        final isMe = msg.senderId == currentUid;
                        return ChatMessageBubble(
                          message: msg,
                          isMe: isMe,
                          onTapFileTag: _openFileTag,
                        );
                      },
                    ),
              // Liste yazma alanının üstünde float — layout kaymasın, klavye kalsın.
              if (showSuggestions)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _buildSuggestionPanel(
                    theme: theme,
                    mentionOptions: mentionOptions,
                    fileTagOptions: fileTagOptions,
                  ),
                ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(
              top: BorderSide(color: theme.dividerColor),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: SafeArea(
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.image_rounded),
                  onPressed: chatState.isSending ? null : _pickAndSendImage,
                  tooltip: 'Resim gönder',
                ),
                Expanded(
                  child: TextField(
                    controller: _textController,
                    focusNode: _textFocus,
                    decoration: InputDecoration(
                      hintText: 'Mesaj yazın… @üye #dosya',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                    ),
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendText(),
                  ),
                ),
                const SizedBox(width: 4),
                chatState.isSending
                    ? const SizedBox(
                        width: 40,
                        height: 40,
                        child: Padding(
                          padding: EdgeInsets.all(8),
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton(
                        icon: const Icon(Icons.send_rounded),
                        onPressed: _sendText,
                      ),
              ],
            ),
          ),
        ),
      ],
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
      widget.onOpenFolderTab?.call();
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
      // Proje id yoksa en azından bulunduğu klasörü aç.
      folderCtrl.revealItemLocation(tag.itemId);
      widget.onOpenFolderTab?.call();
    }
  }

  void _sendText() {
    final chatState = ref.read(teamChatControllerProvider);
    if (chatState.isSending) return;
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    final lower = text.toLowerCase();
    final mentions = _pendingMentions.where((m) {
      final label = m.display ?? '';
      if (label.isEmpty) return false;
      return lower.contains('@${label.toLowerCase()}');
    }).toList();
    final fileTags = _pendingFileTags
        .where((t) => lower.contains('#${t.name.toLowerCase()}'))
        .toList();

    ref.read(teamChatControllerProvider.notifier).sendText(
          text,
          mentions: mentions,
          fileTags: fileTags,
        );
    _textController.clear();
    _pendingMentions.clear();
    _pendingFileTags.clear();
    setState(() {
      _mentionQuery = null;
      _mentionStart = null;
      _fileTagQuery = null;
      _fileTagStart = null;
    });
  }

  Future<void> _pickAndSendImage() async {
    final xFile = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 2000,
      maxHeight: 2000,
      imageQuality: 88,
    );
    if (xFile == null) return;
    ref.read(teamChatControllerProvider.notifier).sendImage(File(xFile.path));
  }
}

class _MentionOption {
  final String label;
  final String subtitle;
  final ChatMention mention;

  const _MentionOption({
    required this.label,
    required this.subtitle,
    required this.mention,
  });
}
