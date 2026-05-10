# Bilardo Oyunu - Tasarım Dokümanı

## Genel Bakış

Bu doküman, Flutter tabanlı tam çalışan bilardo oyununun teknik tasarımını açıklar. Oyun, mevcut `pool_game_ultra.dart` dosyası üzerine inşa edilecek ve eksik özellikleri tamamlayacaktır. Tasarım, gerçekçi fizik simülasyonu, sezgisel kontroller, görsel geri bildirimler ve ses efektleri içerir.

## Mimari

### Genel Yapı

```
PoolGameUltra (StatefulWidget)
├── _PoolGameUltraState (State + SingleTickerProviderStateMixin)
│   ├── Fizik Motoru (Ticker tabanlı)
│   ├── Ses Sistemi (AudioPlayer)
│   ├── Oyun Durumu Yönetimi
│   └── Kullanıcı Girdi İşleme
└── _PoolTablePainter (CustomPainter)
    ├── Masa Çizimi
    ├── Top Çizimi
    ├── İsteka ve Nişan Çizgisi
    └── Görsel Efektler
```

### Veri Akışı

1. **Kullanıcı Girdisi** → GestureDetector (onPanStart/Update/End)
2. **Girdi İşleme** → Nişan hesaplama, güç hesaplama
3. **Fizik Güncelleme** → Ticker callback → _updatePhysics()
4. **Durum Güncelleme** → setState() → UI yeniden çizimi
5. **Görsel Render** → CustomPainter → Canvas çizimi

## Bileşenler ve Arayüzler

### 1. Ball Sınıfı (Mevcut - İyileştirilecek)

```dart
class Ball {
  Offset position;        // Top pozisyonu (x, y)
  Offset velocity;        // Hız vektörü
  double spin;           // Dönüş hızı
  final int number;      // Top numarası (0=beyaz, 1-15=hedef)
  bool pocketed;         // Cebe girdi mi?
  final double radius;   // Top yarıçapı (15.0)
  Offset prevPosition;   // Önceki pozisyon (trail efekti için)
  
  Color get color;       // Top rengini döndür
  bool get isStriped;    // Çizgili mi? (9-15)
}
```

**İyileştirmeler:**
- Spin mekanizması şu anda kullanılmıyor, gelecekte English (yan dönüş) için kullanılabilir
- prevPosition trail efekti için kullanılıyor, bu korunacak

### 2. Fizik Motoru

**Mevcut Durum:**
- Ticker tabanlı sürekli güncelleme ✓
- Temel çarpışma algılama ✓
- Banda çarpma ✓
- Sürtünme ✓

**Eklenecek/İyileştirilecek:**
- Daha hassas çarpışma tespiti
- Cep algılama optimizasyonu
- Performans iyileştirmeleri

**Fizik Sabitleri:**
```dart
static const double friction = 0.982;      // Sürtünme katsayısı
static const double restitution = 0.92;    // Esneklik katsayısı
static const double railRestitution = 0.75; // Banda esnekliği
static const double minVelocity = 0.05;    // Minimum hız eşiği
static const double pocketRadius = 25.0;   // Cep yarıçapı
```

### 3. Nişan ve İsteka Sistemi

**Mevcut Durum:**
- Temel sürükleme algılama ✓
- Güç hesaplama ✓
- İsteka görselleştirme ✓

**İyileştirilecek:**
- Nişan çizgisi daha belirgin olacak
- İsteka animasyonu daha gerçekçi olacak
- Güç göstergesi daha görünür olacak

**Nişan Hesaplama:**
```dart
// Sürükleme yönü
final direction = dragStart - dragCurrent;

// Normalize edilmiş yön vektörü
final aimDirection = direction / direction.distance;

// Vuruş gücü (0-150 arası)
final power = direction.distance.clamp(0, 150);

// Top hızı
final force = aimDirection * (power / 10);
cueBall.velocity = force;
```

### 4. Ses Sistemi

**Mevcut Durum:**
- Sadece haptik feedback var
- Ses dosyaları yok

