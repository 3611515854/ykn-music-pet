import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ykn_music_pet/models/pet_settings.dart';
import 'package:ykn_music_pet/state/pet_geometry.dart';

void main() {
  group('PetGeometry', () {
    test('window size reserves room for singing growth', () {
      const settings = PetSettings(petSize: 240);
      final size = PetGeometry.windowSize(settings);
      final expectedWidth =
          (240 * PetSettings.builtinAspectRatio * PetGeometry.reserveFactor)
              .ceilToDouble();
      final expectedHeight =
          (240 * PetGeometry.reserveFactor + PetGeometry.bottomPadding)
              .ceilToDouble();
      expect(size.width, expectedWidth);
      expect(size.height, expectedHeight);
      // The resting character fits inside the reserved window.
      expect(240 * PetSettings.builtinAspectRatio, lessThan(size.width));
      expect(240, lessThan(size.height));
      // The maximally scaled character still fits.
      expect(
        240 * PetGeometry.maxScale + PetGeometry.bottomPadding,
        lessThanOrEqualTo(size.height + 1),
      );
    });

    test('custom avatar uses its own aspect ratio', () {
      final size = PetGeometry.windowSize(
        const PetSettings(
          petSize: 200,
          customAvatarPath: r'C:\a.png',
          avatarAspect: 1.25,
        ),
      );
      expect(
        size.width,
        (200 * 1.25 * PetGeometry.reserveFactor).ceilToDouble(),
      );
      expect(
        size.height,
        (200 * PetGeometry.reserveFactor + PetGeometry.bottomPadding)
            .ceilToDouble(),
      );
    });

    test('default anchor and clamp keep the window on screen', () {
      const visible = Rect.fromLTWH(0, 0, 1920, 1040);
      final size = PetGeometry.windowSize(PetSettings.defaults);
      final anchor = PetGeometry.clampAnchor(
        PetGeometry.defaultAnchor(visible),
        size,
        visible,
      );
      expect(visible.contains(anchor), isTrue);

      final topLeft = PetGeometry.topLeftForAnchor(anchor, size);
      final rect = topLeft & size;
      expect(visible.contains(rect.topLeft), isTrue);
      expect(visible.contains(rect.bottomRight - const Offset(0.01, 0.01)),
          isTrue);

      final clamped = PetGeometry.clampAnchor(
        const Offset(-500, 5000),
        size,
        visible,
      );
      final clampedRect = PetGeometry.topLeftForAnchor(clamped, size) & size;
      expect(clampedRect.left, greaterThanOrEqualTo(visible.left));
      expect(clampedRect.right, lessThanOrEqualTo(visible.right));
      expect(clampedRect.bottom, lessThanOrEqualTo(visible.bottom));
      expect(clampedRect.top, greaterThanOrEqualTo(visible.top));
    });

    test('anchor clamps against secondary displays at negative offsets', () {
      const leftDisplay = Rect.fromLTWH(-1920, 0, 1920, 1040);
      final size = PetGeometry.windowSize(PetSettings.defaults);
      final anchor = PetGeometry.clampAnchor(
        const Offset(-1950, 1060),
        size,
        leftDisplay,
      );
      final rect = PetGeometry.topLeftForAnchor(anchor, size) & size;
      expect(leftDisplay.contains(rect.topLeft), isTrue);
      expect(rect.right, lessThanOrEqualTo(leftDisplay.right));
      expect(rect.bottom, lessThanOrEqualTo(leftDisplay.bottom));
    });

    test('displayForPoint picks the containing display or the closest one', () {
      const a = Rect.fromLTWH(0, 0, 1920, 1040);
      const b = Rect.fromLTWH(1920, 0, 2560, 1400);
      const c = Rect.fromLTWH(-1280, 0, 1280, 1024);
      final rects = <Rect>[a, b, c];
      expect(PetGeometry.displayForPoint(const Offset(100, 100), rects), a);
      expect(PetGeometry.displayForPoint(const Offset(2000, 100), rects), b);
      expect(PetGeometry.displayForPoint(const Offset(-50, 100), rects), c);
      expect(PetGeometry.displayForPoint(const Offset(5000, 1500), rects), b);
      expect(PetGeometry.displayForPoint(const Offset(-5000, 10), rects), c);
      expect(
        PetGeometry.displayForPoint(const Offset(0, 0), <Rect>[]).width,
        1920,
      );
    });
  });

  group('planRail', () {
    const visible = Rect.fromLTWH(0, 0, 1920, 1040);
    const baseSize = Size(200, 340);
    const extra = PetGeometry.railExtraWidth;

    test('prefers the right side when there is room', () {
      const anchor = Offset(600, 900);
      final baseLeft = PetGeometry.topLeftForAnchor(anchor, baseSize).dx;
      final plan = planRail(
        anchor: anchor,
        baseSize: baseSize,
        visible: visible,
        extraWidth: extra,
      );
      expect(plan.sideLeft, isFalse);
      expect(plan.windowRect.left, baseLeft);
      expect(plan.windowRect.width, baseSize.width + extra);
      expect(plan.windowRect.top, 900 - baseSize.height);
      expect(plan.baseLeft, baseLeft);
    });

    test('falls back to the left side when the right edge is close', () {
      // Base window occupies x = 1700..1900, leaving only 20 px on the right.
      const anchor = Offset(1800, 1000);
      final baseLeft = PetGeometry.topLeftForAnchor(anchor, baseSize).dx;
      expect(visible.right - (baseLeft + baseSize.width), lessThan(extra));
      final plan = planRail(
        anchor: anchor,
        baseSize: baseSize,
        visible: visible,
        extraWidth: extra,
      );
      expect(plan.sideLeft, isTrue);
      expect(plan.windowRect.right, closeTo(baseLeft + baseSize.width, 1e-6));
      expect(plan.baseLeft, baseLeft);
      expect(plan.windowRect.left, closeTo(baseLeft - extra, 1e-6));
      expect(plan.windowRect.left, greaterThanOrEqualTo(visible.left));
    });

    test('shifts the window when neither side has full room', () {
      const narrow = Rect.fromLTWH(0, 0, 300, 600);
      const anchor = Offset(150, 580);
      final baseLeft = PetGeometry.topLeftForAnchor(anchor, baseSize).dx;
      expect(baseLeft, 50);
      final plan = planRail(
        anchor: anchor,
        baseSize: baseSize,
        visible: narrow,
        extraWidth: extra,
      );
      expect(plan.windowRect.width, baseSize.width + extra);
      // The rail itself is wider than this tiny display, so the window is
      // pinned to the left edge while the character base stays fully visible.
      expect(plan.windowRect.width, greaterThan(narrow.width));
      expect(plan.windowRect.left, narrow.left);
      // The character base remains fully visible inside the shifted window.
      expect(plan.baseLeft, greaterThanOrEqualTo(narrow.left));
      expect(plan.baseLeft + baseSize.width,
          lessThanOrEqualTo(narrow.right + 1e-6));
      if (plan.sideLeft) {
        expect(plan.baseLeft, plan.windowRect.left + extra);
      } else {
        expect(plan.baseLeft, plan.windowRect.left);
      }
    });

    test('rail window never leaves the visible area at the right edge', () {
      const anchor = Offset(1810, 1000);
      final plan = planRail(
        anchor: anchor,
        baseSize: baseSize,
        visible: visible,
        extraWidth: extra,
      );
      expect(plan.windowRect.left, greaterThanOrEqualTo(visible.left));
      expect(plan.windowRect.right, lessThanOrEqualTo(visible.right));
      expect(plan.windowRect.top, 1000 - baseSize.height);
      expect(plan.sideLeft, isTrue);
    });
  });
}
