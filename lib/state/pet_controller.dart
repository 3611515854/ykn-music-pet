import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import '../models/audio_metrics.dart';
import '../models/pet_settings.dart';
import '../services/audio_service.dart';
import '../services/settings_store.dart';
import '../services/window_channels.dart';
import 'pet_geometry.dart';

/// Owns the pet window, its persisted state, the audio stream and the tray.
class PetController extends ChangeNotifier with WindowListener, TrayListener {
  PetController({
    required this.store,
    required StoredAppData initialData,
    required List<Display> displays,
    required Display primaryDisplay,
  })  : _stored = initialData,
        _displays = displays,
        _primaryDisplay = primaryDisplay,
        _settings = initialData.settings {
    _baseSize = PetGeometry.windowSize(_settings);
    _anchor = _resolveInitialAnchor();
  }

  final SettingsStore store;
  final List<Display> _displays;
  final Display _primaryDisplay;
  final AudioService _audioService = AudioService();

  /// Latest native audio metrics (updated ~30 times per second).
  final ValueNotifier<AudioMetrics> audio =
      ValueNotifier<AudioMetrics>(AudioMetrics.empty);

  StoredAppData _stored;
  PetSettings _settings;
  late Size _baseSize;
  late Offset _anchor;

  bool _railOpen = false;
  bool _railSideLeft = false;
  bool _disposed = false;
  bool _exiting = false;
  bool _initialized = false;
  bool _firstRunPending = false;
  bool _openingSettings = false;
  bool _pollBusy = false;
  bool _trayListenerAdded = false;
  WindowController? _settingsWindow;
  StreamSubscription<void>? _windowsSubscription;
  Timer? _audioTimer;
  Timer? _saveTimer;
  Future<void> _saveChain = Future<void>.value();
  Future<void> _windowOp = Future<void>.value();
  DateTime _lastAudioPush = DateTime.fromMillisecondsSinceEpoch(0);
  String _lastAudioSignature = '';

  PetSettings get settings => _settings;
  Size get baseWindowSize => _baseSize;
  Offset get anchor => _anchor;
  bool get railOpen => _railOpen;
  bool get railSideLeft => _railSideLeft;
  AudioMetrics get currentAudio => audio.value;
  bool get isFirstRunPending => _firstRunPending;

  Rect _visibleRect(Display display) {
    final position = display.visiblePosition ?? Offset.zero;
    final size = display.visibleSize ?? display.size;
    return position & size;
  }

  List<Rect> get _visibleRects =>
      _displays.map(_visibleRect).toList(growable: false);

  Rect get _primaryVisible => _visibleRect(_primaryDisplay);

  Rect get _anchorDisplay => PetGeometry.displayForPoint(
        _anchor,
        _visibleRects,
      );

  Offset _resolveInitialAnchor() {
    final savedX = _stored.anchorX;
    final savedY = _stored.anchorY;
    if (savedX != null && savedY != null) {
      final saved = Offset(savedX, savedY);
      final rect = PetGeometry.displayForPoint(saved, _visibleRects);
      return PetGeometry.clampAnchor(saved, _baseSize, rect);
    }
    return PetGeometry.clampAnchor(
      PetGeometry.defaultAnchor(_primaryVisible),
      _baseSize,
      _primaryVisible,
    );
  }

  /// Configures the native window before Flutter renders the first frame.
  Future<void> prepareWindow() async {
    final topLeft = PetGeometry.topLeftForAnchor(_anchor, _baseSize);
    await windowManager.waitUntilReadyToShow(
      WindowOptions(
        title: '凑友希那 · 音乐桌宠',
        size: _baseSize,
        backgroundColor: const Color(0x00000000),
        skipTaskbar: true,
        alwaysOnTop: true,
      ),
    );
    await windowManager.setAsFrameless();
    await windowManager.setHasShadow(false);
    await windowManager.setBounds(topLeft & _baseSize);
    if (_settings.mousePassthrough) {
      await windowManager.setIgnoreMouseEvents(true);
    }
  }

