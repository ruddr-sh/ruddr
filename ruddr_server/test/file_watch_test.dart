import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/file_watch.dart';
import 'package:test/test.dart';

import 'projects/support/folders.dart';
import 'support/file_watchers.dart';

/// A watch the server starts tells its listener every failure (S601): one
/// that can't start too, which Dart hands to the zone alone, where it ends
/// the server.
void main() {
  /// What a listener of [watch] hears, each event by its type, each error
  /// as it reads, then `done`, and what its zone is left with; both filled
  /// as they come.
  ({List<String> heard, List<String> uncaught}) listened(
    Stream<FileSystemEvent> watch,
  ) {
    final heard = <String>[];
    final uncaught = <String>[];
    runZonedGuarded(
      () => watch.listen(
        (event) => heard.add('${event.runtimeType}'),
        onError: (Object error) => heard.add('$error'),
        onDone: () => heard.add('done'),
      ),
      (error, _) => uncaught.add('$error'),
    );
    return (heard: heard, uncaught: uncaught);
  }

  group('Given a folder, and no file watcher left on the machine,', () {
    late Directory folder;

    setUpAll(() async {
      folder = await Directory.systemTemp.createTemp('watched.');
      addTearDown(() => folder.delete(recursive: true));
      FileWatchers.allTaken();
    });

    group('when its watch is listened to,', () {
      late ({List<String> heard, List<String> uncaught}) told;

      setUpAll(() async {
        told = listened(watched(folder.watch));
        await pumpEventQueue();
      });

      test('then the listener hears why it can\'t start, then its end.', () {
        expect(told.heard, [FileWatchers.noneLeft, 'done']);
      });

      test('then nothing is left to its zone, where it ends the server.', () {
        expect(told.uncaught, isEmpty);
      });
    });
  });

  group('Given a watch that started, listened to,', () {
    late Completer<void> source;
    late ({List<String> heard, List<String> uncaught}) told;

    setUp(() {
      source = Completer<void>();
      told = listened(
        watched(
          () => Stream.multi((_) {
            unawaited(
              source.future.then((_) => throw StateError('the source broke')),
            );
          }),
        ),
      );
    });

    test(
      'when an error of its source goes uncaught later, '
      'then its zone has it, as with any other, and the listener hears none.',
      () async {
        source.complete();
        await pumpEventQueue();

        expect(
          [told.heard, told.uncaught],
          [
            isEmpty,
            ['Bad state: the source broke'],
          ],
        );
      },
    );
  });

  group(
    'Given Windows\' drive C: mounted at /mnt/c, Linux\'s own disk at /, and another of its own at /mnt/c/linux disk,',
    () {
      late String mounts;

      setUpAll(() async {
        mounts = '${await scratchFolder('proc')}/mounts';
        await File(mounts).writeAsString(
          '/dev/sdd / ext4 rw,relatime 0 0\n'
          r'C:\134 /mnt/c 9p rw,noatime,aname=drvfs 0 0'
          '\n'
          r'/dev/sde /mnt/c/linux\040disk ext4 rw 0 0'
          '\n',
        );
      });

      test(
        'when /mnt/c/atlas is to be watched, '
        'then a watch of it hears not every write.',
        () async {
          expect(await tellsWrites('/mnt/c/atlas', mounts: mounts), isFalse);
        },
      );

      test(
        'when /home/you/atlas is to be watched, '
        'then a watch of it hears every write.',
        () async {
          expect(await tellsWrites('/home/you/atlas', mounts: mounts), isTrue);
        },
      );

      test(
        'when /mnt/c/linux disk/atlas is to be watched, '
        'then a watch of it hears every write.',
        () async {
          expect(
            await tellsWrites('/mnt/c/linux disk/atlas', mounts: mounts),
            isTrue,
          );
        },
      );
    },
  );

  test(
    'Given a system that lists nothing it mounts, as a Mac, '
    'when a folder is to be watched, '
    'then a watch of it hears every write.',
    () async {
      final none = '${await scratchFolder('proc')}/mounts';

      expect(await tellsWrites('/Users/you/atlas', mounts: none), isTrue);
    },
  );
}
