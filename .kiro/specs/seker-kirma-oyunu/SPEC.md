# 🍬 Şeker Kırma Oyunu — Ultra Profesyonel Spec

## 📋 Genel Bakış

**Hedef**: Candy Crush ve Royal Match seviyesinde profesyonel bir match-3 oyunu, ama daha komik ve eğlenceli karakterlerle.

**Özellikler**:
- ✅ Match-3 mekanikleri (3+ aynı şeker yan yana)
- ✅ Özel şekerler (bomba, çizgi, renk bombası)
- ✅ Seviye sistemi (100+ seviye)
- ✅ Engeller (taş, buz, çikolata)
- ✅ Hedef tabanlı seviyeler (X şeker topla, Y engeli kır)
- ✅ Hamle limiti
- ✅ Yıldız sistemi (1-3 yıldız)
- ✅ Animasyonlar ve partiküller
- ✅ Ses efektleri
- ✅ Günlük ödüller
- ✅ Yerel kayıt (SharedPreferences)

---

## 🎮 Oyun Mekanikleri

### 1. Temel Match-3

```
🍬 🍭 🍫 🍩 🍰
🍭 🍬 🍬 🍬 🍩  ← 3 🍬 yan yana = patlat!
🍫 🍩 🍭 🍰 🍬
🍰 🍬 🍫 🍭 🍩
🍩 🍭 🍰 🍬 🍫
```

- **Swap**: İki komşu şekeri yer değiştir
- **Match**: 3+ aynı şeker yan yana veya dikey
- **Cascade**: Patlamadan sonra yukarıdan yeni şekerler düşer
- **Combo**: Zincirleme patlamalar bonus puan

### 2. Özel Şekerler

| Şeker | Nasıl Oluşur | Etkisi |
|---|---|---|
| 💣 **Bomba** | 4 şeker L/T şeklinde | 3x3 alan patlar |
| ⚡ **Yatay Çizgi** | 4 şeker yatay | Tüm satır patlar |
| ⚡ **Dikey Çizgi** | 4 şeker dikey | Tüm sütun patlar |
| 🌈 **Renk Bombası** | 5 şeker L/T/+ şeklinde | Tüm aynı renk patlar |
| 🎆 **Mega Bomba** | 2 özel şeker birleşimi | Ekstra güçlü etki |

### 3. Engeller

| Engel | Özellik | Nasıl Kırılır |
|---|---|---|
| 🪨 **Taş** | Hareket etmez | Yanında patlama |
| 🧊 **Buz** | 1-3 kat | Her patlama 1 kat kırar |
| 🍫 **Çikolata** | Her hamle yayılır | Yanında patlama |
| 🔒 **Kilit** | Şekeri kilitler | 2 kez yanında patlama |

### 4. Seviye Hedefleri

- **Puan Hedefi**: X puana ulaş
- **Şeker Toplama**: X adet 🍬 topla
- **Engel Kırma**: Tüm 🪨 taşları kır
- **Özel Şeker**: X adet 💣 bomba oluştur
- **Karma**: Birden fazla hedef

---

## 🎨 Görsel Tasarım

### Şeker Tipleri (8 adet)

```dart
enum CandyType {
  red,      // 🍬 Kırmızı şeker
  orange,   // 🍊 Portakal
  yellow,   // 🍋 Limon
  green,    // 🍏 Yeşil elma
  blue,     // 🫐 Yaban mersini
  purple,   // 🍇 Üzüm
  pink,     // 🍓 Çilek
  brown,    // 🍫 Çikolata
}
```

### Animasyonlar

1. **Swap Animasyonu**: 200ms smooth transition
2. **Match Animasyonu**: 300ms scale + fade out
3. **Cascade**: Gravity effect, 400ms per row
4. **Özel Şeker Patlaması**: Particle explosion, 600ms
5. **Combo Animasyonu**: Screen shake + glow effect

### Partiküller

- **Match**: Renkli yıldızlar (10-15 adet)
- **Bomba**: Duman + ışık efekti
- **Renk Bombası**: Gökkuşağı dalgası
- **Combo**: Konfeti patlaması

