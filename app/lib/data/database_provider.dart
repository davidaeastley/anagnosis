import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'interlinear_repository.dart';
import 'progress_repository.dart';

/// Bump this whenever assets/interlinear.db's *content* changes (a new
/// language added, corpus rebuilt, gloss data refreshed, etc.) — it's the
/// only signal that tells an already-installed app it needs to re-copy the
/// bundled asset over its on-device copy below. Forgetting to bump it is the
/// same class of bug the progress-db migration fix addressed: a real
/// existing install would otherwise keep its stale copy forever, silently
/// missing Latin.
const int kInterlinearAssetVersion = 4; // 1 = Hebrew+Greek only; 2 = +Latin; 3 = Latin gloss fix; 4 = Hebrew/Greek gloss fix (Strong's definition, not KJV usage)

/// Same role as [kInterlinearAssetVersion], for assets/lxx.db.
const int kSeptuagintAssetVersion = 1;
const int kDictionariesAssetVersion = 2; // 2 = Hebrew inside Thayer repaired

/// Opens the on-device databases for the real (mobile/desktop) app:
///   - interlinear.db: read-only, bundled as a Flutter asset, copied once to
///     a writable location on first launch (sqflite needs a real file path),
///     and re-copied whenever kInterlinearAssetVersion goes up.
///   - progress.db: local-only review state, created fresh if missing. Never
///     synced anywhere — this is the whole point of "local-only progress".
class DatabaseProvider {
  static Future<InterlinearRepository> openInterlinear() async {
    final db = await _openAsset('interlinear', kInterlinearAssetVersion);
    final septuagint = await _openAsset('lxx', kSeptuagintAssetVersion);
    final dictionaries = await _openAsset('dictionaries', kDictionariesAssetVersion);
    return InterlinearRepository(db, septuagint: septuagint, dictionaries: dictionaries);
  }

  /// Copies assets/[name].db to app storage if missing or older than
  /// [version], then opens it read-only.
  static Future<Database> _openAsset(String name, int version) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(docsDir.path, '$name.db');
    final versionFile = File(p.join(docsDir.path, '$name.version'));

    final installedVersion = await versionFile.exists()
        ? int.tryParse(await versionFile.readAsString())
        : null;

    if (!await File(dbPath).exists() || installedVersion != version) {
      final bytes = await rootBundle.load('assets/$name.db');
      await File(dbPath).writeAsBytes(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        flush: true,
      );
      await versionFile.writeAsString('$version', flush: true);
    }

    return openDatabase(dbPath, readOnly: true);
  }

  static Future<ProgressRepository> openProgress() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(docsDir.path, 'progress.db');
    final db = await openDatabase(
      dbPath,
      version: kProgressDbVersion,
      onCreate: onCreateProgressDb,
      onUpgrade: onUpgradeProgressDb,
    );
    return ProgressRepository(db);
  }
}
