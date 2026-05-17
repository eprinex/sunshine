import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:uuid/uuid.dart';
import 'package:sunshine_life_hub/features/annotate/models/webrtc_model.dart';
import 'package:sunshine_life_hub/features/annotate/config/firebase_schema.dart';

class WebRTCState {
  final CallSession? currentCall;
  final Map<String, Participant> participants;
  final RTCVideoRenderer? localRenderer;
  final RTCVideoRenderer? remoteRenderer;
  final MediaStream? localStream;
  final Map<String, MediaStream> remoteStreams;
  final bool isVideoEnabled;
  final bool isAudioEnabled;
  final bool isScreenSharing;
  final CallState connectionState;
  final List<CallSession> incomingCalls;
  final bool isLoading;
  final String? error;
  final DateTime? lastUpdated;

  const WebRTCState({
    this.currentCall,
    this.participants = const {},
    this.localRenderer,
    this.remoteRenderer,
    this.localStream,
    this.remoteStreams = const {},
    this.isVideoEnabled = true,
    this.isAudioEnabled = true,
    this.isScreenSharing = false,
    this.connectionState = CallState.idle,
    this.incomingCalls = const [],
    this.isLoading = false,
    this.error,
    this.lastUpdated,
  });

  WebRTCState copyWith({
    CallSession? currentCall,
    Map<String, Participant>? participants,
    RTCVideoRenderer? localRenderer,
    RTCVideoRenderer? remoteRenderer,
    MediaStream? localStream,
    Map<String, MediaStream>? remoteStreams,
    bool? isVideoEnabled,
    bool? isAudioEnabled,
    bool? isScreenSharing,
    CallState? connectionState,
    List<CallSession>? incomingCalls,
    bool? isLoading,
    String? error,
    DateTime? lastUpdated,
  }) {
    return WebRTCState(
      currentCall: currentCall ?? this.currentCall,
      participants: participants ?? this.participants,
      localRenderer: localRenderer ?? this.localRenderer,
      remoteRenderer: remoteRenderer ?? this.remoteRenderer,
      localStream: localStream ?? this.localStream,
      remoteStreams: remoteStreams ?? this.remoteStreams,
      isVideoEnabled: isVideoEnabled ?? this.isVideoEnabled,
      isAudioEnabled: isAudioEnabled ?? this.isAudioEnabled,
      isScreenSharing: isScreenSharing ?? this.isScreenSharing,
      connectionState: connectionState ?? this.connectionState,
      incomingCalls: incomingCalls ?? this.incomingCalls,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  bool get isInCall => currentCall != null && currentCall!.isActive;
  bool get hasIncomingCalls => incomingCalls.isNotEmpty;
  int get participantCount => participants.length;
  bool get isConnected => connectionState == CallState.connected;
}

class WebRTCController extends Notifier<WebRTCState> {
  late final FirebaseDatabase _database;
  late final FirebaseAuth _auth;
  final Uuid _uuid = const Uuid();

  RTCPeerConnection? _peerConnection;
  final Map<String, RTCPeerConnection> _peerConnections = {};
  final Map<String, StreamSubscription> _subscriptions = {};
  final List<RTCIceCandidate> _pendingCandidates = [];
  bool _remoteDescriptionSet = false;

  final Map<String, dynamic> _iceServers = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
    ]
  };

