import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'authentication_guard.dart';
import 'data_restoration_service.dart';

/// Uygulama yeniden kurulum tespiti ve restore süreci
class AppReinstallationService {
  static const String _firstRunKey = 'app_first_run_completed';
  static const String _lastUserIdKey = 'last_authenticated_user_id';
  static const String _installationIdKey = 'app_installation_id';
  
  final AuthenticationGuard _authGuard;
  final DataRestorationService _restorationService;
  
  final StreamController<ReinstallationStatus> _statusController = StreamController<ReinstallationStatus>.broadcast();

  AppReinstallationService(this._authGuard, this._restorationService);

  /// Status stream
  Stream<ReinstallationStatus> get statusStream => _statusController.stream;

  /// Uygulama başlangıcında reinstallation kontrolü yap
  Future<ReinstallationDetectionResult> detectReinstallation() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // İlk çalışma kontrolü
      final isFirstRun = !prefs.containsKey(_firstRunKey);
      
      if (isFirstRun) {
        // Tamamen yeni kurulum
        await _markFirstRunCompleted();
        return ReinstallationDetectionResult(
          isReinstallation: false,
          isFirstRun: true,
          hasCloudData: false,
        );
      }

      // Mevcut kullanıcı kontrolü
      final currentUserId = _authGuard.currentUserId;
      final lastUserId = prefs.getString(_lastUserIdKey);
      
      if (currentUserId != null && currentUserId == lastUserId) {
        // Aynı kullanıcı, normal çalışma
        return ReinstallationDetectionResult(
          isReinstallation: false,
          isFirstRun: false,
          hasCloudData: await _checkCloudDataExists(),
        );
      }

      // Farklı kullanıcı veya kullanıcı değişikliği
      if (currentUserId != null) {
        await prefs.setString(_lastUserIdKey, currentUserId);
        
        return ReinstallationDetectionResult(
          isReinstallation: lastUserId != null, // Önceki kullanıcı varsa reinstallation
          isFirstRun: false,
          hasCloudData: await _checkCloudDataExists(),
          previousUserId: lastUserId,
          currentUserId: currentUserId,
        );
      }

      // Kullanıcı giriş yapmamış
      return ReinstallationDetectionResult(
        isReinstallation: false,
        isFirstRun: false,
        hasCloudData: false,
      );

    } catch (e) {
      return ReinstallationDetectionResult(
        isReinstallation: false,
        isFirstRun: true,
        hasCloudData: false,
        error: e.toString(),
      );
    }
  }

  /// Cloud'da veri olup olmadığını kontrol et
  Future<bool> _checkCloudDataExists() async {
    try {
      if (!await _authGuard.isAuthenticated()) {
        return false;
      }

      // DataRestorationService'den veri tespiti yap
      return await _restorationService.hasCloudData();
    } catch (e) {
      return false;
    }
  }

  /// İlk çalışmayı tamamlandı olarak işaretle
  Future<void> _markFirstRunCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_firstRunKey, true);
      
      // Installation ID oluştur
      final installationId = DateTime.now().millisecondsSinceEpoch.toString();
      await prefs.setString(_installationIdKey, installationId);
    } catch (e) {
      // Hata durumunda devam et
    }
  }

  /// Restore process'ini başlat
  Future<RestoreProcessResult> startRestoreProcess() async {
    _statusController.add(ReinstallationStatus.detectingData);
    
    try {
      // Önce authentication kontrolü
      if (!await _authGuard.isAuthenticated()) {
        _statusController.add(ReinstallationStatus.authenticationRequired);
        return RestoreProcessResult(
          success: false,
          error: 'Authentication required for data restoration',
        );
      }

      _statusController.add(ReinstallationStatus.restoring);
      
      // Auto restore başlat
      final result = await _restorationService.performAutoRestore();
      
      if (result.success) {
        _statusController.add(ReinstallationStatus.completed);
        
        // Kullanıcı ID'sini kaydet
        await _updateLastUserId();
        
        return RestoreProcessResult(
          success: true,
          restoredItems: result.restoredItems,
          message: result.message,
        );
      } else {
        _statusController.add(ReinstallationStatus.error);
        return RestoreProcessResult(
          success: false,
          error: result.error,
        );
      }
      
    } catch (e) {
      _statusController.add(ReinstallationStatus.error);
      return RestoreProcessResult(
        success: false,
        error: 'Restore process failed: ${e.toString()}',
      );
    }
  }

  /// Fresh start seçeneği
  Future<void> startFresh() async {
    try {
      // Cache'i temizle
      await _restorationService.clearLocalCache();
      
      // Kullanıcı ID'sini güncelle
      await _updateLastUserId();
      
      _statusController.add(ReinstallationStatus.freshStart);
    } catch (e) {
      _statusController.add(ReinstallationStatus.error);
    }
  }

  /// Son kullanıcı ID'sini güncelle
  Future<void> _updateLastUserId() async {
    try {
      final currentUserId = _authGuard.currentUserId;
      if (currentUserId != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_lastUserIdKey, currentUserId);
      }
    } catch (e) {
      // Hata durumunda devam et
    }
  }

  /// Kullanıcı seçimi için restore options'ları sun
  RestoreOptions getRestoreOptions(ReinstallationDetectionResult detection) {
    if (detection.isFirstRun) {
      return RestoreOptions(
        showRestoreOption: false,
        showFreshStartOption: true,
        recommendedAction: RestoreAction.freshStart,
        message: 'Sunshine Life Hub\'a hoş geldiniz! Yeni bir hesap oluşturun.',
      );
    }

    if (detection.isReinstallation && detection.hasCloudData) {
      return RestoreOptions(
        showRestoreOption: true,
        showFreshStartOption: true,
        recommendedAction: RestoreAction.restore,
        message: 'Cloud\'da verileriniz bulundu. Geri yüklemek ister misiniz?',
      );
    }

    if (detection.hasCloudData) {
      return RestoreOptions(
        showRestoreOption: true,
        showFreshStartOption: true,
        recommendedAction: RestoreAction.restore,
        message: 'Önceki verileriniz bulundu. Geri yüklemek ister misiniz?',
      );
    }

    return RestoreOptions(
      showRestoreOption: false,
      showFreshStartOption: true,
      recommendedAction: RestoreAction.freshStart,
      message: 'Cloud\'da veri bulunamadı. Yeni başlayın.',
    );
  }

  /// Installation bilgilerini al
  Future<InstallationInfo> getInstallationInfo() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      return InstallationInfo(
        isFirstRun: !prefs.containsKey(_firstRunKey),
        installationId: prefs.getString(_installationIdKey),
        lastUserId: prefs.getString(_lastUserIdKey),
        currentUserId: _authGuard.currentUserId,
      );
    } catch (e) {
      return InstallationInfo(
        isFirstRun: true,
        installationId: null,
        lastUserId: null,
        currentUserId: null,
        error: e.toString(),
      );
    }
  }

  /// Dispose
  void dispose() {
    _statusController.close();
  }
}

