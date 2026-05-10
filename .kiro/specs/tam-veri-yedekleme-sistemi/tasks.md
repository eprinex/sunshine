# Implementation Plan: Tam Teşekküllü Veri Yedekleme ve Geri Yükleme Sistemi

## Genel Bakış

Bu implementation plan, Flutter tabanlı mobil uygulamada kullanıcı verilerinin Firebase Firestore ve Firebase Storage kullanılarak buluta yedeklenmesi ve geri yüklenmesi için gerekli tüm kodlama görevlerini içerir.

Sistem, mevcut `SimpleBackupService` ve `AnnotationStorageService` altyapısı üzerine inşa edilecek ve otomatik yedekleme, delta sync, chunk upload/download, retry mekanizması, progress tracking ve offline support özelliklerini sağlayacaktır.

## Görevler

- [x] 1. Temel veri modelleri ve enum tanımlarını oluştur
  - `lib/models/backup/` klasörü altında tüm veri modellerini oluştur
  - BackupMetadata, ProjectMetadata, TaskMetadata, AnnotationMetadata, UserPreferences modellerini tanımla
  - BackupResult, RestoreResult, ProgressInfo, ChangedItem, OfflineOperation modellerini tanımla
  - Enum tanımlarını oluştur: BackupType, DataType, ChangeType, OperationType, BackupErrorType
  - Her model için toJson() ve fromJson() metodlarını implement et
  - _Gereksinimler: 1.2, 1.3, 2.2, 3.4, 4.2, 5.2, 10.2, 10.3, 10.4, 15.1, 15.3_

- [x] 2. Hata yönetimi ve retry mekanizmasını implement et
  - [x] 2.1 BackupException sınıfını ve hata tiplerini oluştur
    - `lib/services/backup/exceptions/backup_exception.dart` dosyasını oluştur
    - BackupException sınıfını ve BackupErrorType enum'ını tanımla
    - Türkçe hata mesajları için ErrorMessages sınıfını oluştur
    - _Gereksinimler: 12.5, 16.4_

  - [x] 2.2 RetryHandler servisini implement et
    - `lib/services/backup/retry_handler.dart` dosyasını oluştur
    - execute() ve executeWithBackoff() metodlarını implement et
    - Farklı hata tipleri için retry stratejilerini uygula
    - Maksimum 3 deneme, 2 saniye aralık
    - _Gereksinimler: 1.4, 1.5, 2.5, 3.6, 8.7, 12.1, 12.2, 12.3, 12.4, 12.6_

  - [ ]* 2.3 RetryHandler için unit testler yaz
    - Başarılı işlem (retry yok) senaryosunu test et
    - Başarısız işlem (max retry) senaryosunu test et
    - Exponential backoff davranışını test et
    - Farklı hata tipleri için retry stratejilerini test et

- [x] 3. Chunk upload/download mekanizmasını implement et
  - [x] 3.1 ChunkUploader servisini oluştur
    - `lib/services/backup/chunk_uploader.dart` dosyasını oluştur
    - uploadInChunks() metodunu implement et (1MB chunk size, 5MB threshold)
    - uploadChunksStream() metodunu implement et
    - Progress callback entegrasyonu
    - _Gereksinimler: 3.3, 14.1, 14.3_

  - [x] 3.2 ChunkDownloader servisini oluştur
    - `lib/services/backup/chunk_downloader.dart` dosyasını oluştur
    - downloadInChunks() metodunu implement et
    - downloadChunksStream() metodunu implement et
    - Progress callback entegrasyonu
    - _Gereksinimler: 8.3, 14.2_

  - [ ]* 3.3 Chunk upload/download için unit testler yaz
    - Dosya boyutu threshold kontrolünü test et
    - Chunk'lara bölme işlemini test et
    - Progress callback çağrılmasını test et
    - Hata durumlarını test et

- [x] 4. Delta sync ve debounce mekanizmalarını implement et
  - [x] 4.1 DeltaSyncManager servisini oluştur
    - `lib/services/backup/delta_sync_manager.dart` dosyasını oluştur
    - markChanged(), getChangedItems(), clearChanges() metodlarını implement et
    - updateLastSyncTime() ve getLastSyncTime() metodlarını implement et
    - SharedPreferences ile persistence
    - _Gereksinimler: 6.5, 14.4_

  - [x] 4.2 DebounceTimer sınıfını oluştur
    - `lib/services/backup/debounce_timer.dart` dosyasını oluştur
    - schedule(), cancel() metodlarını implement et
    - 5 saniye default delay
    - isActive getter'ı
    - _Gereksinimler: 1.1, 2.1, 5.1, 6.1, 6.2_

  - [ ]* 4.3 DeltaSyncManager ve DebounceTimer için unit testler yaz
    - Değişiklik kaydı ve alma işlemlerini test et
    - Debounce timer davranışını test et
    - Çoklu çağrılarda debounce davranışını test et
    - SharedPreferences persistence'ı test et

