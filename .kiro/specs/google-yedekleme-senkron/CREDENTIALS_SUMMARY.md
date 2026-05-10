# 🔑 Google Cloud Credentials Özeti

## ✅ Hazır Bilgiler

### Package Name
```
com.sunshine.sunshine_life_hub
```

### Debug SHA-1 (Test için)
```
18:05:3B:0B:05:D4:41:35:DB:87:E5:EE:D7:ED:D2:38:70:73:08:DA
```

## 📋 Yapılacaklar Listesi

### 1. Google Cloud Console'da Proje Oluştur
- [ ] [console.cloud.google.com](https://console.cloud.google.com/) 'a git
- [ ] Yeni proje oluştur: "Sunshine Life Hub"

### 2. Google Drive API'yi Aktifleştir
- [ ] APIs & Services > Library
- [ ] "Google Drive API" ara ve ENABLE

### 3. OAuth Consent Screen
- [ ] APIs & Services > OAuth consent screen
- [ ] External seç
- [ ] App name: `Sunshine Life Hub`
- [ ] Email'lerini gir
- [ ] Scopes ekle:
  - `drive.appdata`
  - `userinfo.profile`
  - `userinfo.email`
- [ ] Test users'a email'ini ekle

### 4. Android OAuth Client ID Oluştur
- [ ] APIs & Services > Credentials
- [ ] CREATE CREDENTIALS > OAuth client ID
- [ ] Application type: **Android**
- [ ] Name: `Sunshine Life Hub Android Debug`
- [ ] Package name: `com.sunshine.sunshine_life_hub`
- [ ] SHA-1: `18:05:3B:0B:05:D4:41:35:DB:87:E5:EE:D7:ED:D2:38:70:73:08:DA`
- [ ] CREATE
- [ ] **Client ID'yi kopyala!**

### 5. Client ID'yi Koda Ekle
- [ ] `lib/core/config/google_config.dart` dosyasını aç
- [ ] `androidClientId` değerini değiştir
- [ ] Örnek: `162243765356-xxx.apps.googleusercontent.com`

### 6. Test Et
```powershell
flutter run
```

## 🎯 Başarı Kriterleri

Giriş yaptıktan sonra:
- ✅ Profile ekranında kullanıcı bilgileri görünmeli
- ✅ Email, isim, fotoğraf gösterilmeli
- ✅ "Çıkış Yap" butonu çalışmalı
- ✅ Sync durumu gösterilmeli

## 🐛 Sorun Giderme

### "Sign in failed: PlatformException"
- SHA-1 doğru girildi mi?
- Package name doğru mu?
- Client ID oluşturuldu mu?
- 5-10 dakika bekle (propagation)

### "This app isn't verified"
- Normal! **Advanced** > **Go to App** tıkla
- Test users'a email eklenmiş mi?

### "API not enabled"
- Google Drive API enable edildi mi?
- 5-10 dakika bekle

## 📚 Ek Kaynaklar

- `QUICK_SETUP.md` - Detaylı adım adım rehber
- `SHA1_KEYS.md` - SHA-1 bilgileri
- `GET_RELEASE_SHA1.md` - Release SHA-1 alma
- `GOOGLE_SETUP.md` - Tam dokümantasyon

