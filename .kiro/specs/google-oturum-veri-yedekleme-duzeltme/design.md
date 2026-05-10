# Google Oturum ve Veri Yedekleme Düzeltme Tasarımı

## Overview

Bu tasarım dokümanı Google Sign-In oturum kalıcılığı ve veri geri yükleme sistemindeki iki kritik bug'ın düzeltilmesi için teknik çözüm yaklaşımını tanımlar. Mevcut sistem `signInSilently()` fonksiyonunu doğru şekilde kullanamamakta ve geri yükleme işlevi hiç implement edilmemiş durumda. Bu bug'lar kullanıcıların her uygulama açılışında tekrar giriş yapmak zorunda kalmasına ve yedeklenen verilerini geri yükleyememesine neden olmaktadır.

## Glossary

- **Bug_Condition (C)**: Oturum kalıcılığı ve geri yükleme işlevlerinin başarısız olduğu durumlar
- **Property (P)**: Kullanıcı oturumunun kalıcı olması ve yedeklenen verilerin geri yüklenebilmesi
- **Preservation**: Mevcut yedekleme, çıkış yapma ve ilk giriş işlevlerinin değişmeden korunması
- **signInSilently()**: Google Sign-In SDK'sının sessiz oturum açma fonksiyonu
- **AuthProvider**: Riverpod ile yönetilen authentication state provider'ı
- **SecureStorageService**: Token ve kullanıcı bilgilerini güvenli şekilde saklayan servis
- **BackupService**: Firebase ile yedekleme/geri yükleme işlemlerini yöneten servis

## Bug Details

### Bug Condition

Bug'lar iki farklı durumda ortaya çıkmaktadır: oturum kalıcılığı sorunu ve geri yükleme işlevinin eksikliği. `AuthProvider._checkAuthStatus()` fonksiyonu `signInSilently()` çağrısını yapmakta ancak kullanıcı oturumu kalıcı olmamakta. Ayrıca `BackupScreen` geri yükleme butonunda sadece "Bu özellik yakında gelecek" mesajı göstermekte.

**Formal Specification:**
```
FUNCTION isBugCondition(input)
  INPUT: input of type AppStartEvent OR RestoreButtonClickEvent
  OUTPUT: boolean
  
  RETURN (input.type == "AppStart" AND previouslySignedIn(input.user) AND NOT signInSilently_success())
         OR (input.type == "RestoreButtonClick" AND hasBackupData(input.user) AND NOT restoreFunction_implemented())
END FUNCTION
```

### Examples

- **Oturum Kalıcılığı**: Kullanıcı Google ile giriş yapar, uygulamayı kapatır, tekrar açar → Sistem giriş ekranını gösterir (beklenen: otomatik giriş)
- **Geri Yükleme**: Kullanıcı verilerini yedekler, uygulamayı sıfırlar, giriş yapar, "Geri Yükle" butonuna basar → "Bu özellik yakında gelecek" mesajı (beklenen: veriler geri yüklenir)
- **Token Yönetimi**: signInSilently() çağrısı yapılır ancak stored token'lar kullanılmaz → Her seferinde manuel giriş gerekir
- **Firebase Auth Entegrasyonu**: Google Sign-In ile Firebase Auth arasında senkronizasyon eksik → Backup servisi kullanıcıyı tanımaz

## Expected Behavior

### Preservation Requirements

