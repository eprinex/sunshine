# 🗄️ Database — SQLite

#backend #database #sqlite

---

## Özet
Backend için SQLite (`backend/data.sqlite`), Flutter tarafında `sqflite` paketi.

---

## Backend SQLite

| Dosya | Açıklama |
|---|---|
| `backend/data.sqlite` | Veritabanı dosyası |
| `backend/db.js` | Bağlantı ve sorgu yönetimi |

---

## Flutter SQLite (sqflite)

`sqflite ^2.4.1` paketi ile lokal veritabanı.

---

## Tablolar

> Tabloları `backend/db.js` inceleyerek buraya ekle

| Tablo | Açıklama | Alanlar |
|---|---|---|
| | | |

---

## Veri Akışı

```
Flutter (sqflite) ←→ Local cache
Flutter           ←→ Backend API ←→ SQLite
Flutter           ←→ Firestore (sync)
```

---

## 🔗 Bağlantılar

- [[API Endpoints]]
- [[Sync & Backup]]

---

## 📝 Notlar

