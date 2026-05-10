# Design Document: Bulut Tabanlı Veri Yönetimi Sistemi

## Overview

Bu tasarım, Sunshine Life Hub uygulaması için kapsamlı bir bulut tabanlı veri yönetimi sistemi oluşturur. Sistem, zorunlu Google Authentication ile başlayarak tüm kullanıcı verilerini Google Drive'da saklar ve yerel depolamayı tamamen elimine eder.

### Temel Hedefler

- **Zorunlu Google Authentication**: Tüm uygulama işlevselliği Google girişi gerektirir
- **Tam Bulut Entegrasyonu**: Tüm veriler (resimler, ölçümler, kanvaslar, projeler, ayarlar) Google Drive'da saklanır
- **Gerçek Zamanlı Senkronizasyon**: Değişiklikler anında buluta senkronize edilir
- **Çevrimdışı Destek**: İnternet bağlantısı olmadığında kuyruk sistemi ile çalışma
- **Veri Bütünlüğü**: Checksum doğrulama ve hata kurtarma mekanizmaları

### Sistem Kapsamı

Sistem aşağıdaki ana bileşenleri içerir:
- Authentication Guard (Kimlik doğrulama koruyucusu)
- Cloud Storage Manager (Bulut depolama yöneticisi)
- Data Sync Engine (Veri senkronizasyon motoru)
- Offline Queue Manager (Çevrimdışı kuyruk yöneticisi)
- Cache Manager (Önbellek yöneticisi)

## Architecture

### Genel Mimari

Sistem, katmanlı bir mimari yaklaşımı benimser:

```mermaid
graph TB
    UI[UI Layer] --> Guard[Authentication Guard]
    Guard --> Core[Core Services Layer]
    Core --> Storage[Cloud Storage Layer]
    Core --> Cache[Cache Layer]
    Core --> Queue[Offline Queue Layer]
    
    subgraph "Core Services"
        DataSync[Data Sync Engine]
        CloudMgr[Cloud Storage Manager]
        CacheMgr[Cache Manager]
        QueueMgr[Offline Queue Manager]
    end
    
    subgraph "External Services"
        GoogleAuth[Google Authentication]
        GoogleDrive[Google Drive API]
        Firebase[Firebase Services]
    end
    
    Core --> GoogleAuth
    Core --> GoogleDrive
    Core --> Firebase
```

### Veri Akış Mimarisi

```mermaid
sequenceDiagram
    participant User
    participant UI
    participant AuthGuard
    participant DataSync
    participant CloudStorage
    participant GoogleDrive
    participant Cache
    participant OfflineQueue

    User->>UI: App Launch
    UI->>AuthGuard: Check Authentication
    AuthGuard->>GoogleDrive: Verify Token
    GoogleDrive-->>AuthGuard: Token Valid
    AuthGuard->>DataSync: Initialize Sync
    DataSync->>CloudStorage: Check Cloud Data
    CloudStorage->>GoogleDrive: List Files
    GoogleDrive-->>CloudStorage: File List
    CloudStorage->>Cache: Load Data
    Cache-->>UI: Display Data
    
    User->>UI: Modify Data
    UI->>DataSync: Data Changed
    DataSync->>OfflineQueue: Queue Change
    DataSync->>CloudStorage: Sync to Cloud
    CloudStorage->>GoogleDrive: Upload Data
    GoogleDrive-->>CloudStorage: Success
    CloudStorage->>Cache: Update Cache
```

## Components and Interfaces

### 1. Authentication Guard

**Sorumluluklar:**
- Uygulama başlangıcında Google kimlik doğrulaması kontrolü
- Tüm uygulama özelliklerine erişim kontrolü
- Token yenileme ve güvenli saklama
- Oturum kapatma işlemleri

**Ana Sınıflar:**
```dart
class AuthenticationGuard {
  Future<bool> isAuthenticated();
  Future<AuthResult> signInWithGoogle();
  Future<void> signOut();
  Future<bool> refreshToken();
  Stream<AuthState> get authStateChanges;
}

class AuthResult {
  final bool success;
  final String? error;
  final GoogleSignInAccount? account;
}

enum AuthState { authenticated, unauthenticated, loading }
```

**Arayüzler:**
- `IAuthenticationService`: Google Auth işlemleri
- `ITokenStorage`: Güvenli token saklama
- `IAuthStateNotifier`: Kimlik doğrulama durumu bildirimleri

### 2. Cloud Storage Manager

