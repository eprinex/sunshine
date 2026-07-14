import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_chat_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/chat_message.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/widgets/chat_message_bubble.dart';

class TeamChatScreen extends ConsumerStatefulWidget {
  final String teamId;
  const TeamChatScreen({super.key, required this.teamId});

  @override
  ConsumerState<TeamChatScreen> createState() => _TeamChatScreenState();
}

class _TeamChatScreenState extends ConsumerState<TeamChatScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  final _picker = ImagePicker();
  final List<ChatMention> _pendingMentions = [];
  String? _mentionQuery;
  int? _mentionStart;

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final text = _textController.text;
    final cursor = _textController.selection.baseOffset;
    if (cursor < 0 || cursor > text.length) {
      if (_mentionQuery != null) setState(() => _mentionQuery = null);
      return;
    }
    final before = text.substring(0, cursor);
    final match = RegExp(r'(^|[\s])@([^\s@]*)$').firstMatch(before);
    if (match != null) {
      setState(() {
        _mentionStart = match.start + match.group(1)!.length;
        _mentionQuery = match.group(2) ?? '';
      });
    } else if (_mentionQuery != null) {
      setState(() {
        _mentionQuery = null;
        _mentionStart = null;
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
    return options
        .where((o) => o.label.toLowerCase().contains(q))
        .toList();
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
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(teamChatControllerProvider);
    final team = ref.watch(teamControllerProvider).activeTeam;
    final members = team?.members.values.toList() ?? [];
    final theme = Theme.of(context);
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    final mentionOptions =
        _mentionQuery != null ? _mentionOptions(members) : const <_MentionOption>[];

    if (chatState.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Expanded(
          child: chatState.messages.isEmpty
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
                        '@ ile üye veya rol etiketleyin',
                        style: TextStyle(
                            fontSize: 13, color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  reverse: true,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: chatState.messages.length,
                  itemBuilder: (context, index) {
                    final msg = chatState.messages[index];
                    final isMe = msg.senderId == currentUid;
                    return ChatMessageBubble(message: msg, isMe: isMe);
                  },
                ),
        ),
        if (mentionOptions.isNotEmpty)
          Container(
            constraints: const BoxConstraints(maxHeight: 180),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(top: BorderSide(color: theme.dividerColor)),
            ),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: mentionOptions.length.clamp(0, 8),
              itemBuilder: (context, index) {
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
              },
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
                    decoration: InputDecoration(
                      hintText: 'Mesaj yazın… @etiket',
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

  void _sendText() {
    final chatState = ref.read(teamChatControllerProvider);
    if (chatState.isSending) return;
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    // Metinde kalan mention'ları filtrele
    final mentions = _pendingMentions.where((m) {
      final label = m.display ?? '';
      if (label.isEmpty) return false;
      return text.toLowerCase().contains('@${label.toLowerCase()}');
    }).toList();

    ref.read(teamChatControllerProvider.notifier).sendText(
          text,
          mentions: mentions,
        );
    _textController.clear();
    _pendingMentions.clear();
    setState(() {
      _mentionQuery = null;
      _mentionStart = null;
    });
  }

  Future<void> _pickAndSendImage() async {
    final xFile = await _picker.pickImage(source: ImageSource.gallery);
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
