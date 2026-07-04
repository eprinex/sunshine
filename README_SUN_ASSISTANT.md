# 🌞 SUN Akıllı Asistan - Kullanım Kılavuzu

## 🚀 Hızlı Başlangıç

### 1. İlk Kurulum
```bash
cd superapp
flutter pub get
flutter run
```

### 2. API Key Ayarla
1. Uygulamayı aç
2. Ana sayfada SUN (güneş) butonuna tıkla
3. Sağ üstte ⚙️ ayarlar butonuna tıkla
4. **Gemini** seç (önerilen - ücretsiz)
5. API key gir ve kaydet

### 3. Gemini API Key Alma (ÜCRETSİZ)
```
1. https://makersuite.google.com/app/apikey adresine git
2. Google hesabınla giriş yap
3. "Create API Key" butonuna tıkla
4. Oluşturulan anahtarı kopyala
5. Uygulamada yapıştır
```

**Limit**: Günde 60 ücretsiz request (hobby kullanım için yeterli)

---

## 💬 Sohbet Özellikleri

### Quick Actions
- **"Ölçüm & Notlar"**: Özelliği açıklar
- **"Projelerim"**: Projelerini listeler ve analiz eder
- **"Görevlerim"**: Görevlerini gösterir
- **"Yedekleme"**: Yedekleme sistemini anlatır

### Akıllı Context
SUN otomatik olarak şunları biliyor:
- Kaç projen var
- Kaç görevin var (tamamlanan/aktif)
- Kaç notun var
- Klasör yapın

**Örnek Sorular**:
```
- "Projelerimi göster"
- "Hangi görevler öncelikli?"
- "Bu ay kaç proje tamamladım?"
- "Görevlerimi analiz et"
```

### Mesaj İşlemleri
- **Kopyala**: Mesaja uzun bas → Kopyala
- **Geçmiş**: Otomatik kaydediliyor
- **Temizle**: Sağ üst ⋮ → Geçmişi Sil

---

## ⚙️ Ayarlar

### Provider Seçimi
- **Gemini (Google)**: Ücretsiz, günde 60 request
- **OpenAI (GPT-3.5)**: Ücretli ama daha iyi, ~$0.002/request

### Context Ayarı
- **Açık** (varsayılan): Proje/görev bilgileri ekleniyor → Yavaş ama akıllı
- **Kapalı**: Sadece genel sorular → Hızlı ama bilgisiz

### API Key Güvenliği
- `flutter_secure_storage` ile şifrelenerek saklanıyor
- Cihazdan çıkmıyor
- İstediğin zaman silebilirsin

---

## 🎯 Kullanım Senaryoları

### Senaryo 1: Proje Analizi
```
Sen: "Projelerimi analiz et"
SUN: "3 projen var: 2 ölçüm projesi, 1 resim projesi.
      En son 'Mutfak Planı' projesini oluşturdun..."
```

### Senaryo 2: Görev Önceliklendirme
```
Sen: "Görevlerimi önceliklendir"
SUN: "5 aktif görevin var. Öncelik sırası:
      🔴 Rapor hazırla (bugün bitiyor)
      🟡 Alışveriş listesi
      🟢 Film izle"
```

### Senaryo 3: Özellik Öğrenme
```
Sen: "Ölçüm & Notlar nasıl kullanılır?"
SUN: "Ölçüm & Notlar ile:
      1. Yeni proje oluştur
      2. Çizim yap (çizgi, daire, üçgen)
      3. Ölçüler ekle
      4. PDF'e aktar..."
```

### Senaryo 4: Sorun Giderme
```
Sen: "Yedekleme çalışmıyor"
SUN: "Yedekleme sorunları için kontrol et:
      1. İnternet bağlantısı var mı?
      2. Google hesabına giriş yaptın mı?
      3. Firebase aktif mi?..."
```

---

## 🐛 Sorun Giderme

### "API anahtarı bulunamadı"
**Çözüm**: Ayarlardan API key ekle

### "Gemini API hatası"
**Çözüm**: 
- Günlük limit dolmuş olabilir (60 request)
- API key doğru mu kontrol et
- İnternet bağlantısını kontrol et

### "Projelerim gösterilmiyor"
**Çözüm**:
- Context açık mı kontrol et
- Kullanıcı ID'si doğru mu?
- En az 1 proje oluşturmuş musun?

### Mesajlar gözükmüyor
**Çözüm**:
- Uygulamayı yeniden başlat
- Chat history'yi temizle
- SharedPreferences'ı kontrol et

---

## 📊 Limitler ve Kısıtlamalar

### Gemini (Ücretsiz)
- ✅ 60 request/gün
- ✅ Türkçe desteği
- ⚠️ Bazen yavaş
- ⚠️ Context limiti 30K token

### OpenAI GPT-3.5
- ✅ Sınırsız (ücretli)
- ✅ Çok hızlı
- ✅ Daha akıllı
- ⚠️ ~$0.002/request (100 mesaj = $0.20)

### Message History
- Son 10 mesaj context olarak gönderiliyor
- Toplam history sınırsız (SharedPreferences)
- Manuel temizleme yapılabilir

---

## 🔐 Gizlilik

- API key cihazda **şifreli** saklanıyor
- Mesajlar sadece **senin cihazında** 
- Google/OpenAI'a sadece **mesaj içeriği** gidiyor
- Proje detayları **anonim** olarak context'te

---

## 🚀 Gelecek Özellikler

- [ ] Web araması (Google Search API)
- [ ] Dosya indirme ve projeye ekleme
- [ ] Sesli giriş (voice input)
- [ ] Proje raporu oluşturma
- [ ] Görev otomasyonu (reminder, vb.)

---

## 📞 Destek

Sorun yaşarsan:
1. `KALAN_GOREVLER_ROADMAP.md` dosyasına bak
2. `TAMAMLANAN_OZELLIKLER.md` dosyasına bak
3. Flutter log'larını kontrol et: `flutter logs`

---

## 🎉 Başarıyla Tamamlandı!

SUN artık senin akıllı asistanın! Projelerini yönetmene, görevlerini organize etmene ve uygulama özelliklerini öğrenmene yardımcı olacak.

**İyi kullanımlar! ☀️**
