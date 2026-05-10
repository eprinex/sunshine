# Design Document: Google Yedekleme & Senkronizasyon

## Overview

Bu özellik, Google Sign-In ve Google Drive API kullanarak kullanıcıların verilerini bulutta yedeklemelerini ve cihazlar arası senkronize etmelerini sağlar. Riverpod state management ile yönetilen, offline-first yaklaşımla tasarlanmış bir sistemdir.

## Architecture

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                        UI Layer                              │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
│  │ Login Screen │  │Profile Screen│  │ Main Screens │      │
│  └──────────────┘  └──────────────┘  └──────────────┘      │
└─────────────────────────────────────────────────────────────┘
                            │
┌─────────────────────────────────────────────────────────────┐
│                    State Management (Riverpod)               │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
│  │ Auth Provider│  │ Sync Provider│  │ Data Provider│      │
│  └──────────────┘  └──────────────┘  └──────────────┘      │
└─────────────────────────────────────────────────────────────┘
                            │
┌─────────────────────────────────────────────────────────────┐
│                      Service Layer                           │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
│  │Google Auth   │  │Google Drive  │  │ Local Storage│      │
│  │   Service    │  │   Service    │  │   Service    │      │
│  └──────────────┘  └──────────────┘  └──────────────┘      │
└─────────────────────────────────────────────────────────────┘
                            │
┌─────────────────────────────────────────────────────────────┐
│                    External Services                         │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
│  │ Google OAuth │  │ Google Drive │  │ Local SQLite │      │
│  │     2.0      │  │     API      │  │   Database   │      │
│  └──────────────┘  └──────────────┘  └──────────────┘      │
└─────────────────────────────────────────────────────────────┘
```

### Data Flow

1. **Authentication Flow**:
   - User taps "Google ile Giriş Yap"
   - GoogleAuthService initiates OAuth flow
   - User authenticates in browser
   - System receives auth token
   - Token stored in FlutterSecureStorage
   - User profile fetched from Google

2. **Sync Flow (Upload)**:
   - User modifies data locally
   - Change detected by SyncProvider
   - Data queued for upload
   - GoogleDriveService uploads to Drive
   - Local sync status updated

3. **Sync Flow (Download)**:
   - App launches or manual sync triggered
   - GoogleDriveService checks for updates
   - New data downloaded
   - Conflict resolution applied
   - Local database updated
   - UI refreshed

## Components and Interfaces

### 1. GoogleAuthService

```dart
class GoogleAuthService {
  Future<GoogleSignInAccount?> signIn();
  Future<void> signOut();
  Future<bool> isSignedIn();
  Future<GoogleSignInAccount?> getCurrentUser();
  Future<String?> getAccessToken();
}
```

**Responsibilities:**
- Handle Google OAuth 2.0 authentication
- Manage user sessions
- Provide access tokens for API calls

### 2. GoogleDriveService

```dart
class GoogleDriveService {
  Future<void> uploadFile(String fileName, String content);
  Future<String?> downloadFile(String fileName);
  Future<List<DriveFile>> listFiles();
  Future<void> deleteFile(String fileId);
  Future<DriveStorageInfo> getStorageInfo();
}
```

**Responsibilities:**
- Upload/download files to/from Google Drive
- Manage file metadata
- Handle API rate limiting and errors

### 3. SyncService

```dart
class SyncService {
  Future<void> syncUp();
  Future<void> syncDown();
  Future<void> fullSync();
  Stream<SyncStatus> get syncStatusStream;
  Future<void> queueForSync(String dataType, String dataId);
}
```

**Responsibilities:**
- Coordinate sync operations
- Manage sync queue
- Handle conflict resolution
- Emit sync status updates

### 4. LocalStorageService

```dart
class LocalStorageService {
  Future<void> saveData(String key, String data);
  Future<String?> loadData(String key);
  Future<void> deleteData(String key);
  Future<Map<String, dynamic>> getAllData();
  Future<void> markAsSynced(String key);
  Future<List<String>> getUnsyncedKeys();
}
```

**Responsibilities:**
- Store data locally with SQLite
- Track sync status
- Provide offline access

### 5. AuthProvider (Riverpod)

```dart
final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.read(googleAuthServiceProvider));
});

