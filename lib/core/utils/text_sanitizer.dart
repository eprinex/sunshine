import 'dart:convert';

/// Cleans display text corrupted by encoding issues or null bytes.
String sanitizeDisplayText(String input) {
  if (input.isEmpty) return input;

  var text = input
      .replaceAll('\x00', '')
      .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '');

  text = _repairUtf8Mojibake(text);

  // Fallback replacements for partial sequences that survive the latin1 repair.
  const replacements = <String, String>{
    'Ã¼': 'ü',
    'Ãœ': 'Ü',
    'Ã¶': 'ö',
    'Ã–': 'Ö',
    'Ã§': 'ç',
    'Ã‡': 'Ç',
    'Ä±': 'ı',
    'Ä°': 'İ',
    'ÄŸ': 'ğ',
    'Äž': 'Ğ',
    'ÅŸ': 'ş',
    'Åž': 'Ş',
  };

  for (final entry in replacements.entries) {
    text = text.replaceAll(entry.key, entry.value);
  }

  return text.trim();
}

String? sanitizeOptionalText(String? input) {
  if (input == null || input.isEmpty) return input;
  return sanitizeDisplayText(input);
}

/// Classic mojibake repair: UTF-8 bytes were misread as Latin-1.
/// Example: "yÃ¼rÃ¼yÃ¼ÅŸ" -> "yürüyüş"
String _repairUtf8Mojibake(String text) {
  if (!_hasMojibakeMarkers(text)) return text;

  try {
    final repaired = utf8.decode(latin1.encode(text), allowMalformed: true);
    if (repaired.isNotEmpty && _textQualityScore(repaired) > _textQualityScore(text)) {
      return repaired;
    }
  } catch (_) {}

  return text;
}

bool _hasMojibakeMarkers(String text) {
  return text.contains(RegExp(r'[ÃÄÅ\uFFFD]'));
}

int _textQualityScore(String text) {
  final turkishChars =
      RegExp(r'[çğıöşüÇĞİÖŞÜ]').allMatches(text).length;
  final mojibakeMarkers =
      RegExp(r'[ÃÄÅ\uFFFD]').allMatches(text).length;
  return turkishChars * 3 - mojibakeMarkers * 5;
}
