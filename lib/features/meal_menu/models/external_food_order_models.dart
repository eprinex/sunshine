import 'package:cloud_firestore/cloud_firestore.dart';

enum ExternalOrderStatus { draft, open, closed }

enum PaymentMethod { card, cash }

/// Porsiyon: yarım / üç çeyrek / tam (döner, köfte, tost…)
enum EkmekSize { yarim, ucCeyrek, tam }

enum AyranSize { kucuk, buyuk }

enum CatalogKind { food, drink }

enum CatalogSizeMode {
  /// Tek fiyat (dürüm, zurna…)
  none,
  /// Yarım + üç çeyrek + tam
  ekmek,
  /// Ayran: küçük + büyük
  ayran,
  /// 2.5L kola — fiyat paylaşılır
  colaShared,
}

extension EkmekSizeX on EkmekSize {
  String get priceKey => switch (this) {
        EkmekSize.yarim => 'yarim',
        EkmekSize.ucCeyrek => 'uc_ceyrek',
        EkmekSize.tam => 'tam',
      };

  String get label => switch (this) {
        EkmekSize.yarim => 'Yarım',
        EkmekSize.ucCeyrek => 'Üç çeyrek',
        EkmekSize.tam => 'Tam',
      };

  String get shortLabel => switch (this) {
        EkmekSize.yarim => 'yarım',
        EkmekSize.ucCeyrek => 'üç çeyrek',
        EkmekSize.tam => 'tam',
      };
}

class CatalogItem {
  final String id;
  final String name;
  final CatalogKind kind;
  final CatalogSizeMode sizeMode;
  /// Anahtarlar: default | yarim | uc_ceyrek | tam | kucuk | buyuk
  final Map<String, double> prices;

  const CatalogItem({
    required this.id,
    required this.name,
    required this.kind,
    required this.sizeMode,
    this.prices = const {},
  });

  bool get hasAnyPrice => prices.values.any((p) => p > 0);

  double? priceFor(String key) {
    final v = prices[key];
    if (v != null && v > 0) return v;
    final d = prices['default'];
    if (d != null && d > 0) return d;
    return null;
  }

  factory CatalogItem.fromMap(Map<String, dynamic> map) {
    final rawPrices = map['prices'] as Map<String, dynamic>? ?? {};
    return CatalogItem(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      kind: CatalogKind.values.firstWhere(
        (e) => e.name == map['kind'],
        orElse: () => CatalogKind.food,
      ),
      sizeMode: CatalogSizeMode.values.firstWhere(
        (e) => e.name == map['sizeMode'],
        orElse: () => CatalogSizeMode.none,
      ),
      prices: rawPrices.map(
        (k, v) => MapEntry(k, (v as num?)?.toDouble() ?? 0),
      ),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'sizeMode': sizeMode.name,
        'prices': prices,
      };

  CatalogItem copyWith({
    String? name,
    Map<String, double>? prices,
  }) {
    return CatalogItem(
      id: id,
      name: name ?? this.name,
      kind: kind,
      sizeMode: sizeMode,
      prices: prices ?? this.prices,
    );
  }
}

class OrderParticipant {
  final String uid;
  final String displayName;
  final String? foodItemId;
  final EkmekSize? ekmekSize;
  final AyranSize? ayranSize;
  final bool wantsCola;
  final PaymentMethod paymentMethod;
  final bool paid;
  /// Takımda olmayan kişi — organizatör elle ekledi.
  final bool isGuest;
  final double? lockedFood;
  final double? lockedAyran;
  final double? lockedColaShare;
  final double? lockedTotal;
  final int? lockedColaCount;
  final DateTime? updatedAt;

  const OrderParticipant({
    required this.uid,
    required this.displayName,
    this.foodItemId,
    this.ekmekSize,
    this.ayranSize,
    this.wantsCola = false,
    this.paymentMethod = PaymentMethod.cash,
    this.paid = false,
    this.isGuest = false,
    this.lockedFood,
    this.lockedAyran,
    this.lockedColaShare,
    this.lockedTotal,
    this.lockedColaCount,
    this.updatedAt,
  });

  static String newGuestId() =>
      'guest_${DateTime.now().millisecondsSinceEpoch}';

