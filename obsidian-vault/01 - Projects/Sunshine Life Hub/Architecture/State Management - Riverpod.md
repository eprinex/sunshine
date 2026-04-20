# ⚡ State Management — Riverpod

#architecture #riverpod #state

---

## Özet
Uygulama genelinde state yönetimi için `flutter_riverpod ^3.0.3` kullanılıyor.

---

## Provider Yapısı

```
lib/
├── features/
│   ├── auth/
│   │   └── providers/        ← Auth provider'ları
│   ├── cloud/
│   │   └── (providers)
│   ├── sync/
│   │   └── providers/        ← Sync provider'ları
│   └── work/
│       └── controllers/      ← Work state controller'ları
└── services/
    └── backup/
        └── connectivity_provider.dart  ← Bağlantı durumu
```

---

## Temel Controller'lar

| Controller | Dosya | Yönettiği State |
|---|---|---|
| AuthController | `auth_controller.dart` | Kullanıcı oturumu |
| AnnotateController | `annotate_controller.dart` | Annotation state |
| RadioController | `radio_controller.dart` | Radyo oynatma |
| ThemeController | `theme_controller.dart` | Tema |
| AccentController | `accent_controller.dart` | Renk aksanı |

---

## Riverpod Kullanım Paterni

```dart
// Provider tanımlama
final authControllerProvider = StateNotifierProvider<AuthController, AuthState>(
  (ref) => AuthController(ref),
);

// Widget'ta kullanım
final authState = ref.watch(authControllerProvider);
```

---

## 🔗 Bağlantılar

- [[Tech Stack]]
- [[Router & Navigation]]

---

## 📝 Notlar

