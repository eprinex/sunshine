import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/auth/services/user_profile_service.dart';
import 'package:sunshine_life_hub/features/team_collab/models/chat_message.dart';
import 'package:sunshine_life_hub/features/team_collab/models/dm_chat_request.dart';
import 'package:sunshine_life_hub/features/team_collab/models/dm_conversation.dart';
import 'package:sunshine_life_hub/features/team_collab/services/direct_chat_service.dart';

class DirectChatState {
  final List<DmConversation> conversations;
  final List<DmChatRequest> incomingRequests;
  final List<DmChatRequest> outgoingRequests;
  final List<ChatMessage> messages;
  final bool isLoading;
  final bool isSending;
  final String? error;
  final String? activeConversationId;

  const DirectChatState({
    this.conversations = const [],
    this.incomingRequests = const [],
    this.outgoingRequests = const [],
    this.messages = const [],
    this.isLoading = false,
    this.isSending = false,
    this.error,
    this.activeConversationId,
  });

  DirectChatState copyWith({
    List<DmConversation>? conversations,
    List<DmChatRequest>? incomingRequests,
    List<DmChatRequest>? outgoingRequests,
    List<ChatMessage>? messages,
    bool? isLoading,
    bool? isSending,
    String? error,
    String? activeConversationId,
    bool clearError = false,
  }) {
    return DirectChatState(
      conversations: conversations ?? this.conversations,
      incomingRequests: incomingRequests ?? this.incomingRequests,
      outgoingRequests: outgoingRequests ?? this.outgoingRequests,
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
      isSending: isSending ?? this.isSending,
      error: clearError ? null : (error ?? this.error),
      activeConversationId: activeConversationId ?? this.activeConversationId,
    );
  }
}

class DirectChatController extends Notifier<DirectChatState> {
  final DirectChatService _service = DirectChatService();
  String? _teamId;
  StreamSubscription? _convSub;
  StreamSubscription? _incomingSub;
  StreamSubscription? _outgoingSub;
  StreamSubscription? _messagesSub;

  @override
  DirectChatState build() {
    ref.onDispose(() {
      _convSub?.cancel();
      _incomingSub?.cancel();
      _outgoingSub?.cancel();
      _messagesSub?.cancel();
    });
    return const DirectChatState();
  }

  void watchHub(String teamId) {
    // Aynı takımda bile hub stream'lerini yeniden bağla (DM'den dönüşte gerekli)
    final sameTeam = _teamId == teamId;
    _teamId = teamId;
    if (!sameTeam) {
      state = const DirectChatState(isLoading: true);
    }

    _convSub?.cancel();
    _incomingSub?.cancel();
    _outgoingSub?.cancel();

    _convSub = _service.watchConversations(teamId).listen(
      (conversations) {
        state = state.copyWith(conversations: conversations, isLoading: false);
      },
      onError: (e) => state = state.copyWith(error: '$e', isLoading: false),
    );

    _incomingSub = _service.watchIncomingRequests(teamId).listen(
      (requests) => state = state.copyWith(incomingRequests: requests),
    );

    _outgoingSub = _service.watchOutgoingRequests(teamId).listen(
      (requests) => state = state.copyWith(outgoingRequests: requests),
    );
  }

  void watchConversation(String teamId, String conversationId) {
    _teamId = teamId;
    state = state.copyWith(
      activeConversationId: conversationId,
      isLoading: true,
      messages: [],
      clearError: true,
    );

    _messagesSub?.cancel();
    _attachMessagesWatch(teamId, conversationId);
  }

  void _attachMessagesWatch(String teamId, String conversationId, {int attempt = 0}) {
    _messagesSub?.cancel();
    _messagesSub = _service.watchMessages(teamId, conversationId).listen(
      (messages) {
        state = state.copyWith(
          messages: messages,
          isLoading: false,
          clearError: true,
        );
      },
      onError: (e) {
        // Kurallar yeni deploy edildiyse kısa süre sonra yeniden dene
        if (attempt < 2 && '$e'.contains('permission-denied')) {
          Future.delayed(Duration(milliseconds: 800 * (attempt + 1)), () {
            if (_teamId != teamId ||
                state.activeConversationId != conversationId) {
              return;
            }
            _attachMessagesWatch(teamId, conversationId, attempt: attempt + 1);
          });
          return;
        }
        state = state.copyWith(error: '$e', isLoading: false);
      },
    );
  }

  Future<UserProfile?> searchTeammate(String username) async {
    if (_teamId == null) return null;
    return _service.searchTeammateByUsername(_teamId!, username);
  }

  Future<String?> sendChatRequest(String targetUserId) async {
    if (_teamId == null) return 'Takım seçilmedi';
    return _service.sendChatRequest(_teamId!, targetUserId);
  }

  Future<String?> acceptRequest(DmChatRequest request) async {
    if (_teamId == null) return 'Takım seçilmedi';
    return _service.acceptRequest(_teamId!, request);
  }

  Future<void> declineRequest(String requestId) async {
    if (_teamId == null) return;
    await _service.declineRequest(_teamId!, requestId);
  }

  Future<void> sendText(
    String text, {
    List<ChatFileTag> fileTags = const [],
  }) async {
    if (_teamId == null ||
        state.activeConversationId == null ||
        text.trim().isEmpty ||
        state.isSending) {
      return;
    }
    state = state.copyWith(isSending: true, clearError: true);
    try {
      await _service.sendTextMessage(
        _teamId!,
        state.activeConversationId!,
        text,
        fileTags: fileTags,
      );
      state = state.copyWith(isSending: false);
    } catch (e) {
      state = state.copyWith(error: '$e', isSending: false);
      rethrow;
    }
  }
}

final directChatControllerProvider =
    NotifierProvider<DirectChatController, DirectChatState>(
  DirectChatController.new,
);
