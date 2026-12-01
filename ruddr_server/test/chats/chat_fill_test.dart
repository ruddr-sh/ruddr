import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/counted_reads.dart';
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
    /// each page counted in [reads], as a long chat's are read in pages;
    /// its chats' maps kept by [maps] when given; after [after], stopped;
    /// its decisions' clock [now] when given; reading [lookAhead] bytes
    /// past a page's end for its calls' results when given.
    Future<ModelWorld> worldOf(
      Reads reads, {
      MapKeeper? maps,
      ModelWorld? after,
      DateTime Function()? now,
      int? lookAhead,
    }) async => ModelWorld.start(
      sessionBuilder,
      after: after,
      maps: maps,
      now: now,
      roles: await teamRoles(),
      pager: (TranscriptAdapter adapter) {
        reads.count++;
        return lookAhead == null
            ? TranscriptPager(
                adapter: adapter,
                minItems: 2,
                window: 512,
                firstWindow: 512,
              )
            : TranscriptPager(
                adapter: adapter,
                minItems: 2,
                window: 512,
                firstWindow: 512,
                lookAhead: lookAhead,
              );
      },
    );

    /// Your message "Run batch [n].", the agent's forty calls of Bash
    /// `t[n]b1` to `t[n]b40`, each with its output, and its reply "Batch
    /// [n] done.", as turn [n], from [n] tens of minutes past 09:00.
    List<String> batchTurn(int n) => [
      claudePrompt('p$n', 'Run batch $n.', at(10 * n, 0)),
      for (var call = 1; call <= 40; call++) ...[
        claudeToolUse('t${n}b$call', 'Bash', {
          'command': 'echo $call',
        }, at(10 * n, 2 * call - 1)),
        claudeOutput(
          't${n}o$call',
          't${n}b$call',
          '$call',
          at(10 * n, 2 * call),
        ),
      ],
      claudeReply('r$n', 'Batch $n done.', at(10 * n, 90), tokens: 1000),
    ];

    /// A member of [world]'s coordinator `app`, its record holding
    /// [lines], waited for until its row's latest message is [last].
    Future<Teammate> memberWith(
      ModelWorld world,
      List<String> lines, {
      required String last,
    }) async {
      final coordinator = await world.world.coordinatorOf('app');
      final member = await startIn(world.chats, coordinator, 'implementer');
      await world.world.recordFor(member, lines, session: 'member-session');
      await until(
        () => world.chats.list.rowOf(member.chatId)?.latestMessage == last,
      );
      return member;
    }

    /// How many pages chat [chatId]'s fills in [world] read in [fills].
    Future<int> fillPagesOf(
      ModelWorld world,
      int chatId,
      Future<Object?> Function() fills,
    ) async {
      final before = world.chats.transcripts.fillReads[chatId] ?? 0;
      await fills();
      return (world.chats.transcripts.fillReads[chatId] ?? 0) - before;
    }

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

    group(
      'Given a member of a coordinator, whose record holds three batches, each your message "Run batch n.", forty calls with their outputs and its reply "Batch n done.", '
      'and its map read, as the server warms its chats,',
      () {
        late ModelWorld world;
        late Teammate member;

        setUpAll(() async {
          world = await worldOf(Reads());
          member = await memberWith(world, [
            ...batchTurn(1),
            ...batchTurn(2),
            ...batchTurn(3),
          ], last: 'Batch 3 done.');
          await world.chats.transcripts.map(member.chatId);
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream, "
          "and reads the member's fill as it opens,",
          () {
            late ChatModel model;
            late ChatHistory fill;
            late int pagesRead;

            setUpAll(() async {
              model = await world.watch(view: desktop).modelOf(member.chatId);
              pagesRead = await fillPagesOf(
                world,
                member.chatId,
                () async => fill = await world.models.fill(
                  member.chatId,
                  model.turn.fillKey!,
                ),
              );
            });

            test(
              'then its fill holds what passes the view above its turn, and one piece more: your second and third batches, each run its last four calls, and your first batch\'s reply.',
              () {
                expect(drawnOf([...fill.items, ...model.turn.items]), [
                  'r1',
                  'p2',
                  't2b37-call',
                  't2b38-call',
                  't2b39-call',
                  't2b40-call',
                  'r2',
                  'p3',
                  't3b37-call',
                  't3b38-call',
                  't3b39-call',
                  't3b40-call',
                  'r3',
                ]);
              },
            );

            test(
              "then each run's rest stands for its first 36 calls, from the run's start.",
              () {
                expect(
                  [
                    for (final item in fill.items)
                      if (item.kind == ChatItemKind.runRest)
                        (item.runId, item.runAt, item.wholeLength),
                  ],
                  [('t2b1-call', 0, 36), ('t3b1-call', 0, 36)],
                );
              },
            );

            test(
              "then it reads twelve pages: the four that hold each run's last four calls, the page that starts each run, and the pages of your first and second batches' replies.",
              () {
                expect(pagesRead, 12);
              },
            );
          },
        );
      },
    );

    group(
      'Given a member of a coordinator, whose record holds three batches, each your message "Run batch n.", forty calls with their outputs and its reply "Batch n done.", '
      'and its pages read with nothing past their end read ahead, and its map read,',
      () {
        late ModelWorld world;
        late Teammate member;
        late List<String> lines;
        late String path;

        setUpAll(() async {
          world = await worldOf(Reads(), lookAhead: 0);
          lines = [...batchTurn(1), ...batchTurn(2), ...batchTurn(3)];
          member = await memberWith(world, lines, last: 'Batch 3 done.');
          path = (await world.chats.transcripts.transcriptsOf(
            member.chatId,
          )).last.path;
          await world.chats.transcripts.map(member.chatId);
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream, "
          "and reads the member's fill as it opens,",
          () {
            late CountedReads counted;

            setUpAll(() async {
              final model = await world
                  .watch(view: desktop)
                  .modelOf(member.chatId);
              counted = CountedReads(only: (read) => read == path);
              await counted.run(
                () => world.models.fill(member.chatId, model.turn.fillKey!),
              );
            });

            test(
              "then no read reaches the twentieth call of the second batch's run or of the third's, in the middles it skips, its pages' leads read from the map.",
              () {
                final twentieth = [
                  lineStartOf(lines, callLineOf(batch: 2, call: 20)),
                  lineStartOf(lines, callLineOf(batch: 3, call: 20)),
                ];
                expect(
                  counted.ranges.where(
                    (read) => twentieth.any(
                      (start) => read.start <= start && read.end > start,
                    ),
                  ),
                  isEmpty,
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds three batches, each your message "Run batch n.", forty calls with their outputs and its reply "Batch n done.", '
      'and its map read, then its decision parser/p1 opened at 09:30:40.5, between the third batch\'s twentieth call and its 21st,',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          var clock = at(0, 0);
          world = await worldOf(Reads(), now: () => clock);
          chat = await world.chatWith('app', [
            ...batchTurn(1),
            ...batchTurn(2),
            ...batchTurn(3),
          ], last: 'Batch 3 done.');
          await world.chats.transcripts.map(chat.chatId);
          clock = at(30, 40).add(const Duration(milliseconds: 500));
          await world.world.decisions.open(
            chat.token,
            topic: 'parser',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Which parser?\n## A. Pratt {rec}\n## B. Recursive descent',
          );
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream,",
          () {
            late List<String> held;

            setUpAll(() async {
              held = [
                for (final item
                    in (await world.watch(view: desktop).modelOf(chat.chatId))
                        .turn
                        .items)
                  if (item.kind == ChatItemKind.decisionCard)
                    'card'
                  else if (item.kind == ChatItemKind.toolCall ||
                      item.kind == ChatItemKind.runRest)
                    item.id,
              ];
            });

            test(
              "then the chat's turn holds the decision's card where it came, between the run's twentieth call and the rest after it, the run's middle around it unskipped.",
              () {
                expect(
                  held.skipWhile((id) => id != 't3b20-call').take(3),
                  ['t3b20-call', 'card', 'rest:t3b21-call'],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds three batches, each your message "Run batch n.", forty calls with their outputs and its reply "Batch n done.", '
      'and its map read, then its decision parser/p1 opened at 09:30:01.5, between the third batch\'s first call and its output, at the end of the page that starts the third batch\'s run,',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          var clock = at(0, 0);
          world = await worldOf(Reads(), now: () => clock);
          chat = await world.chatWith('app', [
            ...batchTurn(1),
            ...batchTurn(2),
            ...batchTurn(3),
          ], last: 'Batch 3 done.');
          await world.chats.transcripts.map(chat.chatId);
          clock = at(30, 1).add(const Duration(milliseconds: 500));
          await world.world.decisions.open(
            chat.token,
            topic: 'parser',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Which parser?\n## A. Pratt {rec}\n## B. Recursive descent',
          );
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream,",
          () {
            late List<String> held;
            late int pagesRead;

            setUpAll(() async {
              late ChatModel model;
              pagesRead = await fillPagesOf(
                world,
                chat.chatId,
                () async => model = await world
                    .watch(view: desktop)
                    .modelOf(chat.chatId),
              );
              held = [
                for (final item in model.turn.items)
                  if (item.kind == ChatItemKind.decisionCard)
                    'card'
                  else if (item.kind == ChatItemKind.toolCall ||
                      item.kind == ChatItemKind.runRest)
                    item.id,
              ];
            });

            test(
              "then the chat's turn holds the decision's card where it came, after the third batch's first call, and the rest after it.",
              () {
                expect(held.take(3), ['t3b1-call', 'card', 'rest:t3b2-call']);
              },
            );

            test(
              "then it reads 42 pages: the 39 of the third batch's run after the card one by one, the page that starts the run twice, once for the skip it stopped, and the page of your second batch's reply.",
              () {
                expect(pagesRead, 42);
              },
            );
          },
        );
      },
    );

    group(
      'Given a member of a coordinator, whose record holds three batches, each your message "Run batch n.", forty calls with their outputs and its reply "Batch n done.", '
      'and its map kept before its stretches kept their leads, the server started again, and the map\'s cut anew held back,',
      () {
        late Reads reads;
        late ModelWorld world;
        late Teammate member;
        late File kept;
        late String keptBefore;
        late Completer<void> recutHeld;

        setUpAll(() async {
          final maps = await Directory.systemTemp.createTemp('maps.');
          addTearDown(() => maps.delete(recursive: true));
          final before = await worldOf(
            Reads(),
            maps: MapKeeper(directory: maps.path),
          );
          member = await memberWith(before, [
            ...batchTurn(1),
            ...batchTurn(2),
            ...batchTurn(3),
          ], last: 'Batch 3 done.');
          await before.chats.transcripts.map(member.chatId);
          await before.close();
          kept = File('${maps.path}/${member.chatId}.json');
          await keptBeforeLeads(kept);
          keptBefore = await kept.readAsString();
          reads = Reads();
          world = await worldOf(
            reads,
            maps: MapKeeper(directory: maps.path),
            after: before,
          );
          recutHeld = Completer<void>();
          world.chats.transcripts.recutWait = () => recutHeld.future;
          addTearDown(() {
            if (!recutHeld.isCompleted) recutHeld.complete();
          });
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream, "
          "and reads the member's fill as it opens,",
          () {
            late String keptAtOpen;
            late int pagesRead;

            setUpAll(() async {
              final model = await world
                  .watch(view: desktop)
                  .modelOf(member.chatId);
              keptAtOpen = await kept.readAsString();
              pagesRead = await fillPagesOf(
                world,
                member.chatId,
                () => world.models.fill(member.chatId, model.turn.fillKey!),
              );
            });

            test(
              'then the member\'s model opens with its map kept as it was, its cut anew still held back.',
              () {
                expect(keptAtOpen, keptBefore);
              },
            );

            test(
              "then its fill reads its pages one by one, as before its map kept leads: the 82 of two items each from its turn up to your first batch's reply.",
              () {
                expect(pagesRead, 82);
              },
            );

            group(
              'and then the map\'s cut anew goes on and ends, and its fill is read again as it opens,',
              () {
                late List<Object?> stretches;
                late int mapReadAgain;
                late int pagesReadAgain;

                setUpAll(() async {
                  recutHeld.complete();
                  await until(
                    () => leadsKeptIn(kept),
                    what: 'the map cut anew to be kept',
                  );
                  stretches = stretchesKeptIn(kept);
                  final readsBefore = reads.count;
                  await world.chats.transcripts.map(member.chatId);
                  mapReadAgain = reads.count - readsBefore;
                  final model = await world
                      .watch(view: desktop)
                      .modelOf(member.chatId);
                  pagesReadAgain = await fillPagesOf(
                    world,
                    member.chatId,
                    () => world.models.fill(member.chatId, model.turn.fillKey!),
                  );
                });

                test(
                  'then its map is kept anew, each stretch with its lead.',
                  () {
                    expect(
                      stretches.where(
                        (stretch) => (stretch! as Map).containsKey('lead'),
                      ),
                      hasLength(stretches.length),
                    );
                  },
                );

                test('then its map read again reads no page.', () {
                  expect(mapReadAgain, 0);
                });

                test(
                  "then its fill reads twelve pages, skipping each run's middle.",
                  () {
                    expect(pagesReadAgain, 12);
                  },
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

/// Makes the map kept in [kept] one kept before its stretches kept their
/// leads (A171): its stretches without them, and no run.
Future<void> keptBeforeLeads(File kept) async {
  final json = jsonDecode(await kept.readAsString()) as Map<String, Object?>;
  await kept.writeAsString(
    jsonEncode({
      for (final MapEntry(:key, :value) in json.entries)
        if (key != 'run')
          key: key == 'stretches'
              ? [
                  for (final stretch in value! as List<Object?>)
                    {
                      for (final MapEntry(:key, :value)
                          in (stretch! as Map<String, Object?>).entries)
                        if (key != 'lead') key: value,
                    },
                ]
              : value,
    }),
  );
}

/// The stretches of the map kept in [kept], as it holds them now.
List<Object?> stretchesKeptIn(File kept) =>
    (jsonDecode(kept.readAsStringSync()) as Map<String, Object?>)['stretches']!
        as List<Object?>;

/// Whether each stretch of the map kept in [kept] keeps its lead now.
bool leadsKeptIn(File kept) => stretchesKeptIn(
  kept,
).every((stretch) => (stretch! as Map).containsKey('lead'));

/// Where line [index] of [lines], written one a line, starts: the bytes of
/// the lines before it.
int lineStartOf(List<String> lines, int index) =>
    utf8.encode(lines.take(index).map((line) => '$line\n').join()).length;

/// Which line the call [call] of batch [batch] is among the batches' lines,
/// each batch's your message, its forty calls each with its output, and
/// its reply ([batchTurn]).
int callLineOf({required int batch, required int call}) =>
    82 * (batch - 1) + 2 * call - 1;
