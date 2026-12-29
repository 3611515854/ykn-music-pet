import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/pet_settings.dart';

/// Everything persisted between launches.
class StoredAppData {
  const StoredAppData({
    this.initialized = false,
    this.settings = PetSettings.defaults,
    this.anchorX,
    this.anchorY,
  });

  /// Whether the first-run settings window has been shown at least once.
  final bool initialized;

  final PetSettings settings;

  /// Screen-space coordinates (logical px) of the pet's feet anchor.
  final double? anchorX;
  final double? anchorY;

  StoredAppData copyWith({
    bool? initialized,
    PetSettings? settings,
    double? anchorX,
    double? anchorY,
  }) {
    return StoredAppData(
      initialized: initialized ?? this.initialized,
      settings: settings ?? this.settings,
      anchorX: anchorX ?? this.anchorX,
      anchorY: anchorY ?? this.anchorY,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'version': 1,
      'initialized': initialized,
      'settings': settings.toJson(),
      'anchor': <String, dynamic>{
        'x': anchorX,
        'y': anchorY,
      },
    };
  }
}

/// Reads and writes the JSON state file and owns the avatars directory.
class SettingsStore {
  SettingsStore._(this.rootDir)
      : file = File(p.join(rootDir.path, 'settings.json')),
        avatarsDir = Directory(p.join(rootDir.path, 'avatars'));

  final Directory rootDir;
  final File file;
  final Directory avatarsDir;

  static Future<SettingsStore> open() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'state'));
    await dir.create(recursive: true);
    return SettingsStore._(dir);
  }

  /// Useful for tests.
  static SettingsStore forTesting(Directory rootDir) => SettingsStore._(rootDir);

  Future<StoredAppData> load() async {
    try {
      if (!await file.exists()) {
        return const StoredAppData();
      }
      final text = await file.readAsString();
      final decoded = jsonDecode(text);
      if (decoded is! Map) return const StoredAppData();
      final map = decoded.cast<String, dynamic>();
      final settingsMap = map['settings'];
      var settings = settingsMap is Map
          ? PetSettings.fromJson(settingsMap.cast<String, dynamic>())
          : PetSettings.defaults;

      // Drop references to custom avatars that no longer exist on disk.
      if (settings.hasCustomAvatar) {
        final avatarFile = File(settings.customAvatarPath!);
        if (!await avatarFile.exists()) {
          settings = settings.copyWith(
            customAvatarPath: null,
            avatarAspect: PetSettings.builtinAspectRatio,
          );
        }
      }

      double? readAnchor(String key) {
        final anchor = map['anchor'];
        if (anchor is Map && anchor[key] is num) {
          final value = (anchor[key] as num).toDouble();
          return value.isFinite ? value : null;
        }
        return null;
      }

      return StoredAppData(
        initialized: map['initialized'] == true,
        settings: settings,
        anchorX: readAnchor('x'),
        anchorY: readAnchor('y'),
      );
    } catch (_) {
      return const StoredAppData();
    }
  }

  Future<void> save(StoredAppData data) async {
    await rootDir.create(recursive: true);
    final text = jsonEncode(data.toJson());
    final temp = File('${file.path}.tmp');
    try {
      await temp.writeAsString(text, flush: true);
      try {
        await temp.rename(file.path);
      } on FileSystemException {
        await file.writeAsString(text, flush: true);
        if (await temp.exists()) {
          await temp.delete();
        }
      }
    } catch (_) {
      // Persistence failures should never crash the pet.
    }
  }

  /// Removes avatar files that are no longer referenced.
  Future<void> cleanupOrphanAvatars(String? activeCustomPath) async {
    try {
      if (!await avatarsDir.exists()) return;
      final active = activeCustomPath == null
          ? null
          : p.canonicalize(File(activeCustomPath).absolute.path).toLowerCase();
      await for (final entity in avatarsDir.list()) {
        if (entity is! File) continue;
        final canonical = p.canonicalize(entity.absolute.path).toLowerCase();
        if (active != null && canonical == active) continue;
        try {
          await entity.delete();
        } catch (_) {
          // Ignore files that are temporarily locked.
        }
      }
    } catch (_) {
      // Ignore cleanup errors.
    }
  }
}
