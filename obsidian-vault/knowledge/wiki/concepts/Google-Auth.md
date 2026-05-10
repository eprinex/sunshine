---
title: Google Auth
type: concept
tags: [auth, google, oauth, firebase, flutter]
sources: [lib/features/auth/google_auth_service.dart, lib/features/auth/auth_service.dart]
created: 2026-04-19
updated: 2026-04-19
---

# Google Auth

## Özet
Google Sign-In ile kullanıcı kimlik doğrulama. Firebase Auth ile entegre çalışır.

## Detay

### Kullanılan Paketler

- `google_sign_in ^6.2.2` — Google OAuth akışı
- `firebase_auth ^5.3.4` — Firebase kimlik doğrulama
- `flutter_secure_storage ^9.2.2` — Token güvenli depolama
- `googleapis_auth ^1.6.0` — Google API yetkilendirme

### Servis Yapısı

```
features/auth/
├── auth_service.dart         ← JWT tabanlı backend auth
├── google_auth_service.dart  ← Google Sign-In entegrasyonu
├── secure_storage_service.dart ← Token yönetimi
└── auth_controller.dart      ← Riverpod controller
```

### Akış

1. `GoogleSignIn().signIn()` → Google hesap seçimi
2. `GoogleSignInAuthentication` → idToken + accessToken al
3. `GoogleAuthProvider.credential()` → Firebase credential oluştur
4. `FirebaseAuth.signInWithCredential()` → Firebase'e giriş
5. Token `flutter_secure_storage`'a kaydedilir

## Bağlantılar

- [[Firebase]]
- [[Riverpod]]
- [[Cloud Sync]]

## Kaynaklar

- [[lib/features/auth/google_auth_service.dart]]
- [[lib/features/auth/secure_storage_service.dart]]