  factory OrderParticipant.fromMap(String uid, Map<String, dynamic> map) {
    return OrderParticipant(
      uid: uid,
      displayName: map['displayName'] as String? ?? '',
      foodItemId: map['foodItemId'] as String?,
      ekmekSize: map['ekmekSize'] == null
          ? null
          : EkmekSize.values.firstWhere(
              (e) => e.name == map['ekmekSize'],
              orElse: () => EkmekSize.tam,
            ),
      ayranSize: map['ayranSize'] == null
          ? null
          : AyranSize.values.firstWhere(
              (e) => e.name == map['ayranSize'],
              orElse: () => AyranSize.kucuk,
            ),
      wantsCola: map['wantsCola'] == true,
      paymentMethod: PaymentMethod.values.firstWhere(
        (e) => e.name == map['paymentMethod'],
        orElse: () => PaymentMethod.cash,
      ),
      paid: map['paid'] == true,
      isGuest: map['isGuest'] == true || uid.startsWith('guest_'),
      lockedFood: (map['lockedFood'] as num?)?.toDouble(),
      lockedAyran: (map['lockedAyran'] as num?)?.toDouble(),
      lockedColaShare: (map['lockedColaShare'] as num?)?.toDouble(),
      lockedTotal: (map['lockedTotal'] as num?)?.toDouble(),
      lockedColaCount: map['lockedColaCount'] as int?,
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
        'displayName': displayName,
        'foodItemId': foodItemId,
        'ekmekSize': ekmekSize?.name,
        'ayranSize': ayranSize?.name,
        'wantsCola': wantsCola,
        'paymentMethod': paymentMethod.name,
        'paid': paid,
        'isGuest': isGuest,
        if (lockedFood != null) 'lockedFood': lockedFood,
        if (lockedAyran != null) 'lockedAyran': lockedAyran,
        if (lockedColaShare != null) 'lockedColaShare': lockedColaShare,
        if (lockedTotal != null) 'lockedTotal': lockedTotal,
        if (lockedColaCount != null) 'lockedColaCount': lockedColaCount,
        'updatedAt': FieldValue.serverTimestamp(),
      };

  OrderParticipant copyWith({
    String? displayName,
    String? foodItemId,
    EkmekSize? ekmekSize,
    AyranSize? ayranSize,
    bool? wantsCola,
    PaymentMethod? paymentMethod,
    bool? paid,
    bool? isGuest,
    bool clearFood = false,
    bool clearEkmek = false,
    bool clearAyran = false,
  }) {
    return OrderParticipant(
      uid: uid,
      displayName: displayName ?? this.displayName,
      foodItemId: clearFood ? null : (foodItemId ?? this.foodItemId),
      ekmekSize: clearEkmek ? null : (ekmekSize ?? this.ekmekSize),
      ayranSize: clearAyran ? null : (ayranSize ?? this.ayranSize),
      wantsCola: wantsCola ?? this.wantsCola,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paid: paid ?? this.paid,
      isGuest: isGuest ?? this.isGuest,
      lockedFood: lockedFood,
      lockedAyran: lockedAyran,
      lockedColaShare: lockedColaShare,
      lockedTotal: lockedTotal,
      lockedColaCount: lockedColaCount,
      updatedAt: updatedAt,
    );
  }

  bool get isComplete => foodItemId != null && foodItemId!.isNotEmpty;

  String orderLineLabel(ExternalFoodOrder order) {
    final item = order.itemById(foodItemId);
    if (item == null) return 'Seçim yok';
    final buf = StringBuffer(item.name);
    if (item.sizeMode == CatalogSizeMode.ekmek) {
      buf.write(' (${ekmekSize?.shortLabel ?? 'tam'})');
    }
    if (ayranSize != null) {
      buf.write(ayranSize == AyranSize.kucuk ? ' + küçük ayran' : ' + büyük ayran');
    }
    if (wantsCola) buf.write(' + kola payı');
    return buf.toString();
  }
}

class AggregateLine {
  final String label;
  final int count;
  const AggregateLine(this.label, this.count);

  String get display => '$label ×$count';
}

class FoodVendor {
  final String id;
  final String name;
  final String phone;
  final String? note;

  const FoodVendor({
    required this.id,
    required this.name,
    required this.phone,
    this.note,
  });

  factory FoodVendor.fromMap(String id, Map<String, dynamic> map) {
    return FoodVendor(
      id: id,
      name: (map['name'] as String?)?.trim() ?? '',
      phone: (map['phone'] as String?)?.trim() ?? '',
      note: (map['note'] as String?)?.trim(),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'phone': phone,
        if (note != null && note!.isNotEmpty) 'note': note,
        'updatedAt': FieldValue.serverTimestamp(),
      };
}

class ParticipantQuote {
  final double food;
  final double ayran;
  final double colaShare;
  final double total;
  final int colaCount;

