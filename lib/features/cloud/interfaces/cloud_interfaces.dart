import 'dart:typed_data';

/// Bulut sağlayıcı soyutlaması
abstract class ICloudProvider {
  Future<UploadResult> uploadFile(String path, Uint8List data, {Map<String, String>? metadata});
  Future<DownloadResult> downloadFile(String path);
  Future<List<CloudFile>> listFiles(String folder);
  Future<bool> deleteFile(String path);
  Future<bool> createFolder(String path);
  Future<bool> fileExists(String path);
}

/// Kimlik doğrulama servisi arayüzü
abstract class IAuthenticationService {
  Future<AuthResult> signInWithGoogle();
  Future<void> signOut();
  Future<bool> isAuthenticated();
  Future<bool> refreshToken();
  Stream<AuthState> get authStateChanges;
  String? get currentUserId;
}

/// Token depolama arayüzü
abstract class ITokenStorage {
  Future<void> storeToken(String key, String token);
  Future<String?> getToken(String key);
  Future<void> deleteToken(String key);
  Future<void> clearAllTokens();
}

/// Dosya yönetimi arayüzü
abstract class IFileManager {
  Future<String> calculateChecksum(Uint8List data);
  Future<Uint8List> compressData(Uint8List data);
  Future<Uint8List> decompressData(Uint8List data);
  Future<bool> validateChecksum(Uint8List data, String expectedChecksum);
}

/// Metadata yönetimi arayüzü
abstract class IMetadataManager {
  Future<Map<String, String>> generateMetadata(String filePath, Uint8List data);
  Future<bool> validateMetadata(Map<String, String> metadata);
  Map<String, String> createFileMetadata(String filename, int size, String mimeType);
}

/// Senkronizasyon stratejisi arayüzü
abstract class ISyncStrategy {
  Future<List<SyncItem>> determineSyncItems(List<dynamic> localData, List<CloudFile> cloudFiles);
  Future<SyncPriority> calculatePriority(SyncItem item);
  Future<bool> shouldSync(SyncItem item);
}

/// Çakışma çözücü arayüzü
abstract class IConflictResolver {
  Future<ConflictResolution> resolveConflict(ConflictData conflict);
  Future<bool> canAutoResolve(ConflictData conflict);
  ConflictStrategy get defaultStrategy;
}

/// Senkronizasyon kuyruğu arayüzü
abstract class ISyncQueue {
  Future<void> enqueue(SyncItem item);
  Future<SyncItem?> dequeue();
  Future<List<SyncItem>> getAllItems();
  Future<void> clear();
  Future<int> size();
}

/// Bağlantı durumu servisi arayüzü
abstract class IConnectivityService {
  Future<bool> isConnected();
  Stream<ConnectivityStatus> get connectivityStream;
  Future<NetworkQuality> getNetworkQuality();
}

/// Kuyruk depolama arayüzü
abstract class IQueueStorage {
  Future<void> saveQueue(List<QueueItem> items);
  Future<List<QueueItem>> loadQueue();
  Future<void> clearQueue();
}

/// Yeniden deneme stratejisi arayüzü
abstract class IRetryStrategy {
  Duration calculateDelay(int attemptCount);
  bool shouldRetry(int attemptCount, Exception error);
  int get maxRetries;
}

/// Cache depolama arayüzü
abstract class ICacheStorage {
  Future<T?> get<T>(String key);
  Future<void> set<T>(String key, T value, {Duration? ttl});
  Future<void> remove(String key);
  Future<void> clear();
  Future<List<String>> getAllKeys();
}

/// Cache stratejisi arayüzü
abstract class ICacheStrategy {
  bool shouldCache(String key, dynamic value);
  Duration getTTL(String key, dynamic value);
  bool shouldEvict(String key, dynamic value, DateTime cachedAt);
}

/// Bellek yönetimi arayüzü
abstract class IMemoryManager {
  Future<int> getMemoryUsage();
  Future<void> freeMemory();
  Future<bool> isMemoryLow();
  int get maxMemoryUsage;
}

// ========================
// RESULT MODELS
// ========================

/// Yükleme sonucu
class UploadResult {
  final bool success;
  final String? fileId;
  final String? error;
  final String? checksum;
  final DateTime? uploadedAt;

  const UploadResult({
    required this.success,
    this.fileId,
    this.error,
    this.checksum,
    this.uploadedAt,
  });
}

/// İndirme sonucu
class DownloadResult {
  final bool success;
  final Uint8List? data;
  final String? error;
  final Map<String, String>? metadata;

  const DownloadResult({
    required this.success,
    this.data,
    this.error,
    this.metadata,
  });
}

/// Bulut dosyası
class CloudFile {
  final String id;
  final String name;
  final String path;
  final DateTime modifiedTime;
  final String checksum;
  final int size;
  final Map<String, String> metadata;

  const CloudFile({
    required this.id,
    required this.name,
    required this.path,
    required this.modifiedTime,
    required this.checksum,
    required this.size,
    required this.metadata,
  });
}

/// Kimlik doğrulama sonucu
class AuthResult {
  final bool success;
  final String? error;
  final String? userId;
  final Map<String, dynamic>? userInfo;

  const AuthResult({
    required this.success,
    this.error,
    this.userId,
    this.userInfo,
  });
}

/// Senkronizasyon öğesi
class SyncItem {
  final String id;
  final DataType type;
  final SyncAction action;
  final DateTime timestamp;
  final Map<String, dynamic> data;
  final SyncPriority priority;

  const SyncItem({
    required this.id,
    required this.type,
    required this.action,
    required this.timestamp,
    required this.data,
    required this.priority,
  });
}

/// Çakışma verisi
class ConflictData {
  final String id;
  final DataType type;
  final Map<String, dynamic> localData;
  final Map<String, dynamic> cloudData;
  final DateTime localTimestamp;
  final DateTime cloudTimestamp;

  const ConflictData({
    required this.id,
    required this.type,
    required this.localData,
    required this.cloudData,
    required this.localTimestamp,
    required this.cloudTimestamp,
  });
}

/// Çakışma çözümü
class ConflictResolution {
  final ConflictStrategy strategy;
  final Map<String, dynamic> resolvedData;
  final String reason;

  const ConflictResolution({
    required this.strategy,
    required this.resolvedData,
    required this.reason,
  });
}

/// Kuyruk öğesi
class QueueItem {
  final String id;
  final QueueAction action;
  final DataType dataType;
  final Map<String, dynamic> data;
  final DateTime timestamp;
  final int retryCount;
  final QueuePriority priority;

  const QueueItem({
    required this.id,
    required this.action,
    required this.dataType,
    required this.data,
    required this.timestamp,
    required this.retryCount,
    required this.priority,
  });
}

// ========================
// ENUMS
// ========================

enum AuthState { authenticated, unauthenticated, loading }

enum DataType { project, image, measurement, canvas, settings }

enum SyncAction { create, update, delete }

enum SyncPriority { high, medium, low }

enum QueueAction { upload, download, delete, update }

enum QueuePriority { high, medium, low }

enum QueueStatus { idle, processing, error }

enum ConnectivityStatus { connected, disconnected, limited }

enum NetworkQuality { excellent, good, fair, poor }

enum ConflictStrategy { lastWriteWins, manualResolve, keepBoth }