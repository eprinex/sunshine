# Design Document - Firebase Tabanlı Takım İşbirliği Sistemi

## Overview

Bu doküman, Sunshine Life Hub uygulaması için tamamen Firebase tabanlı gelişmiş takım işbirliği ve profesyonel proje yönetimi sisteminin teknik tasarımını detaylandırır. Sistem, milisaniye seviyesinde gerçek zamanlı senkronizasyon, gelişmiş takım hiyerarşisi yönetimi, 2D/3D çizim motoru, WebRTC tabanlı video konferans ve çok kanallı iletişim özellikleri sağlayacaktır.

### Temel Hedefler

- **Tamamen Bulut Tabanlı**: Hiçbir harici sunucu gerektirmeyen Firebase altyapısı
- **Gerçek Zamanlı İşbirliği**: 100ms altı gecikme ile milisaniye seviyesinde senkronizasyon
- **Hiyerarşik Yetki Sistemi**: Team_Captain > Admin > Team_Member yetki yapısı
- **Profesyonel Çizim Motoru**: 2D vektörel ve 3D modelleme araçları
- **Entegre İletişim**: WebRTC video konferans ve çok kanallı mesajlaşma
- **Mevcut Uygulama Entegrasyonu**: Sunshine Life Hub'a seamless entegrasyon

### Sistem Bileşenleri

1. **Team_Management_Module**: Hiyerarşik takım yönetimi
2. **Measure_Design_Engine**: 2D/3D çizim ve tasarım motoru
3. **Firebase_Realtime_Sync**: Milisaniye seviyesinde senkronizasyon
4. **Firebase_WebRTC_System**: Video konferans sistemi
5. **Communication_Hub**: Çok kanallı iletişim merkezi
6. **Measure_Workspace**: AR-GE proje merkezi

## Architecture

### Sistem Mimarisi

```mermaid
graph TB
    subgraph "Flutter Client Layer"
        UI[Material Design 3 UI]
        SM[Riverpod State Management]
        NAV[Navigation Hub Integration]
    end
    
    subgraph "Feature Modules"
        TMM[Team_Management_Module]
        MDE[Measure_Design_Engine]
        CH[Communication_Hub]
        MW[Measure_Workspace]
        WS[Firebase_WebRTC_System]
    end
    
    subgraph "Firebase Services"
        AUTH[Firebase Authentication]
        RTDB[Realtime Database]
        FS[Firestore]
        STORAGE[Firebase Storage]
        CF[Cloud Functions]
        FCM[Cloud Messaging]
        HOSTING[Firebase Hosting]
    end
    
    subgraph "External Integrations"
        WEBRTC[flutter_webrtc]
        GDRIVE[Google Drive Sync]
        EXISTING[Existing App Features]
    end
    
    UI --> SM
    SM --> TMM
    SM --> MDE
    SM --> CH
    SM --> MW
    SM --> WS
    
    TMM --> AUTH
    TMM --> FS
    TMM --> FCM
    
    MDE --> RTDB
    MDE --> FS
    MDE --> STORAGE
    
    CH --> FS
    CH --> STORAGE
    CH --> FCM
    
    MW --> FS
    MW --> RTDB
    MW --> STORAGE
    
    WS --> CF
    WS --> WEBRTC
    WS --> FS
    
    NAV --> EXISTING
    STORAGE --> GDRIVE
```

### Firebase Servisleri Dağılımı

#### Firebase Realtime Database
- **Kullanım Alanı**: Milisaniye seviyesinde gerçek zamanlı senkronizasyon
- **Veri Yapısı**: Çizim değişiklikleri, kullanıcı presence, live activity tracking
- **Performans Hedefi**: <100ms gecikme

#### Firebase Firestore
- **Kullanım Alanı**: Yapılandırılmış veri depolama ve sorgulama
- **Veri Yapısı**: Takım bilgileri, proje metadata, mesajlar, versiyon geçmişi
- **Güvenlik**: Security Rules ile yetki kontrolü

#### Firebase Storage
- **Kullanım Alanı**: Yüksek boyutlu dosya depolama
- **Dosya Türleri**: Çizim dosyaları, PDF'ler, videolar, resimler
- **CDN**: Otomatik CDN dağıtımı ile hızlı erişim