  const ParticipantQuote({
    required this.food,
    required this.ayran,
    required this.colaShare,
    required this.total,
    required this.colaCount,
  });
}

class ExternalFoodOrder {
  final String teamId;
  final String dateKey;
  final ExternalOrderStatus status;
  final String organizerUid;
  final String organizerName;
  final String iban;
  /// IBAN hesap sahibi (ad soyad).
  final String ibanHolderName;
  final List<CatalogItem> catalog;
  final List<OrderParticipant> participants;
  /// Firmaya sipariş verildi — güncelleme kilit + IBAN paylaşımı.
  final bool firmOrdered;
  final DateTime? firmOrderedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ExternalFoodOrder({
    required this.teamId,
    required this.dateKey,
    required this.status,
    required this.organizerUid,
    required this.organizerName,
    this.iban = '',
    this.ibanHolderName = '',
    this.catalog = const [],
    this.participants = const [],
    this.firmOrdered = false,
    this.firmOrderedAt,
    this.createdAt,
    this.updatedAt,
  });

  bool get isOpen => status == ExternalOrderStatus.open;
  bool get isDraft => status == ExternalOrderStatus.draft;
  bool get isClosed => status == ExternalOrderStatus.closed;
  bool get acceptsOrders => isOpen && !firmOrdered;
  bool get showIban => firmOrdered && iban.trim().isNotEmpty;

  int get completedCount =>
      participants.where((p) => p.isComplete).length;

  /// Bekleyen = tamamlamayan katılımcılar (liste üzerinden).
  int get waitingCount =>
      participants.where((p) => !p.isComplete).length;

  List<CatalogItem> get visibleFoods => catalog
      .where((c) => c.kind == CatalogKind.food && c.hasAnyPrice)
      .toList();

  CatalogItem? get ayranItem => catalog.cast<CatalogItem?>().firstWhere(
        (c) => c?.sizeMode == CatalogSizeMode.ayran,
        orElse: () => null,
      );

  CatalogItem? get colaItem => catalog.cast<CatalogItem?>().firstWhere(
        (c) => c?.sizeMode == CatalogSizeMode.colaShared,
        orElse: () => null,
      );

  bool get ayranVisible => ayranItem?.hasAnyPrice == true;
  bool get colaVisible => colaItem?.hasAnyPrice == true;

  int get colaWanters => participants.where((p) => p.wantsCola).length;

  /// Firmaya okunaklı sipariş özeti: "Et döner ×3"
  List<AggregateLine> firmOrderSummary() {
    final counts = <String, int>{};
    void add(String label) {
      if (label.isEmpty) return;
      counts[label] = (counts[label] ?? 0) + 1;
    }

    for (final p in participants.where((e) => e.isComplete)) {
      final item = itemById(p.foodItemId);
      if (item != null) {
        if (item.sizeMode == CatalogSizeMode.ekmek) {
          final size = p.ekmekSize?.shortLabel ?? 'tam';
          add('${item.name} ($size)');
        } else {
          add(item.name);
        }
      }
      if (p.ayranSize != null) {
        add(p.ayranSize == AyranSize.kucuk ? 'Küçük ayran' : 'Büyük ayran');
      }
    }
    if (colaWanters > 0 && colaItem != null) {
      add('${colaItem!.name} (paylaşım · $colaWanters kişi)');
    }

    final lines = counts.entries
        .map((e) => AggregateLine(e.key, e.value))
        .toList()
      ..sort((a, b) => a.label.compareTo(b.label));
    return lines;
  }

  String firmOrderSummaryText() {
    final lines = firmOrderSummary();
    if (lines.isEmpty) return 'Henüz sipariş yok';
    return lines.map((e) => e.display).join('\n');
  }

  /// Taslak seçim için: henüz kayıtlı olmasa da kolayı hesaba katar.
  int colaCountFor(OrderParticipant draft) {
    final others =
        participants.where((p) => p.uid != draft.uid && p.wantsCola).length;
    return others + (draft.wantsCola ? 1 : 0);
  }

  CatalogItem? itemById(String? id) {
    if (id == null) return null;
    for (final c in catalog) {
      if (c.id == id) return c;
    }
    return null;
  }

