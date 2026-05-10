import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/firebase_realtime_service.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/auth_integration_service.dart';

/// Takım işbirliği sistemini başlatan servis
class TeamCollaborationInitService {
  final FirebaseRealtimeService _realtimeService;
  final AuthIntegrationService _authIntegrationService;
  final FirebaseAuth _auth;
  
  bool _isInitialized = false;

  TeamCollaborationInitService(
    this._realtimeService,
    this._authIntegrationService,
    this._auth,
  );

  /// Takım işbirliği sistemini başlatır
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Firebase Realtime Service'i başlat
      await _realtimeService.initialize();
      
      // Auth state değişikliklerini dinle
      _auth.authStateChanges().listen(_handleAuthStateChange);
      
      // Mevcut kullanıcı varsa session başlat
      final currentUser = _auth.currentUser;
      if (currentUser != null) {
        await _handleUserSignIn(currentUser);
      }
      
      _isInitialized = true;
      print('Takım işbirliği sistemi başlatıldı');
    } catch (e) {
      print('Takım işbirliği sistemi başlatılamadı: $e');
      rethrow;
    }
  }

  /// Auth state değişikliklerini işler
  void _handleAuthStateChange(User? user) {
    if (user != null) {
      _handleUserSignIn(user);
    } else {
      _handleUserSignOut();
    }
  }

  /// Kullanıcı giriş yaptığında çalışır
  Future<void> _handleUserSignIn(User user) async {
    try {
      // Kullanıcı session'ını başlat
      await _authIntegrationService.startUserSession(user.uid);
      
      // Kullanıcı verilerini senkronize et
      await _authIntegrationService.syncUserData();
      
      print('Kullanıcı session başlatıldı: ${user.uid}');
    } catch (e) {
      print('Kullanıcı session başlatılamadı: $e');
    }
  }

  /// Kullanıcı çıkış yaptığında çalışır
  Future<void> _handleUserSignOut() async {
    try {
      // Tüm aktif session'ları sonlandır
      print('Kullanıcı çıkış yaptı, session sonlandırılıyor');
    } catch (e) {
      print('Session sonlandırılamadı: $e');
    }
  }

  /// Servisi temizler
  void dispose() {
    _realtimeService.dispose();
    _isInitialized = false;
  }

  /// Sistem başlatılmış mı kontrol eder
  bool get isInitialized => _isInitialized;
}

// Provider
final teamCollaborationInitServiceProvider = Provider<TeamCollaborationInitService>((ref) {
  final realtimeService = FirebaseRealtimeService();
  final authIntegrationService = ref.watch(authIntegrationServiceProvider);
  final auth = FirebaseAuth.instance;
  
  return TeamCollaborationInitService(
    realtimeService,
    authIntegrationService,
    auth,
  );
});

// Initialization provider
final teamCollaborationInitProvider = FutureProvider<void>((ref) async {
  final initService = ref.watch(teamCollaborationInitServiceProvider);
  await initService.initialize();
});