import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// Where the model sits on the picker's map: options A, the
/// recommendation, and B.
const map =
    '# Where does the model sit on the map?\n'
    '## A. By its maker {rec}\n'
    '## B. By its speed';

/// A page its agent opened by mistake, taken off its chat (S83): `ruddr
/// page drop` leaves it out of its chat's pages, with a line there saying
/// so, and withdraws its open questions; its notes and versions stay in
/// its folder. Refused while your notes on it or on its open questions
/// wait for its agent's answer, or once you answered one of those
/// questions, and from any chat but the one that holds it.
void main() {
  withServerpod(
    'A page taken off its chat',
    (sessionBuilder, _) {
      /// Opens design/<topic>.html, in [repository], titled [title], its
      /// section d drawn in the states map, list and key, as [caller]'s
      /// page on [topic], and returns its row's id.
      Future<int> openPage(
        DecisionWorld world,
        String repository,
        Teammate caller, {
        required String topic,
        required String title,
      }) async {
        await writeIn(
          repository,
          'design/$topic.html',
          '<title>$title</title>'
              '<section id="d" data-states="map list key"><p>Drawn</p></section>',
        );
        await world.pages.open(
          caller.token,
          file: '$repository/design/$topic.html',
          topic: topic,
        );
        return (await world.pageRowsOf(caller)).single.id!;
      }

      /// Opens "Where does the model sit on the map?" as [caller]'s
      /// question on [topic]'s page at [at], waited for, or going on with
      /// [goesOnWith], and returns its row's id.
      Future<int> openQuestion(
        DecisionWorld world,
        Teammate caller, {
        required String topic,
        required String at,
        String? goesOnWith,
      }) async {
        final line = await world.decisions.open(
          caller.token,
          topic: topic,
          kind: DecisionKind.one,
          waits: goesOnWith == null,
          goesOnWith: goesOnWith,
          markdown: map,
          pageAt: at,
        );
        return world.decisions
            .decisionIn(world.projectOf(caller), line.split(' · ').first)!
            .id!;
      }

      /// What an app watching [world]'s pages gets, as it comes, its
      /// snapshot waited for. Followed until the test ends.
      Future<List<PageEvent>> watchingPages(DecisionWorld world) async {
        final events = <PageEvent>[];
        final subscription = world.pages.watch().listen(events.add);
        addTearDown(subscription.cancel);
        await until(() => events.isNotEmpty);
        return events;
      }

      /// What an app watching [world]'s decisions gets, as it comes, its
      /// snapshot waited for. Followed until the test ends.
      Future<List<DecisionEvent>> watchingDecisions(
        DecisionWorld world,
      ) async {
        final events = <DecisionEvent>[];
        final subscription = world.decisions.watch().listen(events.add);
        addTearDown(subscription.cancel);
        await until(() => events.isNotEmpty);
        return events;
      }

      /// Page [pageId]'s rows told in [events] after the snapshot, in order.
      List<Page> pagesToldOf(List<PageEvent> events, int pageId) => [
        for (final event in events.skip(1))
          if (event.page case final row? when row.id == pageId) row,
      ];

      /// Decision [decisionId]'s rows told in [events] after the snapshot,
      /// in order.
      List<Decision> toldOf(List<DecisionEvent> events, int decisionId) => [
        for (final event in events.skip(1))
          if (event.decision case final row? when row.id == decisionId) row,
      ];

      /// Decision [decisionId]'s row as an app watching [world]'s decisions
      /// gets it now, in its snapshot.
      Future<Decision> watchedRow(DecisionWorld world, int decisionId) async {
        final snapshot = await world.decisions.watch().first;
        return snapshot.decisions!.singleWhere((row) => row.id == decisionId);
      }

      /// Page [pageId]'s row as an app watching [world]'s pages gets it now,
      /// in its snapshot.
      Future<Page> watchedPage(DecisionWorld world, int pageId) async {
        final snapshot = await world.pages.watch().first;
        return snapshot.pages!.singleWhere((row) => row.id == pageId);
      }

      /// Where [row] stands: its state, whom it waits on and since when, and
      /// when and why it was withdrawn.
      List<Object?> standingOf(Decision row) => [
        row.state,
        row.waitsOn,
        row.waitsSince,
        row.withdrawnAt,
        row.withdrawnReason,
      ];

      /// [item], a page's line in its chat: its id, its entry's kind, its
      /// time, and the questions its entry names.
      List<Object?> lineOf(ChatItem item) => [
        item.id,
        item.pageEntry?.kind,
        item.at,
        item.pageEntry?.questions,
      ];

      /// The refusal's words [call] fails with; null when it doesn't fail.
      Future<String?> refusalOf(Future<Object?> call) => call.then(
        (_) => null,
        onError: (Object error) => (error as AgentException).message,
      );

      group(
        'Given the page "Picker, round 2" on picker-r2, opened at 09:00 by its coordinator, taking your notes at once, with your note n1 "Isn\'t this picker\'s page again?" its agent replied to, its question p1 waiting at "#d-map", p2 not blocking at "#d-list", going on with A, and p3 at "#d-key" you answered A and its agent settled on A,',
        () {
          var clock = DateTime.utc(2026, 11, 12, 9);
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late int p1;
          late int p2;
          late int p3;

          setUp(() async {
            clock = DateTime.utc(2026, 11, 12, 9);
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => clock,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'picker-r2',
              title: 'Picker, round 2',
            );
            await world.pages.setNotes(pageId, PageNotes.atOnce);
            await world.pages.note(
              pageId,
              version: 1,
              path: 'h1',
              element: 'Picker, round 2',
              text: 'Isn\'t this picker\'s page again?',
            );
            await world.pages.reply(
              coordinator.token,
              'picker-r2/n1',
              'It is: I\'ll drop it.',
            );
            p1 = await openQuestion(
              world,
              coordinator,
              topic: 'picker-r2',
              at: '#d-map',
            );
            p2 = await openQuestion(
              world,
              coordinator,
              topic: 'picker-r2',
              at: '#d-list',
              goesOnWith: 'A',
            );
            p3 = await openQuestion(
              world,
              coordinator,
              topic: 'picker-r2',
              at: '#d-key',
            );
            await world.decisions.answer(p3, version: 1, options: ['A']);
            await world.decisions.settle(coordinator.token, 'picker-r2/p3', [
              'A',
            ]);
          });

          group(
            'when its agent drops it at 09:10, as the desktop and the phone watch the pages and the decisions, and the app its chat,',
            () {
              late String line;
              late List<PageEvent> desktopPages;
              late List<PageEvent> phonePages;
              late List<DecisionEvent> desktopDecisions;
              late List<DecisionEvent> phoneDecisions;
              late List<ChatEvent> chat;
              late Decision settled;
              late bool keepsV1;
              late List<(Object?, Object?)> thread;

              /// The items [chat] brought, in order.
              List<ChatItem> chatItems() => [
                for (final event in chat) ...?event.items,
              ];

              setUp(() async {
                desktopPages = await watchingPages(world);
                phonePages = await watchingPages(world);
                desktopDecisions = await watchingDecisions(world);
                phoneDecisions = await watchingDecisions(world);
                chat = <ChatEvent>[];
                final watch = world.streams
                    .watch(coordinator.chatId)
                    .listen(chat.add);
                addTearDown(watch.cancel);
                await until(
                  () => chat.any((event) => event.kind == ChatEventKind.resync),
                );
                clock = DateTime.utc(2026, 11, 12, 9, 10);
                line = await world.pages.drop(
                  coordinator.token,
                  topic: 'picker-r2',
                );
                await until(
                  () =>
                      pagesToldOf(desktopPages, pageId).isNotEmpty &&
                      pagesToldOf(phonePages, pageId).isNotEmpty &&
                      toldOf(desktopDecisions, p2).isNotEmpty &&
                      toldOf(phoneDecisions, p2).isNotEmpty &&
                      chatItems().isNotEmpty,
                );
                settled = await watchedRow(world, p3);
                keepsV1 = File(
                  '${world.pageFolderOf(coordinator, 'picker-r2')}/v1/version.json',
                ).existsSync();
                thread = [
                  for (final entry in world.pageThreadOf(
                    coordinator,
                    'picker-r2',
                  ))
                    (entry['kind'], entry['id']),
                ];
              });

              test(
                'then it prints "picker-r2 · dropped · withdrew p1 p2".',
                () {
                  expect(line, 'picker-r2 · dropped · withdrew p1 p2');
                },
              );

              test('then each device is told the page dropped at 09:10.', () {
                expect(
                  [
                    pagesToldOf(desktopPages, pageId).last.droppedAt,
                    pagesToldOf(phonePages, pageId).last.droppedAt,
                  ],
                  [
                    DateTime.utc(2026, 11, 12, 9, 10),
                    DateTime.utc(2026, 11, 12, 9, 10),
                  ],
                );
              });

              test(
                'then each device is told p1 and p2 withdrawn at 09:10, with no reason, waiting on no one.',
                () {
                  final withdrawn = [
                    DecisionState.withdrawn,
                    null,
                    null,
                    DateTime.utc(2026, 11, 12, 9, 10),
                    null,
                  ];

                  expect(
                    [
                      standingOf(toldOf(desktopDecisions, p1).last),
                      standingOf(toldOf(desktopDecisions, p2).last),
                      standingOf(toldOf(phoneDecisions, p1).last),
                      standingOf(toldOf(phoneDecisions, p2).last),
                    ],
                    [withdrawn, withdrawn, withdrawn, withdrawn],
                  );
                },
              );

              test('then p3 stays settled on A.', () {
                expect(
                  [
                    settled.state,
                    [
                      for (final option in settled.chosen!) option.id,
                    ],
                  ],
                  [
                    DecisionState.settled,
                    ['A'],
                  ],
                );
              });

              test(
                'then the app is told the drop\'s line in its chat at 09:10, naming p1 and p2.',
                () {
                  expect(
                    [for (final item in chatItems()) lineOf(item)],
                    [
                      [
                        'page:$pageId:drop',
                        PageEntryKind.drop,
                        DateTime.utc(2026, 11, 12, 9, 10),
                        ['p1', 'p2'],
                      ],
                    ],
                  );
                },
              );

              test(
                'then the page\'s folder keeps its v1, and its thread n1 and its reply before the drop.',
                () {
                  expect(
                    [keepsV1, thread],
                    [
                      true,
                      [('note', 'n1'), ('reply', 'n2'), ('drop', null)],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given the page on picker-r2, opened by its coordinator, taking your notes at once, with its question p1 waiting at "#d-map",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late int p1;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'picker-r2',
              title: 'Picker, round 2',
            );
            await world.pages.setNotes(pageId, PageNotes.atOnce);
            p1 = await openQuestion(
              world,
              coordinator,
              topic: 'picker-r2',
              at: '#d-map',
            );
          });

          test(
            'when you note "Isn\'t this picker\'s page again?" on its title, and its agent drops it, '
            'then it is refused, naming your note.',
            () async {
              await world.pages.note(
                pageId,
                version: 1,
                path: 'h1',
                element: 'Picker, round 2',
                text: 'Isn\'t this picker\'s page again?',
              );

              final refusal = await refusalOf(
                world.pages.drop(coordinator.token, topic: 'picker-r2'),
              );

              expect(
                refusal,
                'the owner\'s notes on picker-r2 wait for your answer: '
                'picker-r2/n1',
              );
            },
          );

          test(
            'when you note "Ask it on picker\'s page." on p1, and its agent drops the page, '
            'then it is refused, naming p1.',
            () async {
              await world.decisions.note(
                p1,
                version: 1,
                pin: 'q',
                text: 'Ask it on picker\'s page.',
              );

              final refusal = await refusalOf(
                world.pages.drop(coordinator.token, topic: 'picker-r2'),
              );

              expect(
                refusal,
                'the owner\'s notes on picker-r2 wait for your answer: '
                'picker-r2/p1',
              );
            },
          );

          test(
            'when you note "Ask it on picker\'s page." on p1, its agent replies, and drops the page, '
            'then it prints "picker-r2 · dropped · withdrew p1".',
            () async {
              final note = await world.decisions.note(
                p1,
                version: 1,
                pin: 'q',
                text: 'Ask it on picker\'s page.',
              );
              await world.decisions.reply(
                coordinator.token,
                'picker-r2/p1',
                note.id!,
                'Asked there as picker/p4.',
              );

              final line = await world.pages.drop(
                coordinator.token,
                topic: 'picker-r2',
              );

              expect(line, 'picker-r2 · dropped · withdrew p1');
            },
          );

          test(
            'when you answer p1 with A, and its agent drops the page, '
            'then it is refused, as you answered p1.',
            () async {
              await world.decisions.answer(p1, version: 1, options: ['A']);

              final refusal = await refusalOf(
                world.pages.drop(coordinator.token, topic: 'picker-r2'),
              );

              expect(
                refusal,
                'picker-r2/p1 was answered, n1: a question the owner answered '
                'is never withdrawn; settle it, then drop the page',
              );
            },
          );

          test(
            'when another coordinator of its project drops it, '
            'then it is refused, as another chat\'s page.',
            () async {
              final other = await world.coordinatorBeside(coordinator);

              final refusal = await refusalOf(
                world.pages.drop(other.token, topic: 'picker-r2'),
              );

              expect(
                refusal,
                'picker-r2\'s page is another chat\'s: `ruddr page open` it to '
                'take it',
              );
            },
          );

          test(
            'when its agent drops it twice, '
            'then the second is refused, as dropped.',
            () async {
              await world.pages.drop(coordinator.token, topic: 'picker-r2');

              final refusal = await refusalOf(
                world.pages.drop(coordinator.token, topic: 'picker-r2'),
              );

              expect(refusal, 'picker-r2\'s page was dropped');
            },
          );

          test(
            'when its agent drops it, and publishes it, '
            'then the publish is refused, as dropped.',
            () async {
              await world.pages.drop(coordinator.token, topic: 'picker-r2');

              final refusal = await refusalOf(
                world.pages.publish(coordinator.token, topic: 'picker-r2'),
              );

              expect(refusal, 'picker-r2\'s page was dropped');
            },
          );

          test(
            'when its agent drops it, and you note on it, '
            'then your note is refused, as dropped.',
            () async {
              await world.pages.drop(coordinator.token, topic: 'picker-r2');

              final refusal = await refusalOf(
                world.pages.note(
                  pageId,
                  version: 1,
                  path: 'h1',
                  element: 'Picker, round 2',
                  text: 'Isn\'t this picker\'s page again?',
                ),
              );

              expect(refusal, 'picker-r2\'s page was dropped');
            },
          );

          test(
            'when its agent drops it, and you note on it, '
            'then you read that its agent closed the page, and that your note wasn\'t sent.',
            () async {
              await world.pages.drop(coordinator.token, topic: 'picker-r2');

              final refusal = await failureOf(
                () => world.pages.note(
                  pageId,
                  version: 1,
                  path: 'h1',
                  element: 'Picker, round 2',
                  text: 'Isn\'t this picker\'s page again?',
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'picker-r2\'s page was dropped',
                  says: "Its agent closed this page. Your note wasn't sent.",
                ),
              );
            },
          );
        },
      );

      group(
        'Given the page on picker-r2, opened by its coordinator, with its question p1 waiting, that its agent dropped at 09:10,',
        () {
          var clock = DateTime.utc(2026, 11, 12, 9);
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late int p1;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder, now: () => clock);
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'picker-r2',
              title: 'Picker, round 2',
            );
            p1 = await openQuestion(
              world,
              coordinator,
              topic: 'picker-r2',
              at: '#d-map',
            );
            clock = DateTime.utc(2026, 11, 12, 9, 10);
            await world.pages.drop(coordinator.token, topic: 'picker-r2');
          });

          group('when the server starts again,', () {
            late Page page;
            late Decision question;
            late List<ChatItem> chat;

            setUpAll(() async {
              clock = DateTime.utc(2026, 11, 12, 9, 30);
              await world.restart();
              page = await watchedPage(world, pageId);
              question = await watchedRow(world, p1);
              chat = (await world.streams.page(coordinator.chatId)).items;
            });

            test('then the app reads the page dropped at 09:10.', () {
              expect(page.droppedAt, DateTime.utc(2026, 11, 12, 9, 10));
            });

            test('then the app reads p1 withdrawn, waiting on no one.', () {
              expect(standingOf(question), [
                DecisionState.withdrawn,
                null,
                null,
                DateTime.utc(2026, 11, 12, 9, 10),
                null,
              ]);
            });

            test('then its chat holds the drop\'s line at 09:10.', () {
              expect(
                [
                  for (final item in chat)
                    if (item.pageEntry?.kind == PageEntryKind.drop)
                      lineOf(item),
                ],
                [
                  [
                    'page:$pageId:drop',
                    PageEntryKind.drop,
                    DateTime.utc(2026, 11, 12, 9, 10),
                    ['p1'],
                  ],
                ],
              );
            });
          });
        },
      );

      group(
        'Given the page on picker-r2, opened by its coordinator, taking your notes together, with its question p1 waiting at "#d-map",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late int p1;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'picker-r2',
              title: 'Picker, round 2',
            );
            p1 = await openQuestion(
              world,
              coordinator,
              topic: 'picker-r2',
              at: '#d-map',
            );
            await world.pages.setNotes(pageId, PageNotes.together);
          });

          test(
            'when you note "Isn\'t this picker\'s page again?" on its title, not sent yet, and its agent drops it, '
            'then it is refused, naming your note as waiting to be sent.',
            () async {
              await world.pages.note(
                pageId,
                version: 1,
                path: 'h1',
                element: 'Picker, round 2',
                text: 'Isn\'t this picker\'s page again?',
              );

              final refusal = await refusalOf(
                world.pages.drop(coordinator.token, topic: 'picker-r2'),
              );

              expect(
                refusal,
                'the owner\'s notes on picker-r2 wait to be sent to you: '
                'picker-r2/n1',
              );
            },
          );

          test(
            'when you note "Ask it on picker\'s page." on p1, not sent yet, and its agent drops the page, '
            'then it is refused, naming p1 as waiting to be sent.',
            () async {
              await world.decisions.note(
                p1,
                version: 1,
                pin: 'q',
                text: 'Ask it on picker\'s page.',
              );

              final refusal = await refusalOf(
                world.pages.drop(coordinator.token, topic: 'picker-r2'),
              );

              expect(
                refusal,
                'the owner\'s notes on picker-r2 wait to be sent to you: '
                'picker-r2/p1',
              );
            },
          );

          test(
            'when you note "Isn\'t this picker\'s page again?" on its title, send your notes, and its agent drops it, '
            'then it is refused, naming your note as waiting for its answer.',
            () async {
              await world.pages.note(
                pageId,
                version: 1,
                path: 'h1',
                element: 'Picker, round 2',
                text: 'Isn\'t this picker\'s page again?',
              );
              await world.pages.sendNotes(pageId);

              final refusal = await refusalOf(
                world.pages.drop(coordinator.token, topic: 'picker-r2'),
              );

              expect(
                refusal,
                'the owner\'s notes on picker-r2 wait for your answer: '
                'picker-r2/n1',
              );
            },
          );

          test(
            'when you note "Isn\'t this picker\'s page again?" on its title, delete it before it is sent, and its agent drops the page, '
            'then it prints "picker-r2 · dropped · withdrew p1".',
            () async {
              final note = await world.pages.note(
                pageId,
                version: 1,
                path: 'h1',
                element: 'Picker, round 2',
                text: 'Isn\'t this picker\'s page again?',
              );
              await world.pages.delete(pageId, note.id!);

              final line = await world.pages.drop(
                coordinator.token,
                topic: 'picker-r2',
              );

              expect(line, 'picker-r2 · dropped · withdrew p1');
            },
          );
        },
      );

      group(
        'Given the page on picker-r2, opened by its coordinator, taking your notes together, '
        'with your note "Isn\'t this picker\'s page again?" on its title and "Ask it on picker\'s page." on its question p1, neither sent,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            final pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'picker-r2',
              title: 'Picker, round 2',
            );
            final p1 = await openQuestion(
              world,
              coordinator,
              topic: 'picker-r2',
              at: '#d-map',
            );
            await world.pages.setNotes(pageId, PageNotes.together);
            await world.pages.note(
              pageId,
              version: 1,
              path: 'h1',
              element: 'Picker, round 2',
              text: 'Isn\'t this picker\'s page again?',
            );
            await world.decisions.note(
              p1,
              version: 1,
              pin: 'q',
              text: 'Ask it on picker\'s page.',
            );
          });

          test(
            'when the server starts again, and its agent drops the page, '
            'then it is refused, naming your note and p1 as waiting to be sent.',
            () async {
              await world.restart();

              final refusal = await refusalOf(
                world.pages.drop(coordinator.token, topic: 'picker-r2'),
              );

              expect(
                refusal,
                'the owner\'s notes on picker-r2 wait to be sent to you: '
                'picker-r2/n1, picker-r2/p1',
              );
            },
          );
        },
      );

      group(
        'Given the page on picker-r2, opened at 09:00 by its coordinator, and the database refusing the pages\' writes from 09:10 on,',
        () {
          var clock = DateTime.utc(2026, 11, 12, 9);
          var refusing = false;
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => clock,
              decisionSessions: <T>(action) async {
                if (refusing) throw StateError('the database refuses it');
                return action(sessionBuilder.build());
              },
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'picker-r2',
              title: 'Picker, round 2',
            );
            clock = DateTime.utc(2026, 11, 12, 9, 10);
            refusing = true;
          });

          group(
            'when its agent drops it at 09:10, its row\'s write refused,',
            () {
              late Object? failure;
              late Page? stored;

              setUpAll(() async {
                failure = await world.pages
                    .drop(coordinator.token, topic: 'picker-r2')
                    .then<Object?>(
                      (_) => null,
                      onError: (Object error) => error,
                    );
                stored = await Page.db.findById(sessionBuilder.build(), pageId);
              });

              test('then the drop fails with the database\'s refusal.', () {
                expect(
                  failure,
                  isA<StateError>().having(
                    (error) => error.message,
                    'message',
                    'the database refuses it',
                  ),
                );
              });

              test('then the database still holds the page, not dropped.', () {
                expect([stored?.id, stored?.droppedAt], [pageId, null]);
              });

              group(
                'and the server starts again with the database writing,',
                () {
                  late Page page;

                  setUpAll(() async {
                    refusing = false;
                    clock = DateTime.utc(2026, 11, 12, 9, 30);
                    await world.restart();
                    page = await watchedPage(world, pageId);
                  });

                  test('then the app reads the page dropped at 09:10.', () {
                    expect(page.droppedAt, DateTime.utc(2026, 11, 12, 9, 10));
                  });
                },
              );
            },
          );
        },
      );

      group(
        'Given the page "Picker, round 2" on picker-r2, opened at 09:00 by its coordinator, with its question p1 waiting, that its agent dropped at 09:10,',
        () {
          var clock = DateTime.utc(2026, 11, 12, 9);
          late DecisionWorld world;
          late String repository;
          late Teammate coordinator;
          late int pageId;
          late int p1;

          /// Opens the page on picker-r2 again, as [caller]'s.
          Future<String> openAgain(Teammate caller) => world.pages.open(
            caller.token,
            file: '$repository/design/picker-r2.html',
            topic: 'picker-r2',
          );

          setUp(() async {
            clock = DateTime.utc(2026, 11, 12, 9);
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => clock,
            );
            repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'picker-r2',
              title: 'Picker, round 2',
            );
            p1 = await openQuestion(
              world,
              coordinator,
              topic: 'picker-r2',
              at: '#d-map',
            );
            clock = DateTime.utc(2026, 11, 12, 9, 10);
            await world.pages.drop(coordinator.token, topic: 'picker-r2');
          });

          group(
            'when its agent opens it again at 09:20, as the desktop watches the pages and the app its chat,',
            () {
              late String line;
              late List<PageEvent> desktopPages;
              late List<ChatEvent> chat;
              late Decision question;

              /// The items [chat] brought, in order.
              List<ChatItem> chatItems() => [
                for (final event in chat) ...?event.items,
              ];

              setUp(() async {
                desktopPages = await watchingPages(world);
                chat = <ChatEvent>[];
                final watch = world.streams
                    .watch(coordinator.chatId)
                    .listen(chat.add);
                addTearDown(watch.cancel);
                await until(
                  () => chat.any((event) => event.kind == ChatEventKind.resync),
                );
                clock = DateTime.utc(2026, 11, 12, 9, 20);
                line = await openAgain(coordinator);
                await until(
                  () =>
                      pagesToldOf(desktopPages, pageId).isNotEmpty &&
                      chatItems().isNotEmpty,
                );
                question = await watchedRow(world, p1);
              });

              test(
                'then it prints "picker-r2 · page · v1 · back", and that it links no kit (S208).',
                () {
                  expect(
                    line,
                    'picker-r2 · page · v1 · back · links no kit: '
                    '`ruddr page new` starts one with it',
                  );
                },
              );

              test(
                'then the desktop is told the page back on its chat, dropped no longer.',
                () {
                  final told = pagesToldOf(desktopPages, pageId).last;

                  expect(
                    [told.chatId, told.droppedAt],
                    [coordinator.chatId, null],
                  );
                },
              );

              test(
                'then the app is told the line saying it is back in its chat at 09:20.',
                () {
                  expect(
                    [for (final item in chatItems()) lineOf(item)],
                    [
                      [
                        'page:$pageId:back',
                        PageEntryKind.back,
                        DateTime.utc(2026, 11, 12, 9, 20),
                        null,
                      ],
                    ],
                  );
                },
              );

              test('then p1 stays withdrawn at 09:10.', () {
                expect(
                  [question.state, question.withdrawnAt],
                  [DecisionState.withdrawn, DateTime.utc(2026, 11, 12, 9, 10)],
                );
              });
            },
          );

          test(
            'when its agent opens it again, and you note "Keep this one." on its title, '
            'then your note is taken.',
            () async {
              await openAgain(coordinator);

              final refusal = await refusalOf(
                world.pages.note(
                  pageId,
                  version: 1,
                  path: 'h1',
                  element: 'Picker, round 2',
                  text: 'Keep this one.',
                ),
              );

              expect(refusal, isNull);
            },
          );

          group(
            'when another coordinator of its project opens it at 09:20, as the app watches that chat,',
            () {
              late Teammate other;
              late String line;
              late List<ChatEvent> chat;
              late Page page;

              /// The items [chat] brought, in order.
              List<ChatItem> chatItems() => [
                for (final event in chat) ...?event.items,
              ];

              setUp(() async {
                other = await world.coordinatorBeside(coordinator);
                chat = <ChatEvent>[];
                final watch = world.streams
                    .watch(other.chatId)
                    .listen(chat.add);
                addTearDown(watch.cancel);
                await until(
                  () => chat.any((event) => event.kind == ChatEventKind.resync),
                );
                clock = DateTime.utc(2026, 11, 12, 9, 20);
                line = await openAgain(other);
                await until(() => chatItems().length >= 3);
                page = await watchedPage(world, pageId);
              });

              test(
                'then it prints "picker-r2 · page · v1 · back · moved here", and that it links no kit (S208).',
                () {
                  expect(
                    line,
                    'picker-r2 · page · v1 · back · moved here · links no kit: '
                    '`ruddr page new` starts one with it',
                  );
                },
              );

              test(
                'then that chat is told the page\'s card, the line saying it moved there, and the line saying it is back, at 09:20.',
                () {
                  expect(
                    [for (final item in chatItems()) lineOf(item)],
                    [
                      [
                        'page:$pageId',
                        null,
                        DateTime.utc(2026, 11, 12, 9, 20),
                        null,
                      ],
                      [
                        'page:$pageId:move',
                        PageEntryKind.move,
                        DateTime.utc(2026, 11, 12, 9, 20),
                        null,
                      ],
                      [
                        'page:$pageId:back',
                        PageEntryKind.back,
                        DateTime.utc(2026, 11, 12, 9, 20),
                        null,
                      ],
                    ],
                  );
                },
              );

              test('then the page is that chat\'s, dropped no longer.', () {
                expect([page.chatId, page.droppedAt], [other.chatId, null]);
              });
            },
          );

          test(
            'when its agent opens it again at 09:20, and the server starts again, '
            'then the app reads the page back, dropped no longer.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 20);
              await openAgain(coordinator);
              clock = DateTime.utc(2026, 11, 12, 9, 30);
              await world.restart();

              final page = await watchedPage(world, pageId);

              expect(page.droppedAt, isNull);
            },
          );

          group(
            'when its agent opens it again at 09:20, drops it again at 09:30, and the server starts again,',
            () {
              late Page page;
              late List<ChatItem> chat;

              setUp(() async {
                clock = DateTime.utc(2026, 11, 12, 9, 20);
                await openAgain(coordinator);
                clock = DateTime.utc(2026, 11, 12, 9, 30);
                await world.pages.drop(coordinator.token, topic: 'picker-r2');
                clock = DateTime.utc(2026, 11, 12, 9, 40);
                await world.restart();
                page = await watchedPage(world, pageId);
                chat = (await world.streams.page(coordinator.chatId)).items;
              });

              test('then the app reads the page dropped at 09:30.', () {
                expect(page.droppedAt, DateTime.utc(2026, 11, 12, 9, 30));
              });

              test(
                'then its chat holds the drop\'s line at 09:10, the back\'s at 09:20 and the second drop\'s at 09:30, each its own.',
                () {
                  expect(
                    [
                      for (final item in chat)
                        if (item.pageEntry?.kind == PageEntryKind.drop ||
                            item.pageEntry?.kind == PageEntryKind.back)
                          lineOf(item),
                    ],
                    [
                      [
                        'page:$pageId:drop',
                        PageEntryKind.drop,
                        DateTime.utc(2026, 11, 12, 9, 10),
                        ['p1'],
                      ],
                      [
                        'page:$pageId:back',
                        PageEntryKind.back,
                        DateTime.utc(2026, 11, 12, 9, 20),
                        null,
                      ],
                      [
                        'page:$pageId:drop2',
                        PageEntryKind.drop,
                        DateTime.utc(2026, 11, 12, 9, 30),
                        <String>[],
                      ],
                    ],
                  );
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
