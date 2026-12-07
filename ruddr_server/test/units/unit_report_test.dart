import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// `ruddr team report` (S357; SPEC §20; design page 46, items, rule 4):
/// the caller's team's units added in the last day, or since a date, the
/// newest last, each with its rounds and its findings by kind, then each
/// round's findings and tokens by member, its builder first. A member's
/// request goes to the unit it held as it was made: its builder's from its
/// start, or a round's findings, to its done; its reviewer's from a done to
/// its findings or pass; of two a member holds at once, the one with
/// findings, as `ruddr unit next` hands it. The units' clock and the
/// requests' times are set; the turns the world ends to hand units on come
/// at the wall clock's time, after the report's, and count for none.
void main() {
  withServerpod(
    'A team\'s report',
    (sessionBuilder, _) {
      DateTime at(int day, int hour, int minute) =>
          DateTime.utc(2026, 11, day, hour, minute);

      group(
        'Given a team whose S79 its server-implementer built from 09:00 to 09:30 with requests of 30,000 and 20,000 tokens, its server-reviewer reviewed to 09:50 with one of 5,000, giving a blocker and a fix, its server-implementer fixed to 10:10 with one of 12,000, '
        'and its server-reviewer passed at 10:30 after one of 4,000, with a nit and a flag, '
        'and whose S80, added at 10:40, was built with one of 8,000 to 11:00 and passed at 11:20 after one of 2,000,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          var clock = at(30, 9, 0);

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              now: () => clock,
            );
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'Reported'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.requestAt(implementer, at(30, 9, 10), tokens: 30000);
            await world.requestAt(implementer, at(30, 9, 20), tokens: 20000);
            clock = at(30, 9, 30);
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'S79 round 1'),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S79 to review, round 1');
            await world.requestAt(reviewer, at(30, 9, 40), tokens: 5000);
            clock = at(30, 9, 50);
            await world.units.findings(
              reviewer.token,
              'S79',
              'blocker: notes.txt drops a line.\n'
                  'fix: the store reads twice.',
            );
            await world.endTurn(reviewer);
            await world.watchWith(implementer, 'unit S79 findings, round 1');
            await world.requestAt(implementer, at(30, 10, 0), tokens: 12000);
            clock = at(30, 10, 10);
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'S79 round 2'),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S79 to review, round 2');
            await world.requestAt(reviewer, at(30, 10, 20), tokens: 4000);
            clock = at(30, 10, 30);
            await world.units.pass(
              reviewer.token,
              'S79',
              note:
                  'nit: a name reads long.\n'
                  'flag: a restart mid-write loses a line.',
            );
            await world.endTurn(reviewer);
            clock = at(30, 10, 40);
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'Reported too'),
            );
            await world.watchWith(implementer, 'unit S80 is yours');
            await world.requestAt(implementer, at(30, 10, 50), tokens: 8000);
            clock = at(30, 11, 0);
            await world.units.done(
              implementer.token,
              'S80',
              await world.patchAdding(coordinator, 'S80 round 1'),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S80 to review, round 1');
            await world.requestAt(reviewer, at(30, 11, 10), tokens: 2000);
            clock = at(30, 11, 20);
            await world.units.pass(reviewer.token, 'S80');
            await world.endTurn(reviewer);
          });

          group('when its coordinator reads the team\'s report at 11:30,', () {
            late List<String> lines;

            setUpAll(() async {
              clock = at(30, 11, 30);
              lines = (await world.units.report(
                coordinator.token,
                null,
              )).split('\n');
            });

            test(
              'then each unit has a line, S79 with its two rounds and its findings by kind, then S80 with its one round and none.',
              () {
                expect(
                  [
                    for (final line in lines)
                      if (!line.startsWith(' ')) line,
                  ],
                  [
                    'S79 · passed, round 2 · 2 rounds · blocker 1 · fix 1 · nit 1 · flag 1',
                    'S80 · passed, round 1 · 1 round · blocker 0 · fix 0 · nit 0 · flag 0',
                  ],
                );
              },
            );

            test(
              'then under each unit, each round has a line with its findings and its tokens by member, its builder first.',
              () {
                expect(lines, [
                  'S79 · passed, round 2 · 2 rounds · blocker 1 · fix 1 · nit 1 · flag 1',
                  '  r1 · blocker 1 · fix 1 · server-implementer 50,000 · server-reviewer 5,000',
                  '  r2 · nit 1 · flag 1 · server-implementer 12,000 · server-reviewer 4,000',
                  'S80 · passed, round 1 · 1 round · blocker 0 · fix 0 · nit 0 · flag 0',
                  '  r1 · server-implementer 8,000 · server-reviewer 2,000',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a team whose server-implementer built S79 from 09:00 to 09:30, then was handed S80 at 09:30, made a request of 10,000 tokens at 09:40, got S79\'s findings at 09:50 and made one of 7,000 at 10:00, '
        'and handed S79 in again at 10:10, then made one of 3,000 at 10:20,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          var clock = at(30, 9, 0);

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              now: () => clock,
            );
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
            for (final unit in ['S79', 'S80']) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(unit, 'Held'),
              );
            }
            await world.watchWith(implementer, 'unit S79 is yours');
            clock = at(30, 9, 30);
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'S79 round 1'),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S79 to review, round 1');
            await world.watchWith(implementer, 'unit S80 is yours');
            await world.requestAt(implementer, at(30, 9, 40), tokens: 10000);
            clock = at(30, 9, 50);
            await world.units.findings(
              reviewer.token,
              'S79',
              'fix: the store reads twice.',
            );
            await world.endTurn(reviewer);
            await world.watchWith(implementer, 'unit S79 findings, round 1');
            await world.requestAt(implementer, at(30, 10, 0), tokens: 7000);
            clock = at(30, 10, 10);
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchAdding(coordinator, 'S79 round 2'),
              '',
            );
            await world.requestAt(implementer, at(30, 10, 20), tokens: 3000);
          });

          test(
            'when its coordinator reads the team\'s report at 10:30, '
            'then the request made while it held both goes to S79\'s second round, the one with findings, and the others to S80\'s first.',
            () async {
              clock = at(30, 10, 30);

              final report = await world.units.report(coordinator.token, null);

              expect(report.split('\n'), [
                'S79 · in review, round 2 · 2 rounds · blocker 0 · fix 1 · nit 0 · flag 0',
                '  r1 · fix 1',
                '  r2 · server-implementer 7,000',
                'S80 · working · 0 rounds · blocker 0 · fix 0 · nit 0 · flag 0',
                '  r1 · server-implementer 13,000',
              ]);
            },
          );
        },
      );

      group(
        'Given a team whose light-implementer holds S79, and another team whose own light-implementer holds S81,',
        () {
          late UnitWorld world;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf('S79', 'Ours'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            final other = await world.coordinator();
            final theirs = await world.member(
              other,
              'implementer',
              name: 'light-implementer',
            );
            await world.units.add(
              other.token,
              member: 'light-implementer',
              brief: briefOf('S81', 'Theirs'),
            );
            await world.watchWith(theirs, 'unit S81 is yours');
          });

          test(
            'when the first team\'s light-implementer reads its team\'s report, '
            'then it gives S79 alone, never the other team\'s S81.',
            () async {
              final report = await world.units.report(implementer.token, null);

              expect(report.split('\n'), [
                'S79 · working · 0 rounds · blocker 0 · fix 0 · nit 0 · flag 0',
              ]);
            },
          );
        },
      );

      group(
        'Given a team whose S78 was added on 11-28 at 09:00, and whose S79 on 11-30 at 09:00, and the clock at 11-30 09:30,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          var clock = at(28, 9, 0);

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              now: () => clock,
            );
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf('S78', 'Older'),
            );
            await world.watchWith(implementer, 'unit S78 is yours');
            clock = at(30, 9, 0);
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf('S79', 'Newer'),
            );
            clock = at(30, 9, 30);
          });

          test(
            'when its report is read with no --since, '
            'then it gives the last day\'s S79 alone.',
            () async {
              final report = await world.units.report(coordinator.token, null);

              expect(report.split('\n'), [
                'S79 · queued · 0 rounds · blocker 0 · fix 0 · nit 0 · flag 0',
              ]);
            },
          );

          test(
            'when its report is read with --since 11-28, '
            'then it gives S78, then S79, the newest last.',
            () async {
              final report = await world.units.report(
                coordinator.token,
                '11-28',
              );

              expect(report.split('\n'), [
                'S78 · working · 0 rounds · blocker 0 · fix 0 · nit 0 · flag 0',
                'S79 · queued · 0 rounds · blocker 0 · fix 0 · nit 0 · flag 0',
              ]);
            },
          );

          test(
            'when its report is read with --since 2026-12-01, a day to come, '
            'then it is refused, naming the dates it reads.',
            () async {
              final failure = await failureOf(
                () => world.units.report(coordinator.token, '2026-12-01'),
              );

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  'no time 2026-12-01: name a date, as 2026-11-28 or 11-28, '
                  'or a date and time, as 2026-11-28T09:00, not one to come',
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
