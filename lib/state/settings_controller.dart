import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';

import '../models/audio_metrics.dart';
import '../models/pet_settings.dart';
import '../services/avatar_service.dart';
import '../services/settings_store.dart';
import '../services/window_channels.dart';

/// State and actions of the settings window.
class SettingsController extends ChangeNotifier with WindowListener {
  SettingsController({required this.store, this.welcome = false});

  final SettingsStore store;

  PetSettings settings = PetSettings.defaults;
  AudioMetrics audio = AudioMetrics.empty;

  bool welcome;
  bool loading = true;
  String? loadError;

  bool saving = false;
  bool saveError = false;
  DateTime? savedAt;

  bool avatarBusy = false;
  String? avatarError;
  String? avatarNotice;

  int _updateSeq = 0;
  int _pendingUpdates = 0;
  bool _closing = false;
  bool _disposed = false;

  Future<void> init() async {
    windowManager.addListener(this);
    try {
      await windowManager.setPreventClose(true);
    } catch (_) {}
    try {
      await petToSettingsChannel.setMethodCallHandler(_handlePetCall);
    } catch (_) {}
    await _loadSnapshot();
  }

  Future<void> _loadSnapshot() async {
    if (_disposed) return;
    loading = true;
    loadError = null;
    notifyListeners();

    for (var attempt = 0; attempt < 8; attempt++) {
      try {
        final response =
            await settingsToPetChannel.invokeMethod<dynamic>('getSnapshot');
        if (response is Map) {
          final rawSettings = response['settings'];
          if (rawSettings is Map) {
            settings = PetSettings.fromJson(
              Map<String, dynamic>.from(rawSettings),
            );
          }
          audio = AudioMetrics.fromMap(response['audio']);
          if (response['firstRun'] == true) welcome = true;
          loading = false;
          loadError = null;
          notifyListeners();
          return;
        }
      } catch (_) {
        // Main window may still be starting; retry shortly.
      }
      await Future<void>.delayed(const Duration(milliseconds: 150));
      if (_disposed) return;
    }
    loading = false;
    loadError = '无法连接到桌宠主窗口。请关闭此窗口后，从桌宠右键快捷按钮或系统托盘重新打开设置。';
    notifyListeners();
  }

  Future<void> retryLoad() => _loadSnapshot();

  Future<dynamic> _handlePetCall(MethodCall call) async {
    switch (call.method) {
      case 'audioStatus':
        audio = AudioMetrics.fromMap(call.arguments);
        if (!_disposed) notifyListeners();
        return true;
      case 'settingsChanged':
        if (_pendingUpdates > 0) return true;
        if (call.arguments is Map) {
          final next = PetSettings.fromJson(
            Map<String, dynamic>.from(call.arguments as Map),
          );
          if (next != settings) {
            settings = next;
            if (!_disposed) notifyListeners();
          }
        }
        return true;
      case 'focus':
        try {
          await windowManager.show();
          await windowManager.focus();
          return true;
        } catch (_) {
          return false;
        }
      default:
        return false;
    }
  }

  void dismissWelcome() {
    if (!welcome) return;
    welcome = false;
    notifyListeners();
  }

