---
title: StateNotifier
type: concept
tags: [flutter, riverpod, state-management]
sources: [raw/notes/deneme.md]
created: 2026-04-17
updated: 2026-04-17
---

# StateNotifier

## Özet
Riverpod ile birlikte kullanılan, karmaşık state yönetimi için temel sınıf.

## Detay

`StateNotifier<T>` sınıfı extend edilerek kullanılır. State değişikliği `state = yeniDeger` ile yapılır.

```dart
class CounterNotifier extends StateNotifier<int> {
  CounterNotifier() : super(0);

  void increment() => state = state + 1;
  void decrement() => state = state - 1;
}
```

### StateNotifierProvider ile Kullanım

```dart
final counterProvider = StateNotifierProvider<CounterNotifier, int>(
  (ref) => CounterNotifier(),
);
```

## Bağlantılar

- [[Riverpod]]
- [[State Management - Riverpod]]
- [[Flutter & Dart]]

## Kaynaklar

- [[raw/notes/deneme.md]]
