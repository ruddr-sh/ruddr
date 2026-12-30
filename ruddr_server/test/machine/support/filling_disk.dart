import 'package:ruddr_server/src/machine/disk_writes.dart';
import 'package:ruddr_server/src/timing/timed_database.dart';
import 'package:serverpod/serverpod.dart' show Database, DatabaseQueryException;
import 'package:test/test.dart' show addTearDown;

import '../../support/scratch_files.dart' show newScratch;

/// Your PC's disk as the database's writes meet it, full or with room as a
/// test says ([fills], [hasRoom]), for the `databaseInterceptor` of its
/// server ([under]).
final class FillingDisk {
  static final _full = DatabaseQueryException(
    'database or disk is full',
    code: '13',
  );

  final _turns = WriterTurns();
  DiskWrites? _writes;
  var _isFull = false;

  /// With room, until the test ends (mechanics only).
  Future<void> start() async {
    _isFull = false;
    final writes = _writes = DiskWrites(folder: await newScratch('disk'))
      ..tries.add(() async {
        if (_isFull) throw _full;
      });
    addTearDown(() async {
      _writes = null;
      await writes.close();
    });
  }

  /// Whether it takes writes, as its server has it.
  DiskWrites get writes => _writes!;

  Database under(Database database) =>
      TimedDatabase(database, _turns, disk: _writes);

  Future<void> fills() async {
    _isFull = true;
    _writes!.failed(_full);
    await _writes!.look();
  }

  Future<void> hasRoom() async {
    _isFull = false;
    await _writes!.look();
  }
}
