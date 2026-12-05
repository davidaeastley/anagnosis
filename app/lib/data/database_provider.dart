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

/// Opens the two on-device databases for the real (mobile/desktop) app:
///   - interlinear.db: read-only, bundled as a Flutter asset, copied once to
///     a writable location on first launch (sqflite needs a real file path),
///     and re-copied whenever kInterlinearAssetVersion goes up.
///   - progress.db: local-only review state, created fresh if missing. Never
///     synced anywhere — this is the whole point of "local-only progress".
class DatabaseProvider {
  static Future<InterlinearRepository> openInterlinear() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(docsDir.path, 'interlinear.db');
    final versionPath = p.join(docsDir.path, 'interlinear.version');

    final versionFile = File(versionPath);
    final installedVersion = await versionFile.exists()
        ? int.tryParse(await versionFile.readAsString())
        : null;

    if (!await File(dbPath).exists() || installedVersion != kInterlinearAssetVersion) {
      final bytes = await rootBundle.load('assets/interlinear.db');
      await File(dbPath).writeAsBytes(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        flush: true,
      );
      await versionFile.writeAsString('$kInterlinearAssetVersion', flush: true);
    }

    final db = await openDatabase(dbPath, readOnly: true);
    return InterlinearRepository(db);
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
