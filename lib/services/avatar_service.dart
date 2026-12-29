import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// A validation or processing problem that can be shown to the user verbatim.
class AvatarValidationException implements Exception {
  const AvatarValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Result of validating, trimming and re-encoding a custom avatar.
class ProcessedAvatar {
  const ProcessedAvatar({
    required this.pngBytes,
    required this.width,
    required this.height,
    required this.aspect,
  });

  final Uint8List pngBytes;
  final int width;
  final int height;
  final double aspect;
}

const int kMaxAvatarBytes = 20 * 1024 * 1024;
const int kMinAvatarSide = 256;
const int kMaxAvatarSide = 6000;
const int kMinSubjectHeight = 128;
const double kMinAvatarAspect = 0.2;
const double kMaxAvatarAspect = 3.0;
const double kMinTransparentRatio = 0.08;
const int kMaxOutputAvatarSide = 1600;

const List<int> _pngSignature = <int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
];

/// Validates raw PNG bytes and returns a tightly cropped, transparent PNG.
///
/// Throws [AvatarValidationException] when the image does not satisfy the
/// custom-avatar requirements.
ProcessedAvatar processAvatarPng(Uint8List bytes) {
  if (bytes.isEmpty) {
    throw const AvatarValidationException('文件是空的，请重新选择 PNG 图片。');
  }
  if (bytes.length > kMaxAvatarBytes) {
    throw const AvatarValidationException('图片文件超过 20 MB，请压缩后再上传。');
  }
  if (bytes.length < 33) {
    throw const AvatarValidationException('这不是有效的 PNG 图片，请重新选择。');
  }
  for (var i = 0; i < _pngSignature.length; i++) {
    if (bytes[i] != _pngSignature[i]) {
      throw const AvatarValidationException('仅支持 PNG 格式，请选择一张透明背景的 PNG 图片。');
    }
  }

  final header = ByteData.sublistView(bytes);
  final width = header.getUint32(16);
  final height = header.getUint32(20);
  if (width < kMinAvatarSide || height < kMinAvatarSide) {
    throw AvatarValidationException(
      '图片尺寸至少需要 256×256 像素（当前为 $width×$height）。',
    );
  }
  if (width > kMaxAvatarSide || height > kMaxAvatarSide) {
    throw AvatarValidationException(
      '图片尺寸不能超过 6000×6000 像素（当前为 $width×$height）。',
    );
  }

  img.Image? decoded;
  try {
    decoded = img.decodePng(bytes, frame: 0);
  } catch (_) {
    decoded = null;
  }
  if (decoded == null) {
    throw const AvatarValidationException('无法解析这张 PNG 图片，请确认文件没有损坏。');
  }

  // Flatten to 8-bit RGBA so palette-based PNGs keep their transparency and
  // non-alpha PNGs become fully opaque (and are then rejected below).
  final rgba = decoded.convert(format: img.Format.uint8, numChannels: 4);
  final pixels = rgba.getBytes(order: img.ChannelOrder.rgba);
  final pixelWidth = rgba.width;
  final pixelHeight = rgba.height;
  final totalPixels = pixelWidth * pixelHeight;
  if (pixels.length < totalPixels * 4 || totalPixels <= 0) {
    throw const AvatarValidationException('无法读取图片像素，请更换文件后重试。');
  }

  final cornerSize = (math.min(pixelWidth, pixelHeight) * 0.01)
      .round()
      .clamp(2, 16)
      .toInt();
  final cornersTransparent =
      _isPatchTransparent(pixels, pixelWidth, pixelHeight, 0, 0, cornerSize) &&
      _isPatchTransparent(
        pixels,
        pixelWidth,
        pixelHeight,
        pixelWidth - cornerSize,
        0,
        cornerSize,
      ) &&
      _isPatchTransparent(
        pixels,
        pixelWidth,
        pixelHeight,
        0,
        pixelHeight - cornerSize,
        cornerSize,
      ) &&
      _isPatchTransparent(
        pixels,
        pixelWidth,
        pixelHeight,
        pixelWidth - cornerSize,
        pixelHeight - cornerSize,
        cornerSize,
      );
  if (!cornersTransparent) {
    throw const AvatarValidationException(
      '图片的四个角需要是透明的，请上传已经去除背景的透明 PNG。',
    );
  }

  var transparentPixels = 0;
  var opaquePixels = 0;
  var minX = pixelWidth;
  var minY = pixelHeight;
  var maxX = -1;
  var maxY = -1;
  for (var y = 0; y < pixelHeight; y++) {
    final rowStart = y * pixelWidth * 4;
    for (var x = 0; x < pixelWidth; x++) {
      final alpha = pixels[rowStart + x * 4 + 3];
      if (alpha < 16) {
        transparentPixels++;
      }
      if (alpha > 8) {
        opaquePixels++;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }

  if (opaquePixels == 0 || maxX < minX || maxY < minY) {
    throw const AvatarValidationException('图片内容完全是透明的，请更换一张角色图片。');
  }
  if (transparentPixels / totalPixels < kMinTransparentRatio) {
    throw const AvatarValidationException(
      '图片的透明区域太少，请上传没有背景底色的透明 PNG，而不是带背景的图片。',
    );
  }

  final subjectWidth = maxX - minX + 1;
  final subjectHeight = maxY - minY + 1;
  if (subjectHeight < kMinSubjectHeight) {
    throw const AvatarValidationException(
      '角色主体太小（高度不足 128 像素），请使用更清晰、主体更完整的图片。',
    );
  }
  final subjectAspect = subjectWidth / subjectHeight;
  if (subjectAspect < kMinAvatarAspect || subjectAspect > kMaxAvatarAspect) {
    throw AvatarValidationException(
      '角色宽高比例约为 ${subjectAspect.toStringAsFixed(2)}:1，请上传宽高比例在 0.2–3.0 之间的角色图片。',
    );
  }

  final padding = math.max(
    4,
    (math.max(subjectWidth, subjectHeight) * 0.025).round(),
  );
  final cropX = math.max(0, minX - padding);
  final cropY = math.max(0, minY - padding);
  final cropRight = math.min(pixelWidth, maxX + 1 + padding);
  final cropBottom = math.min(pixelHeight, maxY + 1 + padding);
  final cropWidth = cropRight - cropX;
  final cropHeight = cropBottom - cropY;
  if (cropWidth <= 0 || cropHeight <= 0) {
    throw const AvatarValidationException('无法裁剪图片主体，请更换文件后重试。');
  }

  var output = img.copyCrop(
    rgba,
    x: cropX,
    y: cropY,
    width: cropWidth,
    height: cropHeight,
  );

  final longestSide = math.max(output.width, output.height);
  if (longestSide > kMaxOutputAvatarSide) {
    final scale = kMaxOutputAvatarSide / longestSide;
    output = img.copyResize(
      output,
      width: math.max(1, (output.width * scale).round()),
      height: math.max(1, (output.height * scale).round()),
      interpolation: img.Interpolation.cubic,
    );
  }

  final encoded = img.encodePng(output, level: 6);
  return ProcessedAvatar(
    pngBytes: Uint8List.fromList(encoded),
    width: output.width,
    height: output.height,
    aspect: output.width / output.height,
  );
}

/// Isolate-friendly wrapper for [processAvatarPng].
Map<String, Object?> processAvatarBytes(Uint8List bytes) {
  try {
    final result = processAvatarPng(bytes);
    return <String, Object?>{
      'ok': true,
      'bytes': result.pngBytes,
      'width': result.width,
      'height': result.height,
      'aspect': result.aspect,
    };
  } on AvatarValidationException catch (error) {
    return <String, Object?>{'ok': false, 'error': error.message};
  } catch (_) {
    return <String, Object?>{
      'ok': false,
      'error': '处理图片时出现意外错误，请更换一张 PNG 图片后重试。',
    };
  }
}

bool _isPatchTransparent(
  Uint8List pixels,
  int width,
  int height,
  int startX,
  int startY,
  int size,
) {
  for (var y = startY; y < startY + size && y < height; y++) {
    for (var x = startX; x < startX + size && x < width; x++) {
      if (x < 0 || y < 0) continue;
      final alpha = pixels[(y * width + x) * 4 + 3];
      if (alpha >= 32) return false;
    }
  }
  return true;
}
