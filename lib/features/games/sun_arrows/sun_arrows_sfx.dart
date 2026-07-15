import 'dart:math';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Basit prosedürel ses efektleri (asset dosyası gerekmez).
class SunArrowsSfx {
  SunArrowsSfx._();
  static final SunArrowsSfx instance = SunArrowsSfx._();

  final AudioPlayer _whoosh = AudioPlayer();
  final AudioPlayer _fail = AudioPlayer();
  final AudioPlayer _win = AudioPlayer();
  final AudioPlayer _tap = AudioPlayer();

  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    try {
      await Future.wait([
        _whoosh.setPlayerMode(PlayerMode.lowLatency),
        _fail.setPlayerMode(PlayerMode.lowLatency),
        _win.setPlayerMode(PlayerMode.lowLatency),
        _tap.setPlayerMode(PlayerMode.lowLatency),
      ]);
      _ready = true;
    } catch (e) {
      debugPrint('[SunArrowsSfx] init: $e');
    }
  }

  Future<void> playWhoosh({double speed = 1.0}) async {
    await _play(_whoosh, _whooshWav(durationMs: 280, speed: speed));
  }

  Future<void> playFail() async {
    await _play(_fail, _failWav());
  }

  Future<void> playWin() async {
    await _play(_win, _winWav());
  }

  Future<void> playTap() async {
    await _play(_tap, _tapWav());
  }

  Future<void> _play(AudioPlayer player, Uint8List wav) async {
    try {
      await init();
      await player.stop();
      await player.play(BytesSource(wav));
    } catch (e) {
      debugPrint('[SunArrowsSfx] play: $e');
    }
  }

  void dispose() {
    _whoosh.dispose();
    _fail.dispose();
    _win.dispose();
    _tap.dispose();
  }

  static Uint8List _whooshWav({int durationMs = 280, double speed = 1.0}) {
    const sampleRate = 22050;
    final n = (sampleRate * durationMs / 1000).round();
    final samples = Float64List(n);
    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      final env = (1 - i / n);
      final freq = (900 - 620 * (i / n)) * speed;
      final noise = (Random(i).nextDouble() * 2 - 1) * 0.18 * env;
      samples[i] = sin(2 * pi * freq * t) * 0.35 * env * env + noise;
    }
    return _pcm16Wav(samples, sampleRate);
  }

  static Uint8List _failWav() {
    const sampleRate = 22050;
    final n = (sampleRate * 0.22).round();
    final samples = Float64List(n);
    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      final env = (1 - i / n);
      samples[i] = sin(2 * pi * (180 - 60 * (i / n)) * t) * 0.45 * env;
    }
    return _pcm16Wav(samples, sampleRate);
  }

  static Uint8List _winWav() {
    const sampleRate = 22050;
    final n = (sampleRate * 0.45).round();
    final samples = Float64List(n);
    const notes = [523.25, 659.25, 783.99];
    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      final note = notes[(i * 3 / n).floor().clamp(0, 2)];
      final local = (i % (n ~/ 3)) / (n / 3);
      final env = (1 - local).clamp(0.0, 1.0);
      samples[i] = sin(2 * pi * note * t) * 0.32 * env;
    }
    return _pcm16Wav(samples, sampleRate);
  }

  static Uint8List _tapWav() {
    const sampleRate = 22050;
    final n = (sampleRate * 0.05).round();
    final samples = Float64List(n);
    for (var i = 0; i < n; i++) {
      final env = 1 - i / n;
      samples[i] = (Random(i + 3).nextDouble() * 2 - 1) * 0.25 * env * env;
    }
    return _pcm16Wav(samples, sampleRate);
  }

  static Uint8List _pcm16Wav(Float64List samples, int sampleRate) {
    final dataSize = samples.length * 2;
    final bytes = BytesBuilder();
    void writeStr(String s) => bytes.add(s.codeUnits);
    void write32(int v) {
      bytes.add([v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >> 24) & 0xff]);
    }

    void write16(int v) {
      bytes.add([v & 0xff, (v >> 8) & 0xff]);
    }

    writeStr('RIFF');
    write32(36 + dataSize);
    writeStr('WAVE');
    writeStr('fmt ');
    write32(16);
    write16(1);
    write16(1);
    write32(sampleRate);
    write32(sampleRate * 2);
    write16(2);
    write16(16);
    writeStr('data');
    write32(dataSize);
    for (final s in samples) {
      final clipped = s.clamp(-1.0, 1.0);
      final v = (clipped * 32767).round();
      write16(v);
    }
    return bytes.toBytes();
  }
}