---

## 📊 Seviye Sistemi

### Seviye Yapısı

```dart
class Level {
  final int id;
  final int rows;
  final int cols;
  final int moves;
  final LevelGoal goal;
  final List<List<CellType>> grid;
  final Map<CandyType, int> targetCandies;
  final int star1Score;
  final int star2Score;
  final int star3Score;
}
```

### Zorluk Eğrisi

- **1-10**: Tutorial (6x6 grid, basit hedefler)
- **11-30**: Kolay (7x7, engeller başlar)
- **31-60**: Orta (8x8, çikolata ve buz)
- **61-100**: Zor (9x9, karmaşık hedefler)

### Seviye Editörü (JSON)

```json
{
  "id": 1,
  "rows": 6,
  "cols": 6,
  "moves": 20,
  "goal": "score",
  "targetScore": 5000,
  "grid": [
    ["candy", "candy", "stone", "candy", "candy", "candy"],
    ["candy", "candy", "candy", "candy", "ice1", "candy"],
    ...
  ],
  "stars": [3000, 5000, 8000]
}
```

---

## 🎯 Oyun Akışı

### 1. Ana Menü

```
┌─────────────────────────┐
│   🍬 ŞEKER KIRMA 🍬    │
├─────────────────────────┤
│   [▶️ OYNA]            │
│   [⚙️ AYARLAR]         │
│   [🏆 BAŞARILAR]       │
│   [🎁 GÜNLÜK ÖDÜL]     │
└─────────────────────────┘
```

### 2. Seviye Haritası

```
    1 ⭐⭐⭐
    ↓
    2 ⭐⭐
    ↓
    3 🔒
    ↓
   ...
```

### 3. Oyun Ekranı

```
┌─────────────────────────┐
│ Seviye 1    ⭐⭐⭐      │
│ Hedef: 5000 puan        │
│ Hamle: 20               │
├─────────────────────────┤
│                         │
│   [OYUN TAHTASI]        │
│   6x6 veya 8x8 grid     │
│                         │
├─────────────────────────┤
│ Puan: 2340              │
│ ⭐ 3000  ⭐⭐ 5000      │
└─────────────────────────┘
```

### 4. Seviye Sonu

```
┌─────────────────────────┐
│      🎉 TEBRİKLER!     │
│                         │
│      ⭐ ⭐ ⭐          │
│                         │
│   Puan: 8540            │
│   En İyi: 8540          │
│                         │
│   [TEKRAR]  [İLERİ]    │
└─────────────────────────┘
```

---

## 🔊 Ses Efektleri

| Olay | Ses |
|---|---|
| Swap | Hafif "pop" |
| Match | "Ding" + combo sayısına göre pitch artışı |
| Bomba | "Boom" |
| Özel Şeker | "Whoosh" |
| Seviye Kazanma | Zafer müziği (3s) |
| Seviye Kaybetme | Üzgün melodi (2s) |

**Ses Paketi**: `assets/sounds/candy/`

---

## 💾 Veri Yönetimi

### SharedPreferences Kayıt

```dart
class GameProgress {
  int currentLevel;
  Map<int, LevelResult> completedLevels;
  int totalStars;
  DateTime lastPlayedDate;
  int dailyRewardStreak;
}

class LevelResult {
  int stars;
  int bestScore;
  bool completed;
}
```

### Günlük Ödül

```dart
class DailyReward {
  int day;        // 1-7
  RewardType type; // coins, lives, booster
  int amount;
}
```

---

## 🏗️ Teknik Mimari

### Dosya Yapısı

```
lib/features/games/candy_crush/
├── models/
│   ├── candy.dart
│   ├── cell.dart
│   ├── level.dart
│   ├── game_state.dart
│   └── special_candy.dart
├── controllers/
│   ├── game_controller.dart
│   ├── level_controller.dart
│   └── animation_controller.dart
├── widgets/
│   ├── candy_widget.dart
│   ├── game_board.dart
│   ├── level_header.dart
│   ├── particle_effect.dart
│   └── combo_indicator.dart
├── screens/
│   ├── candy_main_menu.dart
│   ├── level_map_screen.dart
│   ├── game_screen.dart
│   └── level_complete_screen.dart
├── services/
│   ├── level_loader.dart
│   ├── progress_service.dart
│   └── audio_service.dart
└── data/
    └── levels.json
```

