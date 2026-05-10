# 📅 Daily Notes

Günlük geliştirme logları. Her gün için `📅 Daily Note Template` kullan.

Obsidian'da **Calendar** plugin'i ile otomatik oluşturabilirsin.

---

## Son Notlar (Dataview)

```dataview
TABLE file.ctime AS "Tarih"
FROM "06 - Daily Notes"
WHERE file.name != "README"
SORT file.ctime DESC
LIMIT 10
```

