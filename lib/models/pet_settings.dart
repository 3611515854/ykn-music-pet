import 'package:flutter/foundation.dart';

const Object _unset = Object();

/// User-configurable settings for the desktop pet.
@immutable
class PetSettings {
  const PetSettings({
    this.petSize = defaultPetSize,
    this.lockPosition = false,
    this.mousePassthrough = false,
    this.sensitivity = defaultSensitivity,
    this.customAvatarPath,
    this.avatarAspect = builtinAspectRatio,
  });

  static const int minPetSize = 140;
  static const int maxPetSize = 420;
  static const int defaultPetSize = 240;

  static const double minSensitivity = 0.5;
  static const double maxSensitivity = 2.0;
  static const double defaultSensitivity = 1.0;

  static const String builtinAvatarAsset = 'assets/images/ykn_pico.png';
  static const double builtinAspectRatio = 718 / 1290;

  /// Nominal on-screen height of the character in logical pixels (at rest).
  final int petSize;

  /// When true the pet can no longer be dragged.
  final bool lockPosition;

  /// When true mouse events pass through the pet window.
  final bool mousePassthrough;

  /// Multiplier for how strongly the pet reacts to detected vocals.
  final double sensitivity;

  /// Absolute path to a processed custom avatar, or null for the built-in one.
  final String? customAvatarPath;

  /// Width / height of the currently selected avatar (tightly cropped).
  final double avatarAspect;

  static const PetSettings defaults = PetSettings();

  bool get hasCustomAvatar =>
      customAvatarPath != null && customAvatarPath!.trim().isNotEmpty;

  /// Prefer a visible property for UI bindings.
  bool get isCustomAvatar => hasCustomAvatar;

  String get avatarName => hasCustomAvatar ? '自定义形象' : '默认形象';

  static int clampPetSize(int value) =>
      value.clamp(minPetSize, maxPetSize).toInt();

  static double clampSensitivity(double value) =>
      value.clamp(minSensitivity, maxSensitivity).toDouble();

  factory PetSettings.fromJson(Map<String, dynamic> json) {
    final rawSize = json['petSize'];
    final rawSensitivity = json['sensitivity'];
    final rawPath = json['customAvatarPath'];
    final rawAspect = json['avatarAspect'];

    final size = clampPetSize(
      rawSize is num ? rawSize.round() : defaultPetSize,
    );
    final sensitivity = clampSensitivity(
      rawSensitivity is num ? rawSensitivity.toDouble() : defaultSensitivity,
    );
    String? customPath;
    if (rawPath is String && rawPath.trim().isNotEmpty) {
      customPath = rawPath.trim();
    }

    double aspect = builtinAspectRatio;
    if (customPath != null && rawAspect is num) {
      final parsed = rawAspect.toDouble();
      if (parsed.isFinite && parsed >= 0.15 && parsed <= 3.0) {
        aspect = parsed;
      }
    }

    return PetSettings(
      petSize: size,
      lockPosition: json['lockPosition'] == true,
      mousePassthrough: json['mousePassthrough'] == true,
      sensitivity: sensitivity,
      customAvatarPath: customPath,
      avatarAspect: customPath == null ? builtinAspectRatio : aspect,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'petSize': petSize,
      'lockPosition': lockPosition,
      'mousePassthrough': mousePassthrough,
      'sensitivity': sensitivity,
      'customAvatarPath': customAvatarPath,
      'avatarAspect': avatarAspect,
    };
  }

  PetSettings copyWith({
    int? petSize,
    bool? lockPosition,
    bool? mousePassthrough,
    double? sensitivity,
    Object? customAvatarPath = _unset,
    double? avatarAspect,
  }) {
    final nextPath = identical(customAvatarPath, _unset)
        ? this.customAvatarPath
        : customAvatarPath as String?;
    final nextHasCustom = nextPath != null && nextPath.trim().isNotEmpty;
    return PetSettings(
      petSize: clampPetSize(petSize ?? this.petSize),
      lockPosition: lockPosition ?? this.lockPosition,
      mousePassthrough: mousePassthrough ?? this.mousePassthrough,
      sensitivity: clampSensitivity(sensitivity ?? this.sensitivity),
      customAvatarPath: nextHasCustom ? nextPath.trim() : null,
      avatarAspect: nextHasCustom
          ? (avatarAspect ?? this.avatarAspect)
          : builtinAspectRatio,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PetSettings &&
        other.petSize == petSize &&
        other.lockPosition == lockPosition &&
        other.mousePassthrough == mousePassthrough &&
        other.sensitivity == sensitivity &&
        other.customAvatarPath == customAvatarPath &&
        other.avatarAspect == avatarAspect;
  }

  @override
  int get hashCode => Object.hash(
        petSize,
        lockPosition,
        mousePassthrough,
        sensitivity,
        customAvatarPath,
        avatarAspect,
      );

  @override
  String toString() {
    return 'PetSettings(petSize: $petSize, lockPosition: $lockPosition, '
        'mousePassthrough: $mousePassthrough, sensitivity: $sensitivity, '
        'customAvatarPath: $customAvatarPath, avatarAspect: $avatarAspect)';
  }
}
