/// Firebase veri yapıları ve schema tanımları
/// Realtime Database, Firestore ve Storage organizasyonu
class FirebaseSchema {
  
  // Getter'lar - static sınıflara erişim için
  static RealtimeDbPaths get realtimeDbPaths => RealtimeDbPaths();
  static RealtimeDbStructures get realtimeDbStructures => RealtimeDbStructures();
  static FirestorePaths get firestorePaths => FirestorePaths();
  static FirestoreStructures get firestoreStructures => FirestoreStructures();
  static StoragePaths get storagePaths => StoragePaths();
  static StorageMetadata get storageMetadata => StorageMetadata();
  static SecurityHelpers get securityHelpers => SecurityHelpers();
  static IndexRequirements get indexRequirements => IndexRequirements();
  static CacheConfig get cacheConfig => CacheConfig();
}

// ─── REALTIME DATABASE SCHEMA ──────────────────────────────────────────────

/// Realtime Database path'leri
class RealtimeDbPaths {
    // Presence tracking
    static String userPresence(String userId) => 'presence/$userId';
    static String projectActiveUsers(String projectId) => 'projects/$projectId/activeUsers';
    static String teamActiveMembers(String teamId) => 'teams/$teamId/activeMembers';
    
    // Drawing sync
    static String drawingActiveUsers(String drawingId) => 'drawings/$drawingId/activeUsers';
    static String drawingLiveChanges(String drawingId) => 'drawings/$drawingId/liveChanges';
    static String drawingCursors(String drawingId) => 'drawings/$drawingId/cursors';
    
    // WebRTC signaling
    static String webrtcSignaling(String roomId) => 'webrtc/signaling/$roomId';
    static String webrtcRooms(String roomId) => 'webrtc/rooms/$roomId';
    static String webrtcParticipants(String roomId) => 'webrtc/rooms/$roomId/participants';
    
    // Connection info
    static const String connectionInfo = '.info/connected';
    static const String serverTimeOffset = '.info/serverTimeOffset';
    
    // Test endpoints
    static String pingTest(String userId) => 'test/ping/$userId';
}

/// Realtime Database veri yapıları
class RealtimeDbStructures {
    
    /// Global user presence structure
    static Map<String, dynamic> userPresence({
      required String displayName,
      String? photoUrl,
      required String status,
      dynamic lastSeen, // int (client ms) veya ServerValue.timestamp (Map)
    }) => {
      'displayName': displayName,
      'photoUrl': photoUrl,
      'status': status,
      'lastSeen': lastSeen ?? ServerValue.timestamp,
    };
    
    /// Project active user structure
    static Map<String, dynamic> projectActiveUser({
      required String displayName,
      String? photoUrl,
      required String status,
      dynamic lastSeen, // int (client ms) veya ServerValue.timestamp (Map)
      String? currentFile,
      String? currentLayer,
      Map<String, dynamic>? cursorPosition,
      required String projectId,
    }) => {
      'displayName': displayName,
      'photoUrl': photoUrl,
      'status': status,
      'lastSeen': lastSeen ?? ServerValue.timestamp,
      'currentFile': currentFile,
      'currentLayer': currentLayer,
      'cursorPosition': cursorPosition,
      'projectId': projectId,
    };
    
    /// Drawing live change structure
    static Map<String, dynamic> drawingChange({
      required String id,
      required String drawingId,
      required String userId,
      required String changeType, // add, update, delete, transform
      required Map<String, dynamic> changeData,
      required int timestamp,
      String? layerId,
      Map<String, dynamic>? metadata,
    }) => {
      'id': id,
      'drawingId': drawingId,
      'userId': userId,
      'changeType': changeType,
      'changeData': changeData,
      'timestamp': timestamp,
      'layerId': layerId,
      'metadata': metadata,
    };
    
    /// WebRTC signaling message structure
    static Map<String, dynamic> signalingMessage({
      required String senderId,
      required String type, // offer, answer, ice-candidate, join, leave
      required Map<String, dynamic> data,
      required int timestamp,
    }) => {
      'senderId': senderId,
      'type': type,
      'data': data,
      'timestamp': timestamp,
    };
    
    /// WebRTC room participant structure
    static Map<String, dynamic> webrtcParticipant({
      required String displayName,
      String? photoUrl,
      required int joinedAt,
      bool? isVideoEnabled,
      bool? isAudioEnabled,
    }) => {
      'displayName': displayName,
      'photoUrl': photoUrl,
      'joinedAt': joinedAt,
      'isVideoEnabled': isVideoEnabled ?? true,
      'isAudioEnabled': isAudioEnabled ?? true,
    };
}