**Sorumluluklar:**
- Google Drive API entegrasyonu
- Dosya yükleme/indirme işlemleri
- Klasör yapısı yönetimi
- Metadata ve checksum yönetimi

**Ana Sınıflar:**
```dart
class CloudStorageManager {
  Future<UploadResult> uploadFile(String path, Uint8List data);
  Future<DownloadResult> downloadFile(String path);
  Future<List<CloudFile>> listFiles(String folder);
  Future<bool> deleteFile(String path);
  Future<FolderStructure> createFolderStructure();
}

class CloudFile {
  final String id;
  final String name;
  final String path;
  final DateTime modifiedTime;
  final String checksum;
  final int size;
}

class UploadResult {
  final bool success;
  final String? fileId;
  final String? error;
  final String? checksum;
}
```

**Arayüzler:**
- `ICloudProvider`: Bulut sağlayıcı soyutlaması
- `IFileManager`: Dosya işlemleri
- `IMetadataManager`: Metadata yönetimi

### 3. Data Sync Engine

**Sorumluluklar:**
- Veri değişikliklerini algılama
- Senkronizasyon önceliklerini yönetme
- Çakışma çözümü (conflict resolution)
- Batch işlemler ve optimizasyon

**Ana Sınıflar:**
```dart
class DataSyncEngine {
  Future<SyncResult> syncAll();
  Future<SyncResult> syncData(DataType type, String id);
  Stream<SyncStatus> get syncStatusStream;
  Future<void> resolveSyncConflict(ConflictData conflict);
  Future<void> prioritizeSync(List<SyncItem> items);
}

class SyncResult {
  final bool success;
  final List<SyncError> errors;
  final Duration duration;
  final int itemsProcessed;
}

class SyncItem {
  final String id;
  final DataType type;
  final SyncAction action;
  final DateTime timestamp;
  final Map<String, dynamic> data;
}

enum SyncAction { create, update, delete }
enum DataType { project, image, measurement, canvas, settings }
```

**Arayüzler:**
- `ISyncStrategy`: Senkronizasyon stratejileri
- `IConflictResolver`: Çakışma çözücü
- `ISyncQueue`: Senkronizasyon kuyruğu

### 4. Offline Queue Manager

**Sorumluluklar:**
- Çevrimdışı değişiklikleri kuyruğa alma
- Bağlantı durumu izleme
- Kuyruk önceliklerini yönetme
- Otomatik yeniden deneme mekanizması

**Ana Sınıflar:**
```dart
class OfflineQueueManager {
  Future<void> enqueue(QueueItem item);
  Future<List<QueueItem>> getQueuedItems();
  Future<void> processQueue();
  Stream<QueueStatus> get queueStatusStream;
  Future<void> clearQueue();
}

class QueueItem {
  final String id;
  final QueueAction action;
  final DataType dataType;
  final Map<String, dynamic> data;
  final DateTime timestamp;
  final int retryCount;
  final QueuePriority priority;
}

enum QueueAction { upload, download, delete, update }
enum QueuePriority { high, medium, low }
enum QueueStatus { idle, processing, error }
```

**Arayüzler:**
- `IConnectivityService`: Bağlantı durumu
- `IQueueStorage`: Kuyruk depolama
- `IRetryStrategy`: Yeniden deneme stratejisi

### 5. Cache Manager

**Sorumluluklar:**
- Sık kullanılan verileri bellekte tutma
- Cache invalidation stratejileri
- Memory management ve optimizasyon
- Geçici dosya yönetimi

**Ana Sınıflar:**
```dart
class CacheManager {
  Future<T?> get<T>(String key);
  Future<void> set<T>(String key, T value, Duration? ttl);
  Future<void> remove(String key);
  Future<void> clear();
  Future<CacheStats> getStats();
}

class CacheStats {
  final int totalItems;
  final int memoryUsage;
  final double hitRate;
  final DateTime lastCleanup;
}

class CacheConfig {
  final int maxMemoryUsage;
  final Duration defaultTTL;
  final int maxItems;
  final bool enableCompression;
}
```

**Arayüzler:**
- `ICacheStorage`: Cache depolama
- `ICacheStrategy`: Cache stratejileri
- `IMemoryManager`: Bellek yönetimi

## Data Models

### Temel Veri Modelleri

