# Gereksinimler Dokümanı: Tam Teşekküllü Veri Yedekleme ve Geri Yükleme Sistemi

## Giriş

Bu doküman, Flutter tabanlı mobil uygulamada kullanıcı verilerinin (projeler, görevler, fotoğraflar, ölçümler, ayarlar) Firebase Firestore ve Firebase Storage kullanılarak buluta yedeklenmesi ve geri yüklenmesi için gereksinimleri tanımlar.

Mevcut sistemde temel yedekleme altyapısı bulunmakta ancak eksiklikler mevcuttur:
- Geri yükleme işlemi verileri indiriyor ancak yerel veritabanına kaydetmiyor
- Fotoğraflar yedeklenmiyor (sadece path kaydediliyor)
- Ölçümler (measurements/annotations) yedeklenmiyor
- Kullanıcı ayarları yedeklenmiyor
- Otomatik yedekleme mekanizması yok
- İlerleme gösterimi eksik

Bu gereksinimler dokümanı, tam teşekküllü bir yedekleme ve geri yükleme sistemi için tüm fonksiyonel ve fonksiyonel olmayan gereksinimleri içerir.

## Sözlük

- **Backup_System**: Kullanıcı verilerini buluta yedekleyen ve geri yükleyen sistem
- **Firestore_Service**: Firebase Firestore ile iletişim kuran servis katmanı
- **Storage_Service**: Firebase Storage ile dosya yükleme/indirme işlemlerini yöneten servis
- **Local_Database**: SQLite tabanlı yerel veri depolama sistemi (AnnotationStorageService)
- **User_Data**: Projeler, görevler, fotoğraflar, ölçümler ve ayarları içeren tüm kullanıcı verileri
- **Project**: Kullanıcının oluşturduğu proje (id, name, type, imagePath, createdAt içerir)
- **Task**: Kullanıcının oluşturduğu görev (TaskItem modeli)
- **Annotation**: Proje üzerindeki ölçüm ve işaretlemeler
- **Photo**: Firebase Storage'da saklanan görsel dosyalar
- **User_Preferences**: Kullanıcı ayarları ve tercihleri
- **Backup_Metadata**: Yedekleme zamanı, versiyon, boyut gibi meta bilgiler
- **Delta_Sync**: Sadece değişen verilerin yedeklenmesi mekanizması
- **Debounce_Timer**: Veri değişikliğinden sonra yedekleme öncesi bekleme süresi (5 saniye)
- **Chunk_Upload**: Büyük dosyaların parçalar halinde yüklenmesi
- **Retry_Mechanism**: Hata durumunda işlemi tekrar deneme mekanizması
- **Progress_Callback**: İlerleme durumunu bildiren callback fonksiyonu
- **Authenticated_User**: Firebase Auth ile giriş yapmış kullanıcı

## Gereksinimler

### Gereksinim 1: Proje Verilerini Yedekleme

**Kullanıcı Hikayesi:** Kullanıcı olarak, oluşturduğum tüm projelerin buluta yedeklenmesini istiyorum, böylece cihaz değiştirdiğimde veya uygulama yeniden kurulduğunda projelerimi kaybetmeyeyim.

#### Kabul Kriterleri

1. WHEN Authenticated_User bir Project oluşturur veya günceller, THE Backup_System SHALL Debounce_Timer başlatır
2. WHEN Debounce_Timer süresi dolar, THE Backup_System SHALL Project verilerini (id, name, type, imagePath, createdAt) Firestore_Service aracılığıyla Firestore'a kaydeder
3. WHEN Project yedekleme başarılı olur, THE Backup_System SHALL Backup_Metadata günceller
4. IF Project yedekleme başarısız olur, THEN THE Backup_System SHALL Retry_Mechanism başlatır
5. THE Backup_System SHALL maksimum 3 kez yedekleme denemesi yapar

### Gereksinim 2: Görev Verilerini Yedekleme

**Kullanıcı Hikayesi:** Kullanıcı olarak, oluşturduğum tüm görevlerin (todo ve notlar) buluta yedeklenmesini istiyorum, böylece görev listem her zaman güvende olsun.

#### Kabul Kriterleri

