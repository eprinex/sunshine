import 'dart:io';

import 'package:firebase_remote_config/firebase_remote_config.dart';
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

  FirebaseRemoteConfig? _remoteConfig;
  bool _configured = false;

  Future<void> initialize() async {
    if (_configured || kIsWeb) return;
    try {
      final remoteConfig = FirebaseRemoteConfig.instance;
      await remoteConfig.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 10),
          minimumFetchInterval: const Duration(hours: 1),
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

  Future<AppUpdateInfo?> checkForUpdate() async {
    if (kIsWeb || !Platform.isAndroid) return null;

    try {
      if (!_configured) await initialize();
      final remoteConfig = _remoteConfig;
      if (remoteConfig == null) return null;

      await remoteConfig.fetchAndActivate();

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

  Future<void> downloadAndInstall(
    String apkUrl, {
    void Function(double progress)? onProgress,
  }) async {
    if (!Platform.isAndroid) return;

    final uri = Uri.tryParse(apkUrl);
    if (uri == null) throw Exception('Geçersiz indirme adresi');

    final client = http.Client();
    try {
      final request = http.Request('GET', uri);
      final response = await client.send(request);
      if (response.statusCode != 200) {
        throw Exception('İndirme başarısız (${response.statusCode})');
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
