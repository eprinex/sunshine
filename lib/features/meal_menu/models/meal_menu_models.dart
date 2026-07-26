import 'package:cloud_firestore/cloud_firestore.dart';

class MealItem {
  final String name;
  final String? imageId;
  final String? imageUrl;

  const MealItem({
    required this.name,
    this.imageId,
    this.imageUrl,
  });

  factory MealItem.fromMap(Map<String, dynamic> map) {
    return MealItem(
      name: (map['name'] as String?)?.trim() ?? '',
      imageId: map['imageId'] as String?,
      imageUrl: map['imageUrl'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        if (imageId != null) 'imageId': imageId,
        if (imageUrl != null) 'imageUrl': imageUrl,
      };

  MealItem copyWith({String? name, String? imageId, String? imageUrl}) {
    return MealItem(
      name: name ?? this.name,
      imageId: imageId ?? this.imageId,
      imageUrl: imageUrl ?? this.imageUrl,
    );
  }
}

class MealDay {
  /// yyyy-MM-dd
  final String dateKey;
  final String label;
  final List<MealItem> items;

  const MealDay({
    required this.dateKey,
    required this.label,
    required this.items,
  });

  DateTime? get date {
    final parts = dateKey.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  factory MealDay.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'] as List<dynamic>? ?? const [];
    return MealDay(
      dateKey: map['dateKey'] as String? ?? '',
      label: map['label'] as String? ?? '',
      items: rawItems
          .whereType<Map>()
          .map((e) => MealItem.fromMap(Map<String, dynamic>.from(e)))
          .where((e) => e.name.isNotEmpty)
          .toList(),
    );
  }

  Map<String, dynamic> toMap() => {
        'dateKey': dateKey,
        'label': label,
        'items': items.map((e) => e.toMap()).toList(),
      };

  MealDay copyWith({
    String? dateKey,
    String? label,
    List<MealItem>? items,
  }) {
    return MealDay(
      dateKey: dateKey ?? this.dateKey,
      label: label ?? this.label,
      items: items ?? this.items,
    );
  }

  String get itemsSummary {
    final food = items
        .map((e) => e.name)
        .where((n) => !_isMetaChoice(n))
        .toList();
    if (food.isEmpty) return 'Menü yok';
    return food.join(' · ');
  }

  static bool _isMetaChoice(String name) {
    final u = name.toUpperCase();
    return u.contains('HEPSİNDEN') ||
        u.contains('HEPSINDEN') ||
        u.contains('KATILIM SAĞLAMAYACAĞIM') ||
        u.contains('KATILIM SAGLAMAYACAGIM');
  }

  List<MealItem> get foodItems =>
      items.where((e) => !_isMetaChoice(e.name)).toList();
}

class TeamMealMenu {
  final String teamId;
  final String title;
  final String? formsUrl;
  final bool published;
  final DateTime? publishedAt;
  final String? publishedBy;
  final List<MealDay> days;
  final int eveningHour;
  final int eveningMinute;
  final int morningHour;
  final int morningMinute;

  const TeamMealMenu({
    required this.teamId,
    required this.title,
    this.formsUrl,
    this.published = false,
    this.publishedAt,
    this.publishedBy,
    this.days = const [],
    this.eveningHour = 17,
    this.eveningMinute = 56,
    this.morningHour = 10,
    this.morningMinute = 0,
  });

  factory TeamMealMenu.empty(String teamId) => TeamMealMenu(
        teamId: teamId,
        title: '',
      );

  factory TeamMealMenu.fromFirestore(
    String teamId,
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    final rawDays = data['days'] as List<dynamic>? ?? const [];
    return TeamMealMenu(
      teamId: teamId,
      title: data['title'] as String? ?? '',
      formsUrl: data['formsUrl'] as String?,
      published: data['published'] == true,
      publishedAt: (data['publishedAt'] as Timestamp?)?.toDate(),
      publishedBy: data['publishedBy'] as String?,
      days: rawDays
          .whereType<Map>()
          .map((e) => MealDay.fromMap(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((a, b) => a.dateKey.compareTo(b.dateKey)),
      eveningHour: data['eveningHour'] as int? ?? 17,
      eveningMinute: data['eveningMinute'] as int? ?? 56,
      morningHour: data['morningHour'] as int? ?? 10,
      morningMinute: data['morningMinute'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toFirestore({required String publishedBy}) => {
        'title': title,
        'formsUrl': formsUrl,
        'published': published,
        'publishedAt': FieldValue.serverTimestamp(),
        'publishedBy': publishedBy,
        'days': days.map((e) => e.toMap()).toList(),
        'eveningHour': eveningHour,
        'eveningMinute': eveningMinute,
        'morningHour': morningHour,
        'morningMinute': morningMinute,
        'updatedAt': FieldValue.serverTimestamp(),
      };

  TeamMealMenu copyWith({
    String? title,
    String? formsUrl,
    bool? published,
    DateTime? publishedAt,
    String? publishedBy,
    List<MealDay>? days,
    int? eveningHour,
    int? eveningMinute,
    int? morningHour,
    int? morningMinute,
  }) {
    return TeamMealMenu(
      teamId: teamId,
      title: title ?? this.title,
      formsUrl: formsUrl ?? this.formsUrl,
      published: published ?? this.published,
      publishedAt: publishedAt ?? this.publishedAt,
      publishedBy: publishedBy ?? this.publishedBy,
      days: days ?? this.days,
      eveningHour: eveningHour ?? this.eveningHour,
      eveningMinute: eveningMinute ?? this.eveningMinute,
      morningHour: morningHour ?? this.morningHour,
      morningMinute: morningMinute ?? this.morningMinute,
    );
  }

  MealDay? dayForDate(DateTime date) {
    final key =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    for (final d in days) {
      if (d.dateKey == key) return d;
    }
    return null;
  }

  MealDay? get today => dayForDate(DateTime.now());

  MealDay? get tomorrow {
    final n = DateTime.now();
    return dayForDate(DateTime(n.year, n.month, n.day).add(const Duration(days: 1)));
  }
}
