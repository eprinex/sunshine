---
title: GoRouter
type: concept
tags: [flutter, navigation, routing, dart]
sources: [pubspec.yaml, lib/core/router/app_router.dart]
created: 2026-04-19
updated: 2026-04-19
---

# GoRouter

## Özet
Flutter için URL tabanlı, declarative navigasyon kütüphanesi. `go_router ^16.3.0` ile kullanılıyor.

## Detay

GoRouter, Flutter'ın Navigator 2.0 API'sini sarmalar ve URL tabanlı navigasyonu kolaylaştırır. Deep link desteği ve web uyumluluğu sağlar.

### Temel Kullanım

```dart
final router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (_, __) => HomeScreen()),
    GoRoute(path: '/auth', builder: (_, __) => AuthScreen()),
  ],
);
```

### Navigasyon

```dart
context.go('/home');       // Push yerine replace
context.push('/detail');   // Stack'e ekle
context.pop();             // Geri git
```

## Projede Kullanım

Sunshine Life Hub'da `core/router/app_router.dart` içinde tanımlı.
Riverpod ile entegre: `routerProvider` üzerinden erişilir.

Akış: `splash` → `auth` → `navigation_hub` → feature ekranları

## Bağlantılar

- [[Riverpod]]
- [[Flutter & Dart]]

## Kaynaklar

- [[lib/core/router/app_router.dart]]
