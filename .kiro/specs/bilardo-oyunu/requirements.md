# Bilardo Oyunu - Gereksinimler Dokümanı

## Giriş

Bu doküman, Flutter tabanlı mobil uygulama için tam çalışan, gerçekçi bir bilardo (8-ball pool) oyununun gereksinimlerini tanımlar. Oyun, fizik tabanlı top hareketi, isteka kontrolü, ses efektleri ve görsel geri bildirimlerle tam bir bilardo deneyimi sunacaktır.

## Sözlük

- **Bilardo_Oyunu**: 8-ball pool kurallarına göre çalışan, fizik tabanlı bilardo simülasyon sistemi
- **İsteka**: Beyaz topu vurmak için kullanılan oyun aracı (cue stick)
- **Beyaz_Top**: Oyuncunun isteka ile vurduğu kontrol topu (cue ball)
- **Hedef_Toplar**: 1-15 numaralı renkli bilardo topları
- **Cep**: Topların düştüğü 6 adet delik (pocket)
- **Nişan_Çizgisi**: Topun gideceği yönü gösteren görsel yardımcı çizgi (aim line)
- **Güç_Göstergesi**: Vuruş gücünü gösteren görsel arayüz elemanı
- **Fizik_Motoru**: Top hareketlerini, çarpışmaları ve sürtünmeyi hesaplayan sistem
- **Ses_Sistemi**: Oyun olaylarına göre ses efektleri çalan sistem

## Gereksinimler

### Gereksinim 1: İsteka Kontrolü ve Nişan Alma

**Kullanıcı Hikayesi:** Oyuncu olarak, beyaz topu isteka ile vurmak için nişan alabilmek ve vuruş gücünü kontrol edebilmek istiyorum, böylece topları istediğim yöne ve güçte gönderebilirim.

#### Kabul Kriterleri

1. WHEN oyuncu beyaz toptan parmağını sürüklemeye başlar, THEN Bilardo_Oyunu SHALL isteka görselini ve nişan çizgisini ekranda göster
2. WHILE oyuncu parmağını sürükler, Bilardo_Oyunu SHALL nişan çizgisini ve isteka pozisyonunu gerçek zamanlı olarak güncelle
3. WHEN oyuncu parmağını geri çeker, THEN Bilardo_Oyunu SHALL vuruş gücünü sürükleme mesafesine göre hesapla ve güç göstergesini güncelle
4. WHEN oyuncu parmağını ekrandan kaldırır, THEN Bilardo_Oyunu SHALL hesaplanan güç ve yön ile beyaz topu hareket ettir
5. WHERE vuruş gücü 150 birimden fazla, Bilardo_Oyunu SHALL vuruş gücünü maksimum 150 birim ile sınırla

### Gereksinim 2: Nişan Çizgisi ve Görsel Yardımcılar

**Kullanıcı Hikayesi:** Oyuncu olarak, topun nereye gideceğini görebilmek istiyorum, böylece daha isabetli vuruşlar yapabilirim.

#### Kabul Kriterleri

1. WHEN oyuncu nişan alırken, THEN Bilardo_Oyunu SHALL beyaz toptan başlayarak noktalı bir çizgi ile top yörüngesini göster
2. WHILE nişan çizgisi görünür, Bilardo_Oyunu SHALL çizgiyi en az 500 birim uzunlukta çiz
3. WHEN oyuncu isteka pozisyonunu değiştirir, THEN Bilardo_Oyunu SHALL nişan çizgisini yeni yöne göre anında güncelle
4. WHERE vuruş gücü artar, Bilardo_Oyunu SHALL isteka görselini beyaz toptan daha uzağa konumlandır
5. WHEN oyuncu vuruş yapar, THEN Bilardo_Oyunu SHALL nişan çizgisini ve isteka görselini gizle

### Gereksinim 3: Fizik Tabanlı Top Hareketi

**Kullanıcı Hikayesi:** Oyuncu olarak, topların gerçekçi fizik kurallarına göre hareket etmesini istiyorum, böylece gerçek bilardo deneyimi yaşayabilirim.