class AuthState {
  final bool isAuthenticated;
  final GoogleUser? user;
  final bool isLoading;
  final String? error;
}
```

### 6. SyncProvider (Riverpod)

```dart
final syncProvider = StateNotifierProvider<SyncNotifier, SyncState>((ref) {
  return SyncNotifier(
    ref.read(syncServiceProvider),
    ref.read(authProvider.notifier),
  );
});

class SyncState {
  final bool isSyncing;
  final DateTime? lastSyncTime;
  final int pendingChanges;
  final SyncError? error;
  final double? progress;
}
```

## Data Models

### GoogleUser

```dart
class GoogleUser {
  final String id;
  final String email;
  final String displayName;
  final String? photoUrl;
  final DateTime signInTime;
}
```

### SyncStatus

```dart
enum SyncStatusType { idle, syncing, success, error }

class SyncStatus {
  final SyncStatusType type;
  final String? message;
  final DateTime timestamp;
  final double? progress;
}
```

### DriveFile

```dart
class DriveFile {
  final String id;
  final String name;
  final DateTime modifiedTime;
  final int size;
  final String mimeType;
}
```

### SyncQueueItem

```dart
class SyncQueueItem {
  final String id;
  final String dataType; // 'project', 'folder', 'annotation'
  final String dataId;
  final DateTime queuedAt;
  final int retryCount;
  final SyncOperation operation; // create, update, delete
}
```

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Authentication Token Persistence
*For any* successful Google sign-in, the authentication token should be securely stored and retrievable on app restart
**Validates: Requirements 1.3, 1.5**

### Property 2: Data Upload Idempotency
*For any* data upload operation, uploading the same data multiple times should result in the same final state on Google Drive
**Validates: Requirements 2.1, 2.2**

### Property 3: Sync Queue Ordering
*For any* sequence of data modifications, the sync queue should maintain chronological order based on modification timestamps
**Validates: Requirements 2.1, 3.3**

### Property 4: Conflict Resolution Consistency
*For any* conflict between local and remote data, the system should always choose the data with the most recent timestamp
**Validates: Requirements 3.3**

### Property 5: Offline Queue Preservation
*For any* changes made while offline, they should remain in the sync queue until successfully uploaded
**Validates: Requirements 6.2, 6.3**

### Property 6: Secure Storage Encryption
*For any* sensitive data (auth tokens, user data), it should be encrypted when stored locally
**Validates: Requirements 7.1, 7.3**

### Property 7: Sync Status Accuracy
*For any* sync operation, the displayed sync status should accurately reflect the current state (syncing, success, error)
**Validates: Requirements 2.3, 3.4, 4.3**

### Property 8: Auto-sync Toggle Behavior
*For any* state of the auto-sync toggle, the system should respect the setting and only sync when appropriate
**Validates: Requirements 8.2, 8.3**

### Property 9: Wi-Fi Only Sync Enforcement
*For any* sync operation when "Wi-Fi only" is enabled, the system should only sync when connected to Wi-Fi
**Validates: Requirements 8.5**

### Property 10: Restore Data Completeness
*For any* restore operation from Google Drive, all backed-up data should be downloaded and restored locally
**Validates: Requirements 9.3, 9.5**

## Error Handling

### Error Types

1. **Network Errors**
   - No internet connection
   - Timeout
   - DNS resolution failure
   - **Handling**: Queue for retry, show offline indicator

2. **Authentication Errors**
   - Token expired
   - Invalid credentials
   - OAuth flow cancelled
   - **Handling**: Prompt re-authentication, clear invalid tokens

3. **API Errors**
   - Rate limit exceeded
   - Quota exceeded
   - Invalid request
   - **Handling**: Exponential backoff, user notification

4. **Storage Errors**
   - Disk full
   - Permission denied
   - Database corruption
   - **Handling**: User notification, fallback to memory storage

5. **Sync Conflicts**
   - Concurrent modifications
   - Data version mismatch
   - **Handling**: Timestamp-based resolution, user notification

### Retry Strategy

```dart
class RetryStrategy {
  static const maxRetries = 3;
  static const baseDelay = Duration(seconds: 2);
  
