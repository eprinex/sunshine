# 🔐 Auth & Cloud

#feature #auth #firebase #google

---

## Özet
Kullanıcı kimlik doğrulama ve bulut senkronizasyon sistemi.

---

## 📁 İlgili Dosyalar

| Dosya | Açıklama |
|---|---|
| `lib/features/auth/auth_service.dart` | Ana auth servisi |
| `lib/features/auth/auth_controller.dart` | State yönetimi |
| `lib/features/auth/auth_screen.dart` | Giriş ekranı |
| `lib/features/auth/google_auth_service.dart` | Google Sign-In |
| `lib/features/auth/secure_storage_service.dart` | Güvenli token saklama |
| `lib/features/cloud/` | Cloud servisleri |

---

## 🔑 Auth Yöntemleri

- [ ] Email / Password
- [ ] Google Sign-In
- [ ] Anonim giriş

---

## ☁️ Firebase Servisleri

| Servis | Kullanım |
|---|---|
| Firebase Auth | Kullanıcı yönetimi |
| Cloud Firestore | Veri senkronizasyonu |
| Firebase Storage | Dosya/resim depolama |

---

## 🔒 Güvenlik

- Tokenlar `flutter_secure_storage` ile şifreli saklanıyor
- Firestore kuralları: `firestore.rules`
- Storage kuralları: `storage.rules`

---

## 🔗 Bağlantılar

- [[Sync & Backup]] — Auth sonrası sync başlıyor
- [[Tech Stack]] — Firebase yapılandırması

---

## 📝 Notlar

