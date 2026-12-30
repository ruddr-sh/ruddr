import 'dart:async';
import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/chats/chat_models.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart' show writeIn;
import '../hc/support/waits.dart' show until, untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/link_lines.dart' show claudeOutput, claudeToolUse;
import 'support/model_world.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// Where Try it opens: options A and B.
const tryIt =
    '# Where does Try it open?\n'
    '## A. An overlay with its own instance {rec}\n'
    '## B. In the App tab';

/// Your message "Plan the parser." and its reply "Planned.", at 09:00.
final planned = [
  claudePrompt('p1', 'Plan the parser.', DateTime.utc(2026, 11, 20, 9)),
  claudeReply(
    'r1',
    'Planned.',
    DateTime.utc(2026, 11, 20, 9, 1),
    tokens: 1000,
  ),
];

/// Every chat not archived as it stands, one stream per device (S154;
/// chats.watchModels): `listed` first, then each chat's model, its current
/// turn with its lead, the decisions and pages its cards and lines hold as
/// they stand, its draft, map, state and threads, each part not read with
/// its turn coming after it (chat-open/p1 A); then only what changes,
/// never before its chat's model. An archived chat leaves it, its
/// model read alone (chat.model), and a server started again tells the
/// same models.
void main() {
  withServerpod('The chats\' models', (sessionBuilder, _) {
    /// Your message "Plan the parser.", its agent's call of Bash, the
    /// call's [output], and its reply "Tested.", as Claude records them.
    List<String> bashWith(String output) => [
      planned.first,
      claudeToolUse('call-1', 'Bash', {
        'command': 'make test',
      }, DateTime.utc(2026, 11, 20, 9, 1)),
      claudeOutput('o1', 'call-1', output, DateTime.utc(2026, 11, 20, 9, 2)),
      claudeReply(
        'r1',
        'Tested.',
        DateTime.utc(2026, 11, 20, 9, 3),
        tokens: 1000,
      ),
    ];

    /// Opens [caller]'s decision on [topic] of [kind], written as
    /// [markdown], waiting on you when [waits], and returns its row's id.
    Future<int> openDecision(
      ModelWorld world,
      Teammate caller, {
      required String topic,
      required DecisionKind kind,
      required bool waits,
      required String markdown,
    }) async {
      await world.world.decisions.open(
        caller.token,
        topic: topic,
        kind: kind,
        waits: waits,
        markdown: markdown,
      );
      return (await world.world.rowsOf(caller)).single.id!;
    }

    /// The question of [decision]'s latest version.
    String questionOf(ChatDecision decision) =>
        decision.version.blocks.firstWhere((block) => block.id == 'q').text;

    group(
      'Given a chat whose record holds your message "Plan the parser." and its reply "Planned.", '
      'its decision shell/p1 "Where does the live app\'s window go?" opened after them, waiting on you, '
      'and your draft "Docked, I think.",',
      () {
        late ModelWorld world;
        late Teammate chat;
        late int decisionId;

        setUpAll(() async {
          world = await ModelWorld.start(
            sessionBuilder,
            now: () => DateTime.utc(2026, 11, 20, 9, 2),
          );
          chat = await world.chatWith('app', planned, last: 'Planned.');
          decisionId = await openDecision(
            world,
            chat,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: window,
          );
          await world.chats.agents.setDraft(chat.chatId, 'Docked, I think.');
        });

        group('when a device opens the models\' stream,', () {
          late ModelStream stream;
          late ChatModel model;

          setUpAll(() async {
            stream = world.watch();
            model = await stream.modelOf(chat.chatId);
          });

          test('then it tells listed first, naming the chat.', () {
            expect(stream.events.first.kind, ChatModelEventKind.listed);
            expect(stream.events.first.chatIds, contains(chat.chatId));
          });

          test(
            'then the chat\'s model holds its turn: your message, its reply, then the decision\'s card, with the lead of the chat\'s start, your turn ended, no run open, and no history above it.',
            () {
              expect(
                [for (final item in model.turn.items) (item.id, item.kind)],
                [
                  ('p1', ChatItemKind.userText),
                  ('r1', ChatItemKind.assistantText),
                  ('decision:$decisionId', ChatItemKind.decisionCard),
                ],
              );
              expect(
                model.turn.lead?.toJson(),
                ChatPageLead(
                  yours: true,
                  turnEnded: true,
                  yourCalls: [],
                  runAt: 0,
                ).toJson(),
              );
              expect(model.turn.before, isNull);
            },
          );

          test(
            'then its decisions hold shell/p1 as it stands: waiting on you, its question asked.',
            () {
              expect(
                [
                  for (final decision in model.decisions)
                    (
                      decision.decision.id,
                      decision.decision.state,
                      decision.decision.waitsOn,
                      questionOf(decision),
                    ),
                ],
                [
                  (
                    decisionId,
                    DecisionState.waiting,
                    DecisionWaitsOn.you,
                    "Where does the live app's window go?",
                  ),
                ],
              );
            },
          );

          test('then its draft is "Docked, I think.".', () {
            expect(model.draft.text, 'Docked, I think.');
          });

          test('then nothing of the chat comes before its model.', () {
            expect(
              stream.events
                  .firstWhere((event) => event.chatId == chat.chatId)
                  .kind,
              ChatModelEventKind.model,
            );
          });
        });
      },
    );

    group(
      'Given a device\'s stream holding the model of a chat whose decision shell/p1 waits on you,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late int decisionId;
        late ModelStream stream;

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder);
          chat = await world.chatWith('app', planned, last: 'Planned.');
          decisionId = await openDecision(
            world,
            chat,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: window,
          );
          stream = world.watch();
          await stream.modelOf(chat.chatId);
        });

        group('when its agent settles it on A,', () {
          late List<ChatModelEvent> told;

          setUpAll(() async {
            await world.world.decisions.settle(chat.token, 'shell/p1', ['A']);
            await stream.until(
              (_) => stream
                  .after(chat.chatId)
                  .any(
                    (event) =>
                        event.decision?.decision.state == DecisionState.settled,
                  ),
              what: 'the decision settled',
            );
            told = [
              for (final event in stream.after(chat.chatId))
                if (event.kind == ChatModelEventKind.decision) event,
            ];
          });

          test(
            'then the stream tells shell/p1 settled on A, its question with it.',
            () {
              final settled = told.last.decision!;
              expect(
                [
                  settled.decision.id,
                  settled.decision.state,
                  [for (final option in settled.decision.chosen!) option.id],
                  questionOf(settled),
                ],
                [
                  decisionId,
                  DecisionState.settled,
                  ['A'],
                  "Where does the live app's window go?",
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a device\'s stream holding the model of a chat whose draft is empty,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late ModelStream stream;
        late ChatModel model;

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder);
          chat = await world.chatWith('app', planned, last: 'Planned.');
          stream = world.watch();
          model = await stream.modelOf(chat.chatId);
        });

        group('when your draft "From the phone." is set on another device,', () {
          late List<ChatDraft> drafts;

          setUpAll(() async {
            await world.chats.agents.setDraft(chat.chatId, 'From the phone.');
            await stream.until(
              (_) => stream
                  .after(chat.chatId)
                  .any((event) => event.kind == ChatModelEventKind.draft),
              what: 'the draft',
            );
            drafts = [
              for (final event in stream.after(chat.chatId)) ?event.draft,
            ];
          });

          test(
            'then the stream tells the draft "From the phone.", one version on.',
            () {
              expect(
                [for (final draft in drafts) (draft.text, draft.version)],
                [('From the phone.', model.draft.version + 1)],
              );
            },
          );
        });
      },
    );

    group(
      'Given a device\'s stream holding the model of a chat whose record holds your message "Plan the parser.", its agent working,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late String path;
        late ModelStream stream;

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder);
          chat = await world.chatWith('app', [
            planned.first,
          ], last: 'Plan the parser.');
          path = (await world.chats.transcripts.transcriptsOf(
            chat.chatId,
          )).last.path;
          world.chats.terminals.status(chat.agent.id, 'working');
          stream = world.watch();
          await stream.modelOf(chat.chatId);
        });

        group(
          'when its agent writes its reply "Planned.", then "Tested.",',
          () {
            late List<String> told;

            setUpAll(() async {
              await appendLines(path, [
                planned.last,
                claudeReply(
                  'r2',
                  'Tested.',
                  DateTime.utc(2026, 11, 20, 9, 2),
                  tokens: 1100,
                ),
              ]);
              await stream.until(
                (_) => stream
                    .after(chat.chatId)
                    .any(
                      (event) =>
                          event.items?.any((item) => item.id == 'r2') ?? false,
                    ),
                what: 'the reply "Tested."',
              );
              told = [
                for (final event in stream.after(chat.chatId))
                  for (final item in event.items ?? const <ChatItem>[]) item.id,
              ];
            });

            test(
              'then the stream tells each line once, in order, after the chat\'s model.',
              () {
                expect(told, ['r1', 'r2']);
              },
            );
          },
        );
      },
    );

    group(
      'Given a chat whose record holds your message "Plan the parser.", its agent working, and its state\'s block plan at "Planned", '
      'a device\'s stream building its model, held as it reads the chat\'s recorded lines,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late String path;
        late ModelStream stream;
        final reading = Completer<void>();
        final release = Completer<void>();
        var holding = false;

        setUpAll(() async {
          world = await ModelWorld.start(
            sessionBuilder,
            recordedLinesWait: (_) async {
              if (!holding) return;
              if (!reading.isCompleted) reading.complete();
              await release.future;
            },
          );
          chat = await world.chatWith('app', [
            planned.first,
          ], last: 'Plan the parser.');
          path = (await world.chats.transcripts.transcriptsOf(
            chat.chatId,
          )).last.path;
          world.chats.terminals.status(chat.agent.id, 'working');
          await world.state.set(
            chat.token,
            'plan',
            title: 'Parser work',
            markdown: 'Planned',
          );
          holding = true;
          stream = world.watch();
          await untilDone(
            reading.future,
            'the read of the chat\'s recorded lines',
          );
        });

        group(
          'when its agent writes its reply "Planned." and plan\'s lines "Designed" then "Implemented", and the read goes on,',
          () {
            late ChatModel model;
            late List<String> after;

            setUpAll(() async {
              await appendLines(path, [planned.last]);
              await until(
                () =>
                    world.chats.list.rowOf(chat.chatId)?.latestMessage ==
                    'Planned.',
                what: 'the rail to read the reply',
              );
              await world.state.set(chat.token, 'plan', markdown: 'Designed');
              await world.state.set(
                chat.token,
                'plan',
                markdown: 'Implemented',
              );
              release.complete();
              model = await stream.modelOf(chat.chatId);
              // A draft set now comes after all that came as it was built.
              await world.chats.agents.setDraft(chat.chatId, 'After.');
              await stream.until(
                (_) => stream
                    .after(chat.chatId)
                    .any((event) => event.draft?.text == 'After.'),
                what: 'the draft "After."',
              );
              // Its map, read beside its turn, comes again as it grew.
              after = [
                for (final event in stream.after(chat.chatId))
                  if (event.kind != ChatModelEventKind.map)
                    switch (event) {
                      ChatModelEvent(:final stateChange?) =>
                        '${event.kind.name} '
                            '${stateChange.block?.lines.firstOrNull?.text}',
                      ChatModelEvent(:final draft?) =>
                        '${event.kind.name} ${draft.text}',
                      _ => event.kind.name,
                    },
              ];
            });

            test(
              'then the model holds the reply, and plan at "Planned", its state read as its build began, beside its turn (S352).',
              () {
                expect(
                  [
                    [for (final item in model.turn.items) item.id],
                    [
                      for (final block in model.state.blocks)
                        for (final line in block.lines) line.text,
                    ],
                  ],
                  [
                    ['p1', 'r1'],
                    ['Planned'],
                  ],
                );
              },
            );

            test(
              'then the stream tells plan\'s "Designed" and "Implemented" once each after it, never the reply again, then the draft set after, beside its map.',
              () {
                expect(after, [
                  'state Designed',
                  'state Implemented',
                  'draft After.',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a device\'s stream holding the model of a chat whose agent is idle, its screen reading "Waiting for an answer",',
      () {
        late ModelWorld world;
        late Teammate chat;
        late ModelStream stream;

        // Each when moves the agent: each has a world of its own.
        setUp(() async {
          world = await ModelWorld.start(sessionBuilder);
          chat = await world.chatWith('app', planned, last: 'Planned.');
          world.chats.terminals.status(chat.agent.id, 'idle');
          world.chats.terminals.screens[chat.agent.id] =
              'Waiting for an answer';
          stream = world.watch();
          await stream.modelOf(chat.chatId);
        });

        List<String?> screensAfter() => [
          for (final event in stream.after(chat.chatId))
            if (event.kind == ChatModelEventKind.screen) event.screenText,
        ];

        group(
          'when its agent blocks on a question as the screen\'s read is held, goes idle, the read goes on, '
          'and it blocks on a second question, its screen reading "Second question",',
          () {
            late List<String?> screens;

            setUp(() async {
              final reading = Completer<void>();
              final release = Completer<void>();
              world.chats.terminals.answeringRead = (_) {
                if (!reading.isCompleted) reading.complete();
                return release.future;
              };
              world.chats.terminals.status(
                chat.agent.id,
                'blocked',
                kind: 'question',
              );
              await untilDone(reading.future, 'the read of its screen');
              world.chats.terminals.status(chat.agent.id, 'idle');
              await stream.until(
                (_) => screensAfter().isNotEmpty,
                what: 'the screen gone',
              );
              release.complete();
              // A chat's screen reads one at a time: the second question's
              // comes after the held one's answer.
              world.chats.terminals.screens[chat.agent.id] = 'Second question';
              world.chats.terminals.status(
                chat.agent.id,
                'blocked',
                kind: 'input',
              );
              await stream.until(
                (_) => screensAfter().contains('Second question'),
                what: 'the screen "Second question"',
              );
              screens = screensAfter();
            });

            test(
              'then the stream tells the screen gone, then "Second question", never the held read\'s "Waiting for an answer".',
              () {
                expect(screens, [null, 'Second question']);
              },
            );
          },
        );

        group(
          'when its agent\'s own dialog has its card, its hook asks after all, and then gives up,',
          () {
            late List<String?> screens;

            setUp(() async {
              final terminals = world.chats.terminals;
              terminals.status(chat.agent.id, 'blocked', kind: 'permission');
              await stream.until(
                (_) => screensAfter().length == 1,
                what: 'the dialog\'s screen',
              );
              terminals.label(chat.agent.id, {
                'ruddr.ask.a1p1': jsonEncode({'tool': 'Bash', 'what': 'ls'}),
              });
              await stream.until(
                (_) => screensAfter().length == 2,
                what: 'the screen gone with the dialog',
              );
              terminals.label(chat.agent.id, {
                'ruddr.ack.a1p1': 'expired',
                'ruddr.ask.a1p1': '',
              });
              await stream.until(
                (_) => screensAfter().length == 3,
                what: 'the screen of the dialog that asks again',
              );
              screens = screensAfter();
            });

            test(
              'then the stream tells the dialog\'s screen, gone as the hook asks, and told again as it gives up.',
              () {
                expect(screens, [
                  'Waiting for an answer',
                  null,
                  'Waiting for an answer',
                ]);
              },
            );
          },
        );

        group(
          'when its agent blocks on a question as the screen\'s read is held, blocks on an input while it\'s held, '
          'goes idle, and the read goes on,',
          () {
            late List<String?> screens;

            setUp(() async {
              final reading = Completer<void>();
              final release = Completer<void>();
              world.chats.terminals.answeringRead = (_) {
                if (!reading.isCompleted) reading.complete();
                return release.future;
              };
              world.chats.terminals.status(
                chat.agent.id,
                'blocked',
                kind: 'question',
              );
              await untilDone(reading.future, 'the read of its screen');
              world.chats.terminals.status(
                chat.agent.id,
                'blocked',
                kind: 'input',
              );
              world.chats.terminals.status(chat.agent.id, 'idle');
              await stream.until(
                (_) => screensAfter().isNotEmpty,
                what: 'the screen gone',
              );
              release.complete();
              // The input's read waited for the held one, and tells its
              // own word once that one's answer came.
              await stream.until(
                (_) => screensAfter().length == 2,
                what: 'the input\'s read told',
              );
              screens = screensAfter();
            });

            test(
              'then the stream tells the screen gone, and the read that waited tells it gone again.',
              () {
                expect(screens, [null, null]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a paused chat whose record holds your message "Plan the parser." and its reply "Planned.", its decision shell/p1 waiting on you, your draft "Docked, I think." and its pause\'s line, '
      'and the model a device\'s stream told of it,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late ChatModel told;

        setUpAll(() async {
          world = await ModelWorld.start(
            sessionBuilder,
            now: () => DateTime.utc(2026, 11, 20, 9, 2),
          );
          chat = await world.chatWith('app', planned, last: 'Planned.');
          await openDecision(
            world,
            chat,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: window,
          );
          await world.chats.agents.setDraft(chat.chatId, 'Docked, I think.');
          // Paused, its archive only marks it: its pause's line is in the
          // model told (S168). The line is recorded after the record stands
          // paused, so the model is read once the chat's lines hold it, as
          // a model reads them (S247).
          await world.rests(chat);
          await world.chats.agents.ask(chat.chatId, const m.Pause());
          await until(
            () => world.chats.agents
                .pauseLinesOf(chat.chatId)
                .any((line) => line.kind == ChatItemKind.paused),
            what: 'its pause\'s line',
          );
          told = await world.watch().modelOf(chat.chatId);
        });

        group('when the chat is archived, and a device reads its model,', () {
          late ChatModel read;

          setUpAll(() async {
            await world.chats.agents.ask(chat.chatId, const m.Archive());
            read = await world.models.model(chat.chatId);
          });

          test('then it is the model the stream told.', () {
            expect(jsonEncode(read.toJson()), jsonEncode(told.toJson()));
          });
        });

        group(
          'when a device reads the model of a chat the server doesn\'t have,',
          () {
            late Object? refusal;

            setUpAll(() async {
              refusal = await world.models
                  .model(chat.chatId + 1000)
                  .then<Object?>((_) => null, onError: (Object error) => error);
            });

            test('then the read is refused as not found.', () {
              expect(
                (refusal as AgentException?)?.kind,
                AgentErrorKind.notFound,
              );
            });
          },
        );
      },
    );

    group(
      'Given a device\'s stream holding the models of two chats at rest, A and B,',
      () {
        late ModelWorld world;
        late Teammate a;
        late Teammate b;
        late ModelStream stream;

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder);
          a = await world.chatWith('a', planned, last: 'Planned.');
          b = await world.chatWith('b', planned, last: 'Planned.');
          await world.rests(a);
          await world.rests(b);
          stream = world.watch();
          await stream.modelOf(a.chatId);
          await stream.modelOf(b.chatId);
        });

        group('when A is archived, and a device opens the stream then,', () {
          late ModelStream later;

          setUpAll(() async {
            await world.chats.agents.ask(a.chatId, const m.Archive());
            await stream.until(
              (_) => stream
                  .after(a.chatId)
                  .any((event) => event.kind == ChatModelEventKind.gone),
              what: 'A gone',
            );
            later = world.watch();
            await later.modelOf(b.chatId);
          });

          test('then the first stream tells A gone after its model.', () {
            expect(
              [for (final event in stream.after(a.chatId)) event.kind],
              [ChatModelEventKind.gone],
            );
          });

          test('then the stream opened after lists B, and not A.', () {
            final listed = later.events.first.chatIds!;
            expect(
              [listed.contains(a.chatId), listed.contains(b.chatId)],
              [false, true],
            );
          });
        });
      },
    );

    group(
      'Given a chat whose record holds your message "Plan the parser." and its reply "Planned.", '
      'its decision shell/p1 waiting on you, your draft "Docked, I think.", '
      'and the model a device\'s stream told of it, the server stopped,',
      () {
        late ModelWorld first;
        late Teammate chat;
        late ChatModel before;

        setUpAll(() async {
          first = await ModelWorld.start(
            sessionBuilder,
            now: () => DateTime.utc(2026, 11, 20, 9, 2),
          );
          chat = await first.chatWith('app', planned, last: 'Planned.');
          await openDecision(
            first,
            chat,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: window,
          );
          await first.chats.agents.setDraft(chat.chatId, 'Docked, I think.');
          before = await first.watch().modelOf(chat.chatId);
          await first.close();
        });

        group(
          'when the server starts again on the same hc, rows and data, and a device opens the stream,',
          () {
            late ChatModel after;

            setUpAll(() async {
              final again = await ModelWorld.start(
                sessionBuilder,
                after: first,
                now: () => DateTime.utc(2026, 11, 20, 9, 2),
              );
              after = await again.watch().modelOf(chat.chatId);
            });

            test('then the chat\'s model is the one told before.', () {
              expect(
                jsonEncode(after.toJson()),
                jsonEncode(before.toJson()),
              );
            });
          },
        );
      },
    );

    group(
      'Given a chat whose record holds its call of Bash and the call\'s output of 8,000 characters, more than its page holds,',
      () {
        late ModelWorld world;
        late Teammate chat;
        final output = List.generate(8000, (index) => '${index % 10}').join();

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder);
          chat = await world.chatWith(
            'app',
            bashWith(output),
            last: 'Tested.',
          );
        });

        group(
          'when a device opens the models\' stream, and reads the output whole by the place its model gives it,',
          () {
            late ChatItem sent;
            late ChatItem whole;

            setUpAll(() async {
              final model = await world.watch().modelOf(chat.chatId);
              sent = model.turn.items.singleWhere(
                (item) => item.kind == ChatItemKind.toolResult,
              );
              whole = await world.models.item(chat.chatId, sent.wholeAt!);
            });

            test(
              'then the model\'s output holds no text, as the app reads no line of it, its whole length 8,000 (S615).',
              () {
                expect((sent.text, sent.wholeLength), (null, 8000));
              },
            );

            test(
              'then the output read whole holds all 8,000, cut nowhere.',
              () {
                expect(
                  (whole.text, whole.truncated, whole.wholeLength),
                  (output, false, null),
                );
              },
            );
          },
        );

        test(
          'when a message it never held is asked for by its id, '
          'then it is refused as not found.',
          () async {
            final asked = world.models.message(chat.chatId, 'none-such');

            await expectLater(
              asked,
              throwsA(
                isA<AgentException>()
                    .having(
                      (error) => error.kind,
                      'kind',
                      AgentErrorKind.notFound,
                    )
                    .having(
                      (error) => error.message,
                      'message',
                      'no message none-such in chat ${chat.chatId}',
                    ),
              ),
            );
          },
        );
      },
    );

    group(
      'Given a device\'s model of a chat whose record holds its call of Bash and the call\'s output of 8,000 characters, '
      'then 65 MiB of its records that draw nothing written after them,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late ChatItem sent;
        final output = List.generate(8000, (index) => '${index % 10}').join();

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder);
          chat = await world.chatWith(
            'app',
            bashWith(output),
            last: 'Tested.',
          );
          final model = await world.watch().modelOf(chat.chatId);
          sent = model.turn.items.singleWhere(
            (item) => item.kind == ChatItemKind.toolResult,
          );
          final path = (await world.chats.transcripts.transcriptsOf(
            chat.chatId,
          )).last.path;
          final padding = 'x' * (1024 * 1024);
          await appendLines(path, [
            for (var mib = 0; mib < 65; mib++)
              jsonEncode({'type': 'padding', 'text': padding}),
          ]);
        });

        group(
          'when the device reads the output whole by the place its model gave it,',
          () {
            late ChatItem whole;

            setUpAll(() async {
              whole = await world.models.item(chat.chatId, sent.wholeAt!);
            });

            test('then the output read holds all 8,000.', () {
              expect(whole.text, output);
            });
          },
        );
      },
    );

    group(
      'Given a device\'s model of a chat whose record holds its call of Bash and the call\'s output of 8,000 characters, '
      'the server stopped,',
      () {
        late ModelWorld first;
        late Teammate chat;
        late ChatItem sent;
        final output = List.generate(8000, (index) => '${index % 10}').join();

        setUpAll(() async {
          first = await ModelWorld.start(sessionBuilder);
          chat = await first.chatWith(
            'app',
            bashWith(output),
            last: 'Tested.',
          );
          final model = await first.watch().modelOf(chat.chatId);
          sent = model.turn.items.singleWhere(
            (item) => item.kind == ChatItemKind.toolResult,
          );
          await first.close();
        });

        group(
          'when the server starts again on the same hc, rows and data, '
          'and the device reads the output whole by the place its model gave it,',
          () {
            late ChatItem whole;

            setUpAll(() async {
              final again = await ModelWorld.start(
                sessionBuilder,
                after: first,
              );
              whole = await again.models.item(chat.chatId, sent.wholeAt!);
            });

            test('then the output read holds all 8,000.', () {
              expect(whole.text, output);
            });
          },
        );
      },
    );

    group(
      'Given chats A and B, each whose record holds its call of Bash and the call\'s output of 8,000 characters, '
      'and a device\'s models of both,',
      () {
        late ModelWorld world;
        late Teammate a;
        late Teammate b;
        late ChatItem sentOfA;
        final output = List.generate(8000, (index) => '${index % 10}').join();

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder);
          a = await world.chatWith('a', bashWith(output), last: 'Tested.');
          b = await world.chatWith('b', bashWith(output), last: 'Tested.');
          final stream = world.watch();
          sentOfA = (await stream.modelOf(a.chatId)).turn.items.singleWhere(
            (item) => item.kind == ChatItemKind.toolResult,
          );
          await stream.modelOf(b.chatId);
        });

        group(
          'when the device reads chat B\'s output by the place chat A\'s model gives A\'s,',
          () {
            late Object? refusal;

            setUpAll(() async {
              refusal = await world.models
                  .item(b.chatId, sentOfA.wholeAt!)
                  .then<Object?>((_) => null, onError: (Object error) => error);
            });

            test('then the read is refused as invalid.', () {
              expect(
                (refusal as AgentException?)?.kind,
                AgentErrorKind.invalid,
              );
            });
          },
        );

        group(
          'when the device reads chat A\'s output by a place the server never wrote,',
          () {
            late Object? refusal;

            setUpAll(() async {
              refusal = await world.models
                  .item(a.chatId, 'nowhere')
                  .then<Object?>((_) => null, onError: (Object error) => error);
            });

            test('then the read is refused as invalid.', () {
              expect(
                (refusal as AgentException?)?.kind,
                AgentErrorKind.invalid,
              );
            });
          },
        );
      },
    );

    group(
      'Given a chat whose record holds your message "Plan the parser." and its reply "Planned.", '
      'its decision shell/p1 opened after them and settled on A, then three more messages of yours and their replies, '
      'its pages two items long,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late int decisionId;

        setUpAll(() async {
          var now = DateTime.utc(2026, 11, 20, 9, 2);
          world = await ModelWorld.start(
            sessionBuilder,
            now: () => now,
            // Windows of a line or so, so that each page holds two items.
            pager: (adapter) => TranscriptPager(
              adapter: adapter,
              minItems: 2,
              window: 400,
              firstWindow: 400,
            ),
          );
          chat = await world.chatWith('app', planned, last: 'Planned.');
          decisionId = await openDecision(
            world,
            chat,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: window,
          );
          now = DateTime.utc(2026, 11, 20, 9, 3);
          await world.world.decisions.settle(chat.token, 'shell/p1', ['A']);
          final path = (await world.chats.transcripts.transcriptsOf(
            chat.chatId,
          )).last.path;
          await appendLines(path, [
            for (final (index, minute) in [10, 20, 30].indexed) ...[
              claudePrompt(
                'p${index + 2}',
                'Step ${index + 2}.',
                DateTime.utc(2026, 11, 20, 9, minute),
              ),
              claudeReply(
                'r${index + 2}',
                'Done ${index + 2}.',
                DateTime.utc(2026, 11, 20, 9, minute + 1),
                tokens: 1000,
              ),
            ],
          ]);
          await until(
            () =>
                world.chats.list.rowOf(chat.chatId)?.latestMessage == 'Done 4.',
            what: 'the row to read "Done 4."',
          );
        });

        group(
          'when a device opens the models\' stream, and reads the history above its turn to the decision\'s card,',
          () {
            late ChatModel model;
            late List<ChatHistory> pages;

            setUpAll(() async {
              model = await world.watch().modelOf(chat.chatId);
              pages = [];
              var before = model.turn.before;
              while (before != null &&
                  !pages.any(
                    (page) =>
                        page.items.any((item) => item.decisionId == decisionId),
                  )) {
                final page = await world.models.historyBefore(
                  chat.chatId,
                  before,
                );
                pages.add(page);
                before = page.before;
              }
            });

            test('then the turn holds no card of the decision.', () {
              expect(
                model.turn.items.where((item) => item.decisionId == decisionId),
                isEmpty,
              );
            });

            test(
              'then the history page that holds its card holds shell/p1 settled on A, its question with it.',
              () {
                final holding = pages.last;
                expect(
                  [
                    for (final decision in holding.decisions)
                      [
                        decision.decision.id,
                        decision.decision.state,
                        questionOf(decision),
                      ],
                  ],
                  [
                    [
                      decisionId,
                      DecisionState.settled,
                      "Where does the live app's window go?",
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
      'Given Codex\'s call of a command whose input is 3,000 characters, read from its transcript\'s line,',
      () {
        final command = List.generate(3000, (index) => '${index % 10}').join();
        final call = ChatItem(
          id: 'call-1',
          kind: ChatItemKind.toolCall,
          text: command,
          truncated: false,
          wholeAt: 'the line of call-1',
          toolName: 'command',
          toolCallId: 'call-1',
          running: false,
          queued: false,
          at: DateTime.utc(2026, 11, 20, 9),
        );

        test(
          'when a model sends it, '
          'then it holds the input\'s first 1,024 characters, its whole length 3,000.',
          () {
            final sent = ChatModels.cut(call);

            expect(
              [sent.text, sent.wholeLength],
              [command.substring(0, 1024), 3000],
            );
          },
        );
      },
    );

    test(
      'Given Claude\'s call of Bash whose command, its summary, is 3,000 characters, read from its transcript\'s line, '
      'when a model sends it, '
      'then its summary holds the command\'s first 1,024 characters, its whole length 3,000.',
      () {
        final command = List.generate(3000, (index) => '${index % 10}').join();

        final sent = ChatModels.cut(
          ChatItem(
            id: 'call-1',
            kind: ChatItemKind.toolCall,
            truncated: false,
            wholeAt: 'the line of call-1',
            toolName: 'Bash',
            toolCallId: 'call-1',
            toolSummary: command,
            running: false,
            queued: false,
            at: DateTime.utc(2026, 11, 20, 9),
          ),
        );

        expect(
          [sent.toolSummary, sent.wholeLength],
          [command.substring(0, 1024), 3000],
        );
      },
    );

    test(
      'Given a line of the server\'s records of 3,000 characters, which no transcript\'s line holds, '
      'when a model sends it, '
      'then it goes whole, as nothing could read the rest.',
      () {
        final note = List.generate(3000, (index) => '${index % 10}').join();

        final sent = ChatModels.cut(
          ChatItem(
            id: 'decision:4:1',
            kind: ChatItemKind.decisionLine,
            text: note,
            truncated: false,
            running: false,
            queued: false,
            at: DateTime.utc(2026, 11, 20, 9),
          ),
        );

        expect([sent.text, sent.wholeLength], [note, null]);
      },
    );

    test(
      'Given its agent\'s words of 3,000 characters, read from its transcript\'s line, '
      'when a model sends them, '
      'then they go whole, as their bubble draws them.',
      () {
        final words = List.generate(3000, (index) => '${index % 10}').join();

        final sent = ChatModels.cut(
          ChatItem(
            id: 'r1',
            kind: ChatItemKind.assistantText,
            text: words,
            truncated: false,
            wholeAt: 'the line of r1',
            running: false,
            queued: false,
            at: DateTime.utc(2026, 11, 20, 9),
          ),
        );

        expect([sent.text, sent.wholeLength], [words, null]);
      },
    );

    group(
      'Given, on a clock at 12:00 on 20 November, a chat\'s fact "Released builds" written at 12:00 on 11, 18 and 20 November,',
      () {
        late ModelWorld world;
        late Teammate chat;
        var clock = DateTime.utc(2026, 11, 11, 12);

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder, stateNow: () => clock);
          chat = await world.chatWith('app', planned, last: 'Planned.');
          for (final day in [11, 18, 20]) {
            clock = DateTime.utc(2026, 11, day, 12);
            await world.state.fact(
              chat.token,
              'released',
              'Released builds',
              'Build of $day November',
            );
          }
        });

        group('when a device opens the models\' stream,', () {
          late ChatModel model;

          setUpAll(() async {
            model = await world.watch().modelOf(chat.chatId);
          });

          test(
            'then the model\'s fact holds its lines of the last 7 days, the newest first, for Today.',
            () {
              expect(
                [
                  for (final line
                      in model.state.blocks
                          .singleWhere((block) => block.block == 'released')
                          .lines)
                    line.text,
                ],
                ['Build of 20 November', 'Build of 18 November'],
              );
            },
          );
        });
      },
    );

    group(
      'Given a chat whose page "design" is open, with its question design/p1 "Where does Try it open?" waiting on you,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late int pageId;
        late int questionId;

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          chat = await world.world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'design/index.html',
            '<section id="d" data-states="anew"><p>Drawn</p></section>',
          );
          await world.world.pages.open(
            chat.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          pageId = (await world.world.pageRowsOf(chat)).single.id!;
          await world.world.decisions.open(
            chat.token,
            topic: 'design',
            kind: DecisionKind.one,
            waits: true,
            markdown: tryIt,
            pageAt: '#d-anew',
          );
          questionId = (await world.world.rowsOf(chat)).single.id!;
        });

        group('when a device opens the models\' stream,', () {
          late ChatModel model;

          setUpAll(() async {
            model = await world.watch().modelOf(chat.chatId);
          });

          test(
            'then the model\'s pages hold the page at its first version, its question named.',
            () {
              expect(
                [
                  for (final page in model.pages)
                    [page.page.id, page.version?.version, page.questions],
                ],
                [
                  [
                    pageId,
                    1,
                    [questionId],
                  ],
                ],
              );
            },
          );

          test(
            'then its decisions hold the question as it stands, waiting on you.',
            () {
              expect(
                [
                  for (final decision in model.decisions)
                    (decision.decision.id, questionOf(decision)),
                ],
                [(questionId, 'Where does Try it open?')],
              );
            },
          );
        });
      },
    );

    group(
      'Given a chat whose state holds its block plan "Parser work", its lines "Planned" then "Designed", and its thread "Docs",',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUp(() async {
          world = await ModelWorld.start(sessionBuilder);
          chat = await world.chatWith('app', planned, last: 'Planned.');
          await world.state.set(
            chat.token,
            'plan',
            title: 'Parser work',
            markdown: 'Planned',
          );
          await world.state.set(chat.token, 'plan', markdown: 'Designed');
          await world.threads.open(chat.token, 'Docs', 'Where do the docs go?');
        });

        test(
          'when a device opens the models\' stream, '
          'then the model holds plan with its newest line alone, and the thread "Docs".',
          () async {
            final model = await world.watch().modelOf(chat.chatId);

            expect(
              [
                [
                  for (final block in model.state.blocks)
                    [
                      block.block,
                      [for (final line in block.lines) line.text],
                    ],
                ],
                [for (final thread in model.threads) thread.topic],
              ],
              [
                [
                  [
                    'plan',
                    ['Designed'],
                  ],
                ],
                ['Docs'],
              ],
            );
          },
        );

        test(
          'when the State panel opens plan, '
          'then its read holds both its lines, the newest first.',
          () async {
            final block = await world.state.blockOf(chat.chatId, 'plan');

            expect(
              [for (final line in block!.lines) line.text],
              [
                'Designed',
                'Planned',
              ],
            );
          },
        );

        test(
          'when its agent sets plan\'s line "Implemented" once a device\'s stream holds the model, '
          'then the stream tells that change alone: plan with "Implemented", its newest line.',
          () async {
            final stream = world.watch();
            await stream.modelOf(chat.chatId);
            await world.state.set(chat.token, 'plan', markdown: 'Implemented');
            await stream.until(
              (_) => stream
                  .after(chat.chatId)
                  .any(
                    (event) =>
                        event.stateChange?.block?.lines.firstOrNull?.text ==
                        'Implemented',
                  ),
              what: 'plan at "Implemented"',
            );

            final changes = [
              for (final event in stream.after(chat.chatId))
                if (event.stateChange?.block case final block?)
                  [
                    block.block,
                    [for (final line in block.lines) line.text],
                  ],
            ];
            expect(changes.last, [
              'plan',
              ['Implemented'],
            ]);
          },
        );
      },
    );

    group('Given a device\'s stream that told a chat\'s model,', () {
      late ModelWorld world;
      late Teammate chat;

      setUpAll(() async {
        world = await ModelWorld.start(sessionBuilder);
        chat = await world.chatWith('app', planned, last: 'Planned.');
        final first = world.watch();
        await first.modelOf(chat.chatId);
        await first.cancel();
      });

      test(
        'when the device opens the stream again, as after a drop, '
        'then it tells listed, then the chat\'s model, again, then only the parts it named on their way (chat-open/p1 A).',
        () async {
          final again = world.watch();
          await again.modelOf(chat.chatId);
          final model = again.events.indexWhere(
            (event) => event.model?.chatId == chat.chatId,
          );

          expect(
            [
              [
                for (final event in again.events.take(model + 1))
                  if (event.kind == ChatModelEventKind.listed)
                    [event.kind, event.chatIds!.contains(chat.chatId)]
                  else if (event.chatId == chat.chatId)
                    [event.kind, event.chatId],
              ],
              again.after(chat.chatId),
            ],
            [
              [
                [ChatModelEventKind.listed, true],
                [ChatModelEventKind.model, chat.chatId],
              ],
              isEmpty,
            ],
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
