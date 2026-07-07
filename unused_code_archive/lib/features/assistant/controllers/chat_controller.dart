import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../models/chat_message.dart';
import '../services/chat_service.dart';
import '../services/project_context_service.dart';

class ChatState {
  final List<ChatMessage> messages;
  final bool isLoading;
  final String? error;
  final bool hasApiKey;
  final bool includeProjectContext;

  const ChatState({
    this.messages = const [],
    this.isLoading = false,
    this.error,
    this.hasApiKey = false,
    this.includeProjectContext = true,
  });

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? isLoading,
    String? error,
    bool? hasApiKey,
    bool? includeProjectContext,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      hasApiKey: hasApiKey ?? this.hasApiKey,
      includeProjectContext: includeProjectContext ?? this.includeProjectContext,
    );
  }
}

final chatControllerProvider = NotifierProvider<ChatController, ChatState>(() {
  return ChatController();
});

class ChatController extends Notifier<ChatState> {
  final _chatService = ChatService.instance;
  final _projectContext = ProjectContextService.instance;
  final _uuid = const Uuid();

  @override
  ChatState build() {
    _init();
    return const ChatState();
  }

  Future<void> _init() async {
    // Load chat history
    final history = await _chatService.getChatHistory();
    final hasKey = await _chatService.hasApiKey();
    
    state = state.copyWith(
      messages: history,
      hasApiKey: hasKey,
    );
  }

  Future<void> checkApiKey() async {
    final hasKey = await _chatService.hasApiKey();
    state = state.copyWith(hasApiKey: hasKey);
  }

  void toggleProjectContext(bool value) {
    state = state.copyWith(includeProjectContext: value);
  }

  Future<void> sendMessage(String text, {String? userId}) async {
    if (text.trim().isEmpty) return;
    
    // Check API key
    if (!state.hasApiKey) {
      state = state.copyWith(
        error: 'API anahtarı gerekli. Lütfen ayarlardan API anahtarınızı girin.',
      );
      return;
    }

    // Add user message
    final userMessage = ChatMessage(
      id: _uuid.v4(),
      role: MessageRole.user,
      content: text.trim(),
      timestamp: DateTime.now(),
    );

    state = state.copyWith(
      messages: [...state.messages, userMessage],
      isLoading: true,
      error: null,
    );

    // Save to history
    await _chatService.saveChatHistory(state.messages);

    try {
      // Get project context if enabled
      String? additionalContext;
      if (state.includeProjectContext && userId != null) {
        try {
          additionalContext = await _projectContext.getAppStats(userId);
        } catch (e) {
          // Context fetch failed, continue without it
          additionalContext = null;
        }
      }

      // Get AI response
      final assistantMessage = await _chatService.sendMessage(
        text,
        context: state.messages.length > 1 
            ? state.messages.sublist(state.messages.length > 10 ? state.messages.length - 10 : 0)
            : null,
        additionalContext: additionalContext,
      );

      // Add assistant message
      state = state.copyWith(
        messages: [...state.messages, assistantMessage],
        isLoading: false,
      );

      // Save updated history
      await _chatService.saveChatHistory(state.messages);
    } catch (e) {
      // Add error message
      final errorMessage = ChatMessage(
        id: _uuid.v4(),
        role: MessageRole.assistant,
        content: 'Üzgünüm, bir hata oluştu: ${e.toString()}',
        timestamp: DateTime.now(),
        isError: true,
      );

      state = state.copyWith(
        messages: [...state.messages, errorMessage],
        isLoading: false,
        error: e.toString(),
      );
    }
  }

  Future<void> clearHistory() async {
    await _chatService.clearChatHistory();
    state = state.copyWith(messages: []);
  }

  void clearError() {
    state = state.copyWith(error: null);
  }

  // Quick actions - predefined prompts
  Future<void> explainFeature(String feature, {String? userId}) async {
    await sendMessage('$feature özelliğini detaylı açıkla', userId: userId);
  }

  Future<void> askForHelp(String topic, {String? userId}) async {
    await sendMessage('$topic konusunda yardım ister misin?', userId: userId);
  }

  Future<void> getProjectSuggestions({String? userId}) async {
    await sendMessage('Yeni bir proje için bana öneriler verebilir misin?', userId: userId);
  }

  Future<void> showMyProjects({String? userId}) async {
    await sendMessage('Projelerimi göster ve analiz et', userId: userId);
  }

  Future<void> showMyTasks({String? userId}) async {
    await sendMessage('Görevlerimi göster ve önceliklendir', userId: userId);
  }
}
