import 'package:flutter/foundation.dart';

/// A snapshot of the native WASAPI loopback analyzer.
@immutable
class AudioMetrics {
  const AudioMetrics({
    this.level = 0,
    this.vocal = 0,
    this.bass = 0,
    this.center = 0,
    this.playing = false,
    this.ready = false,
    this.device = '',
    this.error = '',
    this.sampleRate = 0,
  });

  static const AudioMetrics empty = AudioMetrics();

  /// Overall loudness, 0..1.
  final double level;

  /// Vocal-focused energy with adaptive normalization, 0..1.
  final double vocal;

  /// Low-frequency energy, 0..1.
  final double bass;

  /// How centered the vocal-band content is, 0..1.
  final double center;

  final bool playing;
  final bool ready;
  final String device;

  /// Human readable status / error supplied by the native side.
  final String error;
  final int sampleRate;

  bool get isReconnecting => !ready && error.startsWith('正在');

  /// A real blocking error (as opposed to "still connecting").
  String? get blockingError {
    if (ready || error.isEmpty) return null;
    if (isReconnecting) return null;
    return error;
  }

  String get statusTitle {
    if (blockingError != null) return '暂时无法监听系统音频';
    if (!ready) return '正在连接系统音频';
    if (playing) return '正在随歌声律动';
    return '正在聆听系统音频';
  }

  String get statusDetail {
    if (blockingError != null) return blockingError!;
    if (!ready) {
      return error.isEmpty ? '正在准备音频回环…' : error;
    }
    final name = device.trim();
    if (name.isEmpty) return '等待音乐播放';
    return playing ? '输出设备：$name' : '输出设备：$name · 等待音乐播放';
  }

  factory AudioMetrics.fromMap(Object? raw) {
    if (raw is! Map) return empty;
    double readDouble(String key) {
      final value = raw[key];
      if (value is num) return value.toDouble().clamp(0.0, 1.0).toDouble();
      return 0;
    }

    return AudioMetrics(
      level: readDouble('level'),
      vocal: readDouble('vocal'),
      bass: readDouble('bass'),
      center: readDouble('center'),
      playing: raw['playing'] == true,
      ready: raw['ready'] == true,
      device: raw['device'] is String ? raw['device'] as String : '',
      error: raw['error'] is String ? raw['error'] as String : '',
      sampleRate: raw['sampleRate'] is num ? (raw['sampleRate'] as num).toInt() : 0,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'level': level,
      'vocal': vocal,
      'bass': bass,
      'center': center,
      'playing': playing,
      'ready': ready,
      'device': device,
      'error': error,
      'sampleRate': sampleRate,
    };
  }
}
