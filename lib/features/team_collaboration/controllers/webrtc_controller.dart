import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:uuid/uuid.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/webrtc_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/config/firebase_schema.dart';

/// WebRTC State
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

  // Helper getters
  bool get isInCall => currentCall != null && currentCall!.isActive;
  bool get hasIncomingCalls => incomingCalls.isNotEmpty;
  int get participantCount => participants.length;
  bool get isConnected => connectionState == CallState.connected;
}

/// WebRTC Controller
class WebRTCController extends Notifier<WebRTCState> {
  late final FirebaseDatabase _database;
  late final FirebaseAuth _auth;
  final Uuid _uuid = const Uuid();

  // WebRTC objects
  RTCPeerConnection? _peerConnection;
  final Map<String, RTCPeerConnection> _peerConnections = {};
  
  // Stream subscriptions
  final Map<String, StreamSubscription> _subscriptions = {};
  
  // ICE servers configuration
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

  // ─── INITIALIZATION ─────────────────────────────────────────────────────────

  /// WebRTC'yi initialize eder
  Future<void> _initializeWebRTC() async {
    try {
      // Video renderer'ları oluştur
      final localRenderer = RTCVideoRenderer();
      final remoteRenderer = RTCVideoRenderer();
      
      await localRenderer.initialize();
      await remoteRenderer.initialize();

      state = state.copyWith(
        localRenderer: localRenderer,
        remoteRenderer: remoteRenderer,
        lastUpdated: DateTime.now(),
      );

      // Gelen aramaları dinle
      await _startListeningForIncomingCalls();

    } catch (e) {
      state = state.copyWith(
        error: 'WebRTC başlatma hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  // ─── CALL MANAGEMENT ────────────────────────────────────────────────────────

  /// Arama başlatır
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

      // Room ID oluştur
      final roomId = _uuid.v4();
      final callId = _uuid.v4();

      // Call session oluştur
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
        metadata: {
          'teamId': teamId,
          'projectId': projectId,
        },
      );

      // Local media stream'i al
      await _getUserMedia(type == CallType.video);

      // Peer connection oluştur
      await _createPeerConnection(roomId);

      // Room'u Firebase'de oluştur
      await _createRoom(roomId, callSession);

      // Katılımcılara bildirim gönder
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

  /// Aramayı kabul eder
  Future<void> acceptCall(String callId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Kullanıcı girişi yapılmamış');

      // Gelen aramayı bul
      final incomingCall = state.incomingCalls
          .where((call) => call.id == callId)
          .firstOrNull;
      
      if (incomingCall == null) {
        throw Exception('Arama bulunamadı');
      }

      state = state.copyWith(isLoading: true, error: null);

      // Local media stream'i al
      await _getUserMedia(incomingCall.type == CallType.video);

      // Room'a katıl
      await _joinRoom(incomingCall.roomId);

      // Gelen aramayı listeden kaldır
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

  /// Aramayı reddeder
  Future<void> rejectCall(String callId) async {
    try {
      // Gelen aramayı listeden kaldır
      final updatedIncomingCalls = List<CallSession>.from(state.incomingCalls);
      updatedIncomingCalls.removeWhere((call) => call.id == callId);

      state = state.copyWith(
        incomingCalls: updatedIncomingCalls,
        lastUpdated: DateTime.now(),
      );

      // Firebase'de reddetme sinyali gönder
      await _sendSignalingMessage(
        roomId: state.incomingCalls
            .where((call) => call.id == callId)
            .firstOrNull?.roomId ?? '',
        type: SignalingType.leave,
        data: {'reason': 'rejected'},
      );

    } catch (e) {
      state = state.copyWith(
        error: 'Arama reddetme hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Aramayı sonlandırır
  Future<void> endCall() async {
    try {
      if (state.currentCall == null) return;

      // Signaling mesajı gönder
      await _sendSignalingMessage(
        roomId: state.currentCall!.roomId,
        type: SignalingType.leave,
        data: {'reason': 'ended'},
      );

      // Room'u temizle
      await _leaveRoom(state.currentCall!.roomId);

      // Local cleanup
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

  // ─── MEDIA CONTROLS ────────────────────────────────────────────────────────

  /// Video'yu açar/kapatır
  Future<void> toggleVideo() async {
    try {
      if (state.localStream == null) return;

      final videoTrack = state.localStream!.getVideoTracks().firstOrNull;
      if (videoTrack != null) {
        final newEnabled = !state.isVideoEnabled;
        videoTrack.enabled = newEnabled;

        state = state.copyWith(
          isVideoEnabled: newEnabled,
          lastUpdated: DateTime.now(),
        );

        // Diğer katılımcılara bildir
        if (state.currentCall != null) {
          await _sendSignalingMessage(
            roomId: state.currentCall!.roomId,
            type: SignalingType.mediaToggle,
            data: {'video': newEnabled},
          );
        }
      }
    } catch (e) {
      state = state.copyWith(
        error: 'Video toggle hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Ses'i açar/kapatır
  Future<void> toggleAudio() async {
    try {
      if (state.localStream == null) return;

      final audioTrack = state.localStream!.getAudioTracks().firstOrNull;
      if (audioTrack != null) {
        final newEnabled = !state.isAudioEnabled;
        audioTrack.enabled = newEnabled;

        state = state.copyWith(
          isAudioEnabled: newEnabled,
          lastUpdated: DateTime.now(),
        );

        // Diğer katılımcılara bildir
        if (state.currentCall != null) {
          await _sendSignalingMessage(
            roomId: state.currentCall!.roomId,
            type: SignalingType.mediaToggle,
            data: {'audio': newEnabled},
          );
        }
      }
    } catch (e) {
      state = state.copyWith(
        error: 'Audio toggle hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  /// Ekran paylaşımını başlatır/durdurur
  Future<void> toggleScreenShare() async {
    try {
      if (state.isScreenSharing) {
        // Ekran paylaşımını durdur
        await _stopScreenShare();
      } else {
        // Ekran paylaşımını başlat
        await _startScreenShare();
      }
    } catch (e) {
      state = state.copyWith(
        error: 'Ekran paylaşım hatası: ${e.toString()}',
        lastUpdated: DateTime.now(),
      );
    }
  }

  // ─── WEBRTC IMPLEMENTATION ─────────────────────────────────────────────────

  /// User media stream'i alır
  Future<void> _getUserMedia(bool video) async {
    try {
      final constraints = {
        'audio': true,
        'video': video ? {
          'width': {'ideal': 1280},
          'height': {'ideal': 720},
          'frameRate': {'ideal': 30},
        } : false,
      };

      final stream = await navigator.mediaDevices.getUserMedia(constraints);
      
      state = state.copyWith(
        localStream: stream,
        lastUpdated: DateTime.now(),
      );

      // Local renderer'a stream'i ata
      if (state.localRenderer != null) {
        state.localRenderer!.srcObject = stream;
      }

    } catch (e) {
      throw Exception('Medya erişim hatası: ${e.toString()}');
    }
  }

  /// Peer connection oluşturur
  Future<void> _createPeerConnection(String roomId) async {
    try {
      _peerConnection = await createPeerConnection(_iceServers);

      // Event listener'ları ekle
      _peerConnection!.onIceCandidate = (candidate) {
        _sendSignalingMessage(
          roomId: roomId,
          type: SignalingType.iceCandidate,
          data: candidate.toMap(),
        );
      };

      _peerConnection!.onAddStream = (stream) {
        final updatedRemoteStreams = Map<String, MediaStream>.from(state.remoteStreams);
        updatedRemoteStreams[roomId] = stream;

        state = state.copyWith(
          remoteStreams: updatedRemoteStreams,
          lastUpdated: DateTime.now(),
        );

        // Remote renderer'a stream'i ata
        if (state.remoteRenderer != null) {
          state.remoteRenderer!.srcObject = stream;
        }
      };

      _peerConnection!.onConnectionState = (connectionState) {
        CallState newState;
        switch (connectionState) {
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
            newState = CallState.connecting;
        }

        state = state.copyWith(
          connectionState: newState,
          lastUpdated: DateTime.now(),
        );
      };

      // Local stream'i track (kanal) bazlı ekle (Unified Plan SdpSemantics için)
      if (state.localStream != null) {
        for (var track in state.localStream!.getTracks()) {
          _peerConnection!.addTrack(track, state.localStream!);
        }
      }

    } catch (e) {
      throw Exception('Peer connection oluşturma hatası: ${e.toString()}');
    }
  }

  /// Ekran paylaşımını başlatır
  Future<void> _startScreenShare() async {
    try {
      final stream = await navigator.mediaDevices.getDisplayMedia({
        'video': true,
        'audio': true,
      });

      // Mevcut video track'i değiştir
      if (_peerConnection != null && state.localStream != null) {
        final videoTrack = stream.getVideoTracks().firstOrNull;
        if (videoTrack != null) {
          final senders = await _peerConnection!.getSenders();
          final sender = senders
              .where((s) => s.track?.kind == 'video')
              .firstOrNull;
          
          if (sender != null) {
            await sender.replaceTrack(videoTrack);
          }
        }
      }

      state = state.copyWith(
        isScreenSharing: true,
        lastUpdated: DateTime.now(),
      );

    } catch (e) {
      throw Exception('Ekran paylaşım başlatma hatası: ${e.toString()}');
    }
  }

  /// Ekran paylaşımını durdurur
  Future<void> _stopScreenShare() async {
    try {
      // Kamera stream'ine geri dön
      await _getUserMedia(true);

      state = state.copyWith(
        isScreenSharing: false,
        lastUpdated: DateTime.now(),
      );

    } catch (e) {
      throw Exception('Ekran paylaşım durdurma hatası: ${e.toString()}');
    }
  }

  // ─── FIREBASE SIGNALING ────────────────────────────────────────────────────

  /// Room oluşturur
  Future<void> _createRoom(String roomId, CallSession callSession) async {
    try {
      final roomRef = _database.ref(
        RealtimeDbPaths.webrtcRooms(roomId)
      );

      await roomRef.set({
        'callSession': callSession.toMap(),
        'participants': {},
        'createdAt': ServerValue.timestamp,
      });

      // Signaling listener'ı başlat
      await _startListeningToSignaling(roomId);

    } catch (e) {
      throw Exception('Room oluşturma hatası: ${e.toString()}');
    }
  }

  /// Room'a katılır
  Future<void> _joinRoom(String roomId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('Kullanıcı girişi yapılmamış');

      // Peer connection oluştur
      await _createPeerConnection(roomId);

      // Participant bilgisini ekle
      final participantRef = _database.ref(
        RealtimeDbPaths.webrtcParticipants(roomId)
      ).child(user.uid);

      final participantData = RealtimeDbStructures.webrtcParticipant(
        displayName: user.displayName ?? 'Bilinmeyen Kullanıcı',
        photoUrl: user.photoURL,
        joinedAt: DateTime.now().millisecondsSinceEpoch,
        isVideoEnabled: state.isVideoEnabled,
        isAudioEnabled: state.isAudioEnabled,
      );

      await participantRef.set(participantData);

      // Signaling listener'ı başlat
      await _startListeningToSignaling(roomId);

      // Join sinyali gönder
      await _sendSignalingMessage(
        roomId: roomId,
        type: SignalingType.join,
        data: {'userId': user.uid},
      );

    } catch (e) {
      throw Exception('Room katılım hatası: ${e.toString()}');
    }
  }

  /// Room'dan ayrılır
  Future<void> _leaveRoom(String roomId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      // Participant bilgisini kaldır
      final participantRef = _database.ref(
        RealtimeDbPaths.webrtcParticipants(roomId)
      ).child(user.uid);

      await participantRef.remove();

      // Signaling listener'ı durdur
      _subscriptions['signaling_$roomId']?.cancel();
      _subscriptions.remove('signaling_$roomId');

    } catch (e) {
      print('Room ayrılma hatası: $e');
    }
  }

  /// Signaling mesajı gönderir
  Future<void> _sendSignalingMessage({
    required String roomId,
    required SignalingType type,
    required Map<String, dynamic> data,
  }) async {
    try {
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

      final signalingRef = _database.ref(
        RealtimeDbPaths.webrtcSignaling(roomId)
      ).child(messageId);

      await signalingRef.set(message.toMap());

      // Mesajı 30 saniye sonra sil
      Timer(const Duration(seconds: 30), () {
        signalingRef.remove();
      });

    } catch (e) {
      print('Signaling mesaj gönderme hatası: $e');
    }
  }

  /// Signaling mesajlarını dinler
  Future<void> _startListeningToSignaling(String roomId) async {
    try {
      final signalingRef = _database.ref(
        RealtimeDbPaths.webrtcSignaling(roomId)
      );

      _subscriptions['signaling_$roomId'] = signalingRef.onChildAdded.listen(
        (event) {
          final data = event.snapshot.value;
          if (data != null && data is Map) {
            final message = SignalingMessage.fromMap(
              Map<String, dynamic>.from(data)
            );
            _handleSignalingMessage(message);
          }
        },
        onError: (error) {
          print('Signaling dinleme hatası: $error');
        },
      );

    } catch (e) {
      print('Signaling dinleme başlatma hatası: $e');
    }
  }

  /// Signaling mesajını işler
  Future<void> _handleSignalingMessage(SignalingMessage message) async {
    try {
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
          await _handleLeave(message);
          break;
        case SignalingType.mediaToggle:
          await _handleMediaToggle(message);
          break;
        default:
          break;
      }
    } catch (e) {
      print('Signaling mesaj işleme hatası: $e');
    }
  }

  Future<void> _handleOffer(SignalingMessage message) async {
    // Offer handling implementation
  }

  Future<void> _handleAnswer(SignalingMessage message) async {
    // Answer handling implementation
  }

  Future<void> _handleIceCandidate(SignalingMessage message) async {
    // ICE candidate handling implementation
  }

  Future<void> _handleJoin(SignalingMessage message) async {
    // Join handling implementation
  }

  Future<void> _handleLeave(SignalingMessage message) async {
    // Leave handling implementation
  }

  Future<void> _handleMediaToggle(SignalingMessage message) async {
    // Media toggle handling implementation
  }

  // ─── INCOMING CALLS ────────────────────────────────────────────────────────

  /// Gelen aramaları dinler
  Future<void> _startListeningForIncomingCalls() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      // Kullanıcıya gelen aramaları dinle
      final incomingCallsRef = _database.ref('incoming_calls/${user.uid}');

      _subscriptions['incoming_calls'] = incomingCallsRef.onChildAdded.listen(
        (event) {
          final data = event.snapshot.value;
          if (data != null && data is Map) {
            final callSession = CallSession.fromMap(
              Map<String, dynamic>.from(data)
            );
            
            final updatedIncomingCalls = List<CallSession>.from(state.incomingCalls);
            updatedIncomingCalls.add(callSession);

            state = state.copyWith(
              incomingCalls: updatedIncomingCalls,
              lastUpdated: DateTime.now(),
            );
          }
        },
        onError: (error) {
          print('Gelen arama dinleme hatası: $error');
        },
      );

    } catch (e) {
      print('Gelen arama dinleme başlatma hatası: $e');
    }
  }

  /// Katılımcılara bildirim gönderir
  Future<void> _notifyParticipants(CallSession callSession) async {
    try {
      for (final participantId in callSession.participants) {
        if (participantId != callSession.callerId) {
          final notificationRef = _database.ref('incoming_calls/$participantId/${callSession.id}');
          await notificationRef.set(callSession.toMap());
        }
      }
    } catch (e) {
      print('Katılımcı bildirim hatası: $e');
    }
  }

  // ─── CLEANUP ────────────────────────────────────────────────────────────────

  /// Kaynakları temizler
  Future<void> _cleanup() async {
    try {
      // Peer connections'ları kapat
      await _peerConnection?.close();
      _peerConnection = null;

      for (final pc in _peerConnections.values) {
        await pc.close();
      }
      _peerConnections.clear();

      // Stream'leri durdur
      await state.localStream?.dispose();

      for (final stream in state.remoteStreams.values) {
        await stream.dispose();
      }

      // Subscriptions'ları iptal et
      for (final subscription in _subscriptions.values) {
        await subscription.cancel();
      }
      _subscriptions.clear();

    } catch (e) {
      print('Cleanup hatası: $e');
    }
  }

  /// Hata durumunu temizler
  void clearError() {
    state = state.copyWith(error: null);
  }

  /// Debug bilgilerini getirir
  Map<String, dynamic> getDebugInfo() {
    return {
      'isInCall': state.isInCall,
      'connectionState': state.connectionState.name,
      'participantCount': state.participantCount,
      'isVideoEnabled': state.isVideoEnabled,
      'isAudioEnabled': state.isAudioEnabled,
      'isScreenSharing': state.isScreenSharing,
      'hasIncomingCalls': state.hasIncomingCalls,
      'incomingCallCount': state.incomingCalls.length,
      'isLoading': state.isLoading,
      'error': state.error,
      'lastUpdated': state.lastUpdated?.toIso8601String(),
    };
  }
}

// Providers
final webrtcControllerProvider = 
    NotifierProvider<WebRTCController, WebRTCState>(WebRTCController.new);

// Helper providers
final currentCallProvider = Provider<CallSession?>((ref) {
  return ref.watch(webrtcControllerProvider).currentCall;
});

final isInCallProvider = Provider<bool>((ref) {
  return ref.watch(webrtcControllerProvider).isInCall;
});

final connectionStateProvider = Provider<CallState>((ref) {
  return ref.watch(webrtcControllerProvider).connectionState;
});

final incomingCallsProvider = Provider<List<CallSession>>((ref) {
  return ref.watch(webrtcControllerProvider).incomingCalls;
});

final localRendererProvider = Provider<RTCVideoRenderer?>((ref) {
  return ref.watch(webrtcControllerProvider).localRenderer;
});

final remoteRendererProvider = Provider<RTCVideoRenderer?>((ref) {
  return ref.watch(webrtcControllerProvider).remoteRenderer;
});