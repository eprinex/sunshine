import 'candy_type.dart';

class SpecialItem {
  final int id;
  final SpecialItemType type;
  final int row;
  final int col;
  final bool isActive;
  final int remainingUses; // Kaç hamle daha aktif kalacak

  SpecialItem({
    required this.id,
    required this.type,
    required this.row,
    required this.col,
    this.isActive = false,
    this.remainingUses = 0,
  });

  SpecialItem copyWith({
    int? id,
    SpecialItemType? type,
    int? row,
    int? col,
    bool? isActive,
    int? remainingUses,
  }) {
    return SpecialItem(
      id: id ?? this.id,
      type: type ?? this.type,
      row: row ?? this.row,
      col: col ?? this.col,
      isActive: isActive ?? this.isActive,
      remainingUses: remainingUses ?? this.remainingUses,
    );
  }

  String get emoji {
    switch (type) {
      case SpecialItemType.none:
        return '';
      case SpecialItemType.timeFreezer:
        return '⏰';
      case SpecialItemType.rainbowCascade:
        return '🌈';
      case SpecialItemType.magneticPull:
        return '🧲';
      case SpecialItemType.multiplier:
        return '✨';
      case SpecialItemType.wildCard:
        return '🃏';
      case SpecialItemType.gravityReverse:
        return '🔄';
      case SpecialItemType.colorSwap:
        return '🎨';
      case SpecialItemType.chainReaction:
        return '⚡';
    }
  }

  String get name {
    switch (type) {
      case SpecialItemType.none:
        return '';
      case SpecialItemType.timeFreezer:
        return 'Zaman Dondurma';
      case SpecialItemType.rainbowCascade:
        return 'Gökkuşağı Şelalesi';
      case SpecialItemType.magneticPull:
        return 'Manyetik Çekim';
      case SpecialItemType.multiplier:
        return 'Çarpan';
      case SpecialItemType.wildCard:
        return 'Joker';
      case SpecialItemType.gravityReverse:
        return 'Yerçekimi Tersine';
      case SpecialItemType.colorSwap:
        return 'Renk Değiştirici';
      case SpecialItemType.chainReaction:
        return 'Zincirleme Reaksiyon';
    }
  }

  String get description {
    switch (type) {
      case SpecialItemType.none:
        return '';
      case SpecialItemType.timeFreezer:
        return '5 hamle boyunca combo sayacı sıfırlanmaz';
      case SpecialItemType.rainbowCascade:
        return 'Tüm renkleri sırayla patlatır';
      case SpecialItemType.magneticPull:
        return 'Seçilen renge yakın şekerleri çeker';
      case SpecialItemType.multiplier:
        return 'Sonraki 3 eşleşmede 2x puan';
      case SpecialItemType.wildCard:
        return 'Herhangi bir renkle eşleşir';
      case SpecialItemType.gravityReverse:
        return 'Şekerler yukarı düşer';
      case SpecialItemType.colorSwap:
        return 'İki rengi birbiriyle değiştirir';
      case SpecialItemType.chainReaction:
        return 'Her eşleşme komşu şekerleri patlatır';
    }
  }
}
