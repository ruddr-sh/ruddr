import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// The state's items (design page 8, What the agent writes; S75): a
/// feature or a fix, in progress, up next or done, with no steps or stage
/// (S77; the owner, 2026-11-12, note state/n1: "There is no need for the
/// `--steps` and `--at`"), beside the facts of the routine, each call
/// printing its one short line, and each item read back by the app as it
/// was written: an agent working alone's, since a team's agent writes its
/// headline alone, and flags are retired (S367; state-r3/p1 A, p4 A).
void main() {
  withServerpod(
    "Writing the state's items",
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator in the project "sync", working alone,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18, 40),
            );
            coordinator = await world.coordinatorOf('sync');
          });

          group(
            'when it puts conflict in progress as the feature "Conflict resolution" from "The reviewer is re-reviewing the two fixes" and a detail,',
            () {
              late String line;
              late StateBlockView view;
              late Object? record;

              setUpAll(() async {
                line = await world.state.item(
                  coordinator.token,
                  'conflict',
                  kind: StateItemKind.feature,
                  title: 'Conflict resolution',
                  markdown:
                      'The reviewer is re-reviewing the two fixes\n'
                      'A merge that drops a field, and a test that can\'t fail.',
                );
                view = await world.viewOf(coordinator, 'conflict');
                record = jsonDecode(
                  await File(
                    '${world.folderOf(coordinator, 'conflict')}/v1.json',
                  ).readAsString(),
                );
              });

              test('then it prints "conflict · v1".', () {
                expect(line, 'conflict · v1');
              });

              test(
                'then the app reads a feature in progress titled "Conflict resolution" with that line, and no one on it.',
                () {
                  expect(standing(view), {
                    'kind': StateItemKind.feature,
                    'title': 'Conflict resolution',
                    'upNext': false,
                    'dropped': false,
                    'members': <(String, int)>[],
                    'lines': [
                      (1, 'The reviewer is re-reviewing the two fixes'),
                    ],
                  });
                },
              );

              test(
                'then v1.json beside it records the feature, with no steps or step.',
                () {
                  expect(record, {
                    'at': DateTime(
                      2026,
                      11,
                      11,
                      18,
                      40,
                    ).toUtc().toIso8601String(),
                    'title': 'Conflict resolution',
                    'members': <Object>[],
                    'dropped': false,
                    'kind': 'feature',
                  });
                },
              );
            },
          );

          group(
            'when it puts crash in progress as the fix "Crash on an empty table" from "Next for the reviewer: a guard, and a test that fails without it",',
            () {
              late String line;
              late StateBlockView view;

              setUpAll(() async {
                line = await world.state.item(
                  coordinator.token,
                  'crash',
                  kind: StateItemKind.fix,
                  title: 'Crash on an empty table',
                  markdown:
                      'Next for the reviewer: a guard, and a test that fails '
                      'without it',
                );
                view = await world.viewOf(coordinator, 'crash');
              });

              test('then it prints "crash · v1".', () {
                expect(line, 'crash · v1');
              });

              test(
                'then the app reads a fix in progress, with no one on it.',
                () {
                  expect(standing(view), {
                    'kind': StateItemKind.fix,
                    'title': 'Crash on an empty table',
                    'upNext': false,
                    'dropped': false,
                    'members': <(String, int)>[],
                    'lines': [
                      (
                        1,
                        'Next for the reviewer: a guard, and a test that fails '
                            'without it',
                      ),
                    ],
                  });
                },
              );
            },
          );

          group(
            'when it puts schema up next as the feature "Schema export", "After batch uploads",',
            () {
              late String line;
              late StateBlockView view;

              setUpAll(() async {
                line = await world.state.next(
                  coordinator.token,
                  'schema',
                  kind: StateItemKind.feature,
                  title: 'Schema export',
                  line: 'After batch uploads',
                );
                view = await world.viewOf(coordinator, 'schema');
              });

              test('then it prints "schema · next".', () {
                expect(line, 'schema · next');
              });

              test(
                'then the app reads a feature up next, and that line.',
                () {
                  expect(standing(view), {
                    'kind': StateItemKind.feature,
                    'title': 'Schema export',
                    'upNext': true,
                    'dropped': false,
                    'members': <(String, int)>[],
                    'lines': [(1, 'After batch uploads')],
                  });
                },
              );
            },
          );

          group(
            'when it sets the fact release, "Released", to "0.9.2 on pub.dev",',
            () {
              late String line;
              late StateBlockView view;

              setUpAll(() async {
                line = await world.state.fact(
                  coordinator.token,
                  'release',
                  'Released',
                  '0.9.2 on pub.dev',
                );
                view = await world.viewOf(coordinator, 'release');
              });

              test('then it prints "release · v1".', () {
                expect(line, 'release · v1');
              });

              test(
                'then the app reads a fact labelled "Released" whose line is its value.',
                () {
                  expect(standing(view), {
                    'kind': StateItemKind.fact,
                    'title': 'Released',
                    'upNext': false,
                    'dropped': false,
                    'members': <(String, int)>[],
                    'lines': [(1, '0.9.2 on pub.dev')],
                  });
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose retry is in progress as the fix "Retry backoff caps at 30 s",',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 16, 5),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'retry',
              kind: StateItemKind.fix,
              title: 'Retry backoff caps at 30 s',
              markdown: 'Capped, with its test',
            );
          });

          group('when it marks retry done with "Merged to main",', () {
            late String line;
            late StateBlockView view;

            setUpAll(() async {
              world.clock = DateTime(2026, 11, 11, 17, 30);
              line = await world.state.done(
                coordinator.token,
                'retry',
                'Merged to main',
              );
              view = await world.wholeOf(coordinator, 'retry');
            });

            test('then it prints "retry · done".', () {
              expect(line, 'retry · done');
            });

            test(
              'then the app reads the fix done at 17:30, "Merged to main" its last line.',
              () {
                expect(
                  [view.droppedAt, standing(view)['lines']],
                  [
                    DateTime(2026, 11, 11, 17, 30).toUtc(),
                    [(2, 'Merged to main'), (1, 'Capped, with its test')],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose fix retry was done with "Merged to main",',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 16, 5),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'retry',
              kind: StateItemKind.fix,
              title: 'Retry backoff caps at 30 s',
              markdown: 'Capped, with its test',
            );
            await world.state.done(
              coordinator.token,
              'retry',
              'Merged to main',
            );
          });

          group(
            'when it puts retry back in progress, from "Reverted: the cap broke the sync",',
            () {
              late String line;
              late StateBlockView view;

              setUpAll(() async {
                line = await world.state.item(
                  coordinator.token,
                  'retry',
                  markdown: 'Reverted: the cap broke the sync',
                );
                view = await world.wholeOf(coordinator, 'retry');
              });

              test('then it prints "retry · v3".', () {
                expect(line, 'retry · v3');
              });

              test(
                'then the app reads the fix in progress, its history going on.',
                () {
                  expect(standing(view), {
                    'kind': StateItemKind.fix,
                    'title': 'Retry backoff caps at 30 s',
                    'upNext': false,
                    'dropped': false,
                    'members': <(String, int)>[],
                    'lines': [
                      (3, 'Reverted: the cap broke the sync'),
                      (2, 'Merged to main'),
                      (1, 'Capped, with its test'),
                    ],
                  });
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose schema is up next as the feature "Schema export",',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 16, 5),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.next(
              coordinator.token,
              'schema',
              kind: StateItemKind.feature,
              title: 'Schema export',
              line: 'After batch uploads',
            );
          });

          group(
            'when it puts schema in progress from "Designing the export\'s format",',
            () {
              late String line;
              late StateBlockView view;

              setUpAll(() async {
                line = await world.state.item(
                  coordinator.token,
                  'schema',
                  markdown: "Designing the export's format",
                );
                view = await world.wholeOf(coordinator, 'schema');
              });

              test('then it prints "schema · v2".', () {
                expect(line, 'schema · v2');
              });

              test(
                'then the app reads the feature in progress, after its line up next.',
                () {
                  expect(standing(view), {
                    'kind': StateItemKind.feature,
                    'title': 'Schema export',
                    'upNext': false,
                    'dropped': false,
                    'members': <(String, int)>[],
                    'lines': [
                      (2, "Designing the export's format"),
                      (1, 'After batch uploads'),
                    ],
                  });
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose conflict is the feature "Conflict resolution" in progress,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18, 2),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              markdown: 'Review asked for two fixes',
            );
          });

          group(
            'when a later write pipes in only "The reviewer is re-reviewing the two fixes",',
            () {
              late String line;
              late StateBlockView view;

              setUpAll(() async {
                world.clock = DateTime(2026, 11, 11, 18, 40);
                line = await world.state.item(
                  coordinator.token,
                  'conflict',
                  markdown: 'The reviewer is re-reviewing the two fixes',
                );
                view = await world.wholeOf(coordinator, 'conflict');
              });

              test('then it prints "conflict · v2".', () {
                expect(line, 'conflict · v2');
              });

              test(
                'then the app reads the feature as it was, the new line on top.',
                () {
                  expect(standing(view), {
                    'kind': StateItemKind.feature,
                    'title': 'Conflict resolution',
                    'upNext': false,
                    'dropped': false,
                    'members': <(String, int)>[],
                    'lines': [
                      (2, 'The reviewer is re-reviewing the two fixes'),
                      (1, 'Review asked for two fixes'),
                    ],
                  });
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose fact release is "0.9.1 on pub.dev",',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 10, 10, 5),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.fact(
              coordinator.token,
              'release',
              'Released',
              '0.9.1 on pub.dev',
            );
          });

          group('when it sets release to "0.9.2 on pub.dev",', () {
            late String line;
            late StateBlockView view;

            setUpAll(() async {
              world.clock = DateTime(2026, 11, 11, 10, 5);
              line = await world.state.fact(
                coordinator.token,
                'release',
                'Released',
                '0.9.2 on pub.dev',
              );
              view = await world.viewOf(coordinator, 'release');
            });

            test('then it prints "release · v2".', () {
              expect(line, 'release · v2');
            });

            test('then the app reads both values, the newest first.', () {
              expect(standing(view)['lines'], [
                (2, '0.9.2 on pub.dev'),
                (1, '0.9.1 on pub.dev'),
              ]);
            });

            test(
              'then each value keeps when it was set, as the team\'s day marks each release (S102).',
              () {
                expect(
                  [for (final line in view.lines) (line.version, line.at)],
                  [
                    (2, DateTime(2026, 11, 11, 10, 5).toUtc()),
                    (1, DateTime(2026, 11, 10, 10, 5).toUtc()),
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator with the feature conflict and the fix crash in progress, schema up next and the fact release,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18, 40),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              markdown: 'The reviewer is re-reviewing the two fixes',
            );
            await world.state.item(
              coordinator.token,
              'crash',
              kind: StateItemKind.fix,
              title: 'Crash on an empty table',
              markdown: 'Next for the reviewer: a guard',
            );
            await world.state.next(
              coordinator.token,
              'schema',
              kind: StateItemKind.feature,
              title: 'Schema export',
              line: 'After batch uploads',
            );
            await world.state.fact(
              coordinator.token,
              'release',
              'Released',
              '0.9.2 on pub.dev',
            );
          });

          test(
            'when it puts batch in progress without naming it a feature or a fix, '
            'then it is refused as new.',
            () async {
              expect(
                await failureOf(
                  () => world.state.item(
                    coordinator.token,
                    'batch',
                    markdown: 'Server half built',
                  ),
                ),
                refused(
                  AgentErrorKind.invalid,
                  "batch is new: name it --feature '<title>' or --fix '<title>'",
                ),
              );
            },
          );

          test(
            'when it puts batch in progress as a fix with no title, '
            'then it is refused as new.',
            () async {
              expect(
                await failureOf(
                  () => world.state.item(
                    coordinator.token,
                    'batch',
                    kind: StateItemKind.fix,
                    markdown: 'Server half built',
                  ),
                ),
                refused(
                  AgentErrorKind.invalid,
                  "batch is new: name it --feature '<title>' or --fix '<title>'",
                ),
              );
            },
          );

          test(
            'when it puts the fact release in progress, '
            'then it is refused, naming the call that changes it.',
            () async {
              expect(
                await failureOf(
                  () => world.state.item(
                    coordinator.token,
                    'release',
                    kind: StateItemKind.fix,
                    title: 'Release 0.9.3',
                    markdown: 'Building',
                  ),
                ),
                refused(
                  AgentErrorKind.invalid,
                  'release is a fact: state fact release changes it',
                ),
              );
            },
          );

          test(
            'when it puts crash, in progress, up next, '
            'then it is refused as in progress.',
            () async {
              expect(
                await failureOf(
                  () => world.state.next(
                    coordinator.token,
                    'crash',
                    kind: StateItemKind.fix,
                    title: 'Crash on an empty table',
                    line: 'After conflict',
                  ),
                ),
                refused(
                  AgentErrorKind.invalid,
                  'crash is in progress: state item crash or state done crash',
                ),
              );
            },
          );

          test(
            'when it marks the fact release done, '
            'then it is refused, naming the drop that takes it out.',
            () async {
              expect(
                await failureOf(
                  () => world.state.done(coordinator.token, 'release', 'Gone'),
                ),
                refused(
                  AgentErrorKind.invalid,
                  'release is a fact: state drop release takes it out',
                ),
              );
            },
          );

          test(
            'when it sets conflict as a fact, '
            'then it is refused, naming the call that changes it.',
            () async {
              expect(
                await failureOf(
                  () => world.state.fact(
                    coordinator.token,
                    'conflict',
                    'Conflicts',
                    'Two',
                  ),
                ),
                refused(
                  AgentErrorKind.invalid,
                  'conflict is a feature: state item conflict changes it',
                ),
              );
            },
          );

          test(
            'when it drops conflict with no line, '
            'then it is refused for its last line.',
            () async {
              expect(
                await failureOf(
                  () => world.state.drop(coordinator.token, 'conflict', null),
                ),
                refused(
                  AgentErrorKind.invalid,
                  "a drop names the block's last line: state drop conflict "
                  "'<last line>'",
                ),
              );
            },
          );

          test(
            'when it puts now in progress, '
            'then it is refused as the headline.',
            () async {
              expect(
                await failureOf(
                  () => world.state.item(
                    coordinator.token,
                    'now',
                    kind: StateItemKind.fix,
                    title: 'Now',
                    markdown: 'Landing',
                  ),
                ),
                refused(
                  AgentErrorKind.invalid,
                  "now is the headline: state set now <<'MD'",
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

/// What [view] says of its item, to compare whole: what it is, its title,
/// whether it's up next or dropped, the members on it by name and chat,
/// and its lines, the newest first, each with its version.
Map<String, Object?> standing(StateBlockView view) => {
  'kind': view.kind,
  'title': view.title,
  'upNext': view.upNext,
  'dropped': view.droppedAt != null,
  'members': [for (final member in view.members) (member.name, member.chatId)],
  'lines': [for (final line in view.lines) (line.version, line.text)],
};

/// A refusal of [kind], saying [message].
Matcher refused(AgentErrorKind kind, String message) => isA<AgentException>()
    .having((error) => error.kind, 'kind', kind)
    .having((error) => error.message, 'message', message);
