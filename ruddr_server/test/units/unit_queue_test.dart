import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A coordinator's units in its members' queues (S79; design page 10, The
/// coordinator): `ruddr unit add` writes the brief to a file and queues
/// the unit after its member's last or the unit named, `move` changes its
/// place or its member, `drop` takes it out, and each member's queue file,
/// which the server alone writes, lists its units in order.
void main() {
  withServerpod(
    'A coordinator\'s units in its members\' queues',
    (sessionBuilder, _) {
      group(
        'Given a coordinator on our settings whose server-implementer works on something else,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late List<String> printed;
          late List<String> queue;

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
          });

          group(
            'when it adds S79, then S80, then S81 after S79, each with its brief piped in,',
            () {
              setUpAll(() async {
                printed = [
                  await world.units.add(
                    coordinator.token,
                    member: 'server-implementer',
                    brief: briefOf('S79', 'The first'),
                  ),
                  await world.units.add(
                    coordinator.token,
                    member: 'server-implementer',
                    brief: briefOf('S80', 'The second'),
                  ),
                  await world.units.add(
                    coordinator.token,
                    member: 'server-implementer',
                    brief: briefOf('S81', 'The third'),
                    after: 'S79',
                  ),
                ];
                queue = await world.queueOf(coordinator, 'server-implementer');
              });

              test('then each prints its place in the member\'s queue.', () {
                expect(printed, [
                  'S79 · queued for server-implementer · 1st',
                  'S80 · queued for server-implementer · 2nd',
                  'S81 · queued for server-implementer · 2nd',
                ]);
              });

              test(
                'then the member\'s queue, from the rows, is S79, S81 and S80.',
                () {
                  expect(queue, ['S79', 'S81', 'S80']);
                },
              );

              test('then no file holds a copy of the queue.', () {
                expect(
                  world.filesOf(coordinator),
                  unorderedEquals(['S79.md', 'S80.md', 'S81.md']),
                );
              });

              test(
                'then S79\'s brief is its file in the units\' folder, as piped in.',
                () {
                  expect(
                    world.fileOf(coordinator, 'S79.md'),
                    '${briefOf('S79', 'The first')}\n',
                  );
                },
              );

              test(
                'then S79 is in the standard lane, reviewed by the server-reviewer, from its brief\'s title.',
                () async {
                  final unit = await world.unitOf(coordinator, 'S79');
                  expect(
                    (unit.title, unit.lane, unit.reviewer, unit.status),
                    (
                      'The first',
                      'standard',
                      'server-reviewer',
                      UnitStatus.queued,
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose server-implementer, working on something else, has S79 and S82 queued, between them S80, since landed, and S81, dropped, '
        'and after S82 its S84, in review, and S85, held,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Map<String, int> placesBefore;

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
            for (final (name, title) in [
              ('S79', 'The first'),
              ('S80', 'The second'),
              ('S81', 'The third'),
              ('S82', 'The fourth'),
              ('S84', 'The sixth'),
              ('S85', 'The seventh'),
            ]) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(name, title),
              );
            }
            await world.units.drop(coordinator.token, 'S81');
            // S80's row as its land left it, S84's as its hand-in left it
            // and S85's as its hold did (mechanics only).
            final s80 = await world.unitOf(coordinator, 'S80');
            final s84 = await world.unitOf(coordinator, 'S84');
            final s85 = await world.unitOf(coordinator, 'S85');
            await world.restart(
              whileDown: () => world.chats.withSession(
                (session) => TeamUnit.db.update(session, [
                  s80.copyWith(
                    status: UnitStatus.landed,
                    landedAt: DateTime.now().toUtc(),
                  ),
                  s84.copyWith(status: UnitStatus.review, round: 1),
                  s85.copyWith(
                    status: UnitStatus.held,
                    heldFrom: UnitStatus.queued,
                  ),
                ]),
              ),
            );
            placesBefore = {
              for (final name in ['S80', 'S81', 'S82', 'S84', 'S85'])
                name: (await world.unitOf(coordinator, name)).place,
            };
          });

          group('when it adds S83 after S79,', () {
            late String printed;
            late List<String> queue;
            late Map<String, int> placesAfter;

            setUpAll(() async {
              printed = await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S83', 'The fifth'),
                after: 'S79',
              );
              queue = await world.queueOf(coordinator, 'server-implementer');
              placesAfter = {
                for (final name in ['S80', 'S81', 'S82', 'S84', 'S85'])
                  name: (await world.unitOf(coordinator, name)).place,
              };
            });

            test('then it prints S83 second in the member\'s queue.', () {
              expect(printed, 'S83 · queued for server-implementer · 2nd');
            });

            test('then the member\'s queue is S79, S83, S82 and S85.', () {
              expect(queue, ['S79', 'S83', 'S82', 'S85']);
            });

            test(
              'then S82, queued, and S85, held, moved down one place, and S80, landed, S81, dropped, and S84, in review, kept theirs (S597).',
              () {
                expect(placesAfter, {
                  'S80': placesBefore['S80'],
                  'S81': placesBefore['S81'],
                  'S82': placesBefore['S82']! + 1,
                  'S84': placesBefore['S84'],
                  'S85': placesBefore['S85']! + 1,
                });
              },
            );
          });
        },
      );

      group(
        'Given a coordinator with S79 and S80 queued for its server-implementer, which works on something else,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUp(() async {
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
            final light = await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await world.status(implementer, 'working');
            await world.status(light, 'working');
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
          });

          test(
            'when it moves S80 first, then S80 leads the member\'s queue.',
            () async {
              final printed = await world.units.move(
                coordinator.token,
                'S80',
                first: true,
              );
              final queue = await world.queueOf(
                coordinator,
                'server-implementer',
              );

              expect(printed, 'S80 · server-implementer\'s 1st');
              expect(queue, ['S80', 'S79']);
            },
          );

          test(
            'when it moves S80 to the light-implementer, then S80 is in its queue, in its lane, reviewed by the coordinator.',
            () async {
              await world.units.move(
                coordinator.token,
                'S80',
                to: 'light-implementer',
              );
              final light = await world.queueOf(
                coordinator,
                'light-implementer',
              );
              final server = await world.queueOf(
                coordinator,
                'server-implementer',
              );
              final unit = await world.unitOf(coordinator, 'S80');

              expect(light, ['S80']);
              expect(server, ['S79']);
              expect((unit.lane, unit.reviewer), ('light', null));
            },
          );

          test(
            'when it drops S80, then S80 is dropped and out of the member\'s queue.',
            () async {
              final printed = await world.units.drop(coordinator.token, 'S80');
              final queue = await world.queueOf(
                coordinator,
                'server-implementer',
              );
              final status = (await world.unitOf(coordinator, 'S80')).status;

              expect(printed, 'S80 · dropped');
              expect(queue, ['S79']);
              expect(status, UnitStatus.dropped);
            },
          );

          test(
            'when it moves S80 naming both --first and --to, then the move is refused.',
            () async {
              final failure = await failureOf(
                () => world.units.move(
                  coordinator.token,
                  'S80',
                  first: true,
                  to: 'light-implementer',
                ),
              );

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  'move takes one of --after <unit>, --first, --to <member>, '
                  '--out, --review <member>, --over <unit>',
                ),
              );
            },
          );
        },
      );

      group('Given a coordinator on our settings and its server-implementer,', () {
        late UnitWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          coordinator = await world.coordinator();
          await world.member(
            coordinator,
            'implementer',
            name: 'server-implementer',
          );
          await world.member(coordinator, 'reviewer', name: 'server-reviewer');
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S78', 'Taken'),
            hold: true,
          );
        });

        test(
          'when it adds a unit whose brief\'s first line names none, then the add is refused.',
          () async {
            final failure = await failureOf(
              () => world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: 'Build the thing.',
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                'the brief\'s first line names the unit: - **S79. Its title**',
              ),
            );
          },
        );

        test(
          'when it adds S78 again, then the add is refused, saying where S78 stands.',
          () async {
            final failure = await failureOf(
              () => world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S78', 'Again'),
              ),
            );

            expect(
              failure,
              agentError(AgentErrorKind.invalid, 'S78 is added already: held'),
            );
          },
        );

        test(
          'when it adds a unit for a member the settings give no reviewer, then the add is refused.',
          () async {
            final failure = await failureOf(
              () => world.units.add(
                coordinator.token,
                member: 'server-reviewer',
                brief: briefOf('S90', 'Unreviewed'),
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                'server-reviewer has no reviewer in the team\'s settings: '
                'name one with --review',
              ),
            );
          },
        );

        test(
          'when a member adds a unit, then the add is refused.',
          () async {
            final member = memberNamed(
              world.chats,
              coordinator.chatId,
              'server-implementer',
            );
            final failure = await failureOf(
              () => world.units.add(
                tokenOf(world.chats.core, member.id!),
                member: 'server-reviewer',
                brief: briefOf('S91', 'From a member'),
                review: 'server-implementer',
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                'only your coordinator does that',
              ),
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
