# Requirements Document

## Introduction

Bu özellik, kullanıcıların Google hesapları ile giriş yaparak tüm proje verilerini otomatik olarak Google Drive'a yedeklemelerini ve cihazlar arası senkronize etmelerini sağlar. Ayrıca kullanıcı profil bilgilerini Google'dan çekerek uygulamada gösterir.

## Glossary

- **System**: Sunshine Life Hub uygulaması
- **User**: Uygulamayı kullanan kişi
- **Google Account**: Kullanıcının Google hesabı
- **Google Drive**: Google'ın bulut depolama servisi
- **Sync**: Verilerin cihazlar arası senkronizasyonu
- **Backup**: Verilerin yedeklenmesi
- **Profile**: Kullanıcı profil bilgileri (ad, email, profil fotoğrafı)
- **Project Data**: Projeler, klasörler, annotation'lar ve ayarlar
- **Auto-sync**: Otomatik senkronizasyon

## Requirements

### Requirement 1: Google Hesabı ile Giriş

**User Story:** As a user, I want to sign in with my Google account, so that I can backup and sync my data across devices.

#### Acceptance Criteria

1. WHEN the user opens the app for the first time, THE System SHALL display a welcome screen with "Google ile Giriş Yap" button
2. WHEN the user taps the "Google ile Giriş Yap" button, THE System SHALL initiate Google Sign-In flow
3. WHEN the user successfully signs in, THE System SHALL store the user's authentication token securely
4. WHEN the user signs in, THE System SHALL fetch and display the user's profile information (name, email, photo)
5. WHEN the user is already signed in, THE System SHALL automatically authenticate on app launch

### Requirement 2: Otomatik Veri Yedekleme

**User Story:** As a user, I want my data to be automatically backed up to Google Drive, so that I don't lose my work.

#### Acceptance Criteria

1. WHEN the user creates or modifies a project, THE System SHALL automatically queue the data for backup
2. WHEN the app has internet connection, THE System SHALL upload queued data to Google Drive within 5 seconds
3. WHEN the backup is successful, THE System SHALL mark the data as synced and display a sync indicator
4. WHEN the backup fails, THE System SHALL retry up to 3 times with exponential backoff
5. WHEN all retry attempts fail, THE System SHALL notify the user and keep the data in queue

### Requirement 3: Otomatik Veri Senkronizasyonu

**User Story:** As a user, I want my data to sync automatically across my devices, so that I can access my work from anywhere.

#### Acceptance Criteria

1. WHEN the user opens the app, THE System SHALL check for new data on Google Drive
2. WHEN new data is found on Google Drive, THE System SHALL download and merge it with local data
3. WHEN there are conflicts between local and remote data, THE System SHALL use the most recent timestamp
4. WHEN sync is in progress, THE System SHALL display a sync indicator in the UI
5. WHEN sync completes, THE System SHALL refresh the UI to show updated data

### Requirement 4: Profil Ekranı

**User Story:** As a user, I want to view my profile information, so that I can see my account details and manage settings.

#### Acceptance Criteria

1. WHEN the user navigates to the profile screen, THE System SHALL display the user's Google profile photo
2. WHEN the user navigates to the profile screen, THE System SHALL display the user's name and email
3. WHEN the user navigates to the profile screen, THE System SHALL display sync status (last sync time, sync enabled/disabled)
4. WHEN the user navigates to the profile screen, THE System SHALL display storage usage (local and cloud)
5. WHEN the user taps "Çıkış Yap", THE System SHALL sign out the user and clear local authentication

### Requirement 5: Manuel Senkronizasyon

**User Story:** As a user, I want to manually trigger sync, so that I can ensure my data is up to date immediately.

#### Acceptance Criteria

1. WHEN the user taps the sync button in profile screen, THE System SHALL immediately start syncing data
2. WHEN manual sync is triggered, THE System SHALL show a progress indicator
3. WHEN manual sync completes successfully, THE System SHALL display a success message
4. WHEN manual sync fails, THE System SHALL display an error message with retry option
5. WHEN sync is already in progress, THE System SHALL disable the sync button

### Requirement 6: Çevrimdışı Çalışma

**User Story:** As a user, I want to use the app offline, so that I can work without internet connection.

#### Acceptance Criteria

1. WHEN the app has no internet connection, THE System SHALL allow full functionality with local data
2. WHEN the user makes changes offline, THE System SHALL queue them for sync when online
3. WHEN the app comes back online, THE System SHALL automatically sync queued changes
4. WHEN offline, THE System SHALL display an offline indicator in the UI
5. WHEN offline, THE System SHALL show the last sync time in profile screen

### Requirement 7: Veri Güvenliği

**User Story:** As a user, I want my data to be secure, so that my privacy is protected.

#### Acceptance Criteria

1. WHEN storing authentication tokens, THE System SHALL use secure storage (Flutter Secure Storage)
2. WHEN uploading data to Google Drive, THE System SHALL use HTTPS encryption
3. WHEN storing sensitive data locally, THE System SHALL encrypt it
4. WHEN the user signs out, THE System SHALL clear all cached authentication data
5. WHEN accessing Google Drive, THE System SHALL use OAuth 2.0 with appropriate scopes

### Requirement 8: Senkronizasyon Ayarları

**User Story:** As a user, I want to control sync settings, so that I can manage data usage and battery consumption.

#### Acceptance Criteria

1. WHEN the user navigates to settings, THE System SHALL display "Otomatik Senkronizasyon" toggle
2. WHEN the user disables auto-sync, THE System SHALL stop automatic syncing but allow manual sync
3. WHEN the user enables auto-sync, THE System SHALL resume automatic syncing
4. WHEN the user navigates to settings, THE System SHALL display "Sadece Wi-Fi'de Senkronize Et" option
5. WHEN "Sadece Wi-Fi'de Senkronize Et" is enabled, THE System SHALL only sync on Wi-Fi connection

### Requirement 9: İlk Kurulum Senkronizasyonu

**User Story:** As a user, I want to restore my data when signing in on a new device, so that I can continue my work seamlessly.

#### Acceptance Criteria

1. WHEN the user signs in on a new device, THE System SHALL check for existing backup on Google Drive
2. WHEN backup is found, THE System SHALL ask the user "Yedekten Geri Yükle" or "Yeni Başla"
3. WHEN the user chooses "Yedekten Geri Yükle", THE System SHALL download all data from Google Drive
4. WHEN restore is in progress, THE System SHALL show progress with percentage
5. WHEN restore completes, THE System SHALL navigate to the main screen with restored data

### Requirement 10: Hata Yönetimi

**User Story:** As a user, I want to be informed about sync errors, so that I can take appropriate action.

#### Acceptance Criteria

1. WHEN sync fails due to network error, THE System SHALL display "İnternet bağlantısı yok" message
2. WHEN sync fails due to authentication error, THE System SHALL prompt the user to sign in again
3. WHEN sync fails due to storage quota exceeded, THE System SHALL display "Google Drive depolama alanı dolu" message
4. WHEN sync fails due to unknown error, THE System SHALL display error details and "Tekrar Dene" button
5. WHEN multiple sync errors occur, THE System SHALL log them for debugging purposes