  static Duration getDelay(int retryCount) {
    return baseDelay * math.pow(2, retryCount);
  }
}
```

## Testing Strategy

### Unit Tests

1. **GoogleAuthService Tests**
   - Test successful sign-in flow
   - Test sign-out clears tokens
   - Test token refresh
   - Test error handling

2. **GoogleDriveService Tests**
   - Test file upload/download
   - Test file listing
   - Test error handling
   - Test rate limiting

3. **SyncService Tests**
   - Test sync queue management
   - Test conflict resolution
   - Test retry logic
   - Test offline behavior

4. **LocalStorageService Tests**
   - Test data persistence
   - Test sync status tracking
   - Test encryption

### Integration Tests

1. **End-to-End Sync Test**
   - Create data locally
   - Verify upload to Drive
   - Modify on another device
   - Verify download and merge

2. **Offline-Online Transition Test**
   - Make changes offline
   - Go online
   - Verify auto-sync

3. **Conflict Resolution Test**
   - Create conflicting changes
   - Verify correct resolution

### Property-Based Tests

1. **Property 1: Token Persistence**
   - Generate random auth tokens
   - Store and retrieve
   - Verify equality

2. **Property 3: Queue Ordering**
   - Generate random modification sequences
   - Verify chronological order in queue

3. **Property 4: Conflict Resolution**
   - Generate random conflicting data with timestamps
   - Verify most recent wins

## Security Considerations

1. **OAuth 2.0 Scopes**
   - Request minimal scopes: `drive.appdata`, `userinfo.profile`, `userinfo.email`
   - Never request full Drive access

2. **Token Storage**
   - Use FlutterSecureStorage for auth tokens
   - Never log tokens
   - Clear tokens on sign-out

3. **Data Encryption**
   - Encrypt sensitive data before upload
   - Use AES-256 encryption
   - Store encryption keys securely

4. **HTTPS Only**
   - All API calls over HTTPS
   - Certificate pinning for production

## Performance Considerations

1. **Batch Operations**
   - Batch multiple changes into single upload
   - Reduce API calls

2. **Incremental Sync**
   - Only sync changed data
   - Use modification timestamps

3. **Background Sync**
   - Use WorkManager for background sync
   - Respect battery optimization

4. **Caching**
   - Cache user profile locally
   - Cache Drive file metadata

## Dependencies

```yaml
dependencies:
  google_sign_in: ^6.1.5
  googleapis: ^11.4.0
  googleapis_auth: ^1.4.1
  flutter_secure_storage: ^9.0.0
  connectivity_plus: ^5.0.2
  workmanager: ^0.5.1
  sqflite: ^2.3.0
  encrypt: ^5.0.3
```

## Implementation Notes

1. **Google Drive App Data Folder**
   - Store all app data in `appDataFolder`
   - Hidden from user in Drive UI
   - Automatically deleted when app uninstalled

2. **File Structure on Drive**
   ```
   appDataFolder/
   ├── projects.json
   ├── folders.json
   ├── annotations/
   │   ├── project_1.json
   │   ├── project_2.json
   └── settings.json
   ```

3. **Sync Frequency**
   - Immediate: On data modification (if online)
   - Periodic: Every 15 minutes (if auto-sync enabled)
   - On app launch: Check for updates

4. **Conflict Resolution Algorithm**
   ```
   if (local.timestamp > remote.timestamp) {
     keep local, upload to remote
   } else if (remote.timestamp > local.timestamp) {
     keep remote, update local
   } else {
     // Same timestamp, compare content hash
     if (local.hash != remote.hash) {
       // Rare case: keep local, add conflict marker
       keep local with conflict flag
     }
   }
   ```
