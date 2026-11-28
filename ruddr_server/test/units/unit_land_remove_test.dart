import 'dart:io';

import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A land asks the unit's members to remove what they made for it (L228;
/// machine.md, *What a land leaves*; disk/p2 A): once `ruddr unit land`
/// lands a unit, its implementer and its reviewer each get one line, a
/// member of several units one naming them all; a member with a unit
/// coming next has it carried by that hand-off, as its first line, and
/// any other has it alone, at once. A drop asks the same of those who
/// made something; a failed land asks nothing.
void main() {
  withServerpod(
    'A land asks its members to remove what they made',
    (sessionBuilder, _) {
      /// The watches typed into [teammate] holding a line that starts with
      /// [start].
      List<List<String>> watchesHolding(
        UnitWorld world,
        Teammate teammate,
        String start,
      ) => [
        for (final watch in world.watchesOf(teammate))
          if (watch.any((line) => line.startsWith(start))) watch,
      ];

      group(
        'Given S80 passed by the server-reviewer, and neither it nor the server-implementer with a unit coming next (L228),',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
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
            await File(
              world.teamYaml,
            ).writeAsString(
              '$quietTeam\nprojects:\n  app:\n    branch: main\n',
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchAdding(coordinator, 'S80 round 1'),
            );
          });

          group('when you land it,', () {
            late String commit;
            late List<List<String>> toImplementer;
            late List<List<String>> toReviewer;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              commit = (await world.git(world.repositoryOf(coordinator), [
                'rev-parse',
                'main',
              ])).substring(0, 7);
              await world.watchWith(implementer, 'S80 landed as');
              await world.watchWith(reviewer, 'S80 landed as');
              toImplementer = watchesHolding(
                world,
                implementer,
                'S80 landed as',
              );
              toReviewer = watchesHolding(world, reviewer, 'S80 landed as');
            });

            test(
              'then the server-implementer is typed, once and alone, that S80 landed as its commit and to remove what it made for it.',
              () {
                expect(toImplementer, [
                  [
                    'S80 landed as $commit: remove the trees and copies you '
                        'made for it, keeping what you still need.',
                  ],
                ]);
              },
            );

            test('then the server-reviewer is typed the same line, once.', () {
              expect(toReviewer, [
                [
                  'S80 landed as $commit: remove the trees and copies you '
                      'made for it, keeping what you still need.',
                ],
              ]);
            });
          });
        },
      );

      test(
        'Given L81, a light unit the coordinator passed, '
        'when you land it, '
        'then the light-implementer alone is asked to remove what it made, and you aren\'t (L228).',
        () async {
          final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          final coordinator = await world.coordinator();
          final light = await world.member(
            coordinator,
            'implementer',
            name: 'light-implementer',
          );
          await File(
            world.teamYaml,
          ).writeAsString('$quietTeam\nprojects:\n  app:\n    branch: main\n');
          await world.units.add(
            coordinator.token,
            member: 'light-implementer',
            brief: briefOf('L81', 'A light one'),
          );
          await world.watchWith(light, 'unit L81 is yours');
          await world.units.done(
            light.token,
            'L81',
            await world.patchAdding(coordinator, 'L81 round 1'),
            '',
          );
          await world.endTurn(light);
          await world.lineIn(coordinator, 'unit L81 done, light, round 1');
          await world.units.pass(coordinator.token, 'L81');

          await world.units.land(coordinator.token, [
            'L81',
          ], message: 'feat: Add L81\'s line');
          await world.units.lands;
          await world.watchWith(light, 'L81 landed as');

          expect(
            [
              watchesHolding(world, light, 'L81 landed as').length,
              watchesHolding(world, coordinator, 'L81 landed as'),
            ],
            [1, isEmpty],
          );
        },
      );

      test(
        'Given S80 and S81, each built by the server-implementer and passed, '
        'when you land both, each a commit of its own, '
        'then the server-implementer is typed one line naming both and their commits (L228).',
        () async {
          final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          final coordinator = await world.coordinator();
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
          await File(
            world.teamYaml,
          ).writeAsString('$quietTeam\nprojects:\n  app:\n    branch: main\n');
          await world.passedWith(
            coordinator,
            implementer,
            reviewer,
            'S80',
            await world.patchAdding(coordinator, 'S80 round 1'),
          );
          await world.passedWith(
            coordinator,
            implementer,
            reviewer,
            'S81',
            await world.patchWriting(coordinator, {'other.txt': 'S81\n'}),
          );

          await world.units.land(coordinator.token, [
            'S80',
            'S81',
          ], message: 'feat: Add S80\nfeat: Add S81');
          await world.units.lands;
          final commits = (await world.git(world.repositoryOf(coordinator), [
            'log',
            '--reverse',
            '--format=%h',
            '--abbrev=7',
            'main~2..main',
          ])).split('\n');
          await world.watchWith(implementer, 'S80 and S81 landed as');

          expect(
            [
              for (final watch in world.watchesOf(implementer))
                for (final line in watch)
                  if (line.contains(' landed as ')) line,
            ],
            [
              'S80 and S81 landed as ${commits.first} and ${commits.last}: '
                  'remove the trees and copies you made for them, keeping what '
                  'you still need.',
            ],
          );
        },
      );

      group(
        'Given S80 passed, and S82 queued for the server-implementer to start once S80 lands (L228),',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await File(
              world.teamYaml,
            ).writeAsString(
              '$quietTeam\nprojects:\n  app:\n    branch: main\n',
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchAdding(coordinator, 'S80 round 1'),
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              afterLand: 'S80',
              brief: briefOf('S82', 'Next'),
            );
          });

          group('when you land S80,', () {
            late String commit;
            late List<String> handOff;
            late List<List<String>> asked;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              commit = (await world.git(world.repositoryOf(coordinator), [
                'rev-parse',
                'main',
              ])).substring(0, 7);
              handOff = await world.watchWith(implementer, 'unit S82 is yours');
              asked = watchesHolding(world, implementer, 'S80 landed as');
            });

            test(
              'then S82\'s hand-off carries the line first, then its own.',
              () {
                expect(handOff, [
                  'S80 landed as $commit: remove the trees and copies you made '
                      'for it, keeping what you still need.',
                  'unit S82 is yours: Next · ruddr unit next',
                ]);
              },
            );

            test('then no message carries the line alone.', () {
              expect(asked, [handOff]);
            });
          });
        },
      );

      test(
        'Given S80 passed, and S82 queued for the server-implementer to start once S80 lands, with an after-land script that fails, '
        'when you land S80 and S82 is held for it, '
        'then the server-implementer is typed the line alone (L228).',
        () async {
          final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          final coordinator = await world.coordinator();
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
          final scripts = await scratchFolder('land');
          await File('$scripts/after.sh').writeAsString('exit 2\n');
          await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    after: sh $scripts/after.sh
''');
          await world.passedWith(
            coordinator,
            implementer,
            reviewer,
            'S80',
            await world.patchAdding(coordinator, 'S80 round 1'),
          );
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            afterLand: 'S80',
            brief: briefOf('S82', 'Next'),
          );

          await world.units.land(coordinator.token, [
            'S80',
          ], message: 'feat: Add S80\'s line');
          await world.units.lands;
          await world.lineIn(coordinator, 'unit S80 landed');
          final commit = (await world.git(world.repositoryOf(coordinator), [
            'rev-parse',
            'main',
          ])).substring(0, 7);
          final asked = await world.watchWith(implementer, 'S80 landed as');

          expect(asked, [
            'S80 landed as $commit: remove the trees and copies you made for '
                'it, keeping what you still need.',
          ]);
        },
      );

      group(
        'Given S83 started by the server-implementer, never handed in (L228),',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S83', 'Dropped later'),
            );
            await world.watchWith(implementer, 'unit S83 is yours');
          });

          group('when you drop it,', () {
            late List<String> asked;

            setUpAll(() async {
              await world.units.drop(coordinator.token, 'S83');
              asked = await world.watchWith(implementer, 'S83 was dropped');
            });

            test(
              'then the server-implementer is typed that S83 was dropped, and to remove what it made for it.',
              () {
                expect(asked, [
                  'S83 was dropped: remove the trees and copies you made for '
                      'it, keeping what you still need.',
                ]);
              },
            );

            test('then the server-reviewer, who reviewed none, isn\'t.', () {
              expect(watchesHolding(world, reviewer, 'S83 was dropped'), []);
            });
          });
        },
      );

      test(
        'Given S80 passed, and a check that fails, '
        'when you land it and the land fails, '
        'then neither its implementer nor its reviewer is asked anything (L228).',
        () async {
          final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          final coordinator = await world.coordinator();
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
          await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: echo "two tests fail"; exit 3
''');
          await world.passedWith(
            coordinator,
            implementer,
            reviewer,
            'S80',
            await world.patchAdding(coordinator, 'S80 round 1'),
          );

          await world.units.land(coordinator.token, [
            'S80',
          ], message: 'feat: Add S80\'s line');
          await world.units.lands;
          await world.lineIn(coordinator, 'unit S80 went back');

          expect(
            [
              watchesHolding(world, implementer, 'S80 landed'),
              watchesHolding(world, reviewer, 'S80 landed'),
            ],
            [isEmpty, isEmpty],
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