  /// Called from the first frame callback once the UI is mounted.
  Future<void> start() async {
    if (_initialized || _disposed) return;
    _initialized = true;

    windowManager.addListener(this);
    _windowsSubscription = onWindowsChanged.listen((_) {
      unawaited(_refreshSettingsWindow());
    });
    try {
      await settingsToPetChannel.setMethodCallHandler(_handleSettingsCall);
    } catch (_) {
      // Cross-window channel is only needed for the settings window.
    }

    await _initTray();

    await _audioService.start();
    _audioTimer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      _pollAudio();
    });
    _pollAudio();

    if (!_stored.initialized) {
      _stored = _stored.copyWith(initialized: true);
      _firstRunPending = true;
      await _persistNow();
      await openSettings();
    }
  }

  Future<void> _initTray() async {
    try {
      if (!_trayListenerAdded) {
        trayManager.addListener(this);
        _trayListenerAdded = true;
      }
      await trayManager.setIcon('assets/icons/tray_icon.ico');
      await trayManager.setToolTip('凑友希那 · 音乐桌宠');
      await _updateTrayMenu();
    } catch (_) {
      // The tray is a convenience; the pet keeps working without it.
    }
  }

  Future<void> _updateTrayMenu() async {
    if (!_trayListenerAdded) return;
    try {
      await trayManager.setContextMenu(
        Menu(
          items: <MenuItem>[
            MenuItem(key: 'open_settings', label: '打开设置'),
            MenuItem.separator(),
            MenuItem.checkbox(
              key: 'lock_position',
              label: '固定位置',
              checked: _settings.lockPosition,
            ),
            MenuItem.checkbox(
              key: 'mouse_passthrough',
              label: '鼠标穿透',
              checked: _settings.mousePassthrough,
            ),
            MenuItem.separator(),
            MenuItem(key: 'exit', label: '退出'),
          ],
        ),
      );
    } catch (_) {
      // Ignore tray update failures.
    }
  }

  // ---------------------------------------------------------------------------
  // Audio polling & status
  // ---------------------------------------------------------------------------

  void _pollAudio() {
    if (_pollBusy || _disposed) return;
    _pollBusy = true;
    _audioService.getMetrics().then((metrics) {
      _pollBusy = false;
      if (_disposed) return;
      audio.value = metrics;
      _maybePushAudio(metrics);
    }, onError: (Object _) {
      _pollBusy = false;
    });
  }

  void _maybePushAudio(AudioMetrics metrics) {
    if (_settingsWindow == null) return;
    final now = DateTime.now();
    final signature =
        '${metrics.ready}|${metrics.playing}|${metrics.device}|${metrics.error}|${metrics.sampleRate}';
    final statusChanged = signature != _lastAudioSignature;
    if (!statusChanged &&
        now.difference(_lastAudioPush) < const Duration(milliseconds: 100)) {
      return;
    }
    _lastAudioSignature = signature;
    _lastAudioPush = now;
    unawaited(_pushToSettings('audioStatus', metrics.toJson()));
  }

  // ---------------------------------------------------------------------------
  // Settings updates
  // ---------------------------------------------------------------------------

  Future<void> _applySettings(PetSettings next, {String origin = 'other'}) async {
    final previous = _settings;
    final changed = previous != next;
    if (changed) {
      _settings = next;
      _stored = _stored.copyWith(settings: next);
      notifyListeners();
      _scheduleSave();
      if (previous.lockPosition != next.lockPosition ||
          previous.mousePassthrough != next.mousePassthrough) {
        unawaited(_updateTrayMenu());
      }
      if (previous.customAvatarPath != next.customAvatarPath) {
        unawaited(store.cleanupOrphanAvatars(next.customAvatarPath));
      }
      unawaited(_pushToSettings('settingsChanged', next.toJson()));
    }

    _windowOp = _windowOp.then((_) async {
      if (_disposed) return;
      await _applyWindowChanges(previous: previous, next: next);
    }).catchError((Object _) {});
    await _windowOp;
  }

  Future<void> _applyWindowChanges({
    required PetSettings previous,
    required PetSettings next,
  }) async {
    if (previous == next || _disposed) return;

    final geometryChanged = previous.petSize != next.petSize ||
        previous.customAvatarPath != next.customAvatarPath ||
        (previous.avatarAspect - next.avatarAspect).abs() > 1.0e-6;
    final passthroughChanged =
        previous.mousePassthrough != next.mousePassthrough;

    if (geometryChanged) {
      if (_railOpen) {
        await _collapseRailInternal();
      }
      final newBase = PetGeometry.windowSize(next);
      _baseSize = newBase;
      final displayRect = PetGeometry.displayForPoint(_anchor, _visibleRects);
      _anchor = PetGeometry.clampAnchor(_anchor, newBase, displayRect);
      final topLeft = PetGeometry.topLeftForAnchor(_anchor, newBase);
      try {
        await windowManager.setBounds(topLeft & newBase);
      } catch (_) {}
      _stored = _stored.copyWith(anchorX: _anchor.dx, anchorY: _anchor.dy);
      _scheduleSave();
    }

    if (passthroughChanged) {
      if (next.mousePassthrough && _railOpen) {
        await _collapseRailInternal();
      }
      try {
        await windowManager.setIgnoreMouseEvents(next.mousePassthrough);
      } catch (_) {}
    }
  }

  Future<dynamic> _handleSettingsCall(MethodCall call) async {
    switch (call.method) {
      case 'getSnapshot':
        final bool firstRun = _firstRunPending;
        _firstRunPending = false;
        return <String, dynamic>{
          'settings': _settings.toJson(),
          'audio': audio.value.toJson(),
          'firstRun': firstRun,
        };
      case 'updateSettings':
        final args = call.arguments;
        if (args is Map && args['settings'] is Map) {
          final next = PetSettings.fromJson(
            Map<String, dynamic>.from(args['settings'] as Map),
          );
          await _applySettings(next, origin: 'settings');
          return <String, dynamic>{
            'ok': true,
            'settings': _settings.toJson(),
          };
        }
        throw PlatformException(
          code: 'bad_arguments',
          message: '无效的设置数据',
        );
      case 'settingsClosing':
        _settingsWindow = null;
        _lastAudioSignature = '';
        return true;
      default:
        throw MissingPluginException('未知方法：${call.method}');
    }
  }

  Future<void> _pushToSettings(String method, Object? arguments) async {
    if (_settingsWindow == null) return;
    try {
      await petToSettingsChannel.invokeMethod<dynamic>(method, arguments);
    } catch (_) {
      // The settings window may still be starting or already gone.
    }
  }

  // ---------------------------------------------------------------------------
  // Rail, dragging and window events
  // ---------------------------------------------------------------------------

  Future<void> toggleRail() async {
    if (_railOpen) {
      await closeRail();
    } else {
      await openRail();
    }
  }

  Future<void> openRail() async {
    if (_railOpen || _settings.mousePassthrough || _disposed) return;
    final visible = _anchorDisplay;
    final plan = planRail(
      anchor: _anchor,
      baseSize: _baseSize,
      visible: visible,
      extraWidth: PetGeometry.railExtraWidth,
    );
    _railOpen = true;
    _railSideLeft = plan.sideLeft;
    notifyListeners();
    try {
      await windowManager.setBounds(plan.windowRect);
    } catch (_) {}
  }

  Future<void> closeRail() async {
    if (!_railOpen) return;
    await _collapseRailInternal();
  }

  Future<void> _collapseRailInternal() async {
    if (!_railOpen) return;
    _railOpen = false;
    if (!_disposed) notifyListeners();
    final topLeft = PetGeometry.topLeftForAnchor(_anchor, _baseSize);
    try {
      await windowManager.setBounds(topLeft & _baseSize);
    } catch (_) {}
  }

  Future<void> toggleLockPosition() async {
    await _applySettings(
      _settings.copyWith(lockPosition: !_settings.lockPosition),
      origin: 'rail',
    );
  }

  Future<void> setMousePassthrough(bool value) async {
    if (_settings.mousePassthrough == value) return;
    await _applySettings(
      _settings.copyWith(mousePassthrough: value),
      origin: 'rail',
    );
  }

  Future<void> beginDrag() async {
    if (_settings.lockPosition || _disposed) return;
    if (_railOpen) {
      await closeRail();
    }
    try {
      await windowManager.startDragging();
    } catch (_) {}
  }

  Future<void> _syncAnchorFromWindow() async {
    if (_railOpen || _disposed) return;
    try {
      final position = await windowManager.getPosition();
      final rawAnchor = Offset(
        position.dx + _baseSize.width / 2,
        position.dy + _baseSize.height,
      );
      final displayRect = PetGeometry.displayForPoint(rawAnchor, _visibleRects);
      final clamped = PetGeometry.clampAnchor(rawAnchor, _baseSize, displayRect);
      _anchor = clamped;
      final topLeft = PetGeometry.topLeftForAnchor(_anchor, _baseSize);
      if ((topLeft - position).distance > 0.75) {
        await windowManager.setBounds(topLeft & _baseSize);
      }
      _stored = _stored.copyWith(anchorX: _anchor.dx, anchorY: _anchor.dy);
      _scheduleSave();
      if (!_disposed) notifyListeners();
    } catch (_) {}
  }

  @override
  void onWindowBlur() {
    if (_railOpen) unawaited(closeRail());
  }

  @override
  void onWindowMoved() {
    unawaited(_syncAnchorFromWindow());
  }

  // ---------------------------------------------------------------------------
  // Tray callbacks
  // ---------------------------------------------------------------------------

  @override
  void onTrayIconMouseDown() {
    unawaited(openSettings());
  }

  @override
  void onTrayIconRightMouseDown() {
    // ignore: deprecated_member_use
    unawaited(trayManager.popUpContextMenu(bringAppToFront: true));
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    if (menuItem.type == 'checkbox') {
      menuItem.checked = !(menuItem.checked ?? false);
    }
    switch (menuItem.key) {
      case 'open_settings':
        unawaited(openSettings());
        break;
      case 'lock_position':
        unawaited(
          _applySettings(
            _settings.copyWith(lockPosition: !_settings.lockPosition),
            origin: 'tray',
          ),
        );
        break;
      case 'mouse_passthrough':
        unawaited(
          _applySettings(
            _settings.copyWith(mousePassthrough: !_settings.mousePassthrough),
            origin: 'tray',
          ),
        );
        break;
      case 'exit':
        unawaited(exitApp());
        break;
    }
  }

  // ---------------------------------------------------------------------------
  // Settings window lifecycle
  // ---------------------------------------------------------------------------

  Future<void> openSettings() async {
    if (_disposed || _exiting) return;

    final existing = _settingsWindow;
    if (existing != null) {
      var focused = false;
      try {
        final result = await petToSettingsChannel.invokeMethod<bool>('focus');
        focused = result == true;
      } catch (_) {
        focused = false;
      }
      if (focused) return;
      await _refreshSettingsWindow();
      if (_settingsWindow != null) return;
    }

    if (_openingSettings) return;
    _openingSettings = true;
    try {
      final welcome = _firstRunPending;
      final controller = await WindowController.create(
        WindowConfiguration(
          arguments: jsonEncode(<String, dynamic>{
            'type': 'settings',
            if (welcome) 'welcome': true,
          }),
          hiddenAtLaunch: true,
        ),
      );
      _settingsWindow = controller;
    } catch (_) {
      // If the window could not be created, keep the welcome flag for later.
    } finally {
      _openingSettings = false;
    }
  }

  Future<void> _refreshSettingsWindow() async {
    final current = _settingsWindow;
    if (current == null || _disposed) return;
    try {
      final all = await WindowController.getAll();
      final exists = all.any((c) => c.windowId == current.windowId);
      if (!exists && identical(_settingsWindow, current)) {
        _settingsWindow = null;
        _lastAudioSignature = '';
      }
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Persistence & shutdown
  // ---------------------------------------------------------------------------

  void _scheduleSave({Duration delay = const Duration(milliseconds: 280)}) {
    if (_disposed) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(delay, () {
      _saveTimer = null;
      unawaited(_persistNow());
    });
  }

  Future<void> _persistNow() {
    _saveTimer?.cancel();
    _saveTimer = null;
    if (_disposed) return Future<void>.value();
    _stored = _stored.copyWith(
      settings: _settings,
      anchorX: _anchor.dx,
      anchorY: _anchor.dy,
    );
    final snapshot = _stored;
    _saveChain = _saveChain.then((_) => store.save(snapshot)).catchError(
      (Object _) {},
    );
    return _saveChain;
  }

  Future<void> exitApp() async {
    if (_exiting) return;
    _exiting = true;
    _audioTimer?.cancel();
    if (_trayListenerAdded) {
      trayManager.removeListener(this);
      _trayListenerAdded = false;
    }
    await _audioService.stop();
    await _persistNow();
    try {
      await trayManager.destroy();
    } catch (_) {}
    _disposed = true;
    // State is flushed and the tray icon is gone: let the native runner end
    // the process right away instead of stalling inside dart:io's exit().
    try {
      await lifecycleChannel.invokeMethod<bool>('quit');
    } catch (_) {}
    exit(0);
  }

  @override
  void dispose() {
    if (_disposed) {
      super.dispose();
      return;
    }
    _disposed = true;
    _initialized = false;
    _audioTimer?.cancel();
    _saveTimer?.cancel();
    unawaited(_windowsSubscription?.cancel());
    windowManager.removeListener(this);
    if (_trayListenerAdded) {
      trayManager.removeListener(this);
      _trayListenerAdded = false;
    }
    audio.dispose();
    super.dispose();
  }
}
