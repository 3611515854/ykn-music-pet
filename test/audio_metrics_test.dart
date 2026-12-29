import 'package:flutter_test/flutter_test.dart';
import 'package:ykn_music_pet/models/audio_metrics.dart';

void main() {
  group('AudioMetrics', () {
    test('fromMap handles a full native payload', () {
      final m = AudioMetrics.fromMap(<String, dynamic>{
        'level': 0.42,
        'vocal': 0.81,
        'bass': 0.33,
        'center': 0.9,
        'playing': true,
        'ready': true,
        'device': '扬声器 (Realtek)',
        'error': '',
        'sampleRate': 48000,
      });
      expect(m.level, 0.42);
      expect(m.vocal, 0.81);
      expect(m.bass, 0.33);
      expect(m.center, 0.9);
      expect(m.playing, isTrue);
      expect(m.ready, isTrue);
      expect(m.device, '扬声器 (Realtek)');
      expect(m.sampleRate, 48000);
      expect(m.blockingError, isNull);
      expect(m.statusTitle, '正在随歌声律动');

      final round = AudioMetrics.fromMap(m.toJson());
      expect(round.toJson(), m.toJson());
    });

    test('fromMap tolerates wrong types and clamps ranges', () {
      final m = AudioMetrics.fromMap(<String, dynamic>{
        'level': 3.2,
        'vocal': -1,
        'bass': 'loud',
        'playing': 1,
        'ready': 'true',
        'device': 42,
        'sampleRate': 'fast',
      });
      expect(m.level, 1.0);
      expect(m.vocal, 0.0);
      expect(m.bass, 0.0);
      expect(m.playing, isFalse);
      expect(m.ready, isFalse);
      expect(m.device, '');
      expect(m.sampleRate, 0);

      expect(AudioMetrics.fromMap(null), AudioMetrics.empty);
      expect(AudioMetrics.fromMap('nope'), AudioMetrics.empty);
    });

    test('reconnecting errors are not treated as blocking', () {
      const m = AudioMetrics(
        ready: false,
        error: '正在重新连接音频设备…',
      );
      expect(m.isReconnecting, isTrue);
      expect(m.blockingError, isNull);
      expect(m.statusTitle, '正在连接系统音频');
      expect(m.statusDetail, '正在重新连接音频设备…');
    });

    test('real errors are surfaced as blocking', () {
      const m = AudioMetrics(ready: false, error: '未检测到音频输出设备');
      expect(m.isReconnecting, isFalse);
      expect(m.blockingError, '未检测到音频输出设备');
      expect(m.statusTitle, '暂时无法监听系统音频');
      expect(m.statusDetail, '未检测到音频输出设备');
    });

    test('ready but idle shows the output device', () {
      const m = AudioMetrics(ready: true, device: '扬声器');
      expect(m.blockingError, isNull);
      expect(m.statusTitle, '正在聆听系统音频');
      expect(m.statusDetail, '输出设备：扬声器 · 等待音乐播放');

      const playing = AudioMetrics(ready: true, playing: true, device: '扬声器');
      expect(playing.statusTitle, '正在随歌声律动');
      expect(playing.statusDetail, '输出设备：扬声器');

      const noDevice = AudioMetrics(ready: true);
      expect(noDevice.statusDetail, '等待音乐播放');

      const empty = AudioMetrics.empty;
      expect(empty.statusDetail, '正在准备音频回环…');
      expect(empty.statusTitle, '正在连接系统音频');
    });
  });
}
