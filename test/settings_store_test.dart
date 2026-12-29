import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:ykn_music_pet/models/pet_settings.dart';
import 'package:ykn_music_pet/services/settings_store.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('ykn_store_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('missing file returns defaults', () async {
    final store = SettingsStore.forTesting(tempDir);
    final data = await store.load();
    expect(data.initialized, isFalse);
    expect(data.settings, PetSettings.defaults);
    expect(data.anchorX, isNull);
    expect(data.anchorY, isNull);
  });

  test('save and load round trip', () async {
    final store = SettingsStore.forTesting(tempDir);
    await store.avatarsDir.create(recursive: true);
    final avatar = File(p.join(store.avatarsDir.path, 'avatar_1.png'));
    await avatar.writeAsBytes(<int>[1, 2, 3, 4]);

    final data = StoredAppData(
      initialized: true,
      settings: PetSettings(
        petSize: 360,
        lockPosition: true,
        mousePassthrough: true,
        sensitivity: 1.4,
        customAvatarPath: avatar.path,
        avatarAspect: 0.8,
      ),
      anchorX: 1024.5,
      anchorY: 700.25,
    );
    await store.save(data);

    final loaded = await store.load();
    expect(loaded.initialized, isTrue);
    expect(loaded.settings, data.settings);
    expect(loaded.anchorX, 1024.5);
    expect(loaded.anchorY, 700.25);
  });

  test('corrupted json falls back to defaults', () async {
    final store = SettingsStore.forTesting(tempDir);
    await store.file.writeAsString('{not valid json');
    final data = await store.load();
    expect(data.initialized, isFalse);
    expect(data.settings, PetSettings.defaults);
  });

  test('missing custom avatar file is dropped on load', () async {
    final store = SettingsStore.forTesting(tempDir);
    final missingPath = p.join(tempDir.path, 'avatars', 'gone.png');
    await store.save(
      StoredAppData(
        initialized: true,
        settings: PetSettings(
          customAvatarPath: missingPath,
          avatarAspect: 0.7,
        ),
      ),
    );
    final loaded = await store.load();
    expect(loaded.initialized, isTrue);
    expect(loaded.settings.hasCustomAvatar, isFalse);
    expect(loaded.settings.customAvatarPath, isNull);
    expect(loaded.settings.avatarAspect, PetSettings.builtinAspectRatio);
  });

  test('cleanupOrphanAvatars keeps only the referenced file', () async {
    final store = SettingsStore.forTesting(tempDir);
    await store.avatarsDir.create(recursive: true);
    final keep = File(p.join(store.avatarsDir.path, 'avatar_keep.png'));
    final orphan = File(p.join(store.avatarsDir.path, 'avatar_old.png'));
    final nested = File(p.join(store.avatarsDir.path, 'notes.txt'));
    await keep.writeAsBytes(<int>[1]);
    await orphan.writeAsBytes(<int>[2]);
    await nested.writeAsString('x');

    await store.cleanupOrphanAvatars(keep.path);
    expect(await keep.exists(), isTrue);
    expect(await orphan.exists(), isFalse);
    expect(await nested.exists(), isFalse);

    await store.cleanupOrphanAvatars(null);
    expect(await keep.exists(), isFalse);
  });

  test('cleanupOrphanAvatars tolerates a missing directory', () async {
    final store = SettingsStore.forTesting(tempDir);
    await store.cleanupOrphanAvatars(null);
  });
}
