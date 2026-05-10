import 'package:flutter_webrtc/flutter_webrtc.dart';

enum CallState {
  idle,
  connecting,
  connected,
  disconnected,
  failed,
}

enum CallType {
  audio,
  video,
}

class CallSession {
  final String id;
  final String roomId;
  final CallType type;
  final String callerId;
  final String callerName;
  final String? callerPhotoUrl;
  final List<String> participants;
  final CallState state;
  final DateTime createdAt;
  final DateTime? connectedAt;
  final DateTime? endedAt;
  final Map<String, dynamic> metadata;

  const CallSession({
    required this.id,
    required this.roomId,
    required this.type,
    required this.callerId,
    required this.callerName,
    this.callerPhotoUrl,
    required this.participants,
    required this.state,
    required this.createdAt,
    this.connectedAt,
    this.endedAt,
    this.metadata = const {},
  });

  factory CallSession.fromMap(Map<String, dynamic> map) {
    return CallSession(
      id: map['id'] ?? '',
      roomId: map['roomId'] ?? '',
      type: CallType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => CallType.video,
      ),
      callerId: map['callerId'] ?? '',
      callerName: map['callerName'] ?? '',
      callerPhotoUrl: map['callerPhotoUrl'],
      participants: List<String>.from(map['participants'] ?? []),
      state: CallState.values.firstWhere(
        (e) => e.name == map['state'],
        orElse: () => CallState.idle,
      ),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] ?? 0),
      connectedAt: map['connectedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['connectedAt'])
          : null,
      endedAt: map['endedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['endedAt'])
          : null,
      metadata: Map<String, dynamic>.from(map['metadata'] ?? {}),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'roomId': roomId,
      'type': type.name,
      'callerId': callerId,
      'callerName': callerName,
      'callerPhotoUrl': callerPhotoUrl,
      'participants': participants,
      'state': state.name,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'connectedAt': connectedAt?.millisecondsSinceEpoch,
      'endedAt': endedAt?.millisecondsSinceEpoch,
      'metadata': metadata,
    };
  }

  CallSession copyWith({
    String? id,
    String? roomId,
    CallType? type,
    String? callerId,
    String? callerName,
    String? callerPhotoUrl,
    List<String>? participants,
    CallState? state,
    DateTime? createdAt,
    DateTime? connectedAt,
    DateTime? endedAt,
    Map<String, dynamic>? metadata,
  }) {
    return CallSession(
      id: id ?? this.id,
      roomId: roomId ?? this.roomId,
      type: type ?? this.type,
      callerId: callerId ?? this.callerId,
      callerName: callerName ?? this.callerName,
      callerPhotoUrl: callerPhotoUrl ?? this.callerPhotoUrl,
      participants: participants ?? this.participants,
      state: state ?? this.state,
      createdAt: createdAt ?? this.createdAt,
      connectedAt: connectedAt ?? this.connectedAt,
      endedAt: endedAt ?? this.endedAt,
      metadata: metadata ?? this.metadata,
    );
  }

  // Helper methods
  bool get isActive => state == CallState.connecting || state == CallState.connected;
  bool get isEnded => state == CallState.disconnected || state == CallState.failed;
  Duration? get duration => connectedAt != null && endedAt != null
      ? endedAt!.difference(connectedAt!)
      : null;
}

class Participant {
  final String userId;
  final String displayName;
  final String? photoUrl;
  final bool isVideoEnabled;
  final bool isAudioEnabled;
  final bool isScreenSharing;
  final RTCVideoRenderer? videoRenderer;
  final DateTime joinedAt;
  final Map<String, dynamic> metadata;

  const Participant({
    required this.userId,
    required this.displayName,
    this.photoUrl,
    this.isVideoEnabled = true,
    this.isAudioEnabled = true,
    this.isScreenSharing = false,
    this.videoRenderer,
    required this.joinedAt,
    this.metadata = const {},
  });