1. WHEN Authenticated_User bir Task oluşturur, günceller veya siler, THE Backup_System SHALL Debounce_Timer başlatır
2. WHEN Debounce_Timer süresi dolar, THE Backup_System SHALL tüm Task verilerini JSON formatında Firestore_Service aracılığıyla Firestore'a kaydeder
3. THE Backup_System SHALL Task verilerinde id, title, description, type, priority, color, folder, fontSize, fontWeight, createdAt, dueDate, tags, isCompleted alanlarını içerir
4. WHEN Task yedekleme başarılı olur, THE Backup_System SHALL son yedekleme zamanını günceller
5. IF Task yedekleme başarısız olur, THEN THE Backup_System SHALL hata mesajını loglar ve Retry_Mechanism başlatır

### Gereksinim 3: Fotoğraf Dosyalarını Yedekleme

**Kullanıcı Hikayesi:** Kullanıcı olarak, projelerime eklediğim fotoğrafların gerçek dosyalarının buluta yedeklenmesini istiyorum, böylece sadece path değil, fotoğrafların kendisi de korunsun.

#### Kabul Kriterleri

1. WHEN bir Project fotoğraf içerir, THE Backup_System SHALL fotoğraf dosyasını Storage_Service aracılığıyla Firebase Storage'a yükler
2. THE Storage_Service SHALL fotoğrafları "users/{userId}/photos/{projectId}.{extension}" yolunda saklar
3. WHEN fotoğraf boyutu 5MB'dan büyükse, THE Storage_Service SHALL Chunk_Upload kullanarak dosyayı parçalar halinde yükler
4. WHEN fotoğraf yükleme tamamlanır, THE Backup_System SHALL Firebase Storage URL'ini Firestore'daki Project kaydına ekler
5. THE Backup_System SHALL fotoğraf yükleme ilerlemesini Progress_Callback ile bildirir
6. IF fotoğraf yükleme başarısız olur, THEN THE Backup_System SHALL maksimum 3 kez yeniden dener
7. THE Storage_Service SHALL maksimum 3 fotoğrafı paralel olarak yükler

### Gereksinim 4: Ölçüm ve İşaretleme Verilerini Yedekleme

**Kullanıcı Hikayesi:** Kullanıcı olarak, projeler üzerinde yaptığım tüm ölçümlerin ve işaretlemelerin (annotations) buluta yedeklenmesini istiyorum.

#### Kabul Kriterleri

1. WHEN bir Project Annotation içerir, THE Backup_System SHALL tüm Annotation verilerini Firestore_Service aracılığıyla Firestore'a kaydeder
2. THE Backup_System SHALL Annotation verilerini Project ile ilişkilendirilmiş alt koleksiyon olarak saklar
3. THE Backup_System SHALL Annotation verilerinde tüm ölçüm bilgilerini (koordinatlar, değerler, tipler) içerir
4. WHEN Annotation yedekleme başarılı olur, THE Backup_System SHALL Backup_Metadata günceller

### Gereksinim 5: Kullanıcı Ayarlarını Yedekleme

**Kullanıcı Hikayesi:** Kullanıcı olarak, uygulama ayarlarımın ve tercihlerimin buluta yedeklenmesini istiyorum, böylece yeni cihazda aynı deneyimi yaşayayım.

#### Kabul Kriterleri

1. WHEN Authenticated_User bir User_Preferences değiştirir, THE Backup_System SHALL Debounce_Timer başlatır
2. WHEN Debounce_Timer süresi dolar, THE Backup_System SHALL User_Preferences verilerini Firestore_Service aracılığıyla Firestore'a kaydeder
3. THE Backup_System SHALL User_Preferences verilerinde dil, tema, bildirim ayarları gibi tüm kullanıcı tercihlerini içerir

### Gereksinim 6: Otomatik Yedekleme Mekanizması

**Kullanıcı Hikayesi:** Kullanıcı olarak, verilerimde değişiklik olduğunda otomatik olarak yedekleme yapılmasını istiyorum, böylece manuel yedekleme yapmayı unutmayayım.

#### Kabul Kriterleri

