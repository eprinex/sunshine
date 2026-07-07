import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/auth_controller.dart';
import '../controllers/chat_controller.dart';
import '../models/chat_message.dart';
import '../widgets/message_bubble.dart';
import '../widgets/typing_indicator.dart';
import '../widgets/api_key_dialog.dart';

class SunChatScreen extends ConsumerStatefulWidget {
  const SunChatScreen({super.key});

  @override
  ConsumerState<SunChatScreen> createState() => _SunChatScreenState();
}

class _SunChatScreenState extends ConsumerState<SunChatScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late AnimationController _sunAnimController;
  late Animation<double> _sunRotation;
  late Animation<double> _sunScale;

  @override
  void initState() {
    super.initState();

    // Sun animation
    _sunAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();

    _sunRotation = Tween<double>(begin: 0, end: 2 * 3.14159).animate(
      CurvedAnimation(parent: _sunAnimController, curve: Curves.linear),
    );

    _sunScale = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _sunAnimController, curve: Curves.easeInOutSine),
    );

    // Check API key on init
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(chatControllerProvider.notifier).checkApiKey();
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _sunAnimController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      Future.delayed(const Duration(milliseconds: 100), () {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      });
    }
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    // Get userId from auth
    final userId =
        ref.read(authControllerProvider).user?.id.toString() ?? 'guest';

    ref.read(chatControllerProvider.notifier).sendMessage(text, userId: userId);
    _messageController.clear();
    _scrollToBottom();
  }

  void _showApiKeyDialog() {
    showDialog(
      context: context,
      builder: (context) => const ApiKeyDialog(),
    ).then((_) {
      ref.read(chatControllerProvider.notifier).checkApiKey();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(chatControllerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFFFFD54F).withValues(alpha: 0.15),
              const Color(0xFFFF8F00).withValues(alpha: 0.08),
              theme.scaffoldBackgroundColor,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header with animated sun
              _buildHeader(context),

              // Messages list
              Expanded(
                child: state.messages.isEmpty
                    ? _buildEmptyState(context)
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount:
                            state.messages.length + (state.isLoading ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == state.messages.length &&
                              state.isLoading) {
                            return const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: TypingIndicator(),
                            );
                          }

                          final message = state.messages[index];
                          return MessageBubble(
                            message: message,
                            isUser: message.role == MessageRole.user,
                          );
                        },
                      ),
              ),

              // Quick actions (if no messages)
              if (state.messages.isEmpty && state.hasApiKey)
                _buildQuickActions(),

              // Input field
              _buildInputField(context, state),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor.withValues(alpha: 0.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
          const SizedBox(width: 8),

          // Animated Sun icon
          AnimatedBuilder(
            animation: _sunAnimController,
            builder: (context, child) {
              return Transform.scale(
                scale: _sunScale.value,
                child: Transform.rotate(
                  angle: _sunRotation.value,
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const RadialGradient(
                        colors: [
                          Color(0xFFFFD54F),
                          Color(0xFFFF8F00),
                          Color(0xFFE65100),
                        ],
                        stops: [0.1, 0.6, 1.0],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFF8F00).withValues(alpha: 0.5),
                          blurRadius: 15,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.wb_sunny_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),

          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'SUN Asistan',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                Text(
                  'Sizin için buradayım ☀️',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
          ),

          // Settings button
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: _showApiKeyDialog,
            tooltip: 'API Ayarları',
          ),

          // Clear history button
          if (ref.watch(chatControllerProvider).messages.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Sohbet Geçmişini Sil'),
                    content: const Text(
                      'Tüm sohbet geçmişi silinecek. Emin misiniz?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('İptal'),
                      ),
                      ElevatedButton(
                        onPressed: () {
                          ref
                              .read(chatControllerProvider.notifier)
                              .clearHistory();
                          Navigator.pop(context);
                        },
                        child: const Text('Sil'),
                      ),
                    ],
                  ),
                );
              },
              tooltip: 'Geçmişi Temizle',
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final state = ref.watch(chatControllerProvider);

    if (!state.hasApiKey) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.key_rounded, size: 80, color: Colors.grey[400]),
              const SizedBox(height: 24),
              Text(
                'API Anahtarı Gerekli',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'SUN asistanını kullanmak için bir API anahtarı eklemelisiniz.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.grey[600]),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: _showApiKeyDialog,
                icon: const Icon(Icons.add_circle_outline),
                label: const Text('API Anahtarı Ekle'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 16,
                  ),
                  backgroundColor: const Color(0xFFFF8F00),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.wb_sunny_rounded, size: 80, color: Colors.orange[300]),
            const SizedBox(height: 24),
            const Text(
              'Merhaba! Ben SUN',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(
              'Size nasıl yardımcı olabilirim?',
              style: TextStyle(fontSize: 18, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions() {
    final userId =
        ref.read(authControllerProvider).user?.id.toString() ?? 'guest';
    final actions = [
      ('Ölçüm & Notlar', 'Ölçüm & Notlar özelliğini'),
      ('Projelerim', 'Projelerimi göster'),
      ('Görevlerim', 'Görevlerimi göster'),
      ('Yedekleme', 'Yedekleme sistemini'),
    ];

    return Container(
      height: 60,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: actions.length,
        itemBuilder: (context, index) {
          final action = actions[index];
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ActionChip(
              avatar: const Icon(Icons.help_outline, size: 18),
              label: Text(action.$1),
              onPressed: () {
                ref
                    .read(chatControllerProvider.notifier)
                    .sendMessage('${action.$2} açıkla', userId: userId);
                _scrollToBottom();
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildInputField(BuildContext context, ChatState state) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              enabled: state.hasApiKey && !state.isLoading,
              decoration: InputDecoration(
                hintText: state.hasApiKey
                    ? 'Mesajınızı yazın...'
                    : 'API anahtarı gerekli',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: Colors.grey[100],
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              maxLines: null,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFFD54F), Color(0xFFFF8F00)],
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF8F00).withValues(alpha: 0.3),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: IconButton(
              icon: const Icon(Icons.send_rounded),
              color: Colors.white,
              onPressed: state.hasApiKey && !state.isLoading
                  ? _sendMessage
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}
