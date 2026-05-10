# 🚀 Hızlı Kurulum Rehberi

Bu rehber Google Sign-In'i çalıştırmak için gereken minimum adımları içerir.

## ✅ Tamamlanmış Adımlar

1. ✅ Paketler yüklendi (pubspec.yaml)
2. ✅ GoogleAuthService oluşturuldu
3. ✅ Kod yapısı hazır

## ⏳ Yapılması Gerekenler

### 1. Google Cloud Console'da Proje Oluştur

1. [Google Cloud Console](https://console.cloud.google.com/) 'a git
2. Yeni proje oluştur: **"Sunshine Life Hub"**
3. Projeyi seç

### 2. Google Drive API'yi Aktifleştir

1. Sol menü > **APIs & Services** > **Library**
2. "Google Drive API" ara
3. **ENABLE** tıkla

### 3. OAuth Consent Screen Ayarla

1. Sol menü > **APIs & Services** > **OAuth consent screen**
2. **External** seç > **CREATE**
3. Doldur:
   - App name: `Sunshine Life Hub`
   - User support email: (email'in)
   - Developer contact: (email'in)
4. **SAVE AND CONTINUE**
5. Scopes ekle:
   - `.../auth/drive.appdata`
   - `.../auth/userinfo.profile`
   - `.../auth/userinfo.email`
6. **SAVE AND CONTINUE**
7. Test users ekle (kendi email'ini ekle)
8. **SAVE AND CONTINUE**

### 4. Android Client ID Oluştur

#### 4a. SHA-1 Fingerprint Al

Terminal'de çalıştır:

```powershell
# Debug SHA-1 (test için)
keytool -list -v -keystore %USERPROFILE%\.android\debug.keystore -alias androiddebugkey -storepass android -keypass android

# Release SHA-1 (production için)
keytool -list -v -keystore sunshine-release-key.jks -alias sunshine-key
```

SHA-1 değerini kopyala (örnek: `AA:BB:CC:DD:...`)

#### 4b. Android Credentials Oluştur

1. **APIs & Services** > **Credentials**
2. **CREATE CREDENTIALS** > **OAuth client ID**
3. Application type: **Android**
4. Name: `Sunshine Life Hub Android`
5. Package name: `com.sunshine.sunshine_life_hub`
6. SHA-1: (yukarıda aldığın değeri yapıştır)
7. **CREATE**
8. Client ID'yi kopyala

### 5. Client ID'leri Güncelle

`lib/core/config/google_config.dart` dosyasını aç ve değiştir:

```dart
static const String androidClientId = 'BURAYA-ANDROID-CLIENT-ID-YAPISTIR';
static const String iosClientId = 'BURAYA-ANDROID-CLIENT-ID-YAPISTIR'; // Şimdilik aynısı
static const String webClientId = 'BURAYA-ANDROID-CLIENT-ID-YAPISTIR'; // Şimdilik aynısı
```

### 6. Test Et!

```powershell
flutter run
```

Uygulamada "Google ile Giriş Yap" butonuna tıkla.

## 🐛 Sorun Giderme

### "Sign in failed: PlatformException"
- SHA-1 doğru mu kontrol et
- Package name doğru mu: `com.sunshine.sunshine_life_hub`
- Google Cloud Console'da credentials oluşturuldu mu?

### "This app isn't verified"
- Normal! **Advanced** > **Go to Sunshine Life Hub** tıkla
- Test users'a email'ini ekle

### "API not enabled"
- Google Drive API'yi enable et
- 5-10 dakika bekle (propagation süresi)

## 📝 Notlar

- Test için sadece debug SHA-1 yeterli
- Production için release SHA-1 gerekli
- iOS için ayrı setup gerekli (şimdilik Android yeterli)

## ✅ Başarı Kontrolü

Giriş yaptıktan sonra:
1. Profile ekranında kullanıcı bilgileri görünmeli
2. Email, isim, fotoğraf gösterilmeli
3. "Çıkış Yap" butonu çalışmalı

