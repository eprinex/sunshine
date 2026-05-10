# Proje Yönetimi Ultra - Gereksinimler

## Giriş

Gelişmiş proje yönetim sistemi: Silme, taşıma, renklendirme, çöp kutusu ve toplu işlemler.

## Sözlük

- **Proje_Yönetimi**: Dosya, klasör ve ölçüm yönetim sistemi
- **Ölçüm**: Annotation/measurement nesnesi
- **Çöp_Kutusu**: Silinen öğelerin 30 gün saklandığı alan
- **Toplu_İşlem**: Birden fazla öğe üzerinde aynı anda işlem yapma
- **Renk_Atama**: Klasörlere renk verme özelliği

## Gereksinimler

### 1. Tek Tek Ölçüm Silme

**Kullanıcı Hikayesi:** Oyuncu olarak, tek bir ölçümü silebilmek istiyorum.

#### Kabul Kriterleri

1. WHEN kullanıcı ölçüm üzerinde çöp kutusu ikonuna basar, THEN Proje_Yönetimi SHALL onay dialog göster
2. WHEN kullanıcı onaylar, THEN Proje_Yönetimi SHALL ölçümü Çöp_Kutusu'na taşı
3. WHEN ölçüm silinir, THEN Proje_Yönetimi SHALL ölçüm sayısını güncelle
4. THE silinen ölçüm SHALL 30 gün Çöp_Kutusu'nda kal

### 2. Dosya Silme

**Kullanıcı Hikayesi:** Oyuncu olarak, dosyaları silebilmek istiyorum.

#### Kabul Kriterleri

1. WHEN kullanıcı dosya üzerinde sil butonuna basar, THEN Proje_Yönetimi SHALL onay dialog göster
2. WHEN kullanıcı onaylar, THEN Proje_Yönetimi SHALL dosyayı ve içeriğini Çöp_Kutusu'na taşı
3. THE silinen dosya SHALL 30 gün Çöp_Kutusu'nda kal
4. WHEN 30 gün geçer, THEN Proje_Yönetimi SHALL dosyayı kalıcı olarak sil

### 3. Toplu Silme

**Kullanıcı Hikayesi:** Oyuncu olarak, birden fazla öğeyi aynı anda silebilmek istiyorum.

#### Kabul Kriterleri

1. WHEN kullanıcı seçim moduna girer, THEN Proje_Yönetimi SHALL checkbox'lar göster
2. WHEN kullanıcı öğeleri seçer, THEN Proje_Yönetimi SHALL seçim sayısını göster
3. WHEN kullanıcı toplu sil butonuna basar, THEN Proje_Yönetimi SHALL onay dialog göster
4. WHEN kullanıcı onaylar, THEN Proje_Yönetimi SHALL tüm seçili öğeleri Çöp_Kutusu'na taşı

### 4. Klasörlere Renk Atama

**Kullanıcı Hikayesi:** Oyuncu olarak, klasörlere renk atayabilmek istiyorum.

#### Kabul Kriterleri

1. WHEN kullanıcı klasör ayarlarına girer, THEN Proje_Yönetimi SHALL renk seçici göster
2. WHEN kullanıcı renk seçer, THEN Proje_Yönetimi SHALL klasör rengini güncelle
3. THE klasör ikonu SHALL seçilen renkte göster
4. THE klasör kartı SHALL seçilen renk tonunda göster

### 5. Dosya ve Klasör Taşıma

**Kullanıcı Hikayesi:** Oyuncu olarak, dosya ve klasörleri taşıyabilmek istiyorum.

#### Kabul Kriterleri

1. WHEN kullanıcı taşı butonuna basar, THEN Proje_Yönetimi SHALL hedef klasör seçici göster
2. WHEN kullanıcı hedef klasör seçer, THEN Proje_Yönetimi SHALL öğeyi taşı
3. THE taşınan öğe SHALL yeni konumda görün
4. THE eski konum SHALL güncellen

### 6. Toplu Taşıma

**Kullanıcı Hikayesi:** Oyuncu olarak, birden fazla öğeyi aynı anda taşıyabilmek istiyorum.

#### Kabul Kriterleri

1. WHEN kullanıcı seçim modunda öğeleri seçer, THEN Proje_Yönetimi SHALL taşı butonu göster
2. WHEN kullanıcı taşı butonuna basar, THEN Proje_Yönetimi SHALL hedef klasör seçici göster
3. WHEN kullanıcı hedef seçer, THEN Proje_Yönetimi SHALL tüm seçili öğeleri taşı

### 7. Çöp Kutusu

**Kullanıcı Hikayesi:** Oyuncu olarak, silinen öğeleri geri yükleyebilmek istiyorum.

#### Kabul Kriterleri

1. THE Proje_Yönetimi SHALL çöp kutusu ekranı sağla
2. WHEN kullanıcı çöp kutusunu açar, THEN Proje_Yönetimi SHALL silinen öğeleri göster
3. WHEN kullanıcı geri yükle butonuna basar, THEN Proje_Yönetimi SHALL öğeyi eski konumuna geri yükle
4. WHEN 30 gün geçer, THEN Proje_Yönetimi SHALL öğeyi kalıcı olarak sil
5. THE her öğe SHALL kalan gün sayısını göster
