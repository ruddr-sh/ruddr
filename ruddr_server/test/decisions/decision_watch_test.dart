import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';
import '../support/sessions.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// Which next steps start now: options 1, 2 and 3, any of them.
const nextSteps =
    '# Which next steps start now?\n'
    '## 1. Captures and the live view in the app {rec}\n'
    '## 2. The B harness {rec}\n'
    '## 3. A spike before C';

/// A check: something for you to do.
const closeRuddr =
    '# Close Ruddr on Windows\n'
    'The new build goes in the moment it closes.';

/// The agent's side of the thread (decisions.md, One thread, each note
/// pinned; A reply calls once, on a waiting decision): your notes and
/// answers on its chat's decisions are typed into its agent, each once,
/// oldest first, as lines of a `<ruddr-watch>` message (S157: no agent
/// holds a call to wait for them), and `ruddr decision reply` answers one
/// of them, calling you when the decision waits for you.
void main() {
  withServerpod(
    'The agent is given your notes and replies',
    (sessionBuilder, endpoints) {
      /// Opens [markdown] for [caller] in [topic], waited for.
      Future<void> openIn(
        DecisionWorld world,
        Teammate caller,
        String topic,
        String markdown, {
        DecisionKind kind = DecisionKind.one,
      }) => world.decisions.open(
        caller.token,
        topic: topic,
        kind: kind,
        waits: true,
        markdown: markdown,
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting, '
        'and your note "Pop-out or the expand button that we have already added" on A at v1,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.note(
              (await world.rowsOf(coordinator)).single.id!,
              version: 1,
              pin: 'A',
              text: 'Pop-out or the expand button that we have already added',
            );
          });

          test(
            'when it is typed into its coordinator, '
            'then it is "shell/p1 note n1 on A · “Pop-out or the expand button that we have already added”".',
            () async {
              final given = await world.nextWatch(coordinator);

              expect(
                given,
                'shell/p1 note n1 on A · '
                '“Pop-out or the expand button that we have already added”',
              );
            },
          );

          test(
            'when it is typed into its coordinator, the server restarts, and you note B "Or its own window?", '
            'then what is typed into its coordinator next is that note alone.',
            () async {
              await world.nextWatch(coordinator);
              await world.restart();
              await world.decisions.note(
                (await world.rowsOf(coordinator)).single.id!,
                version: 1,
                pin: 'B',
                text: 'Or its own window?',
              );
              final again = await world.nextWatch(coordinator);

              expect(again, 'shell/p1 note n2 on B · “Or its own window?”');
            },
          );

          test(
            'when a second coordinator in the project "app" opens layout/p1 "Which layout?", and you note its A "Compact.", '
            'then what is typed into the second is that note alone.',
            () async {
              final second = await world.coordinatorBeside(coordinator);
              await openIn(
                world,
                second,
                'layout',
                '# Which layout?\n## A. Compact',
              );
              await world.decisions.note(
                (await world.rowsOf(
                  second,
                )).singleWhere((row) => row.topic == 'layout').id!,
                version: 1,
                pin: 'A',
                text: 'Compact.',
              );

              final given = await world.nextWatch(second);

              expect(given, 'layout/p1 note n1 on A · “Compact.”');
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting, '
        'block A patched as v2, and your note "Too small" on the question at v1,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.patch(
              coordinator.token,
              'shell/p1',
              'A',
              '## A. Docked, with Expand {rec}',
            );
            await world.decisions.note(
              (await world.rowsOf(coordinator)).single.id!,
              version: 1,
              pin: 'q',
              text: 'Too small',
            );
          });

          test(
            'when it is typed into its coordinator, '
            'then it is "shell/p1 note n1 on the question at v1 · “Too small”".',
            () async {
              final given = await world.nextWatch(coordinator);

              expect(
                given,
                'shell/p1 note n1 on the question at v1 · “Too small”',
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting, '
        'block B patched as v2, and your answer A at v1 with the note "Docked.",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.patch(
              coordinator.token,
              'shell/p1',
              'B',
              '## B. Always its own window, snapped',
            );
            await world.decisions.answer(
              (await world.rowsOf(coordinator)).single.id!,
              version: 1,
              options: ['A'],
              note: 'Docked.',
            );
          });

          test(
            'when it is typed into its coordinator, '
            'then it is "shell/p1 answer n1: A at v1 · “Docked.” · ruddr decision settle shell/p1 A", ending with the command that settles it on A.',
            () async {
              final given = await world.nextWatch(coordinator);

              expect(
                given,
                'shell/p1 answer n1: A at v1 · “Docked.” · '
                'ruddr decision settle shell/p1 A',
              );
            },
          );

          test(
            'when its coordinator replies to n1 "Settling on A.", '
            'then it is n2.',
            () async {
              final replied = await world.decisions.reply(
                coordinator.token,
                'shell/p1',
                'n1',
                'Settling on A.',
              );

              expect(replied, 'n2');
            },
          );
        },
      );

      group(
        'Given prototypes/p1 "Which next steps start now?" in the project "app", for several choices, '
        'and your answer 1 and 3,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            coordinator = await world.coordinatorOf('app');
            await openIn(
              world,
              coordinator,
              'prototypes',
              nextSteps,
              kind: DecisionKind.several,
            );
            await world.decisions.answer(
              (await world.rowsOf(coordinator)).single.id!,
              version: 1,
              options: ['1', '3'],
            );
          });

          test(
            'when it is typed into its coordinator, '
            'then it is "prototypes/p1 answer n1: 1, 3 · ruddr decision settle prototypes/p1 1 3", ending with the command that settles it on each.',
            () async {
              final given = await world.nextWatch(coordinator);

              expect(
                given,
                'prototypes/p1 answer n1: 1, 3 · '
                'ruddr decision settle prototypes/p1 1 3',
              );
            },
          );
        },
      );

      group(
        'Given prototypes/p1 "Which next steps start now?" in the project "app", for several choices, '
        'and your answer of none,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            coordinator = await world.coordinatorOf('app');
            await openIn(
              world,
              coordinator,
              'prototypes',
              nextSteps,
              kind: DecisionKind.several,
            );
            await world.decisions.answer(
              (await world.rowsOf(coordinator)).single.id!,
              version: 1,
              options: [],
            );
          });

          test(
            'when it is typed into its coordinator, '
            'then it is "prototypes/p1 answer n1: none · ruddr decision settle prototypes/p1", ending with the command that settles it on none.',
            () async {
              final given = await world.nextWatch(coordinator);

              expect(
                given,
                'prototypes/p1 answer n1: none · '
                'ruddr decision settle prototypes/p1',
              );
            },
          );
        },
      );

      group(
        'Given the check round2/c1 "Close Ruddr on Windows" in the project "app", waiting, '
        'and your answer Done,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            coordinator = await world.coordinatorOf('app');
            await openIn(
              world,
              coordinator,
              'round2',
              closeRuddr,
              kind: DecisionKind.check,
            );
            await world.decisions.answer(
              (await world.rowsOf(coordinator)).single.id!,
              version: 1,
              options: [],
            );
          });

          test(
            'when it is typed into its coordinator, '
            'then it is "round2/c1 answer n1: Done · ruddr decision settle round2/c1", ending with the command that settles it, with no option.',
            () async {
              final given = await world.nextWatch(coordinator);

              expect(
                given,
                'round2/c1 answer n1: Done · ruddr decision settle round2/c1',
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" and, opened after it, prototypes/p1 "Which next steps start now?", in the project "app", '
        'its coordinator paused, your note "Start with the captures" on prototypes/p1\'s 1 at 14:30, '
        'and your note "Too small" on shell/p1\'s A at 14:31,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            var now = DateTime.utc(2026, 11, 9, 14, 30);
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => now,
              typesNotes: true,
            );
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            await openIn(
              world,
              coordinator,
              'prototypes',
              nextSteps,
              kind: DecisionKind.several,
            );
            final [shell, prototypes] = await world.rowsOf(coordinator);
            await world.pause(
              coordinator,
              session: '5d0c7a21-0000-4000-8000-000000000157',
            );
            await world.decisions.note(
              prototypes.id!,
              version: 1,
              pin: '1',
              text: 'Start with the captures',
            );
            now = DateTime.utc(2026, 11, 9, 14, 31);
            await world.decisions.note(
              shell.id!,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
          });

          test(
            'when its coordinator is back and ready, '
            'then it is typed both, the oldest first: prototypes/p1\'s before shell/p1\'s.',
            () async {
              await world.chats.agents.resume(coordinator.chatId);
              final back = await world.readyBack(coordinator.chatId);
              final given = await world.nextWatch((
                agent: back,
                chatId: coordinator.chatId,
                token: coordinator.token,
              ));

              expect(
                given,
                'prototypes/p1 note n1 on 1 · “Start with the captures”\n'
                'shell/p1 note n1 on A · “Too small”',
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting, at 14:30, '
        'your note n1 "Too small" on A, and the app viewing it,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late List<DecisionViewEvent> events;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 9, 14, 30),
            );
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            final decisionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            events = await world.viewing(decisionId);
          });

          group(
            'when its coordinator replies to n1 "Made it bigger in v2.",',
            () {
              late String replied;
              late List<Object?> thread;
              late Decision row;

              setUpAll(() async {
                replied = await endpoints.decisions.reply(
                  asAgent(sessionBuilder),
                  coordinator.token,
                  'shell/p1',
                  'n1',
                  'Made it bigger in v2.',
                );
                thread = world.threadOf(coordinator, 'shell', 'p1');
                row = (await world.rowsOf(coordinator)).single;
                await until(() => events.length > 1);
              });

              test('then it is n2.', () {
                expect(replied, 'n2');
              });

              test(
                'then its thread holds the reply to n1, which calls you.',
                () {
                  expect(thread.last, {
                    'kind': 'reply',
                    'at': '2026-11-09T14:30:00.000Z',
                    'id': 'n2',
                    'replyTo': 'n1',
                    'text': 'Made it bigger in v2.',
                    'calls': true,
                  });
                },
              );

              test('then its row is marked for a reply you haven\'t seen.', () {
                expect(row.replyUnseen, isTrue);
              });

              test(
                'then, after its snapshot, the app viewing it is told n2.',
                () {
                  expect(
                    [
                      for (final event in events.skip(1))
                        [
                          event.kind,
                          event.entry?.id,
                          event.entry?.kind,
                          event.entry?.replyTo,
                          event.entry?.calls,
                        ],
                    ],
                    [
                      [
                        DecisionViewEventKind.entry,
                        'n2',
                        DecisionEntryKind.reply,
                        'n1',
                        true,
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
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", going on with A meanwhile, '
        'and your note n1 "Too small" on A,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
            );
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: false,
              goesOnWith: 'A',
              markdown: window,
            );
            await world.decisions.note(
              (await world.rowsOf(coordinator)).single.id!,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
          });

          test(
            'when its coordinator replies to n1 "Made it bigger in v2.", '
            'then its thread holds the reply, which doesn\'t call you.',
            () async {
              await world.decisions.reply(
                coordinator.token,
                'shell/p1',
                'n1',
                'Made it bigger in v2.',
              );

              expect(
                world.threadOf(coordinator, 'shell', 'p1').last,
                containsPair('calls', false),
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", answered A by you with "Ship it", n1, and settled on A,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
            );
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            await world.decisions.answer(
              (await world.rowsOf(coordinator)).single.id!,
              version: 1,
              options: ['A'],
              note: 'Ship it',
            );
            await world.decisions.settle(coordinator.token, 'shell/p1', ['A']);
          });

          test(
            'when its coordinator replies to n1 "Shipped.", '
            'then it is n2, a reply that doesn\'t call you.',
            () async {
              final replied = await world.decisions.reply(
                coordinator.token,
                'shell/p1',
                'n1',
                'Shipped.',
              );

              expect(
                [replied, world.threadOf(coordinator, 'shell', 'p1').last],
                ['n2', containsPair('calls', false)],
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting, '
        'your note n1 "Too small" on A, and its coordinator\'s reply n2 "Made it bigger in v2.",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            coordinator = await world.coordinatorOf('app');
            await openIn(world, coordinator, 'shell', window);
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await world.decisions.reply(
              coordinator.token,
              'shell/p1',
              'n1',
              'Made it bigger in v2.',
            );
          });

          test(
            'when it is typed into its coordinator, '
            'then it is n1 alone.',
            () async {
              final given = await world.nextWatch(coordinator);

              expect(given, 'shell/p1 note n1 on A · “Too small”');
            },
          );

          test(
            'when the app shows it to you, '
            'then its row is no longer marked for a reply you haven\'t seen.',
            () async {
              await endpoints.decisions.seen(
                asOwner(sessionBuilder),
                decisionId,
              );

              expect(
                (await world.rowsOf(coordinator)).single.replyUnseen,
                isFalse,
              );
            },
          );

          test(
            'when you note "And on the phone?" on it, '
            'then its row is no longer marked for a reply you haven\'t seen.',
            () async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'q',
                text: 'And on the phone?',
              );

              expect(
                (await world.rowsOf(coordinator)).single.replyUnseen,
                isFalse,
              );
            },
          );

          test(
            'when you answer A, '
            'then its row is no longer marked for a reply you haven\'t seen.',
            () async {
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );

              expect(
                (await world.rowsOf(coordinator)).single.replyUnseen,
                isFalse,
              );
            },
          );

          test(
            'when you note "And on the phone?" on it and its coordinator replies to that, '
            'then its row is marked for a reply you haven\'t seen again.',
            () async {
              final note = await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'q',
                text: 'And on the phone?',
              );
              await world.decisions.reply(
                coordinator.token,
                'shell/p1',
                note.id!,
                'A sheet there.',
              );

              expect(
                (await world.rowsOf(coordinator)).single.replyUnseen,
                isTrue,
              );
            },
          );

          test(
            'when its coordinator replies to n3, '
            'then it is refused as not found: shell/p1 has no note or answer n3.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.reply(
                  coordinator.token,
                  'shell/p1',
                  'n3',
                  'Made it bigger in v2.',
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.notFound,
                  'shell/p1 has no note or answer n3',
                ),
              );
            },
          );

          test(
            'when its coordinator replies to its own reply n2, '
            'then it is refused as not found: shell/p1 has no note or answer n2.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.reply(
                  coordinator.token,
                  'shell/p1',
                  'n2',
                  'And smaller on the phone.',
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.notFound,
                  'shell/p1 has no note or answer n2',
                ),
              );
            },
          );

          test(
            'when a second coordinator in the project "app" replies to n1, '
            'then it is refused as invalid: only its own agent replies.',
            () async {
              final second = await world.coordinatorBeside(coordinator);

              final refusal = await failureOf(
                () => world.decisions.reply(
                  second.token,
                  'shell/p1',
                  'n1',
                  'Made it bigger in v2.',
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'shell/p1 is another chat\'s decision: only its own agent '
                  'replies',
                ),
              );
            },
          );

          test(
            'when its coordinator replies to n1 with blank lines, '
            'then it is refused as invalid: a reply needs its Markdown.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.reply(
                  coordinator.token,
                  'shell/p1',
                  'n1',
                  '  \n\n',
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'reply needs its Markdown',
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