  factory Participant.fromMap(Map<String, dynamic> map) {
    return Participant(
      userId: map['userId'] ?? '',
      displayName: map['displayName'] ?? '',
      photoUrl: map['photoUrl'],
      isVideoEnabled: map['isVideoEnabled'] ?? true,
      isAudioEnabled: map['isAudioEnabled'] ?? true,
      isScreenSharing: map['isScreenSharing'] ?? false,
      joinedAt: DateTime.fromMillisecondsSinceEpoch(map['joinedAt'] ?? 0),
      metadata: Map<String, dynamic>.from(map['metadata'] ?? {}),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'isVideoEnabled': isVideoEnabled,
      'isAudioEnabled': isAudioEnabled,
      'isScreenSharing': isScreenSharing,
      'joinedAt': joinedAt.millisecondsSinceEpoch,
      'metadata': metadata,
    };
  }

  Participant copyWith({
    String? userId,
    String? displayName,
    String? photoUrl,
    bool? isVideoEnabled,
    bool? isAudioEnabled,
    bool? isScreenSharing,
    RTCVideoRenderer? videoRenderer,
    DateTime? joinedAt,
    Map<String, dynamic>? metadata,
  }) {
    return Participant(
      userId: userId ?? this.userId,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      isVideoEnabled: isVideoEnabled ?? this.isVideoEnabled,
      isAudioEnabled: isAudioEnabled ?? this.isAudioEnabled,
      isScreenSharing: isScreenSharing ?? this.isScreenSharing,
      videoRenderer: videoRenderer ?? this.videoRenderer,
      joinedAt: joinedAt ?? this.joinedAt,
      metadata: metadata ?? this.metadata,
    );
  }
}

class SignalingMessage {
  final String id;
  final String senderId;
  final String roomId;
  final SignalingType type;
  final Map<String, dynamic> data;
  final DateTime timestamp;

  const SignalingMessage({
    required this.id,
    required this.senderId,
    required this.roomId,
    required this.type,
    required this.data,
    required this.timestamp,
  });

  factory SignalingMessage.fromMap(Map<String, dynamic> map) {
    return SignalingMessage(
      id: map['id'] ?? '',
      senderId: map['senderId'] ?? '',
      roomId: map['roomId'] ?? '',
      type: SignalingType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => SignalingType.unknown,
      ),
      data: Map<String, dynamic>.from(map['data'] ?? {}),
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] ?? 0),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'senderId': senderId,
      'roomId': roomId,
      'type': type.name,
      'data': data,
      'timestamp': timestamp.millisecondsSinceEpoch,
    };
  }
}

enum SignalingType {
  offer,
  answer,
  iceCandidate,
  join,
  leave,
  mediaToggle,
  unknown,
}

class WebRTCStats {
  final String connectionId;
  final int bytesSent;
  final int bytesReceived;
  final int packetsLost;
  final double jitter;
  final int roundTripTime;
  final String connectionState;
  final DateTime timestamp;

  const WebRTCStats({
    required this.connectionId,
    required this.bytesSent,
    required this.bytesReceived,
    required this.packetsLost,
    required this.jitter,
    required this.roundTripTime,
    required this.connectionState,
    required this.timestamp,
  });

  factory WebRTCStats.fromMap(Map<String, dynamic> map) {
    return WebRTCStats(
      connectionId: map['connectionId'] ?? '',
      bytesSent: map['bytesSent'] ?? 0,
      bytesReceived: map['bytesReceived'] ?? 0,
      packetsLost: map['packetsLost'] ?? 0,
      jitter: (map['jitter'] ?? 0.0).toDouble(),
      roundTripTime: map['roundTripTime'] ?? 0,
      connectionState: map['connectionState'] ?? '',
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] ?? 0),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'connectionId': connectionId,
      'bytesSent': bytesSent,
      'bytesReceived': bytesReceived,
      'packetsLost': packetsLost,
      'jitter': jitter,
      'roundTripTime': roundTripTime,
      'connectionState': connectionState,
      'timestamp': timestamp.millisecondsSinceEpoch,
    };
  }
}