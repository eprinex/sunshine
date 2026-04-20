# 🧭 Router & Navigation

#architecture #router #navigation

---

## Özet
`go_router ^16.3.0` ile declarative navigasyon.

---

## Router Dosyası

`lib/core/router/app_router.dart`

---

## Ekran Haritası

```
/splash          → SplashScreen
/auth            → AuthScreen
/home            → NavigationHubScreen
  /annotate      → ProjectHomeScreen
    /projects    → ProjectsScreen
    /annotate/:id → AnnotateScreen
    /folder/:id  → FolderDetailScreen
    /trash       → TrashScreen
  /radio         → RadioScreen
  /games         → GamesScreen
  /social        → SocialScreen
  /work          → WorkScreen
  /settings      → SettingsScreen
  /backup        → BackupScreen
  /sync          → SyncScreen
```

---

## Navigasyon Akışı

```
Uygulama açılır
      ↓
SplashScreen (init kontrolleri)
      ↓
Auth durumu kontrol
      ↓
Giriş yapılmış → NavigationHub
Giriş yapılmamış → AuthScreen
```

---

## 🔗 Bağlantılar

- [[Tech Stack]]
- [[State Management - Riverpod]]

---

## 📝 Notlar