#### Firebase Cloud Functions
- **Kullanım Alanı**: Sunucu tarafı işlemler
- **İşlevler**: WebRTC signaling, çakışma çözümleme, audit logging
- **Tetikleyiciler**: Firestore triggers, HTTP endpoints

#### Firebase Authentication
- **Kullanım Alanı**: Kullanıcı kimlik doğrulama ve yetkilendirme
- **Custom Claims**: Team_Captain, Admin, Team_Member rolleri
- **Entegrasyon**: Mevcut Google Sign-In ile uyumlu

#### Firebase Cloud Messaging (FCM)
- **Kullanım Alanı**: Anlık bildirimler
- **Bildirim Türleri**: Takım davetleri, çizim değişiklikleri, sistem uyarıları

### Feature-Based Architecture

```
lib/features/team_collaboration/
├── controllers/
│   ├── team_management_controller.dart
│   ├── design_engine_controller.dart
│   ├── realtime_sync_controller.dart
│   ├── webrtc_controller.dart
│   └── communication_controller.dart
├── models/
│   ├── team_model.dart
│   ├── user_role_model.dart
│   ├── drawing_model.dart
│   ├── project_model.dart
│   └── message_model.dart
├── services/
│   ├── firebase_realtime_service.dart
│   ├── firebase_webrtc_service.dart
│   ├── team_management_service.dart
│   ├── design_engine_service.dart
│   └── communication_service.dart
├── screens/
│   ├── team_dashboard_screen.dart
│   ├── design_canvas_screen.dart
│   ├── project_workspace_screen.dart
│   └── video_conference_screen.dart
└── widgets/
    ├── team_hierarchy_widget.dart
    ├── drawing_canvas_widget.dart
    ├── realtime_users_widget.dart
    └── chat_interface_widget.dart
```

## Components and Interfaces

### Team_Management_Module

#### TeamManagementController
```dart
class TeamManagementController extends StateNotifier<TeamManagementState> {
  // Takım oluşturma ve yönetimi
  Future<void> createTeam(TeamCreationData data);
  Future<void> assignRole(String userId, UserRole role);
  Future<void> updateTeamHierarchy(String teamId, HierarchyUpdate update);
  
  // Yetki kontrolü
  bool canPerformAction(String userId, TeamAction action);
  Future<void> validateTeamCaptainSelection(String teamId);
}
```

#### TeamModel
```dart
class TeamModel {
  final String id;
  final String name;
  final String department; // Zorunlu alan
  final String teamCaptainId; // Zorunlu alan
  final List<String> adminIds;
  final List<String> memberIds;
  final DateTime createdAt;
  final Map<String, dynamic> metadata;
}
```

### Measure_Design_Engine

#### DesignEngineController
```dart
class DesignEngineController extends StateNotifier<DesignEngineState> {
  // 2D/3D çizim işlemleri
  Future<void> createDrawing(DrawingType type);
  Future<void> updateDrawingElement(String elementId, ElementUpdate update);
  Future<void> add3DModel(Model3D model);
  
  // Canvas kontrolü
  Future<void> freezeCanvas(String teamId); // Team_Captain yetkisi
  Future<void> unfreezeCanvas(String teamId); // Team_Captain yetkisi
  
  // Template işlemleri
  Future<List<Template>> getAvailableTemplates();
  Future<void> applyTemplate(String templateId);
}
```

#### DrawingModel
```dart
class DrawingModel {
  final String id;
  final String projectId;
  final DrawingType type; // 2D, 3D, 360_SCENARIO
  final Map<String, dynamic> elements;
  final List<Layer> layers;
  final CameraSettings cameraSettings;
  final bool isFrozen;
  final String? frozenBy; // Team_Captain ID
  final DateTime lastModified;
  final String lastModifiedBy;
}
```

### Firebase_Realtime_Sync

#### RealtimeSyncController
```dart
class RealtimeSyncController extends StateNotifier<RealtimeSyncState> {
  // Gerçek zamanlı senkronizasyon
  Stream<DrawingUpdate> watchDrawingChanges(String drawingId);
  Future<void> broadcastChange(DrawingChange change);
  
  // Presence tracking
  Stream<List<ActiveUser>> watchActiveUsers(String projectId);
  Future<void> updateUserPresence(UserPresence presence);
  
  // Çakışma çözümleme
  Future<void> resolveConflict(ConflictData conflict);
}
```

