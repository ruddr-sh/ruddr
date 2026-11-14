import 'dart:io';

import 'package:ruddr_server/src/units/team_settings.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// The team's settings (S79; design page 10, Our workflow, as settings):
/// team.yaml's lanes, members, compaction and stall, read again whenever
/// the file changes; ours is the checkout's; a file that can't be read is
/// refused with its line, and the last good one stays.
void main() {
  group('Given the checkout\'s team.yaml, ours, when the server reads it,', () {
    late TeamWorkflow workflow;

    setUpAll(() {
      workflow = TeamSettings(path: 'team.yaml').current;
    });

    test(
      'then its light lane is the coordinator\'s gate, waking it on nothing more.',
      () {
        expect(workflow.lanes['light'], (
          byCoordinator: true,
          tests: null,
          wakesOnPass: false,
          wakesOnThirdRound: false,
          parksRepeats: false,
        ));
      },
    );

    test(
      'then its standard lane is a reviewer\'s, waking on a pass and a third round, parking a repeat.',
      () {
        expect(workflow.lanes['standard'], (
          byCoordinator: false,
          tests: null,
          wakesOnPass: true,
          wakesOnThirdRound: true,
          parksRepeats: true,
        ));
      },
    );

    test('then its shared lane has the reviewer rewrite the tests.', () {
      expect(workflow.lanes['shared']?.tests, 'reviewer');
    });

    test('then each member has its lane and its reviewer.', () {
      expect(workflow.members, {
        'app-implementer': (lane: 'standard', reviewer: 'app-reviewer'),
        'server-implementer': (lane: 'standard', reviewer: 'server-reviewer'),
        'cli-implementer': (lane: 'standard', reviewer: 'server-reviewer'),
        'light-implementer': (lane: 'light', reviewer: null),
      });
    });

    test(
      'then a reviewer compacts before each unit, an implementer over 250k, and a stall is 15 minutes.',
      () {
        expect(
          (
            workflow.compactReviewer,
            workflow.compactImplementer,
            workflow.stall,
          ),
          (0, 250000, const Duration(minutes: 15)),
        );
      },
    );
  });

  group('Given a team.yaml read once with stall: 30m,', () {
    late String path;
    late TeamSettings settings;
    late List<String> logged;

    setUp(() async {
      path = '${await scratchFolder('team')}/team.yaml';
      await File(path).writeAsString('stall: 30m\n');
      logged = [];
      settings = TeamSettings(path: path, log: logged.add);
      settings.current;
    });

    test(
      'when it\'s rewritten with stall: 10m, then 10 minutes is read.',
      () async {
        await File(path).writeAsString('stall: 10m # sooner\n');

        expect(settings.current.stall, const Duration(minutes: 10));
      },
    );

    group('when it\'s rewritten with a lane that names no reviewer,', () {
      late TeamWorkflow workflow;

      setUp(() async {
        await File(
          path,
        ).writeAsString('stall: 10m\nlanes:\n  odd:\n    wake: [pass]\n');
        workflow = settings.current;
      });

      test('then the last good settings stay, with their stall.', () {
        expect(workflow.stall, const Duration(minutes: 30));
      });

      test('then the file is refused with the lane\'s line.', () {
        expect(
          settings.refusal,
          'line 4: lane odd names who reviews: review: reviewer, or review: '
          'coordinator',
        );
      });

      test('then the refusal is logged.', () {
        expect(
          logged.last,
          'refused $path: ${settings.refusal}; the last '
          'good settings hold',
        );
      });
    });

    test(
      'when it\'s rewritten with a setting it doesn\'t know, then the file is refused with its line.',
      () async {
        await File(path).writeAsString('stall: 10m\nlands: [main]\n');

        expect(
          (settings.current.stall, settings.refusal),
          (
            const Duration(minutes: 30),
            'line 2: no setting lands; one of lanes, members, compact, '
                'stall, projects',
          ),
        );
      },
    );

    test(
      'when it\'s rewritten with a compaction it can\'t read, then the file is refused with its line.',
      () async {
        await File(path).writeAsString('compact:\n  reviewer: sometimes\n');

        expect(
          settings.refusal,
          'line 2: a compaction is before each unit, over <n>k or never, not '
          'sometimes',
        );
      },
    );

    test(
      'when it\'s rewritten with a compaction past the largest number, then the file is refused with its line, and the last good settings stay.',
      () async {
        await File(
          path,
        ).writeAsString('compact:\n  reviewer: over 999999999999999999999k\n');

        expect(
          (settings.current.stall, settings.refusal),
          (
            const Duration(minutes: 30),
            'line 2: 999999999999999999999 is more than 1000000000',
          ),
        );
      },
    );

    test(
      'when it\'s rewritten with a stall past the largest number, then the file is refused with its line.',
      () async {
        await File(path).writeAsString('stall: 1000000001h\n');

        expect(
          settings.refusal,
          'line 1: 1000000001 is more than 1000000000',
        );
      },
    );

    group('when a folder takes its place, which can\'t be read as a file,', () {
      late TeamWorkflow workflow;

      setUp(() async {
        await File(path).delete();
        await Directory(path).create();
        workflow = settings.current;
      });

      test('then the last good settings stay, with their stall.', () {
        expect(workflow.stall, const Duration(minutes: 30));
      });

      test('then the file is refused as one that can\'t be read.', () {
        expect(settings.refusal, startsWith('can\'t be read: '));
      });

      test('then the refusal is logged.', () {
        expect(
          logged.last,
          'refused $path: ${settings.refusal}; the last good settings hold',
        );
      });
    });

    test('when it\'s removed, then our workflow holds.', () async {
      await File(path).delete();

      expect(
        (settings.current.stall, settings.refusal),
        (TeamWorkflow.fallback.stall, null),
      );
    });
  });

  withServerpod(
    'A unit added on settings that went bad',
    (sessionBuilder, _) {
      group(
        'Given a coordinator whose team.yaml, read with our members, then went bad,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.status(implementer, 'working');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S78', 'Before'),
            );
            await File(world.teamYaml).writeAsString('members: [broken\n');
          });

          group('when it adds S79 for its server-implementer,', () {
            setUpAll(() async {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S79', 'After'),
              );
            });

            test(
              'then S79 has the last good settings\' lane and reviewer.',
              () async {
                final unit = await world.unitOf(coordinator, 'S79');
                expect(
                  (unit.lane, unit.reviewer),
                  (
                    'standard',
                    'server-reviewer',
                  ),
                );
              },
            );

            test('then the bad file is logged, refused.', () {
              expect(
                world.logLines,
                contains(startsWith('refused ${world.teamYaml}: line ')),
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
