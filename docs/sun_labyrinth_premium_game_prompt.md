# Güneş Labirenti (Sun Labyrinth) — Premium Flutter Oyun Promptu

> **Proje:** `sunshine_life_hub` (SuperApp)  
> **Özellik yolu:** `lib/features/games/sun_labyrinth/`  
> **Rol:** Kıdemli Flutter Game Developer (App Store / Play Store kalitesi)  
> **Kısıt:** Flame yok · Unity yok · Sadece Flutter + Dart

Bu belge, SuperApp içine gömülecek **premium labirent oyununun** geliştirme prompt’udur. Mevcut mimariye uyumlu olacak şekilde yazılmıştır. “Çalışsın yeter” kodu yasaktır.

---

## 0) SuperApp uyumu (zorunlu)

### Mevcut stack (koru / genişlet)

| Teknoloji | Durum | Not |
|-----------|--------|-----|
| Flutter Stable + Dart | Var | |
| Riverpod (`flutter_riverpod`) | Var | `Notifier` / `NotifierProvider` kalıbı |
| GoRouter | Var | `/games` hub → yeni route |
| SharedPreferences | Var | Geçici / hafif tercih |
| CustomPainter / Canvas / Path | Kullan | Labirent çizimi |
| Firebase (Auth, Firestore) | Var | Global aylık skor, daily challenge sync (isteğe bağlı faz) |
| audioplayers / just_audio | Var | SFX |
| Freezed + json_serializable | **Ekle** | Immutable model + codegen |
| Hive | **Ekle** | Lokal progress / settings / achievements |

### Navigasyon entegrasyonu

- Hub: [`GamesScreen`](lib/features/games/games_screen.dart) kartı: **Güneş Labirenti**
- Route: `/games/sun-labyrinth` (+ `level/:id` nested)
- Geri navigasyon: katman katman (`pop` / `PopScope`) — ana menüye atlama yasak
- Mevcut **Güneş Okları** (`sun_arrows`) ile karıştırma; bu özellik **ayrı product**

### Marka / görsel dil

- SuperApp güneş teması: sıcak krem / lacivert vurgu (aşağıdaki palet)
- Flat · minimal · premium · piksel bozulması yok

---

## 1) Ürün vizyonu

Oyuncu, **şekil maskesi** içinde üretilmiş labirentleri çözer. Labirent dışarıdan karmaşık görünür; **tek çözülebilir yol** vardır (veya zorluk moduna göre kontrollü çoklu yol — Classic’te tek ana yol).

Şekil ailesi:

Kalp · Yıldız · Çiçek · Kelebek · İnsan silüeti · Harf · Hayvan · Logo · Sayı · Geometrik şekil

Labirent = şeklin içine basılmış yüzlerce kısa koridor (hücre grid + wall edges).

---

## 2) Mimari (Clean · SOLID · Feature First)

```
lib/features/games/sun_labyrinth/
  domain/
    models/          # Freezed immutable
    enums/
    repositories/    # abstract contracts
    services/        # maze gen, path validation (pure Dart)
  data/
    repositories/    # Hive + SharedPreferences + (opsiyonel) Firestore
    datasources/
    mappers/
  presentation/
    controllers/     # Riverpod Notifiers
    screens/
    widgets/         # Minimal; ağır iş CustomPainter'da
    painters/        # MazePainter, TrailPainter, ParticlePainter, ConfettiPainter
    theme/
  di/                # Provider binding / overrides
```

### Kurallar

1. **Domain** Flutter’dan bağımsız (pure Dart mümkün olduğunca).
2. **UI** domain’i bilmez; controller üzerinden state okur.
3. **Repository Pattern:** progress, settings, remote score ayrı repo.
4. **DI:** Riverpod `Provider` / `NotifierProvider`; testte override.
5. **Immutable Models:** Freezed; state `copyWith` ile.
6. **Spaghetti yasak:** feature dışına business sızıntısı yok.
7. Widget sayısı minimum; labirent **widget grid değil**, tek (veya az) `CustomPaint`.

---

## 3) Grafik & çizim (performans #1)

### Tasarım

