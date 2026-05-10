# 🔌 API Endpoints

#backend #api #nodejs #rest

---

## Özet
Node.js + Express tabanlı backend. `backend/server.js` ana giriş noktası.

---

## Sunucu Yapısı

```
backend/
├── server.js          ← Express sunucu
├── db.js              ← SQLite bağlantısı
├── routes/            ← API route'ları
└── utils/
    └── middleware.js  ← Auth middleware
```

---

## Base URL

```
Geliştirme: http://localhost:PORT
Üretim:     (tanımlanacak)
```

`lib/core/config/api_config.dart` dosyasında yapılandırılıyor.

---

## Endpoint Listesi

> Route dosyalarını inceleyerek buraya ekle

| Method | Endpoint | Açıklama | Auth |
|---|---|---|---|
| GET | /health | Sunucu durumu | ❌ |
| | | | |

---

## Middleware

`backend/utils/middleware.js` — Auth token doğrulama

---

## 🔗 Bağlantılar

- [[Database - SQLite]]
- [[Auth & Cloud]]
- [[Tech Stack]]

---

## 📝 Notlar

