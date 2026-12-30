@Timeout(Duration(minutes: 5))
library;

import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart' show until;
import '../support/executables.dart' show writeExecutable;
import 'support/linux_pc.dart';

/// Going back to the version before an update that was accepted (S862): what
/// install.sh keeps of it, for how long, and what `install.sh --back` does,
/// by your hand alone. With stand-in servers.
void main() {
  group(
    'Given an update of Ruddr that changed your data, and what you wrote since,',
    () {
      late LinuxPc pc;

      setUp(() async {
        pc = await _updated('written-since');
        await File(pc.database).writeAsString('your data, and today\'s');
      });

      group('when you go back,', () {
        late Ran went;

        setUp(() async {
          went = await pc.runInstalled('install.sh', ['--back']);
        });

        test(
          'then it says where what it replaced is, and how to put it in.',
          () {
            final aside = pc.setAside().folder;

            expect(
              (went.code, went.out, went.err),
              (
                0,
                'The version before runs again. What it replaced is in $aside; '
                    'to put that in again, run: sh \'$aside/install.sh\'\n',
                '',
              ),
            );
          },
        );

        test('then the version before runs whole, on your data as it is.', () {
          expect(_standing(pc), _oldOn('your data, and today\'s'));
        });

        test('then its scripts are its own.', () {
          expect(LinuxPc.scriptsIn(pc.data), _scriptsOf('old'));
        });

        test('then the version it replaced is set aside whole.', () {
          final aside = pc.setAside();

          expect(
            [aside.versions, LinuxPc.scriptsIn(aside.folder)],
            [LinuxPc.wholeOf('new'), _scriptsOf('new')],
          );
        });
      });

      test(
        'when you go back, and put in what it set aside, '
        'then the new version runs whole again.',
        () async {
          await pc.runInstalled('install.sh', ['--back']);
          final aside = pc.setAside().folder;

          await Process.run('mv', [aside, '${pc.root}/new']);
          final again = await pc.install('${pc.root}/new');

          expect([again.code, pc.versions()], [0, LinuxPc.wholeOf('new')]);
        },
      );

      group('when you go back on the data from before the update,', () {
        setUp(() async {
          await File('${pc.database}-wal').writeAsString('its journal');
          await File('${pc.data}/marks.key').writeAsString('its key');
          final went = await pc.runInstalled('install.sh', [
            '--back',
            '--data-before',
          ]);
          expect((went.code, went.err), (0, ''));
        });

        test('then the version before runs whole, on that data.', () {
          expect(_standing(pc), {
            ..._oldOn('your data'),
            'left': const <String>[],
          });
        });

        test('then the key the server marks chats with is gone.', () {
          expect(File('${pc.data}/marks.key').existsSync(), isFalse);
        });

        test('then today\'s data is set aside whole, its journal too.', () {
          final aside = pc.setAside().folder;

          expect(
            [
              File('$aside/ruddr.db').readAsStringSync(),
              File('$aside/ruddr.db-wal').readAsStringSync(),
              File('${pc.database}-wal').existsSync(),
            ],
            ['your data, and today\'s', 'its journal', false],
          );
        });
      });
    },
  );

  group('Given an update of Ruddr whose server has run for an hour,', () {
    late LinuxPc pc;

    setUp(() async {
      pc = await _updated('stood');
      await File(pc.database).writeAsString('your data, and today\'s');
      await pc.runInstalled('install.sh', ['--stood']);
    });

    test(
      'when its hour is over, '
      'then the version before is gone, and the data from before it stays.',
      () {
        expect(_standing(pc), _newOn('your data, and today\'s', kept: false));
      },
    );

    test(
      'when you go back, '
      'then it says that there\'s no version to go back to, and nothing changed.',
      () async {
        final went = await pc.runInstalled('install.sh', ['--back']);

        expect(
          [went.code, went.err, _standing(pc)],
          [
            1,
            'install.sh: there\'s no version before to go back to: it stays '
                'until the one after it has run for an hour; nothing changed.\n',
            _newOn('your data, and today\'s', kept: false),
          ],
        );
      },
    );

    group('when you go back on the data from before the update,', () {
      late Ran went;

      setUp(() async {
        went = await pc.runInstalled('install.sh', ['--back', '--data-before']);
      });

      test('then it says where that data is, and what puts it back.', () {
        expect(
          (went.code, went.err),
          (
            1,
            'install.sh: the version before is gone, and its data from '
                'before the update is what\'s left, in '
                '${pc.database}.before-update. To put that under the version '
                'that runs, run: sh \'${pc.data}/restore.sh\' '
                '\'${pc.database}.before-update\'; nothing changed.\n',
          ),
        );
      });

      test('then nothing changed.', () {
        expect(_standing(pc), _newOn('your data, and today\'s', kept: false));
      });
    });

    test('when you run what it says puts that data back, '
        'then the new version runs on it.', () async {
      final restored = await pc.runInstalled('restore.sh', [
        '${pc.database}.before-update',
      ]);

      // Which it migrates as it starts.
      await until(
        () => _dataOf(pc) == 'your data, migrated',
        what: 'the new version to migrate that data',
      );

      expect(
        [restored.code, pc.systemd.pid != null, pc.versions()],
        [0, true, LinuxPc.wholeOf('new')],
      );
    });
  });

  group('Given an update of Ruddr that was accepted,', () {
    late LinuxPc pc;

    setUp(() async {
      pc = await _updated('updated-again');
    });

    test(
      'when another update fails, '
      'then the way back to the version before the first one stays.',
      () async {
        final failed = await pc.install(
          await pc.bundle(
            'newest',
            server: const StandInServer(
              migratesTo: 'your data, migrated twice',
              then: StandInServer.ends,
            ),
          ),
        );
        await pc.runInstalled('install.sh', ['--back', '--data-before']);

        expect([failed.code, _standing(pc)], [1, _oldOn('your data')]);
      },
    );

    test('when another update is accepted, '
        'then the version before that one is what you go back to.', () async {
      await pc.install(
        await pc.bundle(
          'newest',
          server: const StandInServer(migratesTo: 'your data, migrated twice'),
        ),
      );
      await pc.runInstalled('install.sh', ['--back', '--data-before']);

      expect(
        [pc.versions(), File(pc.database).readAsStringSync()],
        [LinuxPc.wholeOf('new'), 'your data, migrated'],
      );
    });
  });

  test(
    'Given an update that wrote in your data with no migration, and was accepted, '
    'when you go back on the data from before it, '
    'then the version before runs whole on that data.',
    () async {
      final pc = await _updated(
        'no-migration',
        update: const StandInServer(writes: 'your data, and an answer'),
      );

      final went = await pc.runInstalled('install.sh', [
        '--back',
        '--data-before',
      ]);

      expect([went.code, _standing(pc)], [0, _oldOn('your data')]);
    },
  );

  test(
    'Given an update whose copy of your data from before it you deleted, '
    'when you go back on that data, '
    'then it says that there\'s none, and nothing changed.',
    () async {
      final pc = await _updated('no-copy');
      await File('${pc.database}.before-update').delete();

      final went = await pc.runInstalled('install.sh', [
        '--back',
        '--data-before',
      ]);

      expect(
        [went.code, went.err, pc.versions()],
        [
          1,
          'install.sh: there\'s no copy of your data from before that update '
              'in ${pc.database}.before-update; nothing changed.\n',
          LinuxPc.wholeOf('new'),
        ],
      );
    },
  );

  group(
    'Given an update whose server says that the version before was never started on such data,',
    () {
      late LinuxPc pc;

      setUp(() async {
        pc = await _updated(
          'never-tried',
          update: const StandInServer(
            migratesTo: 'your data, migrated',
            notBackOnData: 'its server was never started on such data',
          ),
        );
      });

      test(
        'when you go back, '
        'then it says why it can\'t on today\'s data, and nothing changed.',
        () async {
          final went = await pc.runInstalled('install.sh', ['--back']);

          expect(
            [went.code, went.err, _standing(pc)],
            [
              1,
              'install.sh: the version before can\'t go back on your data as it '
                  'is today: its server was never started on such data. '
                  'install.sh --back --data-before goes back on the data from '
                  'before the update, with nothing done since; nothing changed.\n',
              _newOn('your data, migrated'),
            ],
          );
        },
      );

      test('when you go back on the data from before the update, '
          'then the version before runs whole on that.', () async {
        await pc.runInstalled('install.sh', ['--back', '--data-before']);

        expect(_standing(pc), _oldOn('your data'));
      });
    },
  );

  group(
    'Given an update of Ruddr, the version before it one that starts as a server whatever it is asked, with no install.sh and no start that takes up an install,',
    () {
      late LinuxPc pc;

      setUp(() async {
        pc = await _updated('before-s814');
        final before = '${pc.data}/build.before';
        writeExecutable(
          '$before/bundle/bin/main',
          '#!/bin/sh\necho \$\$ > "\$PWD/serves"\nexec sleep 600\n',
        );
        await File('$before/install.sh').delete();
        await File('$before/install.sh.none').writeAsString('');
        final unit = File('$before/ruddr-server.service');
        await unit.writeAsString(
          (await unit.readAsLines())
              .where(
                (line) => !RegExp('^ExecSt(artPre|opPost)=').hasMatch(line),
              )
              .map((line) => '$line\n')
              .join(),
        );
      });

      test(
        'when you go back, '
        'then it runs whole on your data, with no install.sh beside it.',
        () async {
          final went = await pc.runInstalled('install.sh', ['--back']);

          expect(
            [went.code, _standing(pc), LinuxPc.scriptsIn(pc.data)],
            [
              0,
              _oldOn('your data, migrated'),
              {'uninstall.sh': 'old', 'restore.sh': 'old'},
            ],
          );
        },
      );

      test(
        'when the PC goes down as its unit went in, and starts again, '
        'then it runs whole on your data.',
        () async {
          await _cutShort(
            pc,
            ['--back'],
            moved: '/ruddr-server.service.new',
            to: '/ruddr-server.service',
          );
          await pc.systemd.restartPc();

          expect(
            [pc.versions(), pc.systemd.pid != null, _dataOf(pc)],
            [LinuxPc.wholeOf('old'), true, 'your data, migrated'],
          );
        },
      );

      test(
        'when the PC goes down as its unit went in, starts again, and the next update is accepted, '
        'then that one runs whole on the data since.',
        () async {
          await _cutShort(
            pc,
            ['--back', '--data-before'],
            moved: '/ruddr-server.service.new',
            to: '/ruddr-server.service',
          );
          await pc.systemd.restartPc();
          await File(pc.database).writeAsString('your data, a week on');
          final updated = await pc.install(
            await pc.bundle('newest', server: const StandInServer()),
          );

          expect(
            [updated.code, pc.versions(), _dataOf(pc)],
            [0, LinuxPc.wholeOf('newest'), 'your data, a week on'],
          );
        },
      );
    },
  );

  group(
    'Given an update of Ruddr that changed your data, and you going back on the data from before it,',
    () {
      late LinuxPc pc;

      setUp(() async {
        pc = await _updated('cut-short');
      });

      // Each of these ends as if it had never been cut short.
      Future<Map<String, Object>> cutShort({
        required String moved,
        required String to,
      }) async {
        await _cutShort(pc, ['--back', '--data-before'], moved: moved, to: to);
        await pc.systemd.restartPc();
        return _standing(pc);
      }

      test('when the PC goes down as it began, and starts again, '
          'then the version before runs whole on that data.', () async {
        expect(
          await cutShort(
            moved: '/build.before/.back.part',
            to: '/build.before/.back',
          ),
          _oldOn('your data'),
        );
      });

      test(
        'when the PC goes down with the new server set aside and none in its place, and starts again, '
        'then the version before runs whole on that data.',
        () async {
          expect(
            await cutShort(moved: '/ruddr/bundle', to: '/bundle'),
            _oldOn('your data'),
          );
        },
      );

      test(
        'when the PC goes down with the old server in beside the new hooks, and starts again, '
        'then the version before runs whole on that data.',
        () async {
          expect(
            await cutShort(
              moved: '/build.before/migrations',
              to: '/ruddr/migrations',
            ),
            _oldOn('your data'),
          );
        },
      );

      test(
        'when the PC goes down with today\'s data set aside and none in its place, and starts again, '
        'then the version before runs whole on the data from before the update.',
        () async {
          expect(
            await cutShort(moved: '/ruddr/ruddr.db', to: '/ruddr.db'),
            _oldOn('your data'),
          );
        },
      );

      test(
        'when the PC goes down with the data from before the update in, and starts again, '
        'then the version before runs whole on it.',
        () async {
          expect(
            await cutShort(
              moved: '/ruddr.db.before-update',
              to: '/ruddr/ruddr.db',
            ),
            _oldOn('your data'),
          );
        },
      );

      test(
        'when the PC goes down as the agents\' CLI went in, and starts again, '
        'then the version before runs whole on that data.',
        () async {
          expect(
            await cutShort(moved: '/.ruddr.new', to: '/.local/bin/ruddr'),
            _oldOn('your data'),
          );
        },
      );

      test('when the PC goes down as its unit went in, and starts again, '
          'then the version before runs whole on that data.', () async {
        expect(
          await cutShort(
            moved: '/ruddr-server.service.new',
            to: '/ruddr-server.service',
          ),
          _oldOn('your data'),
        );
      });

      test(
        'when the PC goes down at the first moment its install.sh isn\'t the new version\'s, and starts again, '
        'then the version before runs whole on that data.',
        () async {
          await pc.killedOnceChanged(
            () => pc.runInstalled('install.sh', ['--back', '--data-before']),
            '${pc.data}/install.sh',
          );
          await pc.systemd.restartPc();

          expect(_standing(pc), _oldOn('your data'));
        },
      );

      test(
        'when the PC goes down with the new server set aside, and you go back again before it starts, '
        'then the version before runs whole on that data.',
        () async {
          await _cutShort(
            pc,
            ['--back', '--data-before'],
            moved: '/ruddr/bundle',
            to: '/bundle',
          );
          final again = await pc.runInstalled('install.sh', ['--back']);

          expect([again.code, _standing(pc)], [0, _oldOn('your data')]);
        },
      );
    },
  );

  group('Given that you went back from build 2,', () {
    late LinuxPc pc;

    setUp(() async {
      pc = await _updated('went-back', build: 2);
      await pc.runInstalled('install.sh', ['--back', '--data-before']);
    });

    test('when the app puts in by itself build 2, which it carries, '
        'then it\'s refused, and the version before runs on.', () async {
      final ran = await pc.install('${pc.root}/bundles/new', unasked: true);

      expect(
        [ran.code, ran.err, pc.versions(), pc.systemd.pid != null],
        [
          1,
          'install.sh: You went back from this version, so it\'s installed '
              'again only when you ask.\n',
          LinuxPc.wholeOf('old'),
          true,
        ],
      );
    });

    test('when you have the app put build 2 in, '
        'then it goes in.', () async {
      final ran = await pc.install('${pc.root}/bundles/new');

      expect([ran.code, pc.versions()], [0, LinuxPc.wholeOf('new')]);
    });

    test('when the app puts in by itself build 3, '
        'then it goes in.', () async {
      final ran = await pc.install(
        await pc.bundle('newest', server: const StandInServer(), build: 3),
        unasked: true,
      );

      expect([ran.code, pc.versions()], [0, LinuxPc.wholeOf('newest')]);
    });
  });

  test(
    'Given that you went back from an update on the data from before it, '
    'when you uninstall Ruddr, '
    'then your data stays, today\'s too, and no build.',
    () async {
      final pc = await _updated('uninstalled');
      await pc.runInstalled('install.sh', ['--back', '--data-before']);
      final aside = pc.setAside().folder;

      final removed = await pc.runInstalled('uninstall.sh');

      expect(
        [
          removed.code,
          File(pc.database).readAsStringSync(),
          [for (final each in Directory(aside).listSync()) each.path],
          pc.versions(),
        ],
        [
          0,
          'your data',
          ['$aside/ruddr.db'],
          <String, String>{},
        ],
      );
    },
  );
}

