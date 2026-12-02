import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

enum AmbientSound {
  rainfall('Rainfall', Icons.water_drop_rounded, Color(0xFF00B4D8)),
  library('Library', Icons.local_cafe_rounded, Color(0xFFF59E0B)),
  ocean('Ocean', Icons.waves_rounded, Color(0xFF6C9BCF)),
  forest('Forest', Icons.forest_rounded, Color(0xFF22C55E));

  const AmbientSound(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;
}

/// Generates seamless looping WAV soundscapes in memory and plays them via
/// [AudioPlayer] with zero external audio assets required.
class AmbientAudioService {
  AmbientAudioService() {
    _configurePlayer();
  }

  final AudioPlayer _player = AudioPlayer();
  static final Map<AmbientSound, Uint8List> _wavCache = {};

  AmbientSound? _loadedSound;
  bool _isPlaying = false;

  bool get isPlaying => _isPlaying;

  Future<void> _configurePlayer() async {
    try {
      await _player.setReleaseMode(ReleaseMode.loop);
    } catch (e) {
      debugPrint('AmbientAudioService configure warning: $e');
    }
  }

  Future<void> play(AmbientSound sound, {double volume = 0.65}) async {
    try {
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(volume.clamp(0.0, 1.0));

      if (_loadedSound != sound) {
        final bytes = _wavCache.putIfAbsent(
          sound,
              () => _AmbientWavSynthesizer.generate(sound),
        );
        await _player.play(BytesSource(bytes));
        _loadedSound = sound;
      } else {
        await _player.resume();
      }
      _isPlaying = true;
    } catch (e) {
      debugPrint('AmbientAudioService play error: $e');
    }
  }

  Future<void> pause() async {
    if (!_isPlaying) return;
    try {
      await _player.pause();
      _isPlaying = false;
    } catch (e) {
      debugPrint('AmbientAudioService pause error: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _player.stop();
      _loadedSound = null;
      _isPlaying = false;
    } catch (e) {
      debugPrint('AmbientAudioService stop error: $e');
    }
  }

  Future<void> setVolume(double volume) async {
    try {
      await _player.setVolume(volume.clamp(0.0, 1.0));
    } catch (e) {
      debugPrint('AmbientAudioService volume error: $e');
    }
  }

  Future<void> dispose() async {
    try {
      await _player.dispose();
    } catch (e) {
      debugPrint('AmbientAudioService dispose warning: $e');
    }
  }
}

/// Pure-Dart procedural PCM WAV generator with overlap cross-fading for
/// click-free continuous looping.
class _AmbientWavSynthesizer {
  static const int _sampleRate = 22050;
  static const int _loopSeconds = 6;
  static const double _crossfadeSeconds = 0.45;

  static Uint8List generate(AmbientSound sound) {
    final loopSamples = _sampleRate * _loopSeconds;
    final fadeSamples = (_sampleRate * _crossfadeSeconds).round();
    final rawSamples = loopSamples + fadeSamples;

    final raw = Float64List(rawSamples);
    final rng = math.Random(sound.index * 7919 + 1337);

    switch (sound) {
      case AmbientSound.rainfall:
        _fillRainfall(raw, rng);
      case AmbientSound.library:
        _fillLibrary(raw, rng);
      case AmbientSound.ocean:
        _fillOcean(raw, rng);
      case AmbientSound.forest:
        _fillForest(raw, rng);
    }

    final looped = Float64List(loopSamples);
    for (var i = 0; i < loopSamples; i++) {
      if (i < fadeSamples) {
        final alpha = i / fadeSamples;
        final head = raw[i];
        final tail = raw[loopSamples + i];
        looped[i] = tail * (1.0 - alpha) + head * alpha;
      } else {
        looped[i] = raw[i];
      }
    }

    return _encodePcm16Wav(looped, _sampleRate);
  }

  static void _fillRainfall(Float64List out, math.Random rng) {
    var b0 = 0.0;
    var b1 = 0.0;
    var b2 = 0.0;
    var lp = 0.0;
    var dropEnv = 0.0;
    var dropPhase = 0.0;
    var dropFreq = 1200.0;

    for (var i = 0; i < out.length; i++) {
      final white = rng.nextDouble() * 2.0 - 1.0;
      b0 = 0.99765 * b0 + white * 0.0990460;
      b1 = 0.96300 * b1 + white * 0.2965164;
      b2 = 0.57000 * b2 + white * 1.0526913;
      final pink = (b0 + b1 + b2 + white * 0.1848) * 0.22;

      lp = lp + 0.24 * (pink - lp);

      if (dropEnv < 0.001 && rng.nextDouble() < 0.0014) {
        dropEnv = 0.08 + rng.nextDouble() * 0.07;
        dropFreq = 950.0 + rng.nextDouble() * 1100.0;
        dropPhase = 0.0;
      }
      final drop = math.sin(dropPhase) * dropEnv;
      dropPhase += 2.0 * math.pi * dropFreq / _sampleRate;
      dropEnv *= 0.992;

      out[i] = (lp * 0.85 + drop).clamp(-0.95, 0.95);
    }
  }

