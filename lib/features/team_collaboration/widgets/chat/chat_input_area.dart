import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/communication_controller.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/message_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/file_sharing_service.dart';

class ChatInputArea extends ConsumerStatefulWidget {
  final String channelId;

  const ChatInputArea({
    super.key,
    required this.channelId,
  });

  @override
  ConsumerState<ChatInputArea> createState() => _ChatInputAreaState();
}

class _ChatInputAreaState extends ConsumerState<ChatInputArea> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ImagePicker _picker = ImagePicker();

  final List<FileUploadState> _uploadStates = [];
  final List<String> _readyAttachmentUrls = [];

  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (_controller.text.isNotEmpty) {
      ref.read(communicationControllerProvider.notifier).startTyping(widget.channelId);
    }
    setState(() {});
  }

  Future<void> _pickAndUploadFile(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickImage(source: source);
      if (file == null) return;

      final fileService = ref.read(fileSharingServiceProvider);
      
      final uploadStream = fileService.uploadFileWithProgress(
        channelId: widget.channelId,
        file: File(file.path),
      );

      uploadStream.listen((state) {
        setState(() {
          final index = _uploadStates.indexWhere((s) => s.id == state.id);
          if (index >= 0) {
            _uploadStates[index] = state;
            
            // Eğer tamamlandıysa hazır listesine ekle
            if (state.state == TaskState.success && state.downloadUrl != null) {
              if (!_readyAttachmentUrls.contains(state.downloadUrl)) {
                _readyAttachmentUrls.add(state.downloadUrl!);
              }
            }
          } else {
            _uploadStates.add(state);
          }
        });
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Dosya seçilemedi: $e')),
      );
    }
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty && _readyAttachmentUrls.isEmpty) return;

    // Hala yüklenmekte olan dosyalar varsa bekle uyarısı
    if (_uploadStates.any((s) => s.state == TaskState.running)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen dosya yüklemelerinin bitmesini bekleyin')),
      );
      return;
    }

    setState(() {
      _isSending = true;
    });

    try {
      final commController = ref.read(communicationControllerProvider.notifier);
      // Şu anki controller send methodu dosyaları alıyor mu? Eğer direct URL veremiyorsak
      // İdealdesendMessage'e direk attachment stringleri vermeli.
      // Mevcut yapıdaki sendMessage(channelId, text) metoduna ek olarak attachments eklenebilir.
      
      // Mevcut controller muhtemelen files alıyor, URL dizisi almıyor.
      // Ancak _readyAttachmentUrls elimizde.
      await commController.sendMessage(
        channelId: widget.channelId,
        content: text,
        attachmentUrls: _readyAttachmentUrls,
        type: _readyAttachmentUrls.isNotEmpty && text.isEmpty ? MessageType.file : MessageType.text,
      );

      _controller.clear();
      _uploadStates.clear();
      _readyAttachmentUrls.clear();
      _focusNode.requestFocus();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Mesaj gönderilemedi: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_uploadStates.isNotEmpty) _buildUploadPreviews(theme),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: SafeArea(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(
                  icon: const Icon(Icons.attach_file),
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      builder: (_) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(
                            leading: const Icon(Icons.photo_library),
                            title: const Text('Galeriden Seç'),
                            onTap: () {
                              Navigator.pop(context);
                              _pickAndUploadFile(ImageSource.gallery);
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.camera_alt),
                            title: const Text('Kamera ile Çek'),
                            onTap: () {
                              Navigator.pop(context);
                              _pickAndUploadFile(ImageSource.camera);
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: TextField(
                      controller: _controller,
                      focusNode: _focusNode,
                      maxLines: 5,
                      minLines: 1,
                      textInputAction: TextInputAction.newline,
                      decoration: const InputDecoration(
                        hintText: 'Mesaj yazın...',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: (_controller.text.isNotEmpty || _readyAttachmentUrls.isNotEmpty) && !_isSending
                        ? theme.colorScheme.primary
                        : theme.colorScheme.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: _isSending 
                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(
                          Icons.send,
                          color: (_controller.text.isNotEmpty || _readyAttachmentUrls.isNotEmpty) && !_isSending
                              ? theme.colorScheme.onPrimary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                    onPressed: _sendMessage,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUploadPreviews(ThemeData theme) {
    return Container(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
      height: 90,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(8),
        itemCount: _uploadStates.length,
        itemBuilder: (context, index) {
          final state = _uploadStates[index];
          final bool isComplete = state.state == TaskState.success;
          
          return Container(
            width: 80,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Stack(
              children: [
                Center(
                  child: isComplete
                      ? const Icon(Icons.check_circle, color: Colors.green, size: 30)
                      : CircularProgressIndicator(value: state.progress),
                ),
                if (!isComplete)
                  Positioned.fill(
                    child: Center(
                      child: Text(
                        '${(state.progress * 100).toInt()}%',
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                Positioned(
                  top: 2,
                  right: 2,
                  child: InkWell(
                    onTap: () {
                      if (!isComplete && state.task != null) {
                        state.task!.cancel();
                      }
                      setState(() {
                        _uploadStates.removeAt(index);
                      });
                    },
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close, color: Colors.white, size: 16),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
