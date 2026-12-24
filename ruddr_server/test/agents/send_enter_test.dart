import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/compaction_world.dart' show claudePrompt;
import '../chats/support/sends.dart' show fateOnce, writeLines;
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_chat.dart';
import 'support/pull_world.dart' show claudeScreen;

/// A Claude chat at rest: what its agent does with what's typed is each
/// test's own.
typedef AtRest = AgentChat;

/// Starts a Claude chat at rest, its transcript labelled [session], whose
/// messages of yours hold its lane for [pasteHold] at most.
Future<AtRest> claudeAtRest(
  TestSessionBuilder sessionBuilder, {
  required String session,
  Duration pasteHold = const Duration(seconds: 10),
}) => agentChat(
  sessionBuilder,
  AgentKind.claude,
  state: 'idle',
  session: session,
  pasteHold: pasteHold,
);

/// What the server did in [world]'s agent's terminal, in order.
List<String> typedAndPressed(AtRest world) =>
    world.chats.core.typedAndPressed(world.agent.id);

/// Sends [text] to [world]'s agent with the id [sendId], and waits until it
/// says Not sent, left in its box.
Future<void> leftInItsBox(AtRest world, String text, String sendId) async {
  await world.chats.agents.sendToChat(
    world.agent.chatId,
    text,
    sendId: sendId,
  );
  await fateOnce(world.chats, sendId, SendFateKind.none);
}

/// What refused [text], sent to [world]'s agent with the id [sendId]; null
/// for none.
Future<AgentException?> refusalOf(
  AtRest world,
  String text,
  String sendId,
) async {
  try {
    await world.chats.agents.sendToChat(
      world.agent.chatId,
      text,
      sendId: sendId,
    );
    return null;
  } on AgentException catch (error) {
    return error;
  }
}

/// [world]'s core gives no screen and takes no words from here on, as while
/// it starts again, until [coreBack].
void coreAway(AtRest world) => world.chats.terminals
  ..refuseSend = 'unavailable'
  ..onRead = (_) => throw FakeHcError('unavailable', 'starting again');

/// [world]'s core answers as before [coreAway].
void coreBack(AtRest world) => world.chats.terminals
  ..refuseSend = null
  ..onRead = null;

/// Claude Code 2.1.337 drops the Enter after a paste that holds a
/// Bidi_Control character (docs/probes/s335-probe.txt).
final bidiControl = RegExp(r'\p{Bidi_Control}', unicode: true);

