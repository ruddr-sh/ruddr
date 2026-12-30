@Timeout(Duration(minutes: 5))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/local_server.dart' show whyNotStartedIn;
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until, untilDone;
import 'support/linux_pc.dart';

/// An update that its server doesn't start is taken back, with its data
/// (S814): this checkout's install.sh on a scratch PC ([LinuxPc]), whose
/// servers are this checkout's own where what counts is what they do to your
/// data, and stand-ins where it's what the install does about them.
void main() {
  group(
    'Given Ruddr installed, its data with a chat in /work/atlas, and an update that adds a table to it,',
    () {
      late LinuxPc pc;
      late String update;
      late List<Map<String, Object?>> versionBefore;

      setUpAll(() async {
        pc = await LinuxPc.create('update-goes-well');
        await pc.install(await pc.bundle('old'));
        pc.rows(_addsChatInAtlas);
        versionBefore = pc.rows(_version);
        update = await pc.bundle(
          'new',
          migration: 'CREATE TABLE "harbor" ("id" INTEGER PRIMARY KEY);',
        );
      });

      group('when it\'s updated,', () {
        late Ran updated;
        late bool answers;

        setUpAll(() async {
          updated = await pc.install(update);
          answers = await pc.answers();
        });

        test('then the install ends well, having said that it waits.', () {
          expect((updated.code, updated.err), (0, ''));
          expect(
            const LineSplitter().convert(updated.out),
            contains('Waiting for the new server to answer, 100 s at most'),
          );
        });

        test('then the new Ruddr is in whole, and answers.', () {
          expect(
            [pc.versions(), answers],
            [LinuxPc.wholeOf('new'), true],
            reason: pc.systemd.journal,
          );
        });

        test('then your data has the table, and the chat as it was.', () {
          expect(pc.rows('SELECT * FROM "harbor"'), isEmpty);
          expect(pc.rows(_chats), [
            {'cwd': '/work/atlas'},
          ]);
        });

        test(
          'then one copy of the data from before it stays, readable by you alone.',
          () {
            final copy = '${pc.database}.before-update';

            expect(pc.updateFiles(), [
              'build.before',
              'ruddr.db.before-update',
            ]);
            expect(FileStat.statSync(copy).modeString(), 'rw-------');
            expect(pc.rows(_version, path: copy), versionBefore);
            expect(pc.rows(_chats, path: copy), [
              {'cwd': '/work/atlas'},
            ]);
          },
        );
      });
    },
  );

  group(
    'Given Ruddr installed, its data with a chat in /work/atlas, and an update whose migration fails,',
    () {
      late LinuxPc pc;
      late String update;
      late List<Map<String, Object?>> versionBefore;

      setUpAll(() async {
        pc = await LinuxPc.create('migration-fails');
        await pc.install(await pc.bundle('old'));
        pc.rows(_addsChatInAtlas);
        versionBefore = pc.rows(_version);
        update = await pc.bundle(
          'new',
          migration: 'ALTER TABLE "harbor" ADD COLUMN "depth" INTEGER;',
        );
      });

      group('when it\'s updated,', () {
        late Ran updated;
        late bool answers;

        setUpAll(() async {
          updated = await pc.install(update);
          answers = await pc.answers();
        });

        test(
          'then the install fails, saying that the update was taken back and where its log is.',
          () {
            expect(
              (updated.code, updated.err),
              (
                1,
                _takenBack(
                  'ended as it started, as your data couldn\'t be brought '
                  'to this version',
                ),
              ),
              reason: pc.systemd.journal,
            );
          },
        );

        test('then the Ruddr before it is in whole, and answers.', () {
          expect(
            [pc.versions(), answers],
            [LinuxPc.wholeOf('old'), true],
            reason: pc.systemd.journal,
          );
        });

        test('then your data is as it was, with nothing of the update.', () {
          expect(pc.rows(_version), versionBefore);
          expect(pc.rows(_chats), [
            {'cwd': '/work/atlas'},
          ]);
          expect(pc.updateFiles(), isEmpty);
        });

        test('then its log says that the data couldn\'t be migrated.', () {
          expect(
            const LineSplitter().convert(pc.systemd.journal),
            contains(
              'update: this server can\'t start: your data couldn\'t be '
              'brought to this version',
            ),
          );
        });
      });
    },
  );

  group(
    'Given the data of a Ruddr with a chat in /work/atlas, its server stopped, and a Mac app whose server\'s migration fails,',
    () {
      late LinuxPc pc;
      late String app;
      late List<Map<String, Object?>> versionBefore;

      setUpAll(() async {
        pc = await LinuxPc.create('mac-migration-fails');
        await pc.install(await pc.bundle('old'));
        pc.rows(_addsChatInAtlas);
        versionBefore = pc.rows(_version);
        await pc.systemd.run(['stop']);
        app = await pc.bundle(
          'app',
          migration: 'ALTER TABLE "harbor" ADD COLUMN "depth" INTEGER;',
        );
      });

      group('when launchd starts it, as the app\'s,', () {
        late int status;

        setUpAll(() async {
          status = await pc.runAsMacApps(app);
        });

        test('then it ends well, so launchd leaves it ended.', () {
          expect(status, 0);
        });

        test('then it says why it couldn\'t start, for the app to say.', () {
          expect(
            whyNotStartedIn(pc.data),
            'your data couldn\'t be brought to this version, and stays as it '
            'was',
          );
        });

        test('then your data is as it was.', () {
          expect(pc.rows(_version), versionBefore);
          expect(pc.rows(_chats), [
            {'cwd': '/work/atlas'},
          ]);
          expect(pc.updateFiles(), isEmpty);
        });
      });
    },
  );

  test(
    'Given the data of a Ruddr, its server stopped, and a Mac app whose server ends on the data it migrated, '
    'when launchd starts it, as the app\'s, '
    'then it ends well, so launchd leaves it ended, and says for the app to say that its log says why.',
    () async {
      final pc = await LinuxPc.create('mac-ends');
      await pc.install(await pc.bundle('old'));
      await pc.systemd.run(['stop']);
      final app = await pc.bundle(
        'app',
        migration: 'ALTER TABLE "chat" RENAME COLUMN "cwd" TO "folder";',
      );

      final status = await pc.runAsMacApps(app);

      expect(
        (status, whyNotStartedIn(pc.data)),
        (
          0,
          'a step of its start failed, and its log says why: '
              '~/Library/Logs/Ruddr/server.log',
        ),
      );
    },
  );

  test(
    'Given data of this Mac app\'s version that its server can\'t read, no update under way, '
    'when launchd starts it, as the app\'s, '
    'then it fails, so launchd starts it again, and says for the app to say that its log says why.',
    () async {
      final pc = await LinuxPc.create('mac-ends-anyhow');
      final app = await pc.bundle('app');
      await pc.install(app);
      await pc.systemd.run(['stop']);
      pc.rows('ALTER TABLE "chat" RENAME COLUMN "cwd" TO "folder"');

      final status = await pc.runAsMacApps(app);

      expect(
        (status, whyNotStartedIn(pc.data)),
        (
          1,
          'it ended as it started, and its log says why: '
              '~/Library/Logs/Ruddr/server.log',
        ),
      );
    },
  );

  group(
    'Given Ruddr installed, its data with a chat in /work/atlas, and an update that renames the folder\'s column in the chats, which its server then can\'t read,',
    () {
      late LinuxPc pc;
      late String update;
      late List<Map<String, Object?>> versionBefore;

      setUpAll(() async {
        pc = await LinuxPc.create('migrated-then-ends');
        await pc.install(await pc.bundle('old'));
        pc.rows(_addsChatInAtlas);
        versionBefore = pc.rows(_version);
        update = await pc.bundle(
          'new',
          migration: 'ALTER TABLE "chat" RENAME COLUMN "cwd" TO "folder";',
        );
      });

      group('when it\'s updated,', () {
        late Ran updated;
        late bool answers;

        setUpAll(() async {
          updated = await pc.install(update);
          answers = await pc.answers();
        });

        test(
          'then the install fails, saying that the update was taken back and where its log is.',
          () {
            expect(
              (updated.code, updated.err),
              (1, _takenBack(_aStepFailed)),
              reason: pc.systemd.journal,
            );
          },
        );

        test('then the Ruddr before it is in whole, and answers.', () {
          expect(
            [pc.versions(), answers],
            [LinuxPc.wholeOf('old'), true],
            reason: pc.systemd.journal,
          );
        });

        test(
          'then your data is as it was, the chat\'s folder in its column.',
          () {
            expect(pc.rows(_version), versionBefore);
            expect(pc.rows(_chats), [
              {'cwd': '/work/atlas'},
            ]);
            expect(pc.updateFiles(), isEmpty);
          },
        );
      });
    },
  );

  test(
    'Given Ruddr installed, its data with a chat in /work/atlas, and an update whose migration fails as its server starts, and goes through as systemd starts that again before the install looks, renaming a column that the server then can\'t read, '
    'when it\'s updated, '
    'then the Ruddr before it runs whole on your data as it was.',
    () async {
      final pc = await LinuxPc.create('starts-twice');
      await pc.install(await pc.bundle('old'));
      pc.rows(_addsChatInAtlas);
      final versionBefore = pc.rows(_version);
      final update = await pc.bundle(
        'new',
        migration: 'ALTER TABLE "harbor" ADD COLUMN "depth" INTEGER;',
      );
      final goesThrough = await pc.bundle(
        'goes-through',
        migration: 'ALTER TABLE "chat" RENAME COLUMN "cwd" TO "folder";',
      );
      const sql = 'migrations/${LinuxPc.nextMigration}/migration.sql';
      pc.systemd.startsAgain(first: 'cp "$goesThrough/$sql" "${pc.data}/$sql"');

      final updated = await pc.install(update);
      final answers = await pc.answers();

      expect(
        [updated.code, pc.versions(), answers],
        [1, LinuxPc.wholeOf('old'), true],
        reason: pc.systemd.journal,
      );
      expect(pc.rows(_version), versionBefore);
      expect(pc.rows(_chats), [
        {'cwd': '/work/atlas'},
      ]);
      expect(pc.updateFiles(), isEmpty);
    },
  );

  group(
    'Given Ruddr installed, a call about a question in its data, and an update that renames the question\'s column in the calls, the last of your data that its server\'s start reads,',
    () {
      late LinuxPc pc;
      late String update;
      late List<Map<String, Object?>> versionBefore;

      setUpAll(() async {
        pc = await LinuxPc.create('last-step-ends');
        await pc.install(await pc.bundle('old'));
        pc.rows(_addsChatInAtlas);
        pc.rows(_addsCallAboutQuestion);
        versionBefore = pc.rows(_version);
        update = await pc.bundle(
          'new',
          migration: 'ALTER TABLE "call" RENAME COLUMN "item" TO "about";',
        );
      });

      group('when it\'s updated,', () {
        late Ran updated;
        late bool answers;

        setUpAll(() async {
          updated = await pc.install(update);
          answers = await pc.answers();
        });

        test(
          'then the install fails, saying that a step of the new server\'s start did.',
          () {
            expect(
              (updated.code, updated.err),
              (1, _takenBack(_aStepFailed)),
              reason: pc.systemd.journal,
            );
          },
        );

        test('then the Ruddr before it is in whole, and answers.', () {
          expect(
            [pc.versions(), answers],
            [LinuxPc.wholeOf('old'), true],
            reason: pc.systemd.journal,
          );
        });

        test(
          'then your data is as it was, the call\'s question in its column.',
          () {
            expect(pc.rows(_version), versionBefore);
            expect(pc.rows('SELECT "item" FROM "call"'), [
              {'item': 'question 7'},
            ]);
            expect(pc.updateFiles(), isEmpty);
          },
        );
      });
    },
  );

  group(
    'Given Ruddr installed on a disk with 1 MB free, an update that adds a table to its data, and data of over 1 MB,',
    () {
      late LinuxPc pc;
      late String update;
      late int? running;

      /// What the data and its log take now, in whole megabytes.
      int megabytes() =>
          [
                for (final name in [pc.database, '${pc.database}-wal'])
                  if (File(name) case final file when file.existsSync())
                    file.lengthSync(),
              ].reduce((all, each) => all + each) ~/
              1000000 +
          1;

      setUpAll(() async {
        pc = await LinuxPc.create('no-room');
        await pc.install(await pc.bundle('old'));
        pc.rows(_addsChatInAtlas);
        pc.rows('CREATE TABLE "tide" AS SELECT zeroblob(3000000) AS "water"');
        update = await pc.bundle(
          'new',
          migration: 'CREATE TABLE "harbor" ("id" INTEGER PRIMARY KEY);',
        );
        pc.onPath('df', '''
echo 'Filesystem 1024-blocks Used Available Capacity Mounted on'
echo '/dev/sda1 1000000 999000 1000 100% /'
''');
        running = pc.systemd.pid;
      });

      group('when it\'s updated,', () {
        late int before;
        late Ran updated;
        late int after;

        setUpAll(() async {
          before = megabytes();
          updated = await pc.install(update);
          after = megabytes();
        });

        test('then the install fails, saying that there\'s no room.', () {
          expect(updated.code, 1);
          // The server before it goes on writing, so its data can grow till the
          // install counts it.
          expect(
            [
              for (var takes = before; takes <= after; takes++)
                'install.sh: there\'s no room for the copy of your data that an '
                    'update keeps: it takes $takes MB, and 1 MB are free; the '
                    'service is as it was.\n',
            ],
            contains(updated.err),
          );
        });

        test(
          'then nothing changed, and the server before it never stopped.',
          () {
            expect(running, isNotNull);
            expect(
              [pc.versions(), pc.systemd.pid, pc.updateFiles()],
              [LinuxPc.wholeOf('old'), running, isEmpty],
            );
          },
        );
      });
    },
  );

  test(
    'Given Ruddr installed on a disk with room for an update\'s build or for a copy of its data, not for both, and an update that adds a table to it, '
    'when it\'s updated, '
    'then the install fails, saying that there\'s no room, and the server before it never stopped.',
    () async {
      final pc = await LinuxPc.create('room-for-one');
      await pc.install(await pc.bundle('old'));
      final update = await pc.bundle(
        'new',
        migration: 'CREATE TABLE "harbor" ("id" INTEGER PRIMARY KEY);',
      );
      pc.onPath('df', '''
if [ -e '${pc.data}/build.new/bundle' ]; then free=0; else free=1000000; fi
echo 'Filesystem 1024-blocks Used Available Capacity Mounted on'
echo "/dev/sda1 1000000 0 \$free 50% /"
''');
      final running = pc.systemd.pid;

      final updated = await pc.install(update);

      expect(updated.code, 1);
      expect(
        updated.err,
        matches(
          'install.sh: there\'s no room for the copy of your data that an '
          r'update keeps: it takes \d+ MB, and 0 MB are free; the service is '
          'as it was.\n',
        ),
      );
      expect(
        [pc.versions(), pc.systemd.pid, pc.updateFiles()],
        [LinuxPc.wholeOf('old'), running, isEmpty],
      );
    },
  );

  test(
    'Given Ruddr installed on a disk with room for an update\'s build and for a copy of its data, not for one of the agents\' CLI too, and an update that adds a table to it, '
    'when it\'s updated, '
    'then the install fails, saying that there\'s no room, and the server before it never stopped.',
    () async {
      final pc = await LinuxPc.create('room-but-for-the-cli');
      await pc.install(await pc.bundle('old', cliSize: 8000000));
      final update = await pc.bundle(
        'new',
        cliSize: 8000000,
        migration: 'CREATE TABLE "harbor" ("id" INTEGER PRIMARY KEY);',
      );
      const toSpare = 4000;
      pc.onDiskOf(
        pc.takes(pc.data) +
            pc.takes(pc.programs) +
            pc.takes(update) +
            pc.takes(pc.database) +
            toSpare,
      );
      final running = pc.systemd.pid;

      final updated = await pc.install(update);

      expect(updated.code, 1);
      expect(
        updated.err,
        matches(
          'install.sh: there\'s no room for the copy of your data that an '
          r'update keeps: it takes \d+ MB, and \d+ MB are free; the service is '
          'as it was.\n',
        ),
      );
      expect(
        [pc.versions(), pc.systemd.pid, pc.updateFiles()],
        [LinuxPc.wholeOf('old'), running, isEmpty],
      );
    },
  );

  test(
    'Given Ruddr installed, and an update whose server writes in your data with no migration, then fails, '
    'when it\'s updated, '
    'then the server before it runs again on your data with what was written, and no copy of it is left.',
    () async {
      final pc = await _installed('fails-unmigrated');

      final updated = await pc.install(
        await pc.bundle(
          'new',
          server: const StandInServer(
            writes: 'your data, and an answer',
            then: StandInServer.ends,
          ),
        ),
      );

      expect(
        [updated.code, _standing(pc)],
        [
          1,
          {..._oldRuns, 'data': 'your data, and an answer'},
        ],
      );
    },
  );

  test(
    'Given Ruddr installed, and an update whose build fills the disk as it\'s copied, '
    'when it\'s updated, '
    'then the install fails, saying once that no space is left, and the server before it never stopped (S953).',
    () async {
      final pc = await _installed('build-fills-disk');
      final update = await pc.bundle('new', server: const StandInServer());
      pc.onPath('cp', r'''
case "$*" in
  *build.new/bundle*)
    echo "cp: error writing 'main': No space left on device" >&2
    exit 1
    ;;
esac
exec /usr/bin/cp "$@"
''');
      final running = pc.systemd.pid;

      final updated = await pc.install(update);

      expect(
        (updated.code, updated.err),
        (
          1,
          'install.sh: copying bundle/ failed: No space left on device; '
              'the service is as it was.\n',
        ),
      );
      expect(
        [pc.versions(), pc.systemd.pid, pc.updateFiles()],
        [LinuxPc.wholeOf('old'), running, isEmpty],
      );
    },
  );

  group(
    'Given an update whose server migrated your data and loaded it, and couldn\'t write its port for anybody to ask it by, and whose install was cut short as it waited,',
    () {
      late LinuxPc pc;
      late List<Map<String, Object?>> versionBefore;

      setUpAll(() async {
        pc = await LinuxPc.create('never-answers');
        await pc.install(await pc.bundle('old'));
        pc.rows(_addsChatInAtlas);
        versionBefore = pc.rows(_version);
        await File('${pc.data}/port').delete();
        await Directory('${pc.data}/port/in the way').create(recursive: true);
        final install = await pc.startInstall(
          await pc.bundle(
            'new',
            migration: 'CREATE TABLE "harbor" ("id" INTEGER PRIMARY KEY);',
          ),
        );
        await until(
          () => File('${pc.database}.way-back').existsSync(),
          what: 'the new server to keep the copy',
        );
        // It looks for hc once its rows are loaded, and once more so later.
        final before = _looksForHc(pc);
        await until(
          () => _looksForHc(pc) > before + 1,
          what: 'the new server to have loaded its rows',
        );
        install.kill(ProcessSignal.sigkill);
        await LinuxPc.ranOf(install);
      });

      group('when the PC starts again,', () {
        setUpAll(() async {
          await pc.systemd.restartPc();
        });

        test('then the Ruddr before it runs whole on your data.', () {
          expect(pc.versions(), LinuxPc.wholeOf('old'));
          expect(pc.systemd.pid, isNotNull);
          expect(pc.rows(_version), versionBefore);
          expect(pc.updateFiles(), isEmpty);
        });
      });
    },
  );

  group(
    'Given Ruddr installed, and an update whose server ends once it has migrated your data,',
    () {
      late LinuxPc pc;
      late String update;

      setUpAll(() async {
        pc = await _installed('server-ends');
        update = await pc.bundle(
          'new',
          server: const StandInServer(
            migratesTo: 'your data, migrated',
            then: StandInServer.ends,
          ),
        );
      });

      group('when it\'s updated,', () {
        late Ran updated;

        setUpAll(() async {
          updated = await pc.install(update);
        });

        test('then the install says that the server ended.', () {
          expect(
            (updated.code, updated.err),
            (1, _takenBack('ended as it started')),
          );
        });

        test('then the Ruddr before it runs whole on your data.', () {
          expect(_standing(pc), _oldRuns);
        });
      });
    },
  );

  test(
    'Given Ruddr installed, the key it marks chats with, and an update whose server ends once it has migrated your data, '
    'when it\'s updated, '
    'then the update is taken back and that key is gone, so no mark given since the copy is known.',
    () async {
      final pc = await _installed('key-with-a-copy');
      final key = File('${pc.data}/marks.key');
      await key.writeAsString('the key');
      final update = await pc.bundle(
        'new',
        server: const StandInServer(
          migratesTo: 'your data, migrated',
          then: StandInServer.ends,
        ),
      );

      final updated = await pc.install(update);

      expect(updated.err, _takenBack('ended as it started'));
      expect(_standing(pc), _oldRuns);
      expect(key.existsSync(), isFalse);
    },
  );

  test(
    'Given Ruddr installed, a key that can\'t be deleted, a folder in its place, and an update whose server ends once it has migrated your data, '
    'when it\'s updated, '
    'then the Ruddr before it runs whole on your data all the same.',
    () async {
      final pc = await _installed('key-in-the-way');
      await Directory('${pc.data}/marks.key/in the way').create(
        recursive: true,
      );
      final update = await pc.bundle(
        'new',
        server: const StandInServer(
          migratesTo: 'your data, migrated',
          then: StandInServer.ends,
        ),
      );

      await pc.install(update);

      expect(_standing(pc), _oldRuns);
    },
  );

  test(
    'Given Ruddr installed, the key it marks chats with, and an update whose server ends with nothing to migrate, '
    'when it\'s updated, '
    'then the update is taken back and that key stays.',
    () async {
      final pc = await _installed('key-with-no-copy');
      final key = File('${pc.data}/marks.key');
      await key.writeAsString('the key');
      final update = await pc.bundle(
        'new',
        server: const StandInServer(then: StandInServer.ends),
      );

      final updated = await pc.install(update);

      expect(updated.err, _takenBack('ended as it started'));
      expect(key.readAsStringSync(), 'the key');
    },
  );

  group(
    'Given Ruddr installed, and an update whose server migrates your data and then never answers,',
    () {
      late LinuxPc pc;
      late String update;

      setUp(() async {
        pc = await _installed('server-hangs');
        update = await pc.bundle(
          'new',
          server: const StandInServer(
            migratesTo: 'your data, migrated',
            then: StandInServer.hangs,
          ),
        );
      });

      group('when it\'s updated by an install that waits 1 s,', () {
        late Ran updated;

        setUp(() async {
          updated = await pc.install(
            update,
            answerWithin: const Duration(seconds: 1),
          );
        });

        test('then the install says that the server never answered.', () {
          expect(
            (updated.code, updated.err),
            (1, _takenBack('hadn\'t answered after 1 s')),
          );
        });

        test('then the Ruddr before it runs whole on your data.', () {
          expect(_standing(pc), _oldRuns);
        });
      });

      group('when it\'s updated by an install told to stop as it waits,', () {
        late Ran updated;

        setUp(() async {
          final install = await pc.startInstall(update);
          final ran = LinuxPc.ranOf(install);
          await until(
            () => File('${pc.database}.way-back').existsSync(),
            what: 'the new server to migrate the data',
          );
          install.kill();
          updated = await ran;
        });

        test('then the install says so once it took the update back.', () {
          expect(
            (updated.code, updated.err),
            (1, _takenBack('hadn\'t answered when this install was stopped')),
          );
        });

        test('then the Ruddr before it runs whole on your data.', () {
          expect(_standing(pc), _oldRuns);
        });
      });

      group('when another install starts while one waits for that server,', () {
        late Ran another;
        late Ran first;

        setUp(() async {
          final install = await pc.startInstall(update);
          final ran = LinuxPc.ranOf(install);
          await until(
            () => File('${pc.database}.way-back').existsSync(),
            what: 'the new server to migrate the data',
          );
          another = await pc.install(update);
          install.kill();
          first = await ran;
        });

        test('then the second one is refused, and changes nothing.', () {
          expect(
            (another.code, another.err),
            (
              1,
              'install.sh: another install of Ruddr is at work here; nothing '
                  'changed. Run this one again once it ends.\n',
            ),
          );
        });

        test('then the first one still takes its update back.', () {
          expect(first.code, 1);
          expect(_standing(pc), _oldRuns);
        });
      });
    },
  );

  test(
    'Given Ruddr installed, and an update whose server answered itself, and is too busy since to answer anybody else, '
    'when it\'s updated, '
    'then the update stays, and nobody asks that server again (S942).',
    () async {
      final pc = await _installed('server-busy-since');
      final update = await pc.bundle(
        'new',
        server: const StandInServer(
          migratesTo: 'your data, migrated',
          answers: StandInServer.neverItsInstall,
        ),
      );

      pc.systemd.during(
        'restart',
        _waitsForTheTest,
        data: pc.data,
        after: true,
      );
      final ran = LinuxPc.ranOf(await pc.startInstall(update));
      await _waits(pc);
      await until(
        () => File('${pc.data}/build.old/.answered').existsSync(),
        what: 'its server to answer itself',
      );

      _goesOn(pc);
      final updated = await untilDone(ran, 'the install to end');

      expect(
        [updated.code, updated.err, _standing(pc), _asked(pc)],
        [0, '', _newRuns, false],
      );
    },
  );

  test(
    'Given Ruddr installed, and an update whose server answered itself as the install was told to stop, '
    'when the install goes on, '
    'then the update stays (S942).',
    () async {
      final pc = await _installed('answered-as-stopped');
      final update = await pc.bundle(
        'new',
        server: const StandInServer(
          migratesTo: 'your data, migrated',
          answers: StandInServer.neverItsInstall,
        ),
      );
      pc.systemd.during(
        'restart',
        _waitsForTheTest,
        data: pc.data,
        after: true,
      );
      final install = await pc.startInstall(update);
      final ran = LinuxPc.ranOf(install);
      await _waits(pc);
      await until(
        () => File('${pc.data}/build.old/.answered').existsSync(),
        what: 'its server to answer itself',
      );
      install.kill();

      _goesOn(pc);
      final updated = await untilDone(ran, 'the install to end');

      expect(
        [updated.code, updated.err, _standing(pc)],
        [0, '', _newRuns],
      );
    },
  );

  test(
    'Given Ruddr installed, and an update whose server answered itself just as the install gave it up, '
    'when the install ends that server, '
    'then the update stays, and its server runs again (S942).',
    () async {
      final pc = await _installed('answered-as-given-up');
      final update = await pc.bundle(
        'new',
        server: const StandInServer(
          migratesTo: 'your data, migrated',
          then: StandInServer.hangs,
        ),
      );
      pc.systemd.during(
        'kill',
        ': > build.old/.answered',
        data: pc.data,
      );

      final updated = await pc.install(
        update,
        answerWithin: const Duration(seconds: 1),
      );

      expect(
        [updated.code, updated.err, _standing(pc)],
        [0, '', _newRuns],
      );
    },
  );

  test(
    'Given Ruddr installed, and an update whose server never answered, and took what you did as its time was over, just as the install gave it up, '
    'when the install ends that server, '
    'then the update stays with what you did, and its server runs again (S942).',
    () async {
      final pc = await _installed('over-as-given-up');
      final update = await pc.bundle(
        'new',
        server: const StandInServer(
          migratesTo: 'your data, migrated',
          then: StandInServer.hangs,
        ),
      );
      pc.systemd.during(
        'kill',
        ': > build.old/.answered\n'
            'printf "your data, migrated, and what you did" > ruddr.db',
        data: pc.data,
      );

      final updated = await pc.install(
        update,
        answerWithin: const Duration(seconds: 1),
      );

      expect(
        [updated.code, updated.err, _standing(pc)],
        [
          0,
          '',
          {..._newRuns, 'data': 'your data, migrated, and what you did'},
        ],
      );
    },
  );

  test(
    'Given Ruddr installed, and an update whose server answered itself just as the install gave it up, and can\'t be started again, '
    'when the install ends that server, '
    'then the update stays, and the install says that its server couldn\'t be started (S942).',
    () async {
      final pc = await _installed('answered-not-started');
      final update = await pc.bundle(
        'new',
        server: const StandInServer(
          migratesTo: 'your data, migrated',
          then: StandInServer.hangs,
        ),
      );
      pc.systemd
        ..during(
          'kill',
          ': > build.old/.answered',
          data: pc.data,
        )
        ..during('start', 'exit 1', data: pc.data);

      final updated = await pc.install(
        update,
        answerWithin: const Duration(seconds: 1),
      );

      expect(
        [updated.code, updated.err, _standing(pc)],
        [
          1,
          'install.sh: The update is installed, with your data, but its '
              'server couldn\'t be started. Its log: '
              'journalctl --user-unit=ruddr-server\n',
          {..._newRuns, 'runs': false},
        ],
      );
    },
  );

  test(
    'Given Ruddr installed, and an update whose install is told to stop as it starts the new server, '
    'when that server is started, '
    'then the install takes the update back, and asks it nothing (S942).',
    () async {
      final pc = await _installed('stopped-at-restart');
      final update = await pc.bundle(
        'new',
        server: const StandInServer(
          migratesTo: 'your data, migrated',
          then: StandInServer.hangs,
          answers: StandInServer.neverItsInstall,
        ),
      );
      pc.systemd.during('restart', _waitsForTheTest, data: pc.data);
      final install = await pc.startInstall(update);
      final ran = LinuxPc.ranOf(install);
      await _waits(pc);
      install.kill();

      _goesOn(pc);
      final updated = await untilDone(ran, 'the install to end');

      expect(
        [updated.code, updated.err, _standing(pc), _asked(pc)],
        [
          1,
          _takenBack('hadn\'t answered when this install was stopped'),
          _oldRuns,
          false,
        ],
      );
    },
  );

  test(
    'Given Ruddr installed, and an update whose server hasn\'t answered, on a PC so busy that the install\'s ask itself takes minutes, '
    'when the install is told to stop as it asks, '
    'then the ask ends, and the install takes the update back and says so (S942).',
    () async {
      final pc = await _installed('server-too-busy');
      final update = await pc.bundle(
        'new',
        server: const StandInServer(
          migratesTo: 'your data, migrated',
          then: StandInServer.hangs,
          answers: StandInServer.neverItsInstall,
        ),
      );
      final install = await pc.startInstall(update);
      final ran = LinuxPc.ranOf(install);
      await until(() => _asked(pc), what: 'the install to ask it');

      install.kill();
      final updated = await untilDone(ran, 'the install to end');

      expect(
        [updated.code, updated.err, _standing(pc)],
        [
          1,
          _takenBack('hadn\'t answered when this install was stopped'),
          _oldRuns,
        ],
      );
    },
  );

  test(
    'Given Ruddr installed, and an update whose server refuses its first ask and would answer the next, '
    'when it\'s updated by an install that waits 1 s, '
    'then the update is taken back, as its time was over by then (S942).',
    () async {
      final pc = await _installed('answers-too-late');
      final update = await pc.bundle(
        'new',
        server: const StandInServer(
          migratesTo: 'your data, migrated',
          then: StandInServer.hangs,
          answers: StandInServer.atItsSecond,
        ),
      );

      final updated = await pc.install(
        update,
        answerWithin: const Duration(seconds: 1),
      );

      expect(
        [updated.code, updated.err, _standing(pc)],
        [1, _takenBack('hadn\'t answered after 1 s'), _oldRuns],
      );
    },
  );

  test(
    'Given Ruddr installed, and an update whose server refuses its first ask and would answer the next, on a PC so busy that its next look at the service lasts past the 5 s the install waits, '
    'when that look ends, '
    'then the install asks nothing more, and the update is taken back (S942).',
    () async {
      final pc = await _installed('look-past-the-time');
      final update = await pc.bundle(
        'new',
        server: const StandInServer(
          migratesTo: 'your data, migrated',
          then: StandInServer.hangs,
          answers: StandInServer.atItsSecond,
        ),
      );
      // The install's first look, which the test holds, then its second.
      pc.systemd.during('show', _waitsForTheTest, data: pc.data);
      final install = await pc.startInstall(
        update,
        answerWithin: const Duration(seconds: 5),
      );
      final ran = LinuxPc.ranOf(install);
      await _waits(pc);
      await until(
        () => File('${pc.data}/hangs').existsSync(),
        what: 'its server to run',
      );
      pc.systemd.during('show', _until6sAfterTheTest, data: pc.data);

      _goesOn(pc);
      final updated = await untilDone(ran, 'the install to end');

      expect(
        [updated.code, updated.err, _standing(pc)],
        [1, _takenBack('hadn\'t answered after 5 s'), _oldRuns],
      );
    },
  );

  test(
    'Given Ruddr installed, and an update whose server never answers, on a PC so busy that the install\'s next look at the service lasts past the 5 s it waits, '
    'when that server says that the update is done as the install looks, '
    'then the update stays, and that server runs on, never ended (S942).',
    () async {
      final pc = await _installed('done-past-the-time');
      final update = await pc.bundle(
        'new',
        server: const StandInServer(
          migratesTo: 'your data, migrated',
          then: StandInServer.hangs,
        ),
      );
      // The install's first look, which the test holds, then its second.
      pc.systemd.during('show', _waitsForTheTest, data: pc.data);
      final install = await pc.startInstall(
        update,
        answerWithin: const Duration(seconds: 5),
      );
      final ran = LinuxPc.ranOf(install);
      await _waits(pc);
      await until(
        () => File('${pc.data}/hangs').existsSync(),
        what: 'its server to run',
      );
      final server = pc.systemd.pid;
      pc.systemd.during(
        'show',
        '$_until6sAfterTheTest\n: > build.old/.answered',
        data: pc.data,
      );

      _goesOn(pc);
      final updated = await untilDone(ran, 'the install to end');

      expect(
        [updated.code, updated.err, _standing(pc), pc.systemd.pid],
        [0, '', _newRuns, server],
      );
    },
  );

  test(
    'Given Ruddr installed, so busy that its server\'s answer takes 30 s, and an update whose server ends as it starts, '
    'when it\'s updated, '
    'then the install says that the version before it runs again (S942).',
    () async {
      final pc = await _installed('version-before-busy');
      final update = await pc.bundle(
        'new',
        server: const StandInServer(
          then: StandInServer.ends,
          // The install asks by the new one's program.
          answers: StandInServer.after30s,
        ),
      );

      final updated = await pc.install(update, answerWithin: null);

      expect(
        [updated.code, updated.err, _standing(pc)],
        [1, _takenBack('ended as it started'), _oldRuns],
      );
    },
  );

  group(
    'Given Ruddr installed, its server one that answers at its first start alone, and an update whose server ends as it starts,',
    () {
      late LinuxPc pc;
      late String update;

      setUp(() async {
        pc = await _installed(
          'neither-answers',
          server: const StandInServer(
            then:
                'if [ -e ran ]; then ${StandInServer.hangs}fi\n'
                ': > ran\n${StandInServer.serves}',
          ),
        );
        update = await pc.bundle(
          'new',
          server: const StandInServer(then: StandInServer.ends),
        );
      });

      test(
        'when it\'s updated by an install that waits 1 s, '
        'then the install says that the one before it is back, and hasn\'t answered.',
        () async {
          final updated = await pc.install(
            update,
            answerWithin: const Duration(seconds: 1),
          );

          expect(
            [updated.code, updated.err, pc.versions()],
            [
              1,
              'The new server ended as it started.\n'
                  'The one before it hadn\'t answered after 1 s.\n'
                  'install.sh: The update didn\'t start, and neither did the '
                  'version before it. Your data is as it was. Its log: '
                  'journalctl --user-unit=ruddr-server\n',
              LinuxPc.wholeOf('old'),
            ],
          );
        },
      );
    },
  );

  group(
    'Given a version whose server ends as it\'s started again, and an update whose hooks can\'t be moved in,',
    () {
      late LinuxPc pc;
      late String update;

      setUp(() async {
        pc = await _installed(
          'swap-fails-old-ends',
          server: const StandInServer(
            then:
                'if [ -e ran ]; then ${StandInServer.ends}fi\n'
                ': > ran\n${StandInServer.serves}',
          ),
        );
        update = await pc.bundle('new', server: const StandInServer());
        pc.onPath('mv', r'''
case "$*" in
  *'/build.new/hooks '*) exit 25 ;;
esac
exec /usr/bin/mv "$@"
''');
      });

      test(
        'when it\'s updated, '
        'then the install says that the one before it is back, but ended as it started, and never that nothing changed (S953).',
        () async {
          final updated = await pc.install(update);

          expect(
            [updated.code, updated.err, pc.versions()],
            [
              1,
              'install.sh: The update couldn\'t be installed. The version '
                  'before it is back, but ended as it started. Run this '
                  'again. Its log: journalctl --user-unit=ruddr-server\n',
              LinuxPc.wholeOf('old'),
            ],
          );
        },
      );
    },
  );

  group(
    'Given a PC with no Ruddr, and a bundle whose server ends once it has made its data,',
    () {
      late LinuxPc pc;
      late String bundle;

      setUpAll(() async {
        pc = await LinuxPc.create('first-install-fails');
        bundle = await pc.bundle(
          'new',
          server: const StandInServer(
            then: 'printf "the first data" > ruddr.db\n${StandInServer.ends}',
          ),
        );
      });

      group('when it\'s installed,', () {
        late Ran installed;

        setUpAll(() async {
          installed = await pc.install(bundle);
        });

        test('then the install says that it was taken back.', () {
          expect(
            (installed.code, installed.err),
            (
              1,
              'The new server ended as it started.\n'
                  'install.sh: Ruddr\'s server didn\'t start, so nothing was '
                  'installed. Its log: journalctl --user-unit=ruddr-server\n',
            ),
          );
        });

        test('then nothing of it is there.', () {
          expect(
            [pc.versions(), Directory(pc.data).listSync()],
            [isEmpty, isEmpty],
          );
        });
      });
    },
  );

  group(
    'Given Ruddr installed and updated once since, each update migrating your data,',
    () {
      late LinuxPc pc;

      setUpAll(() async {
        pc = await _installed('updated-twice');
        await pc.install(
          await pc.bundle(
            'second',
            server: const StandInServer(migratesTo: 'your data, second'),
          ),
        );
      });

      group('when it\'s updated again,', () {
        late Ran updated;

        setUpAll(() async {
          updated = await pc.install(
            await pc.bundle(
              'third',
              server: const StandInServer(migratesTo: 'your data, third'),
            ),
          );
        });

        test('then one copy stays, of the data before that update.', () {
          expect((updated.code, updated.err), (0, ''));
          expect(
            [
              pc.updateFiles(),
              File('${pc.database}.before-update').readAsStringSync(),
              File(pc.database).readAsStringSync(),
            ],
            [
              ['build.before', 'ruddr.db.before-update'],
              'your data, second',
              'your data, third',
            ],
          );
        });
      });
    },
  );

  group('Given Ruddr installed, and an update that would go well,', () {
    late LinuxPc pc;
    late String update;

    setUp(() async {
      pc = await _installed('cut-short');
      update = await pc.bundle(
        'new',
        server: const StandInServer(migratesTo: 'your data, migrated'),
      );
    });

    test('when the PC goes down as the new unit went in, and starts again, '
        'then the Ruddr before it runs whole on your data.', () async {
      await pc.installKilledAfterMove(
        update,
        moved: '/ruddr-server.service.new',
        to: '/ruddr-server.service',
      );
      await pc.systemd.restartPc();

      expect(_standing(pc), _oldRuns);
    });

    test(
      'when the PC goes down with the old server set aside and none in its place, and starts again, '
      'then the Ruddr before it runs whole on your data.',
      () async {
        await pc.installKilledAfterMove(
          update,
          moved: '/ruddr/bundle',
          to: '/build.old/bundle',
        );
        await pc.systemd.restartPc();

        expect(_standing(pc), _oldRuns);
      },
    );

    test(
      'when the PC goes down with the new server in beside the old hooks, and starts again, '
      'then the Ruddr before it runs whole on your data.',
      () async {
        await pc.installKilledAfterMove(
          update,
          moved: '/build.new/migrations',
          to: '/ruddr/migrations',
        );
        await pc.systemd.restartPc();

        expect(_standing(pc), _oldRuns);
      },
    );

    test(
      'when the PC goes down with all of it in and its server not started, and starts again, '
      'then the Ruddr before it runs whole on your data.',
      () async {
        await pc.installKilledAfterMove(
          update,
          moved: '/.ruddr.new',
          to: '/.local/bin/ruddr',
        );
        await pc.systemd.restartPc();

        expect(_standing(pc), _oldRuns);
      },
    );

    test(
      'when the PC goes down once the new server has started and before the install ended, and starts again, '
      'then the new Ruddr runs whole on the data it migrated.',
      () async {
        await pc.installKilledAfterMove(
          update,
          moved: '/ruddr.db.way-back',
          to: '/ruddr.db.before-update',
        );
        await pc.systemd.restartPc();

        expect(_standing(pc), {
          'versions': LinuxPc.wholeOf('new'),
          'runs': true,
          'data': 'your data, migrated',
          'left': ['build.before', 'ruddr.db.before-update'],
        });
      },
    );
  });

  group(
    'Given Ruddr installed, and an update whose server ends once it has migrated your data, and whose taking back the PC cut short with the old server back and the old config not,',
    () {
      late LinuxPc pc;

      setUp(() async {
        pc = await _installed('put-back-cut-short');
        await pc.installKilledAfterMove(
          await pc.bundle(
            'new',
            server: const StandInServer(
              migratesTo: 'your data, migrated',
              then: StandInServer.ends,
            ),
          ),
          moved: '/build.old/bundle',
          to: '/ruddr/bundle',
        );
      });

      test('when the PC starts again, '
          'then the Ruddr before it runs whole on your data.', () async {
        await pc.systemd.restartPc();

        expect(_standing(pc), _oldRuns);
      });
    },
  );

  group(
    'Given Ruddr installed, and an update that the PC cut short as it waited for its server, which had migrated your data,',
    () {
      late LinuxPc pc;

      setUp(() async {
        pc = await _installed('wait-cut-short');
        final install = await pc.startInstall(
          await pc.bundle(
            'new',
            server: const StandInServer(
              migratesTo: 'your data, migrated',
              then: StandInServer.hangs,
            ),
          ),
        );
        await until(
          () => File('${pc.database}.way-back').existsSync(),
          what: 'the new server to migrate the data',
        );
        install.kill(ProcessSignal.sigkill);
        await LinuxPc.ranOf(install);
      });

      test('when the PC starts again, '
          'then the Ruddr before it runs whole on your data.', () async {
        await pc.systemd.restartPc();

        expect(_standing(pc), _oldRuns);
      });

      test('when Ruddr is uninstalled, '
          'then your data stays as it was before the update.', () async {
        final removed = await pc.runInstalled('uninstall.sh');

        expect(
          (removed.code, File(pc.database).readAsStringSync()),
          (0, 'your data'),
          reason: removed.err,
        );
        expect(pc.updateFiles(), isEmpty);
      });

      test(
        'when a backup is put in place, '
        'then the Ruddr before it runs whole on the backup\'s data.',
        () async {
          final backup = '${pc.root}/backup.tar.gz';
          await File('${pc.root}/ruddr.db').writeAsString('the backup\'s data');
          await Process.run('tar', ['-czf', backup, '-C', pc.root, 'ruddr.db']);

          final restored = await pc.runInstalled('restore.sh', [backup]);

          expect(restored.code, 0, reason: restored.err);
          expect(_standing(pc), {
            'versions': LinuxPc.wholeOf('old'),
            'runs': true,
            'data': 'the backup\'s data',
            'left': isEmpty,
          });
        },
      );
    },
  );
}