- [x] 5. Offline queue mekanizmasını implement et
  - [x] 5.1 OfflineQueueManager servisini oluştur
    - `lib/services/backup/offline_queue_manager.dart` dosyasını oluştur
    - enqueue(), getQueue(), dequeue(), clearQueue() metodlarını implement et
    - isEmpty() metodunu implement et
    - SharedPreferences ile persistence
    - _Gereksinimler: 17.1, 17.2_

  - [ ]* 5.2 OfflineQueueManager için unit testler yaz
    - Kuyruğa ekleme ve çıkarma işlemlerini test et
    - Kuyruk boş kontrolünü test et
    - SharedPreferences persistence'ı test et

- [x] 6. Checkpoint - Temel altyapı testlerini çalıştır
  - Tüm testlerin başarılı olduğundan emin ol, sorular varsa kullanıcıya sor.

- [x] 7. Firebase Storage servisini implement et
  - [x] 7.1 StorageService temel yapısını oluştur
    - `lib/services/backup/storage_service.dart` dosyasını oluştur
    - Firebase Storage ve Auth bağımlılıklarını ekle
    - ChunkUploader, ChunkDownloader, RetryHandler entegrasyonu
    - _Gereksinimler: 3.1, 3.2_

  - [x] 7.2 Fotoğraf yükleme metodlarını implement et
    - uploadPhoto() metodunu implement et (chunk upload ile)
    - uploadPhotos() metodunu implement et (paralel, max 3)
    - Fotoğraf sıkıştırma (quality: 85)
    - Storage path: "users/{userId}/photos/{projectId}.{extension}"
    - Progress callback entegrasyonu
    - _Gereksinimler: 3.1, 3.2, 3.3, 3.5, 3.7, 14.2, 14.3_

  - [x] 7.3 Fotoğraf indirme metodlarını implement et
    - downloadPhoto() metodunu implement et (chunk download ile)
    - downloadPhotos() metodunu implement et (paralel, max 3)
    - Progress callback entegrasyonu
    - _Gereksinimler: 8.3, 14.2_

  - [x] 7.4 Fotoğraf silme metodlarını implement et
    - deletePhoto() metodunu implement et
    - deleteAllPhotos() metodunu implement et
    - _Gereksinimler: 11.4_

  - [ ]* 7.5 StorageService için integration testler yaz
    - Dosya yükleme işlemini test et
    - Dosya indirme işlemini test et
    - Dosya silme işlemini test et
    - Chunk upload/download işlemlerini test et

- [x] 8. Firebase Firestore servisini implement et
  - [x] 8.1 FirestoreService temel yapısını oluştur
    - `lib/services/backup/firestore_service.dart` dosyasını oluştur
    - Firebase Firestore ve Auth bağımlılıklarını ekle
    - RetryHandler entegrasyonu
    - _Gereksinimler: 1.2, 2.2_

  - [x] 8.2 Metadata kaydetme metodlarını implement et
    - saveProjects() metodunu implement et
    - saveTasks() metodunu implement et
    - saveAnnotations() metodunu implement et
    - saveUserPreferences() metodunu implement et
    - saveBackupMetadata() metodunu implement et
    - Batch operations kullan (max 500 operation)
    - _Gereksinimler: 1.2, 1.3, 2.2, 2.3, 4.2, 4.3, 5.2, 10.2_

  - [x] 8.3 Metadata okuma metodlarını implement et
    - fetchAllMetadata() metodunu implement et
    - Tüm koleksiyonlardan veri çek (projects, tasks, annotations, preferences)
    - _Gereksinimler: 8.2, 9.1_

  - [x] 8.4 Veri silme metodunu implement et
    - deleteAllData() metodunu implement et
    - Tüm koleksiyonları ve dökümanları sil
    - _Gereksinimler: 11.3_

  - [ ]* 8.5 FirestoreService için integration testler yaz
    - Metadata kaydetme işlemlerini test et
    - Metadata okuma işlemlerini test et
    - Veri silme işlemini test et
    - Batch operations'ı test et

- [x] 9. Checkpoint - Firebase servisleri testlerini çalıştır
  - Tüm testlerin başarılı olduğundan emin ol, sorular varsa kullanıcıya sor.

