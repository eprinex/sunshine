# 🐛 Bugs & Issues

Yeni bug eklemek için `🐛 Bug Report Template` kullan.

---

## Açık Bug'lar (Dataview)

```dataview
TABLE durum, öncelik, feature AS "Feature"
FROM "01 - Projects/Sunshine Life Hub/Bugs & Issues"
WHERE durum != "Kapatıldı" AND file.name != "README"
SORT öncelik ASC
```

---

## Tüm Bug'lar

```dataview
TABLE durum, öncelik, feature AS "Feature"
FROM "01 - Projects/Sunshine Life Hub/Bugs & Issues"
WHERE file.name != "README"
SORT file.ctime DESC
```

