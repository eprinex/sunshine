# Bilardo Oyunu - Görev Listesi

## Genel Bakış

Bu görev listesi, mevcut `pool_game_ultra.dart` dosyasını tam çalışan bir bilardo oyununa dönüştürmek için gereken adımları içerir. Mevcut kod zaten çalışan bir fizik motoru, nişan sistemi ve görsel render içeriyor. Ana eksiklik gerçek ses dosyalarıdır.

## Görevler

- [x] 1. Ses dosyalarını ekle ve ses sistemini yapılandır


  - `assets/sounds/` klasörü oluştur
  - 4 ses dosyası ekle: `hit.mp3`, `rail.mp3`, `pocket.mp3`, `cue.mp3`
  - `pubspec.yaml` dosyasına ses asset'lerini ekle
  - `_playSound()` metodunu gerçek ses çalmak için güncelle
  - _Gereksinimler: 4.1, 4.2, 4.3, 4.4, 4.5_

- [x] 2. Nişan çizgisini iyileştir


  - Nişan çizgisinin uzunluğunu artır (500 → 800 birim)
  - Çizgi kalınlığını artır (daha görünür olsun)
  - Çizgi rengini daha parlak yap (alpha: 0.5 → 0.7)
  - _Gereksinimler: 2.1, 2.2, 2.3_

- [x] 3. İsteka görselini iyileştir



  - İsteka kalınlığını ayarla (daha gerçekçi)
  - İsteka ucuna mavi deri detayı ekle (zaten var, iyileştir)
  - Güç arttıkça isteka mesafesini daha belirgin yap
  - _Gereksinimler: 1.1, 1.4, 2.4_


- [x] 4. Güç göstergesini iyileştir

  - Güç göstergesinin görünürlüğünü artır
  - Renk geçişlerini daha belirgin yap (yeşil/turuncu/kırmızı)
  - Batarya ikonu ekle (zaten var, iyileştir)
  - Yüzde gösterimini daha büyük yap
  - _Gereksinimler: 5.1, 5.2, 5.3, 5.4, 5.5_


- [x] 5. Top görselleştirmesini iyileştir

  - Hareket bulanıklığı efektini güçlendir
  - Top gölgelerini daha gerçekçi yap
  - Parlama efektini iyileştir
  - Çizgili topların çizgilerini daha belirgin yap
  - _Gereksinimler: 7.1, 7.2, 7.3, 7.4, 7.5_


- [x] 6. Masa görselleştirmesini iyileştir

  - Keçe gradyanını daha gerçekçi yap
  - Bantların gölgesini ekle
  - Ceplerin etrafına halka detayı ekle (zaten var, iyileştir)
  - Masa gölgesini güçlendir
  - _Gereksinimler: 8.1, 8.2, 8.3, 8.4, 8.5_


- [x] 7. Fizik motorunu optimize et

  - Duran toplar için gereksiz hesaplamaları atla
  - Çarpışma algılama performansını iyileştir
  - Cep algılama hassasiyetini artır
  - Banda çarpma sesini çarpışma hızına göre ayarla
  - _Gereksinimler: 3.1, 3.2, 3.3, 3.4, 3.5, 10.1, 10.2, 10.5_


- [x] 8. Oyun kurallarını test et ve iyileştir

  - Beyaz top faul mekanizmasını test et
  - 8 numaralı top kazanma/kaybetme durumlarını test et
  - Combo sistemi çalışmasını doğrula
  - Skor sistemini test et
  - _Gereksinimler: 6.1, 6.2, 6.3, 6.4, 6.5_



- [ ] 9. Kullanıcı arayüzünü iyileştir
  - Mesaj gösterimlerini daha belirgin yap
  - Skor gösterimini iyileştir
  - "Nasıl Oynanır" dialog'unu güncelle
  - Yenile butonunu test et
  - _Gereksinimler: 9.1, 9.2, 9.3, 9.4, 9.5_


- [x] 10. Manuel testleri gerçekleştir


  - Temel vuruş senaryosunu test et
  - Top çarpışması senaryosunu test et
  - Cebe girme senaryosunu test et
  - Faul senaryosunu test et
  - Güç kontrolü senaryosunu test et
  - Kazanma senaryosunu test et
  - Kaybetme senaryosunu test et
  - _Gereksinimler: Tüm gereksinimler_

## Notlar

- Mevcut kod zaten çalışan bir bilardo oyunu içeriyor
- Ana eksiklik gerçek ses dosyalarıdır
- Diğer görevler iyileştirme ve optimizasyon içindir
- Tüm görevler mevcut `lib/features/games/pool_game_ultra.dart` dosyası üzerinde çalışacak
- Ses dosyaları için placeholder ses efektleri kullanılabilir veya ücretsiz ses kütüphanelerinden indirilebilir

## Ses Dosyası Kaynakları

Ücretsiz ses efektleri için önerilen siteler:
- Freesound.org
- Zapsplat.com
- Mixkit.co
- Soundbible.com

Aranacak anahtar kelimeler:
- "billiard ball hit"
- "pool ball collision"
- "billiard rail bounce"
- "pool ball pocket"
- "cue stick hit"