### Firebase_WebRTC_System

#### WebRTCController
```dart
class WebRTCController extends StateNotifier<WebRTCState> {
  // Arama işlemleri
  Future<void> initiateCall(String targetUserId, CallType type);
  Future<void> joinRoom(String roomId);
  Future<void> leaveCall();
  
  // Split-screen ve PIP
  Future<void> enableSplitScreen();
  Future<void> enablePictureInPicture();
  
  // Signaling
  Future<void> sendSignalingMessage(SignalingMessage message);
  Stream<SignalingMessage> listenSignalingMessages();
}
```

### Communication_Hub

#### CommunicationController
```dart
class CommunicationController extends StateNotifier<CommunicationState> {
  // Mesajlaşma
  Future<void> sendMessage(String channelId, Message message);
  Stream<List<Message>> watchMessages(String channelId);
  
  // Kanal yönetimi
  Future<void> createChannel(ChannelType type, List<String> participants);
  Future<void> joinChannel(String channelId);
  
  // Dosya paylaşımı
  Future<void> shareFile(String channelId, File file);
  Future<String> uploadLargeFile(File file);
}
```

### Measure_Workspace

#### WorkspaceController
```dart
class WorkspaceController extends StateNotifier<WorkspaceState> {
  // Proje yönetimi
  Future<void> createProject(ProjectData data);
  Future<void> updateProjectMilestone(String projectId, Milestone milestone);
  
  // AR-GE faaliyetleri
  Future<void> createResearchActivity(ResearchActivity activity);
  Future<void> generateProjectReport(String projectId);
  
  // Analiz araçları
  Future<ProjectAnalytics> getProjectAnalytics(String projectId);
}
```

## Data Models

### Core Models

#### UserRole Enum
```dart
enum UserRole {
  teamMember,    // Sadece görüntüleme yetkisi
  admin,         // Çizim/tasarım düzenleme yetkisi
  teamCaptain    // Tüm yetkiler + undo/freeze kontrolü
}
```

#### TeamCreationData
```dart
class TeamCreationData {
  final String name;           // Zorunlu
  final String department;     // Zorunlu
  final String teamCaptainId;  // Zorunlu
  final List<String> adminIds;
  final List<String> memberIds;
  final Map<String, dynamic> settings;
}
```

#### DrawingChange
```dart
class DrawingChange {
  final String id;
  final String drawingId;
  final String userId;
  final ChangeType type;
  final Map<String, dynamic> data;
  final DateTime timestamp;
  final String? parentChangeId; // Undo history için
}
```

#### ActiveUser
```dart
class ActiveUser {
  final String userId;
  final String displayName;
  final UserPresenceStatus status;
  final String? currentFile;
  final String? currentLayer;
  final DateTime lastActivity;
  final Map<String, dynamic> cursorPosition;
}
```

#### SignalingMessage
```dart
class SignalingMessage {
  final String id;
  final String fromUserId;
  final String toUserId;
  final SignalingType type;
  final Map<String, dynamic> payload;
  final DateTime timestamp;
}
```

### Firebase Veri Yapıları

#### Realtime Database Schema
```json
{
  "drawings": {
    "{drawingId}": {
      "activeUsers": {
        "{userId}": {
          "presence": "online|offline",
          "currentLayer": "layerId",
          "cursor": {"x": 100, "y": 200},
          "lastActivity": "timestamp"
        }
      },
      "liveChanges": {
        "{changeId}": {
          "userId": "userId",
          "type": "add|update|delete",
          "elementId": "elementId",
          "data": {},
          "timestamp": "timestamp"
        }
      }
    }
  },
  "webrtc": {
    "signaling": {
      "{roomId}": {
        "{messageId}": {
          "from": "userId",
          "to": "userId",
          "type": "offer|answer|ice-candidate",
          "payload": {},
          "timestamp": "timestamp"
        }
      }
    }
  }
}
```

#### Firestore Collections