/// Reinstallation tespit sonucu
class ReinstallationDetectionResult {
  final bool isReinstallation;
  final bool isFirstRun;
  final bool hasCloudData;
  final String? previousUserId;
  final String? currentUserId;
  final String? error;

  const ReinstallationDetectionResult({
    required this.isReinstallation,
    required this.isFirstRun,
    required this.hasCloudData,
    this.previousUserId,
    this.currentUserId,
    this.error,
  });
}

/// Restore process sonucu
class RestoreProcessResult {
  final bool success;
  final String? error;
  final String? message;
  final List<RestoredItem>? restoredItems;

  const RestoreProcessResult({
    required this.success,
    this.error,
    this.message,
    this.restoredItems,
  });
}

/// Restore seçenekleri
class RestoreOptions {
  final bool showRestoreOption;
  final bool showFreshStartOption;
  final RestoreAction recommendedAction;
  final String message;

  const RestoreOptions({
    required this.showRestoreOption,
    required this.showFreshStartOption,
    required this.recommendedAction,
    required this.message,
  });
}

/// Installation bilgileri
class InstallationInfo {
  final bool isFirstRun;
  final String? installationId;
  final String? lastUserId;
  final String? currentUserId;
  final String? error;

  const InstallationInfo({
    required this.isFirstRun,
    this.installationId,
    this.lastUserId,
    this.currentUserId,
    this.error,
  });
}

/// Enums
enum ReinstallationStatus { 
  detectingData, 
  authenticationRequired, 
  restoring, 
  completed, 
  error, 
  freshStart 
}

enum RestoreAction { restore, freshStart }

/// App Reinstallation Service Provider
final appReinstallationServiceProvider = Provider<AppReinstallationService>((ref) {
  final authGuard = ref.watch(authenticationGuardProvider);
  final restorationService = ref.watch(dataRestorationServiceProvider);
  
  final service = AppReinstallationService(authGuard, restorationService);
  ref.onDispose(() => service.dispose());
  
  return service;
});

/// Reinstallation Status Provider
final reinstallationStatusProvider = StreamProvider<ReinstallationStatus>((ref) {
  final service = ref.watch(appReinstallationServiceProvider);
  return service.statusStream;
});

/// Installation Info Provider
final installationInfoProvider = FutureProvider<InstallationInfo>((ref) async {
  final service = ref.watch(appReinstallationServiceProvider);
  return await service.getInstallationInfo();
});