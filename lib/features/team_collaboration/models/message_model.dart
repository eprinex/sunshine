import 'package:cloud_firestore/cloud_firestore.dart';

enum MessageType {
  text,
  file,
  image,
  video,
  audio,
  drawing,
  system,
}

enum ChannelType {
  team,
  project,
  direct,
  group,
}

class MessageModel {
  final String id;
  final String channelId;
  final String senderId;
  final String senderName;
  final String? senderPhotoUrl;
  final String content;
  final MessageType type;
  final String? replyToId;
  final MessageModel? replyToMessage;
  final List<String> fileUrls;
  final Map<String, dynamic> metadata;
  final bool isEdited;
  final DateTime? editedAt;
  final DateTime createdAt;
  final List<String> readBy;
  final Map<String, dynamic> reactions;

  const MessageModel({
    required this.id,
    required this.channelId,
    required this.senderId,
    required this.senderName,
    this.senderPhotoUrl,
    required this.content,
    this.type = MessageType.text,
    this.replyToId,
    this.replyToMessage,
    this.fileUrls = const [],
    this.metadata = const {},
    this.isEdited = false,
    this.editedAt,
    required this.createdAt,
    this.readBy = const [],
    this.reactions = const {},
  });

  factory MessageModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return MessageModel(
      id: doc.id,
      channelId: data['channelId'] ?? '',
      senderId: data['senderId'] ?? '',
      senderName: data['senderName'] ?? '',
      senderPhotoUrl: data['senderPhotoUrl'],
      content: data['content'] ?? '',
      type: MessageType.values.firstWhere(
        (e) => e.name == data['type'],
        orElse: () => MessageType.text,
      ),
      replyToId: data['replyToId'],
      fileUrls: List<String>.from(data['fileUrls'] ?? []),
      metadata: Map<String, dynamic>.from(data['metadata'] ?? {}),
      isEdited: data['isEdited'] ?? false,
      editedAt: data['editedAt'] != null
          ? (data['editedAt'] as Timestamp).toDate()
          : null,
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now(),
      readBy: List<String>.from(data['readBy'] ?? []),
      reactions: Map<String, dynamic>.from(data['reactions'] ?? {}),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'channelId': channelId,
      'senderId': senderId,
      'senderName': senderName,
      'senderPhotoUrl': senderPhotoUrl,
      'content': content,
      'type': type.name,
      'replyToId': replyToId,
      'fileUrls': fileUrls,
      'metadata': metadata,
      'isEdited': isEdited,
      'editedAt': editedAt != null ? Timestamp.fromDate(editedAt!) : null,
      'createdAt': Timestamp.fromDate(createdAt),
      'readBy': readBy,
      'reactions': reactions,
    };
  }

  MessageModel copyWith({
    String? id,
    String? channelId,
    String? senderId,
    String? senderName,
    String? senderPhotoUrl,
    String? content,
    MessageType? type,
    String? replyToId,
    MessageModel? replyToMessage,
    List<String>? fileUrls,
    Map<String, dynamic>? metadata,
    bool? isEdited,
    DateTime? editedAt,
    DateTime? createdAt,
    List<String>? readBy,
    Map<String, dynamic>? reactions,
  }) {
    return MessageModel(
      id: id ?? this.id,
      channelId: channelId ?? this.channelId,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      senderPhotoUrl: senderPhotoUrl ?? this.senderPhotoUrl,
      content: content ?? this.content,
      type: type ?? this.type,
      replyToId: replyToId ?? this.replyToId,
      replyToMessage: replyToMessage ?? this.replyToMessage,
      fileUrls: fileUrls ?? this.fileUrls,
      metadata: metadata ?? this.metadata,
      isEdited: isEdited ?? this.isEdited,
      editedAt: editedAt ?? this.editedAt,
      createdAt: createdAt ?? this.createdAt,
      readBy: readBy ?? this.readBy,
      reactions: reactions ?? this.reactions,
    );
  }

  // Helper methods
  bool get hasFiles => fileUrls.isNotEmpty;
  bool get isReply => replyToId != null;
  bool get hasReactions => reactions.isNotEmpty;
  bool isReadBy(String userId) => readBy.contains(userId);
  int getReactionCount(String emoji) => reactions[emoji] as int? ?? 0;
}

