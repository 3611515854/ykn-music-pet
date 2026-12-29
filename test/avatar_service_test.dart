import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:ykn_music_pet/services/avatar_service.dart';

const int _opaque = 255;

Uint8List _makePng(
  int width,
  int height, {
  required void Function(img.Image image) draw,
  bool withAlpha = true,
}) {
  final image = img.Image(
    width: width,
    height: height,
    numChannels: withAlpha ? 4 : 3,
  );
  img.fill(
    image,
    color: withAlpha ? img.ColorRgba8(0, 0, 0, 0) : img.ColorRgb8(230, 230, 230),
  );
  draw(image);
  return Uint8List.fromList(img.encodePng(image));
}

Uint8List _validPng() {
  return _makePng(400, 400, draw: (img.Image image) {
    img.fillRect(
      image,
      x1: 120,
      y1: 60,
      x2: 280,
      y2: 330,
      color: img.ColorRgba8(120, 90, 160, _opaque),
    );
  });
}

Uint8List _pngHeaderOnly(int width, int height) {
  final data = ByteData(33);
  const signature = <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  for (var i = 0; i < signature.length; i++) {
    data.setUint8(i, signature[i]);
  }
  data.setUint32(8, 13);
  // "IHDR"
  data.setUint8(12, 0x49);
  data.setUint8(13, 0x48);
  data.setUint8(14, 0x44);
  data.setUint8(15, 0x52);
  data.setUint32(16, width);
  data.setUint32(20, height);
  return data.buffer.asUint8List();
}

Matcher _throwsValidation(String fragment) {
  return throwsA(
    isA<AvatarValidationException>().having(
      (AvatarValidationException e) => e.message,
      'message',
      contains(fragment),
    ),
  );
}

void main() {
  group('processAvatarPng accepts valid avatars', () {
    test('crops transparent borders and returns measured aspect', () {
      final result = processAvatarPng(_validPng());

      // Subject bbox: 161 x 271, padding = round(271 * 0.025) = 7.
      expect(result.width, 175);
      expect(result.height, 285);
      expect(result.aspect, closeTo(175 / 285, 1e-9));
      expect(result.pngBytes.length, lessThan(20 * 1024 * 1024));

      final decoded = img.decodePng(result.pngBytes)!;
      expect(decoded.width, 175);
      expect(decoded.height, 285);
      final rgba = decoded.convert(format: img.Format.uint8, numChannels: 4);
      final pixels = rgba.getBytes(order: img.ChannelOrder.rgba);
      int alphaAt(int x, int y) => pixels[(y * rgba.width + x) * 4 + 3];
      // Padding corners stay transparent while the body is opaque.
      expect(alphaAt(0, 0), 0);
      expect(alphaAt(rgba.width - 1, rgba.height - 1), 0);
      expect(alphaAt(rgba.width ~/ 2, rgba.height ~/ 2), _opaque);
    });

    test('downscales oversized avatars to a 1600 px long side', () {
      final png = _makePng(1800, 1800, draw: (img.Image image) {
        img.fillRect(
          image,
          x1: 400,
          y1: 50,
          x2: 1400,
          y2: 1750,
          color: img.ColorRgba8(200, 150, 90, _opaque),
        );
      });
      final result = processAvatarPng(png);
      expect(result.height, 1600);
      expect(result.width, lessThan(1100));
      expect(result.width, greaterThan(900));
      expect(result.aspect, closeTo(result.width / result.height, 1e-9));
      final decoded = img.decodePng(result.pngBytes)!;
      expect(decoded.height, 1600);
      expect(decoded.width, result.width);
    });

    test('processAvatarBytes wraps success in a result map', () {
      final map = processAvatarBytes(_validPng());
      expect(map['ok'], isTrue);
      expect(map['bytes'], isA<Uint8List>());
      expect(map['width'], 175);
      expect(map['height'], 285);
      expect(map['aspect'], isA<double>());
    });
  });

  group('processAvatarPng rejects invalid files with friendly messages', () {
    test('empty file', () {
      expect(() => processAvatarPng(Uint8List(0)), _throwsValidation('空的'));
    });

    test('not a PNG', () {
      final bytes = Uint8List.fromList(
        List<int>.filled(64, 0x41),
      );
      expect(() => processAvatarPng(bytes), _throwsValidation('仅支持 PNG'));
    });

    test('oversized file', () {
      final bytes = Uint8List(kMaxAvatarBytes + 1);
      bytes.setRange(0, 8, <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      expect(() => processAvatarPng(bytes), _throwsValidation('20 MB'));
    });

    test('dimensions below 256', () {
      final png = _makePng(200, 200, draw: (img.Image image) {
        img.fillRect(
          image,
          x1: 50,
          y1: 20,
          x2: 150,
          y2: 180,
          color: img.ColorRgba8(10, 10, 10, _opaque),
        );
      });
      expect(() => processAvatarPng(png), _throwsValidation('256×256'));
    });

    test('dimensions above 6000 are rejected before decoding', () {
      expect(
        () => processAvatarPng(_pngHeaderOnly(7000, 300)),
        _throwsValidation('6000×6000'),
      );
      expect(
        () => processAvatarPng(_pngHeaderOnly(300, 7000)),
        _throwsValidation('6000×6000'),
      );
    });

    test('corrupted PNG payload', () {
      final bytes = Uint8List(64);
      bytes.setRange(0, 8, <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
      final data = ByteData.sublistView(bytes);
      data.setUint32(16, 300);
      data.setUint32(20, 300);
      expect(() => processAvatarPng(bytes), _throwsValidation('无法解析'));
    });

    test('opaque image without transparency', () {
      final png = _makePng(
        300,
        300,
        withAlpha: false,
        draw: (img.Image image) {
          img.fill(image, color: img.ColorRgb8(40, 80, 120));
        },
      );
      expect(() => processAvatarPng(png), _throwsValidation('四个角'));
    });

    test('transparent pixels take less than 8 percent', () {
      final png = _makePng(512, 512, draw: (img.Image image) {
        img.fillRect(
          image,
          x1: 10,
          y1: 10,
          x2: 501,
          y2: 501,
          color: img.ColorRgba8(30, 60, 90, _opaque),
        );
      });
      expect(() => processAvatarPng(png), _throwsValidation('透明区域太少'));
    });

    test('completely transparent image', () {
      final png = _makePng(300, 300, draw: (img.Image image) {});
      expect(() => processAvatarPng(png), _throwsValidation('完全是透明的'));
    });

    test('subject shorter than 128 pixels', () {
      final png = _makePng(512, 512, draw: (img.Image image) {
        img.fillRect(
          image,
          x1: 250,
          y1: 250,
          x2: 262,
          y2: 262,
          color: img.ColorRgba8(30, 60, 90, _opaque),
        );
      });
      expect(() => processAvatarPng(png), _throwsValidation('主体太小'));
    });

    test('subject wider than the 3.0 aspect limit', () {
      final png = _makePng(1200, 400, draw: (img.Image image) {
        img.fillRect(
          image,
          x1: 10,
          y1: 130,
          x2: 1190,
          y2: 269,
          color: img.ColorRgba8(30, 60, 90, _opaque),
        );
      });
      expect(() => processAvatarPng(png), _throwsValidation('宽高比例'));
    });

    test('processAvatarBytes reports errors as data', () {
      final map = processAvatarBytes(Uint8List.fromList(<int>[1, 2, 3]));
      expect(map['ok'], isFalse);
      expect(map['error'], isA<String>());
      expect(map['bytes'], isNull);
    });
  });
}
