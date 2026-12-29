import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show BatchPhase;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/compaction_world.dart' show codexPrompt;
import '../chats/support/sends.dart' show fateOnce;
import '../hc/support/waits.dart' show hangAfter, hcHolds, until;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_boxes.dart';
import 'support/agent_chat.dart';
import 'support/fake_terminals.dart';
import 'support/pull_world.dart' show claudeScreen;

/// What the server types into an agent at work never answers a permission
/// its agent asks for meanwhile (S661): the words go in, the server looks
/// again, and Enter goes only on a clear look. Words whose agent asked by
/// then wait in its box, shown as what waits is, with what comes after
/// behind them, and their one Enter goes once that's answered.
void main() {
  /// The agent on [terminals] asks for a permission as the words [asking]
  /// come into its box, on turn 5.
  void asksAs(FakeTerminals terminals, String asking) {
    terminals.onPaste = (terminal, words) {
      if (words == asking) {
        terminals.status(terminal, 'blocked', kind: 'permission', turn: 5);
      }
    };
  }

  /// A Codex chat at work, its transcript labelled [session]: ready once
  /// before its turn, as an agent at work was, so what's held goes in from
  /// then on.
  Future<AgentChat> codexAtWork(
    TestSessionBuilder sessionBuilder, {
    required String session,
  }) async {
    final chat = await agentChat(
      sessionBuilder,
      AgentKind.codex,
      state: 'idle',
      session: session,
    );
    chat.chats.terminals.status(chat.agent.id, 'working');
    await chat.chats.agents.until(
      chat.agent.chatId,
      (record) => record.liveTerminal?.status.name == 'working',
      timeout: hangAfter,
    );
    return chat;
  }

  /// Each agent on [terminals] draws its [box] with the words typed into it,
  /// and an empty one once their Enter went.
  void draws(FakeTerminals terminals, String Function(String words) box) {
    terminals
      ..onPaste = (terminal, words) {
        terminals.screens[terminal] = box(words);
      }
      ..answeringSend = (terminal, _) {
        terminals.screens[terminal] = box('');
      };
  }

  /// The words of what chat [chatId] shows waiting, in order.
  List<String> waitingIn(ChatWorld chats, int chatId) => [
    for (final item in chats.agents.heldOf(chatId)) item.text!,
  ];

  /// What the server typed into [terminal], in order.
  List<String> typedInto(FakeTerminals terminals, String terminal) => [
    for (final each in terminals.typed)
      if (each.startsWith('$terminal ')) each,
  ];

  /// Waits until the server typed [count] times into its agents.
  Future<void> typedTimes(FakeTerminals terminals, int count) => until(
    () => terminals.typed.length >= count,
    what: '$count pastes and Enters',
  );

  /// Waits until what [chat] holds for its agent stands as [phase] says:
  /// collecting, held and never tried, or waiting, tried and refused.
  Future<void> batchIs(AgentChat chat, BatchPhase phase) async {
    final record = await chat.chats.agents.until(
      chat.agent.chatId,
      (record) => record.batches.any((batch) => batch.phase == phase),
      timeout: hangAfter,
    );
    if (record?.batches.every((batch) => batch.phase != phase) ?? true) {
      throw TimeoutException('waited for what is held to be ${phase.name}');
    }
  }

  withServerpod(
    'Words into an agent at work',
    (sessionBuilder, _) {
      group('Given a Codex chat at work,', () {
        late AgentChat chat;
        late FakeTerminals terminals;

        setUp(() async {
          chat = await codexAtWork(sessionBuilder, session: 's661-codex');
          terminals = chat.chats.terminals;
        });

        test(
          'when you send it "Fix the parser.", '
          'then its words go in, then its Enter, and it waits for nothing.',
          () async {
            final waits = await chat.chats.agents.sendToChat(
              chat.agent.chatId,
              'Fix the parser.',
            );

            expect(
              [waits, terminals.typed],
              [
                false,
                [
                  '${chat.agent.id} paste Fix the parser.',
                  '${chat.agent.id} enter',
                ],
              ],
            );
          },
        );

        test(
          'when you send it "First." and "Second." at once, '
          'then each goes in with its own Enter, never joined in its box.',
          () async {
            await Future.wait([
              chat.chats.agents.sendToChat(chat.agent.chatId, 'First.'),
              chat.chats.agents.sendToChat(chat.agent.chatId, 'Second.'),
            ]);

            expect(terminals.typed, [
              '${chat.agent.id} paste First.',
              '${chat.agent.id} enter',
              '${chat.agent.id} paste Second.',
              '${chat.agent.id} enter',
            ]);
          },
        );

        test(
          'when another agent, in the terminal t2, sends it "Done.", '
          'then its words go in as that agent\'s, as hc wraps them.',
          () async {
            final other = await chat.chats.launch(kind: AgentKind.codex);
            terminals.status(other.id, 'idle');
            await hcHolds(
              chat.chats.agents.gateway,
              address: other.id,
              shows: (terminal) => terminal.reported,
              what: 'the other agent\'s report',
            );

            await chat.chats.agents.sendToChat(
              chat.agent.chatId,
              'Done.',
              caller: other.id,
            );

            expect(
              terminals.typed.first,
              '${chat.agent.id} paste <hc from="t2">Done.</hc>',
            );
          },
        );
      });

      group(
        'Given a Codex chat at work, whose agent asks for a permission as the words "Fix the parser." come into its box,',
        () {
          late AgentChat chat;
          late FakeTerminals terminals;

          setUpAll(() async {
            chat = await codexAtWork(sessionBuilder, session: 's661-one-ask');
            terminals = chat.chats.terminals;
            asksAs(terminals, 'Fix the parser.');
          });

          group(
            'when you send it that with the id app-1, then "And its tests.",',
            () {
              late List<bool> waits;
              late SendFate fate;

              setUpAll(() async {
                waits = [
                  await chat.chats.agents.sendToChat(
                    chat.agent.chatId,
                    'Fix the parser.',
                    sendId: 'app-1',
                  ),
                  await chat.chats.agents.sendToChat(
                    chat.agent.chatId,
                    'And its tests.',
                  ),
                ];
                fate = await chat.chats.agents.sendOnce.fateOf('app-1');
              });

              test('then no Enter goes to its permission.', () {
                expect(terminals.typed, [
                  '${chat.agent.id} paste Fix the parser.',
                ]);
              });

              test(
                'then both show as waiting, the second behind the first.',
                () {
                  expect(
                    [waits, waitingIn(chat.chats, chat.agent.chatId)],
                    [
                      [true, true],
                      ['Fix the parser.', 'And its tests.'],
                    ],
                  );
                },
              );

              test('then the first is saved, never Not sent.', () {
                expect(fate.kind, SendFateKind.saved);
              });
            },
          );
        },
      );

      group(
        'Given a Codex chat at work, whose agent asks for a permission as the words "Fix the parser." come into its box,',
        () {
          late AgentChat chat;
          late FakeTerminals terminals;

          setUp(() async {
            chat = await codexAtWork(sessionBuilder, session: 's661-asks');
            terminals = chat.chats.terminals;
            asksAs(terminals, 'Fix the parser.');
          });

          group(
            'when you send it that, then "And its tests.", and the permission is allowed,',
            () {
              setUp(() async {
                await chat.chats.agents.sendToChat(
                  chat.agent.chatId,
                  'Fix the parser.',
                );
                await chat.chats.agents.sendToChat(
                  chat.agent.chatId,
                  'And its tests.',
                );
                terminals.status(chat.agent.id, 'working');
                await typedTimes(terminals, 4);
              });

              test(
                'then the first gets its Enter, and the second goes in after it, on its own.',
                () {
                  expect(terminals.typed, [
                    '${chat.agent.id} paste Fix the parser.',
                    '${chat.agent.id} enter',
                    '${chat.agent.id} paste And its tests.',
                    '${chat.agent.id} enter',
                  ]);
                },
              );
            },
          );

          test(
            'when you send it that, and its turn is stopped with the permission unanswered, '
            'then the message gets its Enter, and goes in as its next turn\'s.',
            () async {
              await chat.chats.agents.sendToChat(
                chat.agent.chatId,
                'Fix the parser.',
              );

              terminals.status(chat.agent.id, 'idle', turn: 6);
              await typedTimes(terminals, 2);

              expect(terminals.typed, [
                '${chat.agent.id} paste Fix the parser.',
                '${chat.agent.id} enter',
              ]);
            },
          );

          test(
            'when you send it that, the permission is allowed, and its transcript shows it taken at a time 2.4 s before you sent it, as after a clock\'s step back, '
            'then your chat shows it waiting no more.',
            () async {
              final sentAt = DateTime.now();
              await chat.chats.agents.sendToChat(
                chat.agent.chatId,
                'Fix the parser.',
              );
              terminals.status(chat.agent.id, 'working');
              await typedTimes(terminals, 2);

              await File(chat.path).writeAsString(
                '${codexPrompt(
                  'prompt-1',
                  'Fix the parser.',
                  sentAt.subtract(const Duration(milliseconds: 2400)),
                )}\n',
                mode: FileMode.append,
              );
              await until(
                () => waitingIn(chat.chats, chat.agent.chatId).isEmpty,
                what: 'the message known by its line',
              );

              expect(waitingIn(chat.chats, chat.agent.chatId), isEmpty);
            },
          );

          test(
            'when you send it that, and cancel it as it waits, '
            'then that\'s refused, as its words are in its agent\'s box.',
            () async {
              await chat.chats.agents.sendToChat(
                chat.agent.chatId,
                'Fix the parser.',
              );
              final waiting = chat.chats.agents
                  .heldOf(chat.agent.chatId)
                  .single;

              await expectLater(
                chat.chats.agents.cancelHeld(chat.agent.chatId, waiting.id),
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
            'when you send it that, the server restarts as it waits, and the permission is then allowed, '
            'then the next server presses its Enter, and types it no second time.',
            () async {
              await chat.chats.agents.sendToChat(
                chat.agent.chatId,
                'Fix the parser.',
              );
              await chat.chats.close();
              final after = await ChatWorld.start(
                sessionBuilder,
                core: chat.chats.core,
                terminals: terminals,
              );

              final waiting = waitingIn(after, chat.agent.chatId);
              terminals.status(chat.agent.id, 'working');
              await typedTimes(terminals, 2);

              expect(
                [waiting, terminals.typed],
                [
                  ['Fix the parser.'],
                  [
                    '${chat.agent.id} paste Fix the parser.',
                    '${chat.agent.id} enter',
                  ],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Codex chat at work, whose agent asks for a permission as the server\'s note "Main moved." comes into its box, and its chat knows,',
        () {
          late AgentChat chat;
          late FakeTerminals terminals;
          late Future<bool> note;

          setUp(() async {
            chat = await codexAtWork(sessionBuilder, session: 's661-note');
            terminals = chat.chats.terminals;
            asksAs(terminals, 'Main moved.');
            note = chat.chats.agents.typeFor(chat.agent.chatId, 'Main moved.');
            // It fails as its server stops, for a test that leaves it there.
            note.ignore();
            await chat.chats.agents.until(
              chat.agent.chatId,
              (record) => record.liveTerminal?.status.name == 'blocked',
              timeout: hangAfter,
            );
          });

          test(
            'when you send it "Fix the parser.", '
            'then yours shows as waiting at once, untyped.',
            () async {
              final waits = await chat.chats.agents
                  .sendToChat(chat.agent.chatId, 'Fix the parser.')
                  .timeout(hangAfter);

              expect(
                [
                  waits,
                  waitingIn(chat.chats, chat.agent.chatId),
                  terminals.typed,
                ],
                [
                  true,
                  ['Fix the parser.'],
                  ['${chat.agent.id} paste Main moved.'],
                ],
              );
            },
          );

          test(
            'when you send it "Fix the parser.", held untried, and the permission is allowed, '
            'then the note gets its Enter, and yours goes in after it, once.',
            () async {
              await chat.chats.agents
                  .sendToChat(chat.agent.chatId, 'Fix the parser.')
                  .timeout(hangAfter);
              await batchIs(chat, BatchPhase.collecting);
              terminals.status(chat.agent.id, 'working');
              await note;
              await typedTimes(terminals, 4);

              expect(terminals.typed, [
                '${chat.agent.id} paste Main moved.',
                '${chat.agent.id} enter',
                '${chat.agent.id} paste Fix the parser.',
                '${chat.agent.id} enter',
              ]);
            },
          );
        },
      );

      group(
        'Given a Codex chat at work, whose agent asks for a permission as the server\'s note "Main moved." comes into its box, hc\'s word of it still on its way to its chat,',
        () {
          late AgentChat chat;
          late FakeTerminals terminals;
          late Future<bool> note;

          setUp(() async {
            chat = await codexAtWork(sessionBuilder, session: 's796-note');
            terminals = chat.chats.terminals
              ..onPaste = (terminal, words) {
                if (words == 'Main moved.') {
                  chat.chats.terminals.statusUntold(
                    terminal,
                    'blocked',
                    kind: 'permission',
                  );
                }
              };
            note = chat.chats.agents.typeFor(chat.agent.chatId, 'Main moved.');
            note.ignore();
            await typedTimes(terminals, 1);
          });

          test(
            'when you send it "Fix the parser.", tried and refused behind the note, and the permission is told, then allowed, '
            'then the note gets its Enter, and yours goes in after it, once.',
            () async {
              await chat.chats.agents
                  .sendToChat(chat.agent.chatId, 'Fix the parser.')
                  .timeout(hangAfter);
              // Only the note's Enter lets it go in now, short of its agent's
              // next rest.
              await batchIs(chat, BatchPhase.waiting);
              terminals
                ..status(chat.agent.id, 'blocked', kind: 'permission')
                ..status(chat.agent.id, 'working');
              await note;
              await typedTimes(terminals, 4);

              expect(terminals.typed, [
                '${chat.agent.id} paste Main moved.',
                '${chat.agent.id} enter',
                '${chat.agent.id} paste Fix the parser.',
                '${chat.agent.id} enter',
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat at work, its box drawing what\'s typed into it, and no permission asked,',
        () {
          late AgentChat chat;
          late FakeTerminals terminals;

          setUp(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.claude,
              state: 'working',
              session: 's661-claude-box',
              pasteHold: const Duration(seconds: 1),
            );
            terminals = chat.chats.terminals;
            draws(terminals, claudeScreen);
          });

          test(
            'when you send it "Yes, go ahead.", '
            'then its Enter goes, and it waits for nothing.',
            () async {
              final waits = await chat.chats.agents
                  .sendToChat(chat.agent.chatId, 'Yes, go ahead.')
                  .timeout(hangAfter);

              expect(
                [waits, terminals.typed],
                [
                  false,
                  [
                    '${chat.agent.id} paste Yes, go ahead.',
                    '${chat.agent.id} enter',
                  ],
                ],
              );
            },
          );

          test(
            'when you send it two lines, the second "Yes to the first.", '
            'then its Enter goes, and it waits for nothing.',
            () async {
              final waits = await chat.chats.agents
                  .sendToChat(
                    chat.agent.chatId,
                    'Two things:\nYes to the first.',
                  )
                  .timeout(hangAfter);

              expect(
                [waits, terminals.typed.last],
                [
                  false,
                  '${chat.agent.id} enter',
                ],
              );
            },
          );
        },
      );

      test(
        'Given an Antigravity chat at work, its box drawing what\'s typed into it, and no permission asked, '
        'when you send it "1. Yes, keep it", as its dialog numbers its own, '
        'then its Enter goes, and it waits for nothing.',
        () async {
          final chat = await agentChat(
            sessionBuilder,
            AgentKind.antigravity,
            state: 'working',
            session: 's661-antigravity-box',
          );
          final terminals = chat.chats.terminals;
          draws(terminals, antigravityScreen);

          final waits = await chat.chats.agents
              .sendToChat(chat.agent.chatId, '1. Yes, keep it')
              .timeout(hangAfter);

          expect(
            [waits, terminals.typed.last],
            [
              false,
              '${chat.agent.id} enter',
            ],
          );
        },
      );

      test(
        'Given a Grok chat at work, its box drawing what\'s typed into it, and no permission asked, '
        'when you send it two lines, the second "3 (●) Yes", as its dialog draws its own, '
        'then its Enter goes, and it waits for nothing.',
        () async {
          final chat = await agentChat(
            sessionBuilder,
            AgentKind.grok,
            state: 'working',
            session: 's661-grok-box',
          );
          final terminals = chat.chats.terminals;
          draws(terminals, grokScreen);

          final waits = await chat.chats.agents
              .sendToChat(chat.agent.chatId, 'I chose:\n3 (●) Yes')
              .timeout(hangAfter);

          expect(
            [waits, terminals.typed.last],
            [
              false,
              '${chat.agent.id} enter',
            ],
          );
        },
      );

      group(
        'Given a Claude chat at work that keeps its messages\' lane for 1 s at most, whose agent asks for a permission as the words "Fix the parser." come into its box, its screen showing them there,',
        () {
          late AgentChat chat;
          late FakeTerminals terminals;

          setUp(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.claude,
              state: 'working',
              session: 's661-claude-line',
              pasteHold: const Duration(seconds: 1),
            );
            terminals = chat.chats.terminals;
            terminals.onPaste = (terminal, words) {
              terminals.screens[terminal] = claudeScreen(words);
              if (words == 'Fix the parser.') {
                terminals.status(terminal, 'blocked', kind: 'permission');
              }
            };
          });

          test(
            'when you send it that and "And its tests." at once, '
            'then both show as waiting, the second behind the first.',
            () async {
              final waits = await Future.wait([
                chat.chats.agents.sendToChat(
                  chat.agent.chatId,
                  'Fix the parser.',
                ),
                chat.chats.agents.sendToChat(
                  chat.agent.chatId,
                  'And its tests.',
                ),
              ]).timeout(hangAfter);

              expect(
                [waits, waitingIn(chat.chats, chat.agent.chatId)],
                [
                  [true, true],
                  ['Fix the parser.', 'And its tests.'],
                ],
              );
            },
          );

          test(
            'when you send it that with the id app-4, the permission is allowed, and every Enter after it is lost, '
            'then it says Not sent, and shows as waiting no more.',
            () async {
              await chat.chats.agents.sendToChat(
                chat.agent.chatId,
                'Fix the parser.',
                sendId: 'app-4',
              );
              terminals.status(chat.agent.id, 'working');
              await fateOnce(chat.chats, 'app-4', SendFateKind.none);

              expect(waitingIn(chat.chats, chat.agent.chatId), isEmpty);
            },
          );

          test(
            'when you send it that with the id app-5, the permission is allowed, every Enter after it is lost, and you send "And its tests." with the id app-6, '
            'then the second is refused, and never joins the first in its box.',
            () async {
              await chat.chats.agents.sendToChat(
                chat.agent.chatId,
                'Fix the parser.',
                sendId: 'app-5',
              );
              terminals.status(chat.agent.id, 'working');
              await typedTimes(terminals, 2);
              // Refused at once, or later as what's held is.
              chat.chats.agents
                  .sendToChat(
                    chat.agent.chatId,
                    'And its tests.',
                    sendId: 'app-6',
                  )
                  .ignore();
              await fateOnce(chat.chats, 'app-5', SendFateKind.none);
              await fateOnce(chat.chats, 'app-6', SendFateKind.refused);

              expect(
                typedInto(terminals, chat.agent.id),
                isNot(contains('${chat.agent.id} paste And its tests.')),
              );
            },
          );
        },
      );

      group(
        'Given two Claude chats whose messages of yours hold their lane for 1 s at most, '
        'and one of them at work, whose agent asks for a permission as the words "Fix the parser." come into its box, its screen showing them there, '
        'and the other at rest, whose agent keeps "Look." in its box, every Enter lost,',
        () {
          late AgentChat chat;
          late AgentView atRest;
          late FakeTerminals terminals;

          setUpAll(() async {
            chat = await agentChat(
              sessionBuilder,
              AgentKind.claude,
              state: 'working',
              session: 's661-claude',
              pasteHold: const Duration(seconds: 1),
            );
            terminals = chat.chats.terminals;
            terminals.onPaste = (terminal, words) {
              terminals.screens[terminal] = claudeScreen(words);
              terminals.status(terminal, 'blocked', kind: 'permission');
            };
            atRest = await chat.chats.launch(kind: AgentKind.claude);
            await chat.chats.recordFor(
              atRest,
              const [],
              session: 's661-at-rest',
            );
            terminals.status(atRest.id, 'idle');
            terminals.answeringSend = (terminal, text) {
              terminals.screens[terminal] = claudeScreen(
                terminal == atRest.id ? text : '',
              );
            };
            await chat.chats.agents.until(
              atRest.chatId,
              (record) => record.liveTerminal?.status.name == 'idle',
              timeout: hangAfter,
            );
          });

          group(
            'when you send the first that with the id app-2, then the second "Look." with the id app-3, '
            'and the permission is allowed once the second says Not sent, its hold passed,',
            () {
              late List<String> before;

              setUpAll(() async {
                await chat.chats.agents.sendToChat(
                  chat.agent.chatId,
                  'Fix the parser.',
                  sendId: 'app-2',
                );
                await chat.chats.agents.sendToChat(
                  atRest.chatId,
                  'Look.',
                  sendId: 'app-3',
                );
                await fateOnce(chat.chats, 'app-3', SendFateKind.none);
                before = typedInto(terminals, chat.agent.id);
                terminals.status(chat.agent.id, 'working');
                await until(
                  () => typedInto(terminals, chat.agent.id).length > 1,
                  what: 'its Enter',
                );
              });

              test('then nothing was pressed while it waited.', () {
                expect(before, ['${chat.agent.id} paste Fix the parser.']);
              });

              test('then its one Enter went in after, and no other.', () {
                expect(typedInto(terminals, chat.agent.id), [
                  '${chat.agent.id} paste Fix the parser.',
                  '${chat.agent.id} enter',
                ]);
              });

              test('then it never says Not sent.', () async {
                expect(
                  (await chat.chats.agents.sendOnce.fateOf('app-2')).kind,
                  isNot(SendFateKind.none),
                );
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
