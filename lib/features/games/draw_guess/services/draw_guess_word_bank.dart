/// Türkçe kelime bankası (Çiz & Tahmin).
class DrawGuessWordBank {
  static const Map<String, String> categoryLabels = {
    'genel': 'Genel',
    'hayvan': 'Hayvanlar',
    'esyalar': 'Eşyalar',
    'yemek': 'Yemek',
    'spor': 'Spor',
  };

  static const Map<String, List<String>> byCategory = {
    'genel': [
      'elma',
      'araba',
      'güneş',
      'köpek',
      'kitap',
      'telefon',
      'ağaç',
      'ev',
      'balık',
      'uçak',
      'gitar',
      'pizza',
      'şapka',
      'anahtar',
      'bisiklet',
      'çiçek',
      'saat',
      'kalem',
      'deniz',
      'dağ',
      'kedi',
      'kuş',
      'tren',
      'köprü',
      'lamba',
      'sandalye',
      'masa',
      'gözlük',
      'ayakkabı',
      'balon',
      'şemsiye',
      'robot',
      'ejderha',
      'dondurma',
      'gökkuşağı',
      'yıldız',
      'ay',
      'bulut',
      'yağmur',
      'kar',
      'şimşek',
      'okul',
      'hastane',
      'park',
      'müze',
      'sinema',
      'kamera',
      'mikrofon',
      'kulaklık',
      'bilgisayar',
    ],
    'hayvan': [
      'aslan',
      'fil',
      'zürafa',
      'penguen',
      'tavşan',
      'kaplumbağa',
      'yılan',
      'kartal',
      'yunus',
      'ayı',
      'tilki',
      'kurt',
      'papağan',
      'ördek',
      'at',
      'inek',
      'keçi',
      'maymun',
      'panda',
      'koala',
    ],
    'esyalar': [
      'buzdolabı',
      'televizyon',
      'süpürge',
      'makas',
      'çanta',
      'yastık',
      'battaniye',
      'fırın',
      'ütü',
      'klavye',
      'mouse',
      'şişe',
      'bardak',
      'tabak',
      'kaşık',
      'çatal',
      'bıçak',
      'ayna',
      'perde',
      'halı',
    ],
    'yemek': [
      'kebap',
      'lahmacun',
      'börek',
      'baklava',
      'çorba',
      'salata',
      'hamburger',
      'patates kızartması',
      'makarna',
      'pilav',
      'omlet',
      'waffle',
      'çikolata',
      'karpuz',
      'üzüm',
    ],
    'spor': [
      'futbol',
      'basketbol',
      'tenis',
      'yüzme',
      'koşu',
      'bisiklet',
      'kayak',
      'voleybol',
      'boks',
      'golf',
      'okçuluk',
      'jimnastik',
      'halter',
      'kaykay',
      'sörf',
    ],
  };

  static String pick(String category, {Set<String> exclude = const {}}) {
    final list =
        List<String>.from(byCategory[category] ?? byCategory['genel']!);
    list.removeWhere(exclude.contains);
    if (list.isEmpty) {
      final fallback = List<String>.from(byCategory['genel']!)..shuffle();
      return fallback.first;
    }
    list.shuffle();
    return list.first;
  }

  static bool matchesGuess(String guess, String word) {
    final g = _normalize(guess);
    final w = _normalize(word);
    if (g.isEmpty || w.isEmpty) return false;
    return g == w;
  }

  static bool containsSecretWord(String text, String word) {
    final t = _normalize(text);
    final w = _normalize(word);
    if (w.isEmpty) return false;
    return t == w || t.contains(w);
  }

  static String _normalize(String s) {
    var out = s.trim().toLowerCase();
    const map = {
      'ı': 'i',
      'İ': 'i',
      'ğ': 'g',
      'ü': 'u',
      'ş': 's',
      'ö': 'o',
      'ç': 'c',
    };
    for (final e in map.entries) {
      out = out.replaceAll(e.key, e.value);
    }
    return out.replaceAll(RegExp(r'\s+'), ' ');
  }
}
