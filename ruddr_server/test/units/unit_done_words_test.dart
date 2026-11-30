import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// The first 12 characters of the sha256 of the patch at [path], as a done
/// prints it (mechanics only).
String shortShaOf(String path) =>
    sha256.convert(File(path).readAsBytesSync()).toString().substring(0, 12);

/// A done's last words say what its member takes up next (L254): the unit
/// it still holds, to go on with, as no line comes for it at its rest;
/// else its next, to come as a line at its rest; else that nothing waits.
void main() {
  withServerpod(
    'A done\'s last words',
    (sessionBuilder, _) {
      group(
        'Given S80 worked on by the server-implementer, handed to it at its rest after S79\'s done, and S79 back with it with its first round\'s findings,',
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
              brief: briefOf('S79', 'The first'),
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'The second'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'S79 round 1'),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(implementer, 'unit S80 is yours');
            await world.watchWith(reviewer, 'unit S79 to review, round 1');
            await world.units.findings(reviewer.token, 'S79', 'fix: no.');
            await world.endTurn(reviewer);
            await world.watchWith(implementer, 'unit S79 findings');
          });

          test(
            'when the implementer\'s done on S79 comes again, '
            'then it prints to go on with S80.',
            () async {
              final patch = await world.patchAdding(coordinator, 'S79 round 2');

              final printed = await world.units.done(
                implementer.token,
                'S79',
                patch,
                '',
              );

              expect(
                printed,
                'S79 · to server-reviewer, round 2 · sha256 '
                '${shortShaOf(patch)} · go on with S80 · ruddr unit next',
              );
            },
          );
        },
      );

      group(
        'Given S79 worked on by the server-implementer, S80 queued after it, and the server-reviewer resting,',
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
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'The second'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
          });

          group(
            'when the implementer\'s done on S79 comes and its turn ends,',
            () {
              late String patch;
              late String printed;
              late List<String> line;

              setUpAll(() async {
                patch = await world.patchAdding(coordinator, 'S79 round 1');
                printed = await world.units.done(
                  implementer.token,
                  'S79',
                  patch,
                  '',
                );
                await world.endTurn(implementer);
                line = await world.watchWith(implementer, 'unit S80');
              });

              test(
                'then the done prints to end its turn, its next coming as a line.',
                () {
                  expect(
                    printed,
                    'S79 · to server-reviewer, round 1 · sha256 '
                    '${shortShaOf(patch)} · end your turn: your next comes as a '
                    'line',
                  );
                },
              );

              test(
                'then the implementer is typed S80\'s line at its rest.',
                () {
                  expect(line, [
                    'unit S80 is yours: The second · ruddr unit next',
                  ]);
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