```dart
// Proje verisi
class ProjectData {
  final String id;
  final String name;
  final String description;
  final DateTime createdAt;
  final DateTime modifiedAt;
  final List<String> imageIds;
  final List<String> measurementIds;
  final List<String> canvasIds;
  final Map<String, dynamic> metadata;
  final String checksum;
}

// Resim verisi
class ImageData {
  final String id;
  final String filename;
  final String path;
  final int size;
  final String mimeType;
  final DateTime uploadedAt;
  final Map<String, dynamic> metadata;
  final String checksum;
  final String? thumbnailPath;
}

// Ölçüm verisi
class MeasurementData {
  final String id;
  final String projectId;
  final String type;
  final Map<String, dynamic> values;
  final DateTime recordedAt;
  final String unit;
  final Map<String, dynamic> metadata;
  final String checksum;
}

// Canvas verisi
class CanvasData {
  final String id;
  final String projectId;
  final Uint8List canvasState;
  final DateTime modifiedAt;
  final Map<String, dynamic> properties;
  final String checksum;
}

// Uygulama ayarları
class AppSettings {
  final String userId;
  final Map<String, dynamic> preferences;
  final String theme;
  final String language;
  final DateTime lastModified;
  final String checksum;
}
```

### Google Drive Klasör Yapısı

```
/SunshineLifeHub/
├── manifest.json                 # Ana indeks dosyası
├── settings/
│   └── app_settings.json        # Uygulama ayarları
├── projects/
│   ├── project_001/
│   │   ├── project.json         # Proje metadata
│   │   ├── images/              # Proje resimleri
│   │   ├── measurements/        # Ölçüm verileri
│   │   └── canvases/           # Canvas verileri
│   └── project_002/
│       └── ...
└── backups/
    ├── daily/                   # Günlük yedekler
    └── weekly/                  # Haftalık yedekler
```

### Veri Senkronizasyon Formatı

```dart
class SyncManifest {
  final String version;
  final DateTime lastSync;
  final Map<String, FileInfo> files;
  final List<SyncConflict> conflicts;
  final String checksum;
}

class FileInfo {
  final String path;
  final String checksum;
  final DateTime modifiedAt;
  final int size;
  final SyncStatus status;
}

enum SyncStatus { synced, pending, conflict, error }
```
## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Authentication Guard Enforcement

*For any* app launch or feature access attempt, the system should enforce Google authentication before allowing any functionality, redirecting unauthenticated users to sign-in and securely storing tokens upon successful authentication.

**Validates: Requirements 1.1, 1.2, 1.3, 1.4, 1.6**

### Property 2: Authentication Error Handling

*For any* authentication failure scenario, the system should display appropriate error messages and provide retry options while maintaining security.

**Validates: Requirements 1.5**

### Property 3: Automatic Data Backup

*For any* data modification (Project_Data, Image_Data, Measurement_Data, Canvas_Data, App_Settings), the system should automatically queue and execute cloud backup with manifest updates and checksum verification.

**Validates: Requirements 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.7**

### Property 4: Complete Data Restoration

*For any* successful authentication with existing cloud data, the system should automatically discover, download, and restore all user data (projects, images, measurements, canvases, settings) with integrity verification.

**Validates: Requirements 3.1, 3.2, 3.3, 3.4, 3.5, 3.7**

### Property 5: Cloud-Only Storage Constraint

*For any* data type (Project_Data, Image_Data, Measurement_Data, Canvas_Data, App_Settings), the system should never store data in local persistent storage, using only temporary memory cache that is cleared on app closure.

**Validates: Requirements 4.1, 4.2, 4.3, 4.4, 4.6, 4.7**

### Property 6: Data Restore Process

*For any* cloud data detection scenario, the system should offer restore options, handle user choices appropriately, and provide progress indication with integrity verification for large datasets.

**Validates: Requirements 5.3, 5.4, 5.5, 5.6, 5.7**

### Property 7: Real-time Sync Timing

*For any* data modification, the system should initiate cloud sync within 2 seconds and complete normal data sync within 30 seconds when internet is available.

**Validates: Requirements 6.1, 6.2**

### Property 8: Sync Retry and Fallback

*For any* sync failure, the system should retry with exponential backoff up to 5 attempts, then queue in offline storage and notify the user if all attempts fail.

**Validates: Requirements 6.5, 6.6**

### Property 9: Sync Prioritization

*For any* mixed data sync scenario, the system should prioritize critical data (projects, measurements) over non-critical data (settings) and show appropriate progress indicators for large uploads.

**Validates: Requirements 6.3, 6.7**

### Property 10: Offline Operation Continuity

*For any* internet connection loss, the system should continue normal operation with cached data, queue all changes with timestamps, and automatically sync when connection is restored.