/// Your message goes in, its Enter taken, whatever it holds (S335): the
/// server types it into Claude without the Bidi_Control characters that
/// lose its Enter, and knows its line by what Claude's line keeps of it, a
/// `\r\n` as `\n` and no mark; a message its box still holds once Claude is
/// done pasting gets its Enter again, and one left there says Not sent, its
/// Send again pressing Enter alone while the box still holds it.
void main() {
  withServerpod(
    'Your message going into Claude',
    (sessionBuilder, _) {
      group(
        'Given a Claude chat at rest, whose agent drops the Enter of a paste holding a Bidi_Control character, and else takes it, writing its line with each \\r\\n as \\n,',
        () {
          late AtRest world;

          setUpAll(() async {
            world = await claudeAtRest(sessionBuilder, session: 's335-mark');
            final terminals = world.chats.terminals;
            terminals.answeringSend = (terminal, text) async {
              if (bidiControl.hasMatch(text)) {
                terminals.screens[terminal] = claudeScreen(text);
                return;
              }
              terminals.screens[terminal] = claudeScreen('');
              await writeLines(world.path, [
                claudePrompt(
                  'line-1',
                  text.replaceAll('\r\n', '\n'),
                  DateTime.now(),
                ),
              ]);
            };
          });

          group(
            'when you send "Look at metadata.md here.", a U+200E mark after its "metadata.md", then a \\r\\n and "Then stop.", with the id app-1,',
            () {
              late SendFate fate;

              setUpAll(() async {
                await world.chats.agents.sendToChat(
                  world.agent.chatId,
                  'Look at metadata.md\u200E here.\r\nThen stop.',
                  sendId: 'app-1',
                );
                fate = await fateOnce(
                  world.chats,
                  'app-1',
                  SendFateKind.typed,
                );
              });

              test(
                'then it is typed into its agent without the mark, and no Enter is pressed again.',
                () {
                  expect(typedAndPressed(world), [
                    'send Look at metadata.md here.\r\nThen stop.',
                  ]);
                },
              );

              test('then its fate is typed, as its agent\'s line.', () {
                expect(
                  (fate.kind, fate.chatItemId),
                  (SendFateKind.typed, 'line-1'),
                );
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest, whose agent takes "Fix the parser.\\r\\nThen stop." and writes its line as "Fix the parser.\\nThen stop.",',
        () {
          late AtRest world;

          setUpAll(() async {
            world = await claudeAtRest(sessionBuilder, session: 's335-crlf');
            final terminals = world.chats.terminals;
            terminals.answeringSend = (terminal, text) async {
              terminals.screens[terminal] = claudeScreen('');
              await writeLines(world.path, [
                claudePrompt(
                  'line-2',
                  'Fix the parser.\nThen stop.',
                  DateTime.now(),
                ),
              ]);
            };
          });

          test(
            'when you send it with the id app-2, '
            'then its fate is typed, as its agent\'s line.',
            () async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                'Fix the parser.\r\nThen stop.',
                sendId: 'app-2',
              );

              final fate = await fateOnce(
                world.chats,
                'app-2',
                SendFateKind.typed,
              );
              expect(
                (fate.kind, fate.chatItemId),
                (SendFateKind.typed, 'line-2'),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest, whose agent drops the Enter of "Fix the parser.", holding it in its box, and takes an Enter pressed again,',
        () {
          late AtRest world;

          setUpAll(() async {
            world = await claudeAtRest(sessionBuilder, session: 's335-again');
            final terminals = world.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
            };
            terminals.onKeys = (terminal, keys) async {
              if (keys.single != 'enter') return;
              terminals.screens[terminal] = claudeScreen('');
              await writeLines(world.path, [
                claudePrompt('line-3', 'Fix the parser.', DateTime.now()),
              ]);
            };
          });

          group('when you send it with the id app-3,', () {
            late SendFate fate;

            setUpAll(() async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                'Fix the parser.',
                sendId: 'app-3',
              );
              fate = await fateOnce(world.chats, 'app-3', SendFateKind.typed);
            });

            test('then Enter is pressed again once, after it.', () {
              expect(typedAndPressed(world), [
                'send Fix the parser.',
                'keys enter',
              ]);
            });

            test('then its fate is typed, as its agent\'s line.', () {
              expect(
                (fate.kind, fate.chatItemId),
                (SendFateKind.typed, 'line-3'),
              );
            });
          });
        },
      );

      group(
        'Given a Claude chat at rest, whose core holds its answer to the send of "Fix the parser." while its box shows it, and whose agent takes an Enter pressed,',
        () {
          late AtRest world;
          late Completer<void> answer;
          var reads = 0;

          setUpAll(() async {
            world = await claudeAtRest(sessionBuilder, session: 's365-held');
            answer = Completer<void>();
            addTearDown(() {
              if (!answer.isCompleted) answer.complete();
            });
            final terminals = world.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
              return answer.future;
            };
            terminals.onRead = (terminal) {
              if (terminal == world.agent.id) reads++;
            };
            terminals.onKeys = (terminal, keys) async {
              if (keys.single != 'enter') return;
              terminals.screens[terminal] = claudeScreen('');
              await writeLines(world.path, [
                claudePrompt('line-30', 'Fix the parser.', DateTime.now()),
              ]);
            };
          });

          group(
            'when you send it with the id app-30, and the server reads its box twice before hc answers,',
            () {
              late Future<bool> sending;
              late List<String> beforeAnswer;

              setUpAll(() async {
                sending = world.chats.agents.sendToChat(
                  world.agent.chatId,
                  'Fix the parser.',
                  sendId: 'app-30',
                );
                addTearDown(() async {
                  if (!answer.isCompleted) answer.complete();
                  await sending;
                });
                // A key pressed ends the wait at once, for the then to read.
                await until(
                  () => reads >= 2 || typedAndPressed(world).length > 1,
                );
                beforeAnswer = typedAndPressed(world);
              });

              test('then nothing is pressed while hc holds its answer.', () {
                expect(beforeAnswer, ['send Fix the parser.']);
              });

              group('and hc then answers, its box still holding it,', () {
                late SendFate fate;
                late List<String> afterAnswer;

                setUpAll(() async {
                  answer.complete();
                  await sending;
                  fate = await fateOnce(
                    world.chats,
                    'app-30',
                    SendFateKind.typed,
                  );
                  afterAnswer = typedAndPressed(world);
                });

                test('then Enter is pressed again once.', () {
                  expect(afterAnswer, ['send Fix the parser.', 'keys enter']);
                });

                test('then its fate is typed, as its agent\'s line.', () {
                  expect(
                    (fate.kind, fate.chatItemId),
                    (SendFateKind.typed, 'line-30'),
                  );
                });
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest, whose messages of yours hold its lane for 1.5 s at most, and whose agent holds "Fix the parser." in its box, taking no Enter,',
        () {
          late AtRest world;

          setUpAll(() async {
            world = await claudeAtRest(
              sessionBuilder,
              session: 's335-left',
              pasteHold: const Duration(milliseconds: 1500),
            );
            final terminals = world.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
            };
          });

          group('when you send it with the id app-4,', () {
            late SendFate fate;

            setUpAll(() async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                'Fix the parser.',
                sendId: 'app-4',
              );
              fate = await world.chats.agents.sendOnce.fateOf('app-4');
            });

            test('then its fate is none, so the app says Not sent.', () {
              expect(fate.kind, SendFateKind.none);
            });

            test('then its agent rests, no turn open for it.', () {
              expect(
                world.chats.agents.recordOf(world.agent.chatId)!.settled,
                isTrue,
              );
            });
          });
        },
      );

      group(
        'Given a Claude chat at rest, whose agent drops the Enter of "Explain what Pasting… shows in this view.", holding it in its box, and takes an Enter pressed again,',
        () {
          late AtRest world;
          const prompt = 'Explain what Pasting… shows in this view.';

          setUpAll(() async {
            world = await claudeAtRest(sessionBuilder, session: 's335-quote');
            final terminals = world.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
            };
            terminals.onKeys = (terminal, keys) async {
              if (keys.single != 'enter') return;
              terminals.screens[terminal] = claudeScreen('');
              await writeLines(world.path, [
                claudePrompt('quoted', prompt, DateTime.now()),
              ]);
            };
          });

          test(
            'when you send it with the id app-14, '
            'then Enter is pressed again, as no paste shows under its box.',
            () async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                prompt,
                sendId: 'app-14',
              );
              await fateOnce(world.chats, 'app-14', SendFateKind.typed);

              expect(typedAndPressed(world), ['send $prompt', 'keys enter']);
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest, whose agent drops the Enter of "Fix the parser.", holding it in its box, takes an Enter pressed again, and takes what is typed after it, and whose core answers the typing of "Fix the parser." only once the test lets it,',
        () {
          late AtRest world;
          final submitted = <String>[];
          final pasted = Completer<void>();
          final answers = Completer<void>();

          setUpAll(() async {
            world = await claudeAtRest(
              sessionBuilder,
              session: 's335-ahead',
              pasteHold: const Duration(milliseconds: 1500),
            );
            final terminals = world.chats.terminals;
            var box = '';
            // hc answers a send at rest once its wait for a turn ends, the
            // agent having taken nothing (docs/probes/s335-probe.txt): the
            // test lets it then.
            terminals.answeringSend = (terminal, text) async {
              box += text;
              terminals.screens[terminal] = claudeScreen(box);
              if (text == 'Fix the parser.') {
                pasted.complete();
                await answers.future;
                return;
              }
              submitted.add(box);
              box = '';
              terminals.screens[terminal] = claudeScreen(box);
            };
            terminals.onKeys = (terminal, keys) {
              if (keys.single != 'enter' || box.isEmpty) return;
              submitted.add(box);
              box = '';
              terminals.screens[terminal] = claudeScreen(box);
            };
          });

          group(
            'when you send it, then "Check the tests." before hc answers the first, its answer coming as hc\'s wait for a turn ends, Claude having taken nothing,',
            () {
              setUpAll(() async {
                final first = world.chats.agents.sendToChat(
                  world.agent.chatId,
                  'Fix the parser.',
                  sendId: 'app-15',
                );
                await pasted.future;
                final second = world.chats.agents.sendToChat(
                  world.agent.chatId,
                  'Check the tests.',
                  sendId: 'app-16',
                );
                await until(
                  () => world.chats.agents.unansweredIn(world.agent.id) == 2,
                  what: 'the second waiting behind the first',
                );
                answers.complete();
                await Future.wait([first, second]);
              });

              test(
                'then Claude takes each alone, the first by an Enter pressed again before the second is typed.',
                () {
                  expect(submitted, ['Fix the parser.', 'Check the tests.']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest, whose messages of yours hold its lane for 1.5 s at most, and whose box still holds "Fix the parser.", sent with the id app-8, which said Not sent,',
        () {
          late AtRest world;
          late int before;

          setUpAll(() async {
            world = await claudeAtRest(
              sessionBuilder,
              session: 's335-behind',
              pasteHold: const Duration(milliseconds: 1500),
            );
            final terminals = world.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
            };
            await world.chats.agents.sendToChat(
              world.agent.chatId,
              'Fix the parser.',
              sendId: 'app-8',
            );
            await fateOnce(world.chats, 'app-8', SendFateKind.none);
            before = typedAndPressed(world).length;
          });

          group('when you send "Check the tests." with the id app-9,', () {
            late Object? refusal;

            setUpAll(() async {
              refusal = await world.chats.agents
                  .sendToChat(
                    world.agent.chatId,
                    'Check the tests.',
                    sendId: 'app-9',
                  )
                  .then<Object?>((_) => null, onError: (Object error) => error);
            });

            test(
              'then it is refused, as Claude\'s box still holds the first.',
              () {
                expect(
                  switch (refusal) {
                    AgentException(:final kind, :final message) => (
                      kind,
                      message,
                    ),
                    _ => refusal,
                  },
                  (
                    AgentErrorKind.invalid,
                    'Claude\'s box still holds your message that wasn\'t '
                        'sent: send it again, or clear it in its terminal',
                  ),
                );
              },
            );

            test('then nothing is typed or pressed for it.', () {
              expect(typedAndPressed(world).skip(before), isEmpty);
            });
          });
        },
      );

      group(
        'Given a Claude chat at rest, whose messages of yours hold its lane for 1.5 s at most, whose "Fix the parser.", sent with the id app-31, said Not sent and was cleared from its box, and whose box holds "Check the tests.", sent after it with app-32, which said Not sent too,',
        () {
          late AtRest world;
          late int before;

          setUpAll(() async {
            world = await claudeAtRest(
              sessionBuilder,
              session: 's660-two-left',
              pasteHold: const Duration(milliseconds: 1500),
            );
            final terminals = world.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
            };
            await world.chats.agents.sendToChat(
              world.agent.chatId,
              'Fix the parser.',
              sendId: 'app-31',
            );
            await fateOnce(world.chats, 'app-31', SendFateKind.none);
            terminals.screens[world.agent.id] = claudeScreen('');
            await world.chats.agents.sendToChat(
              world.agent.chatId,
              'Check the tests.',
              sendId: 'app-32',
            );
            await fateOnce(world.chats, 'app-32', SendFateKind.none);
            before = typedAndPressed(world).length;
          });

          group(
            'when you send the first again with app-31, then "Review the results." with app-33,',
            () {
              late List<Object?> refusals;

              setUpAll(() async {
                Future<Object?> refusalOf(String text, String sendId) => world
                    .chats
                    .agents
                    .sendToChat(world.agent.chatId, text, sendId: sendId)
                    .then<Object?>(
                      (_) => null,
                      onError: (Object error) => error,
                    );
                refusals = [
                  await refusalOf('Fix the parser.', 'app-31'),
                  await refusalOf('Review the results.', 'app-33'),
                ];
              });

              test(
                'then both are refused, as Claude\'s box still holds the second (S660).',
                () {
                  const behind = (
                    AgentErrorKind.invalid,
                    'Claude\'s box still holds your message that wasn\'t '
                        'sent: send it again, or clear it in its terminal',
                  );
                  expect(
                    [
                      for (final refusal in refusals)
                        switch (refusal) {
                          AgentException(:final kind, :final message) => (
                            kind,
                            message,
                          ),
                          _ => refusal,
                        },
                    ],
                    [behind, behind],
                  );
                },
              );

              test('then nothing is typed or pressed for them (S660).', () {
                expect(typedAndPressed(world).skip(before), isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest, whose messages of yours hold its lane for 1.5 s at most, whose box still holds "Fix the parser.", which said Not sent,',
        () {
          late AtRest world;
          late String left;
          late int before;
          var worlds = 0;

          setUp(() async {
            // An id is taken once, whatever chat it goes to.
            left = 'app-41-${++worlds}';
            world = await claudeAtRest(
              sessionBuilder,
              session: 's660-no-screen',
              pasteHold: const Duration(milliseconds: 1500),
            );
            world.chats.terminals.answeringSend = (terminal, text) {
              world.chats.terminals.screens[terminal] = claudeScreen(text);
            };
            await leftInItsBox(world, 'Fix the parser.', left);
            before = typedAndPressed(world).length;
          });

          test(
            'when hc gives no screen and takes no words, you send "Review the results." with the id app-43, and again once hc is back, '
            'then nothing is typed after the message its box holds (S660).',
            () async {
              coreAway(world);
              final away = await refusalOf(
                world,
                'Review the results.',
                'app-43',
              );
              coreBack(world);
              final back = await refusalOf(
                world,
                'Review the results.',
                'app-43',
              );

              expect(
                (away?.kind, back?.kind),
                (AgentErrorKind.failed, AgentErrorKind.invalid),
              );
              expect(typedAndPressed(world).skip(before), isEmpty);
            },
          );

          test(
            'when hc drops its connection as it reads the screen for "Review the results.", sent with the id app-44, and you send it again once hc is back, '
            'then nothing is typed after the message its box holds (S660).',
            () async {
              world.chats.terminals.onRead = (_) =>
                  world.chats.core.subscribers.single.drop();
              final away = await refusalOf(
                world,
                'Review the results.',
                'app-44',
              );
              coreBack(world);
              await until(
                () => world.chats.agents.gateway.connected,
                what: 'hc back',
              );
              final back = await refusalOf(
                world,
                'Review the results.',
                'app-44',
              );

              expect(
                (away?.kind, back?.kind),
                (AgentErrorKind.unavailable, AgentErrorKind.invalid),
              );
              expect(typedAndPressed(world).skip(before), isEmpty);
            },
          );

          test(
            'when hc gives no screen but takes words, you send the one in its box again with its id, and again once hc is back, '
            'then it takes Enter alone, never typed after itself (S660).',
            () async {
              world.chats.terminals.onRead = (_) =>
                  throw FakeHcError('unavailable', 'no screen yet');
              final away = await refusalOf(world, 'Fix the parser.', left);
              coreBack(world);
              final back = await refusalOf(world, 'Fix the parser.', left);
              await until(
                () => typedAndPressed(world).length > before,
                what: 'its Enter',
              );

              expect((away?.kind, back), (AgentErrorKind.failed, null));
              expect(
                typedAndPressed(world).skip(before),
                everyElement('keys enter'),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest, whose messages of yours hold its lane for 1.5 s at most, whose "Fix the parser.", sent with the id app-51, said Not sent and was cleared from its box, and whose box holds "Check the tests.", sent after it with app-52, which said Not sent too,',
        () {
          late AtRest world;
          late int before;

          setUpAll(() async {
            world = await claudeAtRest(
              sessionBuilder,
              session: 's660-two-left-away',
              pasteHold: const Duration(milliseconds: 1500),
            );
            final terminals = world.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
            };
            await leftInItsBox(world, 'Fix the parser.', 'app-51');
            terminals.screens[world.agent.id] = claudeScreen('');
            await leftInItsBox(world, 'Check the tests.', 'app-52');
            before = typedAndPressed(world).length;
          });

          test(
            'when hc gives no screen and takes no words, you send the first again with app-51, then "Review the results." with app-53 once hc is back, '
            'then nothing is typed after the second, which its box still holds (S660).',
            () async {
              coreAway(world);
              final away = await refusalOf(world, 'Fix the parser.', 'app-51');
              coreBack(world);
              final back = await refusalOf(
                world,
                'Review the results.',
                'app-53',
              );

              expect(
                (away?.kind, back?.kind),
                (AgentErrorKind.failed, AgentErrorKind.invalid),
              );
              expect(typedAndPressed(world).skip(before), isEmpty);
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest, whose messages of yours hold its lane for 3 s at most, and whose agent holds what is typed in its box, taking no Enter,',
        () {
          late AtRest world;
          final submitted = <String>[];

          setUpAll(() async {
            world = await claudeAtRest(
              sessionBuilder,
              session: 's335-watched',
              pasteHold: const Duration(seconds: 3),
            );
            final terminals = world.chats.terminals;
            var box = '';
            terminals.answeringSend = (terminal, text) {
              box += text;
              terminals.screens[terminal] = claudeScreen(box);
              submitted.add(box);
            };
          });

          group(
            'when you send "Fix the parser." with the id app-17, and "Check the tests." with the id app-18 while it is still watched,',
            () {
              late Object? refusal;

              setUpAll(() async {
                await world.chats.agents.sendToChat(
                  world.agent.chatId,
                  'Fix the parser.',
                  sendId: 'app-17',
                );
                refusal = await world.chats.agents
                    .sendToChat(
                      world.agent.chatId,
                      'Check the tests.',
                      sendId: 'app-18',
                    )
                    .then<Object?>(
                      (_) => null,
                      onError: (Object error) => error,
                    );
              });

              test(
                'then the second is refused, as the first was left in Claude\'s box meanwhile.',
                () {
                  expect(
                    switch (refusal) {
                      AgentException(:final kind, :final message) => (
                        kind,
                        message,
                      ),
                      _ => refusal,
                    },
                    (
                      AgentErrorKind.invalid,
                      'Claude\'s box still holds your message that wasn\'t '
                          'sent: send it again, or clear it in its terminal',
                    ),
                  );
                },
              );

              test('then only the first is ever pasted.', () {
                expect(submitted, ['Fix the parser.']);
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent hadn\'t reported yet as you sent "Fix the parser." with the id app-19, "Check the tests." with app-20, "Review the results." with app-23 and "Summarize the changes." with app-24, all waiting for it, whose messages of yours hold its lane for 1.5 s at most, and whose agent holds what is typed in its box, taking no Enter,',
        () {
          late ChatWorld chats;
          late AgentView agent;

          setUpAll(() async {
            chats = await ChatWorld.start(
              sessionBuilder,
              pasteHold: const Duration(milliseconds: 1500),
            );
            agent = await chats.launch();
            await chats.recordFor(agent, const [], session: 's335-held-two');
            final terminals = chats.terminals;
            terminals.refuseSend = 'unavailable';
            await chats.agents.sendToChat(
              agent.chatId,
              'Fix the parser.',
              sendId: 'app-19',
            );
            await chats.agents.sendToChat(
              agent.chatId,
              'Check the tests.',
              sendId: 'app-20',
            );
            await chats.agents.sendToChat(
              agent.chatId,
              'Review the results.',
              sendId: 'app-23',
            );
            await chats.agents.sendToChat(
              agent.chatId,
              'Summarize the changes.',
              sendId: 'app-24',
            );
            terminals.refuseSend = null;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
            };
          });

          group('when its agent reports ready, and once only,', () {
            late List<SendFate> after;
            late int refused;

            setUpAll(() async {
              refused = chats.typedInto(agent.id).length;
              chats.terminals.status(agent.id, 'idle');
              await fateOnce(chats, 'app-19', SendFateKind.none);
              after = [
                for (final id in ['app-20', 'app-23', 'app-24'])
                  await fateOnce(chats, id, SendFateKind.refused),
              ];
            });

            test(
              'then the three after the first are refused, as the first was left in Claude\'s box.',
              () {
                expect(
                  [for (final fate in after) (fate.kind, fate.reason)],
                  List.filled(3, (
                    SendFateKind.refused,
                    'Claude\'s box still holds your message that wasn\'t '
                        'sent: send it again, or clear it in its terminal',
                  )),
                );
              },
            );

            test('then only the first is typed into it.', () {
              expect(chats.typedInto(agent.id).skip(refused), [
                'Fix the parser.',
              ]);
            });
          });
        },
      );

      group(
        'Given a Claude chat at rest, whose messages of yours hold its lane for 1.5 s at most, whose box still holds "Fix the parser.", sent with the id app-21, which said Not sent, and whose server restarted since, its agent running on,',
        () {
          late ChatWorld after;
          late AgentView agent;
          late int before;

          setUpAll(() async {
            final world = await claudeAtRest(
              sessionBuilder,
              session: 's335-restart',
              pasteHold: const Duration(milliseconds: 1500),
            );
            agent = world.agent;
            final terminals = world.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
            };
            await world.chats.agents.sendToChat(
              agent.chatId,
              'Fix the parser.',
              sendId: 'app-21',
            );
            await fateOnce(world.chats, 'app-21', SendFateKind.none);
            await world.chats.close();
            after = await ChatWorld.start(
              sessionBuilder,
              core: world.chats.core,
              terminals: terminals,
            );
            await until(
              () => after.list.caughtUp(agent.chatId),
              what: 'the chat caught up',
            );
            before = after.typedInto(agent.id).length;
          });

          group('when you send "Check the tests." with the id app-22,', () {
            late Object? refusal;

            setUpAll(() async {
              refusal = await after.agents
                  .sendToChat(
                    agent.chatId,
                    'Check the tests.',
                    sendId: 'app-22',
                  )
                  .then<Object?>((_) => null, onError: (Object error) => error);
            });

            test(
              'then it is refused, as Claude\'s box still holds the first.',
              () {
                expect(
                  switch (refusal) {
                    AgentException(:final kind, :final message) => (
                      kind,
                      message,
                    ),
                    _ => refusal,
                  },
                  (
                    AgentErrorKind.invalid,
                    'Claude\'s box still holds your message that wasn\'t '
                        'sent: send it again, or clear it in its terminal',
                  ),
                );
              },
            );

            test('then nothing is typed for it.', () {
              expect(after.typedInto(agent.id).skip(before), isEmpty);
            });
          });
        },
      );

      group(
        'Given a Claude chat at rest, whose messages of yours hold its lane for 1.5 s at most, whose "Fix the parser.", sent with the id app-10, said Not sent, and whose box was emptied since, its agent now taking what is typed,',
        () {
          late AtRest world;
          late int before;

          setUpAll(() async {
            world = await claudeAtRest(
              sessionBuilder,
              session: 's335-cleared',
              pasteHold: const Duration(milliseconds: 1500),
            );
            final terminals = world.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
            };
            await world.chats.agents.sendToChat(
              world.agent.chatId,
              'Fix the parser.',
              sendId: 'app-10',
            );
            await fateOnce(world.chats, 'app-10', SendFateKind.none);
            terminals.screens[world.agent.id] = claudeScreen('');
            terminals.answeringSend = (terminal, text) async {
              await writeLines(world.path, [
                claudePrompt('line-11', text, DateTime.now()),
              ]);
            };
            before = typedAndPressed(world).length;
          });

          test(
            'when you send "Check the tests." with the id app-11, '
            'then it is typed.',
            () async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                'Check the tests.',
                sendId: 'app-11',
              );

              expect(typedAndPressed(world).skip(before), [
                'send Check the tests.',
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest, whose messages of yours hold its lane for 1.5 s at most, and whose box still holds "Fix the parser.", sent with the id app-12, which said Not sent,',
        () {
          late AtRest world;

          setUpAll(() async {
            world = await claudeAtRest(
              sessionBuilder,
              session: 's335-late',
              pasteHold: const Duration(milliseconds: 1500),
            );
            final terminals = world.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
            };
            await world.chats.agents.sendToChat(
              world.agent.chatId,
              'Fix the parser.',
              sendId: 'app-12',
            );
            await fateOnce(world.chats, 'app-12', SendFateKind.none);
          });

          group(
            'when its agent writes its line, as you press its Enter in its terminal, and the app sends it again with app-12,',
            () {
              late SendFate fate;
              late int before;

              setUpAll(() async {
                world.chats.terminals.screens[world.agent.id] = claudeScreen(
                  '',
                );
                await writeLines(world.path, [
                  claudePrompt('late-line', 'Fix the parser.', DateTime.now()),
                ]);
                fate = await fateOnce(
                  world.chats,
                  'app-12',
                  SendFateKind.typed,
                );
                before = typedAndPressed(world).length;
                await world.chats.agents.sendToChat(
                  world.agent.chatId,
                  'Fix the parser.',
                  sendId: 'app-12',
                );
              });

              test('then its fate is typed, as that line.', () {
                expect(
                  (fate.kind, fate.chatItemId),
                  (SendFateKind.typed, 'late-line'),
                );
              });

              test('then the send again types or presses nothing.', () {
                expect(typedAndPressed(world).skip(before), isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent hadn\'t reported yet as you sent "Fix the parser." with the id app-7, which waits for it, whose messages of yours hold its lane for 1.5 s at most, and whose agent holds what is typed in its box, taking no Enter,',
        () {
          late ChatWorld chats;
          late AgentView agent;

          setUpAll(() async {
            chats = await ChatWorld.start(
              sessionBuilder,
              pasteHold: const Duration(milliseconds: 1500),
            );
            agent = await chats.launch();
            await chats.recordFor(agent, const [], session: 's335-held');
            final terminals = chats.terminals;
            terminals.refuseSend = 'unavailable';
            await chats.agents.sendToChat(
              agent.chatId,
              'Fix the parser.',
              sendId: 'app-7',
            );
            terminals.refuseSend = null;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
            };
          });

          group('when its agent reports ready,', () {
            late SendFate waited;
            late SendFate fate;
            late int refused;

            setUpAll(() async {
              refused = chats.typedInto(agent.id).length;
              waited = await chats.agents.sendOnce.fateOf('app-7');
              chats.terminals.status(agent.id, 'idle');
              fate = await fateOnce(chats, 'app-7', SendFateKind.none);
            });

            test('then the message that waited is typed into it once.', () {
              expect(chats.typedInto(agent.id).skip(refused), [
                'Fix the parser.',
              ]);
            });

            test(
              'then its fate goes from saved, as it waited, to none, so the app says Not sent.',
              () {
                expect(
                  (waited.kind, fate.kind),
                  (
                    SendFateKind.saved,
                    SendFateKind.none,
                  ),
                );
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat at rest, whose messages of yours hold its lane for 1.5 s at most, whose box still holds "Fix the parser.", sent with the id app-5, which said Not sent, and whose agent now takes an Enter,',
        () {
          late AtRest world;
          late int before;

          setUpAll(() async {
            world = await claudeAtRest(
              sessionBuilder,
              session: 's335-press',
              pasteHold: const Duration(milliseconds: 1500),
            );
            final terminals = world.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
            };
            await world.chats.agents.sendToChat(
              world.agent.chatId,
              'Fix the parser.',
              sendId: 'app-5',
            );
            await fateOnce(world.chats, 'app-5', SendFateKind.none);
            terminals.onKeys = (terminal, keys) async {
              if (keys.single != 'enter') return;
              terminals.screens[terminal] = claudeScreen('');
              await writeLines(world.path, [
                claudePrompt('line-5', 'Fix the parser.', DateTime.now()),
              ]);
            };
            before = typedAndPressed(world).length;
          });

          group('when you send it again with app-5,', () {
            late SendFate fate;

            setUpAll(() async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                'Fix the parser.',
                sendId: 'app-5',
              );
              fate = await fateOnce(world.chats, 'app-5', SendFateKind.typed);
            });

            test('then Enter alone is pressed, nothing typed.', () {
              expect(typedAndPressed(world).skip(before), ['keys enter']);
            });

            test('then its fate is typed, as its agent\'s line.', () {
              expect(
                (fate.kind, fate.chatItemId),
                (SendFateKind.typed, 'line-5'),
              );
            });
          });
        },
      );

      group(
        'Given a Claude chat at rest, whose messages of yours hold its lane for 1.5 s at most, whose "Fix the parser.", sent with the id app-6, said Not sent, its screen read first as it was typed answering only once another read came, as on a machine too slow to read it within the hold, and whose box was emptied since, its agent now taking what is typed,',
        () {
          late AtRest world;
          late int before;

          setUpAll(() async {
            world = await claudeAtRest(
              sessionBuilder,
              session: 's335-retype',
              pasteHold: const Duration(milliseconds: 1500),
            );
            final terminals = world.chats.terminals;
            // The first read once it's typed answers as the next one comes
            // (L504).
            Completer<void>? firstRead;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
              terminals.answeringRead = (_) {
                if (firstRead case final first?) {
                  if (!first.isCompleted) first.complete();
                  return null;
                }
                return (firstRead = Completer<void>()).future;
              };
            };
            addTearDown(() {
              if (firstRead case final first? when !first.isCompleted) {
                first.complete();
              }
            });
            await world.chats.agents.sendToChat(
              world.agent.chatId,
              'Fix the parser.',
              sendId: 'app-6',
            );
            await fateOnce(world.chats, 'app-6', SendFateKind.none);
            terminals.answeringRead = null;
            terminals.screens[world.agent.id] = claudeScreen('');
            terminals.answeringSend = (terminal, text) async {
              await writeLines(world.path, [
                claudePrompt('line-6', 'Fix the parser.', DateTime.now()),
              ]);
            };
            before = typedAndPressed(world).length;
          });

          group('when you send it again with app-6,', () {
            late SendFate fate;

            setUpAll(() async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                'Fix the parser.',
                sendId: 'app-6',
              );
              fate = await fateOnce(world.chats, 'app-6', SendFateKind.typed);
            });

            test('then it is typed again as a first.', () {
              expect(typedAndPressed(world).skip(before), [
                'send Fix the parser.',
              ]);
            });

            test('then its fate is typed, as its agent\'s line.', () {
              expect(
                (fate.kind, fate.chatItemId),
                (SendFateKind.typed, 'line-6'),
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
