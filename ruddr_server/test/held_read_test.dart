import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/decisions/ref_follow.dart';
import 'package:ruddr_server/src/held_read.dart';
import 'package:test/test.dart';

import 'hc/support/waits.dart' show until, untilDone;
import 'projects/support/folders.dart';

/// What's read of a file is held for whoever asks, and read again as the
/// file changes (S808).
void main() {
  /// A file held as [HeldRead] holds it: [text] is what it holds on disk,
  /// each read of it ends as [ends] lets it, and [written] tells its write.
  late _File file;

  setUp(() async {
    file = _File(await scratchFolder('held'));
    addTearDown(file.held.close);
  });

  group('Given a file that holds "one", never read,', () {
    setUp(() {
      file.text = 'one';
    });

    test(
      'when two ask for it at once, '
      'then both are told "one", of one read.',
      () async {
        final told = await Future.wait([file.held.now, file.held.now]);

        expect((told.join(' '), file.reads), ('one one', 1));
      },
    );

    test(
      'when its read fails, and it\'s asked for again, '
      'then the second ask is told "one".',
      () async {
        file.fails = true;
        await file.held.now.then<void>((_) {}, onError: (Object _) {});
        file.fails = false;

        expect(await file.held.now, 'one');
      },
    );
  });

  group('Given a file that holds "one", read,', () {
    setUp(() async {
      file.text = 'one';
      await file.held.now;
    });

    test(
      'when it\'s asked for ten times more, '
      'then it\'s read no more.',
      () async {
        for (var ask = 0; ask < 10; ask++) {
          await file.held.now;
        }

        expect(file.reads, 1);
      },
    );

    test(
      'when "two" is written, and it\'s asked for as it\'s read again, '
      'then the ask is told "two".',
      () async {
        file.text = 'two';
        final ends = file.ends = Completer<void>();
        file.written();
        final asked = file.held.now;
        ends.complete();

        expect(await asked, 'two');
      },
    );

    test(
      'when "two" is written, then "three" as "two" is still being read, '
      'then the next ask is told "three".',
      () async {
        file.text = 'two';
        final ends = file.ends = Completer<void>();
        file.written();
        await pumpEventQueue();
        file
          ..text = 'three'
          ..ends = null
          ..written();
        ends.complete();

        expect(await file.held.now, 'three');
      },
    );

    test(
      'when "two" is written once it\'s let go of, and it\'s asked for, '
      'then the ask is told "two".',
      () async {
        await file.held.close();
        file.text = 'two';

        expect(await file.held.now, 'two');
      },
    );
  });

  group(
    'Given a file on a drive that isn\'t there yet, asked for, and the folder above that tells of nothing put there,',
    () {
      setUp(() async {
        file
          ..folder = '${file.folder}/drive'
          ..watch = (folder) => folder.path == file.folder
              ? folder.watch()
              : StreamController<FileSystemEvent>().stream;
        await file.held.now;
      });

      test(
        'when the drive is put there, the file on it holding "one", and it\'s asked for, '
        'then the ask is told "one".',
        () async {
          await Directory(file.folder).create();
          file.text = 'one';

          expect(await file.held.now, 'one');
        },
      );

      test(
        'when the drive is put there, and it\'s asked for, then ten times more once it\'s followed there, '
        'then those ten read it no more.',
        () async {
          await Directory(file.folder).create();
          await file.held.now;
          await until(() => file.follow!.hearsAll, what: 'it to be followed');
          await file.held.now;
          final reads = file.reads;
          for (var ask = 0; ask < 10; ask++) {
            await file.held.now;
          }

          expect(file.reads, reads);
        },
      );
    },
  );

  group('Given a file that holds "one", which can\'t be followed,', () {
    setUp(() {
      file
        ..text = 'one'
        ..follows = false;
    });

    test(
      'when it\'s asked for, '
      'then the ask is told "one".',
      () async {
        expect(await file.held.now, 'one');
      },
    );

    test(
      'when it\'s asked for, then can be followed, and is asked for ten times more, '
      'then the first of those follows and reads it, and the others read it no more.',
      () async {
        await file.held.now;
        file.follows = true;
        for (var ask = 0; ask < 10; ask++) {
          await file.held.now;
        }

        expect((file.follow?.hearsAll, file.reads), (true, 2));
      },
    );
  });

  group(
    'Given a file that holds "one", on a drive Windows writes too, asked for,',
    () {
      setUp(() async {
        file
          ..text = 'one'
          ..heard = false;
        await file.held.now;
      });

      test(
        'when Windows writes "two", which nobody is told of, and it\'s asked for, '
        'then the ask is told "two".',
        () async {
          file.text = 'two';

          expect(await file.held.now, 'two');
        },
      );

      test(
        'when an agent on Linux writes "two", and nobody asks for it, '
        'then it\'s told as changed from "one" to "two".',
        () async {
          file
            ..text = 'two'
            ..written();
          await until(() => file.changes.isNotEmpty, what: 'the change told');

          expect(file.changes, ['one to two']);
        },
      );
    },
  );
}

/// A file whose reads and writes a test times.
final class _File {
  _File(this.folder);

  /// The folder it's in.
  String folder;

  /// How a folder is watched: as the server does, unless given.
  FolderWatch? watch;

  /// Whether a watch of its folder hears every write there.
  var heard = true;

  /// Whether it can be followed.
  var follows = true;

  /// What follows it, once it does.
  RefFollow? follow;
  String text = '';
  var fails = false;

  /// Each change of it told, as `one to two`.
  final changes = <String>[];

  /// What a read waits for before it ends; at once without it.
  Completer<void>? ends;
  var reads = 0;

  /// Tells that it was written.
  late void Function() written;

  late final held = HeldRead<String>(
    follow: (moved) async {
      written = moved;
      if (!follows) throw const FileSystemException('not to be entered');
      return follow = await RefFollow.file(
        path: '$folder/held',
        comes: true,
        hears: (_) async => heard,
        every: const Duration(hours: 1),
        moved: moved,
        failed: (error) => fail('not watched: $error'),
        watch: watch,
      );
    },
    changed: (was, now) => changes.add('$was to $now'),
    read: () async {
      reads++;
      final now = text;
      if (ends case final ends?) {
        await untilDone(ends.future, 'the test to let the read end');
      }
      if (fails) throw StateError('unreadable');
      return now;
    },
  );
}
