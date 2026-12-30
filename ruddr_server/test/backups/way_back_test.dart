import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/local_server.dart'
    show answersAsRuddr, findWithin, whyNotStartedIn;
import 'package:ruddr_server/src/backups/way_back.dart';
import 'package:ruddr_server/src/chats/chat_marks.dart' show MarkMaker;
import 'package:sqlite3/sqlite3.dart' show sqlite3;
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import 'support/backup_world.dart'
    show integrityOf, makeDatabase, rowsOf, scratchFolder, writeFiles;

/// Your data's copy from before a migration, which the server keeps while the
/// update isn't done ([WayBack]; S814): on scratch databases, their
/// migrations empty but for their names.
void main() {
  group(
    'Given data of migration 2, a note "atlas" in it, a copy from before the last update, and a server with migration 3 too,',
    () {
      late String folder;
      late WayBack wayBack;

      setUpAll(() async {
        folder = await _data(version: '2', notes: ['atlas']);
        await writeFiles(folder, {'ruddr.db.before-update': 'the last one'});
        wayBack = await _serverWith(['1', '2', '3'], folder: folder);
      });

      group('when it keeps the data before it migrates it,', () {
        late String? failed;

        setUpAll(() async {
          failed = await wayBack.keep();
        });

        test('then a whole copy of it is there, readable by you alone.', () {
          final copy = '$folder/ruddr.db.way-back';

          expect(failed, isNull);
          expect(rowsOf(copy, 'note', 'text'), ['atlas']);
          expect(integrityOf(copy), ['ok']);
          expect(FileStat.statSync(copy).modeString(), 'rw-------');
        });

        test(
          'then the one from before the last update stays, and the data is there as it was.',
          () {
            expect(_namesIn(folder), [
              'ruddr.db',
              'ruddr.db.before-update',
              'ruddr.db.way-back',
            ]);
            expect(rowsOf('$folder/ruddr.db', 'note', 'text'), ['atlas']);
          },
        );
      });
    },
  );

  test(
    'Given data of migration 2, and a server whose last migration is 2, '
    'when it keeps the data before it starts, '
    'then it makes no copy.',
    () async {
      final folder = await _data(version: '2', notes: ['atlas']);
      final wayBack = await _serverWith(['1', '2'], folder: folder);

      final failed = await wayBack.keep();

      expect(failed, isNull);
      expect(_namesIn(folder), ['ruddr.db']);
    },
  );

  test(
    'Given data of migration 2, and a server whose last migration is 2, '
    'when it starts on that data, '
    'then nothing written waits for its update, as no copy could come back over it (S871).',
    () async {
      final folder = await _data(version: '2', notes: ['atlas']);
      final wayBack = await _serverWith(['1', '2'], folder: folder);

      await wayBack.keep();

      expect(wayBack.settled, isNull);
    },
  );

  test(
    'Given data of migration 2, and a server whose migration 3 was discarded, its folder left empty, '
    'when it keeps the data before it starts, '
    'then it makes no copy, as Serverpod applies none.',
    () async {
      final folder = await _data(version: '2', notes: ['atlas']);
      final wayBack = await _serverWith(
        ['1', '2'],
        discarded: ['3'],
        folder: folder,
      );

      final failed = await wayBack.keep();

      expect(failed, isNull);
      expect(_namesIn(folder), ['ruddr.db']);
    },
  );

  test(
    'Given data that a newer server brought to migration 3, and a server whose last migration is 2, '
    'when it keeps the data before it starts, '
    'then it makes no copy.',
    () async {
      final folder = await _data(version: '3', notes: ['atlas']);
      final wayBack = await _serverWith(['1', '2'], folder: folder);

      final failed = await wayBack.keep();

      expect(failed, isNull);
      expect(_namesIn(folder), ['ruddr.db']);
    },
  );

  group(
    'Given data of migration 2, a note "atlas" in it, and an install.sh putting in a server whose last migration is 2,',
    () {
      late String folder;
      late WayBack wayBack;

      setUp(() async {
        folder = await _data(version: '2', notes: ['atlas']);
        await writeFiles(folder, {'build.old/bundle/version': 'old'});
        wayBack = await _serverWith(['1', '2'], folder: folder);
      });

      test(
        'when it keeps the data before it starts, '
        'then a copy of it is there, for the version before to go back on.',
        () async {
          final failed = await wayBack.keep();

          expect(failed, isNull);
          expect(rowsOf('$folder/ruddr.db.way-back', 'note', 'text'), [
            'atlas',
          ]);
        },
      );

      test(
        'when it wrote in the data, ended, and keeps it as it starts again, '
        'then the copy stays the one from before it.',
        () async {
          await wayBack.keep();
          await File('$folder/ruddr.db').delete();
          _makeData(
            '$folder/ruddr.db',
            version: '2',
            notes: ['atlas', 'the new server\'s'],
          );

          final failed = await wayBack.keep();

          expect(failed, isNull);
          expect(
            rowsOf('$folder/ruddr.db.way-back', 'note', 'text'),
            ['atlas'],
          );
        },
      );
    },
  );

  test(
    'Given data of migration 2, a note "atlas" in it, and an install.sh putting in a server with migration 3 too, which failed halfway in it, the data put back since, '
    'when that server starts again, and fails halfway in it again, '
    'then the data is as it was.',
    () async {
      final folder = await _data(version: '2', notes: ['atlas']);
      await writeFiles(folder, {'build.old/bundle/version': 'old'});
      final first = await _serverWith(['1', '2', '3'], folder: folder);
      addTearDown(first.close);
      await first.keep();
      _addNote('$folder/ruddr.db', 'half');
      await first.putBack();

      final second = await _serverWith(['1', '2', '3'], folder: folder);
      addTearDown(second.close);
      await second.keep();
      _addNote('$folder/ruddr.db', 'half');
      await second.putBack();

      expect(rowsOf('$folder/ruddr.db', 'note', 'text'), ['atlas']);
    },
  );

  test(
    'Given a data folder with no database yet, and a server with migration 1, '
    'when it keeps the data before it starts, '
    'then it makes no copy.',
    () async {
      final folder = await scratchFolder('way-back');
      final wayBack = await _serverWith(['1'], folder: folder);

      final failed = await wayBack.keep();

      expect(failed, isNull);
      expect(_namesIn(folder), isEmpty);
    },
  );

  test(
    'Given data that an update which isn\'t done brought from migration 2 to 3, its copy from before that there, and a server with migration 4 too, '
    'when it keeps the data before it migrates it, '
    'then the copy stays the one of migration 2.',
    () async {
      final folder = await _data(version: '3', notes: ['atlas, migrated']);
      _makeData('$folder/ruddr.db.way-back', version: '2', notes: ['atlas']);
      final wayBack = await _serverWith(['1', '2', '3', '4'], folder: folder);

      final failed = await wayBack.keep();

      expect(failed, isNull);
      expect(rowsOf('$folder/ruddr.db.way-back', 'note', 'text'), ['atlas']);
    },
  );

  test(
    'Given data of migration 2 that a failed migration left as it was, a note "harbor" added since its copy was made, and a server with migration 3 too, '
    'when it keeps the data before it migrates it, '
    'then the copy holds that note too.',
    () async {
      final folder = await _data(version: '2', notes: ['atlas', 'harbor']);
      _makeData('$folder/ruddr.db.way-back', version: '2', notes: ['atlas']);
      final wayBack = await _serverWith(['1', '2', '3'], folder: folder);

      final failed = await wayBack.keep();

      expect(failed, isNull);
      expect(rowsOf('$folder/ruddr.db.way-back', 'note', 'text'), [
        'atlas',
        'harbor',
      ]);
    },
  );

  test(
    'Given data of migration 2 on a disk with 1 byte free, a copy of 7 bytes from before the last update, and a server with migration 3 too, '
    'when it keeps the data before it migrates it, '
    'then it says that there\'s no room, and changes nothing.',
    () async {
      final folder = await _data(version: '2', notes: ['atlas']);
      await writeFiles(folder, {'ruddr.db.before-update': 'the one'});
      final wayBack = await _serverWith(
        ['1', '2', '3'],
        folder: folder,
        free: 1,
      );

      final failed = await wayBack.keep();

      expect(
        failed,
        'there\'s no room for the copy of your data that an update keeps: it '
        'takes 1 MB, and 0 MB are free',
      );
      expect(_namesIn(folder), ['ruddr.db', 'ruddr.db.before-update']);
    },
  );

  test(
    'Given data of migration 2 on a full disk, a copy as large from before the last update, and a server with migration 3 too, '
    'when it looks for the room to copy the data, '
    'then there is, as the copy there goes first.',
    () async {
      final folder = await _data(version: '2', notes: ['atlas']);
      await File(
        '$folder/ruddr.db',
      ).copy('$folder/ruddr.db.before-update');
      final wayBack = await _serverWith(
        ['1', '2', '3'],
        folder: folder,
        free: 0,
      );

      final none = await wayBack.room();

      expect(none, isNull);
    },
  );

  test(
    'Given data of migration 2 on a full disk, a copy as large from before the last update, and a server with migration 3 too, '
    'when it keeps the data before it migrates it, '
    'then that copy goes, and the new one is there.',
    () async {
      final folder = await _data(version: '2', notes: ['atlas']);
      await File(
        '$folder/ruddr.db',
      ).copy('$folder/ruddr.db.before-update');
      final wayBack = await _serverWith(
        ['1', '2', '3'],
        folder: folder,
        free: 0,
      );

      final failed = await wayBack.keep();

      expect(failed, isNull);
      expect(_namesIn(folder), ['ruddr.db', 'ruddr.db.way-back']);
    },
  );

  test(
    'Given a database SQLite can\'t read, and a server with migration 1, '
    'when it keeps the data before it migrates it, '
    'then it says that the copy failed, and leaves none.',
    () async {
      final folder = await scratchFolder('way-back');
      await writeFiles(folder, {'ruddr.db': 'no database at all'});
      final wayBack = await _serverWith(['1'], folder: folder);

      final failed = await wayBack.keep();

      expect(failed, startsWith('copying the database failed: '));
      expect(_namesIn(folder), ['ruddr.db']);
    },
  );

  group(
    'Given data an update brought to migration 3, its copy from before that there, and its server, which answers,',
    () {
      late String folder;

      setUp(() async {
        folder = await _data(version: '3', notes: ['atlas']);
        _makeData('$folder/ruddr.db.way-back', version: '2', notes: ['atlas']);
        await _answersOnPortIn(folder);
      });

      test(
        'when it asks itself, as the Mac app\'s does with no install.sh, '
        'then the copy is the one from before the last update.',
        () async {
          final wayBack = await _serverWith(['1', '2', '3'], folder: folder);

          await wayBack.answered();

          expect(_namesIn(folder), [
            'port',
            'ruddr.db',
            'ruddr.db.before-update',
          ]);
        },
      );

      test('when it asks itself as an install.sh waits for it, '
          'then it says so there, and leaves the copy to it.', () async {
        await Directory('$folder/build.old').create();
        final wayBack = await _serverWith(['1', '2', '3'], folder: folder);

        await wayBack.answered();

        expect(_namesIn(folder), [
          'build.old',
          'build.old/.answered',
          'port',
          'ruddr.db',
          'ruddr.db.way-back',
        ]);
      });

      test(
        'when it asks itself where one before it said that it couldn\'t start, '
        'then that is no longer said.',
        () async {
          await writeFiles(folder, {'not-started': 'your data didn\'t move\n'});
          final wayBack = await _serverWith(['1', '2', '3'], folder: folder);

          await wayBack.answered();

          expect(whyNotStartedIn(folder), isNull);
        },
      );
    },
  );

  group(
    'Given data an update brought to migration 3, its copy from before that there, an install.sh waiting, and its server, so busy that an ask which waits 2 s gives up before it answers,',
    () {
      late String folder;
      late WayBack wayBack;

      setUp(() async {
        folder = await _data(version: '3', notes: ['atlas']);
        _makeData('$folder/ruddr.db.way-back', version: '2', notes: ['atlas']);
        await Directory('$folder/build.old').create();
        await _answersOnPortIn(folder, after: await _lookGivesUp());
        wayBack = await _serverWith(['1', '2', '3'], folder: folder);
      });

      test(
        'when it asks itself, '
        'then it says there that it answers (S942).',
        () async {
          await untilDone(wayBack.answered(), 'the update to be done');

          expect(_saysDoneIn(folder), isTrue);
        },
      );
    },
  );

  group(
    'Given data an update brought to migration 3, its copy from before that there, an install.sh waiting, and its server, which takes each ask and answers none,',
    () {
      late String folder;
      late Completer<void> asked;

      setUp(() async {
        folder = await _data(version: '3', notes: ['atlas']);
        _makeData('$folder/ruddr.db.way-back', version: '2', notes: ['atlas']);
        await Directory('$folder/build.old').create();
        asked = Completer<void>();
        await _answersOnPortIn(
          folder,
          after: () {
            if (!asked.isCompleted) asked.complete();
            return Completer<void>().future;
          },
        );
      });

      test(
        'when it stops while it asks itself, '
        'then its ask ends, and nothing says that it answers (S942).',
        () async {
          final wayBack = await _serverWith(['1', '2', '3'], folder: folder);
          final asks = wayBack.answered();
          await untilDone(asked.future, 'its ask of itself');

          wayBack.close();
          await untilDone(asks, 'its ask to end');

          expect(_saysDoneIn(folder), isFalse);
        },
      );

      test(
        'when the time in which the server before it would be back is over, '
        'then it says that the update is done, as nobody brings that one back (S942).',
        () async {
          final wayBack = await _serverWith(
            ['1', '2', '3'],
            folder: folder,
            takenBackBy: const Duration(seconds: 1),
          );
          addTearDown(wayBack.close);
          await wayBack.keep();

          await untilDone(wayBack.answered(), 'the update to be done');

          expect(_saysDoneIn(folder), isTrue);
        },
      );
    },
  );

  group(
    'Given data of migration 2, an install.sh waiting, and a server with migration 3 too, which kept the data as it was and answers on its port,',
    () {
      late WayBack wayBack;
      late Future<String> settled;

      setUp(() async {
        final folder = await _data(version: '2', notes: ['atlas']);
        await Directory('$folder/build.old').create();
        await _answersOnPortIn(folder);
        wayBack = await _serverWith(['1', '2', '3'], folder: folder);
        await wayBack.keep();
        settled = wayBack.settled!.then(
          (_) => 'stays',
          onError: (Object error) => '$error',
        );
      });

      test(
        'when it says that it answers, '
        'then what waits to be written stays from there on, and what comes next waits for nothing (S871).',
        () async {
          await wayBack.answered();

          expect([await settled, wayBack.settled], ['stays', null]);
        },
      );

      test(
        'when it stops before it says so, '
        'then what waits to be written ends with nothing begun, and so does what comes next (S871).',
        () async {
          wayBack.close();

          const undone =
              'the server stops before the update that put it in is done: '
              'nothing of this call was begun';
          expect(await settled, undone);
          await expectLater(
            wayBack.settled,
            throwsA(
              isA<UpdateUndone>().having((it) => '$it', 'words', undone),
            ),
          );
        },
      );
    },
  );

  test(
    'Given data of migration 2, and a server with migration 3 too, which kept the data as it was and can\'t reach itself, '
    'when the time in which the server before it would be back is over, '
    'then what waits to be written goes on, what comes next waits for nothing, and its log says so once (S871).',
    () async {
      final folder = await _data(version: '2', notes: ['atlas']);
      final logged = <String>[];
      final wayBack = await _serverWith(
        ['1', '2', '3'],
        folder: folder,
        takenBackBy: const Duration(seconds: 1),
        log: logged.add,
      );
      addTearDown(wayBack.close);
      await wayBack.keep();
      final waits = [wayBack.settled!, wayBack.settled!];
      unawaited(wayBack.answered());

      await untilDone(Future.wait(waits), 'what waits to go on');

      expect(
        [wayBack.settled, logged],
        [
          null,
          [
            'it isn\'t told as done after 1 s, and the version before isn\'t '
                'back: what you do from here on is kept, and what waited for it '
                'goes on',
          ],
        ],
      );
    },
  );

  group(
    'Given data of migration 2, an install.sh waiting, and a server with migration 3 too, which kept the data as it was, its start not through yet as the time in which the server before it would be back is over,',
    () {
      late String folder;
      late WayBack wayBack;

      setUp(() async {
        folder = await _data(version: '2', notes: ['atlas']);
        await writeFiles(folder, {'build.old/bundle/version': 'old'});
        wayBack = await _serverWith(
          ['1', '2', '3'],
          folder: folder,
          takenBackBy: Duration.zero,
        );
        addTearDown(wayBack.close);
        await wayBack.keep();
        await pumpEventQueue(times: 200);
      });

      test(
        'when its start goes on, '
        'then nothing says that the update is done, and what waits to be written waits on (S942).',
        () async {
          await pumpEventQueue(times: 200);

          expect(
            [_saysDoneIn(folder), wayBack.settled],
            [false, isNotNull],
          );
        },
      );

      test(
        'when its start fails, and it puts the copy back, '
        'then the data is as it was, and nothing says that the update is done (S942).',
        () async {
          await wayBack.putBack();

          expect(rowsOf('$folder/ruddr.db', 'note', 'text'), ['atlas']);
          expect(_saysDoneIn(folder), isFalse);
        },
      );

      test(
        'when its start is through, and it can\'t reach itself, '
        'then it says that the update is done before what waits to be written goes on (S942).',
        () async {
          final saidByThen = wayBack.settled!.then(
            (_) => _saysDoneIn(folder),
          );

          unawaited(wayBack.answered());

          expect(
            await untilDone(saidByThen, 'what waits to go on'),
            isTrue,
          );
        },
      );

      test(
        'when its start is through, and it answers itself, '
        'then it asked once all the same, and says that the update is done (S942).',
        () async {
          var asks = 0;
          await _answersOnPortIn(folder, after: () async => asks++);

          await untilDone(wayBack.answered(), 'the update to be done');

          expect((_saysDoneIn(folder), asks), (true, 1));
        },
      );
    },
  );

  test(
    'Given data of migration 2, an install.sh waiting, and a server with migration 3 too, which kept the data as it was, another program answering on its port, '
    'when it asks itself, and the time in which the server before it would be back is over before it asks again, '
    'then it asks no more, and says that the update is done (S942).',
    () async {
      final folder = await _data(version: '2', notes: ['atlas']);
      await writeFiles(folder, {'build.old/bundle/version': 'old'});
      final wayBack = await _serverWith(
        ['1', '2', '3'],
        folder: folder,
        takenBackBy: const Duration(milliseconds: 500),
      );
      addTearDown(wayBack.close);
      var asks = 0;
      await _answersOnPortIn(
        folder,
        name: 'weather',
        after: () async => asks++,
      );
      await wayBack.keep();

      await untilDone(wayBack.answered(), 'the update to be done');

      expect((_saysDoneIn(folder), asks), (true, 1));
    },
  );

  group(
    'Given data of migration 2, and a server with migration 3 too, whose port could not be written, and no server before it that comes back in time,',
    () {
      late String folder;
      late WayBack wayBack;

      setUp(() async {
        folder = await _data(version: '2', notes: ['atlas']);
        wayBack = await _serverWith(
          ['1', '2', '3'],
          folder: folder,
          takenBackBy: Duration.zero,
        );
      });

      test(
        'when it keeps the data as it starts, and asks itself, '
        'then the update is done, and the copy is the one from before it.',
        () async {
          await wayBack.keep();

          await untilDone(wayBack.answered(), 'the update to be done');

          expect(_namesIn(folder), ['ruddr.db', 'ruddr.db.before-update']);
        },
      );

      test(
        'when it keeps the data as an install.sh cut short had put it in, and asks itself, '
        'then it says there that the update is done.',
        () async {
          await writeFiles(folder, {'build.old/bundle/version': 'old'});
          await wayBack.keep();

          await untilDone(wayBack.answered(), 'the update to be done');

          expect(_saysDoneIn(folder), isTrue);
        },
      );
    },
  );

  test(
    'Given data of migration 2, and an install.sh putting in a server whose last migration is 2, '
    'when it has kept the data, '
    'then nothing that writes waits, as the data stays whatever becomes of the update.',
    () async {
      final folder = await _data(version: '2', notes: ['atlas']);
      await writeFiles(folder, {'build.old/bundle/version': 'old'});
      final wayBack = await _serverWith(['1', '2'], folder: folder);
      addTearDown(wayBack.close);

      await wayBack.keep();

      expect(wayBack.settled, isNull);
    },
  );

  test(
    'Given data an update brought to migration 3, its copy from before that there, an install.sh waiting, and its server, whose port could not be written, '
    'when it asks itself until it stops, '
    'then nothing says that it answers, so the server before it can come back.',
    () async {
      final folder = await _data(version: '3', notes: ['atlas']);
      _makeData('$folder/ruddr.db.way-back', version: '2', notes: ['atlas']);
      await Directory('$folder/build.old').create();
      final wayBack = await _serverWith(['1', '2', '3'], folder: folder);

      final asks = wayBack.answered();
      wayBack.close();
      await asks;

      expect(_namesIn(folder), ['build.old', 'ruddr.db', 'ruddr.db.way-back']);
    },
  );

  test(
    'Given data of migration 2 whose copy was made, a note "half" added to it since by a migration that failed, '
    'when the server puts the copy back, '
    'then the data is as it was, with no copy beside it.',
    () async {
      final folder = await _data(version: '2', notes: ['atlas', 'half']);
      _makeData('$folder/ruddr.db.way-back', version: '2', notes: ['atlas']);
      final wayBack = await _serverWith(['1', '2', '3'], folder: folder);

      await wayBack.putBack();

      expect(rowsOf('$folder/ruddr.db', 'note', 'text'), ['atlas']);
      expect(_namesIn(folder), ['ruddr.db']);
    },
  );

  test(
    'Given data of migration 2 whose copy was made, and the key the server marks chats with, '
    'when the server puts the copy back, '
    'then that key is gone, so no mark given since the copy is known.',
    () async {
      final folder = await _data(version: '2', notes: ['atlas']);
      _makeData('$folder/ruddr.db.way-back', version: '2', notes: ['atlas']);
      await MarkMaker.keyAt(folder);
      final wayBack = await _serverWith(['1', '2', '3'], folder: folder);

      await wayBack.putBack();

      expect(_namesIn(folder), ['ruddr.db']);
    },
  );

  test(
    'Given data of migration 2 whose copy was made, a note "half" added to it since, and a key that can\'t be deleted, a folder in its place, '
    'when the server puts the copy back, '
    'then the data is as it was all the same.',
    () async {
      final folder = await _data(version: '2', notes: ['atlas', 'half']);
      _makeData('$folder/ruddr.db.way-back', version: '2', notes: ['atlas']);
      await writeFiles(folder, {'marks.key/in the way': ''});
      final wayBack = await _serverWith(['1', '2', '3'], folder: folder);

      await wayBack.putBack();

      expect(rowsOf('$folder/ruddr.db', 'note', 'text'), ['atlas']);
    },
  );

  test(
    'Given data of migration 2 with no copy of it, and the key the server marks chats with, '
    'when the server puts back what an update kept, '
    'then that key stays.',
    () async {
      final folder = await _data(version: '2', notes: ['atlas']);
      final key = await MarkMaker.keyAt(folder);
      final wayBack = await _serverWith(['1', '2', '3'], folder: folder);

      await wayBack.putBack();

      expect(File('$folder/marks.key').readAsStringSync(), key);
    },
  );

  group('Given a server that can\'t start, as there\'s no room,', () {
    late String folder;
    late WayBack wayBack;

    setUp(() async {
      folder = await _data(version: '2', notes: ['atlas']);
      wayBack = await _serverWith(['1', '2', '3'], folder: folder);
    });

    test(
      'when it ends with no install.sh that put it in, as the Mac app\'s does, '
      'then it ends well, having said why in the data folder.',
      () async {
        final status = await wayBack.ends('there\'s no room');

        expect(
          (status, whyNotStartedIn(folder)),
          (0, 'there\'s no room'),
        );
      },
    );

    test('when it ends as an install.sh waits for it, '
        'then it fails, having said why for that to say.', () async {
      await Directory('$folder/build.old').create();

      final status = await wayBack.ends('there\'s no room');

      expect((status, whyNotStartedIn(folder)), (1, 'there\'s no room'));
    });
  });

  group(
    'Given a server that answers as Ruddr\'s, its port in its data folder,',
    () {
      late String folder;

      setUp(() async {
        folder = await scratchFolder('way-back');
        await _answersOnPortIn(folder);
      });

      test('when install.sh asks whether it answers, '
          'then it does.', () async {
        expect(await answersIn(folder), isTrue);
      });

      test(
        'when the install.sh that put it in asks before it said that it answers, '
        'then it doesn\'t yet.',
        () async {
          await Directory('$folder/build.old').create();

          expect(await answersIn(folder), isFalse);
        },
      );

      test(
        'when the install.sh that put it in asks once it said that it answers, '
        'then it does.',
        () async {
          await writeFiles(folder, {'build.old/.answered': ''});

          expect(await answersIn(folder), isTrue);
        },
      );
    },
  );

  test(
    'Given a server so busy that an ask which waits 2 s gives up before it answers, its port in its data folder, '
    'when install.sh asks whether it answers, with 100 s left, '
    'then it does (S942).',
    () async {
      final folder = await scratchFolder('way-back');
      await _answersOnPortIn(folder, after: await _lookGivesUp());

      final answers = await answersIn(
        folder,
        within: answerWithinOf({'ANSWER_WITHIN': '100'}),
      );

      expect(answers, isTrue);
    },
  );

  test(
    'Given an install.sh waiting for its server, which said that the update is done, and answers nobody since, '
    'when it asks whether that server answers, with an hour left, '
    'then it does, and the ask waits for nothing (S942).',
    () async {
      final folder = await scratchFolder('way-back');
      await writeFiles(folder, {'build.old/.answered': ''});
      await _answersOnPortIn(folder, after: () => Completer<void>().future);

      final answers = await untilDone(
        answersIn(folder, within: const Duration(hours: 1)),
        'the ask to end',
      );

      expect(answers, isTrue);
    },
  );

  test(
    'Given a data folder whose port another program answers on, '
    'when install.sh asks whether its server answers, with an hour left, '
    'then it doesn\'t, and the ask waits for nothing (S942).',
    () async {
      final folder = await scratchFolder('way-back');
      await _answersOnPortIn(folder, name: 'weather');

      final answers = await untilDone(
        answersIn(folder, within: const Duration(hours: 1)),
        'the ask to end',
      );

      expect(answers, isFalse);
    },
  );

  test(
    'Given a data folder whose server is stopped, its last port there, '
    'when install.sh asks whether it answers, '
    'then it doesn\'t.',
    () async {
      final folder = await scratchFolder('way-back');
      final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      await writeFiles(folder, {'port': '${closed.port}\n'});
      await closed.close();

      final answers = await untilDone(
        answersIn(folder, within: const Duration(hours: 1)),
        'the ask to end',
      );

      expect(answers, isFalse);
    },
  );

  test(
    'Given this server\'s own code, '
    'when its start is read, '
    'then the update that put it in is told as done past the whole start, and nothing is awaited after.',
    () {
      final code = File('lib/server.dart').readAsStringSync();
      final [before, after] = RegExp(
        r'^Future<Serverpod> _run\(.*?^}$',
        multiLine: true,
        dotAll: true,
      ).stringMatch(code)!.split('_updateDone(');

      expect(before, contains('await _start('));
      expect(after, isNot(contains('await')));
      expect('.answered()'.allMatches(code), hasLength(1));
    },
  );
}