  @override
  WebRTCState build() {
    _database = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: 'https://superapp-9d985-default-rtdb.europe-west1.firebasedatabase.app',
    );
    _auth = FirebaseAuth.instance;
    Future.microtask(_initializeWebRTC);
    ref.onDispose(() => _cleanup());
    return const WebRTCState();
  }

  Future<void> _initializeWebRTC() async {
    try {
      final localRenderer = RTCVideoRenderer();
      final remoteRenderer = RTCVideoRenderer();
      await localRenderer.initialize();
      await remoteRenderer.initialize();
      state = state.copyWith(
        localRenderer: localRenderer,
        remoteRenderer: remoteRenderer,
        lastUpdated: DateTime.now(),
      );
      await _startListeningForIncomingCalls();
    } catch (e) {
      state = state.copyWith(
        error: 'WebRTC başlatma hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Takım odasına katıl (aynı teamId = aynı oda).
  Future<void> joinTeamCall({
    required String teamId,
    CallType type = CallType.video,
  }) async {
    final roomId = 'team_$teamId';
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Kullanıcı girişi yapılmamış');
      state = state.copyWith(isLoading: true, error: null);

      final callSession = CallSession(
        id: roomId,
        roomId: roomId,
        type: type,
        callerId: user.uid,
        callerName: user.displayName ?? 'Bilinmeyen Kullanıcı',
        callerPhotoUrl: user.photoURL,
        participants: [user.uid],
        state: CallState.connecting,
        createdAt: DateTime.now(),
        metadata: {'teamId': teamId},
      );

      await _getUserMedia(type == CallType.video);

      final roomRef = _database.ref(RealtimeDbPaths.webrtcRooms(roomId));
      final roomSnap = await roomRef.get();

      if (roomSnap.exists) {
        await _joinRoom(roomId);
        await _connectToExistingParticipants(roomId);
      } else {
        await _createPeerConnection(roomId);
        await _createRoom(roomId, callSession);
      }

      state = state.copyWith(
        currentCall: callSession,
        connectionState: CallState.connecting,
        isLoading: false,
        lastUpdated: DateTime.now(),
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Toplantıya katılma hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  Future<void> _connectToExistingParticipants(String roomId) async {
    // _joinRoom already broadcasts a single SignalingType.join. Existing peers
    // listen for it and will respond with an offer. No need to send again here.
  }

  Future<void> startCall({
    required List<String> participantIds,
    required CallType type,
    String? teamId,
    String? projectId,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Kullanıcı girişi yapılmamış');
      state = state.copyWith(isLoading: true, error: null);
      final roomId = _uuid.v4();
      final callId = _uuid.v4();
      final callSession = CallSession(
        id: callId,
        roomId: roomId,
        type: type,
        callerId: user.uid,
        callerName: user.displayName ?? 'Bilinmeyen Kullanıcı',
        callerPhotoUrl: user.photoURL,
        participants: [user.uid, ...participantIds],
        state: CallState.connecting,
        createdAt: DateTime.now(),
        metadata: {'teamId': teamId, 'projectId': projectId},
      );
      await _getUserMedia(type == CallType.video);
      await _createPeerConnection(roomId);
      await _createRoom(roomId, callSession);
      await _notifyParticipants(callSession);
      state = state.copyWith(
        currentCall: callSession,
        connectionState: CallState.connecting,
        isLoading: false,
        lastUpdated: DateTime.now(),
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Arama başlatma hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  Future<void> acceptCall(String callId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Kullanıcı girişi yapılmamış');
      final incomingCall = state.incomingCalls.where((call) => call.id == callId).firstOrNull;
      if (incomingCall == null) throw Exception('Arama bulunamadı');
      state = state.copyWith(isLoading: true, error: null);
      await _getUserMedia(incomingCall.type == CallType.video);
      await _joinRoom(incomingCall.roomId);
      final updatedIncomingCalls = List<CallSession>.from(state.incomingCalls);
      updatedIncomingCalls.removeWhere((call) => call.id == callId);
      state = state.copyWith(
        currentCall: incomingCall.copyWith(state: CallState.connecting),
        connectionState: CallState.connecting,
        incomingCalls: updatedIncomingCalls,
        isLoading: false,
        lastUpdated: DateTime.now(),
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Arama kabul etme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  Future<void> endCall() async {
    try {
      if (state.currentCall == null) return;
      await _sendSignalingMessage(
        roomId: state.currentCall!.roomId,
        type: SignalingType.leave,
        data: {'reason': 'ended'},
      );
      await _leaveRoom(state.currentCall!.roomId);
      await _cleanup();
      state = state.copyWith(
        currentCall: null,
        connectionState: CallState.disconnected,
        participants: {},
        remoteStreams: {},
        lastUpdated: DateTime.now(),
      );
    } catch (e) {
      state = state.copyWith(
        error: 'Arama sonlandırma hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  Future<void> toggleVideo() async {
    try {
      if (state.localStream == null) return;
      final videoTrack = state.localStream!.getVideoTracks().firstOrNull;
      if (videoTrack != null) {
        final newEnabled = !state.isVideoEnabled;
        videoTrack.enabled = newEnabled;
        state = state.copyWith(isVideoEnabled: newEnabled, lastUpdated: DateTime.now());
        if (state.currentCall != null) {
          await _sendSignalingMessage(
            roomId: state.currentCall!.roomId,
            type: SignalingType.mediaToggle,
            data: {'video': newEnabled},
          );
        }
      }
    } catch (e) {
      state = state.copyWith(error: 'Video toggle hatası: ${e.toString()}', lastUpdated: DateTime.now());
    }
  }

  Future<void> toggleAudio() async {
    try {
      if (state.localStream == null) return;
      final audioTrack = state.localStream!.getAudioTracks().firstOrNull;
      if (audioTrack != null) {
        final newEnabled = !state.isAudioEnabled;
        audioTrack.enabled = newEnabled;
        state = state.copyWith(isAudioEnabled: newEnabled, lastUpdated: DateTime.now());
        if (state.currentCall != null) {
          await _sendSignalingMessage(
            roomId: state.currentCall!.roomId,
            type: SignalingType.mediaToggle,
            data: {'audio': newEnabled},
          );
        }
      }
    } catch (e) {
      state = state.copyWith(error: 'Audio toggle hatası: ${e.toString()}', lastUpdated: DateTime.now());
    }
  }

  Future<void> _getUserMedia(bool video) async {
    final constraints = {
      'audio': true,
      'video': video
          ? {'width': {'ideal': 1280}, 'height': {'ideal': 720}, 'frameRate': {'ideal': 30}}
          : false,
    };
    final stream = await navigator.mediaDevices.getUserMedia(constraints);
    state = state.copyWith(localStream: stream, lastUpdated: DateTime.now());
    if (state.localRenderer != null) {
      state.localRenderer!.srcObject = stream;
    }
  }

  Future<void> _createPeerConnection(String roomId) async {
    // Reset per-connection state when a new peer connection is created.
    _pendingCandidates.clear();
    _remoteDescriptionSet = false;
    await _peerConnection?.close();
    _peerConnection = await createPeerConnection(_iceServers);
    _peerConnection!.onIceCandidate = (candidate) {
      if (candidate.candidate == null) return;
      _sendSignalingMessage(roomId: roomId, type: SignalingType.iceCandidate, data: candidate.toMap());
    };
    _peerConnection!.onAddStream = (stream) {
      final updatedRemoteStreams = Map<String, MediaStream>.from(state.remoteStreams);
      updatedRemoteStreams[roomId] = stream;
      state = state.copyWith(remoteStreams: updatedRemoteStreams, lastUpdated: DateTime.now());
      if (state.remoteRenderer != null) {
        state.remoteRenderer!.srcObject = stream;
      }
    };
    _peerConnection!.onTrack = (event) {
      if (event.streams.isEmpty) return;
      final stream = event.streams.first;
      final updatedRemoteStreams = Map<String, MediaStream>.from(state.remoteStreams);
      updatedRemoteStreams[roomId] = stream;
      state = state.copyWith(
        remoteStreams: updatedRemoteStreams,
        connectionState: CallState.connected,
        lastUpdated: DateTime.now(),
      );
      if (state.remoteRenderer != null) {
        state.remoteRenderer!.srcObject = stream;
      }
    };
    _peerConnection!.onConnectionState = (cs) {
      CallState newState;
      switch (cs) {
        case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
          newState = CallState.connected;
          break;
        case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
          newState = CallState.disconnected;
          break;
        case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
          newState = CallState.failed;
          break;
        default:
          newState = state.connectionState == CallState.connected
              ? CallState.connected
              : CallState.connecting;
      }
      state = state.copyWith(connectionState: newState, lastUpdated: DateTime.now());
    };
    if (state.localStream != null) {
      for (var track in state.localStream!.getTracks()) {
        _peerConnection!.addTrack(track, state.localStream!);
      }
    }
  }

  Future<void> _createRoom(String roomId, CallSession callSession) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Kullanıcı girişi yapılmamış');
    final roomRef = _database.ref(RealtimeDbPaths.webrtcRooms(roomId));
    await roomRef.set({
      'callSession': callSession.toMap(),
      'participants': {},
      'createdAt': ServerValue.timestamp,
    });
    final participantRef = roomRef.child('participants').child(user.uid);
    await participantRef.set(
          RealtimeDbStructures.webrtcParticipant(
            displayName: user.displayName ?? 'Bilinmeyen Kullanıcı',
            photoUrl: user.photoURL,
            joinedAt: DateTime.now().millisecondsSinceEpoch,
            isVideoEnabled: state.isVideoEnabled,
            isAudioEnabled: state.isAudioEnabled,
          ),
        );
    participantRef.onDisconnect().remove();
    await _startListeningToSignaling(roomId);
  }

  Future<void> _joinRoom(String roomId) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Kullanıcı girişi yapılmamış');
    await _createPeerConnection(roomId);
    final participantRef = _database.ref(RealtimeDbPaths.webrtcParticipants(roomId)).child(user.uid);
    final participantData = RealtimeDbStructures.webrtcParticipant(
      displayName: user.displayName ?? 'Bilinmeyen Kullanıcı',
      photoUrl: user.photoURL,
      joinedAt: DateTime.now().millisecondsSinceEpoch,
      isVideoEnabled: state.isVideoEnabled,
      isAudioEnabled: state.isAudioEnabled,
    );
    await participantRef.set(participantData);
    participantRef.onDisconnect().remove();
    await _startListeningToSignaling(roomId);
    await _sendSignalingMessage(roomId: roomId, type: SignalingType.join, data: {'userId': user.uid});
  }

  Future<void> _leaveRoom(String roomId) async {
    final user = _auth.currentUser;
    if (user == null) return;
    final participantRef = _database.ref(RealtimeDbPaths.webrtcParticipants(roomId)).child(user.uid);
    await participantRef.remove();
    _subscriptions['signaling_$roomId']?.cancel();
    _subscriptions.remove('signaling_$roomId');
  }

  Future<void> _sendSignalingMessage({
    required String roomId,
    required SignalingType type,
    required Map<String, dynamic> data,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;
    final messageId = _uuid.v4();
    final message = SignalingMessage(
      id: messageId,
      senderId: user.uid,
      roomId: roomId,
      type: type,
      data: data,
      timestamp: DateTime.now(),
    );
    final signalingRef = _database.ref(RealtimeDbPaths.webrtcSignaling(roomId)).child(messageId);
    await signalingRef.set(message.toMap());
    Timer(const Duration(seconds: 30), () => signalingRef.remove());
  }

  Future<void> _startListeningToSignaling(String roomId) async {
    final signalingRef = _database.ref(RealtimeDbPaths.webrtcSignaling(roomId));
    _subscriptions['signaling_$roomId'] = signalingRef.onChildAdded.listen(
      (event) {
        final data = event.snapshot.value;
        if (data != null && data is Map) {
          final message = SignalingMessage.fromMap(Map<String, dynamic>.from(data));
          _handleSignalingMessage(message);
        }
      },
    );
  }

  Future<void> _handleSignalingMessage(SignalingMessage message) async {
    final user = _auth.currentUser;
    if (user == null || message.senderId == user.uid) return;

    switch (message.type) {
      case SignalingType.offer:
        await _handleOffer(message);
        break;
      case SignalingType.answer:
        await _handleAnswer(message);
        break;
      case SignalingType.iceCandidate:
        await _handleIceCandidate(message);
        break;
      case SignalingType.join:
        await _handleJoin(message);
        break;
      case SignalingType.leave:
        _handleLeave(message);
        break;
      case SignalingType.mediaToggle:
        _handleMediaToggle(message);
        break;
      case SignalingType.unknown:
        break;
    }
  }

  Future<void> _handleOffer(SignalingMessage message) async {
    if (_peerConnection == null) return;
    try {
      final sdpData = message.data;
      final description = RTCSessionDescription(
        sdpData['sdp'] as String?,
        sdpData['type'] as String?,
      );
      await _peerConnection!.setRemoteDescription(description);
      _remoteDescriptionSet = true;
      await _flushPendingCandidates();
      final answer = await _peerConnection!.createAnswer();
      await _peerConnection!.setLocalDescription(answer);
      await _sendSignalingMessage(
        roomId: message.roomId,
        type: SignalingType.answer,
        data: answer.toMap(),
      );
    } catch (e) {
      state = state.copyWith(
        error: 'Offer işleme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  Future<void> _handleAnswer(SignalingMessage message) async {
    if (_peerConnection == null) return;
    try {
      final sdpData = message.data;
      final description = RTCSessionDescription(
        sdpData['sdp'] as String?,
        sdpData['type'] as String?,
      );
      await _peerConnection!.setRemoteDescription(description);
      _remoteDescriptionSet = true;
      await _flushPendingCandidates();
      state = state.copyWith(
        connectionState: CallState.connected,
        lastUpdated: DateTime.now(),
      );
    } catch (e) {
      state = state.copyWith(
        error: 'Answer işleme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  Future<void> _handleIceCandidate(SignalingMessage message) async {
    if (_peerConnection == null) return;
    try {
      final candidateData = message.data;
      final candidate = RTCIceCandidate(
        candidateData['candidate'] as String?,
        candidateData['sdpMid'] as String?,
        (candidateData['sdpMLineIndex'] as num?)?.toInt(),
      );
      if (!_remoteDescriptionSet) {
        // Remote description not yet set: queue and apply later.
        _pendingCandidates.add(candidate);
        return;
      }
      await _peerConnection!.addCandidate(candidate);
    } catch (e) {
      state = state.copyWith(
        error: 'ICE candidate hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  Future<void> _flushPendingCandidates() async {
    if (_peerConnection == null) return;
    final pending = List<RTCIceCandidate>.from(_pendingCandidates);
    _pendingCandidates.clear();
    for (final c in pending) {
      try {
        await _peerConnection!.addCandidate(c);
      } catch (_) {}
    }
  }

  Future<void> _handleJoin(SignalingMessage message) async {
    if (_peerConnection == null) return;
    try {
      final offer = await _peerConnection!.createOffer();
      await _peerConnection!.setLocalDescription(offer);
      await _sendSignalingMessage(
        roomId: message.roomId,
        type: SignalingType.offer,
        data: offer.toMap(),
      );
    } catch (e) {
      state = state.copyWith(
        error: 'Join işleme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  void _handleLeave(SignalingMessage message) {
    final senderId = message.senderId;
    final updatedParticipants = Map<String, Participant>.from(state.participants);
    updatedParticipants.remove(senderId);
    final updatedStreams = Map<String, MediaStream>.from(state.remoteStreams);
    updatedStreams.remove(senderId);
    state = state.copyWith(
      participants: updatedParticipants,
      remoteStreams: updatedStreams,
      lastUpdated: DateTime.now(),
    );
  }

  void _handleMediaToggle(SignalingMessage message) {
    final senderId = message.senderId;
    final participant = state.participants[senderId];
    if (participant == null) return;
    final updatedParticipants = Map<String, Participant>.from(state.participants);
    updatedParticipants[senderId] = participant.copyWith(
      isVideoEnabled: message.data['video'] as bool? ?? participant.isVideoEnabled,
      isAudioEnabled: message.data['audio'] as bool? ?? participant.isAudioEnabled,
    );
    state = state.copyWith(
      participants: updatedParticipants,
      lastUpdated: DateTime.now(),
    );
  }

  Future<void> _startListeningForIncomingCalls() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final incomingCallsRef = _database.ref('incoming_calls/${user.uid}');
    _subscriptions['incoming_calls'] = incomingCallsRef.onChildAdded.listen(
      (event) {
        final data = event.snapshot.value;
        if (data != null && data is Map) {
          final callSession = CallSession.fromMap(Map<String, dynamic>.from(data));
          final updatedIncomingCalls = List<CallSession>.from(state.incomingCalls);
          updatedIncomingCalls.add(callSession);
          state = state.copyWith(incomingCalls: updatedIncomingCalls, lastUpdated: DateTime.now());
        }
      },
    );
  }

  Future<void> _notifyParticipants(CallSession callSession) async {
    for (final participantId in callSession.participants) {
      if (participantId != callSession.callerId) {
        final notificationRef = _database.ref('incoming_calls/$participantId/${callSession.id}');
        await notificationRef.set(callSession.toMap());
      }
    }
  }

  Future<void> _cleanup() async {
    try {
      await _peerConnection?.close();
      _peerConnection = null;
      for (final pc in _peerConnections.values) {
        await pc.close();
      }
      _peerConnections.clear();
      await state.localStream?.dispose();
      for (final stream in state.remoteStreams.values) {
        await stream.dispose();
      }
      for (final subscription in _subscriptions.values) {
        await subscription.cancel();
      }
      _subscriptions.clear();
    } catch (_) {}
  }

  void clearError() {
    state = state.copyWith(error: null);
  }
}

final webrtcControllerProvider =
    NotifierProvider<WebRTCController, WebRTCState>(WebRTCController.new);

final isInCallProvider = Provider<bool>((ref) {
  return ref.watch(webrtcControllerProvider).isInCall;
});
