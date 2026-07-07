import 'package:shared_preferences/shared_preferences.dart';

/// Otomatik yedekleme tercihleri (yedekleme ekranı ile paylaşılır).
class BackupPreferences {
  BackupPreferences._();

  static const String frequencyKey = 'backup_frequency_seconds';
  static const String wifiOnlyKey = 'backup_wifi_only';

  /// Varsayılan: 15 saniye. -1 = manuel (oto yedek kapalı).
  static const int defaultFrequencySeconds = 15;

  static Future<int> getFrequencySeconds() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(frequencyKey) ?? defaultFrequencySeconds;
  }

  static Future<void> setFrequencySeconds(int seconds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(frequencyKey, seconds);
  }

  static Future<bool> isAutoBackupEnabled() async {
    return (await getFrequencySeconds()) > 0;
  }

  static Future<Duration?> getDebounceDelay() async {
    final seconds = await getFrequencySeconds();
    if (seconds <= 0) return null;
    return Duration(seconds: seconds);
  }

  static Future<bool> getWifiOnly() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(wifiOnlyKey) ?? true;
  }

  static String frequencyLabel(int seconds) {
    if (seconds <= 0) return 'Manuel';
    if (seconds < 60) return '$seconds sn';
    if (seconds < 3600) return '${seconds ~/ 60} dk';
    return '${seconds ~/ 3600} sa';
  }
}
