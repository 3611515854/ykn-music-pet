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

@immutable
class PetPose {
  const PetPose({
    required this.scale,
    required this.angle,
    required this.bounce,
    required this.glow,
    required this.vocal,
    required this.bass,
    required this.playing,
    required this.time,
  });

  final double scale;
  final double angle;
  final double bounce;
  final double glow;
  final double vocal;
  final double bass;
  final bool playing;
  final double time;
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

  final ValueNotifier<PetPose> _pose = ValueNotifier<PetPose>(
    const PetPose(
      scale: 1,
      angle: 0,
      bounce: 0,
      glow: 0,
      vocal: 0,
      bass: 0,
      playing: false,
      time: 0,
    ),
  );

  double _time = 0;
  double _vocal = 0;
  double _bass = 0;
  double _level = 0;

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
    _pose.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final double dt =
        ((elapsed - _lastElapsed).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    _lastElapsed = elapsed;
    if (dt <= 0 || !mounted) return;

    _time += dt;
    final metrics = _controller.audio.value;
    final settings = _controller.settings;

    final double rawTarget = metrics.playing
        ? (metrics.vocal * settings.sensitivity).clamp(0.0, 1.0).toDouble()
        : 0.0;
    final double target =
        rawTarget <= 0 ? 0.0 : math.pow(rawTarget, 0.85).toDouble();

    final double vocalTau = target > _vocal ? 0.055 : 0.19;
    _vocal += (target - _vocal) * (1 - math.exp(-dt / vocalTau));
    _bass += (metrics.bass.clamp(0.0, 1.0) - _bass) *
        (1 - math.exp(-dt / 0.12));
    _level += (metrics.level.clamp(0.0, 1.0) - _level) *
        (1 - math.exp(-dt / 0.10));
    if (!metrics.playing && _vocal < 0.002) _vocal = 0;

    final double petSize = settings.petSize.toDouble();

    // Gentle idle breathing that yields to the singing motion.
    final double idleBreath =
        math.sin(_time * 2 * math.pi / 3.8) * 0.010 * (1 - 0.55 * _vocal);
    final double scale = 1.0 + (PetGeometry.maxScale - 1.0) * _vocal + idleBreath;

    // Soft bobbing while singing, never lifting the feet too far.
    final double bounceWave =
        0.5 + 0.5 * math.sin(_time * 2 * math.pi * 2.15 - math.pi / 2);
    final double bounce = petSize * 0.020 * _vocal * bounceWave;

    // Small rocking sway plus a slow idle drift.
    final double sway =
        math.sin(_time * 1.65) * 0.012 * (0.30 + 0.70 * _vocal) +
            math.sin(_time * 0.55 + 1.2) * 0.004;

    final double glow =
        (_vocal * (0.55 + 0.45 * _level) + _bass * 0.14).clamp(0.0, 1.0);

    _pose.value = PetPose(
      scale: scale,
      angle: sway,
      bounce: bounce,
      glow: glow,
      vocal: _vocal,
      bass: _bass,
      playing: metrics.playing,
      time: _time,
    );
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
                    animation: _pose,
                    builder: (BuildContext context, Widget? child) {
                      return PetActor(
                        pose: _pose.value,
                        settings: settings,
                        baseWidth: baseWidth,
                        baseHeight: totalHeight,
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
    required this.pose,
    required this.settings,
    required this.baseWidth,
    required this.baseHeight,
  });

  final PetPose pose;
  final PetSettings settings;
  final double baseWidth;
  final double baseHeight;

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

    final double glowWidth = math.min(baseWidth, 320.0);
    final double glowHeight = math.min(baseHeight, 320.0);
    final double shadowWidth = charWidth * (0.56 + 0.04 * pose.vocal);

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: <Widget>[
        // Warm singing aura.
        Positioned(
          bottom: PetGeometry.bottomPadding - glowHeight * 0.32,
          child: Opacity(
            opacity: (pose.glow * 0.9).clamp(0.0, 1.0),
            child: SizedBox(
              width: glowWidth,
              height: glowHeight,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0, 0.28),
                    radius: 0.62,
                    colors: <Color>[
                      Color(0x70EACB86),
                      Color(0x38C7B5E8),
                      Color(0x00C7B5E8),
                    ],
                    stops: <double>[0.0, 0.46, 1.0],
                  ),
                ),
              ),
            ),
          ),
        ),
        // Floating music notes.
        Positioned.fill(
          child: CustomPaint(
            painter: MusicNotesPainter(
              time: pose.time,
              intensity: pose.vocal,
              playing: pose.playing,
            ),
          ),
        ),
        // Grounding shadow beneath the feet.
        Positioned(
          bottom: PetGeometry.bottomPadding - 4,
          child: Container(
            width: shadowWidth,
            height: 8,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.all(
                Radius.elliptical(shadowWidth / 2, 4),
              ),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x3A2A2338),
                  blurRadius: 7,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
        ),
        // Character anchored at the feet: scales, sways and bobs around them.
        Padding(
          padding: const EdgeInsets.only(bottom: PetGeometry.bottomPadding),
          child: Transform.translate(
            offset: Offset(0, -pose.bounce),
            child: Transform.rotate(
              angle: pose.angle,
              alignment: Alignment.bottomCenter,
              child: Transform.scale(
                scale: pose.scale,
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: charWidth,
                  height: charHeight,
                  child: avatar,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NoteSpec {
  const _NoteSpec(this.speed, this.offset, this.side, this.spread, this.drift,
      this.gold, this.scale);

  final double speed;
  final double offset;
  final double side;
  final double spread;
  final double drift;
  final bool gold;
  final double scale;
}

class MusicNotesPainter extends CustomPainter {
  const MusicNotesPainter({
    required this.time,
    required this.intensity,
    required this.playing,
  });

  final double time;
  final double intensity;
  final bool playing;

  static const List<_NoteSpec> _notes = <_NoteSpec>[
    _NoteSpec(0.36, 0.00, -1.0, 0.23, 7.0, false, 1.00),
    _NoteSpec(0.30, 0.27, 1.0, 0.20, 5.0, true, 0.86),
    _NoteSpec(0.26, 0.52, -1.0, 0.15, 9.0, true, 0.78),
    _NoteSpec(0.34, 0.71, 1.0, 0.26, 6.0, false, 0.94),
    _NoteSpec(0.22, 0.86, 1.0, 0.10, 4.0, false, 0.70),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final double amount = playing ? intensity.clamp(0.0, 1.0) : 0.0;
    if (amount <= 0.03 || size.isEmpty) return;

    final double baseY = size.height * 0.80;
    for (final _NoteSpec spec in _notes) {
      final double phase = (time * spec.speed + spec.offset) % 1.0;
      if (phase <= 0.02 || phase >= 0.98) continue;
      final double fade = math.sin(math.pi * phase);
      final double alpha = (amount * fade * 0.92).clamp(0.0, 1.0);
      if (alpha <= 0.02) continue;

      final double x = size.width *
              (0.5 +
                  spec.side *
                      (spec.spread +
                          0.04 * math.sin(time * 1.3 + spec.offset * 10))) +
          math.sin(phase * math.pi * 2 + spec.offset * 6) * spec.drift;
      final double y = baseY - phase * size.height * 0.62;
      final Color color =
          (spec.gold ? AppColors.gold : AppColors.lavenderMid).withValues(
        alpha: alpha,
      );
      _drawNote(canvas, Offset(x, y), spec.scale * (0.85 + phase * 0.35), color);
    }
  }

  void _drawNote(Canvas canvas, Offset center, double scale, Color color) {
    final Paint fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final Paint stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.save();
    canvas.rotate(-0.38);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: 9.2 * scale,
        height: 6.6 * scale,
      ),
      fill,
    );
    canvas.restore();
    canvas.drawPath(
      Path()
        ..moveTo(3.6 * scale, -1.2 * scale)
        ..lineTo(3.6 * scale, -21.0 * scale),
      stroke,
    );
    canvas.drawPath(
      Path()
        ..moveTo(3.6 * scale, -21.0 * scale)
        ..quadraticBezierTo(12.4 * scale, -18.4 * scale, 10.4 * scale, -9.4 * scale),
      stroke,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant MusicNotesPainter oldDelegate) {
    return oldDelegate.time != time ||
        oldDelegate.intensity != intensity ||
        oldDelegate.playing != playing;
  }
}