**Unchanged Behaviors:**
- Manuel "Çıkış Yap" butonu ile çıkış yapma işlevi tam olarak çalışmaya devam etmeli
- İlk kez uygulama açan kullanıcılar için giriş ekranı gösterilmesi değişmemeli
- Mevcut yedekleme işlevi (Google Drive'a veri yükleme) tam olarak çalışmaya devam etmeli

**Scope:**
Manuel çıkış yapma, ilk giriş deneyimi ve mevcut yedekleme işlevleri bu düzeltmeden etkilenmemelidir. Bu şunları içerir:
- Kullanıcının manuel olarak "Çıkış Yap" butonuna basması
- Hiç giriş yapmamış kullanıcılar için ilk deneyim
- Google Drive'a veri yükleme işlemi
- Çevrimdışı mod çalışması

## Hypothesized Root Cause

Mevcut bug analizine dayanarak, en olası sorunlar şunlardır:

1. **Firebase Auth Entegrasyonu Eksikliği**: Google Sign-In ile Firebase Auth arasında senkronizasyon yok
   - `GoogleAuthService.signInSilently()` sadece Google Sign-In SDK'sını kullanıyor
   - Firebase Auth ile credential senkronizasyonu yapılmıyor
   - `BackupService` Firebase Auth'a bağımlı ama Google Sign-In ile entegre değil

2. **Token Persistence Sorunu**: Stored token'lar signInSilently() için kullanılmıyor
   - `SecureStorageService` token'ları saklıyor ama `signInSilently()` bunları kullanmıyor
   - Google Sign-In SDK'sının kendi persistence mekanizması düzgün çalışmıyor

3. **Geri Yükleme İşlevi Eksikliği**: `BackupScreen` sadece placeholder kod içeriyor
   - Geri yükleme butonu sadece SnackBar gösteriyor
   - `BackupService` sadece upload işlevleri var, download/restore yok

4. **State Management Sorunu**: AuthProvider ve BackupService arasında koordinasyon eksik
   - AuthProvider Google kullanıcısını yönetiyor ama Firebase Auth'u güncellenmiyor
   - BackupService Firebase Auth'a bağımlı ama Google Sign-In state'ini bilmiyor

## Correctness Properties

Property 1: Bug Condition - Oturum Kalıcılığı ve Geri Yükleme

_For any_ uygulama başlatma durumunda daha önce giriş yapmış kullanıcı için veya geri yükleme butonu tıklaması durumunda yedeklenmiş verisi olan kullanıcı için, düzeltilmiş sistem SHALL otomatik oturum açma veya veri geri yükleme işlemini başarıyla gerçekleştirmelidir.

**Validates: Requirements 2.1, 2.2, 2.3**

Property 2: Preservation - Mevcut İşlevsellik Korunması

_For any_ manuel çıkış yapma, ilk giriş deneyimi veya mevcut yedekleme işlemi için, düzeltilmiş sistem SHALL orijinal sistemle tamamen aynı davranışı üretmelidir, mevcut tüm işlevselliği koruyarak.

**Validates: Requirements 3.1, 3.2, 3.3, 3.4, 3.5**

## Fix Implementation

### Changes Required

Kök neden analizimizin doğru olduğunu varsayarak:

**File**: `lib/features/auth/google_auth_service.dart`

**Function**: `GoogleAuthService` class

**Specific Changes**:
1. **Firebase Auth Entegrasyonu**: Google Sign-In ile Firebase Auth arasında senkronizasyon ekle
   - `signIn()` metodunda Firebase Auth credential oluştur ve signInWithCredential() çağır
   - `signInSilently()` metodunda Firebase Auth durumunu kontrol et
   - `signOut()` metodunda hem Google hem Firebase'den çıkış yap

2. **Token Yönetimi İyileştirmesi**: Stored token'ları signInSilently() için kullan
   - SecureStorageService ile entegrasyon ekle
   - Refresh token mekanizması implement et

**File**: `lib/features/auth/providers/auth_provider.dart`

**Function**: `AuthNotifier._checkAuthStatus()`

**Specific Changes**:
3. **State Management İyileştirmesi**: Firebase Auth listener ekle
   - Firebase Auth state değişikliklerini dinle
   - Google Sign-In ve Firebase Auth state'ini senkronize et

**File**: `lib/features/sync/backup_service.dart`

**Function**: `BackupService` class

**Specific Changes**:
4. **Geri Yükleme İşlevleri**: Download ve restore metodları ekle
   - `downloadAllUserData()` metodu ekle
   - `restoreProjects()`, `restoreTasks()` metodları ekle
   - Progress callback desteği ekle

**File**: `lib/features/sync/screens/backup_screen.dart`

**Function**: `_BackupScreenState`

**Specific Changes**:
5. **Geri Yükleme UI**: Placeholder kodu gerçek implementasyon ile değiştir
   - `_startRestore()` metodu implement et
   - Progress gösterimi ekle
   - Error handling ekle

## Testing Strategy

### Validation Approach

Test stratejisi iki aşamalı yaklaşım izler: önce düzeltilmemiş kodda bug'ları gösteren counterexample'ları ortaya çıkar, sonra düzeltmenin doğru çalıştığını ve mevcut davranışı koruduğunu doğrular.

### Exploratory Bug Condition Checking

**Goal**: Düzeltme implement edilmeden ÖNCE bug'ı gösteren counterexample'ları ortaya çıkar. Kök neden analizini doğrula veya çürüt. Eğer çürütürsek, yeniden hipotez kurmamız gerekecek.

**Test Plan**: Her iki bug durumu için test senaryoları yaz ve düzeltilmemiş kodda çalıştırarak hataları gözlemle ve kök nedeni anla.

**Test Cases**:
1. **Oturum Kalıcılığı Testi**: Giriş yap, uygulamayı kapat, tekrar aç (düzeltilmemiş kodda başarısız olacak)
2. **signInSilently() Testi**: Stored token varken signInSilently() çağır (düzeltilmemiş kodda başarısız olacak)
3. **Geri Yükleme Testi**: Yedek varken geri yükleme butonuna bas (düzeltilmemiş kodda placeholder mesaj gösterecek)
4. **Firebase Auth Senkronizasyon Testi**: Google Sign-In sonrası Firebase Auth durumunu kontrol et (düzeltilmemiş kodda senkronize olmayacak)

**Expected Counterexamples**:
- signInSilently() null döndürür veya exception fırlatır
- Firebase Auth currentUser null kalır Google Sign-In'den sonra
- Geri yükleme butonu sadece "yakında gelecek" mesajı gösterir
- Olası nedenler: Firebase entegrasyonu eksik, token persistence sorunu, geri yükleme implementasyonu yok

### Fix Checking

**Goal**: Bug condition'ın geçerli olduğu tüm input'lar için düzeltilmiş fonksiyonun beklenen davranışı ürettiğini doğrula.

**Pseudocode:**
```
FOR ALL input WHERE isBugCondition(input) DO
  result := fixedSystem(input)
  ASSERT expectedBehavior(result)
END FOR
```

### Preservation Checking

**Goal**: Bug condition'ın geçerli OLMADIĞI tüm input'lar için düzeltilmiş fonksiyonun orijinal fonksiyonla aynı sonucu ürettiğini doğrula.

**Pseudocode:**
```
FOR ALL input WHERE NOT isBugCondition(input) DO
  ASSERT originalSystem(input) = fixedSystem(input)
END FOR
```

**Testing Approach**: Preservation checking için property-based testing önerilir çünkü:
- Input domain'i boyunca otomatik olarak birçok test case üretir
- Manuel unit test'lerin kaçırabileceği edge case'leri yakalar
- Buggy olmayan input'lar için davranışın değişmediğine dair güçlü garantiler sağlar

**Test Plan**: Önce düzeltilmemiş kodda manuel çıkış, ilk giriş ve yedekleme davranışlarını gözlemle, sonra bu davranışı yakalayan property-based test'ler yaz.

**Test Cases**:
1. **Manuel Çıkış Korunması**: Manuel çıkış yapmanın düzeltme sonrası çalışmaya devam ettiğini doğrula
2. **İlk Giriş Korunması**: Hiç giriş yapmamış kullanıcılar için giriş ekranının gösterilmeye devam ettiğini doğrula
3. **Yedekleme Korunması**: Mevcut yedekleme işlevinin düzeltme sonrası çalışmaya devam ettiğini doğrula
4. **Çevrimdışı Mod Korunması**: Çevrimdışı çalışmanın düzeltme sonrası etkilenmediğini doğrula

### Unit Tests

- Her iki bug durumu için spesifik test case'ler
- Firebase Auth entegrasyonu test'leri
- Token persistence test'leri
- Geri yükleme işlevi test'leri
- Edge case'ler (network yok, invalid token, vb.)

### Property-Based Tests

- Rastgele kullanıcı durumları üret ve oturum kalıcılığının doğru çalıştığını doğrula
- Rastgele yedek konfigürasyonları üret ve geri yüklemenin çalıştığını doğrula
- Manuel işlemlerin (çıkış, ilk giriş) birçok senaryoda çalışmaya devam ettiğini test et

### Integration Tests

- Tam uygulama akışı ile oturum kalıcılığı test'i
- Yedekleme ve geri yükleme tam döngü test'i
- Firebase Auth ve Google Sign-In senkronizasyon test'i
- Çevrimdışı/çevrimiçi geçiş test'leri