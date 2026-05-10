# Ölçüm Birimi Ayarları Düzeltmesi

## Sorun
Kullanıcı ayarlardan ölçüm birimini (mm, cm, m, in, ft) değiştirdiğinde, ayarlar kaydediliyor ancak ölçüm araçlarında görünmüyordu. Ölçümler her zaman varsayılan birim olan 'cm' ile gösteriliyordu.

## Kök Neden
1. **`annotate_controller.dart`**: Controller başlatıldığında SharedPreferences'tan birim ayarını okumuyordu
2. **`AnnotateState`**: Varsayılan olarak `unit = UnitType.cm` ile başlatılıyordu
3. **Ayar değişikliği**: Settings ekranında birim değiştirildiğinde, annotate controller'a bildirilmiyordu

## Yapılan Değişiklikler

### 1. `lib/features/annotate/annotate_controller.dart`
- **SharedPreferences import eklendi**
- **`_loadUnitPreference()` metodu eklendi**: SharedPreferences'tan 'pref_unit' anahtarıyla kaydedilmiş birimi okur
- **`build()` metodunda çağrıldı**: Controller başlatıldığında otomatik olarak birim ayarını yükler
- **`reloadUnitPreference()` public metodu eklendi**: Settings ekranından dönüldüğünde birimi yeniden yüklemek için

```dart
Future<void> _loadUnitPreference() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final unitString = prefs.getString('pref_unit') ?? 'cm';
    final unit = UnitTypeX.fromLabel(unitString);
    state = state.copyWith(unit: unit);
  } catch (e) {
    debugPrint('Error loading unit preference: $e');
  }
}
```

### 2. `lib/features/annotate/annotate_screen.dart`
- **`initState()` metodunda**: Controller'ın `reloadUnitPreference()` metodu çağrılıyor
- Ekran her açıldığında güncel birim ayarı yükleniyor

```dart
WidgetsBinding.instance.addPostFrameCallback((_) {
  ref.read(annotateControllerProvider.notifier).setProject(widget.projectItem);
  ref.read(annotateControllerProvider.notifier).reloadUnitPreference();
  _updateImageBounds();
});
```

### 3. `lib/core/units/units.dart`
- **`UnitType.ft` (feet) eklendi**: Settings ekranında 'ft' seçeneği vardı ama enum'da yoktu
- **`fromLabel()` metodu güncellendi**: 'in' ve 'inch' için aynı değeri döndürüyor, 'ft' desteği eklendi

```dart
enum UnitType { mm, cm, m, inch, ft }
```

### 4. `lib/features/settings/settings_screen.dart`
- **Zaten doğru çalışıyordu**: `_savePrefs()` metodu 'pref_unit' anahtarıyla SharedPreferences'a kaydediyor
- **SnackBar geri bildirimi eklenmişti**: Kullanıcı ayarları kaydettiğinde yeşil onay mesajı gösteriliyor

## Test Senaryosu

1. ✅ Uygulamayı aç
2. ✅ Ayarlar → Uygulama → Ölçüm Ayarları → Varsayılan Birim
3. ✅ Birimi 'mm' olarak değiştir ve kaydet
4. ✅ Yeşil "Ayarlar kaydedildi" mesajı görünür
5. ✅ Ölçüm araçlarına git ve yeni bir ölçüm yap
6. ✅ Ölçüm değeri 'mm' birimi ile gösterilir
7. ✅ Uygulamayı kapat ve tekrar aç
8. ✅ Ölçüm araçlarında hala 'mm' birimi kullanılır

## Teknik Detaylar

### Veri Akışı
```
Settings Screen
    ↓ (Kaydet butonu)
SharedPreferences.setString('pref_unit', 'mm')
    ↓
Annotate Screen açılır
    ↓ (initState)
AnnotateController.reloadUnitPreference()
    ↓
SharedPreferences.getString('pref_unit')
    ↓
UnitTypeX.fromLabel('mm')
    ↓
state.copyWith(unit: UnitType.mm)
    ↓
InteractivePainter ölçümleri 'mm' ile gösterir
```

### Desteklenen Birimler
- **mm**: Milimetre
- **cm**: Santimetre (varsayılan)
- **m**: Metre
- **in/inch**: İnç
- **ft**: Feet (yeni eklendi)

## Notlar
- Birim ayarı her proje için ayrı ayrı da saklanabilir (ProjectModel'de `unit` alanı var)
- Eğer bir projede özel birim ayarlanmışsa, o proje için o birim kullanılır
- Ayarlardaki birim, yeni projeler için varsayılan birimdir