- [x] 10. BackupService orchestrator'ını implement et
  - [x] 10.1 BackupService temel yapısını oluştur
    - `lib/services/backup/backup_service.dart` dosyasını oluştur
    - Tüm bağımlılıkları inject et (FirestoreService, StorageService, AnnotationStorageService, DeltaSyncManager, DebounceTimer, OfflineQueueManager)
    - Singleton pattern uygula
    - _Gereksinimler: 1.1, 2.1_

  - [x] 10.2 Otomatik yedekleme metodunu implement et
    - scheduleBackup() metodunu implement et
    - Debounce timer ile 5 saniye gecikme
    - Delta sync kontrolü
    - Offline queue entegrasyonu
    - _Gereksinimler: 1.1, 2.1, 5.1, 6.1, 6.2, 6.5, 6.6, 17.1, 17.2_

  - [x] 10.3 Manuel tam yedekleme metodunu implement et
    - backupAll() metodunu implement et
    - Tüm veri tiplerini yedekle (projects, tasks, annotations, photos, preferences)
    - Progress callback ile ilerleme bildirimi
    - Retry mekanizması entegrasyonu
    - _Gereksinimler: 1.2, 1.3, 1.4, 2.2, 2.3, 3.1, 3.4, 4.2, 5.2, 7.2, 7.3_

  - [x] 10.4 Delta yedekleme metodunu implement et
    - backupDelta() metodunu implement et
    - Sadece değişen verileri yedekle
    - DeltaSyncManager ile değişiklik takibi
    - Progress callback ile ilerleme bildirimi
    - _Gereksinimler: 6.5, 14.4_

  - [x] 10.5 Yardımcı metodları implement et
    - getLastBackupInfo() metodunu implement et
    - deleteCloudData() metodunu implement et
    - _Gereksinimler: 10.1, 10.2, 10.3, 10.4, 11.2, 11.3, 11.4, 11.5_

  - [ ]* 10.6 BackupService için integration testler yaz
    - Tam yedekleme akışını test et
    - Delta yedekleme akışını test et
    - Otomatik yedekleme tetiklenmesini test et
    - Progress tracking'i test et

- [x] 11. RestoreService orchestrator'ını implement et
  - [x] 11.1 RestoreService temel yapısını oluştur
    - `lib/services/backup/restore_service.dart` dosyasını oluştur
    - Tüm bağımlılıkları inject et (FirestoreService, StorageService, AnnotationStorageService)
    - Singleton pattern uygula
    - _Gereksinimler: 8.1, 8.2_

  - [x] 11.2 Bulut yedek kontrolü metodlarını implement et
    - hasCloudBackup() metodunu implement et
    - getBackupMetadata() metodunu implement et
    - _Gereksinimler: 9.1, 9.2_

  - [x] 11.3 Tam geri yükleme metodunu implement et
    - restoreAll() metodunu implement et
    - Firestore'dan tüm metadata'yı indir
    - Storage'dan tüm fotoğrafları indir
    - Local database'e kaydet (AnnotationStorageService)
    - Progress callback ile ilerleme bildirimi
    - Retry mekanizması entegrasyonu
    - clearLocalData parametresi ile mevcut veri silme
    - _Gereksinimler: 8.2, 8.3, 8.4, 8.5, 8.6, 8.7, 8.8, 9.3, 15.3, 15.5_

  - [x] 11.4 Seçici geri yükleme metodunu implement et
    - restoreSelective() metodunu implement et
    - Sadece seçilen veri tiplerini geri yükle
    - Progress callback ile ilerleme bildirimi
    - _Gereksinimler: 8.2, 8.3, 8.4, 8.5_

  - [ ]* 11.5 RestoreService için integration testler yaz
    - Tam geri yükleme akışını test et
    - Seçici geri yükleme akışını test et
    - İlk kurulum senaryosunu test et
    - Veri bütünlüğü kontrolünü test et

- [x] 12. Checkpoint - Backup ve Restore servisleri testlerini çalıştır
  - Tüm testlerin başarılı olduğundan emin ol, sorular varsa kullanıcıya sor.

