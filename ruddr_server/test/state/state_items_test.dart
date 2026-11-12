import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// The state's items (design page 8, What the agent writes; S75): a
/// feature with its steps and the one it's at, or a fix at its stage, each
/// in progress, up next or done, beside the facts of the routine and the
/// flags, each call printing its one short line, and each item read back
/// by the app as it was written.
void main() {
  withServerpod(
    "Writing the state's items",
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator in the project "sync" with its member reviewer,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18, 40),
            );
            coordinator = await world.coordinatorOf('sync');
            reviewer = await world.memberOf(
              coordinator,
              'reviewer',
              name: 'reviewer',
            );
          });

          group(
            'when it puts conflict in progress as the feature "Conflict resolution" of the steps Design, Build, Review and Ship at Review with the reviewer on it from "The reviewer is re-reviewing the two fixes" and a detail,',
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
                  steps: ['Design', 'Build', 'Review', 'Ship'],
                  at: 'Review',
                  who: ['reviewer'],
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

              test('then it prints "conflict · Review · v1".', () {
                expect(line, 'conflict · Review · v1');
              });

              test(
                'then the app reads a feature in progress titled "Conflict resolution" at Review of its four steps with the reviewer on it and that line.',
                () {
                  expect(standing(view), {
                    'kind': StateItemKind.feature,
                    'title': 'Conflict resolution',
                    'steps': ['Design', 'Build', 'Review', 'Ship'],
                    'step': 'Review',
                    'upNext': false,
                    'dropped': false,
                    'members': [('reviewer', reviewer.chatId)],
                    'lines': [
                      (
                        1,
                        'The reviewer is re-reviewing the two fixes',
                        'Review',
                      ),
                    ],
                  });
                },
              );

              test(
                'then v1.json beside it records the feature, its steps and the step it\'s at.',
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
                    'members': [
                      {'name': 'reviewer', 'chatId': reviewer.chatId},
                    ],
                    'dropped': false,
                    'kind': 'feature',
                    'steps': ['Design', 'Build', 'Review', 'Ship'],
                    'step': 'Review',
                  });
                },
              );
            },
          );

          group(
            'when it puts crash in progress as the fix "Crash on an empty table" at Review from "Next for the reviewer: a guard, and a test that fails without it",',
            () {
              late String line;
              late StateBlockView view;

              setUpAll(() async {
                line = await world.state.item(
                  coordinator.token,
                  'crash',
                  kind: StateItemKind.fix,
                  title: 'Crash on an empty table',
                  at: 'Review',
                  markdown:
                      'Next for the reviewer: a guard, and a test that fails '
                      'without it',
                );
                view = await world.viewOf(coordinator, 'crash');
              });

              test('then it prints "crash · Review · v1".', () {
                expect(line, 'crash · Review · v1');
              });

              test(
                'then the app reads a fix in progress at Review, with no steps and no one on it.',
                () {
                  expect(standing(view), {
                    'kind': StateItemKind.fix,
                    'title': 'Crash on an empty table',
                    'steps': null,
                    'step': 'Review',
                    'upNext': false,
                    'dropped': false,
                    'members': <(String, int)>[],
                    'lines': [
                      (
                        1,
                        'Next for the reviewer: a guard, and a test that fails '
                            'without it',
                        'Review',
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
                'then the app reads a feature up next with no steps or step, and that line.',
                () {
                  expect(standing(view), {
                    'kind': StateItemKind.feature,
                    'title': 'Schema export',
                    'steps': null,
                    'step': null,
                    'upNext': true,
                    'dropped': false,
                    'members': <(String, int)>[],
                    'lines': [(1, 'After batch uploads', null)],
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
                    'steps': null,
                    'step': null,
                    'upNext': false,
                    'dropped': false,
                    'members': <(String, int)>[],
                    'lines': [(1, '0.9.2 on pub.dev', null)],
                  });
                },
              );
            },
          );

          group(
            'when it flags ci as "Windows CI is twice as slow" with "Since Monday\'s runner image; nothing fails",',
            () {
              late String line;
              late StateBlockView view;

              setUpAll(() async {
                line = await world.state.flag(
                  coordinator.token,
                  'ci',
                  'Windows CI is twice as slow',
                  "Since Monday's runner image; nothing fails",
                );
                view = await world.viewOf(coordinator, 'ci');
              });

              test('then it prints "ci · flag".', () {
                expect(line, 'ci · flag');
              });

              test('then the app reads a flag with its title and line.', () {
                expect(standing(view), {
                  'kind': StateItemKind.flag,
                  'title': 'Windows CI is twice as slow',
                  'steps': null,
                  'step': null,
                  'upNext': false,
                  'dropped': false,
                  'members': <(String, int)>[],
                  'lines': [
                    (1, "Since Monday's runner image; nothing fails", null),
                  ],
                });
              });
            },
          );
        },
      );

      group(
        'Given a coordinator whose retry is in progress as the fix "Retry backoff caps at 30 s" at Build,',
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
              at: 'Build',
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
              view = await world.viewOf(coordinator, 'retry');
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
                    [
                      (2, 'Merged to main', 'Build'),
                      (1, 'Capped, with its test', 'Build'),
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose fix retry, at Build, was done with "Merged to main",',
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
              at: 'Build',
              markdown: 'Capped, with its test',
            );
            await world.state.done(
              coordinator.token,
              'retry',
              'Merged to main',
            );
          });

          group(
            'when it puts retry back in progress at Review, from "Reverted: the cap broke the sync",',
            () {
              late String line;
              late StateBlockView view;

              setUpAll(() async {
                line = await world.state.item(
                  coordinator.token,
                  'retry',
                  at: 'Review',
                  markdown: 'Reverted: the cap broke the sync',
                );
                view = await world.viewOf(coordinator, 'retry');
              });

              test('then it prints "retry · Review · v3".', () {
                expect(line, 'retry · Review · v3');
              });

              test(
                'then the app reads the fix in progress at Review, its history going on.',
                () {
                  expect(standing(view), {
                    'kind': StateItemKind.fix,
                    'title': 'Retry backoff caps at 30 s',
                    'steps': null,
                    'step': 'Review',
                    'upNext': false,
                    'dropped': false,
                    'members': <(String, int)>[],
                    'lines': [
                      (3, 'Reverted: the cap broke the sync', 'Review'),
                      (2, 'Merged to main', 'Build'),
                      (1, 'Capped, with its test', 'Build'),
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
            'when it puts schema in progress with the steps Design and Build at "build" from "Designing the export\'s format",',
            () {
              late String line;
              late StateBlockView view;

              setUpAll(() async {
                line = await world.state.item(
                  coordinator.token,
                  'schema',
                  steps: ['Design', 'Build'],
                  at: 'build',
                  markdown: "Designing the export's format",
                );
                view = await world.viewOf(coordinator, 'schema');
              });

              test(
                'then it prints "schema · Build · v2", the step as its steps name it.',
                () {
                  expect(line, 'schema · Build · v2');
                },
              );

              test(
                'then the app reads the feature in progress at Build, after its line up next.',
                () {
                  expect(standing(view), {
                    'kind': StateItemKind.feature,
                    'title': 'Schema export',
                    'steps': ['Design', 'Build'],
                    'step': 'Build',
                    'upNext': false,
                    'dropped': false,
                    'members': <(String, int)>[],
                    'lines': [
                      (2, "Designing the export's format", 'Build'),
                      (1, 'After batch uploads', null),
                    ],
                  });
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose conflict is the feature "Conflict resolution" at Review of the steps Design, Build, Review and Ship with the reviewer on it,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18, 2),
            );
            coordinator = await world.coordinatorOf('sync');
            reviewer = await world.memberOf(
              coordinator,
              'reviewer',
              name: 'reviewer',
            );
            await world.state.item(
              coordinator.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              steps: ['Design', 'Build', 'Review', 'Ship'],
              at: 'Review',
              who: ['reviewer'],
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
                view = await world.viewOf(coordinator, 'conflict');
              });

              test('then it prints "conflict · Review · v2".', () {
                expect(line, 'conflict · Review · v2');
              });

              test(
                'then the app reads the feature as it was, the new line on top.',
                () {
                  expect(standing(view), {
                    'kind': StateItemKind.feature,
                    'title': 'Conflict resolution',
                    'steps': ['Design', 'Build', 'Review', 'Ship'],
                    'step': 'Review',
                    'upNext': false,
                    'dropped': false,
                    'members': [('reviewer', reviewer.chatId)],
                    'lines': [
                      (
                        2,
                        'The reviewer is re-reviewing the two fixes',
                        'Review',
                      ),
                      (1, 'Review asked for two fixes', 'Review'),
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
                (2, '0.9.2 on pub.dev', null),
                (1, '0.9.1 on pub.dev', null),
              ]);
            });
          });
        },
      );

      group(
        'Given a coordinator that flagged ci, "Windows CI is twice as slow",',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18, 20),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.flag(
              coordinator.token,
              'ci',
              'Windows CI is twice as slow',
              "Since Monday's runner image; nothing fails",
            );
          });

          group('when it drops ci with no line,', () {
            late String line;
            late StateBlockView view;

            setUpAll(() async {
              world.clock = DateTime(2026, 11, 11, 19);
              line = await world.state.drop(coordinator.token, 'ci', null);
              view = await world.viewOf(coordinator, 'ci');
            });

            test('then it prints "ci · dropped".', () {
              expect(line, 'ci · dropped');
            });

            test(
              'then the app reads the flag out of the panel, its history kept with no line added.',
              () {
                expect(
                  [view.droppedAt, standing(view)['lines']],
                  [
                    DateTime(2026, 11, 11, 19).toUtc(),
                    [(1, "Since Monday's runner image; nothing fails", null)],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator that flagged ci, then dropped it,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18, 20),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.flag(
              coordinator.token,
              'ci',
              'Windows CI is twice as slow',
              "Since Monday's runner image; nothing fails",
            );
            await world.state.drop(coordinator.token, 'ci', null);
          });

          group(
            'when it flags ci again with "Slower again since today\'s image",',
            () {
              late String line;
              late StateBlockView view;

              setUpAll(() async {
                line = await world.state.flag(
                  coordinator.token,
                  'ci',
                  'Windows CI is twice as slow',
                  "Slower again since today's image",
                );
                view = await world.viewOf(coordinator, 'ci');
              });

              test('then it prints "ci · flag".', () {
                expect(line, 'ci · flag');
              });

              test(
                'then the app reads the flag back in the panel, at v3.',
                () {
                  expect(
                    [view.droppedAt, standing(view)['lines']],
                    [
                      null,
                      [
                        (3, "Slower again since today's image", null),
                        (1, "Since Monday's runner image; nothing fails", null),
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
        'Given a coordinator that took its flag ci out of the panel,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18, 20),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.flag(
              coordinator.token,
              'ci',
              'Windows CI is twice as slow',
              "Since Monday's runner image; nothing fails",
            );
            await world.state.drop(coordinator.token, 'ci', null);
          });

          test(
            'when it drops ci again, '
            'then it is refused, naming the flag call that puts it back, and nothing is written.',
            () async {
              final error = await failureOf(
                () => world.state.drop(coordinator.token, 'ci', null),
              );

              expect(
                [error, world.filesOf(coordinator, 'ci')],
                [
                  refused(
                    AgentErrorKind.invalid,
                    'ci is out of the panel: state flag ci puts it back',
                  ),
                  ['v1.json', 'v1.md', 'v2.json', 'v2.md'],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator with the feature conflict at Review of Design, Build, Review and Ship, the fix crash at Review, schema up next, the fact release and the flag ci,',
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
              steps: ['Design', 'Build', 'Review', 'Ship'],
              at: 'Review',
              markdown: 'The reviewer is re-reviewing the two fixes',
            );
            await world.state.item(
              coordinator.token,
              'crash',
              kind: StateItemKind.fix,
              title: 'Crash on an empty table',
              at: 'Review',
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
            await world.state.flag(
              coordinator.token,
              'ci',
              'Windows CI is twice as slow',
              "Since Monday's runner image; nothing fails",
            );
          });

          test(
            'when it puts batch in progress at Build without naming it a feature or a fix, '
            'then it is refused as new.',
            () async {
              expect(
                await failureOf(
                  () => world.state.item(
                    coordinator.token,
                    'batch',
                    at: 'Build',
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
            'when it puts batch in progress as a fix at Build with no title, '
            'then it is refused as new.',
            () async {
              expect(
                await failureOf(
                  () => world.state.item(
                    coordinator.token,
                    'batch',
                    kind: StateItemKind.fix,
                    at: 'Build',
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
            'when it puts batch in progress as the feature "Batch uploads" at Build with no steps, '
            'then it is refused for its steps.',
            () async {
              expect(
                await failureOf(
                  () => world.state.item(
                    coordinator.token,
                    'batch',
                    kind: StateItemKind.feature,
                    title: 'Batch uploads',
                    at: 'Build',
                    markdown: 'Server half built',
                  ),
                ),
                refused(
                  AgentErrorKind.invalid,
                  "a feature names its steps: --steps 'Design,Build,Review,Ship'",
                ),
              );
            },
          );

          test(
            'when it puts batch in progress as the fix "Batch uploads" with no stage, '
            'then it is refused for its stage.',
            () async {
              expect(
                await failureOf(
                  () => world.state.item(
                    coordinator.token,
                    'batch',
                    kind: StateItemKind.fix,
                    title: 'Batch uploads',
                    markdown: 'Server half built',
                  ),
                ),
                refused(
                  AgentErrorKind.invalid,
                  'batch names its stage: --at <stage>',
                ),
              );
            },
          );

          test(
            'when it moves conflict to Deploy, none of its steps, '
            'then it is refused, naming its steps.',
            () async {
              expect(
                await failureOf(
                  () => world.state.item(
                    coordinator.token,
                    'conflict',
                    at: 'Deploy',
                    markdown: 'Deploying',
                  ),
                ),
                refused(
                  AgentErrorKind.invalid,
                  "Deploy is none of conflict's steps: Design,Build,Review,Ship",
                ),
              );
            },
          );

          test(
            'when it gives the fix crash steps, '
            'then it is refused, a fix having none.',
            () async {
              expect(
                await failureOf(
                  () => world.state.item(
                    coordinator.token,
                    'crash',
                    steps: ['Guard', 'Test'],
                    markdown: 'Guarding',
                  ),
                ),
                refused(
                  AgentErrorKind.invalid,
                  'a fix has no steps: --at names its stage',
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
                    at: 'Build',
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
            'when it marks the flag ci done, '
            'then it is refused, naming the drop that takes it out.',
            () async {
              expect(
                await failureOf(
                  () => world.state.done(coordinator.token, 'ci', 'Fixed'),
                ),
                refused(
                  AgentErrorKind.invalid,
                  'ci is a flag: state drop ci takes it out',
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
                    at: 'Build',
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
/// steps and step, whether it's up next or dropped, the members on it by
/// name and chat, and its lines, the newest first, each with its version
/// and step.
Map<String, Object?> standing(StateBlockView view) => {
  'kind': view.kind,
  'title': view.title,
  'steps': view.steps,
  'step': view.step,
  'upNext': view.upNext,
  'dropped': view.droppedAt != null,
  'members': [for (final member in view.members) (member.name, member.chatId)],
  'lines': [
    for (final line in view.lines) (line.version, line.text, line.step),
  ],
};

/// A refusal of [kind], saying [message].
Matcher refused(AgentErrorKind kind, String message) => isA<AgentException>()
    .having((error) => error.kind, 'kind', kind)
    .having((error) => error.message, 'message', message);