### State Management (Riverpod)

```dart
final gameStateProvider = StateNotifierProvider<GameController, GameState>(...);
final levelProgressProvider = StateNotifierProvider<LevelController, LevelProgress>(...);
final audioProvider = Provider<AudioService>(...);
```

---

## 🎯 Geliştirme Aşamaları

### Faz 1: Temel Mekanikler (1 hafta)
- [x] Grid sistemi
- [x] Candy modelleri
- [x] Swap mekanikleri
- [x] Match detection
- [x] Cascade (gravity)

### Faz 2: Özel Şekerler (1 hafta)
- [ ] Bomba
- [ ] Çizgi şekerleri
- [ ] Renk bombası
- [ ] Kombinasyonlar

### Faz 3: Engeller (1 hafta)
- [ ] Taş
- [ ] Buz (1-3 kat)
- [ ] Çikolata (yayılma)
- [ ] Kilit

### Faz 4: Animasyonlar (1 hafta)
- [ ] Swap animasyonu
- [ ] Match animasyonu
- [ ] Particle effects
- [ ] Combo göstergeleri
- [ ] Screen shake

### Faz 5: Seviye Sistemi (1 hafta)
- [ ] Level loader (JSON)
- [ ] Hedef sistemi
- [ ] Yıldız hesaplama
- [ ] Seviye haritası
- [ ] İlerleme kaydı

### Faz 6: UI/UX (1 hafta)
- [ ] Ana menü
- [ ] Seviye seçim ekranı
- [ ] Oyun ekranı UI
- [ ] Seviye sonu ekranı
- [ ] Ayarlar

### Faz 7: Ses & Polish (1 hafta)
- [ ] Ses efektleri
- [ ] Arka plan müziği
- [ ] Günlük ödül sistemi
- [ ] Başarımlar
- [ ] Bug fixes & optimization

---

## 🎨 Komik & Eğlenceli Özellikler

1. **Şeker Karakterleri**: Her şekerin gözleri ve ifadesi var
2. **Komik Animasyonlar**: Patlarken "Ayyy!" sesi
3. **Easter Eggs**: Gizli kombinasyonlar (örn: 10 combo = gökkuşağı)
4. **Şakacı Mesajlar**: 
   - "Vay be! 🤩"
   - "İnanılmaz! 🎉"
   - "Efsanesin! 🔥"
5. **Şeker Yağmuru**: 3 yıldız alınca ekrana şeker yağar

---

## 📈 Başarı Metrikleri

- **Retention**: Kullanıcı 7 gün üst üste oynuyor mu?
- **Engagement**: Ortalama oturum süresi
- **Progression**: Seviye tamamlama oranı
- **Monetization**: (İleride) IAP dönüşüm oranı

---

## 🚀 Gelecek Özellikler (v2.0)

- [ ] Multiplayer (arkadaşlarla yarış)
- [ ] Günlük turnuvalar
- [ ] Özel etkinlikler (Noel, Cadılar Bayramı)
- [ ] Booster'lar (ekstra hamle, renk değiştirici)
- [ ] Sosyal özellikler (liderboard, can gönderme)

---

## 📝 Notlar

- **Performans**: 60 FPS hedefi, animasyonlar optimize edilmeli
- **Dosya Boyutu**: Toplam <50MB (ses + görsel)
- **Offline**: Tamamen offline çalışmalı
- **Platform**: Android + iOS + Web

---

**Hedef Tamamlanma**: 7 hafta
**Öncelik**: ⭐⭐⭐⭐⭐ (En yüksek)
**Zorluk**: 🔥🔥🔥🔥 (Zor ama yapılabilir)