1. WHEN User_Data değişir, THE Backup_System SHALL 5 saniye bekler (Debounce_Timer)
2. WHEN Debounce_Timer süresi dolar ve başka değişiklik yoksa, THE Backup_System SHALL otomatik yedekleme başlatır
3. WHILE yedekleme devam eder, THE Backup_System SHALL kullanıcı arayüzünde küçük bir ilerleme göstergesi gösterir
4. WHEN otomatik yedekleme tamamlanır, THE Backup_System SHALL başarı göstergesi (yeşil tik) gösterir
5. THE Backup_System SHALL sadece değişen verileri yedekler (Delta_Sync)
6. IF kullanıcı çevrimdışıysa, THEN THE Backup_System SHALL yedeklemeyi bekletir ve çevrimiçi olunca otomatik başlatır

### Gereksinim 7: Manuel Yedekleme Kontrolü

**Kullanıcı Hikayesi:** Kullanıcı olarak, istediğim zaman manuel olarak yedekleme başlatabilmek istiyorum.

#### Kabul Kriterleri

1. THE Backup_System SHALL kullanıcı arayüzünde "Şimdi Yedekle" butonu sağlar
2. WHEN kullanıcı "Şimdi Yedekle" butonuna tıklar, THE Backup_System SHALL tüm User_Data için tam yedekleme başlatır
3. WHILE manuel yedekleme devam eder, THE Backup_System SHALL ilerleme yüzdesini gösterir
4. WHEN manuel yedekleme tamamlanır, THE Backup_System SHALL başarı mesajı ve yedeklenen veri sayısını gösterir
5. IF manuel yedekleme başarısız olur, THEN THE Backup_System SHALL hata mesajını kullanıcıya gösterir

### Gereksinim 8: Tam Geri Yükleme İşlemi

**Kullanıcı Hikayesi:** Kullanıcı olarak, buluttaki yedeklenmiş verilerimi yeni bir cihazda veya uygulama yeniden kurulumunda tam olarak geri yükleyebilmek istiyorum.

#### Kabul Kriterleri

1. THE Backup_System SHALL kullanıcı arayüzünde "Geri Yükle" butonu sağlar
2. WHEN kullanıcı "Geri Yükle" butonuna tıklar, THE Backup_System SHALL Firestore'dan tüm User_Data meta verilerini indirir
3. WHEN meta veriler indirilir, THE Backup_System SHALL Firebase Storage'dan tüm Photo dosyalarını indirir
4. WHEN tüm veriler indirilir, THE Backup_System SHALL verileri Local_Database kayıt eder
5. THE Backup_System SHALL geri yükleme ilerlemesini yüzde olarak gösterir
6. WHEN geri yükleme tamamlanır, THE Backup_System SHALL başarı mesajı ve geri yüklenen veri sayısını gösterir
7. IF geri yükleme sırasında hata oluşursa, THEN THE Backup_System SHALL Retry_Mechanism başlatır
8. THE Backup_System SHALL geri yükleme sırasında mevcut Local_Database verilerini silmeden önce kullanıcıya onay sorar

### Gereksinim 9: İlk Kurulum Senaryosu

**Kullanıcı Hikayesi:** Kullanıcı olarak, uygulamayı yeni bir cihaza kurduğumda, giriş yaptıktan sonra bulutta yedek olup olmadığını öğrenmek ve varsa geri yüklemek istiyorum.

#### Kabul Kriterleri

1. WHEN uygulama ilk kez açılır ve kullanıcı giriş yapar, THE Backup_System SHALL Firestore'da yedek olup olmadığını kontrol eder
2. IF bulutta yedek varsa, THEN THE Backup_System SHALL "Verileriniz bulundu! Geri yüklemek ister misiniz?" dialog gösterir
3. WHEN kullanıcı "Evet" seçer, THE Backup_System SHALL tam geri yükleme işlemini başlatır
4. WHEN kullanıcı "Hayır" seçer, THE Backup_System SHALL boş uygulama ile devam eder
5. IF bulutta yedek yoksa, THEN THE Backup_System SHALL doğrudan boş uygulama ile başlar

### Gereksinim 10: Yedekleme Durumu Gösterimi

**Kullanıcı Hikayesi:** Kullanıcı olarak, son yedekleme zamanını, yedek boyutunu ve yedekleme durumunu görmek istiyorum.

#### Kabul Kriterleri

