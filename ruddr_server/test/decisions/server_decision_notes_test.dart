import 'dart:async';

import 'package:ruddr_server/src/decisions/decision_service.dart'
    show ServerAnswer;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/fleet_shows.dart' show statusShown;
import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// The server's own question of Second's plan, as a change opened one
/// before S245 (S222; PlanQuestions): Max recommended, then Pro and Ultra.
const secondsPlan =
    '# What plan is Second on now?\n'
    'Second\'s allowance changed: its week shows more room than before '
    'with the same reset.\n'
    '## A. Max {rec}\n'
    '## B. Pro\n'
    '## C. Ultra\n';

/// Your notes on the server's own questions reach the coordinator of the
/// chat each is in, as a coordinator's own decisions' do (S236): the chat
/// itself when it's a coordinator's, else its coordinator, typed in and
/// given; that coordinator replies in its thread; your answer settles the
/// question on the option you picked, as before, and reaches the
/// coordinator as a line.
void main() {
  withServerpod('The server\'s own question', (sessionBuilder, _) {
    group(
      'Given plan/p1 "What plan is Second on now?", the server\'s own question in coordinator "app"\'s chat, '
      'and its agent ready,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int question;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          coordinator = await world.coordinatorOf('app');
          question = await world.decisions.openServerDecision(
            coordinator.chatId,
            topic: 'plan',
            kind: DecisionKind.one,
            markdown: secondsPlan,
          );
        });

        group(
          'when you note "It still has 5h limits" on its question,',
          () {
            late String typed;
            late Decision row;

            setUp(() async {
              await world.decisions.note(
                question,
                version: 1,
                pin: 'q',
                text: 'It still has 5h limits',
              );
              typed = await world.nextWatch(coordinator);
              row = (await world.rowsOf(
                coordinator,
              )).singleWhere((each) => each.id == question);
            });

            test('then its coordinator is typed its line.', () {
              expect(
                typed,
                'plan/p1 note n1 on the question · “It still has 5h limits”',
              );
            });

            test('then the note reads as given to it.', () {
              expect(row.watchedUpTo, 1);
            });
          },
        );

        group(
          'when you answer B, Pro,',
          () {
            late ServerAnswer heard;
            late Decision row;

            setUp(() async {
              final answers = world.decisions.serverAnswers.first;
              await world.decisions.answer(
                question,
                version: 1,
                options: ['B'],
              );
              heard = await answers;
              row = (await world.rowsOf(
                coordinator,
              )).singleWhere((each) => each.id == question);
            });

            test('then the server hears its answer, Pro.', () {
              expect(
                [heard.id, heard.options],
                [
                  question,
                  ['Pro'],
                ],
              );
            });

            test('then its question is settled.', () {
              expect(row.state, DecisionState.settled);
            });
          },
        );

        group(
          'when you answer B, Pro, and the next lines typed into its coordinator are read,',
          () {
            late String typed;

            setUp(() async {
              await world.decisions.answer(
                question,
                version: 1,
                options: ['B'],
              );
              typed = await world.nextWatch(coordinator);
            });

            test('then they are the answer\'s line.', () {
              expect(
                typed,
                'plan/p1 answer n1: B · ruddr decision settle plan/p1 B',
              );
            });
          },
        );
      },
    );

    group(
      'Given coordinator "app"\'s member "implementer", '
      'and plan/p1 "What plan is Second on now?", the server\'s own question in the member\'s chat,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late Teammate member;
        late int question;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            roles: await teamRoles(),
          );
          coordinator = await world.coordinatorOf('app');
          member = await startIn(
            world.chats,
            coordinator,
            'implementer',
            name: 'implementer',
          );
          question = await world.decisions.openServerDecision(
            member.chatId,
            topic: 'plan',
            kind: DecisionKind.one,
            markdown: secondsPlan,
          );
        });

        group(
          'when you note "It still has 5h limits" on its question,',
          () {
            late String typed;
            late List<String> intoMember;

            setUp(() async {
              await world.decisions.note(
                question,
                version: 1,
                pin: 'q',
                text: 'It still has 5h limits',
              );
              typed = await world.nextWatch(coordinator);
              intoMember = world.typedInto(member.agent.id);
            });

            test('then the member\'s coordinator is typed its line.', () {
              expect(
                typed,
                'plan/p1 note n1 on the question · “It still has 5h limits”',
              );
            });

            test('then the member is typed none of it.', () {
              expect(
                intoMember.where((text) => text.contains('plan/p1')),
                isEmpty,
              );
            });
          },
        );

        group(
          'when you note "It still has 5h limits" on its question, '
          'and its coordinator replies to it "Its week read more room",',
          () {
            late List<Object?> thread;

            setUp(() async {
              await world.decisions.note(
                question,
                version: 1,
                pin: 'q',
                text: 'It still has 5h limits',
              );
              await world.nextWatch(coordinator);
              await world.decisions.reply(
                coordinator.token,
                'plan/p1',
                'n1',
                'Its week read more room',
              );
              thread = world.threadOf(coordinator, 'plan', 'p1');
            });

            test('then its reply stands in its thread, to your note.', () {
              expect(
                [
                  for (final entry in thread.cast<Map<String, Object?>>())
                    if (entry['kind'] == 'reply')
                      (entry['replyTo'], entry['text']),
                ],
                [('n1', 'Its week read more room')],
              );
            });
          },
        );
      },
    );

    group(
      'Given plan/p1 "What plan is Second on now?", the server\'s own question in coordinator "app"\'s chat, its agent paused, '
      'and your note "It still has 5h limits" on it,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int question;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          coordinator = await world.coordinatorOf('app');
          question = await world.decisions.openServerDecision(
            coordinator.chatId,
            topic: 'plan',
            kind: DecisionKind.one,
            markdown: secondsPlan,
          );
          await world.pause(
            coordinator,
            session: '5d0c7a21-0000-4000-8000-000000000236',
          );
          await world.decisions.note(
            question,
            version: 1,
            pin: 'q',
            text: 'It still has 5h limits',
          );
        });

        group(
          'when the server starts again, its agent is back and ready, then works and rests again, '
          'and you note "Its week read more room" on it,',
          () {
            late List<String> typed;

            setUp(() async {
              await world.restart();
              await world.chats.agents.resume(coordinator.chatId);
              final back = await world.readyBack(coordinator.chatId);
              await until(() => world.typedInto(back.id).isNotEmpty);
              await statusShown(
                world.chats.agents,
                world.chats.terminals,
                back.id,
                'working',
              );
              await statusShown(
                world.chats.agents,
                world.chats.terminals,
                back.id,
                'idle',
              );
              await world.decisions.note(
                question,
                version: 1,
                pin: 'q',
                text: 'Its week read more room',
              );
              await until(
                () => world
                    .typedInto(back.id)
                    .any((text) => text.contains('Its week read more room')),
              );
              await until(
                () => !world.decisions.typingInto(coordinator.chatId),
              );
              typed = world.typedInto(back.id);
            });

            test(
              'then your first note goes in once, and the second alone after it.',
              () {
                expect(typed, [
                  '<ruddr-watch>\n'
                      'plan/p1 note n1 on the question · “It still has 5h limits”\n'
                      '</ruddr-watch>',
                  '<ruddr-watch>\n'
                      'plan/p1 note n2 on the question · “Its week read more room”\n'
                      '</ruddr-watch>',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given the server\'s check login/c1 "Log Claude in" in coordinator "app"\'s chat, its agent ready, '
      'and your note "Logged in again" typed into it, hc\'s answer held,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int check;
        late Completer<void> held;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          coordinator = await world.coordinatorOf('app');
          check = await world.decisions.openServerCheck(
            coordinator.chatId,
            topic: 'login',
            markdown: '# Log Claude in',
          );
          held = world.holdTypingInto(coordinator);
          await world.decisions.note(
            check,
            version: 1,
            pin: 'q',
            text: 'Logged in again',
          );
          await until(() => world.typedInto(coordinator.agent.id).isNotEmpty);
        });

        group('when you answer it Done, and hc then takes the note,', () {
          late List<String> typed;

          setUp(() async {
            await world.decisions.answer(check, version: 1, options: []);
            held.complete();
            await until(
              () => world.decisions.rowOf(check)?.watchedUpTo == 2,
              what: 'your Done given',
            );
            typed = world.typedInto(coordinator.agent.id);
          });

          test('then your Done reads as given, after your note.', () {
            expect(world.decisions.rowOf(check)?.watchedUpTo, 2);
          });

          test('then your note\'s line alone went in, its Done never.', () {
            expect(typed, [
              '<ruddr-watch>\n'
                  'login/c1 note n1 on the question · “Logged in again”\n'
                  '</ruddr-watch>',
            ]);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
