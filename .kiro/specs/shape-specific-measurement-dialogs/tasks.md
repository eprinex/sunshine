# Implementation Plan: Shape-Specific Measurement Dialogs

## Overview

Bu görev listesi, şekil-spesifik ölçüm diyalogları sisteminin adım adım uygulanmasını tanımlar. Factory pattern kullanarak her şekil tipi için özel diyaloglar oluşturulacak, InteractivePainter'da ölçüm gösterimi eklenecek ve tüm veriler kalıcı olarak saklanacaktır.

## Tasks

- [ ] 1. Factory Pattern ve Base Dialog Sınıfı Oluştur
  - [ ] 1.1 SettingsDialogFactory sınıfı oluştur
    - `lib/features/annotate/dialogs/settings_dialog_factory.dart` dosyası oluştur
    - Tüm AnnotationType'lar için switch case yap
    - Desteklenmeyen tipler için GenericSettingsDialog döndür
    - _Requirements: 10.1, 10.2, 10.3, 10.4, 10.5_
  
  - [ ]* 1.2 Factory pattern için unit test yaz
    - **Property 8: Factory Pattern Type Determination**
    - **Validates: Requirements 10.2, 10.3, 10.5**
    - Tüm AnnotationType'lar için doğru dialog döndürüldüğünü test et
    - Desteklenmeyen tip için fallback döndürüldüğünü test et
    - Minimum 100 iterasyon
  
  - [ ] 1.3 BaseShapeDialog sınıfı oluştur
    - `lib/features/annotate/dialogs/base_shape_dialog.dart` dosyası oluştur
    - ConsumerStatefulWidget olarak tanımla
    - Ortak özellikler: name, description, color, strokeWidth, labelPlacement, labelColor, labelFontSize, labelBoxOpacity, labelBoxColor, labelBoxPadding, labelSeparate, measurementPlacement
    - Abstract metodlar: buildMeasurementFields(), collectMeasurements()
    - _initializeCommonProperties() metodu ekle
    - _buildHeader(), _buildCommonSection(), _buildLabelCustomizationSection(), _buildActionButtons() metodları ekle
    - _saveAndClose() metodu ekle (AnnotateController'a updateAnnotation çağrısı yap)
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 1.6_

- [ ] 2. Şekil-Spesifik Diyaloglar Oluştur
  - [ ] 2.1 TriangleSettingsDialog oluştur
    - `lib/features/annotate/dialogs/triangle_settings_dialog.dart` dosyası oluştur
    - BaseShapeDialog'u extend et
    - side1Measurement, side2Measurement, side3Measurement input alanları (birim seçimi ile)
    - angle1Measurement, angle2Measurement, angle3Measurement input alanları (derece cinsinden)
    - triangleSubtype selector (equilateral, right, isosceles, obtuse, acute, scalene)
    - buildMeasurementFields() ve collectMeasurements() metodlarını implement et
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5_
  
  - [ ]* 2.2 TriangleSettingsDialog için unit test yaz
    - Dialog başlatıldığında annotation verilerinin doğru yüklendiğini test et
    - Ölçüm alanlarının doğru şekilde toplanıp döndürüldüğünü test et
    - Birim seçiminin çalıştığını test et
  
  - [ ] 2.3 RectangleSettingsDialog oluştur
    - `lib/features/annotate/dialogs/rectangle_settings_dialog.dart` dosyası oluştur
    - BaseShapeDialog'u extend et
    - side1Measurement (genişlik) ve side2Measurement (yükseklik) input alanları
    - quadrilateralSubtype selector (square, rectangle, parallelogram, trapezoid, rhombus, kite)
    - Subtype'a göre dinamik alan ayarlaması (square = 1 alan, rectangle = 2 alan)
    - buildMeasurementFields() ve collectMeasurements() metodlarını implement et
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6_
  
  - [ ]* 2.4 RectangleSettingsDialog için unit test yaz
    - Square subtype seçildiğinde tek alan gösterildiğini test et
    - Rectangle subtype seçildiğinde iki alan gösterildiğini test et
    - Ölçüm alanlarının doğru toplanıp döndürüldüğünü test et
  
  - [ ] 2.5 CircleSettingsDialog oluştur
    - `lib/features/annotate/dialogs/circle_settings_dialog.dart` dosyası oluştur
    - BaseShapeDialog'u extend et
    - radiusMeasurement ve diameterMeasurement input alanları
    - showRadius, showCircumference, showArea checkbox'ları
    - Radius girildiğinde diameter otomatik hesapla (diameter = 2 × radius)
    - Diameter girildiğinde radius otomatik hesapla (radius = diameter ÷ 2)
    - buildMeasurementFields() ve collectMeasurements() metodlarını implement et
    - _Requirements: 4.1, 4.2, 4.3, 4.7, 4.8_
  
  - [ ]* 2.6 CircleSettingsDialog için unit test yaz
    - **Property 6: Circle Measurement Auto-Calculation**
    - **Validates: Requirements 4.7, 4.8**
    - Radius girildiğinde diameter otomatik hesaplandığını test et
    - Diameter girildiğinde radius otomatik hesaplandığını test et
    - Round-trip: radius → diameter → radius test et
    - Minimum 100 iterasyon
  
  - [ ] 2.7 LineSettingsDialog oluştur
    - `lib/features/annotate/dialogs/line_settings_dialog.dart` dosyası oluştur
    - BaseShapeDialog'u extend et
    - Uzunluk ölçümü input alanı (birim seçimi ile)
    - buildMeasurementFields() ve collectMeasurements() metodlarını implement et
    - _Requirements: 5.1, 5.2, 5.6_
  
  - [ ] 2.8 ArrowSettingsDialog oluştur
    - `lib/features/annotate/dialogs/arrow_settings_dialog.dart` dosyası oluştur
    - BaseShapeDialog'u extend et
    - Uzunluk ölçümü input alanı (birim seçimi ile)
    - arrowStartStyle selector (arrow, line, circle, filledCircle, none)
    - arrowEndStyle selector (arrow, line, circle, filledCircle, none)
    - buildMeasurementFields() ve collectMeasurements() metodlarını implement et
    - _Requirements: 5.3, 5.4, 5.5, 5.6_
  
  - [ ]* 2.9 ArrowSettingsDialog için unit test yaz
    - Arrow endpoint style'ları doğru şekilde toplanıp döndürüldüğünü test et
    - Uzunluk ölçümü doğru toplanıp döndürüldüğünü test et
  
  - [ ] 2.10 PointSettingsDialog oluştur
    - `lib/features/annotate/dialogs/point_settings_dialog.dart` dosyası oluştur
    - BaseShapeDialog'u extend et
    - Ad/etiket input alanı
    - Renk ve boyut özelleştirme seçenekleri
    - buildMeasurementFields() ve collectMeasurements() metodlarını implement et
    - _Requirements: 6.1, 6.2, 6.3, 6.4_
  
  - [ ] 2.11 AngleSettingsDialog oluştur
    - `lib/features/annotate/dialogs/angle_settings_dialog.dart` dosyası oluştur
    - BaseShapeDialog'u extend et
    - Açı ölçümü input alanı (derece cinsinden)
    - Yay göster checkbox'ı
    - buildMeasurementFields() ve collectMeasurements() metodlarını implement et
    - _Requirements: 7.1, 7.2, 7.3, 7.4_
  
  - [ ] 2.12 PolygonSettingsDialog oluştur
    - `lib/features/annotate/dialogs/polygon_settings_dialog.dart` dosyası oluştur
    - BaseShapeDialog'u extend et
    - polygonSubtype selector (pentagon, hexagon, heptagon, octagon, nonagon, decagon)
    - Dinamik kenar ölçümü alanları (N alan, köşe sayısına göre)
    - Subtype değiştiğinde alan sayısını dinamik olarak ayarla
    - buildMeasurementFields() ve collectMeasurements() metodlarını implement et
    - _Requirements: 8.1, 8.2, 8.3, 8.4, 8.5_
  
  - [ ]* 2.13 PolygonSettingsDialog için unit test yaz
    - **Property 7: Dynamic UI Field Adjustment**
    - **Validates: Requirements 8.2, 8.4**
    - Pentagon seçildiğinde 5 alan gösterildiğini test et
    - Hexagon seçildiğinde 6 alan gösterildiğini test et
    - Subtype değiştiğinde alan sayısının güncellendiğini test et
    - Minimum 100 iterasyon
  
  - [ ] 2.14 FreehandSettingsDialog oluştur
    - `lib/features/annotate/dialogs/freehand_settings_dialog.dart` dosyası oluştur
    - BaseShapeDialog'u extend et
    - Ad input alanı
    - Açıklama input alanı
    - Renk ve çizgi kalınlığı özelleştirme seçenekleri
    - buildMeasurementFields() ve collectMeasurements() metodlarını implement et
    - _Requirements: 9.1, 9.2, 9.3, 9.4_
  
  - [ ] 2.15 GenericSettingsDialog oluştur
    - `lib/features/annotate/dialogs/generic_settings_dialog.dart` dosyası oluştur
    - BaseShapeDialog'u extend et
    - Desteklenmeyen tipler için fallback diyalog
    - Temel özelleştirme seçenekleri (ad, açıklama, renk, çizgi kalınlığı)
    - buildMeasurementFields() ve collectMeasurements() metodlarını implement et
    - _Requirements: 10.5_

- [ ] 3. Checkpoint - Tüm diyaloglar oluşturuldu
  - Tüm diyalog dosyaları oluşturulduğunu ve hatasız derlendiğini doğrula
  - Factory pattern tüm tipler için doğru diyalog döndürüyor mu kontrol et
  - Kullanıcıya sorular varsa sor

- [ ] 4. InteractivePainter'da Ölçüm Gösterimi Ekle
  - [ ] 4.1 Label rendering metodları ekle
    - `_drawMeasurementLabels()` metodu ekle
    - `_drawNameLabel()` metodu ekle
    - `_calculateLabelPosition()` metodu ekle (LabelPlacement'a göre konum hesapla)
    - `_getZoomAdjustedFontSize()` metodu ekle (zoom seviyesine göre yazı boyutunu ölçekle)
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 1.6_
  
  - [ ]* 4.2 Label rendering için property test yaz
    - **Property 1: Label Rendering at Configured Positions**
    - **Validates: Requirements 1.1, 1.2, 1.3, 1.4, 1.5**
    - Rastgele ad/etiket ve label placement kombinasyonları oluştur
    - Render edilen çıktının doğru konumda ad/etiket içerdiğini doğrula
    - labelSeparate true/false ile test et
    - Minimum 100 iterasyon
  
  - [ ]* 4.3 Label customization için property test yaz
    - **Property 2: Label Customization Application**
    - **Validates: Requirement 1.6**
    - Rastgele label customization özellikleri oluştur
    - Tüm özelleştirme özelliklerinin uygulandığını doğrula
    - Minimum 100 iterasyon
  
  - [ ] 4.4 Triangle ölçüm gösterimini güncelle
    - _drawTriangle() metodunda _drawMeasurementLabels() çağrısı ekle
    - Kenar ölçümlerini kenar orta noktalarında göster
    - Açı ölçümlerini köşelerde göster
    - _Requirements: 2.6, 2.7_
  
  - [ ] 4.5 Rectangle ölçüm gösterimini güncelle
    - _drawRectangle() metodunda _drawMeasurementLabels() çağrısı ekle
    - Genişlik ölçümünü alt ortada göster
    - Yükseklik ölçümünü sağ ortada göster
    - _Requirements: 3.7, 3.8_
  
  - [ ] 4.6 Circle ölçüm gösterimini güncelle
    - _drawCircle() metodunda _drawMeasurementLabels() çağrısı ekle
    - showRadius true ise yarıçap çizgisi ve değerini göster
    - showCircumference true ise çevre değerini göster (2πr)
    - showArea true ise alan değerini göster (πr²)
    - _Requirements: 4.4, 4.5, 4.6_
  
  - [ ]* 4.7 Measurement display için property test yaz
    - **Property 4: Measurement Display on Canvas**
    - **Validates: Requirements 2.6, 2.7, 3.7, 3.8, 5.7, 6.5, 7.5, 8.6, 9.5**
    - Her şekil tipi için rastgele ölçümler oluştur
    - Her ölçümün doğru konumda gösterildiğini doğrula
    - Çeşitli zoom seviyeleri ile test et
    - Minimum 100 iterasyon
  
  - [ ]* 4.8 Conditional rendering için property test yaz
    - **Property 5: Conditional Rendering Based on Display Flags**
    - **Validates: Requirements 4.4, 4.5, 4.6, 7.6**
    - Display flag'ları true/false kombinasyonları oluştur
    - Elemanlar sadece flag true olduğunda render edildiğini doğrula
    - Tüm flag kombinasyonlarını test et
    - Minimum 100 iterasyon
  
  - [ ] 4.9 Zoom-aware font scaling ekle
    - _getZoomAdjustedFontSize() metodunu implement et
    - Zoom < 0.7 ise maksimum yazı boyutu kullan
    - Zoom > 1.5 ise minimum yazı boyutu kullan
    - Yazı boyutunu zoom seviyesine ters orantılı olarak ölçekle
    - _Requirements: 12.1, 12.2, 12.3, 12.4, 12.5, 12.6_
  
  - [ ]* 4.10 Zoom scaling için property test yaz
    - **Property 9: Zoom-Aware Font Scaling**
    - **Validates: Requirements 12.1, 12.2, 12.3, 12.4, 12.5, 12.6**
    - Rastgele zoom seviyeleri ve yazı boyutları oluştur
    - Yazı boyutunun zoom'a ters orantılı olarak ölçeklendiğini doğrula
    - Zoom < 0.7 ve zoom > 1.5 sınırlamalarını doğrula
    - Minimum 100 iterasyon
  
  - [ ] 4.11 Arrow endpoint rendering ekle
    - _drawArrow() metodu oluştur (varsa güncelle)
    - arrowStartStyle ve arrowEndStyle'a göre uçları render et
    - Arrow, line, circle, filledCircle, none stillerini support et
    - _Requirements: 5.8, 13_

- [ ] 5. Checkpoint - InteractivePainter ölçüm gösterimi tamamlandı
  - Tüm ölçüm gösterim metodları oluşturuldu ve hatasız derlendiğini doğrula
  - Canvas'ta ölçümler doğru konumlarda gösterildiğini test et
  - Zoom scaling doğru çalışıyor mu kontrol et
  - Kullanıcıya sorular varsa sor

- [ ] 6. Ölçüm Kalıcılığı ve Yükleme Testi
  - [ ] 6.1 Ölçüm kalıcılığı için integration test yaz
    - **Property 3: Measurement Persistence**
    - **Validates: Requirements 2.5, 3.6, 4.7, 4.8, 5.6, 6.4, 7.4, 8.5, 9.4, 11.1, 11.2, 11.3, 11.4, 11.5, 11.6**
    - Her şekil tipi için rastgele ölçümler oluştur
    - Annotation'ı kaydet ve projeyi yükle
    - Ölçümlerin tam olarak korunduğunu doğrula
    - Null ve sıfır değerleri ile test et
    - Minimum 100 iterasyon
  
  - [ ] 6.2 Null vs Zero ayrımı testi yaz
    - **Property 12: Null vs Zero Distinction**
    - **Validates: Requirement 11.6, 14.5**
    - Null ve sıfır ölçümler oluştur
    - Serialization ve deserialization yap
    - Null değerlerin korunduğunu doğrula (sıfıra dönüştürülmediğini)
    - Minimum 100 iterasyon
  
  - [ ] 6.3 Annotation model serialization/deserialization test et
    - Tüm ölçüm alanlarının JSON'a dönüştürüldüğünü test et
    - JSON'dan geri yüklendiğinde tüm alanların korunduğunu test et
    - Null değerlerin doğru şekilde işlendiğini test et

- [ ] 7. Birim Dönüşümü ve Doğrulama Testi
  - [ ] 7.1 Unit display ve persistence için property test yaz
    - **Property 10: Unit Display and Persistence**
    - **Validates: Requirements 13.1, 13.2, 13.3, 13.4, 13.5, 13.6**
    - Rastgele ölçümler ve tüm desteklenen birimler oluştur
    - Diyalogda birim etiketi gösterildiğini doğrula
    - Canvas'ta birim etiketi eklenerek render edildiğini doğrula
    - Birim annotation ile kalıcı olarak saklandığını doğrula
    - Minimum 100 iterasyon
  
  - [ ] 7.2 Input validation için property test yaz
    - **Property 11: Input Validation**
    - **Validates: Requirements 14.1, 14.2, 14.3, 14.5**
    - Rastgele geçersiz girdiler oluştur (non-numeric, negative, invalid combinations)
    - Uygun hata/uyarı göstergelerinin görüntülendiğini doğrula
    - Doğrulama uyarıların kaydetmeyi engellememesini doğrula
    - Minimum 100 iterasyon
  
  - [ ] 7.3 Turkish locale number formatting testi yaz
    - **Property 14: Turkish Locale Number Formatting**
    - **Validates: Requirement 15.3**
    - Rastgele ölçüm değerleri oluştur
    - Diyalogda ve canvas'ta Türkçe locale kurallarına göre formatlandığını doğrula
    - Ondalık ayırıcı olarak virgül kullanıldığını doğrula
    - Minimum 100 iterasyon

- [ ] 8. Entegrasyon Testleri Yaz
  - [ ] 8.1 End-to-end dialog flow testi
    - Annotation oluştur → Ayarları aç → Ölçüm gir → Kaydet → Canvas'ta doğrula
    - Her şekil tipi için test et
    - Çeşitli ölçüm değerleri ve özelleştirmeler ile test et
  
  - [ ] 8.2 Project persistence testi
    - Birden fazla annotation ile proje oluştur
    - Projeyi kaydet
    - Projeyi kapat ve yeniden aç
    - Tüm ölçüm ve özelleştirmelerin korunduğunu doğrula
  
  - [ ] 8.3 Zoom ve pan testi
    - Ölçümler ile annotation oluştur
    - Zoom in/out yap
    - Ölçümlerin okunabilir kaldığını doğrula
    - Label konumlarının doğru şekilde ayarlandığını doğrula

- [ ] 9. Checkpoint - Tüm testler yazıldı ve geçti
  - Tüm unit testler geçtiğini doğrula
  - Tüm property-based testler geçtiğini doğrula
  - Tüm integration testler geçtiğini doğrula
  - Kullanıcıya sorular varsa sor

- [ ] 10. annotation_settings_dialog.dart'ı Factory Kullanacak Şekilde Güncelle
  - [ ] 10.1 AnnotationSettingsDialog'u deprecated olarak işaretle
    - Dosyanın başına deprecation comment ekle
    - Yeni kodun SettingsDialogFactory kullanması gerektiğini belirt
  
  - [ ] 10.2 Dialog açıldığı yerleri güncelle
    - Tüm yerlerde SettingsDialogFactory.createDialog(annotation) kullan
    - Eski AnnotationSettingsDialog(annotation: annotation) çağrılarını bul ve değiştir
    - _Requirements: 10.1, 10.2, 10.3_
  
  - [ ] 10.3 Backward compatibility testi
    - Eski annotation'lar yeni diyaloglar ile açılabildiğini test et
    - Tüm özelleştirmeler korunduğunu test et

- [ ] 11. Final Checkpoint - Tüm görevler tamamlandı
  - Tüm dosyalar oluşturuldu ve hatasız derlendiğini doğrula
  - Tüm testler geçtiğini doğrula
  - Factory pattern tüm tipler için çalışıyor mu doğrula
  - Canvas'ta ölçümler doğru gösterildiğini doğrula
  - Ölçümler kalıcı olarak saklanıyor mu doğrula
  - Kullanıcıya sorular varsa sor

## Notes

- Görevler işaretli `*` ile optional ve atlanabilir (daha hızlı MVP için)
- Her görev spesifik requirements'a referans veriyor (izlenebilirlik için)
- Checkpointler artımlı doğrulama sağlıyor
- Property testler evrensel doğruluk özelliklerini doğruluyor
- Unit testler spesifik örnekleri ve edge case'leri doğruluyor
- Tüm Türkçe UI metinleri kullanılıyor
- Mevcut çizim ve zoom mantığı korunuyor