- Arka plan: `#FFFFFF` (Light) / AMOLED `#000000` (Dark)
- Çizgi: lacivert `#1E3A5F` (Light) / soft `#8AB4F8` (Dark)
- Stroke: **2.0 logical px** (devicePixelRatio ile sabitle, `Paint.strokeWidth` scale dikkatli)
- Yuvarlak köşe: maze corridor join `StrokeCap.round` / `StrokeJoin.round`
- Flat Design · gölge sadece UI kartlarında; maze’de soft `drawShadow` opsiyonel ve az

### Canvas zorunlulukları

Labirent **hiçbir zaman** `Row`/`Column`/`GridView` hücre widget’ı olmayacak.

Kullan:

- `CustomPainter`
- `Path` / `PathMetric`
- `canvas.drawPath` / `drawLine` / `drawCircle` / `drawShadow`

### Performans kuralları

- Her frame’de yeni widget ağacı **kurma**; state değişince hedefli `repaint`
- `RepaintBoundary` ile maze / trail / particles ayrıştır
- `shouldRepaint` sıkı; değişmeyen layer cache (`PictureRecorder` ile bake edilebilir “maze static layer”)
- Object pooling: particles, confetti, path segment buffer
- 60 FPS hedef; cihaz destekliyorsa 120 FPS (jank / GC spike yok)
- Memory leak audit: controller `ref.onDispose`, AnimationController dispose

---

## 4) Kamera & etkileşim

`InteractiveViewer` (veya eşdeğer transform):

- Pinch zoom
- Double-tap zoom (odak noktasına)
- Pan + inertia
- Min/max scale clamp (şekil her zaman erişilebilir kalsın)

Parmak çizimi, camera transform’undan bağımsız **maze local** koordinatlara map edilecek (Matrix4 inverse).

---

## 5) Oynanış (Classic core)

1. Başlangıç noktası (entry) · çıkış (exit) şekil maskesinde işaretli.
2. Oyuncu entry’ye parmak koyar; **parmak kalkmadan** exit’e ulaşır.
3. Trail: path boyunca **mavi gradient glow ışık** akar.
4. Labirent dışına / duvara çıkış:
   - Haptic
   - Can −1
   - Kırmızı flash + glow
   - Shake animation
5. Bitince: confetti · patlama halkası · parıltı · victory SFX

### Yol doğrulama

- Grid adjacency + wall mask
- Continuous stroke resampling (min distance)
- Snap-to-corridor opsiyonel (Easy); Hard+’ta daha sıkı

---

## 6) Animasyonlar

| An | Animasyon |
|----|-----------|
| Açılış | Fade + Scale + Slide |
| Labirent spawn | SVG çizilir gibi — PathMetric ile stroke reveal |
| Trail | Gradient + glow + trailing particles |
| Doğru ilerleme | Soft tick SFX + mikro parçacık |
| Yanlış | Shake + kırmızı flash + error SFX |
| Victory | Confetti + light ring + spark |

`AnimationController` + `CustomPainter` (Lottie sadece menü/UI süsünde; maze çiziminde Lottie yok).

---

## 7) Particle Engine (sıfırdan)

Hazır particle paketi **yok**.

`ParticleEngine` (domain/presentation service):

- Velocity · Gravity · Opacity · Rotation · Scale · Lifetime
- Random spawn
- **Pooling** (preallocate)
- Tek `CustomPainter` ile batch draw

Türler: trail spark · victory confetti · error spark · magnet hint dust

---

## 8) Labirent üretimi

`MazeGenerator` + `ShapeMask`:

Algoritmalar (plugin gibi seçilebilir):

- DFS / Recursive Backtracking
- Prim
- Wilson

Kurallar:

- Mask dışı hücre **asla** kullanılmaz
- Entry/exit mask boundary’de, erişilebilir
- Classic: seed’den deterministik (level id → seed)
- Procedural + Daily Challenge: tarih seed

Hazard: Extreme/Nightmare’de dead-end yoğunluğu, mirror / rotate parametreleri.

---

## 9) Seviye & zorluk

- **500+** handcrafted/seeded level (shape + algo + difficulty params JSON/Hive)
- Procedural sınırsız
- **Daily Challenge** (her gün 1 özel seed)
- Zorluk: Easy · Medium · Hard · Extreme · Nightmare

Level meta (Freezed):

```text
id, shapeType, algorithm, seed, difficulty, timeLimit?, lives, modifiers[]
```

---

## 10) Oyun modları