  static void _fillLibrary(Float64List out, math.Random rng) {
    var brown = 0.0;
    var lp = 0.0;
    var rustleEnv = 0.0;

    for (var i = 0; i < out.length; i++) {
      final t = i / _sampleRate;
      final white = rng.nextDouble() * 2.0 - 1.0;
      brown = (brown + 0.02 * white) / 1.02;
      lp = lp + 0.06 * (brown * 3.2 - lp);

      final binaural =
          (math.sin(2 * math.pi * 140.0 * t) +
              math.sin(2 * math.pi * 180.0 * t)) *
              0.022;

      if (rustleEnv < 0.001 && rng.nextDouble() < 0.00025) {
        rustleEnv = 0.045;
      }
      final rustle = (rng.nextDouble() * 2.0 - 1.0) * rustleEnv;
      rustleEnv *= 0.9985;

      out[i] = (lp * 0.9 + binaural + rustle).clamp(-0.95, 0.95);
    }
  }

  static void _fillOcean(Float64List out, math.Random rng) {
    var b0 = 0.0;
    var b1 = 0.0;
    var b2 = 0.0;
    var lp = 0.0;
    const cycles = 1.0;

    for (var i = 0; i < out.length; i++) {
      final phase = (i / (_sampleRate * _loopSeconds)) * 2.0 * math.pi * cycles;
      final swell =
          0.22 + 0.78 * math.pow((math.sin(phase - math.pi / 2) + 1) / 2, 1.8);

      final white = rng.nextDouble() * 2.0 - 1.0;
      b0 = 0.99765 * b0 + white * 0.0990460;
      b1 = 0.96300 * b1 + white * 0.2965164;
      b2 = 0.57000 * b2 + white * 1.0526913;
      final pink = (b0 + b1 + b2 + white * 0.1848) * 0.24;

      final cutoff = 0.05 + 0.22 * swell;
      lp = lp + cutoff * (pink - lp);

      out[i] = (lp * (0.45 + 0.75 * swell)).clamp(-0.95, 0.95);
    }
  }

  static void _fillForest(Float64List out, math.Random rng) {
    var b0 = 0.0;
    var b1 = 0.0;
    var bp = 0.0;
    var lp = 0.0;
    var chirpEnv = 0.0;
    var chirpPhase = 0.0;
    var chirpFreq = 2400.0;
    var chirpSweep = 0.0;

    for (var i = 0; i < out.length; i++) {
      final t = i / (_sampleRate * _loopSeconds);
      final windSwell =
          0.45 + 0.55 * ((math.sin(t * 2.0 * math.pi * 2.0) + 1) / 2);

      final white = rng.nextDouble() * 2.0 - 1.0;
      b0 = 0.997 * b0 + white * 0.08;
      b1 = 0.950 * b1 + white * 0.22;
      final softNoise = (b0 + b1) * 0.25;

      lp = lp + 0.16 * (softNoise - lp);
      bp = softNoise - lp * 0.65;

      if (chirpEnv < 0.001 && rng.nextDouble() < 0.00035) {
        chirpEnv = 0.055;
        chirpFreq = 2100.0 + rng.nextDouble() * 900.0;
        chirpSweep = (rng.nextBool() ? 1.0 : -1.0) * 450.0;
        chirpPhase = 0.0;
      }
      final chirp = math.sin(chirpPhase) * chirpEnv;
      chirpPhase += 2.0 * math.pi * chirpFreq / _sampleRate;
      chirpFreq += chirpSweep / _sampleRate;
      chirpEnv *= 0.9982;

      out[i] = (bp * 0.75 * windSwell + chirp).clamp(-0.95, 0.95);
    }
  }

  static Uint8List _encodePcm16Wav(Float64List samples, int sampleRate) {
    final numSamples = samples.length;
    final dataBytes = numSamples * 2;
    final totalBytes = 44 + dataBytes;
    final buffer = ByteData(totalBytes);

    void writeAscii(int offset, String text) {
      for (var i = 0; i < text.length; i++) {
        buffer.setUint8(offset + i, text.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    buffer.setUint32(4, 36 + dataBytes, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    buffer.setUint32(16, 16, Endian.little);
    buffer.setUint16(20, 1, Endian.little);
    buffer.setUint16(22, 1, Endian.little);
    buffer.setUint32(24, sampleRate, Endian.little);
    buffer.setUint32(28, sampleRate * 2, Endian.little);
    buffer.setUint16(32, 2, Endian.little);
    buffer.setUint16(34, 16, Endian.little);
    writeAscii(36, 'data');
    buffer.setUint32(40, dataBytes, Endian.little);

    var offset = 44;
    for (var i = 0; i < numSamples; i++) {
      final s = (samples[i].clamp(-1.0, 1.0) * 32767.0).round();
      buffer.setInt16(offset, s, Endian.little);
      offset += 2;
    }

    return buffer.buffer.asUint8List();
  }
}