**Validates: Requirements 7.1, 7.2, 7.3**

### Property 11: Offline UI Feedback

*For any* offline state, the system should display clear offline indicators, show pending sync counts, and provide appropriate status information.

**Validates: Requirements 7.4, 7.5**

### Property 12: Conflict Resolution Strategy

*For any* sync conflict scenario, the system should resolve conflicts using "last write wins" strategy consistently.

**Validates: Requirements 7.6**

### Property 13: Security and Encryption

*For any* data transfer or token storage operation, the system should use HTTPS encryption for transfers, Flutter Secure Storage for tokens, and OAuth 2.0 with minimal required scopes.

**Validates: Requirements 8.1, 8.2, 8.6**

### Property 14: Data Integrity Verification

*For any* backup or download operation, the system should generate and verify checksums to ensure data integrity, attempting recovery from previous backups when corruption is detected.

**Validates: Requirements 8.3, 8.4, 8.5**

### Property 15: Secure Cleanup

*For any* sign-out operation, the system should securely clear all cached authentication data and temporary files.

**Validates: Requirements 8.7**

### Property 16: Performance Optimization

*For any* data loading scenario, the system should cache frequently accessed data in memory, use compression for large files, batch rapid changes, and prioritize essential data during app startup.

**Validates: Requirements 9.1, 9.2, 9.3, 9.4**

### Property 17: Bandwidth-Aware Sync

*For any* limited bandwidth scenario, the system should prioritize critical data over images and use delta sync for large files to optimize transfer efficiency.

**Validates: Requirements 9.5, 9.7**

### Property 18: Startup Performance

*For any* app startup, the system should complete basic functionality within 5 seconds.

**Validates: Requirements 9.6**

### Property 19: Sync Status UI Feedback

*For any* sync operation, the system should provide appropriate visual feedback including animated indicators during progress, success confirmations, and error warnings with details.

**Validates: Requirements 10.1, 10.2, 10.3, 10.5**

### Property 20: Status Information Display

*For any* offline state or sync status inquiry, the system should display comprehensive status information including offline indicators, last sync time, and detailed sync status in settings.

**Validates: Requirements 10.4, 10.6, 10.7**

### Property 21: Error Handling and Recovery

*For any* error scenario (quota exceeded, authentication expiry, network errors, critical errors), the system should provide appropriate notifications, attempt automatic recovery where possible, and log detailed information for debugging.

**Validates: Requirements 11.1, 11.2, 11.3, 11.5**

### Property 22: Conflict and Corruption Recovery

*For any* sync conflict or backup corruption, the system should resolve conflicts using timestamp-based resolution and attempt recovery from previous versions when corruption is detected.

**Validates: Requirements 11.4, 11.6**

### Property 23: Emergency Recovery Option

*For any* settings screen access, the system should provide "Acil Durum Geri Yükleme" option for data recovery.

**Validates: Requirements 11.7**

### Property 24: Data Organization Structure

*For any* data storage operation, the system should organize data in Google Drive using structured folder hierarchy with consistent naming conventions, appropriate file formats, and maintain a master index with relationships.

**Validates: Requirements 12.1, 12.2, 12.3, 12.4, 12.5, 12.6**

### Property 25: Version Control for Critical Data

*For any* critical data modification, the system should maintain version control to enable rollback when needed.

**Validates: Requirements 12.7**

## Error Handling

### Hata Kategorileri

**1. Kimlik Doğrulama Hataları**
- Google OAuth token süresi dolması
- İnternet bağlantısı olmadan kimlik doğrulama
- Geçersiz veya bozuk token durumları
- Google hesabı erişim izinleri iptal edilmesi

**Çözüm Stratejisi:**
- Otomatik token yenileme mekanizması
- Kullanıcıya anlaşılır Türkçe hata mesajları
- Yeniden giriş yapma seçeneği sunma
- Güvenli token temizleme işlemleri

**2. Bulut Depolama Hataları**
- Google Drive API rate limiting
- Depolama kotası aşımı
- Ağ bağlantı kesintileri
- Dosya yükleme/indirme hataları

**Çözüm Stratejisi:**
- Exponential backoff ile yeniden deneme
- Offline queue ile değişiklikleri saklama
- Kullanıcıya kota durumu bildirimi
- Alternatif senkronizasyon zamanlaması

**3. Veri Bütünlüğü Hataları**
- Checksum uyumsuzlukları
- Bozuk dosya indirmeleri
- Senkronizasyon çakışmaları
- Manifest dosyası tutarsızlıkları

