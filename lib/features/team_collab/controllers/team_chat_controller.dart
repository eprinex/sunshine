import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collab/models/chat_message.dart';
import 'package:sunshine_life_hub/features/team_collab/services/team_chat_service.dart';
import 'package:sunshine_life_hub/features/team_collab/services/team_storage_service.dart';

class TeamChatState {
  final List<ChatMessage> messages;
  final bool isLoading;
  final bool isSending;
  final String? error;

  const TeamChatState({
    this.messages = const [],
    this.isLoading = false,
    this.isSending = false,
    this.error,
  });

  TeamChatState copyWith({
    List<ChatMessage>? messages,
    bool? isLoading,
    bool? isSending,
    String? error,
    bool clearError = false,
  }) {
    return TeamChatState(
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
      isSending: isSending ?? this.isSending,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class TeamChatController extends Notifier<TeamChatState> {
  final TeamChatService _chatService = TeamChatService();
  final TeamStorageService _storageService = TeamStorageService();
  StreamSubscription? _messagesSub;
  String? _currentTeamId;

  @override
  TeamChatState build() {
    ref.onDispose(() {
      _messagesSub?.cancel();
    });
    return const TeamChatState();
  }

  void watchMessages(String teamId) {
    _currentTeamId = teamId;
    _messagesSub?.cancel();
    state = state.copyWith(isLoading: true);
    _messagesSub = _chatService.watchMessages(teamId).listen(
      (messages) {
        state = state.copyWith(messages: messages, isLoading: false, clearError: true);
      },
      onError: (e) {
        state = state.copyWith(error: e.toString(), isLoading: false);
      },
    );
  }

  Future<void> sendText(
    String text, {
    List<ChatMention> mentions = const [],
    List<ChatFileTag> fileTags = const [],
  }) async {
    if (_currentTeamId == null || text.trim().isEmpty || state.isSending) return;
    state = state.copyWith(isSending: true);
    try {
      await _chatService.sendTextMessage(
        _currentTeamId!,
        text.trim(),
        mentions: mentions,
        fileTags: fileTags,
      );
      state = state.copyWith(isSending: false);
    } catch (e) {
      state = state.copyWith(error: e.toString(), isSending: false);
    }
  }

  Future<void> sendImage(File imageFile) async {
    if (_currentTeamId == null || state.isSending) return;
    state = state.copyWith(isSending: true);
    try {
      final url = await _storageService.uploadChatImage(_currentTeamId!, imageFile);
      await _chatService.sendImageMessage(_currentTeamId!, url);
      state = state.copyWith(isSending: false);
    } catch (e) {
      state = state.copyWith(error: e.toString(), isSending: false);
    }
  }
}

final teamChatControllerProvider =
    NotifierProvider<TeamChatController, TeamChatState>(TeamChatController.new);