/// Adds a chat in /work/atlas.
const _addsChatInAtlas = '''
INSERT INTO "chat" ("agentKind", "cwd", "createdAt", "avatarSeed")
VALUES ('claude', '/work/atlas', 1794031258000, 'as56')
''';

/// Adds a call about question 7 of that chat.
const _addsCallAboutQuestion = '''
INSERT INTO "call" ("type", "item", "chatId", "at")
VALUES ('decision', 'question 7', 1, 1794031258000)
''';

/// The folder of each chat, by its column's name before any update here.
const _chats = 'SELECT "cwd" FROM "chat"';

/// The version Ruddr's data was last migrated to.
const _version =
    'SELECT "version" FROM "serverpod_migrations" WHERE "module" = \'ruddr\'';

/// How many times a server on [pc] looked for hc's core and found none, as
/// its log says.
int _looksForHc(LinuxPc pc) =>
    'HcUnavailableException'.allMatches(pc.systemd.journal).length;

/// How a server fares whose start threw.
const _aStepFailed = 'ended as it started, as a step of its start failed';

/// What install.sh says of an update whose server [fared] so, once the one
/// before it answers.
String _takenBack(String fared) =>
    'The new server $fared.\n'
    'install.sh: The update didn\'t start, so the version before it runs '
    'again, with your data. Its log: journalctl --user-unit=ruddr-server\n';

