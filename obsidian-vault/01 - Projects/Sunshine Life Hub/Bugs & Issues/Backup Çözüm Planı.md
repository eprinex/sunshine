# ✅ Backup Çözüm Planı

#backup #sync #plan #görev

---

## 🎯 Hedef

Backup sistemini tek, çalışan, güvenilir bir yapıya kavuşturmak.
Birincil sistem: **Firebase** (`lib/services/backup/`)

---

## Adım 1 — Duplicate Backup Servisini Sil 🔴

**Dosya:** `lib/features/sync/backup_service.dart`

- [ ] `lib/features/sync/backup_service.dart` dosyasını sil
- [ ] Bu dosyayı import eden yerleri bul ve `lib/services/backup/backup_service.dart`'a yönlendir
- [ ] Derlemeyi kontrol et

**Komut:**
```bash
# Import eden dosyaları bul
grep -r "features/sync/backup_service" lib/
```

---

## Adım 2 — ConnectivityService'i Başlat 🔴

**Dosya:** `lib/main.dart`

- [ ] `main.dart`'ı aç
- [ ] `initializeConnectivity()` fonksiyonunu ekle:

```dart
import 'package:sunshine_life_hub/services/backup/connectivity_service.dart';
import 'package:sunshine_life_hub/services/backup/offline_queue_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> initializeConnectivity() async {
  final prefs = await SharedPreferences.getInstance();
  final offlineQueue = OfflineQueueManager(prefs);
  final connectivityService = ConnectivityService(offlineQueue: offlineQueue);
  await connectivityService.initialize();
}
```

- [ ] `main()` fonksiyonunda `await initializeConnectivity()` çağır
- [ ] Test: WiFi kapat → değişiklik yap → WiFi aç → sync oldu mu kontrol et

---

## Adım 3 — Google Drive Sync Kararı 🔴

İki seçenek var, birini seç:

### Seçenek A: Google Drive Sync'i Tamamla
- [ ] `lib/features/sync/sync_service.dart` satır ~47: `TODO: Merge with local data` → conflict resolution yaz
- [ ] Satır ~50: `TODO: Implement actual data upload based on dataType` → her data tipi için upload yaz
- [ ] `SyncNotifier._listenToSyncStatus()` metodunu bağla

### Seçenek B: Google Drive Sync'i Kaldır (Daha Hızlı)
- [ ] `lib/features/sync/` klasörünü archive'a taşı
- [ ] UI'dan Google Drive sync butonlarını kaldır
- [ ] Sadece Firebase backup kullan

**Karar:** ⬜ A  ⬜ B

---

## Adım 4 — print() → BackupLogger 🟡

**Dosya:** `lib/services/backup/connectivity_service.dart`

- [ ] Tüm `print()` çağrılarını `BackupLogger` ile değiştir:

```dart
// Önce
print('ConnectivityService: Online');

// Sonra
BackupLogger.log('ConnectivityService: Online');
```

---

## Adım 5 — Kullanılmayan Kodu Temizle 🟡

- [ ] `SyncNotifier._listenToSyncStatus()` → ya bağla ya sil
- [ ] `ChunkUploader.fileSize` → sil
- [ ] `ChunkDownloader.totalBytes` → sil
- [ ] `RetryHandler` gereksiz import'ları kaldır
- [ ] `GoogleDriveService` gereksiz import'ları kaldır

---

## Adım 6 — Test Et 🟡

- [ ] Online backup testi: değişiklik yap → 5sn bekle → Firebase'de görünüyor mu?
- [ ] Offline testi: WiFi kapat → değişiklik yap → WiFi aç → otomatik sync oldu mu?
- [ ] Hızlı değişiklik testi: 5 saniyede 10 değişiklik → sadece 1 backup mı tetiklendi?

---

## Adım 7 — UI İyileştirmeleri 🟢

- [ ] Backup durumu göstergesi ekle (Syncing... / Offline / Tamamlandı)
- [ ] Manuel sync butonu ekle (Settings ekranına)
- [ ] Son backup zamanını göster

---

## 📊 İlerleme

```dataview
TASK
FROM "01 - Projects/Sunshine Life Hub/Bugs & Issues/Backup Çözüm Planı"
GROUP BY heading
```

---

## 🔗 Bağlantılar

- [[Backup Sorunları]] — Sorunların detayı
- [[Sync & Backup]] — Feature ana sayfası

