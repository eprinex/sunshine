import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../interfaces/cloud_interfaces.dart';

/// Memory-based cache manager for cloud data
class CacheManager implements ICacheStorage {
  static const int _maxMemoryUsage = 50 * 1024 * 1024; // 50MB
  static const Duration _defaultTTL = Duration(minutes: 30);
  
  final Map<String, CacheEntry> _cache = {};
  final StreamController<CacheStats> _statsController = StreamController<CacheStats>.broadcast();
  
  Timer? _cleanupTimer;
  int _currentMemoryUsage = 0;

  CacheManager() {
    _startPeriodicCleanup();
  }

  /// Periyodik temizlik başlat
  void _startPeriodicCleanup() {
    _cleanupTimer = Timer.periodic(const Duration(minutes: 5), (timer) {
      _performCleanup();
    });
  }

  @override
  Future<T?> get<T>(String key) async {
    final entry = _cache[key];
    
    if (entry == null) {
      _updateStats();
      return null;
    }
    
    // TTL kontrolü
    if (entry.isExpired) {
      await remove(key);
      _updateStats();
      return null;
    }
    
    // Access time güncelle
    entry.lastAccessed = DateTime.now();
    _updateStats();
    
    try {
      if (T == String) {
        return entry.data as T;
      } else if (T == Uint8List) {
        return entry.data as T;
      } else {
        // JSON deserialize
        final jsonString = entry.data as String;
        final jsonData = jsonDecode(jsonString);
        return jsonData as T;
      }
    } catch (e) {
      await remove(key);
      return null;
    }
  }

  @override
  Future<void> set<T>(String key, T value, {Duration? ttl}) async {
    final effectiveTTL = ttl ?? _defaultTTL;
    final expiresAt = DateTime.now().add(effectiveTTL);
    
    // Veriyi serialize et
    dynamic serializedData;
    int dataSize;
    
    if (value is String) {
      serializedData = value;
      dataSize = value.length * 2; // UTF-16 encoding
    } else if (value is Uint8List) {
      serializedData = value;
      dataSize = value.length;
    } else {
      // JSON serialize
      serializedData = jsonEncode(value);
      dataSize = (serializedData as String).length * 2;
    }
    
    // Memory limit kontrolü
    final existingEntry = _cache[key];
    final existingSize = existingEntry?.size ?? 0;
    final newMemoryUsage = _currentMemoryUsage - existingSize + dataSize;
    
    if (newMemoryUsage > _maxMemoryUsage) {
      // Memory limit aşıldı, eski verileri temizle
      await _evictLRU(newMemoryUsage - _maxMemoryUsage);
    }
    
    // Cache'e ekle
    final entry = CacheEntry(
      key: key,
      data: serializedData,
      size: dataSize,
      createdAt: DateTime.now(),
      lastAccessed: DateTime.now(),
      expiresAt: expiresAt,
    );
    
    _cache[key] = entry;
    _currentMemoryUsage = _currentMemoryUsage - existingSize + dataSize;
    _updateStats();
  }

  @override
  Future<void> remove(String key) async {
    final entry = _cache.remove(key);
    if (entry != null) {
      _currentMemoryUsage -= entry.size;
      _updateStats();
    }
  }

  @override
  Future<void> clear() async {
    _cache.clear();
    _currentMemoryUsage = 0;
    _updateStats();
  }

  @override
  Future<List<String>> getAllKeys() async {
    return _cache.keys.toList();
  }

  /// LRU eviction - en az kullanılan verileri çıkar
  Future<void> _evictLRU(int targetSize) async {
    final entries = _cache.values.toList();
    
    // Son erişim zamanına göre sırala (en eski önce)
    entries.sort((a, b) => a.lastAccessed.compareTo(b.lastAccessed));
    
    int freedSize = 0;
    for (final entry in entries) {
      await remove(entry.key);
      freedSize += entry.size;
      
      if (freedSize >= targetSize) {
        break;
      }
    }
  }

  /// Periyodik temizlik
  void _performCleanup() {
    final now = DateTime.now();
    final expiredKeys = <String>[];
    
    for (final entry in _cache.values) {
      if (entry.expiresAt.isBefore(now)) {
        expiredKeys.add(entry.key);
      }
    }
    
    for (final key in expiredKeys) {
      remove(key);
    }
  }

  /// Cache istatistiklerini güncelle
  void _updateStats() {
    final stats = CacheStats(
      totalItems: _cache.length,
      memoryUsage: _currentMemoryUsage,
      maxMemoryUsage: _maxMemoryUsage,
      hitRate: _calculateHitRate(),
    );
    
    _statsController.add(stats);
  }

  /// Hit rate hesapla (basit implementasyon)
  double _calculateHitRate() {
    // Bu implementasyonda basit bir yaklaşım kullanıyoruz
    // Gerçek uygulamada hit/miss sayılarını takip etmek gerekir
    return _cache.isNotEmpty ? 0.8 : 0.0;
  }