class ChannelModel {
  final String id;
  final String name;
  final ChannelType type;
  final String createdBy;
  final List<String> participants;
  final String? teamId;
  final String? projectId;
  final String? description;
  final bool isPrivate;
  final Map<String, dynamic> settings;
  final DateTime createdAt;
  final DateTime updatedAt;
  final MessageModel? lastMessage;
  final int unreadCount;
  final Map<String, DateTime> lastReadBy;

  const ChannelModel({
    required this.id,
    required this.name,
    required this.type,
    required this.createdBy,
    required this.participants,
    this.teamId,
    this.projectId,
    this.description,
    this.isPrivate = false,
    this.settings = const {},
    required this.createdAt,
    required this.updatedAt,
    this.lastMessage,
    this.unreadCount = 0,
    this.lastReadBy = const {},
  });

  factory ChannelModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ChannelModel(
      id: doc.id,
      name: data['name'] ?? '',
      type: ChannelType.values.firstWhere(
        (e) => e.name == data['type'],
        orElse: () => ChannelType.group,
      ),
      createdBy: data['createdBy'] ?? '',
      participants: List<String>.from(data['participants'] ?? []),
      teamId: data['teamId'],
      projectId: data['projectId'],
      description: data['description'],
      isPrivate: data['isPrivate'] ?? false,
      settings: Map<String, dynamic>.from(data['settings'] ?? {}),
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now(),
      updatedAt: data['updatedAt'] != null ? (data['updatedAt'] as Timestamp).toDate() : DateTime.now(),
      unreadCount: data['unreadCount'] ?? 0,
      lastReadBy: (data['lastReadBy'] as Map<String, dynamic>?)?.map(
        (key, value) => MapEntry(key, value != null ? (value as Timestamp).toDate() : DateTime.now()),
      ) ?? {},
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'type': type.name,
      'createdBy': createdBy,
      'participants': participants,
      'teamId': teamId,
      'projectId': projectId,
      'description': description,
      'isPrivate': isPrivate,
      'settings': settings,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'unreadCount': unreadCount,
      'lastReadBy': lastReadBy.map(
        (key, value) => MapEntry(key, Timestamp.fromDate(value)),
      ),
    };
  }

  ChannelModel copyWith({
    String? id,
    String? name,
    ChannelType? type,
    String? createdBy,
    List<String>? participants,
    String? teamId,
    String? projectId,
    String? description,
    bool? isPrivate,
    Map<String, dynamic>? settings,
    DateTime? createdAt,
    DateTime? updatedAt,
    MessageModel? lastMessage,
    int? unreadCount,
    Map<String, DateTime>? lastReadBy,
  }) {
    return ChannelModel(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      createdBy: createdBy ?? this.createdBy,
      participants: participants ?? this.participants,
      teamId: teamId ?? this.teamId,
      projectId: projectId ?? this.projectId,
      description: description ?? this.description,
      isPrivate: isPrivate ?? this.isPrivate,
      settings: settings ?? this.settings,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastMessage: lastMessage ?? this.lastMessage,
      unreadCount: unreadCount ?? this.unreadCount,
      lastReadBy: lastReadBy ?? this.lastReadBy,
    );
  }

  // Helper methods
  bool get isDirect => type == ChannelType.direct;
  bool get isGroup => type == ChannelType.group;
  bool get isTeamChannel => type == ChannelType.team;
  bool get isProjectChannel => type == ChannelType.project;
  bool hasParticipant(String userId) => participants.contains(userId);
  DateTime? getLastReadTime(String userId) => lastReadBy[userId];
}

class TypingIndicator {
  final String userId;
  final String userName;
  final String channelId;
  final DateTime timestamp;

  const TypingIndicator({
    required this.userId,
    required this.userName,
    required this.channelId,
    required this.timestamp,
  });

  factory TypingIndicator.fromMap(Map<String, dynamic> map) {
    return TypingIndicator(
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? '',
      channelId: map['channelId'] ?? '',
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] ?? 0),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userName': userName,
      'channelId': channelId,
      'timestamp': timestamp.millisecondsSinceEpoch,
    };
  }

  bool get isExpired => DateTime.now().difference(timestamp).inSeconds > 5;
}