#### Kabul Kriterleri

1. WHEN bir top hareket eder, THEN Fizik_Motoru SHALL topun hızını her karede 0.982 katsayısı ile azalt (sürtünme)
2. WHEN iki top çarpışır, THEN Fizik_Motoru SHALL çarpışma fiziğini 0.92 esneklik katsayısı ile hesapla
3. WHEN bir top banda çarpar, THEN Fizik_Motoru SHALL topun hızını 0.75 katsayısı ile azalt ve yönünü yansıt
4. WHERE top hızı 0.05 birimden düşük, Fizik_Motoru SHALL topu durdur ve hızını sıfırla
5. WHEN toplar çarpışır, THEN Fizik_Motoru SHALL çakışmayı önlemek için topları birbirinden ayır

### Gereksinim 4: Ses Efektleri ve Haptik Geri Bildirim

**Kullanıcı Hikayesi:** Oyuncu olarak, oyun olaylarında ses ve titreşim geri bildirimi almak istiyorum, böylece daha몰입edici bir deneyim yaşayabilirim.

#### Kabul Kriterleri

1. WHEN iki top çarpışır AND çarpışma hızı 0.5 birimden büyük, THEN Ses_Sistemi SHALL çarpışma ses efekti çal ve hafif titreşim ver
2. WHEN bir top banda çarpar, THEN Ses_Sistemi SHALL banda çarpma ses efekti çal ve seçim titreşimi ver
3. WHEN bir top cebe girer, THEN Ses_Sistemi SHALL cep ses efekti çal ve orta şiddette titreşim ver
4. WHERE çarpışma hızı artar, Ses_Sistemi SHALL ses seviyesini çarpışma hızına orantılı olarak artır (maksimum 1.0)
5. WHEN oyuncu vuruş yapar, THEN Ses_Sistemi SHALL vuruş ses efekti çal ve ses seviyesini vuruş gücüne göre ayarla

### Gereksinim 5: Güç Göstergesi ve Kullanıcı Arayüzü

**Kullanıcı Hikayesi:** Oyuncu olarak, vuruş gücümü görsel olarak görebilmek istiyorum, böylece ne kadar güçlü vuracağımı bilebilirim.

#### Kabul Kriterleri

1. WHEN oyuncu nişan alır AND vuruş gücü 0'dan büyük, THEN Bilardo_Oyunu SHALL güç göstergesini ekranın alt kısmında göster
2. WHILE vuruş gücü 50 birimden düşük, Güç_Göstergesi SHALL yeşil renk göster
3. WHILE vuruş gücü 50-100 birim arasında, Güç_Göstergesi SHALL turuncu renk göster
4. WHILE vuruş gücü 100 birimden büyük, Güç_Göstergesi SHALL kırmızı renk göster
5. WHEN vuruş gücü değişir, THEN Güç_Göstergesi SHALL ilerleme çubuğunu ve yüzde değerini gerçek zamanlı güncelle

### Gereksinim 6: Oyun Kuralları ve Skor Sistemi

**Kullanıcı Hikayesi:** Oyuncu olarak, standart 8-ball bilardo kurallarına göre oynamak ve skorumu takip etmek istiyorum, böylece gerçek bir bilardo oyunu deneyimi yaşayabilirim.

#### Kabul Kriterleri

1. WHEN bir hedef top cebe girer, THEN Bilardo_Oyunu SHALL oyuncu skorunu 1 artır ve başarı mesajı göster
2. WHEN beyaz top cebe girer, THEN Bilardo_Oyunu SHALL faul mesajı göster ve 1.5 saniye sonra beyaz topu başlangıç pozisyonuna yerleştir
3. WHEN 8 numaralı top cebe girer AND diğer tüm hedef toplar cebe girmiş, THEN Bilardo_Oyunu SHALL kazanma mesajı göster
4. WHEN 8 numaralı top cebe girer AND diğer hedef toplar hala masada, THEN Bilardo_Oyunu SHALL kaybetme mesajı göster
5. WHEN oyuncu art arda topları cebe sokar, THEN Bilardo_Oyunu SHALL combo sayacını artır ve bonus mesajı göster