**Çözüm Stratejisi:**
- Önceki yedeklerden geri yükleme
- "Last write wins" çakışma çözümü
- Veri doğrulama ve onarım mekanizmaları
- Acil durum geri yükleme seçenekleri

### Hata Kurtarma Mekanizmaları

```dart
class ErrorRecoveryManager {
  Future<RecoveryResult> handleAuthError(AuthError error);
  Future<RecoveryResult> handleSyncError(SyncError error);
  Future<RecoveryResult> handleStorageError(StorageError error);
  Future<RecoveryResult> handleDataCorruption(CorruptionError error);
}

enum RecoveryAction {
  retry,
  fallback,
  userIntervention,
  emergencyRestore
}
```

## Testing Strategy

### Çift Test Yaklaşımı

Sistem, kapsamlı test kapsamı için hem unit testler hem de property-based testler kullanır:

**Unit Testler:**
- Belirli örnekler ve edge case'ler için
- Bileşenler arası entegrasyon noktaları
- Hata durumları ve exception handling
- UI bileşenlerinin davranış testleri

**Property-Based Testler:**
- Evrensel özellikler için tüm girdi kombinasyonları
- Randomize test verileri ile kapsamlı doğrulama
- Her property test minimum 100 iterasyon çalıştırır
- Her test, tasarım dokümanındaki property'ye referans verir

### Property-Based Test Konfigürasyonu

**Test Framework:** `test` paketi ile `mockito` ve özel property test utilities

**Test Etiketleme Formatı:**
```dart
// Feature: bulut-tabanli-veri-yonetimi, Property 1: Authentication Guard Enforcement
test('property_auth_guard_enforcement', () async {
  // Property test implementation
});
```

**Test Kategorileri:**

1. **Authentication Properties (1-2)**
   - Google OAuth akışı testleri
   - Token yönetimi ve güvenlik testleri
   - Hata durumu handling testleri

2. **Data Management Properties (3-6)**
   - Otomatik backup ve restore testleri
   - Veri bütünlüğü ve checksum testleri
   - Cloud-only storage constraint testleri

3. **Sync Properties (7-12)**
   - Gerçek zamanlı senkronizasyon testleri
   - Offline çalışma ve kuyruk yönetimi testleri
   - Çakışma çözümü testleri

4. **Security Properties (13-15)**
   - Şifreleme ve güvenli depolama testleri
   - OAuth scope ve izin testleri
   - Güvenli temizleme testleri

5. **Performance Properties (16-18)**
   - Cache yönetimi ve optimizasyon testleri
   - Bandwidth-aware sync testleri
   - Startup performance testleri

6. **UI Feedback Properties (19-20)**
   - Sync status gösterimi testleri
   - Progress indicator testleri
   - Error message display testleri

7. **Error Handling Properties (21-23)**
   - Hata kurtarma mekanizması testleri
   - Automatic recovery testleri
   - Emergency restore testleri

8. **Data Organization Properties (24-25)**
   - Google Drive klasör yapısı testleri
   - Naming convention testleri
   - Version control testleri

### Test Veri Üretimi

Property-based testler için özel veri üreticileri:

```dart
class TestDataGenerators {
  static Generator<ProjectData> projectDataGenerator();
  static Generator<ImageData> imageDataGenerator();
  static Generator<MeasurementData> measurementDataGenerator();
  static Generator<CanvasData> canvasDataGenerator();
  static Generator<AppSettings> settingsGenerator();
  static Generator<AuthState> authStateGenerator();
  static Generator<NetworkCondition> networkConditionGenerator();
}
```

### Mock Services

Test ortamı için mock implementasyonlar:

```dart
class MockGoogleDriveService extends Mock implements GoogleDriveService;
class MockAuthenticationService extends Mock implements AuthenticationService;
class MockConnectivityService extends Mock implements ConnectivityService;
class MockSecureStorage extends Mock implements SecureStorageService;
```

### Integration Test Senaryoları

Kritik kullanıcı akışları için integration testler:

1. **İlk Kurulum ve Veri Yükleme**
2. **Offline Çalışma ve Sync Recovery**
3. **Uygulama Yeniden Kurulum ve Restore**
4. **Büyük Veri Setleri ile Performance**
5. **Network Kesintileri ve Error Recovery**

Bu test stratejisi, sistemin tüm gereksinimlerini karşıladığını ve güvenilir şekilde çalıştığını doğrular.