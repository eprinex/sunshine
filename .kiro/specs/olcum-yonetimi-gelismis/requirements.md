# Gelişmiş Ölçüm Yönetimi - Gereksinimler

## Giriş

Profesyonel ölçüm yönetim sistemi: Seçim, silme, taşıma, kopyalama, kilitleme, paylaşma ve dışa aktarma.

## Sözlük

- **Ölçüm_Yönetimi**: Annotation/measurement yönetim sistemi
- **Seçim_Modu**: Birden fazla ölçüm seçme modu
- **Bağlam_Menüsü**: Uzun basma ile açılan işlem menüsü
- **Ölçüm_Kilidi**: Ölçümün değiştirilmesini engelleyen özellik

## Gereksinimler

### 1. Seçimli Silme

**Kullanıcı Hikayesi:** Kullanıcı olarak, sadece seçili ölçümleri silebilmek istiyorum.

#### Kabul Kriterleri

1. WHEN kullanıcı sil butonuna basar AND hiç ölçüm seçili değil, THEN Ölçüm_Yönetimi SHALL hiçbir şey yapma
2. WHEN kullanıcı sil butonuna basar AND ölçümler seçili, THEN Ölçüm_Yönetimi SHALL onay dialog göster
3. WHEN kullanıcı onaylar, THEN Ölçüm_Yönetimi SHALL sadece seçili ölçümleri sil
4. THE silinen ölçümler SHALL çöp kutusuna taşın

### 2. Bağlam Menüsü (Uzun Basma)

**Kullanıcı Hikayesi:** Kullanıcı olarak, ölçüm üzerinde uzun basarak işlem menüsü görmek istiyorum.

#### Kabul Kriterleri

1. WHEN kullanıcı ölçüm üzerinde uzun basar, THEN Ölçüm_Yönetimi SHALL bağlam menüsü göster
2. THE menü SHALL şu seçenekleri içer: Sil, Taşı, Kopyala, Yapıştır, Renk Ver, İsim Değiştir, Kilitle, Paylaş, PDF Dışa Aktar
3. WHEN kullanıcı bir seçenek seçer, THEN Ölçüm_Yönetimi SHALL ilgili işlemi yap

### 3. Ölçüm Kilitleme

**Kullanıcı Hikayesi:** Kullanıcı olarak, önemli ölçümleri kilitleyebilmek istiyorum.

#### Kabul Kriterleri

1. WHEN kullanıcı ölçümü kilitler, THEN Ölçüm_Yönetimi SHALL ölçümü değiştirilemez yap
2. THE kilitli ölçüm SHALL kilit ikonu göster
3. WHEN kullanıcı kilitli ölçümü değiştirmeye çalışır, THEN Ölçüm_Yönetimi SHALL uyarı göster
4. WHEN kullanıcı kilidi kaldırır, THEN Ölçüm_Yönetimi SHALL ölçümü düzenlenebilir yap

### 4. Ölçüm Taşıma

**Kullanıcı Hikayesi:** Kullanıcı olarak, ölçümleri başka projelere taşıyabilmek istiyorum.

#### Kabul Kriterleri

1. WHEN kullanıcı taşı seçer, THEN Ölçüm_Yönetimi SHALL hedef proje seçici göster
2. WHEN kullanıcı hedef seçer, THEN Ölçüm_Yönetimi SHALL ölçümü taşı
3. THE taşınan ölçüm SHALL hedef projede görün
4. THE kaynak projeden SHALL silin

### 5. Ölçüm Kopyalama

**Kullanıcı Hikayesi:** Kullanıcı olarak, ölçümleri kopyalayabilmek istiyorum.

#### Kabul Kriterleri

1. WHEN kullanıcı kopyala seçer, THEN Ölçüm_Yönetimi SHALL ölçümü panoya kopyala
2. WHEN kullanıcı yapıştır seçer, THEN Ölçüm_Yönetimi SHALL ölçümü mevcut projeye ekle
3. THE kopyalanan ölçüm SHALL orijinalin aynısı ol

### 6. Renk Verme

**Kullanıcı Hikayesi:** Kullanıcı olarak, ölçümlere renk verebilmek istiyorum.

#### Kabul Kriterleri

1. WHEN kullanıcı renk ver seçer, THEN Ölçüm_Yönetimi SHALL renk seçici göster
2. WHEN kullanıcı renk seçer, THEN Ölçüm_Yönetimi SHALL ölçüm rengini değiştir
3. THE ölçüm SHALL seçilen renkte göster

### 7. İsim Değiştirme

**Kullanıcı Hikayesi:** Kullanıcı olarak, ölçüm isimlerini değiştirebilmek istiyorum.

#### Kabul Kriterleri

1. WHEN kullanıcı isim değiştir seçer, THEN Ölçüm_Yönetimi SHALL isim dialog göster
2. WHEN kullanıcı yeni isim girer, THEN Ölçüm_Yönetimi SHALL ölçüm ismini güncelle

### 8. PDF Dışa Aktarma

**Kullanıcı Hikayesi:** Kullanıcı olarak, ölçümleri PDF olarak dışa aktarabilmek istiyorum.

#### Kabul Kriterleri

1. WHEN kullanıcı PDF dışa aktar seçer, THEN Ölçüm_Yönetimi SHALL PDF oluştur
2. THE PDF SHALL resim ve tüm ölçümleri içer
3. WHEN PDF hazır, THEN Ölçüm_Yönetimi SHALL paylaşım seçenekleri göster

### 9. Paylaşma

**Kullanıcı Hikayesi:** Kullanıcı olarak, ölçümleri paylaşabilmek istiyorum.

#### Kabul Kriterleri

1. WHEN kullanıcı paylaş seçer, THEN Ölçüm_Yönetimi SHALL paylaşım seçenekleri göster
2. THE kullanıcı SHALL resim, PDF veya JSON formatı seç
3. WHEN format seçilir, THEN Ölçüm_Yönetimi SHALL sistem paylaşım dialog'unu aç

### 10. Çöp Kutusu Butonu

**Kullanıcı Hikayesi:** Kullanıcı olarak, çöp kutusuna kolay erişmek istiyorum.

#### Kabul Kriterleri

1. THE Ölçüm_Yönetimi SHALL sil butonunun yanında çöp kutusu butonu göster
2. WHEN kullanıcı çöp kutusu butonuna basar, THEN Ölçüm_Yönetimi SHALL çöp kutusu ekranını aç
3. THE çöp kutusu butonu SHALL silinen ölçüm sayısını göster
