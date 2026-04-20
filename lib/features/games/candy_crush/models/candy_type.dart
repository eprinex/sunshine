enum CandyType {
  red,    // 🍬 Kırmızı şeker
  orange, // 🍊 Portakal
  yellow, // 🍋 Limon
  green,  // 🍏 Yeşil elma
  blue,   // 🫐 Yaban mersini
  purple, // 🍇 Üzüm
  pink,   // 🍓 Çilek
  brown,  // 🍫 Çikolata
}

enum SpecialCandyType {
  none,
  bomb,           // 💣 3x3 alan patlar
  horizontalLine, // ⚡ Tüm satır
  verticalLine,   // ⚡ Tüm sütun
  colorBomb,      // 🌈 Tüm aynı renk
}

// Özel itemler - Diğer oyunlarda olmayan benzersiz mekanikler
enum SpecialItemType {
  none,
  timeFreezer,    // ⏰ Zaman Dondurma - 5 hamle boyunca combo sayacı sıfırlanmaz
  rainbowCascade, // 🌈 Gökkuşağı Şelalesi - Tüm renkleri sırayla patlatır
  magneticPull,   // 🧲 Manyetik Çekim - Seçilen renge yakın şekerleri çeker
  multiplier,     // ✨ Çarpan - Sonraki 3 eşleşmede 2x puan
  wildCard,       // 🃏 Joker - Herhangi bir renkle eşleşir
  gravityReverse, // 🔄 Yerçekimi Tersine - Şekerler yukarı düşer
  colorSwap,      // 🎨 Renk Değiştirici - İki rengi birbiriyle değiştirir
  chainReaction,  // ⚡ Zincirleme Reaksiyon - Her eşleşme komşu şekerleri patlatır
}

enum CellType {
  empty,    // Boş hücre
  candy,    // Normal şeker
  stone,    // 🪨 Taş (hareket etmez)
  ice1,     // 🧊 1 kat buz
  ice2,     // 🧊 2 kat buz
  ice3,     // 🧊 3 kat buz
  chocolate, // 🍫 Çikolata (yayılır)
  locked,   // 🔒 Kilitli
}