  /// Belirli bir prefix ile başlayan tüm cache girişlerini temizle
  Future<void> clearByPrefix(String prefix) async {
    final keysToRemove = _cache.keys.where((key) => key.startsWith(prefix)).toList();
    
    for (final key in keysToRemove) {
      await remove(key);
    }
  }

  /// Cache boyutunu optimize et
  Future<void> optimizeSize() async {
    if (_currentMemoryUsage > _maxMemoryUsage * 0.8) {
      // %80'i aştıysa %50'ye düşür
      final targetSize = (_maxMemoryUsage * 0.3).toInt();
      await _evictLRU(_currentMemoryUsage - targetSize);
    }
  }

  /// Belirli bir data type için cache temizle
  Future<void> clearByDataType(String dataType) async {
    await clearByPrefix('${dataType}_');
  }

  /// Cache stats stream
  Stream<CacheStats> get statsStream => _statsController.stream;

  /// Current memory usage
  int get currentMemoryUsage => _currentMemoryUsage;

  /// Cache size
  int get cacheSize => _cache.length;

  /// Initialize cache manager
  Future<void> initialize() async {
    // Cache manager zaten constructor'da başlatılıyor
    _updateStats();
  }

  /// Preload critical data
  Future<void> preloadCriticalData() async {
    // Bu method startup sırasında kritik verileri önceden yüklemek için kullanılır
    // Şimdilik boş implementasyon
  }

  /// Perform maintenance
  Future<void> performMaintenance() async {
    _performCleanup();
    await optimizeSize();
  }

  /// Clear expired entries
  void clearExpiredEntries() {
    _performCleanup();
  }

  /// Dispose
  void dispose() {
    _cleanupTimer?.cancel();
    _statsController.close();
    _cache.clear();
  }
}

/// Cache entry modeli
class CacheEntry {
  final String key;
  final dynamic data;
  final int size;
  final DateTime createdAt;
  DateTime lastAccessed;
  final DateTime expiresAt;

  CacheEntry({
    required this.key,
    required this.data,
    required this.size,
    required this.createdAt,
    required this.lastAccessed,
    required this.expiresAt,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);
  
  Duration get age => DateTime.now().difference(createdAt);
  
  Duration get timeSinceLastAccess => DateTime.now().difference(lastAccessed);
}

/// Cache istatistikleri
class CacheStats {
  final int totalItems;
  final int memoryUsage;
  final int maxMemoryUsage;
  final double hitRate;

  const CacheStats({
    required this.totalItems,
    required this.memoryUsage,
    required this.maxMemoryUsage,
    required this.hitRate,
  });

  double get memoryUsagePercentage => maxMemoryUsage > 0 ? memoryUsage / maxMemoryUsage : 0.0;
  
  String get memoryUsageFormatted => '${(memoryUsage / 1024 / 1024).toStringAsFixed(1)} MB';
  
  String get maxMemoryUsageFormatted => '${(maxMemoryUsage / 1024 / 1024).toStringAsFixed(1)} MB';
}

/// Cache strategy implementasyonu
class CacheStrategy implements ICacheStrategy {
  @override
  bool shouldCache(String key, dynamic value) {
    // Büyük dosyaları cache'leme
    if (value is Uint8List && value.length > 10 * 1024 * 1024) {
      return false;
    }
    
    // Geçici verileri cache'leme
    if (key.contains('temp_') || key.contains('tmp_')) {
      return false;
    }
    
    return true;
  }

  @override
  Duration getTTL(String key, dynamic value) {
    // Veri tipine göre TTL belirle
    if (key.startsWith('project_')) {
      return const Duration(hours: 2);
    } else if (key.startsWith('image_')) {
      return const Duration(hours: 1);
    } else if (key.startsWith('measurement_')) {
      return const Duration(minutes: 30);
    } else if (key.startsWith('settings_')) {
      return const Duration(hours: 6);
    }
    
    return const Duration(minutes: 30);
  }

  @override
  bool shouldEvict(String key, dynamic value, DateTime cachedAt) {
    final age = DateTime.now().difference(cachedAt);
    
    // 24 saatten eski verileri çıkar
    if (age.inHours > 24) {
      return true;
    }
    
    // Büyük ve eski verileri çıkar
    if (value is Uint8List && value.length > 5 * 1024 * 1024 && age.inHours > 2) {
      return true;
    }
    
    return false;
  }
}

/// Cache Manager Provider
final cacheManagerProvider = Provider<CacheManager>((ref) {
  final manager = CacheManager();
  ref.onDispose(() => manager.dispose());
  return manager;
});

/// Cache Stats Provider
final cacheStatsProvider = StreamProvider<CacheStats>((ref) {
  final manager = ref.watch(cacheManagerProvider);
  return manager.statsStream;
});

/// Cache Strategy Provider
final cacheStrategyProvider = Provider<CacheStrategy>((ref) {
  return CacheStrategy();
});