##### teams
```json
{
  "id": "teamId",
  "name": "Team Name",
  "department": "Engineering",
  "teamCaptainId": "userId",
  "adminIds": ["userId1", "userId2"],
  "memberIds": ["userId3", "userId4"],
  "createdAt": "timestamp",
  "settings": {
    "allowGuestAccess": false,
    "defaultPermissions": {}
  }
}
```

##### projects
```json
{
  "id": "projectId",
  "teamId": "teamId",
  "name": "Project Name",
  "description": "Project Description",
  "status": "active|completed|archived",
  "milestones": [
    {
      "id": "milestoneId",
      "name": "Milestone Name",
      "dueDate": "timestamp",
      "completed": false
    }
  ],
  "createdAt": "timestamp",
  "lastModified": "timestamp"
}
```

##### drawings
```json
{
  "id": "drawingId",
  "projectId": "projectId",
  "name": "Drawing Name",
  "type": "2D|3D|360_SCENARIO",
  "isFrozen": false,
  "frozenBy": null,
  "frozenAt": null,
  "elements": {
    "elementId": {
      "type": "line|circle|rectangle|3d_model",
      "properties": {},
      "layer": "layerId",
      "createdBy": "userId",
      "createdAt": "timestamp"
    }
  },
  "layers": [
    {
      "id": "layerId",
      "name": "Layer Name",
      "visible": true,
      "locked": false
    }
  ],
  "version": 1,
  "createdAt": "timestamp",
  "lastModified": "timestamp"
}
```

##### messages
```json
{
  "id": "messageId",
  "channelId": "channelId",
  "senderId": "userId",
  "content": "Message content",
  "type": "text|file|system",
  "fileUrl": "storage_url",
  "fileName": "file.pdf",
  "fileSize": 1024000,
  "timestamp": "timestamp",
  "edited": false,
  "editedAt": null
}
```

##### channels
```json
{
  "id": "channelId",
  "name": "Channel Name",
  "type": "team|direct|cross_team",
  "teamId": "teamId",
  "participants": ["userId1", "userId2"],
  "createdBy": "userId",
  "createdAt": "timestamp",
  "lastMessage": {
    "content": "Last message",
    "timestamp": "timestamp",
    "senderId": "userId"
  }
}
```

##### audit_logs
```json
{
  "id": "logId",
  "userId": "userId",
  "action": "freeze_canvas|undo_change|assign_role",
  "targetId": "drawingId|userId|teamId",
  "details": {
    "previousState": {},
    "newState": {},
    "reason": "User provided reason"
  },
  "timestamp": "timestamp",
  "ipAddress": "user_ip"
}
```

## Error Handling

### Hata Kategorileri

#### Network Errors
```dart
class NetworkErrorHandler {
  static Future<T> handleRealtimeError<T>(
    Future<T> Function() operation,
    {int maxRetries = 3}
  ) async {
    for (int i = 0; i < maxRetries; i++) {
      try {
        return await operation();
      } on FirebaseException catch (e) {
        if (e.code == 'network-request-failed') {
          await Future.delayed(Duration(seconds: math.pow(2, i).toInt()));
          continue;
        }
        rethrow;
      }
    }
    throw NetworkException('Max retries exceeded');
  }
}
```

#### Permission Errors
```dart
class PermissionErrorHandler {
  static void handleUnauthorizedAction(String userId, String action) {
    // Log unauthorized attempt
    FirebaseFirestore.instance.collection('audit_logs').add({
      'userId': userId,
      'action': 'unauthorized_attempt',
      'details': {'attemptedAction': action},
      'timestamp': FieldValue.serverTimestamp(),
    });
    
    // Send notification to team captain
    FirebaseMessaging.instance.sendMessage(
      to: teamCaptainToken,
      data: {
        'type': 'security_alert',
        'message': 'Unauthorized action attempted by $userId'
      }
    );
  }
}
```

