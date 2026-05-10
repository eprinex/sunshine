# Release SHA-1 Alma Komutu

Projenizde `sunshine-release-key.jks` dosyası var. Bu dosyanın SHA-1'ini almak için:

## Komut

```powershell
keytool -list -v -keystore sunshine-release-key.jks -alias sunshine-key
```

## Şifre

Şifre sorduğunda keystore şifresini gir.

## Çıktı

Şuna benzer bir çıktı alacaksın:

```
Certificate fingerprints:
         SHA1: AA:BB:CC:DD:EE:FF:00:11:22:33:44:55:66:77:88:99:AA:BB:CC:DD
         SHA256: ...
```

**SHA1** satırındaki değeri kopyala ve Google Cloud Console'da kullan!

## Debug SHA-1 (Test için)

Test için debug keystore'un SHA-1'ini kullanabilirsin:

```powershell
keytool -list -v -keystore %USERPROFILE%\.android\debug.keystore -alias androiddebugkey -storepass android -keypass android
```

Bu komut şifre sormaz ve hemen SHA-1'i verir.

