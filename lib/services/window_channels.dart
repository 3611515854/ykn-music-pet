import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/services.dart';

/// Runner-level lifecycle channel of the main window (handled in C++).
///
/// `quit` terminates the process immediately without waiting for CRT exit
/// handlers, which is noticeably faster while the settings engine is alive.
const MethodChannel lifecycleChannel = MethodChannel('ykn_pet/lifecycle');

/// Main (pet) window registers the handler; the settings window invokes it.
const WindowMethodChannel settingsToPetChannel = WindowMethodChannel(
  'ykn_pet/settings_to_pet',
  mode: ChannelMode.unidirectional,
);

/// Settings window registers the handler; the main (pet) window invokes it.
const WindowMethodChannel petToSettingsChannel = WindowMethodChannel(
  'ykn_pet/pet_to_settings',
  mode: ChannelMode.unidirectional,
);