Classic · Time Attack · One Life · Mirror Mode · Invisible Walls · Moving Maze · Rotating Maze · Dark Mode · Reverse Controls

Her mod `GameModifier` interface (Open/Closed).

---

## 11) Güçlendirmeler

Hint · Undo · Slow Motion · Freeze Time · Ghost Line · Magnet · Shield · Extra Life

Ekonomi: coins (Hive); rewarded ad ile doldurma (faz 2).

---

## 12) UI / UX

- Material 3
- Glass / soft shadow premium button
- Hero transitions (level select → play)
- Light / Dark / AMOLED theme tokens (`sun_labyrinth/theme`)
- 60/120 FPS dostu (gereksiz blur yok)

Ekranlar:

1. Entry / mode select  
2. Level map (500+)  
3. Play (camera + canvas)  
4. Result / star rating  
5. Daily Challenge  
6. Settings · Achievements · Shop (güçlendirme)

---

## 13) Ses

Ambient (opsiyonel loop) · UI Click · Victory · Error · Trail tick · Spark  

Mevcut `audioplayers` / prosedürel WAV veya `assets/sounds/sun_labyrinth/*`.

---

## 14) Kayıt & ilerleme

**Hive** (primary):

- High score / best time
- Stars per level
- Coins
- Settings
- Unlocked levels
- Achievements progress

**SharedPreferences:** sadece boot flags / last played id gibi ultra-hafif.

**Firestore (opsiyonel faz):** aylık global Top 3 — mevcut `game_scores` aylık pattern ile uyumlu (`sun_labyrinth/months/{YYYY-MM}/entries`).

---

## 15) Başarımlar (örnek)

- 100 / 500 / 1000 bölüm  
- Hiç hata yapmadan bitir  
- 1 dakikada bitir  
- Daily streak 7  
- Nightmare clear  

---

## 16) Reklam (isteğe bağlı faz)

Rewarded (hint/extra life) · Interstitial (her N level) · Banner (level select)  
Ads kapalı default; settings’te bilgilendirme.

---

## 17) Tema tokenleri

```text
Light:  bg #FFFFFF  line #1E3A5F  trail #2563EB  danger #DC2626  accent #E8A838
Dark:   bg #0B1220  line #8AB4F8  trail #60A5FA
AMOLED: bg #000000  line #93C5FD  trail #38BDF8
```

Stroke sabiti: 2.0 logical px (maze), UI ayrı.

---

## 18) Test & kalite kapısı

- Unit: maze gen solvability, path validator, particle pool
- Golden / screenshot: painter smoke (CI opsiyonel)
- Profile: Timeline jank, memory
- PR kuralı: Feature First + Freezed model + Repo + Notifier olmadan merge yok

---

## 19) Uygulama fazları (önerilen)

| Faz | Teslim |
|-----|--------|
| F0 | Feature iskelet, DI, theme, route, hub kartı |
| F1 | ShapeMask + DFS maze + CustomPainter + InteractiveViewer |
| F2 | Finger draw + trail glow + fail/win + lives |
| F3 | Particle engine + stroke reveal + confetti |
| F4 | 500 seeded levels + level map + Hive progress |
| F5 | Modes + power-ups + Daily Challenge |
| F6 | Achievements + SFX polish + optional ads/Firestore Top 3 |

---

## 20) Agent’a kesin emirler

1. Flame / Unity / hazır maze-game paketi kullanma.  
2. Labirenti widget grid ile kurma.  
3. Spaghetti / God Widget yasak.  
4. Freezed immutable + Riverpod Notifier + Repository zorunlu.  
5. Performans: RepaintBoundary, painter cache, particle pool.  
6. SuperApp navigasyon kurallarına uy: geri = bir üst katman.  
7. Kod Türkçe kullanıcı string’leri; kod/identifier İngilizce.  
8. Bu prompt’taki “yasak” maddelerini ihlal eden PR kabul edilmez.

---

## 21) Tek cümlelik görev

> SuperApp `Akıl Oyunları` altına, Canvas-only çizimli, şekil-maskeli, Riverpod + Freezed + Hive ile Clean Architecture’da **Güneş Labirenti** adında App Store kalitesinde premium labirent oyunu ekle; ilk Milestone F0–F2 oynanabilir ve 60 FPS kare sabitli olsun.

---

*Son güncelleme: SuperApp uyumlu prompt · Güneş Labirenti*
