import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// Where round 2 stands: a headline.
const headline = 'Landing round 2: S24 and A24 in their last review, S25 next';

/// S24's first line, with its detail.
const throughTheGate =
    'Through the gate, in review\n'
    'The server-reviewer has it, with the pause tests.';

/// S24's next line.
const roundThree = 'Review round 3 · server-reviewer';

/// `ruddr state set` (quiet.md, The state and The CLI; state.md, Answers
/// 1 to 3): each write is a new version of its block, written once, its
/// number one more than the folder's last, its record and Markdown before
/// the row that points at them, one at a time in the order the server took
/// them.
void main() {
  withServerpod(
    'Setting the state',
    (sessionBuilder, endpoints) {
      group('Given a coordinator in the project "app",', () {
        late StateWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 17, 2),
          );
          coordinator = await world.coordinatorOf('app');
        });

        group(
          'when it sets now to "Landing round 2: S24 and A24 in their last review, S25 next",',
          () {
            late String line;
            late String stored;
            late Object? record;
            late List<StateBlock> rows;

            setUpAll(() async {
              line = await world.state.set(
                coordinator.token,
                'now',
                markdown: headline,
              );
              final folder = world.folderOf(coordinator, 'now');
              stored = await File('$folder/v1.md').readAsString();
              record = jsonDecode(await File('$folder/v1.json').readAsString());
              rows = await world.rowsOf(coordinator);
            });

            test('then it prints "now · v1".', () {
              expect(line, 'now · v1');
            });

            test(
              'then its folder holds the Markdown as sent, as v1.md.',
              () {
                expect(stored, headline);
              },
            );

            test(
              'then v1.json beside it records its time, no title, no members and no drop.',
              () {
                expect(record, {
                  'at': DateTime(2026, 11, 9, 17, 2).toUtc().toIso8601String(),
                  'title': null,
                  'members': <Object?>[],
                  'dropped': false,
                });
              },
            );

            test(
              'then its one row points at that folder: now, at v1, with no title or members, changed then and not dropped.',
              () {
                expect(
                  [
                    for (final row in rows)
                      [
                        row.block,
                        row.latestVersion,
                        row.title,
                        row.members,
                        row.changedAt,
                        row.droppedAt,
                        row.folder,
                      ],
                  ],
                  [
                    [
                      'now',
                      1,
                      null,
                      <StateMember>[],
                      DateTime(2026, 11, 9, 17, 2).toUtc(),
                      null,
                      'state/${world.projectOf(coordinator)}/'
                          '${coordinator.chatId}/now',
                    ],
                  ],
                );
              },
            );
          },
        );
      });

      group(
        'Given a coordinator in the project "app" with its members server-implementer and server-reviewer,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 15, 20),
            );
            coordinator = await world.coordinatorOf('app');
            implementer = await world.memberOf(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.memberOf(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
          });

          group(
            'when it sets s24 titled "S24 · Pause one agent" with both on it, from "Through the gate, in review" and its detail,',
            () {
              late String line;
              late String stored;
              late Object? record;
              late List<StateBlock> rows;

              setUpAll(() async {
                line = await world.state.set(
                  coordinator.token,
                  's24',
                  title: 'S24 · Pause one agent',
                  who: ['server-implementer', 'server-reviewer'],
                  markdown: throughTheGate,
                );
                final folder = world.folderOf(coordinator, 's24');
                stored = await File('$folder/v1.md').readAsString();
                record = jsonDecode(
                  await File('$folder/v1.json').readAsString(),
                );
                rows = await world.rowsOf(coordinator);
              });

              test('then it prints "s24 · v1".', () {
                expect(line, 's24 · v1');
              });

              test(
                'then its folder holds the Markdown as sent, its detail included, as v1.md.',
                () {
                  expect(stored, throughTheGate);
                },
              );

              test(
                'then v1.json records its title and both members with their chats.',
                () {
                  expect(record, {
                    'at': DateTime(
                      2026,
                      11,
                      9,
                      15,
                      20,
                    ).toUtc().toIso8601String(),
                    'title': 'S24 · Pause one agent',
                    'members': [
                      {
                        'name': 'server-implementer',
                        'chatId': implementer.chatId,
                      },
                      {'name': 'server-reviewer', 'chatId': reviewer.chatId},
                    ],
                    'dropped': false,
                  });
                },
              );

              test(
                'then its row has the title and both members with their chats, at v1.',
                () {
                  expect(
                    [
                      for (final row in rows)
                        [
                          row.block,
                          row.title,
                          [
                            for (final member in row.members)
                              (member.name, member.chatId),
                          ],
                          row.latestVersion,
                        ],
                    ],
                    [
                      [
                        's24',
                        'S24 · Pause one agent',
                        [
                          ('server-implementer', implementer.chatId),
                          ('server-reviewer', reviewer.chatId),
                        ],
                        1,
                      ],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose block s24, "S24 · Pause one agent", names its members server-implementer and server-reviewer at v1,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUp(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 15, 20),
            );
            coordinator = await world.coordinatorOf('app');
            await world.memberOf(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.memberOf(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              who: ['server-implementer', 'server-reviewer'],
              markdown: throughTheGate,
            );
          });

          test(
            'when it sets s24 again with no --title or --who, '
            'then its row keeps its title and members, at v2.',
            () async {
              final line = await world.state.set(
                coordinator.token,
                's24',
                markdown: roundThree,
              );

              final row = (await world.rowsOf(coordinator)).single;
              expect(
                [
                  line,
                  row.title,
                  [for (final member in row.members) member.name],
                  row.latestVersion,
                ],
                [
                  's24 · v2',
                  'S24 · Pause one agent',
                  ['server-implementer', 'server-reviewer'],
                  2,
                ],
              );
            },
          );

          test(
            'when it sets s24 again with --title "S24 · Pause one agent, round 3", '
            'then its row takes that title.',
            () async {
              await world.state.set(
                coordinator.token,
                's24',
                title: 'S24 · Pause one agent, round 3',
                markdown: roundThree,
              );

              final row = (await world.rowsOf(coordinator)).single;
              expect(row.title, 'S24 · Pause one agent, round 3');
            },
          );

          test(
            'when it sets s24 again with --who alone, '
            'then its row names no members.',
            () async {
              await world.state.set(
                coordinator.token,
                's24',
                who: [],
                markdown: roundThree,
              );

              final row = (await world.rowsOf(coordinator)).single;
              expect(row.members, isEmpty);
            },
          );

          test(
            'when it sets s24 again with --who server-reviewer, '
            'then its row names server-reviewer alone.',
            () async {
              await world.state.set(
                coordinator.token,
                's24',
                who: ['server-reviewer'],
                markdown: roundThree,
              );

              final row = (await world.rowsOf(coordinator)).single;
              expect(
                [
                  for (final member in row.members)
                    (member.name, member.chatId),
                ],
                [('server-reviewer', reviewer.chatId)],
              );
            },
          );

          test(
            'when it sets s24 twice at once, '
            'then they print v2 and v3 in the order sent, each version holding its own line.',
            () async {
              final lines = await Future.wait([
                world.state.set(coordinator.token, 's24', markdown: roundThree),
                world.state.set(
                  coordinator.token,
                  's24',
                  markdown: 'Fixed for round 3, through the gate',
                ),
              ]);

              final folder = world.folderOf(coordinator, 's24');
              expect(
                [
                  lines,
                  await File('$folder/v2.md').readAsString(),
                  await File('$folder/v3.md').readAsString(),
                ],
                [
                  ['s24 · v2', 's24 · v3'],
                  roundThree,
                  'Fixed for round 3, through the gate',
                ],
              );
            },
          );
        },
      );

      group('Given a coordinator in the project "app" with no state,', () {
        late StateWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 15, 20),
          );
          coordinator = await world.coordinatorOf('app');
        });

        test(
          'when it sets s25 without --title, '
          'then it is refused as new, and nothing is written.',
          () async {
            final error = await failureOf(
              () => world.state.set(
                coordinator.token,
                's25',
                markdown: 'Approved · lands after S24',
              ),
            );

            expect(
              [
                error,
                world.filesOf(coordinator, 's25'),
                await world.rowsOf(coordinator),
              ],
              [
                isA<AgentException>()
                    .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                    .having(
                      (e) => e.message,
                      'message',
                      's25 is new: its first write names its title, with '
                          '--title',
                    ),
                isEmpty,
                isEmpty,
              ],
            );
          },
        );

        test(
          'when it sets the block "S25", '
          'then it is refused for its id.',
          () async {
            final error = await failureOf(
              () => world.state.set(
                coordinator.token,
                'S25',
                title: 'S25 · Projects and notes',
                markdown: 'Approved · lands after S24',
              ),
            );

            expect(
              error,
              isA<AgentException>()
                  .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                  .having(
                    (e) => e.message,
                    'message',
                    'block "S25": an id is lowercase letters, digits and -, '
                        'as s24',
                  ),
            );
          },
        );

        test(
          'when it sets now with --title "Round 2", '
          'then it is refused, since now takes no title.',
          () async {
            final error = await failureOf(
              () => world.state.set(
                coordinator.token,
                'now',
                title: 'Round 2',
                markdown: headline,
              ),
            );

            expect(
              error,
              isA<AgentException>()
                  .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                  .having(
                    (e) => e.message,
                    'message',
                    'now is the headline: it takes no --title or --who',
                  ),
            );
          },
        );

        test(
          'when it sets s25 titled "S25 · Projects and notes" from Markdown whose first line is blank, '
          'then it is refused, and nothing is written.',
          () async {
            final error = await failureOf(
              () => world.state.set(
                coordinator.token,
                's25',
                title: 'S25 · Projects and notes',
                markdown: '\nApproved · lands after S24',
              ),
            );

            expect(
              [error, world.filesOf(coordinator, 's25')],
              [
                isA<AgentException>()
                    .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                    .having(
                      (e) => e.message,
                      'message',
                      "the first line is the block's new line: pipe in one "
                          "that isn't blank: state set s25 <<'MD'",
                    ),
                isEmpty,
              ],
            );
          },
        );

        test(
          'when it sets s25 titled "S25 · Projects and notes" with --who parser, a name none in its team has, '
          'then it is refused as not found, and nothing is written.',
          () async {
            final error = await failureOf(
              () => world.state.set(
                coordinator.token,
                's25',
                title: 'S25 · Projects and notes',
                who: ['parser'],
                markdown: 'Approved · lands after S24',
              ),
            );

            expect(
              [error, world.filesOf(coordinator, 's25')],
              [
                isA<AgentException>()
                    .having((e) => e.kind, 'kind', AgentErrorKind.notFound)
                    .having(
                      (e) => e.message,
                      'message',
                      'no parser in your team',
                    ),
                isEmpty,
              ],
            );
          },
        );

        test(
          'when a token of no live chat sets now, '
          'then it is refused as unauthorized.',
          () async {
            final error = await failureOf(
              () => world.state.set('no-such-token', 'now', markdown: headline),
            );

            expect(
              error,
              isA<AgentException>().having(
                (e) => e.kind,
                'kind',
                AgentErrorKind.unauthorized,
              ),
            );
          },
        );
      });

      group(
        'Given the app watching a coordinator\'s chat, and the state\'s row writes held,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late List<StateEvent> events;
          late Completer<void> writing;
          late Completer<void> release;
          var held = false;

          setUpAll(() async {
            writing = Completer<void>();
            release = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 15, 20),
              stateSessions: <T>(action) async {
                if (held && T == StateBlock) {
                  held = false;
                  writing.complete();
                  await release.future;
                }
                return action(sessionBuilder.build());
              },
            );
            coordinator = await world.coordinatorOf('app');
            events = await world.watching(coordinator.chatId);
            held = true;
          });

          group(
            'when it sets s24 titled "S24 · Pause one agent", and its row\'s write waits,',
            () {
              late bool versionDuring;
              late List<StateBlock> rowsDuring;
              late int toldDuring;
              late String line;

              setUpAll(() async {
                final setting = world.state.set(
                  coordinator.token,
                  's24',
                  title: 'S24 · Pause one agent',
                  markdown: throughTheGate,
                );
                await writing.future;
                versionDuring = File(
                  '${world.folderOf(coordinator, 's24')}/v1.md',
                ).existsSync();
                rowsDuring = await world.rowsOf(coordinator);
                toldDuring = events.length;
                release.complete();
                line = await setting;
                await until(() => events.length > 1);
              });

              test('then its version is on disk before its row.', () {
                expect([versionDuring, rowsDuring], [true, isEmpty]);
              });

              test(
                'then the app is told of s24 only once its row is written.',
                () {
                  expect(
                    [
                      toldDuring,
                      line,
                      [
                        for (final event in events.skip(1))
                          (event.kind, event.block?.block),
                      ],
                    ],
                    [
                      1,
                      's24 · v1',
                      [(StateEventKind.changed, 's24')],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose s24 is at v1, the app watching, and a v2 in its folder whose row write failed,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late List<StateEvent> events;
          late Object? writeFailure;
          var failing = false;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 15, 20),
              stateSessions: <T>(action) async {
                if (failing && T == StateBlock) {
                  failing = false;
                  throw StateError('the database is gone');
                }
                return action(sessionBuilder.build());
              },
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              markdown: throughTheGate,
            );
            events = await world.watching(coordinator.chatId);
            world.clock = DateTime(2026, 11, 9, 16, 31);
            failing = true;
            writeFailure = await failureOf(
              () => world.state.set(
                coordinator.token,
                's24',
                markdown: 'Round 2: fix four, accept three',
              ),
            );
          });

          group('when it sets s24 again,', () {
            late String line;
            late List<StateBlock> rows;
            late StateBlockView whole;

            setUpAll(() async {
              world.clock = DateTime(2026, 11, 9, 17, 2);
              line = await world.state.set(
                coordinator.token,
                's24',
                markdown: roundThree,
              );
              rows = await world.rowsOf(coordinator);
              await until(() => events.length > 1);
              whole = await world.wholeOf(coordinator, 's24');
            });

            test('then the interrupted write reported its failure.', () {
              expect(
                writeFailure,
                isA<StateError>().having(
                  (error) => error.message,
                  'message',
                  'the database is gone',
                ),
              );
            });

            test('then it prints "s24 · v3", one past the folder\'s v2.', () {
              expect(line, 's24 · v3');
            });

            test('then its row is at v3.', () {
              expect([for (final row in rows) row.latestVersion], [3]);
            });

            test('then the app is told s24 at v3\'s line.', () {
              expect(
                [
                  for (final event in events.skip(1))
                    [
                      for (final line in event.block!.lines)
                        (line.version, line.text, line.at),
                    ],
                ],
                [
                  [(3, roundThree, DateTime(2026, 11, 9, 17, 2).toUtc())],
                ],
              );
            });

            test(
              'then the State panel opens s24 with v2\'s line between v3\'s and v1\'s, the newest first.',
              () {
                expect(
                  [
                    for (final line in whole.lines)
                      (line.version, line.text, line.at),
                  ],
                  [
                    (3, roundThree, DateTime(2026, 11, 9, 17, 2).toUtc()),
                    (
                      2,
                      'Round 2: fix four, accept three',
                      DateTime(2026, 11, 9, 16, 31).toUtc(),
                    ),
                    (
                      1,
                      'Through the gate, in review',
                      DateTime(2026, 11, 9, 15, 20).toUtc(),
                    ),
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a server restarted with s24 at v1, and a v2 whose row write failed before its first watch,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late Object? writeFailure;
          var failing = false;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 15, 20),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              markdown: throughTheGate,
            );
            await world.restart(
              stateSessions: <T>(action) async {
                if (failing && T == StateBlock) {
                  failing = false;
                  throw StateError('the database is gone');
                }
                return action(sessionBuilder.build());
              },
            );
            failing = true;
            writeFailure = await failureOf(
              () => world.state.set(
                coordinator.token,
                's24',
                markdown: 'Round 2: fix four, accept three',
              ),
            );
          });

          group('when the app watches its chat,', () {
            late StateEvent snapshot;

            setUpAll(() async {
              snapshot = await world.state.watch(coordinator.chatId).first;
            });

            test('then the interrupted write reported its failure.', () {
              expect(
                writeFailure,
                isA<StateError>().having(
                  (error) => error.message,
                  'message',
                  'the database is gone',
                ),
              );
            });

            test(
              'then it is shown s24 at v1\'s line alone, as its row points.',
              () {
                expect(
                  [
                    for (final line in snapshot.blocks!.single.lines)
                      (line.version, line.text),
                  ],
                  [(1, 'Through the gate, in review')],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose s24 is at v1, and a v2.json in its folder with no v2.md, a version never written,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 15, 20),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              markdown: throughTheGate,
            );
            await File(
              '${world.folderOf(coordinator, 's24')}/v2.json',
            ).writeAsString('{"at": "2026-11-09T18:00:00.000Z", "title": "Ste');
          });

          group('when it sets s24 again,', () {
            late String line;
            late Object? record;

            setUpAll(() async {
              world.clock = DateTime(2026, 11, 9, 17, 2);
              line = await world.state.set(
                coordinator.token,
                's24',
                markdown: roundThree,
              );
              record = jsonDecode(
                await File(
                  '${world.folderOf(coordinator, 's24')}/v2.json',
                ).readAsString(),
              );
            });

            test('then it prints "s24 · v2".', () {
              expect(line, 's24 · v2');
            });

            test('then v2.json is this write\'s record.', () {
              expect(record, {
                'at': DateTime(2026, 11, 9, 17, 2).toUtc().toIso8601String(),
                'title': 'S24 · Pause one agent',
                'members': <Object?>[],
                'dropped': false,
              });
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
