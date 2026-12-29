import 'dart:math' as math;
import 'dart:ui';

import '../models/pet_settings.dart';

/// Pure layout math for the pet window so it can be unit tested.
class PetGeometry {
  PetGeometry._();

  /// Extra room reserved around the resting character for growth, bounce and
  /// sway. Keeps the native window size fixed while singing.
  static const double reserveFactor = 1.40;

  /// Maximum visual scale of the character relative to its resting size.
  static const double maxScale = 1.36;

  /// Gap between the bottom of the window and the character's feet.
  static const double bottomPadding = 6.0;

  /// Width added to the pet window while the quick-action rail is open.
  static const double railExtraWidth = 112.0;

  static double effectiveAspect(PetSettings settings) {
    if (!settings.hasCustomAvatar) return PetSettings.builtinAspectRatio;
    return settings.avatarAspect.clamp(kMinAspect, kMaxAspect).toDouble();
  }

  /// Fixed logical window size for the pet, excluding any open rail.
  static Size windowSize(PetSettings settings) {
    final aspect = effectiveAspect(settings);
    final rawWidth = settings.petSize * aspect * reserveFactor;
    final rawHeight = settings.petSize * reserveFactor + bottomPadding;
    return Size(
      math.max(rawWidth.ceilToDouble(), 48.0),
      rawHeight.ceilToDouble(),
    );
  }

  static const double kMinAspect = 0.15;
  static const double kMaxAspect = 3.0;

  /// Default resting spot: near the bottom-right corner of the work area.
  static Offset defaultAnchor(Rect visible) {
    final marginX = math.min(72.0, visible.width * 0.12);
    return Offset(visible.right - marginX, visible.bottom - 20.0);
  }

  /// Keeps the whole window inside [visible] while preserving the feet anchor
  /// as closely as possible.
  static Offset clampAnchor(Offset anchor, Size windowSize, Rect visible) {
    double x;
    if (windowSize.width >= visible.width) {
      x = visible.center.dx;
    } else {
      final half = windowSize.width / 2;
      x = anchor.dx.clamp(visible.left + half, visible.right - half).toDouble();
    }

    double y;
    if (windowSize.height >= visible.height) {
      y = visible.bottom;
    } else {
      y = anchor.dy
          .clamp(visible.top + windowSize.height, visible.bottom)
          .toDouble();
    }
    return Offset(x, y);
  }

  /// Window top-left for an anchor at the feet (bottom center of the window).
  static Offset topLeftForAnchor(Offset anchor, Size windowSize) {
    return Offset(anchor.dx - windowSize.width / 2, anchor.dy - windowSize.height);
  }

  /// Picks the display containing [point], or the closest one.
  static Rect displayForPoint(Offset point, List<Rect> visibleRects) {
    if (visibleRects.isEmpty) {
      return const Rect.fromLTWH(0, 0, 1920, 1040);
    }
    for (final rect in visibleRects) {
      if (rect.contains(point)) return rect;
    }
    var best = visibleRects.first;
    var bestDistance = double.infinity;
    for (final rect in visibleRects) {
      final dx = math.max(
        math.max(rect.left - point.dx, 0.0),
        point.dx - rect.right,
      );
      final dy = math.max(
        math.max(rect.top - point.dy, 0.0),
        point.dy - rect.bottom,
      );
      final distance = dx * dx + dy * dy;
      if (distance < bestDistance) {
        bestDistance = distance;
        best = rect;
      }
    }
    return best;
  }
}

/// Result of expanding the pet window to show the quick-action rail.
class RailPlan {
  const RailPlan({
    required this.sideLeft,
    required this.windowRect,
    required this.baseLeft,
    required this.extraWidth,
  });

  /// Whether the rail sits to the left of the character.
  final bool sideLeft;

  /// New bounds of the whole pet window (base area + rail).
  final Rect windowRect;

  /// Left coordinate of the resting/pet area inside the expanded window.
  final double baseLeft;

  final double extraWidth;
}

/// Plans how the window grows for the rail, shifting it horizontally if needed
/// so the extra strip fits on screen.
RailPlan planRail({
  required Offset anchor,
  required Size baseSize,
  required Rect visible,
  double extraWidth = PetGeometry.railExtraWidth,
}) {
  final baseTopLeft = PetGeometry.topLeftForAnchor(anchor, baseSize);
  final baseLeft = baseTopLeft.dx;
  final top = baseTopLeft.dy;

  final roomRight = visible.right - (baseLeft + baseSize.width);
  final roomLeft = baseLeft - visible.left;
  final deficitRight = math.max(0.0, extraWidth - roomRight);
  final deficitLeft = math.max(0.0, extraWidth - roomLeft);

  bool sideLeft;
  double expandedLeft;
  if (deficitRight <= 0) {
    sideLeft = false;
    expandedLeft = baseLeft;
  } else if (deficitLeft <= 0) {
    sideLeft = true;
    expandedLeft = baseLeft - extraWidth;
  } else if (deficitRight <= deficitLeft) {
    sideLeft = false;
    expandedLeft = baseLeft - deficitRight;
  } else {
    sideLeft = true;
    expandedLeft = baseLeft - extraWidth + deficitLeft;
  }

  final totalWidth = baseSize.width + extraWidth;
  if (totalWidth >= visible.width) {
    expandedLeft = visible.left;
  } else {
    expandedLeft = expandedLeft
        .clamp(visible.left, visible.right - totalWidth)
        .toDouble();
  }

  final windowRect = Rect.fromLTWH(expandedLeft, top, totalWidth, baseSize.height);
  final actualBaseLeft = sideLeft ? expandedLeft + extraWidth : expandedLeft;
  return RailPlan(
    sideLeft: sideLeft,
    windowRect: windowRect,
    baseLeft: actualBaseLeft,
    extraWidth: extraWidth,
  );
}