### Gereksinim 7: Top Görselleştirme ve Animasyonlar

**Kullanıcı Hikayesi:** Oyuncu olarak, topların gerçekçi görünmesini ve hareket ederken görsel efektler görmek istiyorum, böylece oyun daha çekici olsun.

#### Kabul Kriterleri

1. WHEN bir top hareket eder, THEN Bilardo_Oyunu SHALL topun arkasında hareket bulanıklığı efekti göster
2. WHERE top numarası 1-7 arasında, Bilardo_Oyunu SHALL topu düz renkli olarak çiz
3. WHERE top numarası 9-15 arasında, Bilardo_Oyunu SHALL topu çizgili (striped) olarak çiz
4. WHEN bir top çizilir, THEN Bilardo_Oyunu SHALL top üzerinde parlama efekti (highlight) ekle
5. WHEN bir top çizilir AND top numarası 0'dan büyük, THEN Bilardo_Oyunu SHALL top numarasını beyaz daire içinde göster

### Gereksinim 8: Masa ve Ortam Görselleştirme

**Kullanıcı Hikayesi:** Oyuncu olarak, gerçekçi bir bilardo masası üzerinde oynamak istiyorum, böylece gerçek bilardo deneyimi yaşayabilirim.

#### Kabul Kriterleri

1. THE Bilardo_Oyunu SHALL 600x1000 birim boyutunda yeşil keçe kaplı masa göster
2. THE Bilardo_Oyunu SHALL masanın kenarlarında 40 birim kalınlıkta kahverengi bantlar göster
3. THE Bilardo_Oyunu SHALL masanın 6 köşesinde siyah renkli cepler göster (4 köşe, 2 orta)
4. WHEN masa çizilir, THEN Bilardo_Oyunu SHALL keçe için yeşil gradyan efekti uygula
5. WHEN masa çizilir, THEN Bilardo_Oyunu SHALL masa etrafında gölge efekti ekle

### Gereksinim 9: Oyun Başlatma ve Yeniden Başlatma

**Kullanıcı Hikayesi:** Oyuncu olarak, yeni oyun başlatabilmek ve topları başlangıç pozisyonuna yerleştirebilmek istiyorum, böylece istediğim zaman yeni oyuna başlayabilirim.

#### Kabul Kriterleri

1. WHEN oyun başlar, THEN Bilardo_Oyunu SHALL beyaz topu (300, 800) koordinatına yerleştir
2. WHEN oyun başlar, THEN Bilardo_Oyunu SHALL 15 hedef topu üçgen formasyonda (300, 250) koordinatından başlayarak yerleştir
3. WHEN oyuncu yenile butonuna basar, THEN Bilardo_Oyunu SHALL tüm topları başlangıç pozisyonuna yerleştir ve skoru sıfırla
4. WHEN oyun başlar, THEN Bilardo_Oyunu SHALL başlangıç mesajı göster
5. WHERE toplar hareket ediyor, Bilardo_Oyunu SHALL oyuncunun yeni vuruş yapmasını engelle

### Gereksinim 10: Performans ve Optimizasyon

**Kullanıcı Hikayesi:** Oyuncu olarak, oyunun akıcı çalışmasını istiyorum, böylece kesintisiz bir deneyim yaşayabilirim.

#### Kabul Kriterleri

1. THE Fizik_Motoru SHALL her karede tüm top pozisyonlarını ve çarpışmaları hesapla
2. WHERE bir top cebe girmiş, Fizik_Motoru SHALL o topu fizik hesaplamalarından çıkar
3. WHEN ekran yönü değişir, THEN Bilardo_Oyunu SHALL sadece dikey (portrait) modda çalış
4. WHEN oyun kapanır, THEN Bilardo_Oyunu SHALL tüm kaynakları (ticker, audio player) temizle
5. WHERE top hızı çok düşük (< 0.05), Fizik_Motoru SHALL gereksiz hesaplamaları atla
