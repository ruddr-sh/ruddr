import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// A page's notes reach its agent together, once you send them, or each at
/// once (S81; the owner, team-protocol/p4, D): together, your notes and
/// writes on the page and your notes on its questions wait, and Send notes
/// gives them in one watch line, a line each, in the order you wrote them;
/// an answer goes at once. A waiting one can be deleted.
void main() {
  withServerpod(
    'A page\'s notes, together or at once',
    (sessionBuilder, _) {
      /// Opens design/index.html, in [caller]'s [repository], as its page on
      /// "design", and returns its row's id.
      Future<int> openPage(
        DecisionWorld world,
        String repository,
        Teammate caller,
      ) async {
        await writeIn(
          repository,
          'design/index.html',
          '<section id="d" data-states="card"><p>Drawn</p></section>',
        );
        await world.pages.open(
          caller.token,
          file: '$repository/design/index.html',
          topic: 'design',
        );
        return (await world.pageRowsOf(caller)).single.id!;
      }

      /// Opens design/p1 [question] for [caller], pinned to its page's
      /// state [pageAt] when given, and returns its row's id.
      Future<int> openQuestion(
        DecisionWorld world,
        Teammate caller, {
        required String question,
        String? pageAt,
      }) async {
        await world.decisions.open(
          caller.token,
          topic: 'design',
          kind: DecisionKind.one,
          waits: true,
          markdown: '# $question\n## A. An overlay\n## B. The App tab',
          pageAt: pageAt,
        );
        return (await world.rowsOf(caller)).single.id!;
      }

      group(
        'Given the page on "design" open by its coordinator, its notes set together,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.together);
          });

          test(
            'when a line is kept after its notes, '
            'then it\'s refused, as its notes go with no ask (A675).',
            () async {
              await expectLater(
                world.pages.setNotesLine(pageId, 'Fix what each note says.'),
                throwsA(
                  isA<AgentException>().having(
                    (e) => (e.kind, e.message),
                    'its refusal',
                    (
                      AgentErrorKind.invalid,
                      'design is a file\'s page: its notes go with no ask',
                    ),
                  ),
                ),
              );
            },
          );

          group(
            'when you note "Fewer?" on #rules, "Bigger?" on #cards and "And the App tab?" in n1, '
            'and you note A "Docked." on layout/p1, a decision off the page,',
            () {
              late String watched;
              late Page row;

              setUp(() async {
                await world.pages.note(
                  pageId,
                  version: 1,
                  path: '#rules',
                  element: 'Rules',
                  text: 'Fewer?',
                );
                await world.pages.note(
                  pageId,
                  version: 1,
                  path: '#cards',
                  element: 'Cards',
                  text: 'Bigger?',
                );
                await world.pages.write(pageId, 'n1', 'And the App tab?');
                await world.noteOffPage(
                  coordinator,
                  topic: 'layout',
                  text: 'Docked.',
                );
                watched = await world.nextWatch(coordinator);
                row = (await world.pageRowsOf(coordinator)).single;
              });

              test(
                'then what is typed into its agent is that note alone: the page\'s wait.',
                () {
                  expect(watched, 'layout/p1 note n1 on A · “Docked.”');
                },
              );

              test(
                'then its row keeps them waiting: its notes together, none sent and none given.',
                () {
                  expect(
                    (row.notes, row.sentUpTo, row.watchedUpTo),
                    (
                      PageNotes.together,
                      0,
                      0,
                    ),
                  );
                },
              );
            },
          );

          group(
            'when you note "Fewer?" on #rules, "Bigger?" on #cards and "And the App tab?" in n1, send its notes,',
            () {
              late List<String> watched;
              late Page row;
              late List<Page> told;

              setUp(() async {
                told = <Page>[];
                final rows = world.pages.watch().listen(
                  (event) => told.addAll([...?event.pages, ?event.page]),
                );
                addTearDown(rows.cancel);
                await world.pages.note(
                  pageId,
                  version: 1,
                  path: '#rules',
                  element: 'Rules',
                  text: 'Fewer?',
                );
                await world.pages.note(
                  pageId,
                  version: 1,
                  path: '#cards',
                  element: 'Cards',
                  text: 'Bigger?',
                );
                await world.pages.write(pageId, 'n1', 'And the App tab?');
                await world.pages.sendNotes(pageId);
                watched = (await world.nextWatch(coordinator)).split('\n');
                row = (await world.pageRowsOf(coordinator)).single;
                await until(() => told.any((page) => page.watchedUpTo == 3));
              });

              test(
                'then its agent is typed, in one message, the three, a line each, in the order you wrote them.',
                () {
                  expect(watched, [
                    'design page note n1 on #rules “Rules” · “Fewer?”',
                    'design page note n2 on #cards “Cards” · “Bigger?”',
                    'design page note n3 in n1 · “And the App tab?”',
                  ]);
                },
              );

              test('then its row keeps the three sent and given.', () {
                expect((row.sentUpTo, row.watchedUpTo), (3, 3));
              });

              test(
                'then the pages\' stream tells every device its row with the three sent, before its agent had them.',
                () {
                  expect(
                    [
                      for (final page in told)
                        if (page.id == pageId)
                          (page.sentUpTo, page.watchedUpTo),
                    ],
                    containsAllInOrder([(3, 0), (3, 3)]),
                  );
                },
              );
            },
          );

          group(
            'when you note "Fewer?" on #rules, set its notes at once,',
            () {
              late String watched;
              late Page row;

              setUp(() async {
                await world.pages.note(
                  pageId,
                  version: 1,
                  path: '#rules',
                  element: 'Rules',
                  text: 'Fewer?',
                );
                await world.pages.setNotes(pageId, PageNotes.atOnce);
                watched = await world.nextWatch(coordinator);
                row = (await world.pageRowsOf(coordinator)).single;
              });

              test('then its agent is typed the note that waited.', () {
                expect(
                  watched,
                  'design page note n1 on #rules “Rules” · “Fewer?”',
                );
              });

              test('then its row keeps its notes at once, n1 sent.', () {
                expect((row.notes, row.sentUpTo), (PageNotes.atOnce, 1));
              });
            },
          );

          test(
            'when you set its notes at once, note "Fewer?" on #rules, '
            'then its agent is typed the note.',
            () async {
              await world.pages.setNotes(pageId, PageNotes.atOnce);
              await world.pages.note(
                pageId,
                version: 1,
                path: '#rules',
                element: 'Rules',
                text: 'Fewer?',
              );

              expect(
                await world.nextWatch(coordinator),
                'design page note n1 on #rules “Rules” · “Fewer?”',
              );
            },
          );

          test(
            'when you send its notes with none waiting, '
            'then its row is as it was.',
            () async {
              final before = (await world.pageRowsOf(coordinator)).single;
              await world.pages.sendNotes(pageId);

              expect(
                (await world.pageRowsOf(coordinator)).single.toJson(),
                before.toJson(),
              );
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes at once, with "Fewer?" on #rules its agent wasn\'t given yet,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.atOnce);
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Fewer?',
            );
          });

          test(
            'when you set its notes together, '
            'then its agent is typed the note: what you wrote before waits for nothing.',
            () async {
              await world.pages.setNotes(pageId, PageNotes.together);

              expect(
                await world.nextWatch(coordinator),
                'design page note n1 on #rules “Rules” · “Fewer?”',
              );
            },
          );
        },
      );

      group('Given the page on "design" just opened by its coordinator,', () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int pageId;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          pageId = await openPage(world, repository, coordinator);
        });

        test(
          'when its row is read, '
          'then its notes go together, as a new page\'s do.',
          () async {
            expect(
              (await world.pageRowsOf(coordinator)).single.notes,
              PageNotes.together,
            );
          },
        );

        test(
          'when you set its notes at once, '
          'then the pages\' stream tells every device its row with its notes at once.',
          () async {
            final told = world.pages.watch().firstWhere(
              (event) => event.page?.notes == PageNotes.atOnce,
            );
            await world.pages.setNotes(pageId, PageNotes.atOnce);

            expect((await told).page?.id, pageId);
          },
        );
      });

      group(
        'Given the page on "design" open by its coordinator, its notes set together and typed in,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.together);
          });

          group(
            'when you note "Fewer?" on #rules, "Bigger?" on #cards and "And the App tab?" in n1, and send its notes,',
            () {
              late List<String> typed;

              setUpAll(() async {
                await world.pages.note(
                  pageId,
                  version: 1,
                  path: '#rules',
                  element: 'Rules',
                  text: 'Fewer?',
                );
                await world.pages.note(
                  pageId,
                  version: 1,
                  path: '#cards',
                  element: 'Cards',
                  text: 'Bigger?',
                );
                await world.pages.write(pageId, 'n1', 'And the App tab?');
                final given = world.pages.watch().firstWhere(
                  (event) => [
                    ...?event.pages,
                    ?event.page,
                  ].any((page) => page.id == pageId && page.watchedUpTo == 3),
                );
                await world.pages.sendNotes(pageId);
                await given;
                typed = world.typedInto(coordinator.agent.id);
              });

              test(
                'then its agent is typed one ruddr-watch block with the three, a line each, in the order you wrote them.',
                () {
                  expect(typed, [
                    '<ruddr-watch>\n'
                        'design page note n1 on #rules “Rules” · “Fewer?”\n'
                        'design page note n2 on #cards “Cards” · “Bigger?”\n'
                        'design page note n3 in n1 · “And the App tab?”\n'
                        '</ruddr-watch>',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with design/p1 "Where does Try it open?" on its #d-card waiting for your answer,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late int questionId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.together);
            questionId = await openQuestion(
              world,
              coordinator,
              question: 'Where does Try it open?',
              pageAt: '#d-card',
            );
          });

          test(
            'when you note "Overlay?" on p1\'s question, and you note A "Docked." on layout/p1, a decision off the page, '
            'then what is typed into its agent is that note alone.',
            () async {
              await world.decisions.note(
                questionId,
                version: 1,
                pin: 'q',
                text: 'Overlay?',
              );

              await world.noteOffPage(
                coordinator,
                topic: 'layout',
                text: 'Docked.',
              );

              expect(
                await world.nextWatch(coordinator),
                'layout/p1 note n1 on A · “Docked.”',
              );
            },
          );

          test(
            'when you note "Overlay?" on p1\'s question and "Fewer?" on the page\'s #rules after it, send its notes, '
            'then its agent is typed, in one message, both, in the order you wrote them, p1\'s naming its question.',
            () async {
              await world.decisions.note(
                questionId,
                version: 1,
                pin: 'q',
                text: 'Overlay?',
              );
              await world.pages.note(
                pageId,
                version: 1,
                path: '#rules',
                element: 'Rules',
                text: 'Fewer?',
              );
              await world.pages.sendNotes(pageId);

              expect(
                (await world.nextWatch(coordinator)).split('\n'),
                [
                  'design/p1 note n1 on the question · “Overlay?”',
                  'design page note n1 on #rules “Rules” · “Fewer?”',
                ],
              );
            },
          );

          group(
            'when you note "Fewer?" on the page\'s #rules and "Overlay?" on p1\'s question, answer p1 with A, and send its notes once they\'re typed into its agent,',
            () {
              late List<String> first;
              late String second;

              setUp(() async {
                await world.pages.note(
                  pageId,
                  version: 1,
                  path: '#rules',
                  element: 'Rules',
                  text: 'Fewer?',
                );
                await world.decisions.note(
                  questionId,
                  version: 1,
                  pin: 'q',
                  text: 'Overlay?',
                );
                await world.decisions.answer(
                  questionId,
                  version: 1,
                  options: ['A'],
                );
                first = (await world.nextWatch(coordinator)).split('\n');
                await world.pages.sendNotes(pageId);
                second = await world.nextWatch(coordinator);
              });

              test(
                'then its agent is typed first p1\'s note and its answer, at once, the page\'s note still waiting.',
                () {
                  expect(first, [
                    'design/p1 note n1 on the question · “Overlay?”',
                    'design/p1 answer n2: A · ruddr decision settle design/p1 A',
                  ]);
                },
              );

              test('then its agent is typed next the page\'s note.', () {
                expect(
                  second,
                  'design page note n1 on #rules “Rules” · “Fewer?”',
                );
              });
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, and design/p1 "Where does Try it open?" opened on its topic with no place on the page,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int questionId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            final pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.together);
            questionId = await openQuestion(
              world,
              coordinator,
              question: 'Where does Try it open?',
            );
          });

          test(
            'when you note "Overlay?" on p1\'s question, '
            'then its agent is typed it: only the page\'s own questions wait with its notes.',
            () async {
              await world.decisions.note(
                questionId,
                version: 1,
                pin: 'q',
                text: 'Overlay?',
              );

              expect(
                await world.nextWatch(coordinator),
                'design/p1 note n1 on the question · “Overlay?”',
              );
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with "Fewer?" on its #rules and "Overlay?" on its question design/p1 waiting,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.together);
            final questionId = await openQuestion(
              world,
              coordinator,
              question: 'Where does Try it open?',
              pageAt: '#d-card',
            );
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Fewer?',
            );
            await world.decisions.note(
              questionId,
              version: 1,
              pin: 'q',
              text: 'Overlay?',
            );
          });

          test(
            'when the server starts again, and you note A "Docked." on layout/p1, a decision off the page, '
            'then what is typed into its agent is that note alone.',
            () async {
              await world.restart();

              await world.noteOffPage(
                coordinator,
                topic: 'layout',
                text: 'Docked.',
              );

              expect(
                await world.nextWatch(coordinator),
                'layout/p1 note n1 on A · “Docked.”',
              );
            },
          );

          test(
            'when the server starts again, you send its notes, '
            'then its agent is typed both, in the order you wrote them.',
            () async {
              await world.restart();
              await world.pages.sendNotes(pageId);

              expect(
                (await world.nextWatch(coordinator)).split('\n'),
                [
                  'design page note n1 on #rules “Rules” · “Fewer?”',
                  'design/p1 note n1 on the question · “Overlay?”',
                ],
              );
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with "Fewer?" on #rules, "Bigger?" on #cards and "And the App tab?" in n1 waiting,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.together);
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Fewer?',
            );
            await world.pages.note(
              pageId,
              version: 1,
              path: '#cards',
              element: 'Cards',
              text: 'Bigger?',
            );
            await world.pages.write(pageId, 'n1', 'And the App tab?');
          });

          test(
            'when you delete n2, send its notes, '
            'then its agent is typed n1 and n3.',
            () async {
              await world.pages.delete(pageId, 'n2');
              await world.pages.sendNotes(pageId);

              expect(
                (await world.nextWatch(coordinator)).split('\n'),
                [
                  'design page note n1 on #rules “Rules” · “Fewer?”',
                  'design page note n3 in n1 · “And the App tab?”',
                ],
              );
            },
          );

          test(
            'when you delete n1, send its notes, '
            'then its agent is typed n2 alone: n1\'s write goes with it.',
            () async {
              await world.pages.delete(pageId, 'n1');
              await world.pages.sendNotes(pageId);

              expect(
                await world.nextWatch(coordinator),
                'design page note n2 on #cards “Cards” · “Bigger?”',
              );
            },
          );

          group(
            'when the app watches the page, and you delete n1 and send its notes,',
            () {
              late List<PageViewEvent> viewed;
              late List<String> paged;

              setUp(() async {
                viewed = await world.pageViewing(pageId);
                await world.pages.delete(pageId, 'n1');
                await world.pages.sendNotes(pageId);
                await until(
                  () => viewed.any(
                    (event) => event.entry?.kind == PageEntryKind.send,
                  ),
                );
                paged = [
                  for (final item in (await world.streams.page(
                    coordinator.chatId,
                  )).items)
                    item.id,
                ];
              });

              test(
                'then the page\'s stream takes the delete of n1, in its own thread, and the send of what waited after it.',
                () {
                  expect(
                    [
                      for (final event in viewed)
                        if (event.entry case final entry?)
                          (entry.kind, entry.note, entry.deletes, entry.upTo),
                    ],
                    [
                      (PageEntryKind.delete, 'n1', 'n1', null),
                      (PageEntryKind.send, null, null, 2),
                    ],
                  );
                },
              );

              test(
                'then the chat\'s page holds n2\'s line alone of the three.',
                () {
                  expect(
                    paged.where((id) => id.startsWith('page:$pageId:')),
                    ['page:$pageId:n2'],
                  );
                },
              );
            },
          );

          test(
            'when you send its notes and delete n1 after, '
            'then the delete is refused: n1 went to its agent.',
            () async {
              await world.pages.sendNotes(pageId);

              await expectLater(
                world.pages.delete(pageId, 'n1'),
                throwsA(
                  isA<AgentException>()
                      .having(
                        (error) => error.kind,
                        'kind',
                        AgentErrorKind.invalid,
                      )
                      .having(
                        (error) => error.says,
                        'says',
                        "It was already sent, so it can't be deleted.",
                      ),
                ),
              );
            },
          );

          test(
            'when you delete n9, '
            'then the delete is refused: the page has no such note.',
            () async {
              await expectLater(
                world.pages.delete(pageId, 'n9'),
                throwsA(
                  isA<AgentException>().having(
                    (error) => error.kind,
                    'kind',
                    AgentErrorKind.notFound,
                  ),
                ),
              );
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with design/p1 "Where does Try it open?" on its #d-card and "Overlay?" on p1\'s question waiting,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late int questionId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.together);
            questionId = await openQuestion(
              world,
              coordinator,
              question: 'Where does Try it open?',
              pageAt: '#d-card',
            );
            await world.decisions.note(
              questionId,
              version: 1,
              pin: 'q',
              text: 'Overlay?',
            );
          });

          test(
            'when you delete n1 on p1, send its notes, and you note A "Docked." on layout/p1, a decision off the page, '
            'then what is typed into its agent is that note alone.',
            () async {
              await world.decisions.delete(questionId, 'n1');
              await world.pages.sendNotes(pageId);

              await world.noteOffPage(
                coordinator,
                topic: 'layout',
                text: 'Docked.',
              );

              expect(
                await world.nextWatch(coordinator),
                'layout/p1 note n1 on A · “Docked.”',
              );
            },
          );

          test(
            'when you delete n1 on p1, '
            'then p1 waits on you again.',
            () async {
              await world.decisions.delete(questionId, 'n1');
              final listed = (await world.decisions.watch().first).decisions!;

              expect(
                listed.singleWhere((row) => row.id == questionId).waitsOn,
                DecisionWaitsOn.you,
              );
            },
          );

          test(
            'when you send its notes and delete n1 on p1 after, '
            'then the delete is refused: n1 went to its agent.',
            () async {
              await world.pages.sendNotes(pageId);

              await expectLater(
                world.decisions.delete(questionId, 'n1'),
                throwsA(
                  isA<AgentException>()
                      .having(
                        (error) => error.kind,
                        'kind',
                        AgentErrorKind.invalid,
                      )
                      .having(
                        (error) => error.says,
                        'says',
                        "It was already sent, so it can't be deleted.",
                      ),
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