1. THE Backup_System SHALL kullanıcı arayüzünde son yedekleme zamanını gösterir
2. THE Backup_System SHALL yedekleme zamanını "d MMMM yyyy, HH:mm" formatında Türkçe olarak gösterir
3. THE Backup_System SHALL toplam yedek boyutunu MB cinsinden gösterir
4. THE Backup_System SHALL yedeklenen proje, görev ve fotoğraf sayılarını gösterir
5. IF hiç yedekleme yapılmamışsa, THEN THE Backup_System SHALL "Henüz yedekleme yapılmadı" mesajını gösterir

### Gereksinim 11: Bulut Verilerini Silme

**Kullanıcı Hikayesi:** Kullanıcı olarak, buluttaki tüm yedeklenmiş verilerimi silmek istiyorum.

#### Kabul Kriterleri

1. THE Backup_System SHALL kullanıcı arayüzünde "Bulut Verilerini Sil" butonu sağlar
2. WHEN kullanıcı "Bulut Verilerini Sil" butonuna tıklar, THE Backup_System SHALL onay dialog gösterir
3. WHEN kullanıcı onaylar, THE Backup_System SHALL Firestore'daki tüm User_Data kayıtlarını siler
4. WHEN Firestore verileri silinir, THE Backup_System SHALL Firebase Storage'daki tüm Photo dosyalarını siler
5. WHEN silme işlemi tamamlanır, THE Backup_System SHALL başarı mesajı gösterir
6. THE Backup_System SHALL silme işlemi sırasında Local_Database verilerine dokunmaz

### Gereksinim 12: Hata Yönetimi ve Retry Mekanizması

**Kullanıcı Hikayesi:** Kullanıcı olarak, ağ hatası veya diğer sorunlar nedeniyle yedekleme başarısız olduğunda sistemin otomatik olarak yeniden denemesini istiyorum.

#### Kabul Kriterleri

1. IF yedekleme veya geri yükleme sırasında ağ hatası oluşursa, THEN THE Backup_System SHALL Retry_Mechanism başlatır
2. THE Retry_Mechanism SHALL maksimum 3 kez işlemi yeniden dener
3. THE Retry_Mechanism SHALL her deneme arasında 2 saniye bekler
4. IF 3 deneme de başarısız olursa, THEN THE Backup_System SHALL kullanıcıya hata mesajı gösterir
5. THE Backup_System SHALL hata mesajında sorunun nedenini açıklar (ağ hatası, yetki hatası, kota doldu vb.)
6. THE Backup_System SHALL tüm hataları log kaydına yazar

### Gereksinim 13: Storage Kotası Yönetimi

**Kullanıcı Hikayesi:** Kullanıcı olarak, Firebase Storage kotam dolduğunda bilgilendirilmek istiyorum.

#### Kabul Kriterleri

1. IF Firebase Storage kotası doluysa, THEN THE Backup_System SHALL kullanıcıya "Depolama alanı dolu" mesajı gösterir
2. THE Backup_System SHALL kullanıcıya mevcut kullanım ve toplam kota bilgisini gösterir
3. THE Backup_System SHALL kullanıcıya eski fotoğrafları silme veya kota artırma önerisi sunar

### Gereksinim 14: Performans ve Optimizasyon

**Kullanıcı Hikayesi:** Kullanıcı olarak, yedekleme ve geri yükleme işlemlerinin hızlı ve verimli olmasını istiyorum.

#### Kabul Kriterleri

1. WHEN fotoğraf boyutu 5MB'dan büyükse, THE Storage_Service SHALL Chunk_Upload kullanır
2. THE Storage_Service SHALL maksimum 3 fotoğrafı paralel olarak yükler veya indirir
3. THE Backup_System SHALL fotoğrafları yüklemeden önce sıkıştırma (compression) uygular
4. THE Backup_System SHALL yedekleme sırasında sadece değişen verileri yükler (Delta_Sync)
5. THE Backup_System SHALL geri yükleme sırasında Progress_Callback ile ilerleme bildirir
6. THE Backup_System SHALL yedekleme ve geri yükleme işlemlerini arka planda (background) çalıştırır

### Gereksinim 15: Veri Bütünlüğü ve Tutarlılık

**Kullanıcı Hikayesi:** Kullanıcı olarak, yedeklenen ve geri yüklenen verilerin tam ve tutarlı olmasını istiyorum.

