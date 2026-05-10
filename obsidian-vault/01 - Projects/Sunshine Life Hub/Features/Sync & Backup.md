# 🔄 Sync & Backup — Ana Harita

#feature #sync #backup #firebase #googledrive

---

## 🚨 Mevcut Durum: SORUNLU

> Sistemde **iki ayrı backup implementasyonu** var ve bunlar çakışıyor.
> Google Drive sync yarım kalmış, ConnectivityService başlatılmıyor.

**Detaylı sorun analizi için:** [[Backup Sorunları]]
**Çözüm planı için:** [[Backup Çözüm Planı]]

---

## 📁 Dosya Yapısı

### ✅ Birincil Sistem (Firebase) — Kullanılacak olan
```
lib/services/backup/
├── backup_service.dart        ← Ana backup servisi
├── restore_service.dart       ← Geri yükleme
├── firestore_service.dart     ← Firestore işlemleri
├── storage_service.dart       ← Dosya depolama
├── connectivity_service.dart  ← Bağlantı takibi
├── connectivity_provider.dart ← Riverpod provider
├── delta_sync_manager.dart    ← Sadece değişenleri sync
├── offline_queue_manager.dart ← Offline kuyruk
├── retry_handler.dart         ← Hata tekrar deneme
├── debounce_timer.dart        ← 5sn geciktirme
└── backup_logger.dart         ← Loglama
```

### ⚠️ İkincil Sistem (Google Drive) — Yarım kalmış
```
lib/features/sync/
├── sync_service.dart          ← TODO'lar var, eksik
├── backup_service.dart        ← DUPLICATE! Silinmeli
├── google_drive_service.dart  ← Dosya işlemleri var
└── providers/sync_provider.dart ← Kullanılmayan kod
```

---

## 🔧 Veri Akışı (Birincil Sistem)

```
Kullanıcı değişikliği (task/proje/ayar)
         ↓
BackupService.scheduleBackup() [5sn debounce]
         ↓
Bağlantı kontrolü
    ├─ Online  → backupAll() / backupDelta()
    │              ↓
    │         Fotoğraf sıkıştır → Storage'a yükle
    │         Metadata → Firestore'a kaydet
    │         DeltaSyncManager güncelle
    │
    └─ Offline → OfflineQueueManager'a ekle
                    ↓
              Bağlantı gelince → otomatik işle
```

---

## 🗄️ Firestore Yapısı

```
user_backups/{userId}/
  ├─ projects/{projectId}/
  │   └─ annotations/{annotationId}/
  ├─ tasks/{taskId}/
  └─ preferences/current/
```

---

## 🔗 Bağlantılar

- [[Backup Sorunları]] — Tüm sorunların listesi
- [[Backup Çözüm Planı]] — Adım adım çözüm
- [[Auth & Cloud]] — Backup için auth gerekli
- [[Annotate System]] — Projeler yedekleniyor
- [[Work Tools]] — Task'lar yedekleniyor

