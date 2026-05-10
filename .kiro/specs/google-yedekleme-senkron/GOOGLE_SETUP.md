# Google Cloud Console Setup Guide

Bu dosya, Google Sign-In ve Google Drive API'yi kullanmak için gerekli Google Cloud Console konfigürasyonunu açıklar.

## 1. Google Cloud Console'da Proje Oluşturma

1. [Google Cloud Console](https://console.cloud.google.com/) adresine gidin
2. Yeni bir proje oluşturun veya mevcut projeyi seçin
3. Proje adı: `Sunshine Life Hub`

## 2. Google Drive API'yi Etkinleştirme

1. Sol menüden **APIs & Services** > **Library** seçin
2. "Google Drive API" aratın
3. **Enable** butonuna tıklayın

## 3. OAuth 2.0 Credentials Oluşturma

### Android için:

1. **APIs & Services** > **Credentials** seçin
2. **Create Credentials** > **OAuth client ID** seçin
3. Application type: **Android**
4. Name: `Sunshine Life Hub Android`
5. Package name: `com.example.sunshine_life_hub` (pubspec.yaml'dan alın)
6. SHA-1 certificate fingerprint almak için:
   ```bash
   # Debug için
   keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
   
   # Release için (production)
   keytool -list -v -keystore /path/to/your/keystore.jks -alias your-key-alias
   ```
7. SHA-1'i yapıştırın ve **Create** tıklayın

### iOS için:

1. **Create Credentials** > **OAuth client ID** seçin
2. Application type: **iOS**
3. Name: `Sunshine Life Hub iOS`
4. Bundle ID: `com.example.sunshineLifeHub` (ios/Runner.xcodeproj'den alın)
5. **Create** tıklayın
6. İndirilen `GoogleService-Info.plist` dosyasını `ios/Runner/` klasörüne kopyalayın

### Web için (OAuth consent screen):

1. **OAuth consent screen** seçin
2. User Type: **External** seçin
3. App name: `Sunshine Life Hub`
4. User support email: Kendi email'iniz
5. Developer contact: Kendi email'iniz
6. **Save and Continue**
7. Scopes ekleyin:
   - `https://www.googleapis.com/auth/drive.appdata`
   - `https://www.googleapis.com/auth/userinfo.profile`
   - `https://www.googleapis.com/auth/userinfo.email`
8. Test users ekleyin (development için)

## 4. Android Konfigürasyonu

`android/app/build.gradle` dosyasına ekleyin:

```gradle
dependencies {
    // ... diğer dependencies
    implementation 'com.google.android.gms:play-services-auth:20.7.0'
}
```

## 5. iOS Konfigürasyonu

`ios/Runner/Info.plist` dosyasına ekleyin:

```xml
<key>CFBundleURLTypes</key>
<array>
    <dict>
        <key>CFBundleTypeRole</key>
        <string>Editor</string>
        <key>CFBundleURLSchemes</key>
        <array>
            <!-- Reversed client ID from GoogleService-Info.plist -->
            <string>com.googleusercontent.apps.YOUR-CLIENT-ID</string>
        </array>
    </dict>
</array>
```

## 6. Client ID'leri Kaydetme

Oluşturulan Client ID'leri not edin:
- **Android Client ID**: `xxx.apps.googleusercontent.com`
- **iOS Client ID**: `yyy.apps.googleusercontent.com`
- **Web Client ID**: `zzz.apps.googleusercontent.com` (OAuth consent için)

Bu ID'ler `lib/core/config/google_config.dart` dosyasında kullanılacak.

## 7. Test Kullanıcıları Ekleme

Development sırasında sadece test kullanıcıları giriş yapabilir:
1. **OAuth consent screen** > **Test users** seçin
2. **Add Users** tıklayın
3. Test email adreslerini ekleyin

## 8. Production'a Geçiş

Production için:
1. OAuth consent screen'i **Publishing status** > **Publish App** ile yayınlayın
2. Google'ın verification sürecini tamamlayın
3. Release keystore ile yeni SHA-1 oluşturun ve credentials'a ekleyin

## Notlar

- **appDataFolder** scope'u kullanıyoruz, bu sayede veriler kullanıcının Drive'ında gizli kalır
- Test sırasında "This app isn't verified" uyarısı normal, **Advanced** > **Go to App** ile devam edin
- Production'da verification gereklidir
