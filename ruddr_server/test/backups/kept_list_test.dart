import 'dart:io';

import 'package:ruddr_server/src/backups/kept_once.dart';
import 'package:test/test.dart';

import 'support/backup_world.dart';

/// A server started again knows what the last backup kept once by that one's
/// list alone (S841): what it says still stands isn't read whole again.
void main() {
  group(
    'Given a picture written 123 microseconds past 9:30, in the list a backup keeps, read back since,',
    () {
      final writtenAt = DateTime(2026, 11, 20, 9, 30, 0, 0, 123);
      late File picture;
      late KeptFile kept;

      setUp(() async {
        picture = File('${await scratchFolder('data')}/picture.png');
        await picture.writeAsString('a boat');
        await picture.setLastModified(writtenAt);
        final stat = picture.statSync();
        final list = KeptList([
          KeptFile(
            path: 'picture.png',
            name: 'a-boat',
            size: stat.size,
            modified: stat.modified,
            changed: stat.changed,
            mode: stat.mode & 0x1ff,
          ),
        ]);
        kept = KeptList.parse(list.toText()).files.single;
      });

      test(
        'when nothing wrote it since, '
        'then it still stands as it was kept.',
        () {
          expect(kept.isStill(picture.statSync()), isTrue);
        },
      );

      test(
        'when it was written anew with as many letters, its time put back, '
        'then it no longer stands as it was kept.',
        () async {
          final keptAt = kept.changed!.millisecondsSinceEpoch;
          // Until the disk's clock, which the list tells in milliseconds, went
          // on.
          do {
            await picture.writeAsString('a crab');
            await picture.setLastModified(writtenAt);
          } while (picture.statSync().changed.millisecondsSinceEpoch == keptAt);

          expect(kept.isStill(picture.statSync()), isFalse);
        },
      );
    },
  );
}
