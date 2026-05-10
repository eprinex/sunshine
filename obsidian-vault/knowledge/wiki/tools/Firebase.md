---
title: Firebase
type: tool
tags: [firebase, backend, auth, database, storage, google]
sources: [pubspec.yaml, android/app/google-services.json]
created: 2026-04-19
updated: 2026-04-19
---

# Firebase

## Özet
Google'ın BaaS (Backend as a Service) platformu. Sunshine Life Hub'da auth, veritabanı ve dosya depolama için kullanılıyor.

## Detay

### Kullanılan Servisler

| Servis | Paket | Kullanım |
|---|---|---|
| Firebase Auth | `firebase_auth ^5.3.4` | Kullanıcı kimlik doğrulama |
| Cloud Firestore | `cloud_firestore ^5.5.1` | NoSQL veritabanı |
| Firebase Storage | `firebase_storage ^12.3.7` | Dosya/medya depolama |
| Firebase Core | `firebase_core ^3.8.1` | Temel başlatma |

### Başlatma

```dart
await Firebase.initializeApp();
```

`main.dart` içinde uygulama başlarken çağrılır.

### Konfigürasyon Dosyaları

- Android: `android/app/google-services.json`
- iOS: `ios/Runner/GoogleService-Info.plist`

### Güvenlik Kuralları

`firestore.rules` dosyasında tanımlı. Deployment için `FIREBASE_SECURITY_RULES_DEPLOYMENT.md` belgesi mevcut.

## Bağlantılar

- [[Google Auth]]
- [[Cloud Sync]]
- [[Flutter & Dart]]

## Kaynaklar

- [[firestore.rules]]
- [[FIREBASE_SETUP_INSTRUCTIONS.md]]
