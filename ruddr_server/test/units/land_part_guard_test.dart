import 'dart:io';

import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/land_pool.dart';
import 'support/unit_world.dart';

/// Each step of a land's check under its own guard (S537; SPEC §19, A
/// land): its part's guard words, else its checker's, else its project's,
/// each step a guarded run of its own, named for the guard's history by its
/// part and its kind, so only a part whose tests need a larger cap takes
/// one, and a land that doesn't touch that part never reserves it. The
/// guard here notes the memory cap each run is given and the name it's
/// given, then runs it (mechanics only). A land whose check is its
/// commit's to run, off the checkers (S489), runs it under its project's
/// guard too.
void main() {
  withServerpod(
    'A part\'s own guard',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main under its guard, its own check `true`, with a part server, of server/, and a part app, of app/, under a guard of its own capped at 17G, each checked and tested by `true`, '
        'and S80, writing server/s80.txt, and S81, writing app/s81.txt, passed,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String scripts;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            scripts = await scratchFolder('land');
            await File('$scripts/guard.sh').writeAsString(
              'shift; echo "\${MAX_MEMORY:--} \$GUARD_KEY" '
              '>> $scripts/guarded.txt; "\$@"\n',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    guard: sh $scripts/guard.sh
    check: 'true'
    parts:
      server: { paths: [server/], check: 'true', tests: 'true' }
      app: { paths: [app/], check: 'true', tests: 'true', guard: 'MAX_MEMORY=17G sh $scripts/guard.sh' }
''');
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'server/s80.txt': 'S80\n',
              }),
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S81',
              await world.patchWriting(coordinator, {'app/s81.txt': 'S81\n'}),
            );
          });

          group(
            'when you land S80, then S81, each once the one before landed,',
            () {
              late List<String> s80;
              late List<String> s81;

              setUpAll(() async {
                final guarded = File('$scripts/guarded.txt');
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80');
                await world.units.lands;
                s80 = await guarded.readAsLines();
                await guarded.delete();
                await world.units.land(coordinator.token, [
                  'S81',
                ], message: 'feat: Add S81');
                await world.units.lands;
                s81 = await guarded.readAsLines();
              });

              test(
                'then each of S80\'s steps ran under the project\'s guard, none capped at 17G, each named by its part and its kind.',
                () {
                  expect(s80, [
                    '- land - check',
                    '- land server check',
                    '- land server tests',
                  ]);
                },
              );

              test(
                'then S81\'s app check and tests ran under the app\'s guard, capped at 17G, and its project\'s check under the project\'s.',
                () {
                  expect(s81, [
                    '- land - check',
                    '17G land app check',
                    '17G land app tests',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main under its guard, with checker one, its own check `true`, and a part server, of server/, checked by `true`, '
        'and S83, writing docs/s83.md alone, passed,',
        () {
          late LandPool pool;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    guard: sh $scripts/guard.sh
    check: 'true'
    parts:
      server: { paths: [server/], check: 'true' }
    checkers:
      one: {}
''',
              passed: {
                'S83': {'docs/s83.md': 'S83\n'},
              },
            );
            await File('${pool.scripts}/guard.sh').writeAsString(
              'shift; echo "\${MAX_MEMORY:--} \$GUARD_KEY" '
              '>> ${pool.scripts}/guarded.txt; "\$@"\n',
            );
          });

          test(
            'when you land S83, '
            'then its project\'s check, run in its commit off the checkers, ran under the project\'s guard, named as the project\'s check.',
            () async {
              final guarded = File('${pool.scripts}/guarded.txt');
              await pool.land('S83');
              await pool.untilLanded('S83');

              expect(
                await guarded.exists() ? await guarded.readAsLines() : [],
                ['- land - check'],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
