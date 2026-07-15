# Sunshine Admin Panel

PC üzerinden Sunshine Life Hub verilerini yönetmek için ayrı Next.js paneli.
Mobil uygulamaya ek yük binmez; tüm veri erişimi **Firebase Admin SDK** ile yapılır.

## Özellikler

- Dashboard sayıları (users, teams, shares, FCM, backups)
- Kullanıcı listesi / arama / profil düzenleme / adminNotes
- Takım yönetimi: üyeler, roller, klasörler, projeler
- Destek sohbeti (`isAdminSupport: true`, senderName: Destek)
- Paylaşımlar, yedekler, FCM bildirimleri, audit log

## Kurulum

### 1. Firebase Web App

Firebase Console → Project settings → Add app → Web.
`admin-panel/.env.local` dosyasını `.env.example` üzerinden oluştur:

```bash
cd admin-panel
cp .env.example .env.local
```

`NEXT_PUBLIC_FIREBASE_*` alanlarını Web app config ile doldur.

### 2. Service Account

Firebase Console → Project settings → Service accounts → Generate new private key.

JSON dosyasını `admin-panel/service-account.json` olarak kaydet (git'e ekleme).

`.env.local`:

```
FIREBASE_SERVICE_ACCOUNT_PATH=./service-account.json
```

veya tek satır JSON:

```
FIREBASE_SERVICE_ACCOUNT={"type":"service_account",...}
```

### 3. Admin claim

Kendi Firebase Auth UID veya e-postanı admin yap:

```bash
cd admin-panel
node scripts/set-admin-claim.mjs your@email.com
```

Ardından uygulamadan / panelden **çıkış yapıp tekrar giriş** yap (claim yenilensin).

### 4. Çalıştır

```bash
cd admin-panel
npm install
npm run dev
```

Tarayıcı: http://localhost:3000

## Production

- Env secret'ları Vercel / Firebase Hosting / Cloud Run'a koy
- `NODE_ENV=production` ile session cookie `secure` olur
- HTTPS zorunlu
- Service account'u asla public repo'ya koyma

Örnek Vercel:

```bash
cd admin-panel
vercel
```

Firestore rules deploy (repo kökünden):

```bash
firebase deploy --only firestore:rules
```

## Güvenlik modeli

1. Sadece `admin: true` custom claim'li hesaplar session alabilir
2. API route'lar session cookie doğrular
3. Okuma/yazma Admin SDK ile (client rules bypass)
4. Kritik işlemler `audit_logs` koleksiyonuna yazılır
5. Mobil client Firestore rules: takım verisi üyelik ile sınırlı; audit sadece admin claim

## Klasör yapısı

```
admin-panel/
  scripts/set-admin-claim.mjs
  src/app/(panel)/...   # dashboard sayfaları
  src/app/api/...       # Admin SDK API
  src/lib/...           # firebase, auth, audit
```

## Şifre sıfırlama (özel Auth action sayfası)

Varsayılan Firebase sayfası yerine markalı sayfa:

1. Hosting deploy (repo kökünden):

```bash
firebase deploy --only hosting
```

Sayfa URL: `https://superapp-9d985.web.app/auth/action`

Alternatif (admin panel Vercel): `https://<admin-panel-domain>/auth/action`

2. Firebase Console → Authentication → Templates → Password reset → **Customize action URL**:

```
https://superapp-9d985.web.app/auth/action
```

(veya admin panel public URL). `mode`, `oobCode`, `apiKey`, `continueUrl` query parametreleri Firebase tarafından eklenir.

3. E-posta HTML şablonunu Console'dan isteğe bağlı düzenleyin (MCP ile HTML güncelleme yok).

## Zengin admin özellikleri

- Global arama (kullanıcı / takım / destek)
- Operasyon dashboard (alertler, açık destek, pasif takım, audit)
- Destek masası: yanıt + durum + öncelik + FCM
- Kullanıcı 360: timeline, disable/enable, takıma ekle
- Takım: bakım notu, chat mesaj silme, aktif/pasif
- Tablolarda sayfalama + CSV export
- Bildirim şablonları, Sistem sayfası

## Uygulama bağımsızlığı

Mobil uygulama **yalnızca Firebase** kullanır. Admin panel PC'de ayrı çalışır;
panel kapalı olsa bile uygulama normal çalışır. Destek talepleri Firestore
`support_tickets` koleksiyonuna yazılır (panel online olmak zorunda değil).
