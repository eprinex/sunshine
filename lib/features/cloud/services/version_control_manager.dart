import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../interfaces/cloud_interfaces.dart';
import 'cloud_storage_manager.dart';
import 'authentication_guard.dart';

/// Version control manager for critical data
class VersionControlManager {
  final CloudStorageManager _cloudStorage;
  final AuthenticationGuard _authGuard;
  
  static const int _maxVersionsPerItem = 10;
  static const String _versionManifestFile = 'version_manifest.json';
  
  VersionControlManager(this._cloudStorage, this._authGuard);

  /// Create a new version of critical data
  Future<VersionResult> createVersion(
    String itemId,
    DataType dataType,
    Map<String, dynamic> data,
    {String? comment}
  ) async {
    try {
      final userId = _authGuard.currentUserId;
      if (userId == null) {
        return VersionResult(
          success: false,
          error: 'Kullanıcı giriş yapmamış',
        );
      }

      final version = DataVersion(
        id: _generateVersionId(),
        itemId: itemId,
        dataType: dataType,
        data: data,
        timestamp: DateTime.now(),
        userId: userId,
        comment: comment,
        checksum: _calculateChecksum(data),
      );

      // Save version data
      final versionPath = _getVersionPath(userId, itemId, version.id);
      final versionData = _serializeVersion(version);
      
      final uploadResult = await _cloudStorage.uploadFile(
        versionPath,
        versionData,
        metadata: {
          'type': 'version',
          'item_id': itemId,
          'version_id': version.id,
          'data_type': dataType.toString(),
          'timestamp': version.timestamp.toIso8601String(),
        },
      );

      if (!uploadResult.success) {
        return VersionResult(
          success: false,
          error: 'Version yükleme hatası: ${uploadResult.error}',
        );
      }

      // Update version manifest
      await _updateVersionManifest(userId, itemId, version);

      // Cleanup old versions
      await _cleanupOldVersions(userId, itemId);

      return VersionResult(
        success: true,
        version: version,
      );
    } catch (e) {
      return VersionResult(
        success: false,
        error: 'Version oluşturma hatası: ${e.toString()}',
      );
    }
  }

  /// Get all versions for an item
  Future<List<DataVersion>> getVersionHistory(String itemId) async {
    try {
      final userId = _authGuard.currentUserId;
      if (userId == null) return [];

      final manifest = await _getVersionManifest(userId, itemId);
      if (manifest == null) return [];

      final versions = <DataVersion>[];
      
      for (final versionInfo in manifest.versions) {
        try {
          final version = await _loadVersion(userId, itemId, versionInfo.id);
          if (version != null) {
            versions.add(version);
          }
        } catch (e) {
          // Skip corrupted versions
          continue;
        }
      }

      // Sort by timestamp (newest first)
      versions.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return versions;
    } catch (e) {
      return [];
    }
  }

  /// Get a specific version
  Future<DataVersion?> getVersion(String itemId, String versionId) async {
    try {
      final userId = _authGuard.currentUserId;
      if (userId == null) return null;

      return await _loadVersion(userId, itemId, versionId);
    } catch (e) {
      return null;
    }
  }

  /// Restore data from a specific version
  Future<RestoreResult> restoreFromVersion(String itemId, String versionId) async {
    try {
      final version = await getVersion(itemId, versionId);
      if (version == null) {
        return RestoreResult(
          success: false,
          error: 'Version bulunamadı',
        );
      }

      // Verify data integrity
      final calculatedChecksum = _calculateChecksum(version.data);
      if (calculatedChecksum != version.checksum) {
        return RestoreResult(
          success: false,
          error: 'Version verisi bozuk (checksum uyumsuzluğu)',
        );
      }

      // Create a new version as backup before restore
      await createVersion(
        itemId,
        version.dataType,
        version.data,
        comment: 'Restored from version ${versionId.substring(0, 8)}',
      );

      return RestoreResult(
        success: true,
        restoredData: version.data,
        restoredVersion: version,
      );
    } catch (e) {
      return RestoreResult(
        success: false,
        error: 'Geri yükleme hatası: ${e.toString()}',
      );
    }
  }