- [x] 13. Kullanıcı arayüzü bileşenlerini oluştur
  - [x] 13.1 BackupScreen widget'ını oluştur
    - `lib/screens/backup_screen.dart` dosyasını oluştur
    - "Şimdi Yedekle" butonu ekle
    - "Geri Yükle" butonu ekle
    - "Bulut Verilerini Sil" butonu ekle
    - Son yedekleme bilgilerini göster (tarih, boyut, sayılar)
    - _Gereksinimler: 7.1, 7.2, 8.1, 8.2, 10.1, 10.2, 10.3, 10.4, 10.5, 11.1_

  - [x] 13.2 Progress indicator widget'larını oluştur
    - `lib/widgets/backup_progress_indicator.dart` dosyasını oluştur
    - Yüzde gösterimi
    - Mevcut işlem bilgisi
    - Animasyonlar
    - _Gereksinimler: 6.3, 7.3, 8.5_

  - [x] 13.3 Onay dialog'larını oluştur
    - Geri yükleme onay dialog'u
    - Bulut verilerini silme onay dialog'u
    - İlk kurulum yedek bulundu dialog'u
    - _Gereksinimler: 8.8, 9.2, 9.3, 9.4, 11.2, 11.3_

  - [x] 13.4 Durum göstergeleri widget'larını oluştur
    - Otomatik yedekleme durumu göstergesi (küçük ilerleme göstergesi)
    - Başarı göstergesi (yeşil tik)
    - Çevrimdışı durumu göstergesi
    - _Gereksinimler: 6.3, 6.4, 17.3, 17.4_

  - [ ]* 13.5 UI widget'ları için widget testler yaz
    - UI elemanlarının varlığını test et
    - Buton tıklama davranışlarını test et
    - Progress gösterimini test et
    - Hata mesajı gösterimini test et

- [x] 14. İlk kurulum senaryosunu implement et
  - [x] 14.1 App başlangıcında yedek kontrolü ekle
    - `lib/main.dart` veya ilgili başlangıç dosyasına yedek kontrolü ekle
    - Kullanıcı giriş yaptıktan sonra hasCloudBackup() kontrolü
    - Yedek varsa dialog göster
    - _Gereksinimler: 9.1, 9.2, 9.5_

  - [x] 14.2 İlk kurulum dialog'unu implement et
    - "Verileriniz bulundu! Geri yüklemek ister misiniz?" dialog'u
    - "Evet" seçeneği ile tam geri yükleme başlat
    - "Hayır" seçeneği ile boş uygulama devam et
    - _Gereksinimler: 9.2, 9.3, 9.4_

- [x] 15. Otomatik yedekleme entegrasyonunu tamamla
  - [x] 15.1 Veri değişikliği listener'larını ekle
    - Project oluşturma/güncelleme listener'ı
    - Task oluşturma/güncelleme/silme listener'ı
    - Annotation oluşturma listener'ı
    - User preferences değişiklik listener'ı
    - Her değişiklikte BackupService.scheduleBackup() çağır
    - _Gereksinimler: 1.1, 2.1, 4.1, 5.1, 6.1_

  - [x] 15.2 Çevrimdışı/çevrimiçi durum takibini ekle
    - Connectivity paketini ekle
    - Çevrimdışı durumda değişiklikleri offline queue'ya ekle
    - Çevrimiçi olunca offline queue'yu işle
    - _Gereksinimler: 6.6, 17.1, 17.2, 17.3, 17.4_

