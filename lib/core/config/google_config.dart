/// Google Cloud Configuration
///
/// Bu dosya Google Sign-In ve Google Drive API için gerekli
/// configuration değerlerini içerir.
///
/// ÖNEMLI: Production'da bu değerleri environment variables'dan
/// veya secure config'den alın!
class GoogleConfig {
  // OAuth 2.0 Client IDs
  // google-services.json dosyasından alınan değerler
  static const String androidClientId =
      '461992560456-ekpt41krlubpg3qtnh6tvq9j88peogqt.apps.googleusercontent.com';
  static const String webClientId =
      '461992560456-gd66im5qe1ahq223440jbhrhooedo5ji.apps.googleusercontent.com';

  /// Firebase projesi web istemcisi — yalnızca Firebase idToken doğrulaması için (serverClientId).
  static const String firebaseWebClientId =
      '869609126212-p0kct7ncgfe9ugvfejk4vb2e67qtte24.apps.googleusercontent.com';

  /// Windows/Linux OAuth istemcisi — **Desktop app** tipinde oluşturulmalı.
  /// Google Cloud → Credentials → Create OAuth client ID → Desktop app
  /// Web client ID buraya YAZILMAZ (redirect_uri_mismatch verir).
  static const String desktopClientId =
      '869609126212-a1f30qc60fe8h717qu2rrhlq20280sd3.apps.googleusercontent.com';

  /// Masaüstü OAuth geri dönüş adresi (google_sign_in_dartio sabit port kullanır).
  static const int desktopOAuthPort = 8400;

  static String get desktopRedirectUri => 'http://127.0.0.1:$desktopOAuthPort';

  static bool get isDesktopOAuthConfigured =>
      desktopClientId.isNotEmpty &&
      !desktopClientId.startsWith('BURAYA-') &&
      desktopClientId != firebaseWebClientId &&
      desktopClientId != webClientId;

  static String get desktopOAuthSetupHint =>
      'Google Cloud Console → Credentials → OAuth client ID oluştur → '
      'Uygulama türü: Desktop app → Client ID\'yi google_config.dart '
      'desktopClientId alanına yapıştır.\n\n'
      'Düzenlemeniz gereken istemci: $firebaseWebClientId (Web — sadece Firebase için)\n'
      'Windows giriş istemcisi ayrı bir Desktop client olmalı.';

  // iOS Client ID - GoogleService-Info.plist dosyasından alınmalı
  // TODO: iOS için Firebase Console'dan GoogleService-Info.plist indirip CLIENT_ID değerini buraya ekleyin
  static const String iosClientId =
      '869609126212-vce7cd0ts5lptqt5nqji7tsqrm5isdad.apps.googleusercontent.com';

  // Google Drive API Scopes
  static const List<String> scopes = [
    'https://www.googleapis.com/auth/drive.appdata', // App-specific data folder
    'https://www.googleapis.com/auth/drive.file', // User created files
    'https://www.googleapis.com/auth/userinfo.profile', // User profile info
    'https://www.googleapis.com/auth/userinfo.email', // User email
  ];

  // App Data Folder
  // Google Drive'da app-specific data için özel klasör
  // Kullanıcı bu klasörü göremez, sadece uygulama erişebilir
  static const String appDataFolderName = 'appDataFolder';

  // File names in Drive
  static const String projectsFileName = 'projects.json';
  static const String foldersFileName = 'folders.json';
  static const String annotationsFolder = 'annotations';
  static const String settingsFileName = 'settings.json';
  static const String imagesFolder = 'images';
  static const String measurementsFileName = 'measurements.json';
  static const String tasksFileName = 'tasks.json';
  static const String notesFileName = 'notes.json';

  // Sync settings
  static const Duration syncInterval = Duration(minutes: 15);
  static const int maxRetries = 3;
  static const Duration initialRetryDelay = Duration(seconds: 2);

  // Storage keys
  static const String authTokenKey = 'google_auth_token';
  static const String refreshTokenKey = 'google_refresh_token';
  static const String userIdKey = 'google_user_id';
  static const String lastSyncTimeKey = 'last_sync_time';
  static const String autoSyncEnabledKey = 'auto_sync_enabled';
  static const String wifiOnlySyncKey = 'wifi_only_sync';
}
