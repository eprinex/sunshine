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
