import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';

/// A decision that waits, and any check, calls once its agent waits on it
/// (S51's rule, 3): its turn ended, or it runs `ruddr decision watch`. A
/// reply to your note on a decision that waits calls at once (4).
void main() {
  withServerpod('Calls for a decision', (sessionBuilder, _) {
    group('Given a working coordinator in "app",', () {
      late CallWorld world;
      late Teammate caller;

      setUp(() async {
        world = await CallWorld.start(
          sessionBuilder,
          hold: const Duration(days: 1),
        );
        caller = await world.decisions.coordinatorOf('app');
        await world.statusOf(caller.agent, 'working');
      });

      test(
        'when its agent opens a decision it waits for, its turn going on, '
        'then no call is made.',
        () async {
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Where does the window go?\n## A. Beside the chat',
          );

          expect(await world.made(), isEmpty);
        },
      );

      group(
        'when its agent opens a decision it waits for, and its turn ends, ',
        () {
          late List<Call> made;
          late int? decisionId;

          setUp(() async {
            await world.decisions.decisions.open(
              caller.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Where does the window go?\n## A. Beside the chat',
            );
            await world.endTurnOf(caller.agent);
            made = await world.made();
            decisionId = (await world.decisions.rowsOf(caller)).single.id;
          });

          test(
            'then one decision call is made for it.',
            () {
              expect(
                [
                  for (final call in made)
                    (call.type, call.chatId, call.decisionId),
                ],
                [
                  (
                    CallType.decision,
                    caller.chatId,
                    decisionId,
                  ),
                ],
              );
            },
          );
        },
      );

      test(
        'when its agent opens a check it doesn\'t wait for, and its turn ends, '
        'then one decision call is made for it.',
        () async {
          await world.decisions.decisions.open(
            caller.token,
            topic: 'release',
            kind: DecisionKind.check,
            waits: false,
            markdown: '# The list is ready to check in the live app',
          );
          await world.endTurnOf(caller.agent);

          expect(
            [for (final call in await world.made()) call.type],
            [CallType.decision],
          );
        },
      );

      test(
        'when its agent opens a decision it waits for, you answer A as its turn goes on, and its turn ends, '
        'then no call is made: it waits on its agent.',
        () async {
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Where does the window go?\n## A. Beside the chat',
          );
          await world.decisions.decisions.answer(
            (await world.decisions.rowsOf(caller)).single.id!,
            version: 1,
            options: ['A'],
          );
          await world.endTurnOf(caller.agent);

          expect(await world.made(), isEmpty);
        },
      );

      test(
        'when its agent opens a decision it waits for, you write a note on it as its turn goes on, and its turn ends, '
        'then no call is made: it waits on its agent.',
        () async {
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Where does the window go?\n## A. Beside the chat',
          );
          await world.decisions.decisions.note(
            (await world.decisions.rowsOf(caller)).single.id!,
            version: 1,
            pin: 'q',
            text: 'Beside which chat?',
          );
          await world.endTurnOf(caller.agent);

          expect(await world.made(), isEmpty);
        },
      );

      test(
        'when its agent opens a check it doesn\'t wait for, you answer Done as its turn goes on, and its turn ends, '
        'then no call is made: it waits on its agent.',
        () async {
          await world.decisions.decisions.open(
            caller.token,
            topic: 'release',
            kind: DecisionKind.check,
            waits: false,
            markdown: '# The list is ready to check in the live app',
          );
          await world.decisions.decisions.answer(
            (await world.decisions.rowsOf(caller)).single.id!,
            version: 1,
            options: [],
          );
          await world.endTurnOf(caller.agent);

          expect(await world.made(), isEmpty);
        },
      );

      test(
        'when its agent opens a decision it goes on without, and its turn ends, '
        'then no call is made.',
        () async {
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: false,
            goesOnWith: 'A',
            markdown: '# Where does the window go?\n## A. Beside the chat',
          );
          await world.endTurnOf(caller.agent);

          expect(await world.made(), isEmpty);
        },
      );

      group(
        'when its agent opens a waiting decision and runs `ruddr decision watch`,',
        () {
          late List<Call> made;

          setUp(() async {
            await world.decisions.decisions.open(
              caller.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Where does the window go?\n## A. Beside the chat',
            );
            final decision = (await world.decisions.rowsOf(caller)).single;
            final watch = world.decisions.decisions.nextNotes(caller.token);
            addTearDown(() async {
              // Release the held watch by input, never by a short timeout.
              await world.decisions.decisions.note(
                decision.id!,
                version: 1,
                pin: 'q',
                text: 'I am checking.',
              );
              await watch;
            });
            await until(() => world.decisions.decisions.watches(caller.chatId));
            made = await world.made();
          });

          test('then one decision call is made while its turn goes on.', () {
            expect([for (final call in made) call.type], [CallType.decision]);
          });
        },
      );
    });

    group(
      'Given a coordinator whose decision it goes on without opened in a turn that ended,',
      () {
        late CallWorld world;
        late Teammate caller;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          caller = await world.decisions.coordinatorOf('app');
          await world.statusOf(caller.agent, 'working');
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: false,
            goesOnWith: 'A',
            markdown: '# Where does the window go?\n## A. Beside the chat',
          );
          await world.endTurnOf(caller.agent);
          await world.statusOf(caller.agent, 'working');
        });

        test(
          'when its agent runs `ruddr decision wait` on it, its turn going on, '
          'then no call is made.',
          () async {
            await world.decisions.decisions.wait(caller.token, 'shell/p1');

            expect(await world.made(), isEmpty);
          },
        );

        test(
          'when its agent runs `ruddr decision wait` on it, and that turn ends, '
          'then one decision call is made for it.',
          () async {
            await world.decisions.decisions.wait(caller.token, 'shell/p1');
            await world.endTurnOf(caller.agent);

            expect(
              [for (final call in await world.made()) call.type],
              [CallType.decision],
            );
          },
        );
      },
    );

    group('Given a coordinator whose waiting decision called,', () {
      late CallWorld world;
      late Teammate caller;
      late int decisionId;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        caller = await world.decisions.coordinatorOf('app');
        await world.statusOf(caller.agent, 'working');
        await world.decisions.decisions.open(
          caller.token,
          topic: 'shell',
          kind: DecisionKind.one,
          waits: true,
          markdown: '# Where does the window go?\n## A. Beside the chat',
        );
        decisionId = (await world.decisions.rowsOf(caller)).single.id!;
        await world.endTurnOf(caller.agent);
        await world.made();
      });

      test(
        'when the server restarts, '
        'then no second call is made.',
        () async {
          await world.restart();

          expect(await world.made(), hasLength(1));
        },
      );

      group(
        'when you note "Why not below?" on it, and its agent replies to that note,',
        () {
          late List<Call> made;

          setUp(() async {
            final note = await world.decisions.decisions.note(
              decisionId,
              version: 1,
              pin: 'q',
              text: 'Why not below?',
            );
            await world.statusOf(caller.agent, 'working');
            await world.decisions.decisions.reply(
              caller.token,
              'shell/p1',
              note.id!,
              'Below hides the input.',
            );
            made = await world.made();
          });

          test('then a reply call is made for that reply.', () {
            expect(
              [for (final call in made) (call.type, call.decisionId)],
              [
                (CallType.decision, decisionId),
                (CallType.reply, decisionId),
              ],
            );
          });
        },
      );
    });

    group(
      'Given a working coordinator whose waiting decision you answered A as its turn went on,',
      () {
        late CallWorld world;
        late Teammate caller;
        late String answerId;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          caller = await world.decisions.coordinatorOf('app');
          await world.statusOf(caller.agent, 'working');
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Where does the window go?\n## A. Beside the chat',
          );
          answerId = (await world.decisions.decisions.answer(
            (await world.decisions.rowsOf(caller)).single.id!,
            version: 1,
            options: ['A'],
          )).id!;
        });

        test(
          'when its agent replies to your answer, and its turn ends, '
          'then only the reply calls: one move calls you once.',
          () async {
            await world.decisions.decisions.reply(
              caller.token,
              'shell/p1',
              answerId,
              'Beside the chat hides the notes. Still A?',
            );
            await world.endTurnOf(caller.agent);

            expect(
              [for (final call in await world.made()) call.type],
              [CallType.reply],
            );
          },
        );

        test(
          'when its agent replies to your answer and its turn ends while the server is down, and the server starts again, '
          'then only the reply calls: one move calls you once.',
          () async {
            await world.stop();
            await world.decisions.decisions.reply(
              caller.token,
              'shell/p1',
              answerId,
              'Beside the chat hides the notes. Still A?',
            );
            await world.endTurnOf(caller.agent);
            await world.restart();

            expect(
              [for (final call in await world.made()) call.type],
              [CallType.reply],
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose decision it goes on without has your note "Why A?",',
      () {
        late CallWorld world;
        late Teammate caller;
        late String noteId;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          caller = await world.decisions.coordinatorOf('app');
          await world.statusOf(caller.agent, 'working');
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: false,
            goesOnWith: 'A',
            markdown: '# Where does the window go?\n## A. Beside the chat',
          );
          final decisionId = (await world.decisions.rowsOf(caller)).single.id!;
          noteId = (await world.decisions.decisions.note(
            decisionId,
            version: 1,
            pin: 'q',
            text: 'Why A?',
          )).id!;
        });

        test(
          'when its agent replies to that note, '
          'then no call is made.',
          () async {
            await world.decisions.decisions.reply(
              caller.token,
              'shell/p1',
              noteId,
              'A keeps the input in view.',
            );

            expect(await world.made(), isEmpty);
          },
        );
      },
    );

    group(
      'Given a coordinator whose waiting decision called, your note "Why not below?" on it, and the server down,',
      () {
        late CallWorld world;
        late Teammate caller;
        late String noteId;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          caller = await world.decisions.coordinatorOf('app');
          await world.statusOf(caller.agent, 'working');
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Where does the window go?\n## A. Beside the chat',
          );
          final decisionId = (await world.decisions.rowsOf(caller)).single.id!;
          await world.endTurnOf(caller.agent);
          await world.made();
          noteId = (await world.decisions.decisions.note(
            decisionId,
            version: 1,
            pin: 'q',
            text: 'Why not below?',
          )).id!;
          await world.stop();
        });

        test(
          'when its agent replies to that note, and the server starts again, '
          'then the reply calls once.',
          () async {
            await world.decisions.decisions.reply(
              caller.token,
              'shell/p1',
              noteId,
              'Below hides the input.',
            );
            await world.restart();

            expect(
              [for (final call in await world.made()) call.type],
              [CallType.decision, CallType.reply],
            );
          },
        );
      },
    );

    group(
      'Given a working coordinator, its decision opened and its turn ended while the server was down,',
      () {
        late CallWorld world;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          final caller = await world.decisions.coordinatorOf('app');
          await world.statusOf(caller.agent, 'working');
          await world.stop();
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Where does the window go?\n## A. Beside the chat',
          );
          await world.endTurnOf(caller.agent);
        });

        test(
          'when the server starts again, '
          'then the decision calls once.',
          () async {
            await world.restart();

            expect(
              [for (final call in await world.made()) call.type],
              [CallType.decision],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
