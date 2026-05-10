# 🐛 Backup Sistemi — Sorun Analizi

#bug #backup #sync #kritik

---

## 📊 Özet

| Öncelik | Sorun Sayısı |
|---|---|
| 🔴 Kritik | 3 |
| 🟡 Orta | 4 |
| 🟢 Küçük | 3 |

---

## 🔴 KRİTİK SORUNLAR

### 1. Çift Backup Sistemi (Duplicate)
- **Durum:** Açık
- **Dosyalar:**
  - `lib/services/backup/backup_service.dart` ← Birincil, kullanılacak
  - `lib/features/sync/backup_service.dart` ← DUPLICATE, silinmeli
- **Risk:** Hangi sistem çalışıyor belli değil, veri kaybı riski var
- **Çözüm:** [[Backup Çözüm Planı#Adım 1]]

---

### 2. ConnectivityService Başlatılmıyor
- **Durum:** Açık
- **Dosya:** `lib/services/backup/connectivity_service.dart`
- **Problem:** Servis yazılmış ama `main.dart`'ta initialize edilmiyor
- **Etki:** Offline kuyruk hiçbir zaman otomatik işlenmiyor
- **Çözüm:** [[Backup Çözüm Planı#Adım 2]]

---

### 3. Google Drive Sync Yarım Kalmış
- **Durum:** Açık
- **Dosya:** `lib/features/sync/sync_service.dart`
- **Problem:** İki kritik TODO var:
  ```dart
  // TODO: Merge with local data  (satır ~47)
  // TODO: Implement actual data upload based on dataType  (satır ~50)
  ```
- **Etki:** Google Drive sync hiç çalışmıyor
- **Çözüm:** [[Backup Çözüm Planı#Adım 3]]

---

## 🟡 ORTA SORUNLAR

### 4. print() Kullanımı
- **Dosya:** `lib/services/backup/connectivity_service.dart`
- **Problem:** `print()` yerine `BackupLogger` kullanılmalı
- **Etki:** Production'da loglar görünmez

### 5. Kullanılmayan Kod
- `SyncNotifier._listenToSyncStatus()` — tanımlı ama hiç çağrılmıyor
- `ChunkUploader.fileSize` — kullanılmıyor
- `ChunkDownloader.totalBytes` — kullanılmıyor

### 6. Gereksiz Import'lar
- `RetryHandler` → firebase_storage ve cloud_firestore import ediyor ama kullanmıyor
- `GoogleDriveService` → `googleapis_auth/auth_io.dart` kullanılmıyor

### 7. Library Directive Eksik
- `backup_enums.dart` → dangling doc comment var, library directive yok

---

## 🟢 KÜÇÜK SORUNLAR

### 8. Hata Mesajları
- `RestoreService` → .jpg ve .png denerken çok fazla log yazıyor

### 9. Dokümantasyon Eksik
- Backup sistemi için ana README yok
- Public metodların API dokümantasyonu eksik

### 10. Test Yok
- Backup/restore için unit test yok
- Offline kuyruk için integration test yok

---

## 🔗 Bağlantılar

- [[Backup Çözüm Planı]] — Çözüm adımları
- [[Sync & Backup]] — Feature ana sayfası

