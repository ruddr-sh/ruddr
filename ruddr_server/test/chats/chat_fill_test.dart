import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/link_lines.dart' show claudeOutput, claudeToolUse;
import 'support/model_world.dart';

/// A chat's model holds its newest page whole (A170; chat.md, A chat opens
/// filled): its turn and the history above it that fills the first view of
/// the devices' chat panel, kept with the turn and read from the
/// transcript's end only as far as it needs; the turn that ends joins it;
/// a member's chat carries none, and reads its own as it opens.
void main() {
  withServerpod('A chat\'s fill', (sessionBuilder, _) {
    /// Your message "Question n." and its reply "Answer n.", for n from
    /// [from] to [to], each turn a minute apart from 09:00.
    List<String> turnsOfYours(int from, int to) => [
      for (var turn = from; turn <= to; turn++) ...[
        claudePrompt('p$turn', 'Question $turn.', at(turn, 0)),
        claudeReply('r$turn', 'Answer $turn.', at(turn, 30), tokens: 1000),
      ],
    ];

    /// Your message [text], the agent's call `c[turn]` of Bash, its output,
    /// and, with [reply], its reply, as turn [turn].
    List<String> callTurn(int turn, String text, {String? reply}) => [
      claudePrompt('p$turn', text, at(turn, 0)),
      claudeToolUse('c$turn', 'Bash', {'command': 'make test'}, at(turn, 10)),
      claudeOutput('o$turn', 'c$turn', 'ok', at(turn, 20)),
      if (reply != null)
        claudeReply('r$turn', reply, at(turn, 30), tokens: 1000),
    ];

    /// A desktop's view 100 high, whose bubble of one line is 20 high and
    /// a run 10, its lines 40 characters long.
    final desktop = ChatView(
      form: 'desktop',
      height: 100,
      textWidth: 400,
      lineHeight: 10,
      glyphWidth: 10,
      bubbleExtra: 10,
      rowHeight: 10,
      cardHeight: 50,
    );

    /// A world whose pages stop at two items, read in windows of 512 bytes,
    /// each page counted in [reads], as a long chat's are read in pages.
    Future<ModelWorld> worldOf(Reads reads) async => ModelWorld.start(
      sessionBuilder,
      roles: await teamRoles(),
      pager: (TranscriptAdapter adapter) {
        reads.count++;
        return TranscriptPager(
          adapter: adapter,
          minItems: 2,
          window: 512,
          firstWindow: 512,
        );
      },
    );

    /// The ids of what [items] draws: your messages, the agent's words
    /// and its calls.
    List<String> drawnOf(List<ChatItem> items) => [
      for (final item in items)
        if (item.kind == ChatItemKind.userText ||
            item.kind == ChatItemKind.assistantText ||
            item.kind == ChatItemKind.toolCall)
          item.id,
    ];

    group(
      'Given a coordinator whose record holds six turns of yours, '
      'then your message "Run the tests.", one call and its reply "Running.",',
      () {
        late Reads reads;
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          reads = Reads();
          world = await worldOf(reads);
          chat = await world.chatWith('app', [
            ...turnsOfYours(1, 6),
            ...callTurn(7, 'Run the tests.', reply: 'Running.'),
          ], last: 'Running.');
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream,",
          () {
            late ChatModel model;

            setUpAll(() async {
              model = await world.watch(view: desktop).modelOf(chat.chatId);
            });

            test(
              "then the chat's turn holds the pieces that pass the view and one more, from your fifth message on.",
              () {
                expect(drawnOf(model.turn.items), [
                  'p5',
                  'r5',
                  'p6',
                  'r6',
                  'p7',
                  'c7-call',
                  'r7',
                ]);
              },
            );

            test('then it names no fill to read.', () {
              expect(model.turn.fillKey, isNull);
            });
          },
        );

        group(
          "when a desktop that tells its view 100 high opens the models' stream, "
          'and you scroll up past its top,',
          () {
            late ChatModel model;
            late ChatHistory history;

            setUpAll(() async {
              model = await world.watch(view: desktop).modelOf(chat.chatId);
              history = await world.models.historyBefore(
                chat.chatId,
                model.turn.before!,
              );
            });

            test(
              'then the page read holds the item above what the model holds, your fourth turn\'s reply "Answer 4.".',
              () {
                final held = drawnOf(model.turn.items).toSet();
                expect(
                  drawnOf(
                    history.items,
                  ).where((id) => !held.contains(id)).lastOrNull,
                  'r4',
                );
              },
            );
          },
        );

        group('when its turn is asked for again,', () {
          late int readsAsked;

          setUpAll(() async {
            await world.watch(view: desktop).modelOf(chat.chatId);
            final before = reads.count;
            await world.chats.transcripts.turn(chat.chatId);
            readsAsked = reads.count - before;
          });

          test('then no page is read.', () {
            expect(readsAsked, 0);
          });
        });
      },
    );

    group(
      'Given a coordinator whose record holds six turns of yours, '
      'then your message "Run the batch.", 120 calls, their outputs and the reply "Done.", '
      'then your message "Ship it.", one call and its reply "Shipped.",',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await worldOf(Reads());
          chat = await world.chatWith('app', [
            ...turnsOfYours(1, 6),
            claudePrompt('p7', 'Run the batch.', at(7, 0)),
            for (var n = 1; n <= 120; n++) ...[
              claudeToolUse('b$n', 'Bash', {
                'command': 'echo $n',
              }, at(7, 2 * n - 1)),
              claudeOutput('o$n', 'b$n', '$n', at(7, 2 * n)),
            ],
            claudeReply('r7', 'Done.', at(12, 0), tokens: 1000),
            ...callTurn(20, 'Ship it.', reply: 'Shipped.'),
          ], last: 'Shipped.');
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream,",
          () {
            late ChatModel model;

            setUpAll(() async {
              model = await world.watch(view: desktop).modelOf(chat.chatId);
            });

            test(
              "then the chat's turn holds the pieces that pass the view and one more, from your sixth turn's reply on, the run's last four calls among them.",
              () {
                expect(drawnOf(model.turn.items), [
                  'r6',
                  'p7',
                  'b117-call',
                  'b118-call',
                  'b119-call',
                  'b120-call',
                  'r7',
                  'p20',
                  'c20-call',
                  'r20',
                ]);
              },
            );

            test(
              "then the run's rest before its last four stands for its other 116 calls.",
              () {
                expect(
                  [
                    for (final item in model.turn.items)
                      if (item.kind == ChatItemKind.runRest) item.wholeLength,
                  ],
                  [116],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds twenty turns of yours, '
      "and a desktop's stream that held its model for a view 720 high, closed,",
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await worldOf(Reads());
          chat = await world.chatWith(
            'app',
            turnsOfYours(1, 20),
            last: 'Answer 20.',
          );
          final tall = world.watch(view: desktop.copyWith(height: 720));
          await tall.modelOf(chat.chatId);
          await tall.cancel();
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream,",
          () {
            late ChatModel model;

            setUpAll(() async {
              model = await world.watch(view: desktop).modelOf(chat.chatId);
            });

            test(
              "then the chat's turn holds the pieces that pass its view and one more alone, from your eighteenth message on.",
              () {
                expect(drawnOf(model.turn.items), [
                  'p18',
                  'r18',
                  'p19',
                  'r19',
                  'p20',
                  'r20',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds twenty turns of yours, '
      "and a desktop's stream open on its model for a view 720 high,",
      () {
        late ModelWorld world;
        late Teammate chat;
        late ChatModel tall;

        setUpAll(() async {
          world = await worldOf(Reads());
          chat = await world.chatWith(
            'app',
            turnsOfYours(1, 20),
            last: 'Answer 20.',
          );
          tall = await world
              .watch(view: desktop.copyWith(height: 720))
              .modelOf(chat.chatId);
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream too,",
          () {
            late ChatModel model;

            setUpAll(() async {
              model = await world.watch(view: desktop).modelOf(chat.chatId);
            });

            test(
              "then the chat's turn holds what fills the taller view, as the first desktop's does.",
              () {
                expect(
                  drawnOf(model.turn.items),
                  allOf(hasLength(greaterThan(6)), drawnOf(tall.turn.items)),
                );
              },
            );
          },
        );
      },
    );

    group(
      "Given a device's stream holding the model of a coordinator whose record holds six turns of yours, "
      'then your message "Run the tests.", one call and its reply "Running.", for a view 100 high,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late ModelStream stream;
        late String record;

        setUpAll(() async {
          world = await worldOf(Reads());
          chat = await world.world.coordinatorOf('app');
          record = await world.world.recordFor(chat, [
            ...turnsOfYours(1, 6),
            ...callTurn(7, 'Run the tests.', reply: 'Running.'),
          ], session: 'app-session');
          await until(
            () =>
                world.chats.list.rowOf(chat.chatId)?.latestMessage ==
                'Running.',
          );
          stream = world.watch(view: desktop);
          await stream.modelOf(chat.chatId);
        });

        group('when your message "Ship it." and one call come, '
            'and its turn moves on,', () {
          late ChatTurn turn;

          setUpAll(() async {
            await appendLines(record, callTurn(8, 'Ship it.'));
            await stream.until(
              (_) => stream
                  .after(chat.chatId)
                  .any(
                    (event) =>
                        event.kind == ChatModelEventKind.turn &&
                        drawnOf(event.turn!.items).contains('c8-call'),
                  ),
              what: 'the turn to move on past the call c8',
            );
            turn = stream
                .after(chat.chatId)
                .lastWhere((event) => event.kind == ChatModelEventKind.turn)
                .turn!;
          });

          test(
            'then the turn that ended stands above the new one, the pieces that pass the view and one more.',
            () {
              expect(drawnOf(turn.items), [
                'p6',
                'r6',
                'p7',
                'c7-call',
                'r7',
                'p8',
                'c8-call',
              ]);
            },
          );
        });
      },
    );

    group(
      'Given a member of a coordinator, whose record holds six turns of yours, '
      'then your message "Run the tests.", one call and its reply "Running.",',
      () {
        late Reads reads;
        late ModelWorld world;
        late Teammate member;

        setUpAll(() async {
          reads = Reads();
          world = await worldOf(reads);
          final coordinator = await world.world.coordinatorOf('app');
          member = await startIn(world.chats, coordinator, 'implementer');
          await world.world.recordFor(member, [
            ...turnsOfYours(1, 6),
            ...callTurn(7, 'Run the tests.', reply: 'Running.'),
          ], session: 'member-session');
          await until(
            () =>
                world.chats.list.rowOf(member.chatId)?.latestMessage ==
                'Running.',
          );
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream, "
          "and reads the member's fill as it opens,",
          () {
            late ChatModel model;
            late ChatPage newest;
            late ChatHistory fill;

            setUpAll(() async {
              model = await world.watch(view: desktop).modelOf(member.chatId);
              newest = await world.chats.transcripts.page(member.chatId);
              fill = await world.models.fill(
                member.chatId,
                model.turn.fillKey!,
              );
            });

            test(
              "then the member's turn names the fill it leaves to read, the key its fill answers for.",
              () {
                expect(fill.fillKey, allOf(isNotNull, model.turn.fillKey));
              },
            );

            test('then the member\'s turn holds its newest page alone.', () {
              expect(drawnOf(model.turn.items), drawnOf(newest.items));
            });

            test('then its fill holds what passes the view above its turn, '
                'and one piece more.', () {
              expect(drawnOf([...fill.items, ...model.turn.items]), [
                'p5',
                'r5',
                'p6',
                'r6',
                'p7',
                'c7-call',
                'r7',
              ]);
            });
          },
        );

        group(
          "when a desktop that tells its view 100 high opens the models' stream, "
          "and asks for the member's fill with a key that isn't its own,",
          () {
            late ChatModel model;
            late ChatHistory fill;
            late int readsAsked;

            setUpAll(() async {
              model = await world.watch(view: desktop).modelOf(member.chatId);
              final before = reads.count;
              fill = await world.models.fill(member.chatId, 'p0@a view gone');
              readsAsked = reads.count - before;
            });

            test(
              "then the answer holds no items, names the member's key, and reads no page.",
              () {
                expect(
                  [fill.items, fill.fillKey, readsAsked],
                  [isEmpty, model.turn.fillKey, 0],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a member of a coordinator, whose record holds six turns of yours, '
      'then your message "Run the tests.", one call and its reply "Running.", '
      'and its model read by a desktop that tells its view 100 high,',
      () {
        late ModelWorld world;
        late Teammate coordinator;
        late Teammate member;

        setUpAll(() async {
          world = await worldOf(Reads());
          coordinator = await world.world.coordinatorOf('app');
          member = await startIn(world.chats, coordinator, 'implementer');
          await world.world.recordFor(member, [
            ...turnsOfYours(1, 6),
            ...callTurn(7, 'Run the tests.', reply: 'Running.'),
          ], session: 'member-session');
          await until(
            () =>
                world.chats.list.rowOf(member.chatId)?.latestMessage ==
                'Running.',
          );
          await world.watch(view: desktop).modelOf(member.chatId);
        });

        group(
          'when its coordinator lets it go from the team, '
          "and a desktop opens the models' stream again,",
          () {
            late ChatModel model;

            setUpAll(() async {
              await world.chats.team.detach(coordinator.token, 'implementer');
              await until(
                () =>
                    world.chats.list.rowOf(member.chatId)?.coordinatorChatId ==
                    null,
              );
              model = await world.watch(view: desktop).modelOf(member.chatId);
            });

            test(
              'then its turn holds its fill, the pieces that pass the view and one more.',
              () {
                expect(drawnOf(model.turn.items), [
                  'p5',
                  'r5',
                  'p6',
                  'r6',
                  'p7',
                  'c7-call',
                  'r7',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a member of a coordinator, whose record holds six turns of yours, '
      'then your message "Run the tests.", one call and its reply "Running.", '
      "and a desktop's stream open on its model for a view 100 high, as the server warms its chats,",
      () {
        late ModelWorld world;
        late Teammate coordinator;
        late Teammate member;
        late ModelStream stream;

        setUpAll(() async {
          world = await worldOf(Reads());
          coordinator = await world.world.coordinatorOf('app');
          member = await startIn(world.chats, coordinator, 'implementer');
          await world.world.recordFor(member, [
            ...turnsOfYours(1, 6),
            ...callTurn(7, 'Run the tests.', reply: 'Running.'),
          ], session: 'member-session');
          await until(
            () =>
                world.chats.list.rowOf(member.chatId)?.latestMessage ==
                'Running.',
          );
          world.chats.warming.start();
          await world.chats.warming.warmed;
          stream = world.watch(view: desktop);
          await stream.modelOf(member.chatId);
        });

        group('when its coordinator lets it go from the team,', () {
          late ChatTurn turn;

          setUpAll(() async {
            await world.chats.team.detach(coordinator.token, 'implementer');
            await stream.until(
              (_) => stream
                  .after(member.chatId)
                  .any(
                    (event) =>
                        event.kind == ChatModelEventKind.turn &&
                        event.turn!.fillKey == null,
                  ),
              what: 'the member\'s turn told again with its fill',
            );
            turn = stream
                .after(member.chatId)
                .lastWhere((event) => event.kind == ChatModelEventKind.turn)
                .turn!;
          });

          test(
            'then the stream tells its turn again, holding its fill, the pieces that pass the view and one more.',
            () {
              expect(drawnOf(turn.items), [
                'p5',
                'r5',
                'p6',
                'r6',
                'p7',
                'c7-call',
                'r7',
              ]);
            },
          );
        });
      },
    );

    group(
      'Given a member of a coordinator, whose record holds six turns of yours, '
      'then your message "Run the tests.", one call and its reply "Running.", '
      "and a desktop's stream open on its model for a view 100 high, as the server warms its chats,",
      () {
        late ModelWorld world;
        late Teammate member;
        late ModelStream stream;
        late String? keyBefore;

        setUpAll(() async {
          world = await worldOf(Reads());
          final coordinator = await world.world.coordinatorOf('app');
          member = await startIn(world.chats, coordinator, 'implementer');
          await world.world.recordFor(member, [
            ...turnsOfYours(1, 6),
            ...callTurn(7, 'Run the tests.', reply: 'Running.'),
          ], session: 'member-session');
          await until(
            () =>
                world.chats.list.rowOf(member.chatId)?.latestMessage ==
                'Running.',
          );
          world.chats.warming.start();
          await world.chats.warming.warmed;
          stream = world.watch(view: desktop);
          keyBefore = (await stream.modelOf(member.chatId)).turn.fillKey;
        });

        group(
          "when a desktop that tells its view 720 high opens the models' stream too,",
          () {
            late ChatTurn turn;

            setUpAll(() async {
              world.watch(view: desktop.copyWith(height: 720));
              await stream.until(
                (_) => stream
                    .after(member.chatId)
                    .any(
                      (event) =>
                          event.kind == ChatModelEventKind.turn &&
                          event.turn!.fillKey != keyBefore,
                    ),
                what: "the member's turn told again for the taller view",
              );
              turn = stream
                  .after(member.chatId)
                  .lastWhere((event) => event.kind == ChatModelEventKind.turn)
                  .turn!;
            });

            test(
              "then the first stream tells the member's turn again, naming another fill key, the history its fill holds still left out.",
              () {
                expect(
                  [turn.fillKey, drawnOf(turn.items)],
                  [
                    allOf(isNotNull, isNot(keyBefore)),
                    isNot(contains('p5')),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// 09:00 on 27 November, [turn] minutes and [seconds] seconds on.
DateTime at(int turn, int seconds) =>
    DateTime.utc(2026, 11, 27, 9, turn, seconds);

/// How many pages a world's transcripts were read for.
final class Reads {
  var count = 0;
}
