import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/friends/models/friend_models.dart';
import 'package:sunshine_life_hub/features/friends/services/friends_service.dart';

class FriendsState {
  final List<FriendEntry> friends;
  final List<FriendRequest> incoming;
  final List<FriendRequest> outgoing;
  final bool loading;
  final String? error;
  final String? success;

  const FriendsState({
    this.friends = const [],
    this.incoming = const [],
    this.outgoing = const [],
    this.loading = true,
    this.error,
    this.success,
  });

  FriendsState copyWith({
    List<FriendEntry>? friends,
    List<FriendRequest>? incoming,
    List<FriendRequest>? outgoing,
    bool? loading,
    String? error,
    String? success,
    bool clearMessages = false,
  }) {
    return FriendsState(
      friends: friends ?? this.friends,
      incoming: incoming ?? this.incoming,
      outgoing: outgoing ?? this.outgoing,
      loading: loading ?? this.loading,
      error: clearMessages ? null : (error ?? this.error),
      success: clearMessages ? null : (success ?? this.success),
    );
  }
}

class FriendsController extends Notifier<FriendsState> {
  final FriendsService _service = FriendsService();
  StreamSubscription? _friendsSub;
  StreamSubscription? _incomingSub;
  StreamSubscription? _outgoingSub;

  @override
  FriendsState build() {
    ref.onDispose(() {
      _friendsSub?.cancel();
      _incomingSub?.cancel();
      _outgoingSub?.cancel();
    });
    _start();
    return const FriendsState();
  }

  void _start() {
    _friendsSub = _service.watchFriends().listen((list) {
      state = state.copyWith(friends: list, loading: false);
    }, onError: (Object e) {
      state = state.copyWith(loading: false, error: e.toString());
    });
    _incomingSub = _service.watchIncomingRequests().listen((list) {
      state = state.copyWith(incoming: list);
    }, onError: (Object e) {
      state = state.copyWith(error: e.toString());
    });
    _outgoingSub = _service.watchOutgoingRequests().listen((list) {
      state = state.copyWith(outgoing: list);
    }, onError: (Object e) {
      state = state.copyWith(error: e.toString());
    });
  }

  Future<void> sendRequest(String username) async {
    state = state.copyWith(clearMessages: true);
    final err = await _service.sendRequestByUsername(username);
    if (err != null) {
      state = state.copyWith(error: err);
    } else {
      state = state.copyWith(success: 'İstek gönderildi');
    }
  }

  Future<void> accept(String requestId) async {
    state = state.copyWith(clearMessages: true);
    final err = await _service.acceptRequest(requestId);
    if (err != null) {
      state = state.copyWith(error: err);
    } else {
      state = state.copyWith(success: 'Arkadaş eklendi');
    }
  }

  Future<void> decline(String requestId) async {
    state = state.copyWith(clearMessages: true);
    final err = await _service.declineRequest(requestId);
    if (err != null) state = state.copyWith(error: err);
  }

  Future<void> remove(String friendUid) async {
    state = state.copyWith(clearMessages: true);
    final err = await _service.removeFriend(friendUid);
    if (err != null) {
      state = state.copyWith(error: err);
    } else {
      state = state.copyWith(success: 'Arkadaş kaldırıldı');
    }
  }
}

final friendsControllerProvider =
    NotifierProvider<FriendsController, FriendsState>(FriendsController.new);