/// A data folder whose database, of migration [version], holds [notes].
Future<String> _data({
  required String version,
  required List<String> notes,
}) async {
  final folder = await scratchFolder('way-back');
  _makeData('$folder/ruddr.db', version: version, notes: notes);
  return folder;
}

/// Makes the database [path], of migration [version], with [notes].
void _makeData(
  String path, {
  required String version,
  required List<String> notes,
}) {
  makeDatabase(path, notes);
  final db = sqlite3.open(path);
  try {
    db.execute('CREATE TABLE serverpod_migrations (module TEXT, version TEXT)');
    db.execute('INSERT INTO serverpod_migrations VALUES (?, ?), (?, ?)', [
      'serverpod',
      '9',
      'ruddr',
      version,
    ]);
  } finally {
    db.close();
  }
}

/// Adds the note [text] to the data at [path], as a migration cut halfway
/// leaves what it had done.
void _addNote(String path, String text) {
  final db = sqlite3.open(path);
  try {
    db.execute('INSERT INTO note (text) VALUES (?)', [text]);
  } finally {
    db.close();
  }
}

/// A server that answers as the one that names itself [name], Ruddr's unless
/// given, until the test ends, each answer [after] what's given, its port in the
/// data folder [folder].
Future<void> _answersOnPortIn(
  String folder, {
  String name = 'ruddr',
  Future<void> Function()? after,
}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(() => server.close(force: true));
  server.listen((request) async {
    await after?.call();
    request.response
      ..headers.contentType = ContentType.json
      ..write('"$name"');
    await request.response.close();
  });
  await writeFiles(folder, {'port': '${server.port}\n'});
}