  Future<void> updateSettings(PetSettings next) async {
    if (_disposed) return;
    if (next == settings) return;

    settings = next;
    _updateSeq++;
    final seq = _updateSeq;
    _pendingUpdates++;
    saving = true;
    saveError = false;
    notifyListeners();

    try {
      final response = await settingsToPetChannel.invokeMethod<dynamic>(
        'updateSettings',
        <String, dynamic>{'settings': next.toJson()},
      );
      PetSettings confirmed = next;
      if (response is Map && response['settings'] is Map) {
        confirmed = PetSettings.fromJson(
          Map<String, dynamic>.from(response['settings'] as Map),
        );
      }
      if (seq == _updateSeq && !_disposed) {
        settings = confirmed;
      }
    } catch (_) {
      if (seq == _updateSeq) saveError = true;
    } finally {
      _pendingUpdates = _pendingUpdates > 0 ? _pendingUpdates - 1 : 0;
      if (_pendingUpdates == 0) {
        saving = false;
        if (!saveError) savedAt = DateTime.now();
      }
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> pickAvatar() async {
    if (avatarBusy || _disposed) return;
    avatarError = null;
    avatarNotice = null;
    notifyListeners();

    XFile? picked;
    try {
      picked = await openFile(
        acceptedTypeGroups: <XTypeGroup>[
          XTypeGroup(
            label: 'PNG 图片',
            extensions: <String>['png'],
            mimeTypes: <String>['image/png'],
          ),
        ],
      );
    } catch (_) {
      avatarError = '无法打开文件选择窗口，请稍后重试。';
      notifyListeners();
      return;
    }
    if (picked == null || _disposed) return;

    avatarBusy = true;
    notifyListeners();

    try {
      final Uint8List bytes = await picked.readAsBytes();
      final Map<String, Object?> result =
          await compute(processAvatarBytes, bytes);
      if (_disposed) return;

      if (result['ok'] != true) {
        avatarError =
            (result['error'] as String?) ?? '图片校验失败，请更换文件后重试。';
        return;
      }

      final rawBytes = result['bytes'];
      final rawWidth = result['width'];
      final rawHeight = result['height'];
      final rawAspect = result['aspect'];
      if (rawBytes is! Uint8List ||
          rawWidth is! int ||
          rawHeight is! int ||
          rawAspect is! num) {
        avatarError = '处理图片时出现异常，请更换文件后重试。';
        return;
      }

      await store.avatarsDir.create(recursive: true);
      final fileName = 'avatar_${DateTime.now().microsecondsSinceEpoch}.png';
      final outFile = File(p.join(store.avatarsDir.path, fileName));
      await outFile.writeAsBytes(rawBytes, flush: true);
      if (!await outFile.exists()) {
        avatarError = '无法保存图片文件，请检查磁盘空间后重试。';
        return;
      }

      final next = settings.copyWith(
        customAvatarPath: outFile.path,
        avatarAspect: rawAspect.toDouble(),
      );
      await updateSettings(next);
      if (saveError) {
        avatarError = '图片已保存到本机，但同步到桌宠失败，请重新选择图片或稍后重试。';
      } else {
        avatarNotice = '已更新为自定义形象（$rawWidth×$rawHeight）';
      }
    } catch (_) {
      avatarError = '保存图片时出现错误，请检查磁盘空间后重试。';
    } finally {
      if (!_disposed) {
        avatarBusy = false;
        notifyListeners();
      }
    }
  }

  Future<void> restoreDefaultAvatar() async {
    if (avatarBusy || !settings.hasCustomAvatar) return;
    avatarError = null;
    avatarNotice = null;
    await updateSettings(
      settings.copyWith(
        customAvatarPath: null,
        avatarAspect: PetSettings.builtinAspectRatio,
      ),
    );
    if (!saveError) {
      avatarNotice = '已恢复默认形象';
    } else {
      avatarError = '恢复默认形象失败，请稍后重试。';
    }
    if (!_disposed) notifyListeners();
  }

  Future<bool> resetAllSettings() async {
    avatarError = null;
    avatarNotice = null;
    welcome = false;
    await updateSettings(PetSettings.defaults);
    if (saveError) {
      avatarError = '恢复默认设置失败，请稍后重试。';
      if (!_disposed) notifyListeners();
      return false;
    }
    avatarNotice = '已恢复全部默认设置';
    if (!_disposed) notifyListeners();
    return true;
  }

  Future<void> minimizeWindow() async {
    try {
      await windowManager.minimize();
    } catch (_) {}
  }

  @override
  void onWindowClose() {
    unawaited(closeWindow());
  }

  Future<void> closeWindow() async {
    if (_closing) return;
    _closing = true;
    try {
      await settingsToPetChannel.invokeMethod<dynamic>('settingsClosing');
    } catch (_) {}
    try {
      await windowManager.setPreventClose(false);
    } catch (_) {}
    try {
      await windowManager.close();
    } catch (_) {
      try {
        await windowManager.destroy();
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    windowManager.removeListener(this);
    super.dispose();
  }
}