/// A PC [name] whose Ruddr, old, was updated to new, [update] its server and
/// [build] its number, and accepted.
Future<LinuxPc> _updated(
  String name, {
  StandInServer update = const StandInServer(migratesTo: 'your data, migrated'),
  int? build,
}) async {
  final pc = await LinuxPc.create(name);
  await Directory(pc.data).create(recursive: true);
  await File(pc.database).writeAsString('your data');
  await pc.install(await pc.bundle('old', server: const StandInServer()));
  final updated = await pc.install(
    await pc.bundle('new', server: update, build: build),
  );
  if (updated.code != 0) throw StateError(updated.err);
  return pc;
}

/// Goes back on [pc] with [arguments], cut short once it has moved a path
/// ending in [moved] to one ending in [to].
Future<void> _cutShort(
  LinuxPc pc,
  List<String> arguments, {
  required String moved,
  required String to,
}) => pc.killedAfterMove(
  () => pc.runInstalled('install.sh', arguments),
  moved: moved,
  to: to,
);

String _dataOf(LinuxPc pc) => File(pc.database).readAsStringSync();

/// How Ruddr stands on [pc]: the bundle of each thing it's made of, whether
/// its service runs, what its data is, and what an update left there.
Map<String, Object> _standing(LinuxPc pc) => {
  'versions': pc.versions(),
  'runs': pc.systemd.pid != null,
  'data': _dataOf(pc),
  'left': pc.updateFiles(),
};

/// The version before the update, running whole on [data], none of the way
/// back left. The copy from before the update is left where it isn't [data].
Map<String, Object> _oldOn(String data) => {
  'versions': LinuxPc.wholeOf('old'),
  'runs': true,
  'data': data,
  'left': [if (data != 'your data') 'ruddr.db.before-update'],
};

/// The new version, running whole on [data], with the data from before it
/// and, while it's [kept], the version before.
Map<String, Object> _newOn(String data, {bool kept = true}) => {
  'versions': LinuxPc.wholeOf('new'),
  'runs': true,
  'data': data,
  'left': [if (kept) 'build.before', 'ruddr.db.before-update'],
};

Map<String, String> _scriptsOf(String bundle) => {
  for (final script in ['install.sh', 'uninstall.sh', 'restore.sh'])
    script: bundle,
};