**Eklenecek:**
- Gerçek ses efektleri (asset'lerden)
- Ses seviyesi kontrolü
- Ses türleri:
  - `hit.mp3` - Top çarpışması
  - `rail.mp3` - Banda çarpma
  - `pocket.mp3` - Cebe girme
  - `cue.mp3` - İsteka vuruşu

**Ses Yönetimi:**
```dart
final AudioPlayer _audioPlayer = AudioPlayer();

void _playSound(String type, {double volume = 0.5}) {
  // Haptik feedback (mevcut)
  HapticFeedback.lightImpact();
  
  // Ses çalma (eklenecek)
  _audioPlayer.play(AssetSource('sounds/$type.mp3'), 
    volume: volume.clamp(0.0, 1.0));
}
```

### 5. Görsel Render Sistemi (_PoolTablePainter)

**Mevcut Özellikler:**
- Masa çizimi ✓
- Bantlar ✓
- Cepler ✓
- Toplar ✓
- Nişan çizgisi ✓
- İsteka ✓

**İyileştirilecek:**
- Nişan çizgisi daha uzun ve belirgin
- Top gölgeleri daha gerçekçi
- Hareket bulanıklığı efekti iyileştirilecek
- İsteka animasyonu daha akıcı

**Render Sırası:**
```
1. Masa zemini (gradyan)
2. Bantlar
3. Cepler
4. Nişan çizgisi (eğer nişan alınıyorsa)
5. İsteka (eğer nişan alınıyorsa)
6. Top gölgeleri
7. Hareket bulanıklığı (trail)
8. Toplar
9. Top detayları (numara, parlama)
```

## Veri Modelleri

### Oyun Durumu

```dart
class _PoolGameUltraState {
  // Toplar
  List<Ball> balls = [];
  
  // Masa boyutları
  static const double tableWidth = 600.0;
  static const double tableHeight = 1000.0;
  static const double railHeight = 40.0;
  
  // Cepler
  final List<Offset> pockets = [
    Offset(30, 30),      // Sol üst
    Offset(300, 20),     // Orta üst
    Offset(570, 30),     // Sağ üst
    Offset(30, 970),     // Sol alt
    Offset(300, 980),    // Orta alt
    Offset(570, 970),    // Sağ alt
  ];
  
  // Nişan durumu
  Offset? dragStart;
  Offset? dragCurrent;
  double power = 0;
  bool aiming = false;
  
  // Oyun durumu
  bool gameStarted = false;
  int player1Score = 0;
  String message = 'Sürükle ve vur!';
  int _consecutiveHits = 0;
  
  // Sistemler
  Ticker? _ticker;
  AudioPlayer _audioPlayer;
}
```

### Koordinat Dönüşümleri

Masa koordinatları (600x1000) ile ekran koordinatları arasında dönüşüm:

```dart
// Masa → Ekran
Offset _getBallScreenPosition(Ball ball) {
  final scaleX = (tableWidth * 0.7) / tableWidth;
  final scaleY = (tableHeight * 0.7) / tableHeight;
  return Offset(ball.position.dx * scaleX, ball.position.dy * scaleY);
}

// Ekran → Masa
Offset _screenToTable(Offset screen) {
  final scaleX = tableWidth / (tableWidth * 0.7);
  final scaleY = tableHeight / (tableHeight * 0.7);
  return Offset(screen.dx * scaleX, screen.dy * scaleY);
}
```

## Hata Yönetimi

### 1. Fizik Hataları

**Sorun:** Toplar birbirine geçebilir
**Çözüm:** Çakışma tespiti ve ayırma mekanizması (mevcut)

```dart
if (dist < minDist && dist > 0) {
  final normal = diff / dist;
  final overlap = minDist - dist;
  
  // Topları ayır
  balls[i].position -= normal * (overlap / 2);
  balls[j].position += normal * (overlap / 2);
}
```

**Sorun:** Toplar masadan çıkabilir
**Çözüm:** Banda çarpma kontrolü (mevcut)

```dart
if (ball.position.dx - ball.radius < railHeight) {
  ball.position = Offset(railHeight + ball.radius, ball.position.dy);
  ball.velocity = Offset(-ball.velocity.dx * 0.75, ball.velocity.dy);
}
```

### 2. Ses Hataları

**Sorun:** Ses dosyası bulunamayabilir
**Çözüm:** Try-catch bloğu ve fallback

```dart
void _playSound(String type, {double volume = 0.5}) {
  try {
    _audioPlayer.play(AssetSource('sounds/$type.mp3'), volume: volume);
  } catch (e) {
    // Sadece haptik feedback kullan
    HapticFeedback.lightImpact();
  }
}
```

### 3. Performans Sorunları

**Sorun:** Çok fazla top hareketi FPS düşürebilir
**Çözüm:** Erken çıkış optimizasyonları

```dart
// Duran topları atla
if (ball.velocity.distance < 0.05) {
  ball.velocity = Offset.zero;
  continue;
}

// Cebe giren topları atla
if (ball.pocketed) continue;
```

## Test Stratejisi

### 1. Birim Testleri (Opsiyonel)

- Ball sınıfı renk hesaplamaları
- Koordinat dönüşüm fonksiyonları
- Fizik hesaplama fonksiyonları

### 2. Widget Testleri (Opsiyonel)

- PoolGameUltra widget'ının render edilmesi
- Kullanıcı girdi simülasyonu
- Durum değişikliklerinin kontrolü

### 3. Manuel Test Senaryoları

**Senaryo 1: Temel Vuruş**
1. Oyunu başlat
2. Beyaz toptan sürükle
3. Nişan çizgisinin göründüğünü doğrula
4. Bırak ve topun hareket ettiğini doğrula

**Senaryo 2: Top Çarpışması**
1. Beyaz topu hedef topa doğru vur
2. Çarpışma sesinin çaldığını doğrula
3. Her iki topun da hareket ettiğini doğrula

**Senaryo 3: Cebe Girme**
1. Bir topu cebe doğru vur
2. Cep sesinin çaldığını doğrula
3. Skorun arttığını doğrula
4. Topun kaybolduğunu doğrula

**Senaryo 4: Faul (Beyaz Top)**
1. Beyaz topu cebe sok
2. Faul mesajının göründüğünü doğrula
3. Beyaz topun geri geldiğini doğrula

**Senaryo 5: Güç Kontrolü**
1. Hafif sürükle (< 50)
2. Güç göstergesinin yeşil olduğunu doğrula
3. Orta sürükle (50-100)
4. Güç göstergesinin turuncu olduğunu doğrula
5. Güçlü sürükle (> 100)
6. Güç göstergesinin kırmızı olduğunu doğrula

**Senaryo 6: Kazanma**
1. Tüm renkli topları cebe sok
2. 8 numaralı topu cebe sok
3. Kazanma mesajının göründüğünü doğrula

**Senaryo 7: Kaybetme**
1. 8 numaralı topu erken cebe sok
2. Kaybetme mesajının göründüğünü doğrula

## Performans Optimizasyonları

### 1. Fizik Hesaplamaları

- Sadece hareket eden toplar için hesaplama yap
- Cebe giren topları atla
- Çok yavaş topları durdur (< 0.05)

### 2. Render Optimizasyonları

- CustomPainter kullanımı (mevcut) ✓
- Sadece değişen alanları yeniden çiz
- Gölge ve efektleri önbelleğe al

### 3. Bellek Yönetimi

- Ticker'ı dispose et
- AudioPlayer'ı dispose et
- Ekran yönünü geri yükle

## Ses Asset'leri

Oyun için gerekli ses dosyaları:

```
assets/
  sounds/
    hit.mp3      - Top çarpışması (100-200ms, orta ton)
    rail.mp3     - Banda çarpma (50-100ms, tok ses)
    pocket.mp3   - Cebe girme (200-300ms, yumuşak ses)
    cue.mp3      - İsteka vuruşu (100-150ms, keskin ses)
```

**Ses Özellikleri:**
- Format: MP3
- Bit rate: 128 kbps
- Sample rate: 44.1 kHz
- Mono kanal (stereo gerekmez)

## Gelecek İyileştirmeler (Kapsam Dışı)

1. **Çok Oyunculu Mod:** İki oyuncu sırayla oynayabilir
2. **AI Rakip:** Bilgisayara karşı oynama
3. **Farklı Oyun Modları:** 9-ball, straight pool, vb.
4. **Replay Sistemi:** Vuruşları tekrar izleme
5. **İstatistikler:** En yüksek skor, ortalama vuruş, vb.
6. **English (Yan Dönüş):** İleri seviye isteka kontrolü
7. **Online Multiplayer:** İnternet üzerinden oynama
8. **Turnuva Modu:** Birden fazla oyun serisi

## Teknik Kısıtlamalar

1. **Platform:** Sadece mobil (iOS/Android)
2. **Yönlendirme:** Sadece dikey mod (portrait)
3. **Minimum Flutter Versiyonu:** 3.0+
4. **Gerekli Paketler:**
   - `audioplayers: ^5.0.0` (ses için)
   - Flutter SDK (widget'lar için)

## Sonuç

Bu tasarım, mevcut `pool_game_ultra.dart` dosyasının üzerine inşa edilecek ve eksik özellikleri tamamlayacaktır. Ana odak noktaları:

1. ✓ Fizik motoru zaten çalışıyor
2. ✓ Nişan sistemi zaten var
3. ✓ Görsel render sistemi hazır
4. ⚠️ Ses sistemi eklenecek (gerçek ses dosyaları)
5. ✓ Güç göstergesi zaten var
6. ✓ Oyun kuralları uygulanmış

Tasarım, minimal değişiklikle maksimum etki sağlamayı hedefler.
