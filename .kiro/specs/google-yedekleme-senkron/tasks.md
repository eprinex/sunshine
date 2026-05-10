# Implementation Plan: Google Yedekleme & Senkronizasyon

- [x] 1. Setup ve Dependencies





  - pubspec.yaml'a gerekli paketleri ekle (google_sign_in, googleapis, flutter_secure_storage, vb.)
  - Android ve iOS için Google Sign-In konfigürasyonu yap
  - Google Cloud Console'da OAuth 2.0 credentials oluştur
  - _Requirements: 1.1, 1.2, 7.5_



- [x] 2. Google Authentication Service


  - GoogleAuthService sınıfını oluştur
  - signIn() metodunu implement et
  - signOut() metodunu implement et
  - getCurrentUser() metodunu implement et
  - getAccessToken() metodunu implement et
  - _Requirements: 1.2, 1.3, 1.4, 1.5_

- [ ]* 2.1 GoogleAuthService unit testleri
  - Sign-in flow testleri
  - Sign-out testleri
  - Token refresh testleri
  - Error handling testleri

- [x] 3. Secure Storage Service


  - SecureStorageService sınıfını oluştur
  - Token storage metodlarını implement et
  - Encryption/decryption metodlarını ekle
  - _Requirements: 7.1, 7.3, 7.4_

- [ ]* 3.1 SecureStorageService unit testleri
  - Token storage/retrieval testleri
  - Encryption testleri
  - Clear data testleri

- [x] 4. Google Drive Service


  - GoogleDriveService sınıfını oluştur
  - uploadFile() metodunu implement et
  - downloadFile() metodunu implement et
  - listFiles() metodunu implement et
  - deleteFile() metodunu implement et
  - getStorageInfo() metodunu implement et
  - _Requirements: 2.2, 3.2, 4.4_

- [ ]* 4.1 GoogleDriveService unit testleri
  - File upload/download testleri
  - File listing testleri
  - Error handling testleri
  - Rate limiting testleri

- [x] 5. Local Storage Service Enhancement


  - Mevcut storage service'i sync tracking için genişlet
  - markAsSynced() metodunu ekle
  - getUnsyncedKeys() metodunu ekle
  - Timestamp tracking ekle
  - _Requirements: 2.1, 3.3, 6.2_

- [ ]* 5.1 Local storage sync tracking testleri
  - Sync status tracking testleri
  - Unsynced items query testleri

- [x] 6. Sync Service - Core

  - SyncService sınıfını oluştur
  - Sync queue management implement et
  - queueForSync() metodunu implement et
  - Retry logic with exponential backoff ekle
  - _Requirements: 2.1, 2.4, 6.2, 6.3_

- [x] 7. Sync Service - Upload

  - syncUp() metodunu implement et
  - Batch upload logic ekle
  - Upload progress tracking ekle
  - _Requirements: 2.2, 2.3_

- [x] 8. Sync Service - Download

  - syncDown() metodunu implement et
  - Conflict resolution logic implement et (timestamp-based)
  - Download progress tracking ekle
  - _Requirements: 3.2, 3.3, 3.4_

- [x] 9. Sync Service - Full Sync

  - fullSync() metodunu implement et (upload + download)
  - Sync status stream implement et
  - _Requirements: 3.1, 3.5, 5.1, 5.2_

- [ ]* 9.1 SyncService unit testleri
  - Queue management testleri
  - Conflict resolution testleri
  - Retry logic testleri
  - Offline behavior testleri

- [x] 10. Auth Provider (Riverpod)

  - AuthNotifier ve AuthState oluştur
  - Sign-in/sign-out state management
  - User profile state management
  - _Requirements: 1.4, 1.5, 4.2_

- [x] 11. Sync Provider (Riverpod)

  - SyncNotifier ve SyncState oluştur
  - Sync status state management
  - Auto-sync logic implement et
  - _Requirements: 2.1, 3.4, 4.3, 8.2, 8.3_

- [x] 12. Connectivity Service

  - ConnectivityService oluştur
  - Network status monitoring
  - Wi-Fi detection
  - Online/offline state management
  - _Requirements: 6.1, 6.4, 8.5_

- [x] 13. Login Screen

  - Google Sign-In UI oluştur
  - "Google ile Giriş Yap" butonu ekle
  - Loading state göster
  - Error handling UI
  - _Requirements: 1.1, 1.2_

- [x] 14. Profile Screen

  - Profile screen UI oluştur
  - User info display (photo, name, email)
  - Sync status display (last sync time, pending changes)
  - Storage usage display
  - Manual sync button
  - Sign-out button
  - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 5.1, 5.2_

- [x] 15. Sync Settings Screen

  - Settings screen oluştur veya mevcut settings'e ekle
  - "Otomatik Senkronizasyon" toggle
  - "Sadece Wi-Fi'de Senkronize Et" toggle
  - _Requirements: 8.1, 8.2, 8.3, 8.4, 8.5_

- [x] 16. Sync Indicators UI

  - App bar'a sync indicator ekle
  - Offline indicator ekle
  - Sync progress indicator ekle
  - _Requirements: 2.3, 3.4, 6.4_

- [x] 17. First-Time Setup Flow

  - İlk açılışta welcome screen göster
  - Backup restore dialog implement et
  - Restore progress UI
  - _Requirements: 9.1, 9.2, 9.3, 9.4, 9.5_

- [x] 18. Auto-Sync Integration

  - Mevcut data modification noktalarına sync trigger ekle
  - Project create/update/delete'de sync queue'ya ekle
  - Folder operations'da sync queue'ya ekle
  - Annotation operations'da sync queue'ya ekle
  - _Requirements: 2.1, 2.2_

- [x] 19. Background Sync (WorkManager)

  - WorkManager setup
  - Periodic sync task oluştur (15 dakikada bir)
  - Battery optimization handling
  - _Requirements: 2.2, 6.3_

- [x] 20. Error Handling UI

  - Network error messages
  - Auth error handling ve re-login prompt
  - Storage quota error messages
  - Generic error dialog with retry
  - _Requirements: 10.1, 10.2, 10.3, 10.4, 10.5_

- [ ]* 21. Integration Tests
  - End-to-end sync test
  - Offline-online transition test
  - Conflict resolution test
  - First-time restore test

- [ ]* 22. Property-Based Tests
  - **Property 1: Token Persistence** - _Validates: Requirements 1.3, 1.5_
  - **Property 3: Queue Ordering** - _Validates: Requirements 2.1, 3.3_
  - **Property 4: Conflict Resolution** - _Validates: Requirements 3.3_
  - **Property 5: Offline Queue Preservation** - _Validates: Requirements 6.2, 6.3_

- [x] 23. Final Checkpoint


  - Ensure all tests pass, ask the user if questions arise.
