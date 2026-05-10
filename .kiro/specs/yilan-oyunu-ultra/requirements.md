# Yılan Oyunu Ultra 2025 - Gereksinimler

## Giriş

Modern, 3D görünümlü, sesli ve titreşimli yılan oyunu. Kullanıcı dostu kontroller ve gerçekçi yılan animasyonları ile tam bir oyun deneyimi.

## Sözlük

- **Yılan_Oyunu**: Klasik snake oyununun modern versiyonu
- **Yılan**: Oyuncunun kontrol ettiği büyüyen varlık
- **Yem**: Yılanın yiyeceği kırmızı nokta
- **Ters_Yön_Engeli**: Gittiği yönün tam tersine basıldığında işlem yapılmaması
- **Ses_Sistemi**: Oyun olaylarına göre ses efektleri
- **Titreşim**: Haptik feedback sistemi

## Gereksinimler

### 1. Ters Yön Engelleme

**Kullanıcı Hikayesi:** Oyuncu olarak, yılanın gittiği yönün tam tersine bastığımda oyunun bitmemesini istiyorum.

#### Kabul Kriterleri

1. WHEN yılan sağa giderken AND oyuncu sola basar, THEN Yılan_Oyunu SHALL komutu yoksay
2. WHEN yılan sola giderken AND oyuncu sağa basar, THEN Yılan_Oyunu SHALL komutu yoksay
3. WHEN yılan yukarı giderken AND oyuncu aşağı basar, THEN Yılan_Oyunu SHALL komutu yoksay
4. WHEN yılan aşağı giderken AND oyuncu yukarı basar, THEN Yılan_Oyunu SHALL komutu yoksay
5. WHEN oyuncu geçerli yön değişikliği yapar, THEN Yılan_Oyunu SHALL yönü değiştir

### 2. Oyun Bitişi Kuralları

**Kullanıcı Hikayesi:** Oyuncu olarak, sadece kendimi ısırdığımda veya duvara çarptığımda oyunun bitmesini istiyorum.

#### Kabul Kriterleri

1. WHEN yılan kendi vücuduna çarpar, THEN Yılan_Oyunu SHALL oyunu bitir
2. WHEN yılan duvara çarpar, THEN Yılan_Oyunu SHALL oyunu bitir
3. WHEN yılan yem yer, THEN Yılan_Oyunu SHALL oyunu devam ettir ve yılanı büyüt
4. WHEN ters yöne basılır, THEN Yılan_Oyunu SHALL oyunu devam ettir

### 3. Ses Efektleri

**Kullanıcı Hikayesi:** Oyuncu olarak, oyun olaylarında ses duymak istiyorum.

#### Kabul Kriterleri

1. WHEN yılan yem yer, THEN Ses_Sistemi SHALL yem sesi çal
2. WHEN oyun biter, THEN Ses_Sistemi SHALL oyun sonu sesi çal
3. WHEN yön değişir, THEN Ses_Sistemi SHALL hafif tık sesi çal
4. WHEN yılan büyür, THEN Ses_Sistemi SHALL büyüme sesi çal

### 4. Titreşim Geri Bildirimi

**Kullanıcı Hikayesi:** Oyuncu olarak, önemli olaylarda titreşim hissetmek istiyorum.

#### Kabul Kriterleri

1. WHEN yılan yem yer, THEN Titreşim SHALL hafif titreşim ver
2. WHEN oyun biter, THEN Titreşim SHALL orta şiddette titreşim ver
3. WHEN yön değişir, THEN Titreşim SHALL çok hafif titreşim ver

### 5. Gelişmiş Kontroller

**Kullanıcı Hikayesi:** Oyuncu olarak, daha kolay kontrol edebilmek istiyorum.

#### Kabul Kriterleri

1. THE Yılan_Oyunu SHALL kaydırma (swipe) kontrolü sağla
2. THE Yılan_Oyunu SHALL buton kontrolü sağla
3. WHEN oyuncu kaydırır, THEN Yılan_Oyunu SHALL yönü değiştir
4. WHEN oyuncu butona basar, THEN Yılan_Oyunu SHALL yönü değiştir
5. THE butonlar SHALL daha büyük ve kolay basılabilir ol

### 6. Gerçekçi Yılan Görünümü

**Kullanıcı Hikayesi:** Oyuncu olarak, yılanın gerçekçi görünmesini istiyorum.

#### Kabul Kriterleri

1. THE yılan başı SHALL gözler ve ağız detayı göster
2. THE yılan vücudu SHALL gradyan renk göster (baştan kuyruğa)
3. THE yılan SHALL 3D gölge efekti göster
4. THE yılan SHALL yumuşak animasyon göster
5. THE yem SHALL parlama efekti göster

### 7. Modern UI

**Kullanıcı Hikayesi:** Oyuncu olarak, modern ve çekici bir arayüz görmek istiyorum.

#### Kabul Kriterleri

1. THE Yılan_Oyunu SHALL skor göster
2. THE Yılan_Oyunu SHALL en yüksek skor göster
3. THE Yılan_Oyunu SHALL hız seviyesi göster
4. THE Yılan_Oyunu SHALL oyun sonu ekranı göster
5. THE butonlar SHALL modern tasarım göster
