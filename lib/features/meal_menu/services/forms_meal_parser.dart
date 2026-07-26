import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sunshine_life_hub/features/meal_menu/models/meal_menu_models.dart';

class FormsMealParseResult {
  final String title;
  final List<MealDay> days;
  final String? prefetchUrl;

  const FormsMealParseResult({
    required this.title,
    required this.days,
    this.prefetchUrl,
  });
}

/// Microsoft Forms (anonim ResponsePage) menü çekici.
class FormsMealParser {
  static final _prefetchRe = RegExp(
    r'"prefetchFormUrl"\s*:\s*"([^"]+)"',
  );
  static final _dateTitleRe = RegExp(
    r'(\d{1,2})[./](\d{1,2})[./](\d{4})',
  );

  static const _skipChoiceMarkers = [
    'HEPSİNDEN',
    'HEPSINDEN',
    'KATILIM SAĞLAMAYACAĞIM',
    'KATILIM SAGLAMAYACAGIM',
  ];

  /// Forms ResponsePage linkinden haftalık menüyü çeker.
  static Future<FormsMealParseResult> fetchFromUrl(String formsUrl) async {
    final uri = Uri.tryParse(formsUrl.trim());
    if (uri == null || !uri.hasScheme) {
      throw Exception('Geçersiz Forms linki');
    }

    final pageRes = await http.get(uri).timeout(const Duration(seconds: 25));
    if (pageRes.statusCode != 200) {
      throw Exception('Forms sayfası açılamadı (${pageRes.statusCode})');
    }

    final match = _prefetchRe.firstMatch(pageRes.body);
    if (match == null) {
      throw Exception(
        'Forms menü API adresi bulunamadı. Link herkese açık mı?',
      );
    }

    var prefetch = match.group(1)!;
    prefetch = prefetch
        .replaceAll(r'\u0027', "'")
        .replaceAll(r'\/', '/')
        .replaceAll(r'\u0026', '&');

    final apiUri = Uri.parse(prefetch);
    final apiRes = await http
        .get(apiUri, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 25));
    if (apiRes.statusCode != 200) {
      throw Exception('Menü verisi alınamadı (${apiRes.statusCode})');
    }

    final json = jsonDecode(apiRes.body) as Map<String, dynamic>;
    return parseRuntimeForm(json, prefetchUrl: prefetch);
  }

  static FormsMealParseResult parseRuntimeForm(
    Map<String, dynamic> json, {
    String? prefetchUrl,
  }) {
    final title = (json['title'] as String?)?.trim() ?? 'Yemek Menüsü';
    final questions = json['questions'] as List<dynamic>? ?? const [];
    final days = <MealDay>[];

    for (final raw in questions) {
      if (raw is! Map) continue;
      final q = Map<String, dynamic>.from(raw);
      final type = q['type'] as String? ?? '';
      if (type != 'Question.Choice') continue;

      final label = (q['title'] as String?)?.trim() ?? '';
      final dateKey = _dateKeyFromLabel(label);
      if (dateKey == null) continue;

      final items = _itemsFromQuestionInfo(q['questionInfo']);
      if (items.isEmpty) continue;

      days.add(MealDay(dateKey: dateKey, label: label, items: items));
    }

    days.sort((a, b) => a.dateKey.compareTo(b.dateKey));
    if (days.isEmpty) {
      throw Exception(
        'Bu formda tarihli yemek seçenekleri bulunamadı. '
        'Gün başlıkları örn. "28.07.2026 SALI" olmalı.',
      );
    }

    return FormsMealParseResult(
      title: title,
      days: days,
      prefetchUrl: prefetchUrl,
    );
  }

  static List<MealItem> _itemsFromQuestionInfo(dynamic questionInfo) {
    if (questionInfo is! String || questionInfo.isEmpty) return const [];
    try {
      final info = jsonDecode(questionInfo) as Map<String, dynamic>;
      final choices = info['Choices'] as List<dynamic>? ?? const [];
      final items = <MealItem>[];
      for (final c in choices) {
        if (c is! Map) continue;
        final map = Map<String, dynamic>.from(c);
        final name = (map['Description'] as String?)?.trim() ??
            (map['FormsProDisplayRTText'] as String?)?.trim() ??
            '';
        if (name.isEmpty) continue;
        if (_shouldSkipChoice(name)) continue;
        items.add(
          MealItem(
            name: name,
            imageId: map['ImageId'] as String?,
          ),
        );
      }
      return items;
    } catch (_) {
      return const [];
    }
  }

  static bool _shouldSkipChoice(String name) {
    final u = name.toUpperCase();
    for (final m in _skipChoiceMarkers) {
      if (u.contains(m)) return true;
    }
    return false;
  }

  static String? _dateKeyFromLabel(String label) {
    final m = _dateTitleRe.firstMatch(label);
    if (m == null) return null;
    final d = int.tryParse(m.group(1)!);
    final mo = int.tryParse(m.group(2)!);
    final y = int.tryParse(m.group(3)!);
    if (d == null || mo == null || y == null) return null;
    if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
    return '${y.toString().padLeft(4, '0')}-'
        '${mo.toString().padLeft(2, '0')}-'
        '${d.toString().padLeft(2, '0')}';
  }
}
