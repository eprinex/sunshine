# Bugfix Requirements Document

## Introduction

Google ile giriş yapıldıktan sonra, Ayarlar ekranındaki Hesap sekmesinde kullanıcı profili görünmüyor ve hala "Google ile Giriş Yap" butonu gösteriliyor. Bu, authentication state'inin UI'da doğru şekilde yansıtılmadığını gösteriyor. Ana ekranda yeşil tık (başarılı giriş göstergesi) görünmesine rağmen, Hesap sekmesi auth state'ini doğru okuyamıyor.

## Bug Analysis

### Current Behavior (Defect)

1.1 WHEN kullanıcı Google ile başarılı giriş yaptıktan sonra Ayarlar → Hesap sekmesine girdiğinde THEN sistem hala "Google ile Giriş Yap" butonunu gösteriyor

1.2 WHEN kullanıcı Google ile giriş yaptıktan sonra ana ekranda yeşil tık göründüğünde THEN Hesap sekmesinde kullanıcı profili (isim, email, fotoğraf) görünmüyor

1.3 WHEN authProvider state'i güncellendiğinde THEN SettingsScreen'deki Hesap sekmesi bu değişikliği algılamıyor

### Expected Behavior (Correct)

2.1 WHEN kullanıcı Google ile başarılı giriş yaptıktan sonra Ayarlar → Hesap sekmesine girdiğinde THEN sistem kullanıcı profilini (isim, email, fotoğraf) ve "Bağlı" durumunu göstermeli

2.2 WHEN kullanıcı Google ile giriş yaptıktan sonra ana ekranda yeşil tık göründüğünde THEN Hesap sekmesinde de aynı auth state yansımalı ve kullanıcı bilgileri görünmeli

2.3 WHEN authProvider state'i güncellendiğinde THEN SettingsScreen'deki Hesap sekmesi bu değişikliği anında algılamalı ve UI'ı güncellenmeli

2.4 WHEN CloudAuthScreen'de başarılı giriş yapıldığında THEN authProvider state'i `isAuthenticated: true` ve `user: GoogleUserModel` ile güncellenmeli

### Unchanged Behavior (Regression Prevention)

3.1 WHEN kullanıcı henüz giriş yapmadığında THEN Hesap sekmesinde "Google ile Giriş Yap" butonu görünmeye devam etmeli

3.2 WHEN kullanıcı çıkış yaptığında THEN Hesap sekmesi tekrar "Google ile Giriş Yap" butonunu göstermeli

3.3 WHEN kullanıcı giriş yapmış ve profil header'ında bilgileri görünüyorsa THEN bu bilgiler değişmeden kalmalı

3.4 WHEN Firebase Auth ve Google Sign-In senkronize çalışıyorsa THEN bu senkronizasyon bozulmamalı
