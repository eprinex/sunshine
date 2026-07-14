import 'dart:io';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sunshine_life_hub/services/updates/app_update_info.dart';

class AppUpdateService {
  AppUpdateService._();
  static final AppUpdateService instance = AppUpdateService._();

  static const _kEnabled = 'android_update_enabled';
  static const _kLatestBuild = 'android_latest_build';
  static const _kMinBuild = 'android_min_build';
  static const _kApkUrl = 'android_apk_url';
  static const _kTitle = 'update_title';
  static const _kMessage = 'update_message';
  static const storageApkPath = 'app-release.apk';

  FirebaseRemoteConfig? _remoteConfig;
  bool _configured = false;

  Future<void> initialize() async {
    if (_configured || kIsWeb) return;
    try {
      final remoteConfig = FirebaseRemoteConfig.instance;
      await remoteConfig.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 15),
          // Güncelleme yayınları sık kontrol edilebilsin
          minimumFetchInterval: const Duration(minutes: 5),
        ),
      );
      await remoteConfig.setDefaults(const {
        _kEnabled: false,
        _kLatestBuild: 1,
        _kMinBuild: 1,
        _kApkUrl: '',
        _kTitle: 'Güncelleme mevcut',
        _kMessage: 'Yeni sürüm hazır. Güncellemek ister misiniz?',
      });
      await remoteConfig.fetchAndActivate();
      _remoteConfig = remoteConfig;
      _configured = true;
    } catch (e) {
      debugPrint('[AppUpdateService] init failed: $e');
    }
  }

  Future<void> _forceFetchRemoteConfig() async {
    final remoteConfig = _remoteConfig ?? FirebaseRemoteConfig.instance;
    await remoteConfig.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 15),
        minimumFetchInterval: Duration.zero,
      ),
    );
    await remoteConfig.fetchAndActivate();
    _remoteConfig = remoteConfig;
    // Normal aralığa geri dön
    await remoteConfig.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 15),
        minimumFetchInterval: const Duration(minutes: 5),
      ),
    );
  }

  Future<PackageInfo> currentPackageInfo() => PackageInfo.fromPlatform();

  /// [forceRefresh] true ise Remote Config anında yenilenir (Ayarlar / bildirim).
  Future<AppUpdateInfo?> checkForUpdate({bool forceRefresh = false}) async {
    if (kIsWeb || !Platform.isAndroid) return null;

    try {
      if (!_configured) await initialize();
      final remoteConfig = _remoteConfig;
      if (remoteConfig == null) return null;

      if (forceRefresh) {
        await _forceFetchRemoteConfig();
      } else {
        await remoteConfig.fetchAndActivate();
      }

      if (!remoteConfig.getBool(_kEnabled)) return null;

      final packageInfo = await PackageInfo.fromPlatform();
      final currentBuild = int.tryParse(packageInfo.buildNumber) ?? 0;
      final latestBuild = remoteConfig.getInt(_kLatestBuild);
      final minBuild = remoteConfig.getInt(_kMinBuild);
      final apkUrl = remoteConfig.getString(_kApkUrl).trim();

      final info = AppUpdateInfo(
        currentBuild: currentBuild,
        latestBuild: latestBuild,
        minBuild: minBuild,
        title: remoteConfig.getString(_kTitle),
        message: remoteConfig.getString(_kMessage),
        apkUrl: apkUrl,
        forceUpdate: currentBuild < minBuild,
      );

      if (!info.shouldPrompt) return null;
      return info;
    } catch (e) {
      debugPrint('[AppUpdateService] check failed: $e');
      return null;
    }
  }

  /// Güncel mi? (Ayarlar durumu için — güncelleme olmasa da bilgi döner)
  Future<({int current, int latest, bool upToDate, String version})>
      statusSummary({bool forceRefresh = false}) async {
    final packageInfo = await PackageInfo.fromPlatform();
    final current = int.tryParse(packageInfo.buildNumber) ?? 0;
    var latest = current;
    try {
      if (!_configured) await initialize();
      if (forceRefresh) {
        await _forceFetchRemoteConfig();
      } else {
        await _remoteConfig?.fetchAndActivate();
      }
      latest = _remoteConfig?.getInt(_kLatestBuild) ?? current;
    } catch (_) {}
    return (
      current: current,
      latest: latest,
      upToDate: current >= latest,
      version: packageInfo.version,
    );
  }

  /// İndirmeden hemen önce taze URL al (bayat RC token → 403 önlenir).
  Future<String> resolveFreshApkUrl({String? fallbackUrl}) async {
    try {
      final url =
          await FirebaseStorage.instance.ref(storageApkPath).getDownloadURL();
      if (url.isNotEmpty) return url;
    } catch (e) {
      debugPrint('[AppUpdateService] storage getDownloadURL failed: $e');
    }

    try {
      await _forceFetchRemoteConfig();
      final rcUrl = _remoteConfig?.getString(_kApkUrl).trim() ?? '';
      if (rcUrl.isNotEmpty) return rcUrl;
    } catch (e) {
      debugPrint('[AppUpdateService] RC refresh for URL failed: $e');
    }

    if (fallbackUrl != null && fallbackUrl.trim().isNotEmpty) {
      return fallbackUrl.trim();
    }
    throw Exception('Güncelleme indirme adresi alınamadı');
  }

  Future<void> downloadAndInstall(
    String apkUrl, {
    void Function(double progress)? onProgress,
  }) async {
    if (!Platform.isAndroid) return;

    final freshUrl = await resolveFreshApkUrl(fallbackUrl: apkUrl);
    final uri = Uri.tryParse(freshUrl);
    if (uri == null) throw Exception('Geçersiz indirme adresi');

    final client = http.Client();
    try {
      final request = http.Request('GET', uri);
      final response = await client.send(request);
      if (response.statusCode != 200) {
        throw Exception(
          'İndirme başarısız (${response.statusCode}). '
          'İnternetinizi kontrol edip Ayarlar → Güncelleme kontrol’den tekrar deneyin.',
        );
      }

      final total = response.contentLength ?? 0;
      final bytes = <int>[];
      var received = 0;

      await for (final chunk in response.stream) {
        bytes.addAll(chunk);
        received += chunk.length;
        if (total > 0) {
          onProgress?.call(received / total);
        }
      }

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/sundraw_update.apk');
      await file.writeAsBytes(bytes, flush: true);

      final result = await OpenFilex.open(file.path);
      if (result.type != ResultType.done) {
        throw Exception(result.message);
      }
    } finally {
      client.close();
    }
  }
}