// ─── FIRESTORE COLLECTIONS ─────────────────────────────────────────────────

/// Firestore collection path'leri
class FirestorePaths {
    // User management
    static const String users = 'users';
    static const String userClaims = 'user_claims';
    
    // Team management
    static const String teams = 'teams';
    static String teamMembers(String teamId) => 'teams/$teamId/members';
    
    // Project management
    static const String projects = 'projects';
    static String projectTasks(String projectId) => 'projects/$projectId/tasks';
    static String projectMilestones(String projectId) => 'projects/$projectId/milestones';
    
    // Drawing management
    static const String drawings = 'drawings';
    static String drawingLayers(String drawingId) => 'drawings/$drawingId/layers';
    static String drawingElements(String drawingId) => 'drawings/$drawingId/elements';
    static String drawingHistory(String drawingId) => 'drawings/$drawingId/history';
    
    // Communication
    static const String channels = 'channels';
    static const String messages = 'messages';
    static String channelMessages(String channelId) => 'channels/$channelId/messages';
    
    // File management
    static const String files = 'files';
    static String projectFiles(String projectId) => 'projects/$projectId/files';
    
    // Audit and logging
    static const String auditLogs = 'audit_logs';
    static String teamAuditLogs(String teamId) => 'teams/$teamId/audit_logs';
    
    // Templates
    static const String templates = 'templates';
    static const String templateCategories = 'template_categories';
    
    // Notifications
    static const String notifications = 'notifications';
    static String userNotifications(String userId) => 'users/$userId/notifications';
    
    // Shared projects (existing)
    static const String sharedProjects = 'shared_projects';
    static const String userBackups = 'user_backups';
}

/// Firestore document yapıları
class FirestoreStructures {
    
