# ☀️ Sunshine Life Hub

<p align="center">
  <img src="assets/icon/app_icon.png" width="120" alt="Sunshine Life Hub Logo"/>
</p>

<p align="center">
  <strong>Kişisel üretkenlik ve yaşam yönetimi platformu</strong><br/>
  Flutter ile geliştirilmiş kapsamlı mobil uygulama
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.41.7-02569B?style=flat&logo=flutter" alt="Flutter"/>
  <img src="https://img.shields.io/badge/Dart-3.11.5-0175C2?style=flat&logo=dart" alt="Dart"/>
  <img src="https://img.shields.io/badge/Firebase-Entegre-FFCA28?style=flat&logo=firebase" alt="Firebase"/>
  <img src="https://img.shields.io/badge/Platform-Android%20%7C%20iOS-green?style=flat" alt="Platform"/>
</p>

---

## 📋 İçindekiler

- [Özellikler](#-özellikler)
- [Ekran Görüntüleri](#-ekran-görüntüleri)
- [Teknoloji Yığını](#-teknoloji-yığını)
- [Kurulum](#-kurulum)
- [Proje Yapısı](#-proje-yapısı)
- [Backend](#-backend)
- [Firebase Kurulumu](#-firebase-kurulumu)
- [Değişiklik Geçmişi](#-değişiklik-geçmişi)

---

## ✨ Özellikler

### 🎨 Çizim & Ölçüm Sistemi
- Freehand, çizgi, dikdörtgen, daire, üçgen, ok, kesikli çizgi, çokgen, boyut çizgisi, çoklu çizgi, nokta, açı, metin ve sayaç araçları
- Her şekil için özel ölçüm değerleri (kenar uzunlukları, açılar, yarıçap, çap, çevre, alan)
- Etiket özelleştirme: renk, yazı boyutu, kutu şeffaflığı, iç boşluk, konum
- Şekilleri sürükleyerek taşıma ve yeniden boyutlandırma
- Undo/Redo desteği
- PDF dışa aktarma

### ☁️ Bulut Yedekleme & Senkronizasyon
- Firebase Firestore ile otomatik delta yedekleme
- Firebase Storage ile fotoğraf yedekleme
- Çevrimdışı kuyruk yönetimi — internet gelince otomatik senkronizasyon
- Google Drive entegrasyonu

### 🔐 Kimlik Doğrulama
- Google Sign-In
- JWT tabanlı backend kimlik doğrulama
- Güvenli token saklama (flutter_secure_storage)

### 🎮 Oyunlar & Eğlence
- Çiz ve Bil: dokunmatik tahta, büyüteç, kalem ve silgi çeşitleri
- Hafıza oyunu
- Sayı bulmacaları
- Sudoku
- Kelime bulmacaları
- Bilardo, yılan, şeker kırma oyunları

### 📻 Radyo & Medya
- Canlı radyo akışı
- Ses oynatıcı

### ⚙️ Ayarlar & Kişiselleştirme
- Material Design 3 tema sistemi
- Vurgu rengi özelleştirme
- Karanlık/Aydınlık mod

---

## 🛠 Teknoloji Yığını

### Frontend (Flutter)

| Kategori | Paket | Versiyon |
|----------|-------|----------|
| State Management | flutter_riverpod | ^3.0.3 |
| Navigation | go_router | ^16.3.0 |
| UI/Fonts | google_fonts | ^6.3.3 |
| Authentication | firebase_auth, google_sign_in | latest |
| Cloud | cloud_firestore, firebase_storage | latest |
| Local Storage | shared_preferences, sqflite | latest |
| Media | just_audio, audioplayers | latest |
| PDF | pdf, printing | latest |
| Security | encrypt, crypto | latest |

### Backend (Node.js)

| Paket | Versiyon |
|-------|----------|
| express | ^4.19.2 |
| sqlite3 | ^5.1.7 |
| jsonwebtoken | ^9.0.2 |
| bcryptjs | ^2.4.3 |
| cors | ^2.8.5 |
| dotenv | ^16.4.5 |

---

## 🚀 Kurulum

### Gereksinimler

- Flutter 3.41.7+
- Dart 3.11.5+
- Node.js 18+
- Android Studio / Xcode
- Firebase projesi

### Flutter Uygulaması

```bash
# Bağımlılıkları yükle
flutter pub get

# Geliştirme modunda çalıştır
flutter run

# Android APK oluştur
flutter build apk --release

# iOS build
flutter build ios --release
```

### Backend Sunucusu

```bash
cd backend

# Bağımlılıkları yükle
npm install

# .env dosyasını oluştur
cp .env.example .env
# PORT, JWT_SECRET değerlerini düzenle

# Geliştirme sunucusunu başlat
npm run dev

# Üretim sunucusu
npm start
```

Sunucu `http://localhost:8081` adresinde çalışır.

---

## 📁 Proje Yapısı

```
sunshine_life_hub/
├── lib/
│   ├── main.dart                    # Uygulama giriş noktası
│   ├── core/
│   │   ├── config/                  # API endpoint'leri, uygulama bayrakları
│   │   ├── preferences/             # SharedPreferences sarmalayıcı
│   │   ├── router/                  # GoRouter yapılandırması
│   │   ├── theme/                   # Material Design 3 tema
│   │   ├── units/                   # Birim tanımları ve dönüşümleri
│   │   ├── utils/                   # Yardımcı araçlar
│   │   └── widgets/                 # Yeniden kullanılabilir UI bileşenleri
│   ├── features/
│   │   ├── annotate/                # Çizim & ölçüm sistemi
│   │   ├── auth/                    # Google Sign-In & JWT kimlik doğrulama
│   │   ├── cloud/                   # Bulut depolama & senkronizasyon
│   │   ├── games/                   # Oyunlar (hafıza, bulmaca, sudoku...)
│   │   ├── navigation_hub/          # Ana uygulama navigasyonu
│   │   ├── radio/                   # Ses akışı
│   │   ├── settings/                # Uygulama ayarları & tema
│   │   ├── splash/                  # Başlangıç ekranı
│   │   ├── sync/                    # Veri yedekleme & senkronizasyon
│   │   └── work/                    # Üretkenlik & görev yönetimi
│   ├── models/                      # Paylaşılan veri modelleri
│   ├── services/
│   │   └── backup/                  # Yedekleme servisleri
│   └── widgets/                     # Global widget'lar
├── backend/
│   ├── server.js                    # Express sunucu giriş noktası
│   ├── db.js                        # SQLite veritabanı yapılandırması
│   ├── routes/                      # API route handler'ları
│   └── utils/                       # Backend araçları & middleware
├── assets/
│   ├── icon/                        # Uygulama simgeleri
│   ├── images/                      # Statik görseller
│   └── sounds/                      # Ses dosyaları
└── android/ ios/                    # Platform yapılandırmaları
```

---

## 🔥 Firebase Kurulumu

1. [Firebase Console](https://console.firebase.google.com/)'a gidin
2. Yeni proje oluşturun
3. Android & iOS uygulaması ekleyin
4. `google-services.json` → `android/app/` klasörüne kopyalayın
5. `GoogleService-Info.plist` → `ios/Runner/` klasörüne kopyalayın
6. Firestore Database'i etkinleştirin
7. Firebase Storage'ı etkinleştirin
8. Authentication → Google Sign-In'i etkinleştirin

Detaylı kurulum için `FIREBASE_SETUP_INSTRUCTIONS.md` dosyasına bakın.

---

## 🔧 Backend Ortam Değişkenleri

`backend/.env` dosyası:

```env
PORT=8081
JWT_SECRET=your_secret_key_here
CORS_ORIGIN=*
```

---

## 📝 Değişiklik Geçmişi

### 1.0.11 — Ekim 2026

- Ölçüm ve notlar yedeği sessiz kalınca yazılıyor; daha yeni kopya korunuyor, yokluk silme sayılmıyor
- Çiz ve Bil tahtası parmak altında büyüteç, altı kalem ve üç silgi ile yatay ve dikey kullanılıyor
- Kelime bankası genişledi; aynı odada çıkan kelime tekrar etmiyor
- Yönetim paneli oyun odasını bitirebiliyor veya silebiliyor

### v2.0.0 — Nisan 2026

#### 🐛 Hata Düzeltmeleri

**Yedekleme Sistemi Optimizasyonu**
- Fotoğraf sıkıştırma işlemi ana thread'den kaldırıldı — uygulama donması giderildi
- Delta backup sırasında gereksiz Firestore okuma işlemi optimize edildi
- `_autoSave` debounce süresi artırıldı — çizim sırasında aşırı disk yazma önlendi
- Backup çalışırken UI thread'inin bloklanması sorunu çözüldü

**Ölçüm Etiketi Görünürlüğü**
- `interactive_painter.dart`'a `_drawLabel()` ve `_getLabelPosition()` metodları eklendi
- Çizim üzerinde ölçüm adı ve değerleri artık doğru şekilde görüntüleniyor
- Etiket arka plan kutusu, renk ve boyut ayarları uygulanıyor

**Klavye Kasılması Giderildi**
- Ayarlar dialog'u `showDialog`'dan `showModalBottomSheet`'e taşındı
- `MediaQuery.viewInsets` hesabı dialog dışına alındı — her frame'de yeniden build engellendi
- Measurement `TextEditingController`'ları `build()` içinden `initState()`'e taşındı
- Klavye animasyonu sırasında 33-47 frame atlama sorunu çözüldü

**Ölçüm Pozisyonu Kaydı**
- Şekil taşıma/yeniden boyutlandırma sonrası pozisyonlar artık kaydediliyor
- `_onScaleEnd`'de drag bitişinde otomatik kayıt tetikleniyor

#### ⬆️ Güncelleme
- Flutter 3.38.3 → 3.41.7
- Dart 3.11.5
- Git `core.longpaths` desteği eklendi (Windows uzun dosya adı sorunu çözüldü)

---

## 🤝 Katkıda Bulunma

1. Fork yapın
2. Feature branch oluşturun (`git checkout -b feature/yeni-ozellik`)
3. Değişikliklerinizi commit edin (`git commit -m 'feat: yeni özellik eklendi'`)
4. Branch'i push edin (`git push origin feature/yeni-ozellik`)
5. Pull Request açın

---

## 📄 Lisans

Bu proje özel lisans altındadır. Tüm hakları saklıdır.

---

<p align="center">
  ☀️ <strong>Sunshine Life Hub</strong> ile hayatınızı organize edin
</p>
