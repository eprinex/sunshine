---
title: Riverpod
type: concept
tags: [flutter, state-management, riverpod, dart]
sources: [raw/notes/deneme.md]
created: 2026-04-17
updated: 2026-04-17
---

# Riverpod

## Özet
Flutter için güçlü ve esnek bir state management kütüphanesi. `flutter_riverpod` paketi ile kullanılır.

## Detay

Riverpod, Flutter uygulamalarında state yönetimini sağlar. Provider'lar `ref.watch` ile dinlenir ve state değişince widget'lar otomatik yeniden çizilir.

### Temel Kullanım

```dart
// Provider tanımlama
final counterProvider = StateNotifierProvider<CounterNotifier, int>(
  (ref) => CounterNotifier(),
);

// Widget'ta dinleme
final count = ref.watch(counterProvider);
```

### Önemli Kavramlar

- **`ref.watch`** — Provider'ı dinler, değişince widget'ı rebuild eder
- **`ref.read`** — Sadece bir kez okur, rebuild tetiklemez
- **`StateNotifier`** — Karmaşık state için kullanılan sınıf
- **`Provider`** — Basit değerler için
- **`FutureProvider`** — Async işlemler için
- **`StreamProvider`** — Stream'ler için

## Projede Kullanım

Sunshine Life Hub projesinde `flutter_riverpod ^3.0.3` kullanılıyor.

İlgili controller'lar:
- `AuthController` — kullanıcı oturumu
- `AnnotateController` — annotation state
- `RadioController` — radyo oynatma
- `ThemeController` — tema yönetimi

## Bağlantılar

- [[State Management - Riverpod]]
- [[Flutter & Dart]]
- [[StateNotifier]]

## Kaynaklar

- [[raw/notes/deneme.md]]