/// Whether the server said, in the data folder [folder], to the install.sh that
/// waits for it that the update is done.
bool _saysDoneIn(String folder) =>
    File('$folder/build.old/.answered').existsSync();

/// What a busy server's answer waits for: a look begun as it was asked, which
/// waits [findWithin], giving up on one that never answers.
Future<Future<void> Function()> _lookGivesUp() async {
  final silent = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(silent.close);
  final address = Uri.parse('http://localhost:${silent.port}/');
  return () => answersAsRuddr(address);
}

/// The way back of a server with [migrations], and with the empty folders of
/// those [discarded], on the data in [folder], whose disk has [free] bytes
/// free. The server before it would be back within [takenBackBy], and [log]
/// hears when that passed.
Future<WayBack> _serverWith(
  List<String> migrations, {
  required String folder,
  List<String> discarded = const [],
  int free = 1000000000,
  Duration takenBackBy = const Duration(minutes: 10),
  void Function(String message)? log,
}) async {
  final server = await scratchFolder('server');
  await writeFiles(server, {
    for (final migration in migrations)
      'migrations/$migration/migration.sql': '',
  });
  for (final migration in discarded) {
    await Directory('$server/migrations/$migration').create(recursive: true);
  }
  return WayBack(
    database: '$folder/ruddr.db',
    server: Directory(server),
    freeOn: (_) async => free,
    takenBackBy: takenBackBy,
    log: log ?? (_) {},
  );
}

/// The files in [folder] by their path there, its folders too, sorted, but
/// for SQLite's own beside a database.
List<String> _namesIn(String folder) => [
  for (final entity in Directory(folder).listSync(recursive: true))
    if (entity.path.substring(folder.length + 1) case final name
        when !name.endsWith('-wal') && !name.endsWith('-shm'))
      name,
]..sort();
