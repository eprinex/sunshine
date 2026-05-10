# 🖊️ Annotate System

#feature #annotate #core

---

## Özet
Kullanıcıların fotoğraflar üzerine ölçüm, şekil ve metin ekleyebildiği ana modül.

---

## 📁 İlgili Dosyalar

| Dosya | Açıklama |
|---|---|
| `lib/features/annotate/annotate_screen.dart` | Ana ekran |
| `lib/features/annotate/annotate_controller.dart` | State yönetimi |
| `lib/features/annotate/annotate_painter.dart` | Canvas çizim |
| `lib/features/annotate/annotation_model.dart` | Veri modeli |
| `lib/features/annotate/project_service.dart` | Proje kayıt/yükleme |
| `lib/features/annotate/pdf_export_service.dart` | PDF dışa aktarma |

---

## ✅ Desteklenen Annotation Tipleri

- [ ] Line (Çizgi)
- [ ] Arrow (Ok)
- [ ] Dimension (Ölçü)
- [ ] Circle (Daire)
- [ ] Rectangle (Dikdörtgen)
- [ ] Angle (Açı)
- [ ] Note (Not)
- [ ] Polygon (Çokgen)
- [ ] Freehand (Serbest çizim)
- [ ] Text (Metin)

---

## 🔧 Kalibrasyon Sistemi

Gerçek dünya ölçümlerine dönüştürme için referans nesne kullanılır.

**Desteklenen birimler:** mm · cm · m · inch

**İlgili:** [[Measurement & Calibration]]

---

## 🔗 Bağlantılar

- [[Sync & Backup]] — Projeler Firebase'e yedekleniyor
- [[Tech Stack]] — Canvas API kullanımı
- [[Bugs & Issues]] — Annotation bug'ları

---

## 📝 Notlar

