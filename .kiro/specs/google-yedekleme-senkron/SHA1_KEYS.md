# SHA-1 Fingerprints

## Debug SHA-1 (Test için)

```
18:05:3B:0B:05:D4:41:35:DB:87:E5:EE:D7:ED:D2:38:70:73:08:DA
```

Bu SHA-1'i Google Cloud Console'da Android OAuth Client ID oluştururken kullan.

## Package Name

```
com.sunshine.sunshine_life_hub
```

## Google Cloud Console Adımları

1. [Google Cloud Console](https://console.cloud.google.com/) > APIs & Services > Credentials
2. CREATE CREDENTIALS > OAuth client ID
3. Application type: **Android**
4. Name: `Sunshine Life Hub Android Debug`
5. Package name: `com.sunshine.sunshine_life_hub`
6. SHA-1: `18:05:3B:0B:05:D4:41:35:DB:87:E5:EE:D7:ED:D2:38:70:73:08:DA`
7. CREATE

## Release SHA-1 (Production için)

Release keystore'un şifresi gerekli. Şifre ile:

```powershell
keytool -list -v -keystore sunshine-release-key.jks -alias sunshine-key
```

Şifre girdikten sonra SHA-1'i al ve Google Cloud Console'da yeni bir OAuth Client ID oluştur.

## Notlar

- Test için debug SHA-1 yeterli
- Production release için release SHA-1 gerekli
- Her iki SHA-1'i de aynı Google Cloud projesine ekleyebilirsin