#### Kabul Kriterleri

1. THE Backup_System SHALL her yedekleme için benzersiz bir versiyon numarası oluşturur
2. THE Backup_System SHALL yedekleme sırasında tüm verilerin başarıyla kaydedildiğini doğrular
3. WHEN geri yükleme yapılır, THE Backup_System SHALL versiyon uyumluluğunu kontrol eder
4. IF versiyon uyumsuzluğu varsa, THEN THE Backup_System SHALL kullanıcıyı uyarır ve migrasyon yapar
5. THE Backup_System SHALL geri yükleme sonrası veri bütünlüğünü doğrular (proje sayısı, görev sayısı, fotoğraf sayısı)

### Gereksinim 16: Güvenlik ve Yetkilendirme

**Kullanıcı Hikayesi:** Kullanıcı olarak, verilerimin güvenli olmasını ve sadece benim erişebilmemi istiyorum.

#### Kabul Kriterleri

1. THE Backup_System SHALL sadece Authenticated_User için yedekleme ve geri yükleme işlemlerine izin verir
2. THE Firestore_Service SHALL Firestore Security Rules kullanarak kullanıcıların sadece kendi verilerine erişmesini sağlar
3. THE Storage_Service SHALL Firebase Storage Security Rules kullanarak kullanıcıların sadece kendi fotoğraflarına erişmesini sağlar
4. IF kullanıcı giriş yapmamışsa, THEN THE Backup_System SHALL "Lütfen önce Google ile giriş yapın" mesajı gösterir

### Gereksinim 17: Çevrimdışı Destek

**Kullanıcı Hikayesi:** Kullanıcı olarak, çevrimdışıyken yaptığım değişikliklerin çevrimiçi olduğumda otomatik olarak yedeklenmesini istiyorum.

#### Kabul Kriterleri

1. WHILE kullanıcı çevrimdışıysa, THE Backup_System SHALL veri değişikliklerini yerel kuyrukta saklar
2. WHEN kullanıcı çevrimiçi olur, THE Backup_System SHALL kuyruktaki tüm değişiklikleri otomatik olarak yedekler
3. THE Backup_System SHALL çevrimdışı durumda kullanıcıya "Çevrimdışı - Yedekleme beklemede" mesajı gösterir
4. THE Backup_System SHALL çevrimiçi olunca "Yedekleme başlatılıyor" mesajı gösterir

## Fonksiyonel Olmayan Gereksinimler

### Performans

1. THE Backup_System SHALL 100 proje için yedekleme işlemini 30 saniye içinde tamamlar
2. THE Backup_System SHALL 1000 görev için yedekleme işlemini 15 saniye içinde tamamlar
3. THE Backup_System SHALL 10MB boyutundaki bir fotoğrafı 20 saniye içinde yükler (ortalama 4G bağlantıda)
4. THE Backup_System SHALL geri yükleme işlemini yedekleme süresinin 1.5 katı içinde tamamlar

### Güvenilirlik

1. THE Backup_System SHALL %99.5 başarı oranı ile yedekleme yapar
2. THE Backup_System SHALL ağ hatası durumunda maksimum 3 kez yeniden dener
3. THE Backup_System SHALL veri kaybı olmadan hata durumlarını yönetir

### Kullanılabilirlik

1. THE Backup_System SHALL tüm kullanıcı mesajlarını Türkçe gösterir
2. THE Backup_System SHALL ilerleme göstergelerini yüzde olarak gösterir
3. THE Backup_System SHALL hata mesajlarında sorunu ve çözüm önerisini açıkça belirtir

### Ölçeklenebilirlik

1. THE Backup_System SHALL kullanıcı başına maksimum 1000 proje destekler
2. THE Backup_System SHALL kullanıcı başına maksimum 10000 görev destekler
3. THE Backup_System SHALL kullanıcı başına maksimum 1GB fotoğraf depolama destekler

### Güvenlik

1. THE Backup_System SHALL tüm veri iletişimini HTTPS üzerinden yapar
2. THE Backup_System SHALL Firebase Authentication kullanarak kullanıcı kimlik doğrulaması yapar
3. THE Backup_System SHALL Firestore ve Storage Security Rules ile veri erişimini kısıtlar