  /// Delete a specific version
  Future<bool> deleteVersion(String itemId, String versionId) async {
    try {
      final userId = _authGuard.currentUserId;
      if (userId == null) return false;

      // Don't allow deleting the latest version
      final versions = await getVersionHistory(itemId);
      if (versions.isNotEmpty && versions.first.id == versionId) {
        return false; // Cannot delete latest version
      }

      // Delete version file
      final versionPath = _getVersionPath(userId, itemId, versionId);
      final deleted = await _cloudStorage.deleteFile(versionPath);
      
      if (deleted) {
        // Update manifest
        final manifest = await _getVersionManifest(userId, itemId);
        if (manifest != null) {
          manifest.versions.removeWhere((v) => v.id == versionId);
          await _saveVersionManifest(userId, itemId, manifest);
        }
      }

      return deleted;
    } catch (e) {
      return false;
    }
  }

  /// Get version statistics
  Future<VersionStatistics> getVersionStatistics(String itemId) async {
    try {
      final versions = await getVersionHistory(itemId);
      
      if (versions.isEmpty) {
        return VersionStatistics(
          totalVersions: 0,
          oldestVersion: null,
          newestVersion: null,
          totalSize: 0,
        );
      }

      final totalSize = versions.fold<int>(
        0,
        (sum, version) => sum + _calculateDataSize(version.data),
      );

      return VersionStatistics(
        totalVersions: versions.length,
        oldestVersion: versions.last.timestamp,
        newestVersion: versions.first.timestamp,
        totalSize: totalSize,
      );
    } catch (e) {
      return VersionStatistics(
        totalVersions: 0,
        oldestVersion: null,
        newestVersion: null,
        totalSize: 0,
      );
    }
  }

  /// Compare two versions
  Future<VersionComparison?> compareVersions(
    String itemId,
    String versionId1,
    String versionId2,
  ) async {
    try {
      final version1 = await getVersion(itemId, versionId1);
      final version2 = await getVersion(itemId, versionId2);
      
      if (version1 == null || version2 == null) return null;

      final differences = _findDataDifferences(version1.data, version2.data);
      
      return VersionComparison(
        version1: version1,
        version2: version2,
        differences: differences,
        hasChanges: differences.isNotEmpty,
      );
    } catch (e) {
      return null;
    }
  }

  /// Update version manifest
  Future<void> _updateVersionManifest(
    String userId,
    String itemId,
    DataVersion version,
  ) async {
    var manifest = await _getVersionManifest(userId, itemId);
    
    if (manifest == null) {
      manifest = VersionManifest(
        itemId: itemId,
        dataType: version.dataType,
        versions: [],
        lastUpdated: DateTime.now(),
      );
    }

    // Add new version
    manifest.versions.add(VersionInfo(
      id: version.id,
      timestamp: version.timestamp,
      comment: version.comment,
      checksum: version.checksum,
    ));

    // Sort by timestamp (newest first)
    manifest.versions.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    
    manifest.lastUpdated = DateTime.now();
    
    await _saveVersionManifest(userId, itemId, manifest);
  }

  /// Get version manifest
  Future<VersionManifest?> _getVersionManifest(String userId, String itemId) async {
    try {
      final manifestPath = _getManifestPath(userId, itemId);
      final result = await _cloudStorage.downloadFile(manifestPath);
      
      if (!result.success || result.data == null) return null;
      
      final jsonString = utf8.decode(result.data!);
      final jsonData = jsonDecode(jsonString) as Map<String, dynamic>;
      
      return VersionManifest.fromJson(jsonData);
    } catch (e) {
      return null;
    }
  }

  /// Save version manifest
  Future<void> _saveVersionManifest(
    String userId,
    String itemId,
    VersionManifest manifest,
  ) async {
    try {
      final manifestPath = _getManifestPath(userId, itemId);
      final jsonString = jsonEncode(manifest.toJson());
      final data = Uint8List.fromList(utf8.encode(jsonString));
      
      await _cloudStorage.uploadFile(
        manifestPath,
        data,
        metadata: {
          'type': 'version_manifest',
          'item_id': itemId,
        },
      );
    } catch (e) {
      // Manifest save failed, but don't throw
    }
  }

