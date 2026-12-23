import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudeEnqueue;
import '../chats/support/sends.dart' show fateOnce, writeLines;
import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart' show hcHolds, until;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_chat.dart';
import 'support/pull_world.dart' show claudeScreen;

/// Whether [event], hc's for a terminal, tells its agent in [state].
bool inState(Map<String, Object?> event, String state) => switch (event) {
  {
    'type': 'status',
    'data': {'status': {'state': final Object? told}},
  } =>
    told == state,
  _ => false,
};

/// Whether [event] tells that its agent asks for a permission: hc's turn
/// moved on as it blocked, or, for Codex, which its hook asks for while it
/// works, that hook's ask.
bool asks(Map<String, Object?> event) => switch (event) {
  {'type': 'turn', 'data': {'state': 'blocked'}} => true,
  {'type': 'labels', 'data': {'labels': final Map labels}} => labels.keys.any(
    (label) => '$label'.startsWith('ruddr.ask.'),
  ),
  _ => false,
};

/// Plays what [chat]'s agent, its kit [kit]'s, told hc in its recorded turn
/// that asked for a permission, from after it was first [from], through its
/// ask (mechanics only).
void playItsAsk(AgentChat chat, String kit, {required String from}) =>
    Player(Kit.named(kit)).events(
      chat.chats.terminals,
      chat.agent.id,
      'events/permission.jsonl',
      after: (event) => inState(event, from),
      through: asks,
      transcript: chat.path,
      session: 'asks',
    );

