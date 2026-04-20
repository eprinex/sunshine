# Sunshine Life Hub Backend

Node.js + Express + SQLite + JWT authentication backend.

## Kurulum

```bash
npm install
```

## Çalıştırma

```bash
npm run dev
```

Sunucu `http://localhost:8081` adresinde çalışacaktır.

## API Endpoints

### Auth

- `POST /auth/register` - Yeni kullanıcı kaydı
  - Body: `{ email, password, name? }`
  - Response: `{ user, token }`

- `POST /auth/login` - Giriş
  - Body: `{ email, password }`
  - Response: `{ user, token }`

- `GET /auth/me` - Kullanıcı bilgileri (JWT gerekli)
  - Header: `Authorization: Bearer TOKEN`
  - Response: `{ user }`

### Health

- `GET /health` - Sağlık kontrolü
  - Response: `{ status: 'ok' }`

## Ortam Değişkenleri (.env)

```
PORT=8081
JWT_SECRET=your_secret_key_here
CORS_ORIGIN=*
```

## Veritabanı

SQLite (`data.sqlite`) otomatik olarak oluşturulur.

Tablo: `users`
- id (INTEGER PRIMARY KEY)
- email (TEXT UNIQUE)
- password_hash (TEXT)
- name (TEXT)
- created_at (TEXT)
