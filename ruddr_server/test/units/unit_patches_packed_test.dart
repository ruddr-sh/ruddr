import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/put_executables.dart';
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/unit_world.dart';

/// The patches nobody works on any more are packed a week on, a few at a time,
/// while nothing reads them (S863), and `ruddr unit show` gives one back at the
/// path it had.
void main() {
  withServerpod('A unit\'s old patches', (sessionBuilder, _) {
    late DateTime clock;
    late UnitWorld world;
    late Teammate coordinator;
    late Teammate implementer;
    late Teammate reviewer;

    setUp(() async {
      clock = DateTime.now();
      world = await UnitWorld.start(
        sessionBuilder,
        team: '$quietTeam\nprojects:\n  app:\n    branch: main\n',
        now: () => clock,
      );
      coordinator = await world.coordinator();
      implementer = await world.member(
        coordinator,
        'implementer',
        name: 'server-implementer',
      );
      reviewer = await world.member(
        coordinator,
        'reviewer',
        name: 'server-reviewer',
      );
    });

    /// The path of [unit]'s patch, its first round's.
    String patchOf(String unit) =>
        world.units.files.patchOf(coordinator.chatId, unit, 1);

    /// The server's look for old patches [days] on.
    Future<void> looksAfter({required int days}) async {
      clock = clock.add(Duration(days: days));
      await world.units.packOldPatches();
    }

    /// Hands in [unit], writing [file] with 3,000 lines, and passes it, built
    /// over [over] when given (mechanics only).
    Future<void> passed(String unit, String file, {String? over}) async =>
        world.passedWith(
          coordinator,
          implementer,
          reviewer,
          unit,
          await world.patchWriting(coordinator, {
            file: [for (var n = 0; n < 3000; n++) '$unit line $n\n'].join(),
          }),
          over: over,
        );

    /// The coordinator drops [unit], and each member it worked with is told so
    /// and rests again (mechanics only).
    Future<void> dropped(String unit) async {
      await world.units.drop(coordinator.token, unit);
      for (final member in [implementer, reviewer]) {
        await world.watchWith(member, '$unit was dropped');
        await world.endTurn(member);
      }
    }

    group(
      'Given S1, dropped, and S2, landing, its commit waiting in its repository\'s pre-commit hook,',
      () {
        late String signals;

        setUp(() async {
          await passed('S1', 'a.txt');
          await dropped('S1');
          await passed('S2', 'b.txt');
          signals = await gatedFolder();
          await putExecutable(
            '${world.repositoryOf(coordinator)}/.git/hooks/pre-commit',
            '#!/bin/sh\n'
                'case "\$PWD" in */.ruddr/land_*)\n'
                '  touch $signals/held\n'
                '  read go < $signals/gate\n'
                ';; esac\n',
          );
          await world.units.land(coordinator.token, [
            'S2',
          ], message: 'feat: Add S2\'s lines');
          await until(
            File('$signals/held').existsSync,
            what: 'S2\'s commit under way',
          );
        });

        test(
          'when the server looks for old patches 8 days on, before the commit goes on and once S2 landed, '
          'then S1\'s patch stands at its path at the first look, and is packed at the second.',
          () async {
            await looksAfter(days: 8);
            final during = File(patchOf('S1')).existsSync();
            await say(signals, 'go');
            await world.units.lands;
            await looksAfter(days: 0);

            expect([during, File(patchOf('S1')).existsSync()], [true, false]);
          },
        );
      },
    );

    group(
      'Given S1, dropped, and S2, landed, its install, run after it, waiting,',
      () {
        late String signals;

        setUp(() async {
          await passed('S1', 'a.txt');
          await dropped('S1');
          signals = await gatedFolder();
          await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    parts:
      server:
        paths: [server/]
        check: 'true'
        after: touch $signals/held; read go < $signals/gate
''');
          await passed('S2', 'server/b.txt');
          await world.units.land(coordinator.token, [
            'S2',
          ], message: 'feat: Add S2\'s lines');
          await until(
            File('$signals/held').existsSync,
            what: 'S2\'s install under way',
          );
        });

        test(
          'when the server looks for old patches 8 days on, before the install ends and after, '
          'then S1\'s patch stands at its path at the first look, and is packed at the second.',
          () async {
            await looksAfter(days: 8);
            final during = File(patchOf('S1')).existsSync();
            await say(signals, 'go');
            await world.units.steps;
            await looksAfter(days: 0);

            expect([during, File(patchOf('S1')).existsSync()], [true, false]);
          },
        );
      },
    );

    group('Given S1, passed with a patch of 3,000 lines, then dropped,', () {
      setUp(() async {
        await passed('S1', 'a.txt');
        await dropped('S1');
      });

      test(
        'when the server looks for old patches 6 days on, '
        'then its patch stands at its path.',
        () async {
          await looksAfter(days: 6);

          expect(File(patchOf('S1')).existsSync(), isTrue);
        },
      );

      test(
        'when the server looks 8 days on, as a backup reads its files, '
        'then its patch stands at its path.',
        () async {
          final read = Completer<void>();
          final backup = world.units.disk.undisturbed(() => read.future);
          addTearDown(() => backup);
          addTearDown(read.complete);
          await looksAfter(days: 8);

          expect(File(patchOf('S1')).existsSync(), isTrue);
        },
      );

      group('when the server looks for old patches 8 days on,', () {
        late String handedIn;

        setUp(() async {
          handedIn = File(patchOf('S1')).readAsStringSync();
          await looksAfter(days: 8);
        });

        test('then its patch is packed, none left at its path.', () {
          expect(
            [
              File(patchOf('S1')).existsSync(),
              File('${patchOf('S1')}.gz').existsSync(),
            ],
            [false, true],
          );
        });

        test(
          'and `ruddr unit show S1` is asked, '
          'then its patch stands at its path again, as it was handed in, and the answer says for how long.',
          () async {
            final shown = await world.units.show(coordinator.token, 'S1');

            expect(
              [
                File(patchOf('S1')).readAsStringSync(),
                shown.split('\n').where((line) => line.contains('packed away')),
              ],
              [
                handedIn,
                [
                  'its patches were packed away: one is back at its path for a week',
                ],
              ],
            );
          },
        );
      });
    });

    group(
      'Given S1, landed with a patch of 3,000 lines, and S2, passed, built over it, not landed yet,',
      () {
        setUp(() async {
          await passed('S1', 'a.txt');
          await passed('S2', 'b.txt', over: 'S1');
          await world.units.land(
            coordinator.token,
            ['S1'],
            message: 'feat: Add S1\'s lines',
            alone: true,
          );
          await world.units.lands;
        });

        test(
          'when the server looks for old patches 8 days on, '
          'then S1\'s and S2\'s patches stand at their paths.',
          () async {
            await looksAfter(days: 8);

            expect(
              [
                File(patchOf('S1')).existsSync(),
                File(patchOf('S2')).existsSync(),
              ],
              [true, true],
            );
          },
        );

        test(
          'when S2 is dropped, and the server looks for old patches 8 days on, '
          'then S1\'s patch is packed.',
          () async {
            await world.units.drop(coordinator.token, 'S2');
            await looksAfter(days: 8);

            expect(
              [
                File(patchOf('S1')).existsSync(),
                File('${patchOf('S1')}.gz').existsSync(),
              ],
              [false, true],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