/// Ruddr presses Enter again only on proof that the one before was lost
/// (S653), never because nothing has shown yet: an agent that took your
/// message may ask for a permission before its screen is drawn again, your
/// words still in its box there, and an Enter then answers Yes to it. The
/// agents tell hc what their kits recorded.
void main() {
  withServerpod(
    'A permission asked for as your message goes in',
    (sessionBuilder, _) {
      group(
        'Given a Claude chat at rest, whose messages of yours hold its lane for 1.5 s at most, and whose agent takes "Fix the parser." and asks for a permission, as recorded, its screen still showing the message in its box,',
        () {
          late AgentChat chat;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.claude,
              state: 'idle',
              session: 'asks',
              pasteHold: const Duration(milliseconds: 1500),
            );
            chat.chats.terminals.answeringSend = (terminal, text) {
              chat.chats.terminals.screens[terminal] = claudeScreen(text);
              playItsAsk(chat, 'claude', from: 'idle');
            };
          });

          group('when you send it with the id app-1,', () {
            late SendFate fate;

            setUpAll(() async {
              await chat.chats.agents.sendToChat(
                chat.agent.chatId,
                'Fix the parser.',
                sendId: 'app-1',
              );
              fate = await chat.chats.agents.sendOnce.fateOf('app-1');
            });

            test('then no Enter follows the one it went in with.', () {
              expect(chat.chats.core.typedAndPressed(chat.agent.id), [
                'send Fix the parser.',
              ]);
            });

            test('then it never says Not sent, as its turn began.', () {
              expect(fate.kind, SendFateKind.saved);
            });
          });
        },
      );

      group(
        'Given a Claude chat at rest, whose messages of yours hold its lane for 1.5 s at most, whose core saw no turn begin on "Fix the parser.", and whose agent asks for a permission, as recorded, just as its screen, still showing the message in its box, is read,',
        () {
          late AgentChat chat;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.claude,
              state: 'idle',
              session: 'asks',
              pasteHold: const Duration(milliseconds: 1500),
            );
            final terminals = chat.chats.terminals;
            var asked = false;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
              terminals.onRead = (_) {
                if (asked) return;
                asked = true;
                playItsAsk(chat, 'claude', from: 'idle');
              };
            };
          });

          test(
            'when you send it with the id app-2, '
            'then no Enter follows the one it went in with.',
            () async {
              await chat.chats.agents.sendToChat(
                chat.agent.chatId,
                'Fix the parser.',
                sendId: 'app-2',
              );
              await chat.chats.agents.sendOnce.fateOf('app-2');

              expect(chat.chats.core.typedAndPressed(chat.agent.id), [
                'send Fix the parser.',
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest, whose messages of yours hold its lane for 1.5 s at most, whose core saw no turn begin on "Fix the parser." in time, and whose agent begins it just as its screen, still showing the message in its box, is read,',
        () {
          late AgentChat chat;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.claude,
              state: 'idle',
              session: 'late',
              pasteHold: const Duration(milliseconds: 1500),
            );
            final terminals = chat.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
              terminals.onRead = (_) => terminals.status(terminal, 'working');
            };
          });

          test(
            'when you send it with the id app-17, '
            'then no Enter follows the one it went in with.',
            () async {
              await chat.chats.agents.sendToChat(
                chat.agent.chatId,
                'Fix the parser.',
                sendId: 'app-17',
              );
              await chat.chats.agents.sendOnce.fateOf('app-17');

              expect(chat.chats.core.typedAndPressed(chat.agent.id), [
                'send Fix the parser.',
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest, whose messages of yours hold its lane for 3 s at most, and whose agent drops the Enter of "Fix the parser." and begins a turn of its own, drawing the message in its box again and again,',
        () {
          late AgentChat chat;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.claude,
              state: 'idle',
              session: 'own-turn',
              pasteHold: const Duration(seconds: 3),
            );
            final terminals = chat.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
              terminals.drawing[terminal] = 0;
              terminals.status(terminal, 'working');
            };
          });

          group('when you send it with the id app-3,', () {
            late SendFate fate;

            setUpAll(() async {
              await chat.chats.agents.sendToChat(
                chat.agent.chatId,
                'Fix the parser.',
                sendId: 'app-3',
              );
              fate = await chat.chats.agents.sendOnce.fateOf('app-3');
            });

            test('then no Enter follows the one it went in with.', () {
              expect(chat.chats.core.typedAndPressed(chat.agent.id), [
                'send Fix the parser.',
              ]);
            });

            test('then its fate is none, so the app says Not sent.', () {
              expect(fate.kind, SendFateKind.none);
            });
          });
        },
      );

      group(
        'Given a Claude chat at work, whose messages of yours hold its lane for 1.5 s at most, and whose agent takes "Fix the parser." and asks for a permission, as recorded, its screen still showing the message in its box,',
        () {
          late AgentChat chat;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.claude,
              state: 'working',
              session: 'asks',
              pasteHold: const Duration(milliseconds: 1500),
            );
            chat.chats.terminals.answeringSend = (terminal, text) {
              chat.chats.terminals.screens[terminal] = claudeScreen(text);
              playItsAsk(chat, 'claude', from: 'working');
            };
          });

          test(
            'when you send it with the id app-4, '
            'then no Enter follows the one it went in with.',
            () async {
              await chat.chats.agents.sendToChat(
                chat.agent.chatId,
                'Fix the parser.',
                sendId: 'app-4',
              );
              await chat.chats.agents.sendOnce.fateOf('app-4');

              expect(chat.chats.core.typedAndPressed(chat.agent.id), [
                'send Fix the parser.',
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat at work, whose messages of yours hold its lane for 1.5 s at most, and whose screen, "Fix the parser." in its box, is never drawn again once it went in,',
        () {
          late AgentChat chat;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.claude,
              state: 'working',
              session: 'undrawn',
              pasteHold: const Duration(milliseconds: 1500),
            );
            chat.chats.terminals.answeringSend = (terminal, text) {
              chat.chats.terminals.screens[terminal] = claudeScreen(text);
            };
          });

          group('when you send it with the id app-5,', () {
            late SendFate fate;

            setUpAll(() async {
              await chat.chats.agents.sendToChat(
                chat.agent.chatId,
                'Fix the parser.',
                sendId: 'app-5',
              );
              fate = await chat.chats.agents.sendOnce.fateOf('app-5');
            });

            test('then no Enter follows the one it went in with.', () {
              expect(chat.chats.core.typedAndPressed(chat.agent.id), [
                'send Fix the parser.',
              ]);
            });

            test('then its fate is none, so the app says Not sent.', () {
              expect(fate.kind, SendFateKind.none);
            });
          });
        },
      );

      group(
        'Given a Claude chat at work, whose messages of yours hold its lane for 1.5 s at most, and whose agent draws its screen once more with "Fix the parser." in its box, as it may before it reads its keys,',
        () {
          late AgentChat chat;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.claude,
              state: 'working',
              session: 'once-more',
              pasteHold: const Duration(milliseconds: 1500),
            );
            final terminals = chat.chats.terminals;
            var reads = 0;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
              terminals.onRead = (_) {
                reads++;
                if (reads == 3) {
                  terminals.screens[terminal] =
                      '✻ Wandering… (9s)\n${claudeScreen(text)}';
                }
              };
            };
          });

          test(
            'when you send it with the id app-6, '
            'then no Enter follows the one it went in with.',
            () async {
              await chat.chats.agents.sendToChat(
                chat.agent.chatId,
                'Fix the parser.',
                sendId: 'app-6',
              );
              await chat.chats.agents.sendOnce.fateOf('app-6');

              expect(chat.chats.core.typedAndPressed(chat.agent.id), [
                'send Fix the parser.',
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat at work, whose agent drops the Enter of "Fix the parser.", drawing the message in its box again and again, and asks for a permission, as recorded, before its screen is first read,',
        () {
          late AgentChat chat;
          var reads = 0;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.claude,
              state: 'working',
              session: 'asks',
              pasteHold: const Duration(seconds: 30),
            );
            final terminals = chat.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(text);
              terminals.drawing[terminal] = 0;
              terminals.onRead = (_) => reads++;
              playItsAsk(chat, 'claude', from: 'working');
            };
            terminals.onKeys = (terminal, keys) async {
              terminals.screens[terminal] = claudeScreen('');
              await writeLines(chat.path, [
                claudeEnqueue('Fix the parser.', DateTime.now().toUtc()),
              ]);
            };
          });

          group(
            'when you send it with the id app-7, and its box is read six times,',
            () {
              late Future<bool> sending;
              late List<String> whileItAsks;

              setUpAll(() async {
                sending = chat.chats.agents.sendToChat(
                  chat.agent.chatId,
                  'Fix the parser.',
                  sendId: 'app-7',
                );
                // A key pressed ends the wait at once, for the then to read.
                await until(
                  () =>
                      reads >= 6 ||
                      chat.chats.core.typedAndPressed(chat.agent.id).length > 1,
                  what: 'six reads of its box',
                );
                whileItAsks = chat.chats.core.typedAndPressed(chat.agent.id);
              });

              test('then no Enter is pressed while it asks.', () {
                expect(whileItAsks, ['send Fix the parser.']);
              });

              group('and you answer it, so it works again,', () {
                late List<String> onceItWorks;

                setUpAll(() async {
                  chat.chats.terminals.status(chat.agent.id, 'working');
                  await sending;
                  await chat.chats.agents.sendOnce.fateOf('app-7');
                  onceItWorks = chat.chats.core.typedAndPressed(chat.agent.id);
                });

                test('then Enter is pressed again once.', () {
                  expect(onceItWorks, ['send Fix the parser.', 'keys enter']);
                });
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat at work, whose messages of yours hold its lane for 3 s at most, and whose agent, typed "1. Yes", draws its recorded permission, "❯ 1. Yes" first, over its box again and again before it tells hc of it,',
        () {
          late AgentChat chat;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.claude,
              state: 'working',
              session: 'dialog',
              pasteHold: const Duration(seconds: 3),
            );
            final terminals = chat.chats.terminals;
            terminals.answeringSend = (terminal, text) {
              Player(
                Kit.named('claude'),
              ).screen(terminals, terminal, 'screens/permission.json');
              terminals.drawing[terminal] = 0;
            };
          });

          test(
            'when you send it with the id app-8, '
            'then no Enter follows the one it went in with.',
            () async {
              await chat.chats.agents.sendToChat(
                chat.agent.chatId,
                '1. Yes',
                sendId: 'app-8',
              );
              await chat.chats.agents.sendOnce.fateOf('app-8');

              expect(chat.chats.core.typedAndPressed(chat.agent.id), [
                'send 1. Yes',
              ]);
            },
          );
        },
      );

      group(
        'Given a Codex chat at rest, whose agent takes "Fix the parser." and asks for a permission, as recorded, its screen still showing the message in its box,',
        () {
          late AgentChat chat;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.codex,
              state: 'idle',
              session: 'asks',
            );
            chat.chats.terminals.answeringSend = (terminal, text) {
              chat.chats.terminals.screens[terminal] = '› $text';
              playItsAsk(chat, 'codex', from: 'idle');
            };
          });

          test(
            'when you send it with the id app-9, '
            'then no Enter follows the one it went in with.',
            () async {
              await sendUntilItAsks(chat, 'Fix the parser.', sendId: 'app-9');

              expect(chat.chats.core.typedAndPressed(chat.agent.id), [
                'send Fix the parser.',
              ]);
            },
          );
        },
      );

      group(
        'Given a Codex chat at work, whose agent takes "Fix the parser." and asks for a permission, as recorded, its screen still showing the message in its box,',
        () {
          late AgentChat chat;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.codex,
              state: 'working',
              session: 'asks',
            );
            chat.chats.terminals.answeringSend = (terminal, text) {
              chat.chats.terminals.screens[terminal] = '› $text';
              playItsAsk(chat, 'codex', from: 'working');
            };
          });

          test(
            'when you send it with the id app-10, '
            'then no Enter follows the one it went in with.',
            () async {
              await sendUntilItAsks(chat, 'Fix the parser.', sendId: 'app-10');

              expect(chat.chats.core.typedAndPressed(chat.agent.id), [
                'send Fix the parser.',
              ]);
            },
          );
        },
      );

      group(
        'Given a Grok chat at rest, whose agent takes "Fix the parser." and asks for a permission, as recorded, its screen still showing the message in its box,',
        () {
          late AgentChat chat;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.grok,
              state: 'idle',
              session: 'asks',
            );
            chat.chats.terminals.answeringSend = (terminal, text) {
              chat.chats.terminals.screens[terminal] = '❯ $text';
              playItsAsk(chat, 'grok', from: 'idle');
            };
          });

          test(
            'when you send it with the id app-11, '
            'then no Enter follows the one it went in with.',
            () async {
              await sendUntilItAsks(chat, 'Fix the parser.', sendId: 'app-11');

              expect(chat.chats.core.typedAndPressed(chat.agent.id), [
                'send Fix the parser.',
              ]);
            },
          );
        },
      );

      group(
        'Given a Grok chat at work, whose agent takes "Fix the parser." and asks for a permission, as recorded, its screen still showing the message in its box,',
        () {
          late AgentChat chat;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.grok,
              state: 'working',
              session: 'asks',
            );
            chat.chats.terminals.answeringSend = (terminal, text) {
              chat.chats.terminals.screens[terminal] = '❯ $text';
              playItsAsk(chat, 'grok', from: 'working');
            };
          });

          test(
            'when you send it with the id app-12, '
            'then no Enter follows the one it went in with.',
            () async {
              await sendUntilItAsks(chat, 'Fix the parser.', sendId: 'app-12');

              expect(chat.chats.core.typedAndPressed(chat.agent.id), [
                'send Fix the parser.',
              ]);
            },
          );
        },
      );

      group(
        'Given an Antigravity chat at rest, whose agent takes "Fix the parser." and asks for a permission, as recorded, its screen still showing the message in its box,',
        () {
          late AgentChat chat;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.antigravity,
              state: 'idle',
              session: 'asks',
            );
            chat.chats.terminals.answeringSend = (terminal, text) {
              chat.chats.terminals.screens[terminal] = '> $text';
              playItsAsk(chat, 'antigravity', from: 'idle');
            };
          });

          test(
            'when you send it with the id app-13, '
            'then no Enter follows the one it went in with.',
            () async {
              await sendUntilItAsks(chat, 'Fix the parser.', sendId: 'app-13');

              expect(chat.chats.core.typedAndPressed(chat.agent.id), [
                'send Fix the parser.',
              ]);
            },
          );
        },
      );

      group(
        'Given an Antigravity chat at work, whose agent takes "Fix the parser." and asks for a permission, as recorded, its screen still showing the message in its box,',
        () {
          late AgentChat chat;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.antigravity,
              state: 'working',
              session: 'asks',
            );
            chat.chats.terminals.answeringSend = (terminal, text) {
              chat.chats.terminals.screens[terminal] = '> $text';
              playItsAsk(chat, 'antigravity', from: 'working');
            };
          });

          test(
            'when you send it with the id app-14, '
            'then no Enter follows the one it went in with.',
            () async {
              await sendUntilItAsks(chat, 'Fix the parser.', sendId: 'app-14');

              expect(chat.chats.core.typedAndPressed(chat.agent.id), [
                'send Fix the parser.',
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest, whose messages of yours hold its lane for 1.5 s at most, whose box still holds "Fix the parser.", sent with the id app-15, which said Not sent, and whose agent asks for a permission, as recorded, its screen not drawn since,',
        () {
          late AgentChat chat;
          late int before;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.claude,
              state: 'idle',
              session: 'asks',
              pasteHold: const Duration(milliseconds: 1500),
            );
            chat.chats.terminals.answeringSend = (terminal, text) {
              chat.chats.terminals.screens[terminal] = claudeScreen(text);
            };
            await chat.chats.agents.sendToChat(
              chat.agent.chatId,
              'Fix the parser.',
              sendId: 'app-15',
            );
            await fateOnce(chat.chats, 'app-15', SendFateKind.none);
            playItsAsk(chat, 'claude', from: 'idle');
            await itAsks(chat);
            before = chat.chats.core.typedAndPressed(chat.agent.id).length;
          });

          group('when you send it again,', () {
            late Object? refusal;
            late List<String> whileItAsks;

            setUpAll(() async {
              refusal = await chat.chats.agents
                  .sendToChat(
                    chat.agent.chatId,
                    'Fix the parser.',
                    sendId: 'app-15',
                  )
                  .then<Object?>((_) => null, onError: (Object error) => error);
              whileItAsks = chat.chats.core
                  .typedAndPressed(chat.agent.id)
                  .sublist(before);
            });

            test('then it is refused, as its agent is blocked.', () {
              expect(
                switch (refusal) {
                  AgentException(:final kind) => kind,
                  _ => refusal,
                },
                AgentErrorKind.blocked,
              );
            });

            test('then nothing is typed or pressed for it.', () {
              expect(whileItAsks, isEmpty);
            });

            group('and again once its agent rests,', () {
              late List<String> onceItRests;

              setUpAll(() async {
                chat.chats.terminals.status(chat.agent.id, 'done', turn: 2);
                await hcHolds(
                  chat.chats.agents.gateway,
                  address: chat.agent.id,
                  shows: (terminal) => terminal.status?.state == 'done',
                );
                chat.chats.terminals.onKeys = (terminal, keys) {
                  chat.chats.terminals.screens[terminal] = claudeScreen('');
                };
                await chat.chats.agents.sendToChat(
                  chat.agent.chatId,
                  'Fix the parser.',
                  sendId: 'app-15',
                );
                await chat.chats.agents.sendOnce.fateOf('app-15');
                onceItRests = chat.chats.core
                    .typedAndPressed(chat.agent.id)
                    .sublist(before);
              });

              test('then Enter alone is pressed, nothing typed.', () {
                expect(onceItRests, ['keys enter']);
              });
            });
          });
        },
      );

      group(
        'Given a Claude chat at work, whose messages of yours hold its lane for 1.5 s at most, and whose "Fix the parser.", sent with the id app-16, said Not sent, its screen still showing it in its box, never drawn again,',
        () {
          late AgentChat chat;
          late int before;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.claude,
              state: 'working',
              session: 'again-undrawn',
              pasteHold: const Duration(milliseconds: 1500),
            );
            chat.chats.terminals.answeringSend = (terminal, text) {
              chat.chats.terminals.screens[terminal] = claudeScreen(text);
            };
            await chat.chats.agents.sendToChat(
              chat.agent.chatId,
              'Fix the parser.',
              sendId: 'app-16',
            );
            await fateOnce(chat.chats, 'app-16', SendFateKind.none);
            before = chat.chats.core.typedAndPressed(chat.agent.id).length;
          });

          group('when you send it again with app-16,', () {
            late SendFate fate;

            setUpAll(() async {
              await chat.chats.agents.sendToChat(
                chat.agent.chatId,
                'Fix the parser.',
                sendId: 'app-16',
              );
              fate = await chat.chats.agents.sendOnce.fateOf('app-16');
            });

            test('then nothing is typed or pressed for it.', () {
              expect(
                chat.chats.core.typedAndPressed(chat.agent.id).skip(before),
                isEmpty,
              );
            });

            test('then its fate is none, so the app says Not sent.', () {
              expect(fate.kind, SendFateKind.none);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Waits until the server takes what [chat]'s agent asks, as recorded
/// (mechanics only).
Future<void> itAsks(AgentChat chat) => until(
  () =>
      chat.chats.agents.agents[chat.agent.id]!.status?.state ==
          AgentState.blocked ||
      chat.chats.agents.agents[chat.agent.id]!.pendingApprovals.isNotEmpty,
  what: 'its ask',
);

/// Sends [text] to [chat] with [sendId], and waits until its agent asks and
/// the server stopped watching the message go in, as it does at once for an
/// agent that keeps its Enter (mechanics only).
Future<void> sendUntilItAsks(
  AgentChat chat,
  String text, {
  required String sendId,
}) async {
  await chat.chats.agents.sendToChat(chat.agent.chatId, text, sendId: sendId);
  await itAsks(chat);
  await chat.chats.agents.sendOnce.fateOf(sendId);
}