#### Sync Conflicts
```dart
class ConflictResolutionHandler {
  static Future<void> resolveDrawingConflict(
    DrawingConflict conflict
  ) async {
    // Last-write-wins with timestamp comparison
    final latestChange = conflict.changes
        .reduce((a, b) => a.timestamp.isAfter(b.timestamp) ? a : b);
    
    // Apply latest change and notify users
    await FirebaseFirestore.instance
        .collection('drawings')
        .doc(conflict.drawingId)
        .update(latestChange.data);
    
    // Broadcast conflict resolution
    await FirebaseDatabase.instance
        .ref('drawings/${conflict.drawingId}/conflicts/${conflict.id}')
        .set({
          'resolved': true,
          'resolution': 'last_write_wins',
          'appliedChange': latestChange.id,
          'timestamp': ServerValue.timestamp,
        });
  }
}
```

### Offline Handling
```dart
class OfflineHandler {
  static Future<void> handleOfflineMode() async {
    // Cache critical data locally
    final prefs = await SharedPreferences.getInstance();
    
    // Store pending changes
    final pendingChanges = await getPendingChanges();
    await prefs.setString('pending_changes', jsonEncode(pendingChanges));
    
    // Switch to offline UI mode
    await updateUIState(isOffline: true);
  }
  
  static Future<void> syncPendingChanges() async {
    final prefs = await SharedPreferences.getInstance();
    final pendingChangesJson = prefs.getString('pending_changes');
    
    if (pendingChangesJson != null) {
      final pendingChanges = jsonDecode(pendingChangesJson) as List;
      
      for (final change in pendingChanges) {
        try {
          await applyChangeToFirebase(change);
        } catch (e) {
          // Handle individual sync failures
          await logSyncError(change, e);
        }
      }
      
      await prefs.remove('pending_changes');
    }
  }
}
```

## Testing Strategy

### Unit Testing
- **Controllers**: Riverpod controller logic ve state management
- **Services**: Firebase service wrappers ve business logic
- **Models**: Data model validation ve serialization
- **Utilities**: Helper functions ve utility classes

### Integration Testing
- **Firebase Integration**: Gerçek Firebase servisleri ile entegrasyon testleri
- **WebRTC Testing**: flutter_webrtc paketi ile video/audio call testleri
- **Real-time Sync**: Firebase Realtime Database senkronizasyon testleri
- **File Upload/Download**: Firebase Storage ile dosya transfer testleri

### Widget Testing
- **UI Components**: Custom widget'ların render ve interaction testleri
- **Screen Navigation**: GoRouter ile navigation flow testleri
- **State Updates**: Riverpod state changes ve UI updates testleri

### End-to-End Testing
- **Complete Workflows**: Takım oluşturma → Proje oluşturma → İşbirliği senaryoları
- **Multi-User Scenarios**: Birden fazla kullanıcı ile gerçek zamanlı işbirliği testleri
- **Permission Testing**: Farklı roller ile yetki kontrolü testleri

### Performance Testing
- **Realtime Latency**: <100ms gecikme hedefi doğrulaması
- **Concurrent Users**: Aynı anda birden fazla kullanıcı ile performans testleri
- **Large File Handling**: Yüksek boyutlu dosya transfer performansı
- **Memory Usage**: Uzun süreli kullanım senaryolarında memory leak kontrolü

### Test Configuration
```dart
// Test setup for Firebase emulators
void setupFirebaseEmulators() {
  FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8080);
  FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
  FirebaseStorage.instance.useStorageEmulator('localhost', 9199);
  FirebaseDatabase.instance.useDatabaseEmulator('localhost', 9000);
}

// Mock WebRTC for testing
class MockWebRTCService extends WebRTCService {
  @override
  Future<void> createPeerConnection() async {
    // Mock implementation
  }
}
```

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Team Creation with Automatic Timestamp

*For any* valid team creation data (with required name, department, and team captain), creating a team should result in a team record with an automatically generated timestamp that reflects the creation time.

**Validates: Requirements 1.2**

### Property 2: Admin Permission Enforcement

*For any* user with Admin role and any drawing/design operation (create, update, delete), the system should allow the operation if and only if the user has Admin privileges.

**Validates: Requirements 1.3**

### Property 3: Team Member Read-Only Access

*For any* user with Team_Member role and any system operation, the user should only be able to view drawing changes and bulletins, with all modification operations being denied.

**Validates: Requirements 1.4**

### Property 4: Team Captain Elevated Permissions