  ParticipantQuote quoteFor(OrderParticipant p) {
    if (firmOrdered && p.lockedTotal != null) {
      return ParticipantQuote(
        food: p.lockedFood ?? 0,
        ayran: p.lockedAyran ?? 0,
        colaShare: p.lockedColaShare ?? 0,
        total: p.lockedTotal!,
        colaCount: p.lockedColaCount ?? colaWanters,
      );
    }

    double food = 0;
    final item = itemById(p.foodItemId);
    if (item != null) {
      if (item.sizeMode == CatalogSizeMode.ekmek) {
        final key = p.ekmekSize?.priceKey ?? 'tam';
        food = item.priceFor(key) ?? 0;
      } else {
        food = item.priceFor('default') ?? 0;
      }
    }

    double ayran = 0;
    final ayranCat = ayranItem;
    if (p.ayranSize != null && ayranCat != null) {
      final key = p.ayranSize == AyranSize.kucuk ? 'kucuk' : 'buyuk';
      ayran = ayranCat.priceFor(key) ?? 0;
    }

    final colaCount = colaCountFor(p);
    final colaPrice = colaItem?.priceFor('default') ?? 0;
    double colaShare = 0;
    if (p.wantsCola && colaCount > 0 && colaPrice > 0) {
      colaShare = colaPrice / colaCount;
    }

    return ParticipantQuote(
      food: food,
      ayran: ayran,
      colaShare: colaShare,
      total: food + ayran + colaShare,
      colaCount: colaCount,
    );
  }

  factory ExternalFoodOrder.fromFirestore({
    required String teamId,
    required String dateKey,
    required DocumentSnapshot<Map<String, dynamic>> doc,
    List<OrderParticipant> participants = const [],
  }) {
    final data = doc.data() ?? {};
    final rawCatalog = data['catalog'] as List<dynamic>? ?? const [];
    final catalog = normalizeCatalog(
      rawCatalog
          .whereType<Map>()
          .map((e) => CatalogItem.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
    );
    return ExternalFoodOrder(
      teamId: teamId,
      dateKey: dateKey,
      status: ExternalOrderStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => ExternalOrderStatus.draft,
      ),
      organizerUid: data['organizerUid'] as String? ?? '',
      organizerName: data['organizerName'] as String? ?? '',
      iban: data['iban'] as String? ?? '',
      ibanHolderName: data['ibanHolderName'] as String? ?? '',
      catalog: catalog,
      participants: participants,
      firmOrdered: data['firmOrdered'] == true,
      firmOrderedAt: (data['firmOrderedAt'] as Timestamp?)?.toDate(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  /// Eski kayıtlarda tek fiyatlı döner/tost → porsiyonlu.
  static List<CatalogItem> normalizeCatalog(List<CatalogItem> items) {
    const portionIds = {
      'doner',
      'tavuk_doner',
      'et_doner',
      'ekmek_kofte',
      'tost',
    };
    const portionNames = {
      'döner',
      'doner',
      'tavuk döner',
      'et döner',
      'ekmek arası köfte',
      'tost',
    };
    return items.map((c) {
      final name = c.name.toLowerCase().trim();
      final needsPortion =
          portionIds.contains(c.id) || portionNames.contains(name);
      if (!needsPortion || c.sizeMode == CatalogSizeMode.ekmek) return c;
      final prices = Map<String, double>.from(c.prices);
      if ((prices['tam'] ?? 0) <= 0 && (prices['default'] ?? 0) > 0) {
        prices['tam'] = prices['default']!;
      }
      return CatalogItem(
        id: c.id,
        name: c.name,
        kind: c.kind,
        sizeMode: CatalogSizeMode.ekmek,
        prices: prices,
      );
    }).toList();
  }

  static List<CatalogItem> defaultCatalog() {
    CatalogItem food(
      String id,
      String name, {
      CatalogSizeMode mode = CatalogSizeMode.none,
    }) =>
        CatalogItem(
          id: id,
          name: name,
          kind: CatalogKind.food,
          sizeMode: mode,
        );

    return [
      food('tavuk_doner', 'Döner', mode: CatalogSizeMode.ekmek),
      food('et_doner', 'Et döner', mode: CatalogSizeMode.ekmek),
      food('ekmek_kofte', 'Ekmek arası köfte', mode: CatalogSizeMode.ekmek),
      food('et_durum', 'Et dürüm'),
      food('tavuk_durum', 'Tavuk dürüm'),
      food('zurna_et_durum', 'Zurna et dürüm'),
      food('zurna_tavuk_durum', 'Zurna tavuk dürüm'),
      food('tost', 'Tost', mode: CatalogSizeMode.ekmek),
      const CatalogItem(
        id: 'ayran',
        name: 'Ayran',
        kind: CatalogKind.drink,
        sizeMode: CatalogSizeMode.ayran,
      ),
      const CatalogItem(
        id: 'cola_25',
        name: '2,5 lt Kola',
        kind: CatalogKind.drink,
        sizeMode: CatalogSizeMode.colaShared,
      ),
    ];
  }
}