  /// Load a specific version
  Future<DataVersion?> _loadVersion(
    String userId,
    String itemId,
    String versionId,
  ) async {
    try {
      final versionPath = _getVersionPath(userId, itemId, versionId);
      final result = await _cloudStorage.downloadFile(versionPath);
      
      if (!result.success || result.data == null) return null;
      
      return _deserializeVersion(result.data!);
    } catch (e) {
      return null;
    }
  }

  /// Cleanup old versions
  Future<void> _cleanupOldVersions(String userId, String itemId) async {
    try {
      final manifest = await _getVersionManifest(userId, itemId);
      if (manifest == null) return;

      if (manifest.versions.length > _maxVersionsPerItem) {
        // Sort by timestamp and keep only the latest versions
        manifest.versions.sort((a, b) => b.timestamp.compareTo(a.timestamp));
        
        final versionsToDelete = manifest.versions.skip(_maxVersionsPerItem).toList();
        
        for (final versionInfo in versionsToDelete) {
          final versionPath = _getVersionPath(userId, itemId, versionInfo.id);
          await _cloudStorage.deleteFile(versionPath);
        }
        
        // Update manifest
        manifest.versions = manifest.versions.take(_maxVersionsPerItem).toList();
        await _saveVersionManifest(userId, itemId, manifest);
      }
    } catch (e) {
      // Cleanup failed, but don't throw
    }
  }

  /// Generate version ID
  String _generateVersionId() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final random = timestamp.hashCode;
    return '${timestamp.toRadixString(36)}_${random.toRadixString(36)}';
  }

  /// Calculate data checksum
  String _calculateChecksum(Map<String, dynamic> data) {
    final jsonString = jsonEncode(data);
    final bytes = utf8.encode(jsonString);
    return bytes.fold<int>(0, (sum, byte) => sum + byte).toRadixString(16);
  }

  /// Calculate data size
  int _calculateDataSize(Map<String, dynamic> data) {
    final jsonString = jsonEncode(data);
    return utf8.encode(jsonString).length;
  }

  /// Find differences between two data objects
  List<DataDifference> _findDataDifferences(
    Map<String, dynamic> data1,
    Map<String, dynamic> data2,
  ) {
    final differences = <DataDifference>[];
    final allKeys = {...data1.keys, ...data2.keys};
    
    for (final key in allKeys) {
      final value1 = data1[key];
      final value2 = data2[key];
      
      if (value1 != value2) {
        differences.add(DataDifference(
          field: key,
          oldValue: value1,
          newValue: value2,
          changeType: value1 == null 
              ? ChangeType.added
              : value2 == null 
                  ? ChangeType.removed
                  : ChangeType.modified,
        ));
      }
    }
    
    return differences;
  }

  /// Serialize version to bytes
  Uint8List _serializeVersion(DataVersion version) {
    final jsonString = jsonEncode(version.toJson());
    return Uint8List.fromList(utf8.encode(jsonString));
  }

  /// Deserialize version from bytes
  DataVersion _deserializeVersion(Uint8List data) {
    final jsonString = utf8.decode(data);
    final jsonData = jsonDecode(jsonString) as Map<String, dynamic>;
    return DataVersion.fromJson(jsonData);
  }

  /// Get version file path
  String _getVersionPath(String userId, String itemId, String versionId) {
    return 'SunshineLifeHub/$userId/versions/$itemId/$versionId.json';
  }

  /// Get manifest file path
  String _getManifestPath(String userId, String itemId) {
    return 'SunshineLifeHub/$userId/versions/$itemId/$_versionManifestFile';
  }
}

/// Data version
class DataVersion {
  final String id;
  final String itemId;
  final DataType dataType;
  final Map<String, dynamic> data;
  final DateTime timestamp;
  final String userId;
  final String? comment;
  final String checksum;

