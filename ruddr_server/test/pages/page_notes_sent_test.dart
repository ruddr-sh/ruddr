import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// A note that waits to be sent with its page's notes is one its agent
/// hasn't had (S81): its question still waits on you, and it makes no line
/// in the chat and starts no turn of yours. Once sent, by Send notes, the
/// switch to at once or the answer that takes it along, its question waits
/// on its agent, as from where its send stands, and its line comes into the
/// chat at that time. Its thread on the page shows it from when you wrote
/// it. A send its rows missed, as a stop between the two leaves it, is
/// taken back from its thread as the server starts; and notes of the same
/// time reach the agent in the order the server took them.
void main() {
  withServerpod(
    'A waiting note, until it is sent',
    (sessionBuilder, _) {
      /// Opens design/index.html, in [caller]'s [repository], as its page on
      /// "design", and returns its row's id.
      Future<int> openPage(
        DecisionWorld world,
        String repository,
        Teammate caller,
      ) async {
        await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
        await world.pages.open(
          caller.token,
          file: '$repository/design/index.html',
          topic: 'design',
        );
        return (await world.pageRowsOf(caller)).single.id!;
      }

      /// Opens design/p1 "Where does Try it open?" for [caller], pinned to
      /// its page's #d-card, and returns its row's id.
      Future<int> openQuestion(DecisionWorld world, Teammate caller) async {
        await world.decisions.open(
          caller.token,
          topic: 'design',
          kind: DecisionKind.one,
          waits: true,
          markdown:
              '# Where does Try it open?\n## A. An overlay\n## B. The App tab',
          pageAt: '#d-card',
        );
        return (await world.rowsOf(caller)).single.id!;
      }

      /// Whom decision [decisionId] waits on, as the app's Decisions stream
      /// shows it now.
      Future<DecisionWaitsOn?> waitsOnOf(
        DecisionWorld world,
        int decisionId,
      ) async => (await world.decisions.watch().first).decisions!
          .singleWhere((row) => row.id == decisionId)
          .waitsOn;

      /// The page's and the decisions' lines on [chatId]'s chat page, by
      /// id, with their times.
      Future<List<(String, DateTime)>> linesOn(
        DecisionWorld world,
        int chatId,
      ) async => [
        for (final item in (await world.streams.page(chatId)).items)
          if (item.kind == ChatItemKind.pageLine ||
              item.kind == ChatItemKind.decisionLine)
            (item.id, item.at),
      ];

      group(
        'Given the page on "design" open by its coordinator, its notes set together, with design/p1 "Where does Try it open?" on its #d-card waiting for your answer, whose watches hold no time,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late int questionId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              hold: Duration.zero,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.together);
            questionId = await openQuestion(world, coordinator);
          });

          group(
            'when you note "Overlay?" on p1\'s question, and send its notes after,',
            () {
              late List<DecisionWaitsOn?> told;
              late DecisionWaitsOn? noted;
              late List<DecisionWaitsOn?> toldOnNote;
              late DecisionWaitsOn? sent;

              setUp(() async {
                told = <DecisionWaitsOn?>[];
                final changes = world.decisions.watch().listen((event) {
                  if (event.decision case final row?
                      when row.id == questionId) {
                    told.add(row.waitsOn);
                  }
                });
                addTearDown(changes.cancel);
                await world.decisions.note(
                  questionId,
                  version: 1,
                  pin: 'q',
                  text: 'Overlay?',
                );
                noted = await waitsOnOf(world, questionId);
                toldOnNote = [...told];
                await world.pages.sendNotes(pageId);
                sent = await waitsOnOf(world, questionId);
                await until(() => told.contains(DecisionWaitsOn.agent));
              });

              test(
                'then p1 waits on you until you send its notes, and on its agent after.',
                () {
                  expect(
                    (noted, sent),
                    (
                      DecisionWaitsOn.you,
                      DecisionWaitsOn.agent,
                    ),
                  );
                },
              );

              test(
                'then the decisions\' stream tells every device p1 waits on its agent only once you send its notes.',
                () {
                  expect(
                    (toldOnNote.contains(DecisionWaitsOn.agent), told.last),
                    (false, DecisionWaitsOn.agent),
                  );
                },
              );
            },
          );

          test(
            'when you note "Overlay?" on p1\'s question, and set its notes at once after, '
            'then p1 waits on you until the switch, and on its agent after.',
            () async {
              await world.decisions.note(
                questionId,
                version: 1,
                pin: 'q',
                text: 'Overlay?',
              );
              final noted = await waitsOnOf(world, questionId);
              await world.pages.setNotes(pageId, PageNotes.atOnce);

              expect(
                (noted, await waitsOnOf(world, questionId)),
                (
                  DecisionWaitsOn.you,
                  DecisionWaitsOn.agent,
                ),
              );
            },
          );

          test(
            'when you note "Overlay?" on p1\'s question and the server starts again, '
            'then p1 still waits on you.',
            () async {
              await world.decisions.note(
                questionId,
                version: 1,
                pin: 'q',
                text: 'Overlay?',
              );
              await world.restart();

              expect(await waitsOnOf(world, questionId), DecisionWaitsOn.you);
            },
          );

          test(
            'when you answer p1 with A and its agent watches, you note "Overlay?" on its question, its agent replies to your answer, and you send its notes, '
            'then p1 waits on its agent: your note counts where you sent it, after the reply.',
            () async {
              await world.decisions.answer(
                questionId,
                version: 1,
                options: ['A'],
              );
              await world.decisions.nextNotes(coordinator.token);
              await world.decisions.note(
                questionId,
                version: 1,
                pin: 'q',
                text: 'Overlay?',
              );
              await world.decisions.reply(
                coordinator.token,
                'design/p1',
                'n1',
                'Overlay it is.',
              );
              await world.pages.sendNotes(pageId);

              expect(
                await waitsOnOf(world, questionId),
                DecisionWaitsOn.agent,
              );
            },
          );

          test(
            'when you answer p1 with A and its agent watches, you note "Overlay?" on its question, its agent replies to your answer, you send its notes, and the server starts again, '
            'then p1 still waits on its agent.',
            () async {
              await world.decisions.answer(
                questionId,
                version: 1,
                options: ['A'],
              );
              await world.decisions.nextNotes(coordinator.token);
              await world.decisions.note(
                questionId,
                version: 1,
                pin: 'q',
                text: 'Overlay?',
              );
              await world.decisions.reply(
                coordinator.token,
                'design/p1',
                'n1',
                'Overlay it is.',
              );
              await world.pages.sendNotes(pageId);
              await world.restart();

              expect(
                await waitsOnOf(world, questionId),
                DecisionWaitsOn.agent,
              );
            },
          );

          test(
            'when you note "Fewer?" on #rules and "Overlay?" on p1\'s question, send its notes, the server stops before the page\'s and p1\'s rows keep the send, and starts again, '
            'then its agent\'s watch gives both, as the chat shows them sent.',
            () async {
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
              final page = (await world.pageRowsOf(coordinator)).single;
              final question = (await world.rowsOf(coordinator)).single;
              await world.pages.sendNotes(pageId);
              // The stop: the sends are in their threads, and the rows
              // stand as they did before them.
              await Page.db.updateRow(
                sessionBuilder.build(),
                page,
                columns: (t) => [t.sentUpTo],
              );
              await Decision.db.updateRow(
                sessionBuilder.build(),
                question,
                columns: (t) => [t.sentUpTo],
              );
              await world.restart();

              expect(
                (await world.decisions.nextNotes(
                  coordinator.token,
                )).split('\n'),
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
        'Given the page on "design" open by its coordinator at 14:00, its notes set together, with design/p1 "Where does Try it open?" on its #d-card waiting for your answer, whose watches hold no time,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;
          late int questionId;
          late DateTime now;

          setUp(() async {
            now = DateTime.utc(2026, 11, 12, 14);
            world = await DecisionWorld.start(
              sessionBuilder,
              hold: Duration.zero,
              now: () => now,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            pageId = await openPage(world, repository, coordinator);
            await world.pages.setNotes(pageId, PageNotes.together);
            questionId = await openQuestion(world, coordinator);
          });

          group(
            'when you note "Fewer?" on #rules at 14:01 and "Overlay?" on p1\'s question at 14:02,',
            () {
              late List<(String, DateTime)> lines;
              late List<PageEntry> thread;

              setUp(() async {
                now = DateTime.utc(2026, 11, 12, 14, 1);
                await world.pages.note(
                  pageId,
                  version: 1,
                  path: '#rules',
                  element: 'Rules',
                  text: 'Fewer?',
                );
                now = DateTime.utc(2026, 11, 12, 14, 2);
                await world.decisions.note(
                  questionId,
                  version: 1,
                  pin: 'q',
                  text: 'Overlay?',
                );
                lines = await linesOn(world, coordinator.chatId);
                thread = (await world.pageViewing(pageId)).first.thread!;
              });

              test('then the chat\'s page holds no line for either.', () {
                expect(lines, isEmpty);
              });

              test(
                'then the page\'s thread holds "Fewer?" at 14:01, as you wrote it.',
                () {
                  expect(
                    [
                      for (final entry in thread)
                        if (entry.kind == PageEntryKind.note)
                          (entry.id, entry.text, entry.at),
                    ],
                    [('n1', 'Fewer?', DateTime.utc(2026, 11, 12, 14, 1))],
                  );
                },
              );
            },
          );

          test(
            'when you note "Fewer?" on #rules at 14:01 and "Overlay?" on p1\'s question at 14:02, and send its notes at 14:05, '
            'then the chat\'s page holds both lines, the page\'s and p1\'s, at 14:05.',
            () async {
              now = DateTime.utc(2026, 11, 12, 14, 1);
              await world.pages.note(
                pageId,
                version: 1,
                path: '#rules',
                element: 'Rules',
                text: 'Fewer?',
              );
              now = DateTime.utc(2026, 11, 12, 14, 2);
              await world.decisions.note(
                questionId,
                version: 1,
                pin: 'q',
                text: 'Overlay?',
              );
              now = DateTime.utc(2026, 11, 12, 14, 5);
              await world.pages.sendNotes(pageId);

              expect(
                (await linesOn(world, coordinator.chatId)).toSet(),
                {
                  ('page:$pageId:n1', DateTime.utc(2026, 11, 12, 14, 5)),
                  (
                    'decision:$questionId:n1',
                    DateTime.utc(2026, 11, 12, 14, 5),
                  ),
                },
              );
            },
          );

          test(
            'when the app watches the chat, you note "Fewer?" on #rules at 14:01, and send its notes at 14:05, '
            'then the chat\'s stream brings its line once, at 14:05.',
            () async {
              final events = <ChatEvent>[];
              final watch = world.streams
                  .watch(coordinator.chatId)
                  .listen(events.add);
              addTearDown(watch.cancel);
              await until(
                () => events.any((event) => event.kind == ChatEventKind.resync),
              );
              List<DateTime> brought() => [
                for (final event in events)
                  for (final item in [...?event.items])
                    if (item.id == 'page:$pageId:n1') item.at,
              ];
              now = DateTime.utc(2026, 11, 12, 14, 1);
              await world.pages.note(
                pageId,
                version: 1,
                path: '#rules',
                element: 'Rules',
                text: 'Fewer?',
              );
              now = DateTime.utc(2026, 11, 12, 14, 5);
              await world.pages.sendNotes(pageId);
              await until(() => brought().isNotEmpty);

              expect(brought(), [DateTime.utc(2026, 11, 12, 14, 5)]);
            },
          );

          test(
            'when you note "Overlay?" on p1\'s question at 14:01 and answer it with A at 14:05, '
            'then the chat\'s page holds the note\'s line and the answer\'s, both at 14:05.',
            () async {
              now = DateTime.utc(2026, 11, 12, 14, 1);
              await world.decisions.note(
                questionId,
                version: 1,
                pin: 'q',
                text: 'Overlay?',
              );
              now = DateTime.utc(2026, 11, 12, 14, 5);
              await world.decisions.answer(
                questionId,
                version: 1,
                options: ['A'],
              );

              expect((await linesOn(world, coordinator.chatId)).toSet(), {
                ('decision:$questionId:n1', DateTime.utc(2026, 11, 12, 14, 5)),
                ('decision:$questionId:n2', DateTime.utc(2026, 11, 12, 14, 5)),
              });
            },
          );

          test(
            'when you note "Fewer?" on #rules at 14:01 and set its notes at once at 14:05, '
            'then the chat\'s page holds its line at 14:05.',
            () async {
              now = DateTime.utc(2026, 11, 12, 14, 1);
              await world.pages.note(
                pageId,
                version: 1,
                path: '#rules',
                element: 'Rules',
                text: 'Fewer?',
              );
              now = DateTime.utc(2026, 11, 12, 14, 5);
              await world.pages.setNotes(pageId, PageNotes.atOnce);

              expect(await linesOn(world, coordinator.chatId), [
                ('page:$pageId:n1', DateTime.utc(2026, 11, 12, 14, 5)),
              ]);
            },
          );

          test(
            'when you note "Overlay?" on p1\'s question and "Fewer?" on #rules after it, both at 14:01, and send its notes, '
            'then its agent\'s watch gives both in the order you wrote them, p1\'s first.',
            () async {
              now = DateTime.utc(2026, 11, 12, 14, 1);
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
                (await world.decisions.nextNotes(
                  coordinator.token,
                )).split('\n'),
                [
                  'design/p1 note n1 on the question · “Overlay?”',
                  'design page note n1 on #rules “Rules” · “Fewer?”',
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
