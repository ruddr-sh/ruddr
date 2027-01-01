import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until, untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/counted_reads.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart'
    show claudeCompaction, claudePrompt, claudeReply;
import 'support/link_lines.dart' show claudeOutput, claudeToolUse;
import 'support/model_world.dart';

/// A chat's model holds its newest page whole (A170; chat.md, A chat opens
/// filled): its turn and the history above it that fills the first view of
/// the devices' chat panel, kept with the turn and read from the
/// transcript's end only as far as it needs; the turn that ends joins it;
/// a member's chat carries none, and reads its own as it opens.
void main() {
  withServerpod('A chat\'s fill', (sessionBuilder, _) {
    var drafts = 0;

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

    /// A phone's view 720 high, its lines as long as the desktop's and its
    /// pieces as high.
    final phone = desktop.copyWith(form: 'phone', height: 720);

    /// Another desktop's view, 720 high, whose lines are 25 characters
    /// long, shorter than the first's: what fills it needn't fill that one.
    final narrowDesktop = desktop.copyWith(height: 720, textWidth: 250);

    /// A world whose pages stop at two items, read in windows shorter than
    /// a line, so that its newest page may begin at any (S824), or of 512
    /// bytes with [lookAhead], which one that grows for a line would read
    /// past, each page counted in [reads], as a long chat's are read in
    /// pages;
    /// its chats' maps kept by [maps] when given; after [after], stopped;
    /// its decisions' clock [now] when given; reading [lookAhead] bytes
    /// past a page's end for its calls' results when given; each read of a
    /// chat's recorded lines waiting for [recordedLinesWait] when given;
    /// its warming, once started, waiting for [warmingPace] before each
    /// chat when given; the devices' views kept across a restart with
    /// [keepsViews].
    Future<ModelWorld> worldOf(
      Reads reads, {
      MapKeeper? maps,
      ModelWorld? after,
      DateTime Function()? now,
      int? lookAhead,
      Future<void> Function(int chatId)? recordedLinesWait,
      Future<void> Function()? warmingPace,
      bool keepsViews = false,
    }) async => ModelWorld.start(
      sessionBuilder,
      after: after,
      maps: maps,
      now: now,
      recordedLinesWait: recordedLinesWait,
      warmingPace: warmingPace,
      keepsViews: keepsViews,
      roles: await teamRoles(),
      pager: (TranscriptAdapter adapter) {
        reads.count++;
        return lookAhead == null
            ? TranscriptPager(
                adapter: adapter,
                minItems: 2,
                window: 64,
                firstWindow: 64,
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

    /// How often [ask] reads a transcript itself, whatever the world's other
    /// chats read meanwhile, as a stream that opens reads every chat's.
    Future<int> lineReadsOf(Future<void> Function() ask) async {
      final reads = CountedReads(only: (path) => path.endsWith('.jsonl'));
      await reads.run(ask);
      return reads.ranges.length;
    }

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
      Future<void> Function() fills,
    ) async {
      final before = world.chats.transcripts.fillReads[chatId] ?? 0;
      await fills();
      return (world.chats.transcripts.fillReads[chatId] ?? 0) - before;
    }

    /// Waits until [stream] heard all [world] told of chat [chatId] till
    /// now: the reads of its turn under way, then your draft, told behind
    /// what they told.
    Future<void> heardOut(
      ModelWorld world,
      ModelStream stream,
      int chatId,
    ) async {
      await world.models.model(chatId);
      final draft = 'Draft ${++drafts}';
      await world.chats.agents.setDraft(chatId, draft);
      await stream.until(
        (events) => events.any(
          (event) => event.chatId == chatId && event.draft?.text == draft,
        ),
        what: "chat $chatId's draft $draft on the stream",
      );
    }

    /// How many times [stream] was told chat [chatId]'s turn again since its
    /// model.
    int turnsAgain(ModelStream stream, int chatId) => stream
        .after(chatId)
        .where((event) => event.kind == ChatModelEventKind.turn)
        .length;

    /// The path of chat [chatId]'s record, its transcript, in [world].
    Future<String> recordOf(ModelWorld world, int chatId) async =>
        (await world.chats.transcripts.transcriptsOf(chatId)).last.path;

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
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await worldOf(Reads());
          chat = await world.chatWith('app', [
            ...turnsOfYours(1, 6),
            ...callTurn(7, 'Run the tests.', reply: 'Running.'),
          ], last: 'Running.');
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream, and its turn comes kept whole,",
          () {
            late ChatModel model;

            setUpAll(() async {
              model = await world.wholeModelOf(
                world.watch(view: desktop),
                chat.chatId,
              );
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
            readsAsked = await lineReadsOf(
              () => world.chats.transcripts.turn(chat.chatId),
            );
          });

          test('then no page is read.', () {
            expect(readsAsked, 0);
          });
        });
      },
    );

    test(
      'Given a coordinator whose record holds six turns of yours, '
      'then your message "Run the tests.", three calls with a compaction after each of the first two, and its reply "Running.", '
      'when a desktop that tells its view 100 high opens the models\' stream, and its turn comes kept whole, '
      'then it holds the pieces that pass the view and one more, the calls and the compactions one of them, from your fifth message on (S1032).',
      () async {
        final world = await worldOf(Reads());
        final chat = await world.chatWith('app', [
          ...turnsOfYours(1, 6),
          claudePrompt('p7', 'Run the tests.', at(7, 0)),
          for (var n = 1; n <= 3; n++) ...[
            claudeToolUse('c$n', 'Bash', {'command': 'make $n'}, at(7, 4 * n)),
            claudeOutput('o$n', 'c$n', 'ok', at(7, 4 * n + 1)),
            if (n < 3)
              claudeCompaction(
                'k$n',
                at(7, 4 * n + 2),
                trigger: 'auto',
                before: 150000,
                after: 20000,
              ),
          ],
          claudeReply('r7', 'Running.', at(7, 30), tokens: 1000),
        ], last: 'Running.');

        final model = await world.wholeModelOf(
          world.watch(view: desktop),
          chat.chatId,
        );

        expect(drawnOf(model.turn.items).first, 'p5');
      },
    );

    test(
      'Given a coordinator whose record holds your message "Run the tests.", a call, a compaction and a call, then your message "And the lints." and its reply "Done.", '
      'then your message "Ship it.", one call and its reply "Shipped.", read a page of two at a time, one of which begins on the call after the compaction, '
      'when a desktop that tells its view 90 high opens the models\' stream, and its turn comes kept whole, '
      'then the calls on both sides of the compaction, the piece at its top, are held (S1032).',
      () async {
        final world = await worldOf(Reads());
        final chat = await world.chatWith('app', [
          ...turnsOfYours(1, 2),
          ...callTurn(7, 'Run the tests.'),
          claudeCompaction(
            'k1',
            at(7, 30),
            trigger: 'auto',
            before: 150000,
            after: 20000,
          ),
          claudeToolUse('c8', 'Bash', {'command': 'make again'}, at(7, 40)),
          claudeOutput('o8', 'c8', 'ok', at(7, 41)),
          claudePrompt('p9', 'And the lints.', at(9, 0)),
          claudeReply('r9', 'Done.', at(9, 30), tokens: 1000),
          ...callTurn(20, 'Ship it.', reply: 'Shipped.'),
        ], last: 'Shipped.');

        final model = await world.wholeModelOf(
          world.watch(view: desktop.copyWith(height: 90)),
          chat.chatId,
        );

        expect(drawnOf(model.turn.items), [
          'c7-call',
          'c8-call',
          'p9',
          'r9',
          'p20',
          'c20-call',
          'r20',
        ]);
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
          "when a desktop that tells its view 100 high opens the models' stream, and its turn comes kept whole,",
          () {
            late ChatModel model;

            setUpAll(() async {
              model = await world.wholeModelOf(
                world.watch(view: desktop),
                chat.chatId,
              );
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
          "when a desktop that tells its view 100 high opens the models' stream, and its turn comes kept whole,",
          () {
            late ChatModel model;

            setUpAll(() async {
              model = await world.wholeModelOf(
                world.watch(view: desktop),
                chat.chatId,
              );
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
      "and a desktop's stream open on its model for a view 720 high, its turn come kept whole,",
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
          tall = await world.wholeModelOf(
            world.watch(view: desktop.copyWith(height: 720)),
            chat.chatId,
          );
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream too, and its turn comes kept whole,",
          () {
            late ChatModel model;

            setUpAll(() async {
              model = await world.wholeModelOf(
                world.watch(view: desktop),
                chat.chatId,
              );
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
        late ModelWorld world;
        late Teammate member;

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
              readsAsked = await lineReadsOf(() async {
                fill = await world.models.fill(member.chatId, 'p0@a view gone');
              });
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
          "and a desktop opens the models' stream again, and its turn comes kept whole,",
          () {
            late ChatModel model;

            setUpAll(() async {
              await world.chats.team.detach(coordinator.token, 'implementer');
              await until(
                () =>
                    world.chats.list.rowOf(member.chatId)?.coordinatorChatId ==
                    null,
              );
              model = await world.wholeModelOf(
                world.watch(view: desktop),
                member.chatId,
              );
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

        group('when its coordinator lets it go from the team, '
            'and its turn comes kept whole,', () {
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
            turn = (await world.wholeModelOf(stream, member.chatId)).turn;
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
              "then it reads four times, each stretch between the runs' rests once, from where the map says it starts: the third batch's calls above its turn, the second's last four with its reply and your third message, the first's with its reply and your second, and your first message (S727).",
              () {
                expect(pagesRead, 4);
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
      'and its decision parser/p1 opened at 09:30:40.5, between the third batch\'s twentieth call and its 21st, and then its map read,',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          var clock = at(30, 40).add(const Duration(milliseconds: 500));
          world = await worldOf(Reads(), now: () => clock);
          chat = await world.chatWith('app', [
            ...batchTurn(1),
            ...batchTurn(2),
            ...batchTurn(3),
          ], last: 'Batch 3 done.');
          await world.world.decisions.open(
            chat.token,
            topic: 'parser',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Which parser?\n## A. Pratt {rec}\n## B. Recursive descent',
          );
          clock = at(40, 0);
          await world.chats.transcripts.map(chat.chatId);
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream, and its turn comes kept whole,",
          () {
            late List<String> held;

            setUpAll(() async {
              held = [
                for (final item in (await world.wholeModelOf(
                  world.watch(view: desktop),
                  chat.chatId,
                )).turn.items)
                  if (item.kind == ChatItemKind.decisionCard)
                    'card'
                  else if (item.kind == ChatItemKind.toolCall ||
                      item.kind == ChatItemKind.runRest)
                    item.id,
              ];
            });

            test(
              "then the chat's turn holds the decision's card where it came, between the run's twentieth call and the rest after it.",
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
          "when a desktop that tells its view 100 high opens the models' stream, and its turn comes kept whole,",
          () {
            late List<String> held;

            setUpAll(() async {
              held = [
                for (final item in (await world.wholeModelOf(
                  world.watch(view: desktop),
                  chat.chatId,
                )).turn.items)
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
          "when a desktop that tells its view 100 high opens the models' stream, and its turn comes kept whole,",
          () {
            late List<String> held;
            late int pagesRead;

            setUpAll(() async {
              late ChatModel model;
              pagesRead = await fillPagesOf(
                world,
                chat.chatId,
                () async => model = await world.wholeModelOf(
                  world.watch(view: desktop),
                  chat.chatId,
                ),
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
              "then it reads 41 pages, as its map no longer holds the card's line: the 39 of the third batch's run after the card one by one, the page that starts the run, and the page of your second batch's reply (S598).",
              () {
                expect(pagesRead, 41);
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
          world = await worldOf(
            Reads(),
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
                  mapReadAgain = await lineReadsOf(
                    () => world.chats.transcripts.map(member.chatId),
                  );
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
                  "then its fill reads four times, each stretch between the runs' rests once, from where the map says it starts (S727).",
                  () {
                    expect(pagesReadAgain, 4);
                  },
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds two batches, each your message "Run batch n.", forty calls with their outputs and its reply "Batch n done.", its map kept, '
      'then, while the server was stopped, your message "Run batch 3." and its forty calls with their outputs, its reply still to come, '
      "and the server started again, its turn's older pages and fill held back (S519),",
      () {
        late ModelWorld world;
        late Teammate chat;
        late Completer<void> olderHeld;

        setUpAll(() async {
          final maps = await Directory.systemTemp.createTemp('maps.');
          addTearDown(() => maps.delete(recursive: true));
          final before = await worldOf(
            Reads(),
            maps: MapKeeper(directory: maps.path),
          );
          chat = await before.chatWith('app', [
            ...batchTurn(1),
            ...batchTurn(2),
          ], last: 'Batch 2 done.');
          await before.chats.transcripts.map(chat.chatId);
          final record = (await before.chats.transcripts.transcriptsOf(
            chat.chatId,
          )).last.path;
          await before.close();
          await appendLines(record, batchTurn(3).take(81));
          world = await worldOf(
            Reads(),
            maps: MapKeeper(directory: maps.path),
            after: before,
          );
          olderHeld = Completer<void>();
          world.chats.transcripts.olderWait = () => olderHeld.future;
          addTearDown(() {
            if (!olderHeld.isCompleted) olderHeld.complete();
          });
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream,",
          () {
            late ModelStream stream;
            late ChatModel model;
            late int? pagesKept;
            late int fillsRead;

            setUpAll(() async {
              stream = world.watch(view: desktop);
              model = await stream.modelOf(chat.chatId);
              pagesKept = world.chats.transcripts.keptTurns[chat.chatId]?.pages;
              fillsRead = world.chats.transcripts.fillReads[chat.chatId] ?? 0;
            });

            test(
              "then the chat's model comes with its turn's newest page alone, batch 3's last call.",
              () {
                expect(drawnOf(model.turn.items), ['t3b40-call']);
              },
            );

            test(
              'then no page older than its newest is read for it yet, nor its fill.',
              () {
                expect((pagesKept, fillsRead), (1, 0));
              },
            );

            test(
              'then its model names no fill to read: its fill comes with its turn kept whole.',
              () {
                expect(model.turn.fillKey, isNull);
              },
            );

            group('and its turn is asked for again,', () {
              late ChatTurn again;

              setUpAll(() async {
                again = (await world.chats.transcripts.turn(chat.chatId)).turn;
              });

              test(
                "then it's its newest page still, batch 3's last call.",
                () {
                  expect(drawnOf(again.items), ['t3b40-call']);
                },
              );

              group('and then its older pages and fill are let go,', () {
                late ChatModel whole;

                setUpAll(() async {
                  olderHeld.complete();
                  whole = await world.wholeModelOf(stream, chat.chatId);
                });

                test(
                  'then the stream tells its turn again with its fill above it: batch 1\'s last four calls and reply, its run whole at the fill\'s top, your "Run batch 2.", its last four calls and reply, your "Run batch 3." and its last four calls (S598).',
                  () {
                    expect(drawnOf(whole.turn.items), [
                      't1b37-call',
                      't1b38-call',
                      't1b39-call',
                      't1b40-call',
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
                    ]);
                  },
                );
              });
            });
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds two batches, each your message "Run batch n.", forty calls with their outputs and its reply "Batch n done.", '
      'then, while the server was stopped, your message "Run batch 3." and its forty calls with their outputs, its reply still to come, '
      "and the server started again, its map never read, its turn's older pages and fill held back (S519),",
      () {
        late ModelWorld world;
        late Teammate chat;
        late Completer<void> olderHeld;

        setUpAll(() async {
          final maps = await Directory.systemTemp.createTemp('maps.');
          addTearDown(() => maps.delete(recursive: true));
          final before = await worldOf(
            Reads(),
            maps: MapKeeper(directory: maps.path),
          );
          chat = await before.chatWith('app', [
            ...batchTurn(1),
            ...batchTurn(2),
          ], last: 'Batch 2 done.');
          final record = (await before.chats.transcripts.transcriptsOf(
            chat.chatId,
          )).last.path;
          await before.close();
          await appendLines(record, batchTurn(3).take(81));
          world = await worldOf(
            Reads(),
            maps: MapKeeper(directory: maps.path),
            after: before,
          );
          olderHeld = Completer<void>();
          world.chats.transcripts.olderWait = () => olderHeld.future;
          addTearDown(() {
            if (!olderHeld.isCompleted) olderHeld.complete();
          });
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream,",
          () {
            late ModelStream stream;
            late ChatModel model;

            setUpAll(() async {
              stream = world.watch(view: desktop);
              model = await stream.modelOf(chat.chatId);
            });

            test(
              "then the chat's model comes with its turn's newest page alone, batch 3's last call.",
              () {
                expect(drawnOf(model.turn.items), ['t3b40-call']);
              },
            );

            group('and then its older pages and fill are let go,', () {
              late ChatModel whole;

              setUpAll(() async {
                olderHeld.complete();
                whole = await world.wholeModelOf(stream, chat.chatId);
              });

              test(
                'then the stream tells its turn again with its fill above it: batch 1\'s last four calls and reply, its run whole at the fill\'s top, your "Run batch 2.", its last four calls and reply, your "Run batch 3." and its last four calls (S598).',
                () {
                  expect(drawnOf(whole.turn.items), [
                    't1b37-call',
                    't1b38-call',
                    't1b39-call',
                    't1b40-call',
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
                  ]);
                },
              );
            });
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds two batches, each your message "Run batch n.", forty calls with their outputs and its reply "Batch n done.", '
      "and the server's warming done, "
      'then your message "Run batch 3." and its forty calls with their outputs read by its rail, no device holding the chat, its reply still to come, '
      'and the server stopped and started again (S519),',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          final maps = await Directory.systemTemp.createTemp('maps.');
          addTearDown(() => maps.delete(recursive: true));
          final before = await worldOf(
            Reads(),
            maps: MapKeeper(directory: maps.path),
          );
          final lines = [...batchTurn(1), ...batchTurn(2)];
          chat = await before.chatWith('app', lines, last: 'Batch 2 done.');
          before.chats.warming.start();
          await before.chats.warming.warmed;
          final record = (await before.chats.transcripts.transcriptsOf(
            chat.chatId,
          )).last.path;
          final third = batchTurn(3).take(81).toList();
          await appendLines(record, third);
          final kept = File('${maps.path}/${chat.chatId}.json');
          final thirtieth = lineStartOf([
            ...lines,
            ...third,
          ], callLineOf(batch: 3, call: 30));
          await until(
            () => cutToIn(kept) >= thirtieth,
            what: "the map kept past batch 3's thirtieth call",
          );
          await before.close();
          world = await worldOf(
            Reads(),
            maps: MapKeeper(directory: maps.path),
            after: before,
          );
        });

        group('when its turn is asked and kept whole,', () {
          late int? pagesKept;

          setUpAll(() async {
            await world.chats.transcripts.turn(chat.chatId);
            await world.chats.transcripts.keptWhole(chat.chatId);
            pagesKept = world.chats.transcripts.keptTurns[chat.chatId]?.pages;
          });

          test(
            'then it holds no page older than its newest: its map, kept as its rail read, tells its lead.',
            () {
              expect(pagesKept, 1);
            },
          );
        });
      },
    );

    group(
      'Given a member of a coordinator, whose record holds three batches, each your message "Run batch n.", forty calls with their outputs and its reply "Batch n done.", '
      "and its map kept, the server started again, its turn's older pages held back (S519),",
      () {
        late ModelWorld world;
        late Teammate member;
        late Completer<void> olderHeld;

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
          world = await worldOf(
            Reads(),
            maps: MapKeeper(directory: maps.path),
            after: before,
          );
          olderHeld = Completer<void>();
          world.chats.transcripts.olderWait = () => olderHeld.future;
          addTearDown(() {
            if (!olderHeld.isCompleted) olderHeld.complete();
          });
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream, "
          'and asks for the fill its model names, '
          'and then its older pages are let go,',
          () {
            late String? key;
            late ChatHistory filled;
            late ChatModel whole;

            setUpAll(() async {
              final stream = world.watch(view: desktop);
              key = (await stream.modelOf(member.chatId)).turn.fillKey;
              final filling = world.models.fill(member.chatId, key!);
              olderHeld.complete();
              filled = await filling;
              whole = await world.wholeModelOf(stream, member.chatId);
            });

            test(
              'then its turn told again names the fill its model came with.',
              () {
                expect(whole.turn.fillKey, allOf(isNotNull, key));
              },
            );

            test(
              'then the fill asked for answers under that key, with the history above its turn.',
              () {
                expect((filled.fillKey, filled.items.isNotEmpty), (key, true));
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds your message "Run batch 1." and its forty calls with their outputs, its reply still to come, '
      "and its turn's older pages and fill held back (S519),",
      () {
        late ModelWorld world;
        late Teammate chat;
        late Completer<void> olderHeld;

        setUpAll(() async {
          world = await worldOf(Reads());
          olderHeld = Completer<void>();
          world.chats.transcripts.olderWait = () => olderHeld.future;
          addTearDown(() {
            if (!olderHeld.isCompleted) olderHeld.complete();
          });
          chat = await world.chatWith(
            'app',
            batchTurn(1).take(81).toList(),
            last: 'Run batch 1.',
          );
        });

        group(
          'when its turn is asked, its rail then reads ten more calls with their outputs, more than a page holds, '
          'and its turn is asked again,',
          () {
            late ({ChatTurn turn, int? serial, int told}) first;
            late ({ChatTurn turn, int? serial, int told}) again;

            setUpAll(() async {
              final transcripts = world.chats.transcripts;
              first = await transcripts.turn(chat.chatId);
              final kept = transcripts.keptTurns[chat.chatId]!.items;
              final record = (await transcripts.transcriptsOf(
                chat.chatId,
              )).last.path;
              await appendLines(record, [
                for (var call = 41; call <= 50; call++) ...[
                  claudeToolUse('t1b$call', 'Bash', {
                    'command': 'echo $call',
                  }, at(10, 2 * call - 1)),
                  claudeOutput(
                    't1o$call',
                    't1b$call',
                    '$call',
                    at(10, 2 * call),
                  ),
                ],
              ]);
              await until(
                () => transcripts.keptTurns[chat.chatId]!.items >= kept + 10,
                what: 'its kept turn to take the ten calls',
              );
              again = await transcripts.turn(chat.chatId);
            });

            test(
              'then the second answer is the turn kept first still: the same serial and cursor.',
              () {
                expect(
                  [again.serial, again.turn.before],
                  [allOf(isNotNull, first.serial), first.turn.before],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds your message "Run the tests.", its Bash call `make test` running, and its replies "Update 1." to "Update 4.", '
      "and its pages looking 64 bytes past their end for their calls' results, "
      'and the read of its turn\'s newest page held back (S519),',
      () {
        late ModelWorld world;
        late Teammate chat;
        late Completer<void> readHeld;
        late Completer<void> readReached;

        setUpAll(() async {
          Completer<void>? holding;
          final pages = Reads();
          var pagesHeld = 0;
          world = await worldOf(
            pages,
            lookAhead: 64,
            // Held in its newest page's read: the first read of its
            // recorded lines once a page of it is read, where that page
            // reads to set before; never its map's, which the chat's
            // opening reads too, before any page (L503).
            recordedLinesWait: (chatId) async {
              final held = holding;
              if (held == null ||
                  chatId != chat.chatId ||
                  pages.count == pagesHeld) {
                return;
              }
              if (!readReached.isCompleted) readReached.complete();
              await untilDone(held.future, 'the read held back to go on');
            },
          );
          chat = await world.chatWith('app', [
            claudePrompt('p1', 'Run the tests.', at(1, 0)),
            claudeToolUse('c1', 'Bash', {'command': 'make test'}, at(1, 10)),
            for (var n = 1; n <= 4; n++)
              claudeReply(
                'u$n',
                'Update $n.',
                at(1, 10 + 10 * n),
                tokens: 1000,
              ),
          ], last: 'Update 4.');
          readReached = Completer<void>();
          pagesHeld = pages.count;
          readHeld = holding = Completer<void>();
          addTearDown(() {
            if (!readHeld.isCompleted) readHeld.complete();
          });
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream, "
          "and the call ends as its turn's newest page is read, "
          'and its turn comes kept whole,',
          () {
            late ChatTurn firstKept;
            late ChatTurn whole;

            setUpAll(() async {
              final transcripts = world.chats.transcripts;
              final stream = world.watch(view: desktop);
              await untilDone(
                readReached.future,
                "the read of its turn's newest page",
              );
              final told = transcripts.newestItems.first;
              final record = (await transcripts.transcriptsOf(
                chat.chatId,
              )).last.path;
              await appendLines(record, [
                claudeOutput('o1', 'c1', 'ok', at(2, 0)),
              ]);
              await untilDone(told, 'its rail to tell the call\'s end');
              readHeld.complete();
              firstKept = (await stream.modelOf(chat.chatId)).turn;
              whole = (await world.wholeModelOf(stream, chat.chatId)).turn;
            });

            test(
              'then the call, in the fill above its newest page, shows ended in its whole turn.',
              () {
                ChatItem? call(ChatTurn turn) => turn.items
                    .where(
                      (item) =>
                          item.kind == ChatItemKind.toolCall &&
                          item.toolCallId == 'c1',
                    )
                    .singleOrNull;
                expect(
                  (call(firstKept), call(whole)?.running),
                  (null, false),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds twenty turns of yours, '
      "and a desktop's stream open on its model for a view 100 high, its turn come kept whole, "
      'and the server warming its chats, the warming held before each chat it fills again,',
      () {
        String? record;
        final recordReads = CountedReads(only: (path) => path == record);
        late ModelWorld world;
        late Teammate chat;
        late ModelStream desktopStream;
        late Completer<void> held;

        setUpAll(() async {
          held = Completer<void>()..complete();
          addTearDown(() {
            if (!held.isCompleted) held.complete();
          });
          world = await recordReads.run(
            () => worldOf(Reads(), warmingPace: () => held.future),
          );
          chat = await world.chatWith(
            'app',
            turnsOfYours(1, 20),
            last: 'Answer 20.',
          );
          record = await recordOf(world, chat.chatId);
          desktopStream = world.watch(view: desktop);
          await world.wholeModelOf(desktopStream, chat.chatId);
          recordReads.run(world.chats.warming.start);
          await world.chats.warming.warmed;
          held = Completer<void>();
        });

        group(
          "when a phone that tells its view 720 high opens the models' stream,",
          () {
            late ModelStream phoneStream;
            late ChatModel model;
            late int? keptBefore;
            late int? keptAfter;
            late int fillPages;
            late int recordBytes;

            setUpAll(() async {
              keptBefore = (await world.chats.transcripts.turn(
                chat.chatId,
              )).serial;
              final bytesBefore = recordReads.bytes;
              fillPages = await fillPagesOf(
                world,
                chat.chatId,
                () => recordReads.run(() async {
                  phoneStream = world.watch(view: phone);
                  model = await phoneStream.modelOf(chat.chatId);
                }),
              );
              recordBytes = recordReads.bytes - bytesBefore;
              keptAfter = (await world.chats.transcripts.turn(
                chat.chatId,
              )).serial;
            });

            test(
              "then the phone's model holds the chat's turn as kept for the desktop's view, from your eighteenth message on (S521).",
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

            test(
              "then the chat's turn is served as kept, nothing of its record read again.",
              () {
                expect(
                  [keptAfter, fillPages, recordBytes],
                  [keptBefore, 0, 0],
                );
              },
            );

            group('and the warming goes on,', () {
              late ChatTurn phoneTurn;
              late ChatTurn desktopTurn;

              setUpAll(() async {
                held.complete();
                await world.chats.warming.caughtUp;
                bool toldAgain(ModelStream stream) => stream
                    .after(chat.chatId)
                    .any((event) => event.kind == ChatModelEventKind.turn);
                await phoneStream.until(
                  (_) => toldAgain(phoneStream),
                  what: "the chat's turn told again on the phone's stream",
                );
                await desktopStream.until(
                  (_) => toldAgain(desktopStream),
                  what: "the chat's turn told again on the desktop's stream",
                );
                phoneTurn = phoneStream.heldTurnOf(chat.chatId)!;
                desktopTurn = desktopStream.heldTurnOf(chat.chatId)!;
              });

              test(
                "then the phone's stream tells the chat's turn again, kept anew with what fills the taller view, from your second turn's reply on.",
                () {
                  expect(drawnOf(phoneTurn.items), [
                    'r2',
                    for (var turn = 3; turn <= 20; turn++) ...[
                      'p$turn',
                      'r$turn',
                    ],
                  ]);
                },
              );

              test(
                "then the desktop's stream tells it again too, as the phone's holds it (A170).",
                () {
                  expect(drawnOf(desktopTurn.items), drawnOf(phoneTurn.items));
                },
              );
            });
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds twenty turns of yours, '
      'and its turn kept whole by the server warming its chats before any device told its view, '
      'and the warming held before each chat it fills again,',
      () {
        String? record;
        final recordReads = CountedReads(only: (path) => path == record);
        late ModelWorld world;
        late Teammate chat;
        late Completer<void> held;

        setUpAll(() async {
          held = Completer<void>()..complete();
          addTearDown(() {
            if (!held.isCompleted) held.complete();
          });
          world = await recordReads.run(
            () => worldOf(Reads(), warmingPace: () => held.future),
          );
          chat = await world.chatWith(
            'app',
            turnsOfYours(1, 20),
            last: 'Answer 20.',
          );
          record = await recordOf(world, chat.chatId);
          recordReads.run(world.chats.warming.start);
          await world.chats.warming.warmed;
          await world.chats.warming.caughtUp;
          held = Completer<void>();
        });

        group(
          "when a phone that tells its view 720 high opens the models' stream, the first device to,",
          () {
            late ModelStream phoneStream;
            late ChatModel model;
            late int? keptBefore;
            late int? keptAfter;
            late int fillPages;
            late int recordBytes;

            setUpAll(() async {
              keptBefore = (await world.chats.transcripts.turn(
                chat.chatId,
              )).serial;
              final bytesBefore = recordReads.bytes;
              fillPages = await fillPagesOf(
                world,
                chat.chatId,
                () => recordReads.run(() async {
                  phoneStream = world.watch(view: phone);
                  model = await phoneStream.modelOf(chat.chatId);
                }),
              );
              recordBytes = recordReads.bytes - bytesBefore;
              keptAfter = (await world.chats.transcripts.turn(
                chat.chatId,
              )).serial;
            });

            test(
              "then the phone's model holds the chat's turn as the warming kept it, your twentieth message and its reply (S521).",
              () {
                expect(drawnOf(model.turn.items), ['p20', 'r20']);
              },
            );

            test(
              "then the chat's turn is served as kept, nothing of its record read again.",
              () {
                expect(
                  [keptAfter, fillPages, recordBytes],
                  [keptBefore, 0, 0],
                );
              },
            );

            group('and the warming goes on,', () {
              late ChatTurn phoneTurn;

              setUpAll(() async {
                held.complete();
                await world.chats.warming.caughtUp;
                await phoneStream.until(
                  (_) => phoneStream
                      .after(chat.chatId)
                      .any((event) => event.kind == ChatModelEventKind.turn),
                  what: "the chat's turn told again on the phone's stream",
                );
                phoneTurn = phoneStream.heldTurnOf(chat.chatId)!;
              });

              test(
                "then the phone's stream tells the chat's turn again, kept anew with what fills its view, from your second turn's reply on.",
                () {
                  expect(drawnOf(phoneTurn.items), [
                    'r2',
                    for (var turn = 3; turn <= 20; turn++) ...[
                      'p$turn',
                      'r$turn',
                    ],
                  ]);
                },
              );
            });
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds twenty turns of yours, '
      "and a desktop's stream that held its model for a view 720 high, its turn come kept whole, closed, "
      'and the server warming its chats,',
      () {
        String? record;
        final recordReads = CountedReads(only: (path) => path == record);
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await recordReads.run(() => worldOf(Reads()));
          chat = await world.chatWith(
            'app',
            turnsOfYours(1, 20),
            last: 'Answer 20.',
          );
          record = await recordOf(world, chat.chatId);
          final tallStream = world.watch(
            view: desktop.copyWith(height: 720),
          );
          await world.wholeModelOf(tallStream, chat.chatId);
          await tallStream.cancel();
          recordReads.run(world.chats.warming.start);
          await world.chats.warming.warmed;
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream, and the warming catches up,",
          () {
            late ChatModel model;
            late int fillPages;
            late int recordBytes;

            setUpAll(() async {
              final bytesBefore = recordReads.bytes;
              fillPages = await fillPagesOf(
                world,
                chat.chatId,
                () => recordReads.run(() async {
                  model = await world.watch(view: desktop).modelOf(chat.chatId);
                  await world.chats.warming.caughtUp;
                }),
              );
              recordBytes = recordReads.bytes - bytesBefore;
            });

            test(
              "then the desktop's model holds the pieces that pass its view and one more alone, from your eighteenth message on.",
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

            test(
              "then nothing of the chat's record is read again: the turn kept for the taller view stays, its fill holding what fills the shorter one (S521).",
              () {
                expect([fillPages, recordBytes], [0, 0]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds twenty turns of yours, '
      "and its turn kept whole for a desktop's view 100 high, the desktop's stream closed, "
      'and the server warming its chats, the warming held before each chat it fills again,',
      () {
        final reads = Reads();
        late ModelWorld world;
        late Teammate chat;
        var holdsWarming = false;
        var holdsLines = false;
        final narrowRefills = Completer<void>();
        final desktopRefillWaits = Completer<void>();
        final desktopRefills = Completer<void>();
        final narrowReadsLines = Completer<void>();
        final narrowReadEnds = Completer<void>();

        setUpAll(() async {
          addTearDown(() {
            for (final hold in [
              narrowRefills,
              desktopRefills,
              narrowReadEnds,
            ]) {
              if (!hold.isCompleted) hold.complete();
            }
          });
          world = await worldOf(
            reads,
            warmingPace: () async {
              if (!holdsWarming) return;
              // Held as the view a fill fills is the narrow desktop's, till
              // its fill may be read; then as it's the first's.
              if (world.chats.transcripts.fillView?.call()?.height ==
                  narrowDesktop.height) {
                return narrowRefills.future;
              }
              if (!desktopRefillWaits.isCompleted) {
                desktopRefillWaits.complete();
              }
              await desktopRefills.future.timeout(
                const Duration(seconds: 30),
              );
            },
            recordedLinesWait: (_) async {
              if (!holdsLines) return;
              holdsLines = false;
              narrowReadsLines.complete();
              await narrowReadEnds.future.timeout(
                const Duration(seconds: 30),
              );
            },
          );
          chat = await world.chatWith(
            'app',
            turnsOfYours(1, 20),
            last: 'Answer 20.',
          );
          final desktopStream = world.watch(view: desktop);
          await world.wholeModelOf(desktopStream, chat.chatId);
          await desktopStream.cancel();
          world.chats.warming.start();
          await world.chats.warming.warmed;
          holdsWarming = true;
        });

        group(
          "when another desktop, its view 720 high and its lines 25 characters long, opens the models' stream, "
          "and closes it as the warming reads the chat's fill for its view, "
          'and the first desktop opens it again alone before that read ends,',
          () {
            late ChatModel desktopModel;
            late ChatTurn keptOnceRead;
            late int fillPages;

            setUpAll(() async {
              final narrowStream = world.watch(view: narrowDesktop);
              await narrowStream.modelOf(chat.chatId);
              holdsLines = true;
              narrowRefills.complete();
              await narrowReadsLines.future.timeout(
                const Duration(seconds: 30),
              );
              await narrowStream.cancel();
              desktopModel = await world
                  .watch(view: desktop)
                  .modelOf(chat.chatId);
              narrowReadEnds.complete();
              // The narrow desktop's fill read and done: the warming waits before
              // filling the chat again for the desktop's view.
              await desktopRefillWaits.future.timeout(
                const Duration(seconds: 30),
              );
              keptOnceRead = (await world.chats.transcripts.turn(
                chat.chatId,
              )).turn;
              fillPages = await fillPagesOf(world, chat.chatId, () async {
                desktopRefills.complete();
                await world.chats.warming.caughtUp;
              });
            });

            test(
              "then the first desktop's model holds the chat's turn as kept for its view, from your eighteenth message on.",
              () {
                expect(drawnOf(desktopModel.turn.items), [
                  'p18',
                  'r18',
                  'p19',
                  'r19',
                  'p20',
                  'r20',
                ]);
              },
            );

            test(
              "then the chat's turn stays kept for the first desktop's view once the other's fill is read, a fill read for a view that moved as it was read never kept (S521; SPEC 12.5).",
              () {
                expect(drawnOf(keptOnceRead.items), [
                  'p18',
                  'r18',
                  'p19',
                  'r19',
                  'p20',
                  'r20',
                ]);
              },
            );

            test(
              "then the warming reads nothing again for the first desktop's view, which the fill kept fills.",
              () {
                expect(fillPages, 0);
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds twenty turns of yours, '
      "and a phone's stream for a view 720 high and a desktop's for a view 100 high open on its model together, "
      'and the server stopped and started again, its warming keeping its turn whole for the views kept across the restart,',
      () {
        String? record;
        final recordReads = CountedReads(only: (path) => path == record);
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          final before = await worldOf(Reads(), keepsViews: true);
          chat = await before.chatWith(
            'app',
            turnsOfYours(1, 20),
            last: 'Answer 20.',
          );
          record = await recordOf(before, chat.chatId);
          await before.watch(view: phone).modelOf(chat.chatId);
          await before.watch(view: desktop).modelOf(chat.chatId);
          await before.close();
          world = await recordReads.run(
            () => worldOf(Reads(), after: before, keepsViews: true),
          );
          recordReads.run(world.chats.warming.start);
          await world.chats.warming.warmed;
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream alone, the warming catching up, "
          'and the phone opens it again, the warming catching up again,',
          () {
            late ChatModel desktopModel;
            late ChatModel phoneModel;
            late int fillPages;
            late int recordBytes;

            setUpAll(() async {
              final bytesBefore = recordReads.bytes;
              fillPages = await fillPagesOf(
                world,
                chat.chatId,
                () => recordReads.run(() async {
                  desktopModel = await world
                      .watch(view: desktop)
                      .modelOf(chat.chatId);
                  await world.chats.warming.caughtUp;
                  phoneModel = await world
                      .watch(view: phone)
                      .modelOf(chat.chatId);
                  await world.chats.warming.caughtUp;
                }),
              );
              recordBytes = recordReads.bytes - bytesBefore;
            });

            test(
              "then nothing of the chat's record is read again either time (S521).",
              () {
                expect([fillPages, recordBytes], [0, 0]);
              },
            );

            test(
              "then the desktop's model holds what fills the phone's view too, the last a phone told, from your second turn's reply on (S614).",
              () {
                expect(drawnOf(desktopModel.turn.items), [
                  'r2',
                  for (var turn = 3; turn <= 20; turn++) ...[
                    'p$turn',
                    'r$turn',
                  ],
                ]);
              },
            );

            test(
              "then the phone's model holds what fills the taller view, from your second turn's reply on.",
              () {
                expect(drawnOf(phoneModel.turn.items), [
                  'r2',
                  for (var turn = 3; turn <= 20; turn++) ...[
                    'p$turn',
                    'r$turn',
                  ],
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds twenty turns of yours, '
      "and a phone's stream for a view 720 high and a desktop's for a view 100 high that each held its model, both closed, "
      'and the server warming its chats, the warming held before each chat it fills again,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late Completer<void> held;

        setUpAll(() async {
          held = Completer<void>()..complete();
          addTearDown(() {
            if (!held.isCompleted) held.complete();
          });
          world = await worldOf(Reads(), warmingPace: () => held.future);
          chat = await world.chatWith(
            'app',
            turnsOfYours(1, 20),
            last: 'Answer 20.',
          );
          for (final view in [phone, desktop]) {
            final stream = world.watch(view: view);
            await world.wholeModelOf(stream, chat.chatId);
            await stream.cancel();
          }
          world.chats.warming.start();
          await world.chats.warming.warmed;
          await world.chats.warming.caughtUp;
        });

        group(
          "when the desktop opens the models' stream alone, "
          'and the phone opens it too, '
          'and both close it and the desktop opens it again alone, '
          "and the warming goes on once each holds the chat's model,",
          () {
            late List<int> toldAgain;
            late List<ChatTurn> turns;

            setUpAll(() async {
              final open = <ModelStream>[];
              final all = <ModelStream>[];
              Future<void> opens(ChatView view) async {
                held = Completer<void>();
                final stream = world.watch(view: view);
                open.add(stream);
                all.add(stream);
                await stream.modelOf(chat.chatId);
                held.complete();
                await world.chats.warming.caughtUp;
                for (final each in open) {
                  await heardOut(world, each, chat.chatId);
                }
              }

              await opens(desktop);
              await opens(phone);
              for (final stream in open) {
                await stream.cancel();
              }
              open.clear();
              await opens(desktop);
              toldAgain = [
                for (final stream in all) turnsAgain(stream, chat.chatId),
              ];
              turns = [
                for (final stream in all) stream.heldTurnOf(chat.chatId)!,
              ];
            });

            test(
              "then none of their streams is told the chat's turn again (S614).",
              () {
                expect(toldAgain, [0, 0, 0]);
              },
            );

            test(
              "then each of them holds what fills the phone's view, from your second turn's reply on.",
              () {
                expect(
                  [for (final turn in turns) drawnOf(turn.items).first],
                  ['r2', 'r2', 'r2'],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator in app whose record holds twenty turns of yours, '
      'and one in harbor whose record holds two, '
      "and a desktop's stream open on their models for a view 100 high, their turns come kept whole, "
      'and the server warming its chats, the warming held before each chat it fills again,',
      () {
        late ModelWorld world;
        late Teammate app;
        late Teammate harbor;
        late ModelStream before;
        late Completer<void> held;

        setUpAll(() async {
          held = Completer<void>()..complete();
          addTearDown(() {
            if (!held.isCompleted) held.complete();
          });
          world = await worldOf(Reads(), warmingPace: () => held.future);
          app = await world.chatWith(
            'app',
            turnsOfYours(1, 20),
            last: 'Answer 20.',
          );
          harbor = await world.chatWith(
            'harbor',
            turnsOfYours(1, 2),
            last: 'Answer 2.',
          );
          before = world.watch(view: desktop);
          await world.wholeModelOf(before, app.chatId);
          await world.wholeModelOf(before, harbor.chatId);
          world.chats.warming.start();
          await world.chats.warming.warmed;
          await world.chats.warming.caughtUp;
          held = Completer<void>();
        });

        group(
          "when the desktop, its window made 720 high, opens the models' stream again, "
          'and the warming goes on once it holds their models,',
          () {
            late ModelStream after;

            setUpAll(() async {
              await before.cancel();
              after = world.watch(view: desktop.copyWith(height: 720));
              await after.modelOf(app.chatId);
              await after.modelOf(harbor.chatId);
              held.complete();
              await world.chats.warming.caughtUp;
              await heardOut(world, after, app.chatId);
              await heardOut(world, after, harbor.chatId);
            });

            test(
              "then the turn of the chat in app is told once more, with what fills the taller view, from your second turn's reply on.",
              () {
                expect(
                  [
                    turnsAgain(after, app.chatId),
                    drawnOf(after.heldTurnOf(app.chatId)!.items).first,
                  ],
                  [1, 'r2'],
                );
              },
            );

            test(
              'then the turn of the chat in harbor, whole already, is not told again (S614).',
              () {
                expect(
                  [
                    turnsAgain(after, harbor.chatId),
                    drawnOf(after.heldTurnOf(harbor.chatId)!.items),
                  ],
                  [
                    0,
                    ['p1', 'r1', 'p2', 'r2'],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds twenty turns of yours, '
      "and a phone's stream for a view 720 high and a desktop's for a view 100 high that each held its model, both closed, "
      'and every app unpaired since,',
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
          for (final view in [phone, desktop]) {
            final stream = world.watch(view: view);
            await world.wholeModelOf(stream, chat.chatId);
            await stream.cancel();
          }
          await world.pairing.reset();
        });

        group("when the desktop opens the models' stream,", () {
          late ChatModel model;

          setUpAll(() async {
            model = await world.watch(view: desktop).modelOf(chat.chatId);
          });

          test(
            "then its model holds the pieces that pass its view and one more alone, the phone's view gone, from your eighteenth message on (S614).",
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
        });
      },
    );

    group(
      'Given a coordinator whose record holds twenty turns of yours, '
      "and a desktop's stream that held its model for a view 720 high, closed, "
      'and every app unpaired, '
      'and the same desktop connected again since, '
      'and the server stopped and started again, its warming done, held before each chat it fills again,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late Completer<void> held;

        setUpAll(() async {
          held = Completer<void>()..complete();
          addTearDown(() {
            if (!held.isCompleted) held.complete();
          });
          final before = await worldOf(Reads(), keepsViews: true);
          chat = await before.chatWith(
            'app',
            turnsOfYours(1, 20),
            last: 'Answer 20.',
          );
          final paired = before.watch(view: desktop.copyWith(height: 720));
          await before.wholeModelOf(paired, chat.chatId);
          await paired.cancel();
          await before.pairing.reset();
          await before.wholeModelOf(
            before.watch(view: desktop.copyWith(height: 720)),
            chat.chatId,
          );
          await before.close();
          world = await worldOf(
            Reads(),
            after: before,
            keepsViews: true,
            warmingPace: () => held.future,
          );
          world.chats.warming.start();
          await world.chats.warming.warmed;
          await world.chats.warming.caughtUp;
          held = Completer<void>();
        });

        group(
          "when the desktop opens the models' stream, "
          "and the warming goes on once it holds the chat's model,",
          () {
            late ChatModel model;
            late int toldAgain;

            setUpAll(() async {
              final stream = world.watch(view: desktop.copyWith(height: 720));
              model = await stream.modelOf(chat.chatId);
              held.complete();
              await world.chats.warming.caughtUp;
              await heardOut(world, stream, chat.chatId);
              toldAgain = turnsAgain(stream, chat.chatId);
            });

            test(
              "then its model holds what fills its view already, from your second turn's reply on (S614).",
              () {
                expect(drawnOf(model.turn.items).first, 'r2');
              },
            );

            test("then the chat's turn isn't told again.", () {
              expect(toldAgain, 0);
            });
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
  await kept.writeAsString(
    [
      for (final json in linesKeptIn(kept))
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
    ].join('\n'),
  );
}

/// The lines of the map kept in [kept], as it holds them now: the map
/// whole, then what each cut added (S789), without one still being written.
List<Map<String, Object?>> linesKeptIn(File kept) {
  final lines = <Map<String, Object?>>[];
  for (final line in kept.readAsLinesSync()) {
    try {
      lines.add(jsonDecode(line) as Map<String, Object?>);
    } on FormatException {
      if (lines.isEmpty) rethrow;
    }
  }
  return lines;
}

/// The stretches of the map kept in [kept], as it holds them now.
List<Object?> stretchesKeptIn(File kept) => [
  for (final line in linesKeptIn(kept)) ...line['stretches']! as List<Object?>,
];

/// Whether each stretch of the map kept in [kept] keeps its lead now.
bool leadsKeptIn(File kept) => stretchesKeptIn(
  kept,
).every((stretch) => (stretch! as Map).containsKey('lead'));

/// Where the map kept in [kept] is cut to in its transcript, the newest
/// offset its cut reached.
int cutToIn(File kept) {
  final cutTo = linesKeptIn(kept).last['cutTo']! as Map<String, Object?>;
  return [
    for (final value in cutTo.values)
      (value! as Map<String, Object?>)['offset']! as int,
  ].fold(0, (most, offset) => offset > most ? offset : most);
}

/// Where line [index] of [lines], written one a line, starts: the bytes of
/// the lines before it.
int lineStartOf(List<String> lines, int index) =>
    utf8.encode(lines.take(index).map((line) => '$line\n').join()).length;

/// Which line the call [call] of batch [batch] is among the batches' lines,
/// each batch's your message, its forty calls each with its output, and
/// its reply ([batchTurn]).
int callLineOf({required int batch, required int call}) =>
    82 * (batch - 1) + 2 * call - 1;
