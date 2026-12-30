import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import '../../models/pet_settings.dart';
import '../../state/pet_controller.dart';
import '../../state/pet_geometry.dart';
import '../../theme/app_theme.dart';
import 'pet_rail.dart';

/// Root widget of the transparent pet window.
class PetApp extends StatelessWidget {
  const PetApp({super.key, required this.controller});

  final PetController controller;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PetController>.value(
      value: controller,
      child: MaterialApp(
        title: '凑友希那 · 音乐桌宠',
        debugShowCheckedModeBanner: false,
        theme: buildPetTheme(),
        home: const PetView(),
      ),
    );
  }
}

class PetView extends StatefulWidget {
  const PetView({super.key});

  @override
  State<PetView> createState() => _PetViewState();
}

class _PetViewState extends State<PetView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late PetController _controller;
  Duration _lastElapsed = Duration.zero;

  final ValueNotifier<double> _scale = ValueNotifier<double>(1.0);

  double _vocal = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller = context.read<PetController>();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scale.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final double dt =
        ((elapsed - _lastElapsed).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    _lastElapsed = elapsed;
    if (dt <= 0 || !mounted) return;

    final metrics = _controller.audio.value;
    final settings = _controller.settings;

    final double rawTarget = metrics.playing
        ? (metrics.vocal * settings.sensitivity).clamp(0.0, 1.0).toDouble()
        : 0.0;
    final double target =
        rawTarget <= 0 ? 0.0 : math.pow(rawTarget, 0.85).toDouble();

    final double vocalTau = target > _vocal ? 0.055 : 0.19;
    _vocal += (target - _vocal) * (1 - math.exp(-dt / vocalTau));
    if (!metrics.playing && _vocal < 0.002) _vocal = 0;

    // Vocal-driven scaling around the feet is the only motion effect.
    _scale.value = 1.0 + (PetGeometry.maxScale - 1.0) * _vocal;
  }

  void _openSettingsFromRail() {
    final controller = _controller;
    unawaited(() async {
      await controller.closeRail();
      await controller.openSettings();
    }());
  }

  void _handlePassthroughTap() {
    final controller = _controller;
    unawaited(() async {
      final next = !controller.settings.mousePassthrough;
      await controller.closeRail();
      await controller.setMousePassthrough(next);
    }());
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PetController>();
    final settings = controller.settings;
    final railOpen = controller.railOpen;

    return Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double totalWidth = constraints.maxWidth;
          final double totalHeight = constraints.maxHeight;
          final double extra = railOpen ? PetGeometry.railExtraWidth : 0.0;
          final double baseWidth = math.max(1.0, totalWidth - extra);
          final bool railOnLeft = railOpen && controller.railSideLeft;
          final double baseLeft = railOnLeft ? extra : 0.0;

          return Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              // Full-window pointer surface: drag, right-click rail, dismiss.
              Positioned.fill(
                child: MouseRegion(
                  cursor: settings.lockPosition
                      ? SystemMouseCursors.basic
                      : SystemMouseCursors.grab,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: railOpen ? () => unawaited(controller.closeRail()) : null,
                    onSecondaryTapUp: (_) => unawaited(controller.toggleRail()),
                    onPanStart: (_) {
                      if (!settings.lockPosition) {
                        unawaited(controller.beginDrag());
                      }
                    },
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              // Character and effects (never intercepts pointer events).
              Positioned(
                left: baseLeft,
                top: 0,
                width: baseWidth,
                height: totalHeight,
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _scale,
                    builder: (BuildContext context, Widget? child) {
                      return PetActor(
                        scale: _scale.value,
                        settings: settings,
                      );
                    },
                  ),
                ),
              ),
              if (railOpen)
                Positioned(
                  left: railOnLeft ? 0 : baseWidth,
                  top: 0,
                  width: extra,
                  height: totalHeight,
                  child: PetRail(
                    sideLeft: railOnLeft,
                    settings: settings,
                    onSettings: _openSettingsFromRail,
                    onToggleLock: () =>
                        unawaited(controller.toggleLockPosition()),
                    onTogglePassthrough: _handlePassthroughTap,
                    onDismiss: () => unawaited(controller.closeRail()),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class PetActor extends StatelessWidget {
  const PetActor({
    super.key,
    required this.scale,
    required this.settings,
  });

  final double scale;
  final PetSettings settings;

  Widget _buildAvatar() {
    final Widget builtin = Image.asset(
      PetSettings.builtinAvatarAsset,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
    final String? path = settings.customAvatarPath;
    if (path == null || path.trim().isEmpty) return builtin;
    final File file = File(path);
    if (!file.existsSync()) return builtin;
    return Image.file(
      file,
      key: ValueKey<String>(path),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
          builtin,
    );
  }

  @override
  Widget build(BuildContext context) {
    final double petSize = settings.petSize.toDouble();
    final double aspect = PetGeometry.effectiveAspect(settings);
    final double charWidth = petSize * aspect;
    final double charHeight = petSize;
    final Widget avatar = _buildAvatar();

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: <Widget>[
        // Character anchored at the feet: only scales with the vocal level.
        Padding(
          padding: const EdgeInsets.only(bottom: PetGeometry.bottomPadding),
          child: Transform.scale(
            scale: scale,
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: charWidth,
              height: charHeight,
              child: avatar,
            ),
          ),
        ),
      ],
    );
  }
}