  const DataVersion({
    required this.id,
    required this.itemId,
    required this.dataType,
    required this.data,
    required this.timestamp,
    required this.userId,
    this.comment,
    required this.checksum,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'itemId': itemId,
    'dataType': dataType.toString(),
    'data': data,
    'timestamp': timestamp.toIso8601String(),
    'userId': userId,
    'comment': comment,
    'checksum': checksum,
  };

  factory DataVersion.fromJson(Map<String, dynamic> json) => DataVersion(
    id: json['id'] as String,
    itemId: json['itemId'] as String,
    dataType: DataType.values.firstWhere(
      (e) => e.toString() == json['dataType'],
    ),
    data: json['data'] as Map<String, dynamic>,
    timestamp: DateTime.parse(json['timestamp'] as String),
    userId: json['userId'] as String,
    comment: json['comment'] as String?,
    checksum: json['checksum'] as String,
  );
}

/// Version info (lightweight)
class VersionInfo {
  final String id;
  final DateTime timestamp;
  final String? comment;
  final String checksum;

  const VersionInfo({
    required this.id,
    required this.timestamp,
    this.comment,
    required this.checksum,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'timestamp': timestamp.toIso8601String(),
    'comment': comment,
    'checksum': checksum,
  };

  factory VersionInfo.fromJson(Map<String, dynamic> json) => VersionInfo(
    id: json['id'] as String,
    timestamp: DateTime.parse(json['timestamp'] as String),
    comment: json['comment'] as String?,
    checksum: json['checksum'] as String,
  );
}

/// Version manifest
class VersionManifest {
  final String itemId;
  final DataType dataType;
  List<VersionInfo> versions;
  DateTime lastUpdated;

  VersionManifest({
    required this.itemId,
    required this.dataType,
    required this.versions,
    required this.lastUpdated,
  });

  Map<String, dynamic> toJson() => {
    'itemId': itemId,
    'dataType': dataType.toString(),
    'versions': versions.map((v) => v.toJson()).toList(),
    'lastUpdated': lastUpdated.toIso8601String(),
  };

  factory VersionManifest.fromJson(Map<String, dynamic> json) => VersionManifest(
    itemId: json['itemId'] as String,
    dataType: DataType.values.firstWhere(
      (e) => e.toString() == json['dataType'],
    ),
    versions: (json['versions'] as List)
        .map((v) => VersionInfo.fromJson(v as Map<String, dynamic>))
        .toList(),
    lastUpdated: DateTime.parse(json['lastUpdated'] as String),
  );
}

/// Version result
class VersionResult {
  final bool success;
  final String? error;
  final DataVersion? version;

  const VersionResult({
    required this.success,
    this.error,
    this.version,
  });
}

/// Restore result
class RestoreResult {
  final bool success;
  final String? error;
  final Map<String, dynamic>? restoredData;
  final DataVersion? restoredVersion;

  const RestoreResult({
    required this.success,
    this.error,
    this.restoredData,
    this.restoredVersion,
  });
}

/// Version statistics
class VersionStatistics {
  final int totalVersions;
  final DateTime? oldestVersion;
  final DateTime? newestVersion;
  final int totalSize;

  const VersionStatistics({
    required this.totalVersions,
    this.oldestVersion,
    this.newestVersion,
    required this.totalSize,
  });
}

/// Version comparison
class VersionComparison {
  final DataVersion version1;
  final DataVersion version2;
  final List<DataDifference> differences;
  final bool hasChanges;

  const VersionComparison({
    required this.version1,
    required this.version2,
    required this.differences,
    required this.hasChanges,
  });
}

/// Data difference
class DataDifference {
  final String field;
  final dynamic oldValue;
  final dynamic newValue;
  final ChangeType changeType;

  const DataDifference({
    required this.field,
    this.oldValue,
    this.newValue,
    required this.changeType,
  });
}

/// Change type enum
enum ChangeType { added, removed, modified }

/// Version Control Manager Provider
final versionControlManagerProvider = Provider<VersionControlManager>((ref) {
  final cloudStorage = ref.watch(cloudStorageManagerProvider);
  final authGuard = ref.watch(authenticationGuardProvider);
  
  return VersionControlManager(cloudStorage, authGuard);
});