    /// User document structure
    static Map<String, dynamic> user({
      required String uid,
      required String displayName,
      required String email,
      String? photoUrl,
      String? department,
      List<String>? skills,
      Map<String, dynamic>? preferences,
      required DateTime createdAt,
      required DateTime updatedAt,
    }) => {
      'uid': uid,
      'displayName': displayName,
      'email': email,
      'photoUrl': photoUrl,
      'department': department,
      'skills': skills ?? [],
      'preferences': preferences ?? {},
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
    
    /// Team document structure
    static Map<String, dynamic> team({
      required String id,
      required String name,
      required String department,
      required String teamCaptainId,
      required List<String> adminIds,
      required List<String> memberIds,
      String? description,
      Map<String, dynamic>? settings,
      Map<String, dynamic>? metadata,
      required DateTime createdAt,
      required DateTime updatedAt,
    }) => {
      'id': id,
      'name': name,
      'department': department,
      'teamCaptainId': teamCaptainId,
      'adminIds': adminIds,
      'memberIds': memberIds,
      'description': description,
      'settings': settings ?? {},
      'metadata': metadata ?? {},
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
    
    /// Project document structure
    static Map<String, dynamic> project({
      required String id,
      required String name,
      required String teamId,
      required String createdBy,
      String? description,
      String? status, // active, completed, archived, paused
      DateTime? startDate,
      DateTime? endDate,
      List<String>? tags,
      Map<String, dynamic>? settings,
      Map<String, dynamic>? metadata,
      required DateTime createdAt,
      required DateTime updatedAt,
    }) => {
      'id': id,
      'name': name,
      'teamId': teamId,
      'createdBy': createdBy,
      'description': description,
      'status': status ?? 'active',
      'startDate': startDate,
      'endDate': endDate,
      'tags': tags ?? [],
      'settings': settings ?? {},
      'metadata': metadata ?? {},
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
    
    /// Drawing document structure
    static Map<String, dynamic> drawing({
      required String id,
      required String name,
      required String projectId,
      required String createdBy,
      String? description,
      String? type, // 2d, 3d, mixed
      bool? isFrozen,
      String? frozenBy,
      DateTime? frozenAt,
      Map<String, dynamic>? canvasSettings,
      Map<String, dynamic>? viewSettings,
      List<String>? layerIds,
      Map<String, dynamic>? metadata,
      required DateTime createdAt,
      required DateTime updatedAt,
    }) => {
      'id': id,
      'name': name,
      'projectId': projectId,
      'createdBy': createdBy,
      'description': description,
      'type': type ?? '2d',
      'isFrozen': isFrozen ?? false,
      'frozenBy': frozenBy,
      'frozenAt': frozenAt,
      'canvasSettings': canvasSettings ?? {},
      'viewSettings': viewSettings ?? {},
      'layerIds': layerIds ?? [],
      'metadata': metadata ?? {},
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
    
    /// Channel document structure
    static Map<String, dynamic> channel({
      required String id,
      required String name,
      required String type, // team, project, direct, group
      required String createdBy,
      required List<String> participants,
      String? teamId,
      String? projectId,
      String? description,
      bool? isPrivate,
      Map<String, dynamic>? settings,
      required DateTime createdAt,
      required DateTime updatedAt,
    }) => {
      'id': id,
      'name': name,
      'type': type,
      'createdBy': createdBy,
      'participants': participants,
      'teamId': teamId,
      'projectId': projectId,
      'description': description,
      'isPrivate': isPrivate ?? false,
      'settings': settings ?? {},
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
    
    /// Message document structure
    static Map<String, dynamic> message({
      required String id,
      required String channelId,
      required String senderId,
      required String content,
      String? type, // text, file, image, video, audio, drawing
      String? replyToId,
      List<String>? fileUrls,
      Map<String, dynamic>? metadata,
      bool? isEdited,
      DateTime? editedAt,
      required DateTime createdAt,
    }) => {
      'id': id,
      'channelId': channelId,
      'senderId': senderId,
      'content': content,
      'type': type ?? 'text',
      'replyToId': replyToId,
      'fileUrls': fileUrls ?? [],
      'metadata': metadata ?? {},
      'isEdited': isEdited ?? false,
      'editedAt': editedAt,
      'createdAt': createdAt,
    };
    
    /// Audit log document structure
    static Map<String, dynamic> auditLog({
      required String id,
      required String action,
      required String userId,
      String? teamId,
      String? projectId,
      String? targetId,
      String? targetType,
      required Map<String, dynamic> details,
      String? ipAddress,
      String? userAgent,
      required DateTime timestamp,
    }) => {
      'id': id,
      'action': action,
      'userId': userId,
      'teamId': teamId,
      'projectId': projectId,
      'targetId': targetId,
      'targetType': targetType,
      'details': details,
      'ipAddress': ipAddress,
      'userAgent': userAgent,
      'timestamp': timestamp,
    };
}

// ─── FIREBASE STORAGE ORGANIZATION ─────────────────────────────────────────

/// Storage bucket path'leri
class StoragePaths {
    // User content
    static String userAvatar(String userId) => 'users/$userId/avatar';
    static String userFiles(String userId) => 'users/$userId/files';
    
    // Team content
    static String teamLogo(String teamId) => 'teams/$teamId/logo';
    static String teamFiles(String teamId) => 'teams/$teamId/files';
    
    // Project content
    static String projectFiles(String projectId) => 'projects/$projectId/files';
    static String projectImages(String projectId) => 'projects/$projectId/images';
    static String projectVideos(String projectId) => 'projects/$projectId/videos';
    static String projectDocuments(String projectId) => 'projects/$projectId/documents';
    
    // Drawing content
    static String drawingExports(String drawingId) => 'drawings/$drawingId/exports';
    static String drawingThumbnails(String drawingId) => 'drawings/$drawingId/thumbnails';
    static String drawingAssets(String drawingId) => 'drawings/$drawingId/assets';
    
    // Template content
    static String templates() => 'templates';
    static String templateThumbnails() => 'templates/thumbnails';
    static String templateAssets() => 'templates/assets';
    
    // Message attachments
    static String messageAttachments(String channelId) => 'messages/$channelId/attachments';
    
    // Temporary uploads
    static String tempUploads(String userId) => 'temp/$userId';
    
    // Backup content
    static String backups(String userId) => 'backups/$userId';
}

/// Storage metadata yapıları
class StorageMetadata {
    
    /// File metadata structure
    static Map<String, String> fileMetadata({
      required String uploadedBy,
      required String originalName,
      required String mimeType,
      String? description,
      String? projectId,
      String? teamId,
      Map<String, String>? customMetadata,
    }) => {
      'uploadedBy': uploadedBy,
      'originalName': originalName,
      'mimeType': mimeType,
      'description': description ?? '',
      'projectId': projectId ?? '',
      'teamId': teamId ?? '',
      'uploadedAt': DateTime.now().toIso8601String(),
      ...?customMetadata,
    };
    
    /// Image metadata structure
    static Map<String, String> imageMetadata({
      required String uploadedBy,
      required String originalName,
      String? width,
      String? height,
      String? format,
      String? description,
      String? projectId,
      String? teamId,
    }) => {
      'uploadedBy': uploadedBy,
      'originalName': originalName,
      'mimeType': 'image/$format',
      'width': width ?? '',
      'height': height ?? '',
      'format': format ?? '',
      'description': description ?? '',
      'projectId': projectId ?? '',
      'teamId': teamId ?? '',
      'uploadedAt': DateTime.now().toIso8601String(),
    };
    
    /// Video metadata structure
    static Map<String, String> videoMetadata({
      required String uploadedBy,
      required String originalName,
      String? duration,
      String? resolution,
      String? format,
      String? description,
      String? projectId,
      String? teamId,
    }) => {
      'uploadedBy': uploadedBy,
      'originalName': originalName,
      'mimeType': 'video/$format',
      'duration': duration ?? '',
      'resolution': resolution ?? '',
      'format': format ?? '',
      'description': description ?? '',
      'projectId': projectId ?? '',
      'teamId': teamId ?? '',
      'uploadedAt': DateTime.now().toIso8601String(),
    };
}

// ─── SECURITY RULES HELPERS ────────────────────────────────────────────────

/// Security rule helper functions
class SecurityHelpers {
    
    /// Team member check paths
    static String teamMemberCheck(String teamId) => 'teams/$teamId';
    
    /// Project access check paths
    static String projectAccessCheck(String projectId) => 'projects/$projectId';
    
    /// Drawing access check paths
    static String drawingAccessCheck(String drawingId) => 'drawings/$drawingId';
    
    /// Channel participant check paths
    static String channelParticipantCheck(String channelId) => 'channels/$channelId';
}

// ─── INDEXES AND QUERIES ───────────────────────────────────────────────────

/// Firestore index requirements
class IndexRequirements {
    
    /// Teams collection indexes
    static const List<Map<String, dynamic>> teamsIndexes = [
      {
        'collection': 'teams',
        'fields': [
          {'field': 'teamCaptainId', 'order': 'ASCENDING'},
          {'field': 'createdAt', 'order': 'DESCENDING'},
        ]
      },
      {
        'collection': 'teams',
        'fields': [
          {'field': 'department', 'order': 'ASCENDING'},
          {'field': 'createdAt', 'order': 'DESCENDING'},
        ]
      },
    ];
    
    /// Projects collection indexes
    static const List<Map<String, dynamic>> projectsIndexes = [
      {
        'collection': 'projects',
        'fields': [
          {'field': 'teamId', 'order': 'ASCENDING'},
          {'field': 'status', 'order': 'ASCENDING'},
          {'field': 'updatedAt', 'order': 'DESCENDING'},
        ]
      },
      {
        'collection': 'projects',
        'fields': [
          {'field': 'createdBy', 'order': 'ASCENDING'},
          {'field': 'createdAt', 'order': 'DESCENDING'},
        ]
      },
    ];
    
    /// Messages collection indexes
    static const List<Map<String, dynamic>> messagesIndexes = [
      {
        'collection': 'messages',
        'fields': [
          {'field': 'channelId', 'order': 'ASCENDING'},
          {'field': 'createdAt', 'order': 'DESCENDING'},
        ]
      },
      {
        'collection': 'messages',
        'fields': [
          {'field': 'senderId', 'order': 'ASCENDING'},
          {'field': 'createdAt', 'order': 'DESCENDING'},
        ]
      },
    ];
    
    /// Audit logs collection indexes
    static const List<Map<String, dynamic>> auditLogsIndexes = [
      {
        'collection': 'audit_logs',
        'fields': [
          {'field': 'teamId', 'order': 'ASCENDING'},
          {'field': 'timestamp', 'order': 'DESCENDING'},
        ]
      },
      {
        'collection': 'audit_logs',
        'fields': [
          {'field': 'userId', 'order': 'ASCENDING'},
          {'field': 'action', 'order': 'ASCENDING'},
          {'field': 'timestamp', 'order': 'DESCENDING'},
        ]
      },
    ];
}

// ─── PERFORMANCE OPTIMIZATION ──────────────────────────────────────────────

/// Cache configuration
class CacheConfig {
    
    /// Realtime Database cache settings
    static const Map<String, dynamic> realtimeDbCache = {
      'persistenceEnabled': true,
      'cacheSizeBytes': 10000000, // 10MB
      'keepSynced': [
        'presence',
        'projects/*/activeUsers',
        'drawings/*/liveChanges',
      ],
    };
    
    /// Firestore cache settings
    static const Map<String, dynamic> firestoreCache = {
      'persistenceEnabled': true,
      'cacheSizeBytes': 40000000, // 40MB
      'offlineSupport': true,
    };
    
    /// Storage cache settings
    static const Map<String, dynamic> storageCache = {
      'maxCacheSize': 100000000, // 100MB
      'cacheTimeout': 3600, // 1 hour
    };
}