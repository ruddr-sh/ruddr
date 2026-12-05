import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// A page's answers wait with its notes (S136; decisions.md, A page's
/// notes go together or at once): on a page whose notes go together, your
/// answer to one of its questions, given with them as the app gives it,
/// waits as a note does, until Send notes gives it in the one watch line
/// with them, or the switch to at once does. Meanwhile its question is
/// answered and waits on no one; another answer replaces it, and a delete
/// takes it back. On a page whose notes go at once, it goes at once.
void main() {
  withServerpod(
    'A page\'s answers, with its notes',
    (sessionBuilder, _) {
      /// Opens [topic]/index.html, in [caller]'s [repository], as its page on
      /// [topic], and returns its row's id.
      Future<int> openPage(
        DecisionWorld world,
        String repository,
        Teammate caller, {
        required String topic,
      }) async {
        await writeIn(
          repository,
          '$topic/index.html',
          '<section id="d" data-states="card"><p>Drawn</p></section>',
        );
        await world.pages.open(
          caller.token,
          file: '$repository/$topic/index.html',
          topic: topic,
        );
        return (await world.pageRowsOf(caller)).single.id!;
      }

      /// The decision [id]'s row as every device has it now.
      Future<Decision> listedRow(DecisionWorld world, int id) async =>
          (await world.decisions.watch().first).decisions!.singleWhere(
            (row) => row.id == id,
          );

      /// The ids of the lines of [caller]'s chat from decision [id].
      Future<List<String>> linesOf(
        DecisionWorld world,
        Teammate caller,
        int id,
      ) async => [
        for (final item in (await world.streams.page(caller.chatId)).items)
          if (item.id.startsWith('decision:$id:')) item.id,
      ];

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with design/p1 "Where does Try it open?" on its #d-card,',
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
            pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'design',
            );
            await world.pages.setNotes(pageId, PageNotes.together);
            await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  '# Where does Try it open?\n## A. An overlay\n## B. The App tab',
              pageAt: '#d-card',
            );
            questionId = (await world.rowsOf(coordinator)).single.id!;
          });

          group(
            'when you note "Fewer?" on the page\'s #rules and "Overlay?" on p1\'s question, answer p1 with A and "Go" with the page\'s notes, '
            'and you note A "Docked." on layout/p1, a decision off the page,',
            () {
              late String watched;
              late Decision listed;
              late Decision row;
              late List<String> lines;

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
                  note: 'Go',
                  withNotes: true,
                );
                listed = await listedRow(world, questionId);
                row = (await world.rowsOf(coordinator)).single;
                lines = await linesOf(world, coordinator, questionId);
                await world.noteOffPage(
                  coordinator,
                  topic: 'layout',
                  text: 'Docked.',
                );
                watched = await world.nextWatch(coordinator);
              });

              test(
                'then what is typed into its agent is that note alone: p1\'s note and answer wait with the page\'s.',
                () {
                  expect(watched, 'layout/p1 note n1 on A · “Docked.”');
                },
              );

              test(
                'then p1 reads as answered with A, waiting on no one.',
                () {
                  expect(
                    [
                      listed.waitsOn,
                      [
                        for (final option in listed.answered ?? const [])
                          option.id,
                      ],
                    ],
                    [
                      null,
                      ['A'],
                    ],
                  );
                },
              );

              test(
                'then p1\'s row keeps its note and its answer among what waits: none sent and none given.',
                () {
                  expect((row.sentUpTo, row.watchedUpTo), (0, 0));
                },
              );

              test('then the chat holds no line of p1\'s note or answer.', () {
                expect(lines, isEmpty);
              });
            },
          );

          group(
            'when you note "Fewer?" on the page\'s #rules and "Overlay?" on p1\'s question, answer p1 with A and "Go" with the page\'s notes, send its notes,',
            () {
              late List<String> watched;
              late Decision listed;
              late List<String> lines;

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
                  note: 'Go',
                  withNotes: true,
                );
                await world.pages.sendNotes(pageId);
                watched = (await world.nextWatch(coordinator)).split('\n');
                listed = await listedRow(world, questionId);
                lines = await linesOf(world, coordinator, questionId);
              });

              test(
                'then its agent is typed, in one message, the three, a line each, in the order you wrote them, the answer as p1\'s.',
                () {
                  expect(watched, [
                    'design page note n1 on #rules “Rules” · “Fewer?”',
                    'design/p1 note n1 on the question · “Overlay?”',
                    'design/p1 answer n2: A · “Go” · ruddr decision settle design/p1 A',
                  ]);
                },
              );

              test('then p1 waits on its agent with your answer A.', () {
                expect(
                  [
                    listed.waitsOn,
                    [
                      for (final option in listed.answered ?? const [])
                        option.id,
                    ],
                  ],
                  [
                    DecisionWaitsOn.agent,
                    ['A'],
                  ],
                );
              });

              test(
                'then the chat holds the lines of p1\'s note and answer.',
                () {
                  expect(lines, [
                    'decision:$questionId:n1',
                    'decision:$questionId:n2',
                  ]);
                },
              );
            },
          );

          test(
            'when you answer p1 with A with the page\'s notes, then with B and "Better" with them, send its notes, '
            'then its agent is typed the answer B alone.',
            () async {
              await world.decisions.answer(
                questionId,
                version: 1,
                options: ['A'],
                withNotes: true,
              );
              await world.decisions.answer(
                questionId,
                version: 1,
                options: ['B'],
                note: 'Better',
                withNotes: true,
              );
              await world.pages.sendNotes(pageId);

              expect(
                await world.nextWatch(coordinator),
                'design/p1 answer n2: B · “Better” · ruddr decision settle design/p1 B',
              );
            },
          );

          test(
            'when you answer p1 with A with the page\'s notes, then with B at once, as an app before them answers, '
            'then its agent is typed the answer B alone.',
            () async {
              await world.decisions.answer(
                questionId,
                version: 1,
                options: ['A'],
                withNotes: true,
              );
              await world.decisions.answer(
                questionId,
                version: 1,
                options: ['B'],
              );

              expect(
                await world.nextWatch(coordinator),
                'design/p1 answer n2: B · ruddr decision settle design/p1 B',
              );
            },
          );

          test(
            'when you answer p1 with A with the page\'s notes and delete that answer, n1, '
            'then p1 waits on you again, unanswered.',
            () async {
              await world.decisions.answer(
                questionId,
                version: 1,
                options: ['A'],
                withNotes: true,
              );
              await world.decisions.delete(questionId, 'n1');
              final listed = await listedRow(world, questionId);

              expect(
                (listed.waitsOn, listed.answered),
                (DecisionWaitsOn.you, null),
              );
            },
          );

          test(
            'when you answer p1 with A with the page\'s notes, delete that answer, n1, send its notes, and you note A "Docked." on layout/p1, a decision off the page, '
            'then what is typed into its agent is that note alone.',
            () async {
              await world.decisions.answer(
                questionId,
                version: 1,
                options: ['A'],
                withNotes: true,
              );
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
            'when you answer p1 with A with the page\'s notes, set its notes at once, '
            'then its agent is typed the answer.',
            () async {
              await world.decisions.answer(
                questionId,
                version: 1,
                options: ['A'],
                withNotes: true,
              );
              await world.pages.setNotes(pageId, PageNotes.atOnce);

              expect(
                await world.nextWatch(coordinator),
                'design/p1 answer n1: A · ruddr decision settle design/p1 A',
              );
            },
          );

          test(
            'when you answer p1 with A with the page\'s notes, send its notes, and delete that answer, n1, after, '
            'then the delete is refused: the answer went to its agent.',
            () async {
              await world.decisions.answer(
                questionId,
                version: 1,
                options: ['A'],
                withNotes: true,
              );
              await world.pages.sendNotes(pageId);

              await expectLater(
                world.decisions.delete(questionId, 'n1'),
                throwsA(
                  isA<AgentException>().having(
                    (error) => error.kind,
                    'kind',
                    AgentErrorKind.invalid,
                  ),
                ),
              );
            },
          );

          test(
            'when you answer p1 with A with the page\'s notes, send its notes, and answer it with B with them after, '
            'then the answer is refused: p1 is answered.',
            () async {
              await world.decisions.answer(
                questionId,
                version: 1,
                options: ['A'],
                withNotes: true,
              );
              await world.pages.sendNotes(pageId);

              await expectLater(
                world.decisions.answer(
                  questionId,
                  version: 1,
                  options: ['B'],
                  withNotes: true,
                ),
                throwsA(
                  isA<AgentException>().having(
                    (error) => error.kind,
                    'kind',
                    AgentErrorKind.invalid,
                  ),
                ),
              );
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with the check design/c1 "Is the card drawn?" on its #d-card,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late int checkId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'design',
            );
            await world.pages.setNotes(pageId, PageNotes.together);
            await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.check,
              waits: true,
              markdown: '# Is the card drawn?',
              pageAt: '#d-card',
            );
            checkId = (await world.rowsOf(coordinator)).single.id!;
          });

          group(
            'when you answer c1 Done with the page\'s notes, and send its notes,',
            () {
              late String second;

              setUpAll(() async {
                await world.decisions.answer(
                  checkId,
                  version: 1,
                  options: [],
                  withNotes: true,
                );
                await world.pages.sendNotes(pageId);
                second = await world.nextWatch(coordinator);
              });

              test(
                'then the first line typed into its agent is c1\'s Done, as you sent its notes.',
                () {
                  expect(
                    second,
                    'design/c1 answer n1: Done · ruddr decision settle design/c1',
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes at once, with design/p1 "Where does Try it open?" on its #d-card,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int questionId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            final pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'design',
            );
            await world.pages.setNotes(pageId, PageNotes.atOnce);
            await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  '# Where does Try it open?\n## A. An overlay\n## B. The App tab',
              pageAt: '#d-card',
            );
            questionId = (await world.rowsOf(coordinator)).single.id!;
          });

          test(
            'when you answer p1 with A with the page\'s notes, '
            'then its agent is typed the answer at once.',
            () async {
              await world.decisions.answer(
                questionId,
                version: 1,
                options: ['A'],
                withNotes: true,
              );

              expect(
                await world.nextWatch(coordinator),
                'design/p1 answer n1: A · ruddr decision settle design/p1 A',
              );
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with design/p1 "Where does Try it open?" on its #d-card, '
        'your note "Overlay?" on p1 sent and given, and your answer A waiting with the page\'s notes when its agent replied to "Overlay?",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late int questionId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'design',
            );
            await world.pages.setNotes(pageId, PageNotes.together);
            await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  '# Where does Try it open?\n## A. An overlay\n## B. The App tab',
              pageAt: '#d-card',
            );
            questionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.note(
              questionId,
              version: 1,
              pin: 'q',
              text: 'Overlay?',
            );
            await world.pages.sendNotes(pageId);
            await world.nextWatch(coordinator);
            await world.decisions.answer(
              questionId,
              version: 1,
              options: ['A'],
              withNotes: true,
            );
            await world.decisions.reply(
              coordinator.token,
              'design/p1',
              'n1',
              'An overlay, yes.',
            );
          });

          group(
            'when you send its notes, and you answer p1 with B with the page\'s notes once they\'re typed into its agent, before it replies again,',
            () {
              late String watched;
              late Decision listed;
              late AgentException? refusal;

              setUpAll(() async {
                await world.pages.sendNotes(pageId);
                watched = await world.nextWatch(coordinator);
                listed = await listedRow(world, questionId);
                refusal = null;
                try {
                  await world.decisions.answer(
                    questionId,
                    version: 1,
                    options: ['B'],
                    withNotes: true,
                  );
                } on AgentException catch (error) {
                  refusal = error;
                }
              });

              test('then its agent is typed your answer A.', () {
                expect(
                  watched,
                  'design/p1 answer n2: A · ruddr decision settle design/p1 A',
                );
              });

              test('then p1 waits on its agent with your answer A.', () {
                expect(
                  [
                    listed.waitsOn,
                    [
                      for (final option in listed.answered ?? const [])
                        option.id,
                    ],
                  ],
                  [
                    DecisionWaitsOn.agent,
                    ['A'],
                  ],
                );
              });

              test(
                'then the answer B is refused: p1 is answered until its agent replies.',
                () {
                  expect(refusal?.kind, AgentErrorKind.invalid);
                },
              );
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with design/p1 "Where does Try it open?" on its #d-card, '
        'your answer A waiting with the page\'s notes, and a file where the chat\'s images go,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late int questionId;
          late File blocking;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'design',
            );
            await world.pages.setNotes(pageId, PageNotes.together);
            await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  '# Where does Try it open?\n## A. An overlay\n## B. The App tab',
              pageAt: '#d-card',
            );
            questionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.answer(
              questionId,
              version: 1,
              options: ['A'],
              withNotes: true,
            );
            blocking = File('${world.directory}/images/${coordinator.chatId}');
            await blocking.parent.create(recursive: true);
            await blocking.writeAsString('not a folder');
          });

          group(
            'when you answer p1 with B and blue.png with the page\'s notes, the file goes, the server starts again, you send its notes,',
            () {
              late Object? failure;
              late String watched;

              setUpAll(() async {
                failure = null;
                try {
                  await world.decisions.answer(
                    questionId,
                    version: 1,
                    options: ['B'],
                    images: [pngImage('blue.png')],
                    withNotes: true,
                  );
                } on FileSystemException catch (error) {
                  failure = error;
                }
                await blocking.delete();
                await world.restart();
                await world.pages.sendNotes(pageId);
                watched = await world.nextWatch(coordinator);
              });

              test('then the answer B fails: blue.png isn\'t kept.', () {
                expect(failure, isA<FileSystemException>());
              });

              test('then its agent is typed your answer A, as it waited.', () {
                expect(
                  watched,
                  'design/p1 answer n1: A · ruddr decision settle design/p1 A',
                );
              });
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with design/p1 "Where does Try it open?" on its #d-card, '
        'your answer A waiting with the page\'s notes, and a folder where p1\'s thread is written before it\'s moved in place,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late int questionId;
          late Directory blocking;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'design',
            );
            await world.pages.setNotes(pageId, PageNotes.together);
            await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  '# Where does Try it open?\n## A. An overlay\n## B. The App tab',
              pageAt: '#d-card',
            );
            questionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.answer(
              questionId,
              version: 1,
              options: ['A'],
              withNotes: true,
            );
            blocking = Directory(
              '${world.folderOf(coordinator, 'design', 'p1')}/thread.jsonl.part',
            );
            await blocking.create();
          });

          group(
            'when you answer p1 with B with the page\'s notes, the folder goes, the server starts again, you send its notes,',
            () {
              late Object? failure;
              late String watched;

              setUpAll(() async {
                failure = null;
                try {
                  await world.decisions.answer(
                    questionId,
                    version: 1,
                    options: ['B'],
                    withNotes: true,
                  );
                } on FileSystemException catch (error) {
                  failure = error;
                }
                await blocking.delete();
                await world.restart();
                await world.pages.sendNotes(pageId);
                watched = await world.nextWatch(coordinator);
              });

              test('then the answer B fails: its thread isn\'t written.', () {
                expect(failure, isA<FileSystemException>());
              });

              test('then its agent is typed your answer A, as it waited.', () {
                expect(
                  watched,
                  'design/p1 answer n1: A · ruddr decision settle design/p1 A',
                );
              });
            },
          );
        },
      );

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with design/p1 "Where does Try it open?" on its #d-card, '
        'your answer A waiting with the page\'s notes, and p1\'s thread refusing every write once one takes A away,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late int questionId;
          late Directory blocking;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'design',
            );
            await world.pages.setNotes(pageId, PageNotes.together);
            await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown:
                  '# Where does Try it open?\n## A. An overlay\n## B. The App tab',
              pageAt: '#d-card',
            );
            questionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.answer(
              questionId,
              version: 1,
              options: ['A'],
              withNotes: true,
            );
            // The thread's next write goes through this path, then moves
            // in place: a folder there refuses it.
            blocking = Directory(
              '${world.folderOf(coordinator, 'design', 'p1')}/thread.jsonl.part',
            );
            // Told as it's written, before anything after it runs.
            final told = world.decisions.entries.listen((told) {
              if (told.decisionId == questionId && told.entry.deletes == 'n1') {
                blocking.createSync();
              }
            });
            addTearDown(told.cancel);
          });

          group(
            'when you answer p1 with B with the page\'s notes, its thread takes writes again, the server starts again, you send its notes,',
            () {
              late String watched;

              setUpAll(() async {
                await world.decisions.answer(
                  questionId,
                  version: 1,
                  options: ['B'],
                  withNotes: true,
                );
                await blocking.delete();
                await world.restart();
                await world.pages.sendNotes(pageId);
                watched = await world.nextWatch(coordinator);
              });

              test(
                'then its agent is typed your answer B: A was never gone without it.',
                () {
                  expect(
                    watched,
                    'design/p1 answer n2: B · ruddr decision settle design/p1 B',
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