*For any* user with Team_Captain role, they should have all Admin permissions plus exclusive access to undo history control and canvas freeze/unfreeze operations.

**Validates: Requirements 1.5**

### Property 5: 360-Degree Scenario Functionality

*For any* valid camera angle and scenario data, the system should correctly create, save, and retrieve 360-degree scenarios with preserved camera settings.

**Validates: Requirements 2.3**

### Property 6: Canvas Freeze Control

*For any* canvas freeze operation initiated by a Team_Captain, the canvas should become locked to all users except the Team_Captain who can unlock it, and all other users should be prevented from making modifications.

**Validates: Requirements 2.4**

### Property 7: Active User Count Accuracy

*For any* set of users actively working on a project, the system should display an accurate count that reflects the actual number of online and active participants.

**Validates: Requirements 3.2**

### Property 8: User Activity Tracking

*For any* user working on a specific file or layer, the system should correctly track and display which user is working on which file/layer in real-time.

**Validates: Requirements 3.3**

### Property 9: Version History Maintenance

*For any* change made to a drawing or project, the system should maintain a complete version history that allows tracking of all modifications over time.

**Validates: Requirements 3.4**

### Property 10: Team Captain Block Undo Authority

*For any* block of changes in the system, a Team_Captain should be able to undo the entire block, and this operation should be properly logged and synchronized.

**Validates: Requirements 3.5**

### Property 11: Team Captain Individual Undo Authority

*For any* individual change in the system, a Team_Captain should be able to undo that specific change without affecting other modifications.

**Validates: Requirements 3.6**

### Property 12: File Upload Integrity

*For any* valid file (image, PDF, or video) uploaded to Firebase Storage, the upload and download process should preserve file integrity and make the file accessible to authorized users.

**Validates: Requirements 4.4, 4.5, 4.6**

### Property 13: Event Notification Delivery

*For any* important system event (team changes, drawing updates, etc.), the Firebase Cloud Messaging system should deliver notifications to all relevant users.

**Validates: Requirements 4.7**

### Property 14: Message Timestamp Accuracy

*For any* message sent through the communication system, it should be stored with an accurate timestamp that reflects when the message was created.

**Validates: Requirements 4.8**

### Property 15: Milestone and Task Tracking

*For any* project milestone or task created in the workspace, the system should correctly track its status, progress, and completion state.

**Validates: Requirements 6.4**

### Property 16: Team Captain Project-Level Authority

*For any* project-level operation, Team_Captain users should have the highest level of authority and be able to perform all project management functions.

**Validates: Requirements 6.7**

### Property 17: Conflict Resolution Algorithm

*For any* conflicting changes that occur simultaneously, the Firebase Cloud Functions conflict resolution algorithm should resolve them consistently and notify affected users.

**Validates: Requirements 7.6**

### Property 18: Security Rule Enforcement for Unauthorized Admin Actions

*For any* unauthorized operation attempted by an Admin user, the Firebase Security Rules should block the operation and trigger appropriate security alerts.

**Validates: Requirements 8.2**

### Property 19: Team Captain Permission Hierarchy

*For any* permission comparison between Team_Captain and Admin roles, Team_Captain permissions should always be at a higher level than Admin permissions.

**Validates: Requirements 8.3**

### Property 20: Comprehensive Audit Logging

*For any* user operation performed in the system, detailed logs should be recorded in Firebase Firestore with complete operation metadata.

**Validates: Requirements 8.4**

### Property 21: Team Captain Special Permission Protection

*For any* attempt to access Team_Captain exclusive functions (undo history control, canvas freeze control), the Firebase Security Rules should only allow access to users with Team_Captain role.

**Validates: Requirements 8.6**

### Property 22: Team Captain Operation Logging and Notification

*For any* Team_Captain operation (undo, freeze, etc.), the system should log the operation in audit logs and send notifications to relevant team members.

**Validates: Requirements 8.7**

Bu design dokümanı, Firebase tabanlı takım işbirliği sisteminin teknik altyapısını, veri modellerini, API tasarımını ve güvenlik modelini detaylandırır. Sistem tamamen bulut tabanlı olarak tasarlanmış olup, mevcut Sunshine Life Hub uygulamasına seamless entegrasyon sağlayacaktır.