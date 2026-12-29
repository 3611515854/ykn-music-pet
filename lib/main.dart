import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';

import 'services/settings_store.dart';
import 'state/pet_controller.dart';
import 'state/settings_controller.dart';
import 'theme/app_theme.dart';
import 'ui/pet/pet_view.dart';
import 'ui/settings/settings_window.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  if (args.isNotEmpty && args.first == 'multi_window') {
    // Sub-windows spawned by desktop_multi_window receive
    // ["multi_window", windowId, argument].
    final String rawArgument = args.length > 2 ? args[2] : '';
    String type = '';
    bool welcome = false;
    try {
      final dynamic decoded = jsonDecode(rawArgument);
      if (decoded is Map) {
        type = decoded['type'] is String ? decoded['type'] as String : '';
        welcome = decoded['welcome'] == true;
      }
    } catch (_) {
      // Ignore malformed arguments; unknown sub-windows stay hidden.
    }

    if (type == 'settings') {
      await _runSettingsWindow(welcome: welcome);
      return;
    }
    runApp(const SizedBox.shrink());
    return;
  }

  await _runPetWindow();
}

Future<void> _runPetWindow() async {
  await windowManager.ensureInitialized();

  final SettingsStore store = await SettingsStore.open();
  final StoredAppData initial = await store.load();

  List<Display> displays = <Display>[];
  Display primary = const Display(id: 'primary', size: Size(1920, 1080));
  try {
    displays = await screenRetriever.getAllDisplays();
  } catch (_) {
    displays = <Display>[];
  }
  try {
    primary = await screenRetriever.getPrimaryDisplay();
  } catch (_) {
    // Keep the fallback display.
  }
  if (displays.isEmpty) displays = <Display>[primary];

  final PetController controller = PetController(
    store: store,
    initialData: initial,
    displays: displays,
    primaryDisplay: primary,
  );

  // Configure the transparent, frameless, always-on-top window before the
  // first frame so the native window never flashes a white rectangle.
  await controller.prepareWindow();

  runApp(PetApp(controller: controller));

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(controller.start());
  });
}

Future<void> _runSettingsWindow({required bool welcome}) async {
  await windowManager.ensureInitialized();

  final SettingsStore store = await SettingsStore.open();
  final SettingsController controller = SettingsController(
    store: store,
    welcome: welcome,
  );

  await windowManager.waitUntilReadyToShow(
    const WindowOptions(
      size: Size(1020, 700),
      minimumSize: Size(940, 620),
      center: true,
      backgroundColor: AppColors.canvas,
      titleBarStyle: TitleBarStyle.hidden,
      title: '凑友希那 · 音乐桌宠 — 设置',
    ),
  );

  // Intercept the native close request before the window becomes visible so
  // the main window can be notified and forget this settings window.
  try {
    await windowManager.setPreventClose(true);
  } catch (_) {}

  runApp(SettingsApp(controller: controller));

  WidgetsBinding.instance.addPostFrameCallback((_) async {
    final Future<void> initFuture = controller.init();
    try {
      await windowManager.show();
      await windowManager.focus();
    } catch (_) {}
    await initFuture;
  });
}
