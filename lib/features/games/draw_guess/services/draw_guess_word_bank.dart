/// Türkçe kelime bankası (Çiz & Tahmin).
class DrawGuessWordBank {
  static const Map<String, String> categoryLabels = {
    'genel': 'Genel',
    'hayvan': 'Hayvanlar',
    'esyalar': 'Eşyalar',
    'yemek': 'Yemek',
    'spor': 'Spor',
    'doga': 'Doğa',
    'meslek': 'Meslek',
    'ulke': 'Yerler',
  };

  static const Map<String, List<String>> byCategory = {
    'genel': [
      'elma', 'armut', 'muz', 'portakal', 'çilek', 'kiraz', 'üzüm', 'karpuz',
      'araba', 'otobüs', 'kamyon', 'tren', 'uçak', 'gemi', 'bisiklet', 'motorsiklet',
      'güneş', 'ay', 'yıldız', 'bulut', 'yağmur', 'kar', 'şimşek', 'gökkuşağı',
      'köpek', 'kedi', 'kuş', 'balık', 'kelebek', 'arı', 'karınca', 'kaplumbağa',
      'kitap', 'defter', 'kalem', 'silgi', 'cetvel', 'makas', 'yapıştırıcı', 'çanta',
      'telefon', 'bilgisayar', 'tablet', 'kamera', 'kulaklık', 'mikrofon', 'saat', 'televizyon',
      'ağaç', 'çiçek', 'yaprak', 'mantar', 'kaktüs', 'lale', 'papatya', 'gül',
      'ev', 'çatı', 'pencere', 'kapı', 'balkon', 'merdiven', 'çit', 'posta kutusu',
      'şapka', 'gözlük', 'ayakkabı', 'çorap', 'eldiven', 'atkı', 'kemer', 'çizme',
      'anahtar', 'kilit', 'çanta', 'cüzdan', 'şemsiye', 'balon', 'hediye', 'mum',
      'sandalye', 'masa', 'lamba', 'yatak', 'yastık', 'ayna', 'saat', 'tablo',
      'deniz', 'dağ', 'nehir', 'göl', 'ada', 'şelale', 'mağara', 'köprü',
      'okul', 'hastane', 'park', 'müze', 'sinema', 'kütüphane', 'market', 'fırın',
      'robot', 'ejderha', 'uzaylı', 'hayalet', 'palyaço', 'korsan', 'şövalye', 'prenses',
      'dondurma', 'pasta', 'doğum günü', 'bayrak', 'uçurtma', 'top', 'lego', 'bebek',
      'diş', 'kalp', 'el', 'ayak', 'göz', 'kulak', 'burun', 'saç',
      'itfaiye', 'ambulans', 'polis', 'taksi', 'traktör', 'helikopter', 'roket', 'denizaltı',
    ],
    'hayvan': [
      'aslan', 'kaplan', 'fil', 'zürafa', 'penguen', 'tavşan', 'kaplumbağa', 'yılan',
      'kartal', 'yunus', 'ayı', 'tilki', 'kurt', 'papağan', 'ördek', 'at',
      'inek', 'keçi', 'koyun', 'maymun', 'panda', 'koala', 'kanguru', 'zebra',
      'gergedan', 'hipopotam', 'timsah', 'kurbağa', 'baykuş', 'martı', 'leylek', 'flamingo',
      'deve', 'lama', 'sincap', 'kirpi', 'fare', 'hamster', 'papağan', 'muhabbet kuşu',
      'köpekbalığı', 'ahtapot', 'yengeç', 'denizatı', 'balina', 'fok', 'penguen', 'mors',
      'arı', 'karınca', 'örümcek', 'kelebek', 'uğur böceği', 'çekirge', 'tırtıl', 'salyangoz',
      'tavuk', 'horoz', 'hindi', 'kaz', 'eşek', 'domuz', 'geyik', 'ceylan',
    ],
    'esyalar': [
      'buzdolabı', 'çamaşır makinesi', 'bulaşık makinesi', 'fırın', 'mikrodalga', 'kettle', 'tost makinesi', 'blender',
      'televizyon', 'kumanda', 'hoparlör', 'klavye', 'mouse', 'yazıcı', 'şarj aleti', 'priz',
      'süpürge', 'faraş', 'kova', 'paspas', 'ütü', 'çamaşır ipi', 'mandal', 'deterjan',
      'makas', 'çekiç', 'tornavida', 'testere', 'pense', 'metre', 'merdiven', 'matkap',
      'çanta', 'sırt çantası', 'valiz', 'yastık', 'battaniye', 'nevresim', 'havlu', 'terlik',
      'şişe', 'bardak', 'fincan', 'tabak', 'kase', 'kaşık', 'çatal', 'bıçak',
      'ayna', 'tarak', 'diş fırçası', 'sabun', 'şampuan', 'peçete', 'tuvalet kağıdı', 'çöp kutusu',
      'perde', 'halı', 'kilim', 'vazo', 'saat', 'çerçeve', 'mum', 'abajur',
      'şemsiye', 'yağmurluk', 'gözlük', 'şapka', 'el feneri', 'pil', 'kilit', 'anahtar',
    ],
    'yemek': [
      'kebap', 'lahmacun', 'pide', 'börek', 'simit', 'poğaça', 'açma', 'gözleme',
      'baklava', 'künefe', 'sütlaç', 'kazandibi', 'lokum', 'helva', 'revani', 'kadayıf',
      'çorba', 'mercimek', 'yayla', 'ezogelin', 'tarhana', 'işkembe', 'salata', 'cacık',
      'hamburger', 'pizza', 'patates kızartması', 'nugget', 'sosis', 'sandviç', 'tost', 'dürüm',
      'makarna', 'pilav', 'mantı', 'erişte', 'lazanya', 'spagetti', 'noodle', 'risotto',
      'omlet', 'menemen', 'sucuklu yumurta', 'waffle', 'pankek', 'kruvasan', 'reçel', 'bal',
      'çikolata', 'dondurma', 'pasta', 'kurabiye', 'kek', 'muffin', 'donut', 'şeker',
      'karpuz', 'kavun', 'üzüm', 'elma', 'armut', 'şeftali', 'kayısı', 'incir',
      'domates', 'salatalık', 'biber', 'patlıcan', 'kabak', 'havuç', 'patates', 'soğan',
      'peynir', 'zeytin', 'ekmek', 'tereyağı', 'yoğurt', 'ayran', 'limonata', 'çay',
    ],
    'spor': [
      'futbol', 'basketbol', 'voleybol', 'hentbol', 'tenis', 'masa tenisi', 'badminton', 'squash',
      'yüzme', 'dalış', 'su topu', 'senkronize yüzme', 'kürek', 'kano', 'yelken', 'sörf',
      'koşu', 'maraton', 'sprint', 'engel', 'yürüyüş', 'tırmanış', 'bisiklet', 'dağ bisikleti',
      'kayak', 'snowboard', 'buz pateni', 'kızak', 'hokey', 'curling', 'biathlon', 'kayakla atlama',
      'boks', 'güreş', 'judo', 'karate', 'tekvando', 'eskrim', 'okçuluk', 'atış',
      'golf', 'beyzbol', 'kriket', 'rugby', 'amerikan futbolu', 'bowling', 'bilardo', 'dart',
      'jimnastik', 'halter', 'gülle', 'disk', 'cirit', 'sırıkla atlama', 'uzun atlama', 'üç adım',
      'kaykay', 'paten', 'bmx', 'scooter', 'yoga', 'pilates', 'ip atlama', 'şınav',
      'futbol topu', 'basketbol potası', 'tenis raketi', 'kale', 'file', 'düdük',
      'madalya', 'kupa', 'forma', 'krampon', 'eldiven', 'kask',
    ],
    'doga': [
      'güneş', 'ay', 'yıldız', 'bulut', 'yağmur', 'kar tanesi', 'şimşek', 'gökkuşağı',
      'ağaç', 'çam', 'palmiye', 'yaprak', 'çiçek', 'gül', 'lale', 'papatya',
      'kaktüs', 'mantar', 'çam kozalağı', 'meşe palamudu', 'dal', 'kök',
      'dağ', 'tepe', 'vadi', 'mağara', 'şelale', 'nehir', 'göl', 'deniz',
      'ada', 'falez', 'kumsal', 'dalga', 'kaya', 'volkan', 'lav', 'buzdağı',
      'güneş doğuşu', 'ay tutulması', 'yıldırım', 'sis', 'rüzgar', 'hortum', 'dolu', 'gök gürültüsü',
      'kardan adam', 'iglo', 'çadır', 'kamp ateşi', 'pusula', 'dürbün', 'harita', 'iz',
      'arı kovanı', 'örümcek ağı', 'kuş yuvası', 'yosun', 'mercan', 'deniz kabuğu', 'yosunlu taş', 'çamur',
    ],
    'meslek': [
      'doktor', 'hemşire', 'dişçi', 'eczacı', 'veteriner', 'aşçı', 'garson', 'fırıncı',
      'öğretmen', 'öğrenci', 'ressam', 'müzisyen', 'şarkıcı', 'dansçı', 'oyuncu', 'sihirbaz',
      'itfaiyeci', 'polis', 'asker', 'pilot', 'kaptan', 'şoför', 'makinist', 'hostes',
      'çiftçi', 'balıkçı', 'marangoz', 'tesisatçı', 'elektrikçi', 'boyacı', 'berber', 'terzi',
      'mimar', 'mühendis', 'bilim insanı', 'astronot', 'dalgıç', 'fotoğrafçı', 'kameraman', 'muhabir',
      'hakem', 'antrenör', 'bahçıvan', 'kütüphaneci', 'postacı', 'kurye', 'tamirci', 'saatçi',
      'palyaço', 'korsan', 'şövalye', 'kral', 'kraliçe', 'prenses', 'ninja', 'dedektif',
    ],
    'ulke': [
      'istanbul', 'ankara', 'izmir', 'antalya', 'kapadokya', 'pamukkale', 'efes', 'galata kulesi',
      'ayasofya', 'sultanahmet', 'kız kulesi', 'boğaz', 'köprü', 'feribot', 'tramvay', 'metro',
      'paris', 'eyfel', 'londra', 'big ben', 'roma', 'kolezyum', 'pisa', 'venedik',
      'new york', 'özgürlük heykeli', 'mısır', 'piramit', 'sfenks', 'çin', 'çin seddi', 'tokyo',
      'kumsal', 'çöl', 'vaha', 'orman', 'orman evi', 'fener', 'liman', 'iskele',
      'kale', 'şato', 'cami', 'kilise', 'minare', 'kubbe', 'çeşme', 'meydan',
      'çiftlik', 'ahır', 'değirmen', 'silo', 'traktör', 'bağ', 'zeytinlik', 'sera',
    ],
  };

  static String pick(String category, {Set<String> exclude = const {}}) {
    final source = (byCategory[category] ?? byCategory['genel']!).toSet().toList();
    final fresh = source.where((w) => !exclude.contains(w)).toList();
    final list = List<String>.from(fresh.isEmpty ? source : fresh)..shuffle();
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
