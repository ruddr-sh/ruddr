import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// What's new on the state's items (design page 8, What changed is marked
/// where it stands; S75): the server works out what changed on each item
/// since you read it, so the agent writes no summary. Each view carries it
/// as data, for the app to word: the version you read it at, where it
/// stood then, whether it finished since, and its lines since. The
/// headline, the facts and a flag out of the panel carry none. An item
/// counts as read up to the later of its own mark and the chat's.
void main() {
  withServerpod(
    'What changed since you read it',
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator whose feature conflict, read at v1 at Build, then moved to review at 17:48 and was re-reviewed at 18:40, whose fix retry, read at v1 at Build, was done at 17:30, whose fix crash was read at its latest, and whose feature batch, schema up next and flag ci were never read, with the headline, the fact release and the flag old out of the panel,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 13, 30),
            );
            coordinator = await world.coordinatorOf('sync');
            final chat = coordinator.chatId;
            await world.state.set(
              coordinator.token,
              'now',
              markdown: 'Conflict resolution is in re-review',
            );
            await world.state.item(
              coordinator.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              steps: ['Design', 'Build', 'Review', 'Ship'],
              at: 'Build',
              markdown: 'Built: last-writer-wins per field',
            );
            await world.state.flag(
              coordinator.token,
              'old',
              'Linux CI was slow',
              'Since the old runner image',
            );
            await world.state.drop(coordinator.token, 'old', null);
            world.clock = DateTime(2026, 11, 11, 14);
            await world.state.next(
              coordinator.token,
              'schema',
              kind: StateItemKind.feature,
              title: 'Schema export',
              line: 'After batch uploads',
            );
            world.clock = DateTime(2026, 11, 11, 15);
            await world.state.item(
              coordinator.token,
              'retry',
              kind: StateItemKind.fix,
              title: 'Retry backoff caps at 30 s',
              at: 'Build',
              markdown: 'Capping the backoff',
            );
            world.clock = DateTime(2026, 11, 11, 16);
            await world.state.fact(
              coordinator.token,
              'release',
              'Released',
              '0.9.2 on pub.dev',
            );
            world.clock = DateTime(2026, 11, 11, 16, 5);
            await world.state.item(
              coordinator.token,
              'crash',
              kind: StateItemKind.fix,
              title: 'Crash on an empty table',
              at: 'Review',
              markdown: 'Next for the reviewer: a guard',
            );
            world.clock = DateTime(2026, 11, 11, 16, 30);
            await world.state.read(chat, 'conflict', 1);
            await world.state.read(chat, 'retry', 1);
            await world.state.read(chat, 'crash', 1);
            world.clock = DateTime(2026, 11, 11, 17, 30);
            await world.state.done(
              coordinator.token,
              'retry',
              'Merged to main',
            );
            world.clock = DateTime(2026, 11, 11, 17, 48);
            await world.state.item(
              coordinator.token,
              'conflict',
              at: 'Review',
              markdown: 'Moved to review, which asked for two fixes',
            );
            world.clock = DateTime(2026, 11, 11, 18, 12);
            await world.state.item(
              coordinator.token,
              'batch',
              kind: StateItemKind.feature,
              title: 'Batch uploads',
              steps: ['Design', 'Build', 'Review', 'Ship'],
              at: 'Build',
              markdown: 'Server half built',
            );
            world.clock = DateTime(2026, 11, 11, 18, 20);
            await world.state.flag(
              coordinator.token,
              'ci',
              'Windows CI is twice as slow',
              "Since Monday's runner image; nothing fails",
            );
            world.clock = DateTime(2026, 11, 11, 18, 40);
            await world.state.item(
              coordinator.token,
              'conflict',
              markdown: 'The reviewer is re-reviewing the two fixes',
            );
          });

          group('when the app watches its chat,', () {
            late Map<String, StateBlockView> views;

            setUpAll(() async {
              final snapshot = await world.state
                  .watch(coordinator.chatId)
                  .first;
              views = {for (final view in snapshot.blocks!) view.block: view};
            });

            test(
              'then conflict\'s news is read at v1 at Build, not finished, with its lines since, the latest first.',
              () {
                expect(newsOf(views['conflict']!), [
                  1,
                  'Build',
                  false,
                  [
                    (3, 'The reviewer is re-reviewing the two fixes'),
                    (2, 'Moved to review, which asked for two fixes'),
                  ],
                ]);
              },
            );

            test(
              'then retry\'s news is read at v1 at Build, finished since, with its done line.',
              () {
                expect(newsOf(views['retry']!), [
                  1,
                  'Build',
                  true,
                  [(2, 'Merged to main')],
                ]);
              },
            );

            test(
              'then batch, schema and ci, never read, are new from v0 with every line.',
              () {
                expect(
                  [
                    newsOf(views['batch']!),
                    newsOf(views['schema']!),
                    newsOf(views['ci']!),
                  ],
                  [
                    [
                      0,
                      null,
                      false,
                      [(1, 'Server half built')],
                    ],
                    [
                      0,
                      null,
                      false,
                      [(1, 'After batch uploads')],
                    ],
                    [
                      0,
                      null,
                      false,
                      [(1, "Since Monday's runner image; nothing fails")],
                    ],
                  ],
                );
              },
            );

            test('then crash, read at its latest, has no news.', () {
              expect(views['crash']!.news, isNull);
            });

            test(
              'then the headline, the fact release and the flag old out of the panel carry no news.',
              () {
                expect(
                  [
                    views['now']!.news,
                    views['release']!.news,
                    views['old']!.news,
                  ],
                  [null, null, null],
                );
              },
            );

            test(
              'then each item gives its latest version, which a read takes.',
              () {
                expect(
                  {
                    for (final view in views.values) view.block: view.version,
                  },
                  {
                    'now': 1,
                    'conflict': 3,
                    'old': 2,
                    'schema': 1,
                    'retry': 2,
                    'release': 1,
                    'crash': 1,
                    'batch': 1,
                    'ci': 1,
                  },
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose s24 was set at 15:20 and 17:02, whose a24 was set at 15:30, whose chat was marked seen at 16:00, as the app before page 8 marks it on opening the state, and whose s25 was set at 16:30,',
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
              markdown: 'Through the gate, in review',
            );
            world.clock = DateTime(2026, 11, 9, 15, 30);
            await world.state.set(
              coordinator.token,
              'a24',
              title: 'A24 · Pause, in the app',
              markdown: 'Approved · lands with S24',
            );
            await world.state.seen(
              coordinator.chatId,
              DateTime(2026, 11, 9, 16).toUtc(),
            );
            world.clock = DateTime(2026, 11, 9, 16, 30);
            await world.state.set(
              coordinator.token,
              's25',
              title: 'S25 · Projects and notes',
              markdown: 'Approved · lands after S24',
            );
            world.clock = DateTime(2026, 11, 9, 17, 2);
            await world.state.set(
              coordinator.token,
              's24',
              markdown: 'Review round 3 · server-reviewer',
            );
          });

          group('when the app watches its chat,', () {
            late Map<String, StateBlockView> views;

            setUpAll(() async {
              final snapshot = await world.state
                  .watch(coordinator.chatId)
                  .first;
              views = {for (final view in snapshot.blocks!) view.block: view};
            });

            test(
              'then s24 counts as read up to v1, the chat\'s mark, with v2 since.',
              () {
                expect(newsOf(views['s24']!), [
                  1,
                  null,
                  false,
                  [(2, 'Review round 3 · server-reviewer')],
                ]);
              },
            );

            test('then a24, all before the mark, has no news.', () {
              expect(views['a24']!.news, isNull);
            });

            test('then s25, first written after the mark, is new.', () {
              expect(newsOf(views['s25']!), [
                0,
                null,
                false,
                [(1, 'Approved · lands after S24')],
              ]);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// [view]'s news as a list, which compares whole: the version read, the
/// step then, whether it finished since, and its lines since, each as its
/// version and text; null for none.
List<Object?>? newsOf(StateBlockView view) {
  final news = view.news;
  if (news == null) return null;
  return [
    news.readVersion,
    news.readStep,
    news.finished,
    [for (final line in news.lines) (line.version, line.text)],
  ];
}
