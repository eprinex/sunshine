# Firebase Kurulum Talimatları

## ÖNEMLİ: Firebase API'lerini Aktifleştirin

Uygulamanızda şu hatayı alıyorsanız:
```
Cloud Firestore API has not been used in project superapp-9d985 before or it is disabled
```

Aşağıdaki adımları takip edin:

## 1. Firestore API'yi Aktifleştirin

### Yöntem 1: Doğrudan Link (En Hızlı)
Şu linke tıklayın ve "Enable" butonuna basın:
https://console.developers.google.com/apis/api/firestore.googleapis.com/overview?project=superapp-9d985

### Yöntem 2: Firebase Console Üzerinden
1. https://console.firebase.google.com/ adresine gidin
2. "superapp-9d985" projesini seçin
3. Sol menüden **Firestore Database** seçin
4. **Create database** butonuna tıklayın
5. **Start in production mode** seçin (security rules zaten hazır)
6. Location: **europe-west** veya **us-central** seçin
7. **Enable** butonuna tıklayın

## 2. Firebase Storage'ı Aktifleştirin

1. Firebase Console'da sol menüden **Storage** seçin
2. **Get Started** butonuna tıklayın
3. **Start in production mode** seçin
4. Location: Firestore ile aynı bölgeyi seçin
5. **Done** butonuna tıklayın

## 3. Security Rules'ları Deploy Edin

### Firestore Rules
1. Firebase Console → **Firestore Database** → **Rules**
2. `firestore.rules` dosyasının içeriğini kopyalayın
3. Rules editörüne yapıştırın
4. **Publish** butonuna tıklayın

### Storage Rules
1. Firebase Console → **Storage** → **Rules**
2. `storage.rules` dosyasının içeriğini kopyalayın
3. Rules editörüne yapıştırın
4. **Publish** butonuna tıklayın

## 4. Uygulamayı Yeniden Başlatın

API'ler aktifleştirildikten sonra:
1. Uygulamayı tamamen kapatın
2. Uygulamayı yeniden başlatın
3. Google ile giriş yapın
4. Yedekleme/geri yükleme işlemlerini deneyin

## Sorun Giderme

### "Permission Denied" Hatası
- Security rules'ların doğru deploy edildiğinden emin olun
- Firebase Console'da Authentication → Users bölümünden kullanıcınızın UID'sini kontrol edin
- Firestore'da `user_backups/{userId}` yolunun doğru olduğundan emin olun

### "API Not Enabled" Hatası Devam Ediyorsa
- 5-10 dakika bekleyin (API aktivasyonu zaman alabilir)
- Tarayıcı cache'ini temizleyin
- Uygulamayı tamamen kapatıp yeniden açın

### Geri Yükleme Çalışmıyorsa
- Firebase Console → Firestore Database'de `user_backups` koleksiyonunu kontrol edin
- Verilerinizin orada olduğundan emin olun
- Storage'da `users/{userId}/photos/` klasöründe fotoğrafların olduğunu kontrol edin

## Hızlı Kontrol Listesi

- [ ] Firestore API aktif
- [ ] Storage aktif
- [ ] Firestore rules deploy edildi
- [ ] Storage rules deploy edildi
- [ ] Uygulama yeniden başlatıldı
- [ ] Google ile giriş yapıldı
- [ ] Yedekleme test edildi
- [ ] Geri yükleme test edildi

## İletişim

Sorun devam ederse:
1. Firebase Console'da Firestore ve Storage'ın aktif olduğunu doğrulayın
2. Uygulama loglarını kontrol edin
3. Security rules'ların doğru olduğundan emin olun