- [x] 16. Firebase Security Rules'ları yapılandır
  - [x] 16.1 Firestore Security Rules'ları ekle
    - Firebase Console'da Firestore Security Rules'ı güncelle
    - user_backups koleksiyonu için kullanıcı bazlı erişim kontrolü
    - Subcollections (projects, tasks, annotations) için kurallar
    - _Gereksinimler: 16.2_

  - [x] 16.2 Storage Security Rules'ları ekle
    - Firebase Console'da Storage Security Rules'ı güncelle
    - users/{userId}/photos/ için kullanıcı bazlı erişim kontrolü
    - Dosya boyutu limiti (10MB)
    - Sadece image/* content type kontrolü
    - _Gereksinimler: 16.3_

- [x] 17. Logging ve monitoring ekle
  - [x] 17.1 BackupLogger sınıfını oluştur
    - `lib/services/backup/backup_logger.dart` dosyasını oluştur
    - info(), error(), warning() metodlarını implement et
    - Debug modda console log
    - Production'da Firebase Crashlytics entegrasyonu (opsiyonel)
    - _Gereksinimler: 12.6_

  - [x] 17.2 Tüm servislere logging ekle
    - BackupService, RestoreService, FirestoreService, StorageService'e logging ekle
    - Önemli işlemleri logla (başlangıç, başarı, hata)
    - _Gereksinimler: 2.5, 12.6_

- [x] 18. Konfigürasyon ve environment setup
  - [x] 18.1 BackupConfig sınıfını oluştur
    - `lib/config/backup_config.dart` dosyasını oluştur
    - Tüm sabit değerleri tanımla (maxRetries, retryDelay, debounceDelay, chunkSize, etc.)
    - _Gereksinimler: 1.5, 3.3, 6.1, 12.2, 12.3, 13.1, 14.1, 14.2_

  - [x] 18.2 pubspec.yaml bağımlılıklarını ekle
    - firebase_core, firebase_auth, firebase_storage, cloud_firestore
    - shared_preferences, path_provider, image
    - connectivity_plus (çevrimdışı destek için)

- [x] 19. Checkpoint - End-to-end testleri çalıştır
  - Tüm testlerin başarılı olduğundan emin ol, sorular varsa kullanıcıya sor.

- [x] 20. Performans optimizasyonlarını uygula
  - [x] 20.1 Fotoğraf sıkıştırma optimizasyonu
    - StorageService'de fotoğraf yüklemeden önce sıkıştırma uygula
    - image paketi ile quality: 85
    - _Gereksinimler: 14.3_

  - [x] 20.2 Batch operations optimizasyonu
    - FirestoreService'de batch write kullan (max 500 operation)
    - Çoklu metadata tek seferde yaz
    - _Gereksinimler: 1.2, 2.2_

  - [x] 20.3 Caching mekanizması ekle
    - Son yedekleme metadata'sını cache'le
    - Gereksiz Firestore read'leri önle
    - _Gereksinimler: 10.1_

  - [x] 20.4 Background processing optimizasyonu
    - Yedekleme/geri yükleme işlemlerini arka planda çalıştır
    - compute() ile isolate kullanımı (büyük veri işlemleri için)
    - _Gereksinimler: 14.6_

- [x] 21. Hata senaryolarını test et ve iyileştir
  - [x] 21.1 Ağ hatası senaryolarını test et
    - İnternet bağlantısı olmadan yedekleme dene
    - Yedekleme sırasında bağlantı kesilmesi
    - Retry mekanizmasının çalıştığını doğrula
    - _Gereksinimler: 12.1, 12.2, 12.3_

  - [x] 21.2 Yetki hatası senaryolarını test et
    - Oturum süresi dolmuş kullanıcı
    - Yetkisiz erişim denemeleri
    - _Gereksinimler: 16.1, 16.4_

  - [x] 21.3 Kota aşımı senaryosunu test et
    - Storage kotası dolduğunda davranış
    - Kullanıcıya bilgilendirme mesajı
    - _Gereksinimler: 13.1, 13.2, 13.3_

  - [x] 21.4 Veri bütünlüğü senaryolarını test et
    - Versiyon uyumsuzluğu
    - Bozuk veri
    - Geri yükleme sonrası veri doğrulama
    - _Gereksinimler: 15.1, 15.2, 15.3, 15.4, 15.5_

- [x] 22. Final checkpoint - Tüm testleri çalıştır ve doğrula
  - Tüm unit, integration ve widget testlerini çalıştır
  - Tüm gereksinimlerin karşılandığını doğrula
  - Performans metriklerini kontrol et
  - Kullanıcıya sorular varsa sor

## Notlar

- `*` ile işaretlenmiş görevler opsiyoneldir ve daha hızlı MVP için atlanabilir
- Her görev spesifik gereksinimlere referans verir (traceability için)
- Checkpoint'ler incremental validation sağlar
- Property testler universal correctness özelliklerini doğrular (bu özellik için design'da Correctness Properties bölümü yok, bu nedenle property test görevleri eklenmedi)
- Unit testler spesifik örnekleri ve edge case'leri doğrular
- Integration testler end-to-end akışları doğrular

## Bağımlılıklar

Bu implementation için gerekli Flutter paketleri:
- firebase_core: ^2.24.0
- firebase_auth: ^4.15.0
- firebase_storage: ^11.5.0
- cloud_firestore: ^4.13.0
- shared_preferences: ^2.2.2
- path_provider: ^2.1.1
- image: ^4.1.3
- connectivity_plus: ^5.0.0

## Tahmini Süre

- Temel altyapı (Görev 1-6): 2-3 gün
- Firebase servisleri (Görev 7-9): 3-4 gün
- Orchestrator servisleri (Görev 10-12): 2-3 gün
- UI ve entegrasyon (Görev 13-15): 2-3 gün
- Konfigürasyon ve optimizasyon (Görev 16-20): 2-3 gün
- Test ve iyileştirme (Görev 21-22): 2-3 gün

**Toplam tahmini süre**: 13-19 gün
