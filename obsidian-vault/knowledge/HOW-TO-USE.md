# 🚀 LLM Wiki — Nasıl Kullanılır

---

## Kaynak Ekle → Otomatik Wiki

### Makale eklemek için:
1. Obsidian Web Clipper ile `knowledge/raw/articles/` klasörüne kaydet
2. **Otomatik** — Kiro hook tetiklenir, wiki güncellenir

### YouTube transcript eklemek için:
1. `knowledge/raw/transcripts/` klasörüne `.md` dosyası olarak kaydet
2. **Otomatik** — Kiro hook tetiklenir, wiki güncellenir

### Hızlı not eklemek için:
1. `knowledge/raw/notes/` klasörüne yeni `.md` dosyası oluştur
2. **Otomatik** — Kiro hook tetiklenir, wiki güncellenir

---

## Raw Dosya Şablonu

Yeni bir kaynak eklerken bu formatı kullan:

```markdown
---
title: Başlık
source: https://...
date: 2026-04-17
tags: [flutter, firebase]
compiled: false
---

# İçerik buraya
```

---

## Manuel Komutlar

Kiro'ya şunları söyleyebilirsin:

| Komut | Ne Yapar |
|---|---|
| `wiki'yi ingest et` | raw/ klasöründeki tüm derlenmemiş dosyaları işle |
| `wiki'yi lint et` | Kırık linkler, orphan sayfalar, eksik frontmatter bul |
| `[konu] hakkında wiki'ye sor` | Wiki'den sentezlenmiş cevap al |

---

## Obsidian Web Clipper Ayarı

1. [Web Clipper](https://obsidian.md/clipper) Chrome/Firefox eklentisini yükle
2. Ayarlar → Vault: `obsidian-vault`
3. Hedef klasör: `knowledge/raw/articles`
4. Herhangi bir web sayfasında eklenti ikonuna tıkla → Kaydet

---

## Wiki Nasıl Büyür?

```
Sen 1 makale eklersin (2 dk)
        ↓
AI okur, kavramları çıkarır
        ↓
3-5 yeni wiki sayfası oluşur
        ↓
Mevcut sayfalarla çapraz bağlantı kurulur
        ↓
Bir sonraki makale daha değerli hale gelir
```

Her kaynak önceki kaynakları daha değerli kılar — **bileşik faiz gibi**.
