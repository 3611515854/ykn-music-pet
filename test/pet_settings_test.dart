import 'package:flutter_test/flutter_test.dart';
import 'package:ykn_music_pet/models/pet_settings.dart';

void main() {
  group('PetSettings', () {
    test('defaults are sane', () {
      const s = PetSettings.defaults;
      expect(s.petSize, 240);
      expect(s.lockPosition, isFalse);
      expect(s.mousePassthrough, isFalse);
      expect(s.sensitivity, 1.0);
      expect(s.customAvatarPath, isNull);
      expect(s.hasCustomAvatar, isFalse);
      expect(s.avatarAspect, PetSettings.builtinAspectRatio);
    });

    test('json round trip keeps every field', () {
      const original = PetSettings(
        petSize: 320,
        lockPosition: true,
        mousePassthrough: true,
        sensitivity: 1.6,
        customAvatarPath: r'C:\avatars\a.png',
        avatarAspect: 0.75,
      );
      final restored = PetSettings.fromJson(original.toJson());
      expect(restored, original);
      expect(restored.hashCode, original.hashCode);
    });

    test('fromJson clamps and sanitises invalid values', () {
      final s = PetSettings.fromJson(<String, dynamic>{
        'petSize': 9999,
        'sensitivity': 0.1,
        'lockPosition': 'yes',
        'customAvatarPath': '   ',
        'avatarAspect': 99.0,
      });
      expect(s.petSize, PetSettings.maxPetSize);
      expect(s.sensitivity, PetSettings.minSensitivity);
      expect(s.lockPosition, isFalse);
      expect(s.customAvatarPath, isNull);
      expect(s.avatarAspect, PetSettings.builtinAspectRatio);

      final low = PetSettings.fromJson(<String, dynamic>{
        'petSize': 1,
        'sensitivity': 12.0,
      });
      expect(low.petSize, PetSettings.minPetSize);
      expect(low.sensitivity, PetSettings.maxSensitivity);
    });

    test('custom path with invalid aspect falls back to built-in aspect', () {
      final s = PetSettings.fromJson(<String, dynamic>{
        'customAvatarPath': r'C:\avatars\a.png',
        'avatarAspect': 0.01,
      });
      expect(s.customAvatarPath, r'C:\avatars\a.png');
      expect(s.avatarAspect, PetSettings.builtinAspectRatio);
    });

    test('copyWith can clear the custom avatar and resets aspect', () {
      const custom = PetSettings(
        customAvatarPath: r'C:\avatars\a.png',
        avatarAspect: 0.6,
      );
      final cleared = custom.copyWith(customAvatarPath: null);
      expect(cleared.hasCustomAvatar, isFalse);
      expect(cleared.customAvatarPath, isNull);
      expect(cleared.avatarAspect, PetSettings.builtinAspectRatio);

      final untouched = custom.copyWith(petSize: 200);
      expect(untouched.customAvatarPath, custom.customAvatarPath);
      expect(untouched.avatarAspect, custom.avatarAspect);
      expect(untouched.petSize, 200);
    });

    test('copyWith clamps size and sensitivity', () {
      final s = PetSettings.defaults.copyWith(petSize: 500, sensitivity: 9);
      expect(s.petSize, PetSettings.maxPetSize);
      expect(s.sensitivity, PetSettings.maxSensitivity);
    });
  });
}