/// A PC with Ruddr installed, from the bundle `old`, whose server is a
/// stand-in, [server], and whose data is `your data`.
Future<LinuxPc> _installed(
  String name, {
  StandInServer server = const StandInServer(),
}) async {
  final pc = await LinuxPc.create(name);
  await Directory(pc.data).create(recursive: true);
  await File(pc.database).writeAsString('your data');
  await pc.install(await pc.bundle('old', server: server));
  return pc;
}

/// How Ruddr stands on [pc]: the bundle of each thing it's made of, whether
/// its service runs, what its data is, and what an update left there.
Map<String, Object> _standing(LinuxPc pc) => {
  'versions': pc.versions(),
  'runs': pc.systemd.pid != null,
  'data': File(pc.database).readAsStringSync(),
  'left': pc.updateFiles(),
};

/// What the shell runs to wait for the test: it says that it waits, until the
/// test has it go on ([_waits], [_goesOn]).
const _waitsForTheTest =
    ': > waits\nwhile [ ! -e goes-on ]; do sleep 0.05; done';

/// What the shell runs to hold a command until 6 s after the test had the one
/// before go on ([_goesOn]), by the machine's clock.
const _until6sAfterTheTest =
    r'while [ "$(($(date +%s) - $(stat -c %Y goes-on)))" -lt 7 ]; do '
    'sleep 0.05; done';

Future<void> _waits(LinuxPc pc) => until(
  () => File('${pc.data}/waits').existsSync(),
  what: 'the service\'s restart to wait',
);

void _goesOn(LinuxPc pc) => File('${pc.data}/goes-on').writeAsStringSync('');

/// Whether an install waited for [pc]'s server to answer it.
bool _asked(LinuxPc pc) => File('${pc.data}/asked').existsSync();

/// The update, running whole on your data as it migrated it.
final Map<String, Object> _newRuns = {
  'versions': LinuxPc.wholeOf('new'),
  'runs': true,
  'data': 'your data, migrated',
  'left': const ['build.before', 'ruddr.db.before-update'],
};

/// The Ruddr before the update, running whole on your data.
final Map<String, Object> _oldRuns = {
  'versions': LinuxPc.wholeOf('old'),
  'runs': true,
  'data': 'your data',
  'left': const <String>[],
};
