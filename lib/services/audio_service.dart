import 'package:flutter/services.dart';

import '../models/audio_metrics.dart';

/// Bridge to the native WASAPI loopback analyzer.
class AudioService {
  static const MethodChannel _channel = MethodChannel('ykn_pet/audio');

  Future<bool> start() async {
    try {
      final result = await _channel.invokeMethod<bool>('start');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> stop() async {
    try {
      await _channel.invokeMethod<bool>('stop');
    } catch (_) {
      // Stopping is best-effort during shutdown.
    }
  }

  Future<AudioMetrics> getMetrics() async {
    try {
      final raw = await _channel.invokeMethod<Object?>('getMetrics');
      return AudioMetrics.fromMap(raw);
    } on MissingPluginException {
      return const AudioMetrics(error: '当前环境不支持系统音频监听');
    } on PlatformException catch (error) {
      return AudioMetrics(error: '音频分析暂不可用（${error.message ?? error.code}）');
    } catch (_) {
      return const AudioMetrics(error: '音频分析暂不可用');
    }
  }
}
