import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight weather snapshot from Open-Meteo (no API key).
class WeatherSnapshot {
  final double temperatureC;
  final int weatherCode;
  final DateTime fetchedAt;

  const WeatherSnapshot({
    required this.temperatureC,
    required this.weatherCode,
    required this.fetchedAt,
  });

  String get temperatureLabel => '${temperatureC.round()}°';

  /// Material-ish icon name hint for WMO weather codes.
  String get conditionLabel {
    if (weatherCode == 0) return 'Açık';
    if (weatherCode <= 3) return 'Parçalı bulutlu';
    if (weatherCode <= 48) return 'Sisli';
    if (weatherCode <= 67) return 'Yağmurlu';
    if (weatherCode <= 77) return 'Karlı';
    if (weatherCode <= 82) return 'Sağanak';
    if (weatherCode <= 99) return 'Fırtınalı';
    return 'Hava';
  }
}

class WeatherService {
  WeatherService._();
  static final instance = WeatherService._();

  static const _cacheKey = 'hub_weather_cache_v1';
  static const _cacheTtl = Duration(minutes: 30);

  WeatherSnapshot? _memory;

  Future<WeatherSnapshot?> getWeather({bool forceRefresh = false}) async {
    if (!forceRefresh && _memory != null) {
      final age = DateTime.now().difference(_memory!.fetchedAt);
      if (age < _cacheTtl) return _memory;
    }

    if (!forceRefresh) {
      final cached = await _loadCache();
      if (cached != null) {
        _memory = cached;
        return cached;
      }
    }

    try {
      final position = await _resolvePosition();
      if (position == null) return _memory;

      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': position.latitude.toStringAsFixed(4),
        'longitude': position.longitude.toStringAsFixed(4),
        'current': 'temperature_2m,weather_code',
        'timezone': 'auto',
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return _memory;

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final current = json['current'] as Map<String, dynamic>?;
      if (current == null) return _memory;

      final snapshot = WeatherSnapshot(
        temperatureC: (current['temperature_2m'] as num).toDouble(),
        weatherCode: (current['weather_code'] as num?)?.toInt() ?? 0,
        fetchedAt: DateTime.now(),
      );
      _memory = snapshot;
      await _saveCache(snapshot);
      return snapshot;
    } catch (e) {
      debugPrint('Weather fetch failed: $e');
      return _memory ?? await _loadCache();
    }
  }

  Future<Position?> _resolvePosition() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return null;

      return Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 8),
        ),
      );
    } catch (e) {
      debugPrint('Location resolve failed: $e');
      return null;
    }
  }

  Future<WeatherSnapshot?> _loadCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final fetchedAt = DateTime.parse(map['fetchedAt'] as String);
      if (DateTime.now().difference(fetchedAt) > _cacheTtl) return null;
      return WeatherSnapshot(
        temperatureC: (map['temperatureC'] as num).toDouble(),
        weatherCode: (map['weatherCode'] as num).toInt(),
        fetchedAt: fetchedAt,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCache(WeatherSnapshot snapshot) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cacheKey,
        jsonEncode({
          'temperatureC': snapshot.temperatureC,
          'weatherCode': snapshot.weatherCode,
          'fetchedAt': snapshot.fetchedAt.toIso8601String(),
        }),
      );
    } catch (_) {}
  }
}
