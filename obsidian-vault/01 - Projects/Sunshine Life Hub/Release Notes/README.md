# 📦 Release Notes

Yeni release notu eklemek için `📦 Release Note Template` kullan.

---

## Tüm Sürümler (Dataview)

```dataview
TABLE file.ctime AS "Tarih"
FROM "01 - Projects/Sunshine Life Hub/Release Notes"
WHERE file.name != "README"
SORT file.ctime DESC
```

