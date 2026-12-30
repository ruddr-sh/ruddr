import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/timing/call_timing.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/held_reads.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show
        claudePrompt,
        claudeReply,
        claudeWork,
        codexCommandCall,
        codexCommandOutput,
        codexCompaction,
        codexPrompt,
        codexReply,
        codexSettings,
        codexTokenCount;

/// A chat's newest page, kept (S140, S151; chat.md, An active chat opens
/// at once): every chat's but an archived one's, built once with its
/// cursor, grows with the lines its rail's tail reads, and is built again
/// once a page read now begins later, opened or not (S824); a line the tail
/// hasn't told yet, a reply, a call's output or a compaction, is in the
/// page as a page read now has it; a page asked with a cursor its kept turn
/// doesn't hold is read as before; the page and the stream after it agree;
/// an archived chat's is let go, and an ended chat's kept; and as the server
/// starts, every kept chat's newest page and the active chats' maps are
/// built in the background, one at a time, never in a request's way, a chat
/// whose decision waits on you among the active.

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

void main() {
  withServerpod('A chat\'s newest page, kept', (sessionBuilder, _) {
    /// Each page a world reads, counted in [reads], stopping at [minItems]
    /// items, read in windows of [window] bytes when given, scanning
    /// [maxScan] bytes at most when given.
    TranscriptPager Function(TranscriptAdapter adapter) pagerOf(
      Reads reads, {
      required int minItems,
      int? window,
      int? maxScan,
    }) => (adapter) {
      reads.count++;
      return TranscriptPager(
        adapter: adapter,
        minItems: minItems,
        window: window ?? 1024 * 1024,
        firstWindow: window ?? 64 * 1024,
        maxScan: maxScan ?? 8 * 1024 * 1024,
      );
    };

    /// A chat services world whose pages stop at [minItems] items, read in
    /// windows of [window] bytes and scanning [maxScan] bytes at most when
    /// given, each page it reads counted in [reads], a kept turn holding
    /// [turnPages] pages older than its newest at most, on the clock [now],
    /// each chat's map kept by [maps]; the warming, once started, waits for
    /// [warmingPace] before each chat. On [core] and its [terminals], it's a
    /// server started again on the hc a first one left.
    Future<ChatWorld> worldOf(
      Reads reads, {
      int minItems = 50,
      int? window,
      int? maxScan,
      int turnPages = 20,
      DateTime Function()? now,
      MapKeeper? maps,
      Future<void> Function()? warmingPace,
      FakeHcCore? core,
      FakeTerminals? terminals,
    }) => ChatWorld.start(
      sessionBuilder,
      now: now,
      maps: maps,
      warmingPace: warmingPace,
      core: core,
      terminals: terminals,
      turnPages: turnPages,
      pager: pagerOf(
        reads,
        minItems: minItems,
        window: window,
        maxScan: maxScan,
      ),
    );

    /// Done once the rail's tail of [agent]'s chat in [world] made each
    /// switch asked of it and told all its record holds: at once with no
    /// live agent.
    Future<void> tailSettled(ChatWorld world, AgentView agent) async =>
        (await world.transcripts.tailOf(agent.chatId))?.close();

    /// Gives [agent], in [world]'s [chats], its agent in [state], a record
    /// of [session] at [path], else in a scratch folder, holding [lines],
    /// last written at [writtenAt] when given; waits until its row shows
    /// the record's last message, [last], and its rail's tail told all of
    /// it. Returns the record's path.
    Future<String> recordOf(
      ChatWorld chats,
      AgentView agent,
      List<String> lines, {
      String session = 'session',
      String? path,
      required String last,
      required String state,
      DateTime? writtenAt,
    }) async {
      chats.terminals.status(agent.id, state);
      await until(
        () =>
            chats.agents.agents[agent.id]?.status?.state ==
            AgentState.values.byName(state),
      );
      final record = path ?? '${(await scratchFolder()).path}/$session.jsonl';
      await writeLines(record, lines);
      if (writtenAt != null) await File(record).setLastModified(writtenAt);
      await chats.labelSession(agent.id, sessionId: session, path: record);
      await until(
        () => chats.list.rowOf(agent.chatId)?.latestMessage == last,
        what: 'the row of chat ${agent.chatId} to read "$last"',
      );
      // Its row may read it from the record before its rail's tail follows
      // it, which lets go of a turn kept before (S140): a page asked twice
      // across that is read twice (L558).
      await untilDone(
        tailSettled(chats, agent),
        'the rail\'s tail of chat ${agent.chatId} to read its record',
      );
      return record;
    }

    /// Launches a [kind] chat in [world] whose record of [session], at
    /// [path] when given, holds [lines], as [recordOf] gives it. Returns
    /// its agent and its record's path.
    Future<(AgentView, String)> chatOf(
      ChatWorld world,
      List<String> lines, {
      String session = 'session',
      String? path,
      required AgentKind kind,
      required String last,
      required String state,
      DateTime? writtenAt,
    }) async {
      final agent = await world.launch(kind: kind);
      final record = await recordOf(
        world,
        agent,
        lines,
        session: session,
        path: path,
        last: last,
        state: state,
        writtenAt: writtenAt,
      );
      return (agent, record);
    }

    /// The cursor that asks for the older page of [agent]'s chat in
    /// [world] that holds call [callId], once its turn is kept whole.
    Future<String> cursorHolding(
      ChatWorld world,
      AgentView agent,
      String callId,
    ) async {
      var page = await world.streams.page(agent.chatId);
      await world.transcripts.keptWhole(agent.chatId);
      final holding = <String>[];
      while (page.before != null) {
        final before = page.before!;
        page = await world.streams.page(agent.chatId, before: before);
        if (page.items.any(
          (item) =>
              item.kind == ChatItemKind.toolCall && item.toolCallId == callId,
        )) {
          holding.add(before);
        }
      }
      return holding.single;
    }

    /// The ids of [page]'s items, in its order.
    List<String> idsOf(ChatPage page) => [
      for (final item in page.items) item.id,
    ];

    /// The texts of [page]'s items, in its order.
    List<String?> textsOf(ChatPage page) => [
      for (final item in page.items) item.text,
    ];

    group(
      'Given a working Claude chat whose record holds your message "Plan the parser." and its reply "Planned.", its newest page read once,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;
        late ChatPage first;

        setUpAll(() async {
          world = await worldOf(reads);
          (agent, _) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            last: 'Planned.',
            kind: AgentKind.claude,
            state: 'working',
          );
          first = await world.streams.page(agent.chatId);
        });

        group('when its newest page is asked again,', () {
          late ChatPage again;
          late int read;

          setUpAll(() async {
            reads.count = 0;
            again = await world.streams.page(agent.chatId);
            read = reads.count;
          });

          test('then its transcript is read for no page.', () {
            expect(read, 0);
          });

          test(
            'then it holds what the first did: your message and its reply.',
            () {
              expect(
                [textsOf(again), textsOf(first)],
                [
                  ['Plan the parser.', 'Planned.'],
                  ['Plan the parser.', 'Planned.'],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a working Claude chat whose record holds your message "Plan the parser." and its reply "Planned.", its newest page kept, and its rail\'s reads of the record held,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late HeldReads held;

        setUpAll(() async {
          path = '${(await scratchFolder()).path}/session.jsonl';
          held = HeldReads(path);
          world = await held.run(() => worldOf(reads));
          addTearDown(held.release);
          (agent, _) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            path: path,
            kind: AgentKind.claude,
            last: 'Planned.',
            state: 'working',
          );
          await world.streams.page(agent.chatId);
          held.hold();
        });

        group(
          'when its agent writes its reply "Shipped." and the newest page is asked before its rail reads it,',
          () {
            late ChatPage page;

            setUpAll(() async {
              await appendLines(path, [
                claudeReply(
                  'r2',
                  'Shipped.',
                  DateTime.utc(2026, 11, 20, 9, 2),
                  tokens: 1100,
                ),
              ]);
              await held.held;
              page = await world.streams.page(agent.chatId);
            });

            test(
              'then the page holds it after your message and "Planned.".',
              () {
                expect(textsOf(page), [
                  'Plan the parser.',
                  'Planned.',
                  'Shipped.',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a working Codex chat whose record holds your message "Run the tests." and its call "dart test", running, its newest page kept, and its rail\'s reads of the record held,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late HeldReads held;

        setUpAll(() async {
          path = '${(await scratchFolder()).path}/session.jsonl';
          held = HeldReads(path);
          world = await held.run(() => worldOf(reads));
          addTearDown(held.release);
          (agent, _) = await chatOf(
            world,
            [
              codexPrompt(
                'p1',
                'Run the tests.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              codexCommandCall(
                'call-1',
                'dart test',
                DateTime.utc(2026, 11, 20, 9, 1),
              ),
            ],
            path: path,
            kind: AgentKind.codex,
            last: 'Run the tests.',
            state: 'working',
          );
          await world.streams.page(agent.chatId);
          held.hold();
        });

        group(
          'when the call\'s output "All tests passed." is written and the newest page is asked before its rail reads it,',
          () {
            late ChatPage page;

            setUpAll(() async {
              await appendLines(path, [
                codexCommandOutput(
                  'call-1',
                  'All tests passed.',
                  DateTime.utc(2026, 11, 20, 9, 2),
                ),
              ]);
              await held.held;
              page = await world.streams.page(agent.chatId);
            });

            test(
              'then the page holds your message alone: the output took the running call away.',
              () {
                expect(idsOf(page), ['p1']);
              },
            );
          },
        );
      },
    );

    group(
      'Given a working Codex chat whose record holds your message "Review the parser." and its context read at 25,000 tokens, its newest page kept, and its rail\'s reads of the record held,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late HeldReads held;

        setUpAll(() async {
          path = '${(await scratchFolder()).path}/session.jsonl';
          held = HeldReads(path);
          world = await held.run(() => worldOf(reads));
          addTearDown(held.release);
          (agent, _) = await chatOf(
            world,
            [
              codexPrompt(
                'p1',
                'Review the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              codexTokenCount(25000, DateTime.utc(2026, 11, 20, 9, 1)),
            ],
            path: path,
            kind: AgentKind.codex,
            last: 'Review the parser.',
            state: 'working',
          );
          await world.streams.page(agent.chatId);
          held.hold();
        });

        group(
          'when its compaction is written and the newest page is asked before its rail reads it,',
          () {
            late ChatPage page;

            setUpAll(() async {
              await appendLines(path, [
                codexCompaction('compacted', DateTime.utc(2026, 11, 20, 9, 2)),
              ]);
              await held.held;
              page = await world.streams.page(agent.chatId);
            });

            test(
              'then the page\'s compaction holds the 25,000 tokens of context before it.',
              () {
                expect(
                  page.items
                      .singleWhere((item) => item.id == 'compacted')
                      .contextBefore,
                  25000,
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a working Claude chat whose record holds your message "Plan the parser." and its reply "Planned.", its newest page kept, then its reply "Tested." read by its rail,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await worldOf(reads);
          final String path;
          (agent, path) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            last: 'Planned.',
            kind: AgentKind.claude,
            state: 'working',
          );
          await world.streams.page(agent.chatId);
          await appendLines(path, [
            claudeReply(
              'r2',
              'Tested.',
              DateTime.utc(2026, 11, 20, 9, 2),
              tokens: 1100,
            ),
          ]);
          await until(
            () => world.list.rowOf(agent.chatId)?.latestMessage == 'Tested.',
          );
        });

        test(
          'when its newest page is asked, '
          'then it holds "Tested." last, its transcript read for no page.',
          () async {
            reads.count = 0;
            final page = await world.streams.page(agent.chatId);

            expect([textsOf(page).last, reads.count], ['Tested.', 0]);
          },
        );
      },
    );

    group(
      'Given a working Claude chat, its pages two items each, whose record holds your message "Plan the parser." and its reply "Planned.", its newest page kept, then its replies "One.", "Two." and "Three." read by its rail,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await worldOf(reads, minItems: 2);
          final String path;
          (agent, path) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            last: 'Planned.',
            kind: AgentKind.claude,
            state: 'working',
          );
          await world.streams.page(agent.chatId);
          await appendLines(path, [
            for (final (index, reply) in ['One.', 'Two.', 'Three.'].indexed)
              claudeReply(
                'r${index + 2}',
                reply,
                DateTime.utc(2026, 11, 20, 9, index + 2),
                tokens: 1100,
              ),
          ]);
          await until(
            () => world.list.rowOf(agent.chatId)?.latestMessage == 'Three.',
          );
        });

        test(
          'when its newest page is asked, '
          'then it holds "One.", "Two." and "Three." after your message and "Planned.".',
          () async {
            final page = await world.streams.page(agent.chatId);

            expect(textsOf(page), [
              'Plan the parser.',
              'Planned.',
              'One.',
              'Two.',
              'Three.',
            ]);
          },
        );
      },
    );

    group(
      'Given a working Codex chat, its pages two items at least, read in windows of 512 bytes, whose record holds your message "Plan the parser." and its reply "Planned.", its newest page kept, then in one write its replies "One.", "Two." and "Three.", its model changed, and its replies "Four." to "Seven.", read by its rail,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await worldOf(reads, minItems: 2, window: 512);
          final String path;
          (agent, path) = await chatOf(
            world,
            [
              codexPrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              codexReply('r1', 'Planned.', DateTime.utc(2026, 11, 20, 9, 1)),
            ],
            kind: AgentKind.codex,
            last: 'Planned.',
            state: 'working',
          );
          await world.streams.page(agent.chatId);
          await appendLines(path, [
            codexReply('r2', 'One.', DateTime.utc(2026, 11, 20, 9, 2)),
            codexReply('r3', 'Two.', DateTime.utc(2026, 11, 20, 9, 3)),
            codexReply('r4', 'Three.', DateTime.utc(2026, 11, 20, 9, 4)),
            codexSettings('gpt-5.5', 'high', DateTime.utc(2026, 11, 20, 9, 5)),
            codexReply('r5', 'Four.', DateTime.utc(2026, 11, 20, 9, 6)),
            codexReply('r6', 'Five.', DateTime.utc(2026, 11, 20, 9, 7)),
            codexReply('r7', 'Six.', DateTime.utc(2026, 11, 20, 9, 8)),
            codexReply('r8', 'Seven.', DateTime.utc(2026, 11, 20, 9, 9)),
          ]);
          await until(
            () => world.list.rowOf(agent.chatId)?.latestMessage == 'Seven.',
          );
        });

        test(
          'when its newest page is asked, '
          'then it holds the newest replies alone, in order, as a page read now does: "Five.", "Six." and "Seven.".',
          () async {
            final page = await world.streams.page(agent.chatId);

            expect(textsOf(page), ['Five.', 'Six.', 'Seven.']);
          },
        );
      },
    );

    group(
      'Given a working Claude chat, its pages two items at least, read in windows of 512 bytes, whose record holds your message "Plan the parser." and its reply "Planned.", its newest page kept,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await worldOf(reads, minItems: 2, window: 512);
          (agent, path) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            kind: AgentKind.claude,
            last: 'Planned.',
            state: 'working',
          );
          await world.streams.page(agent.chatId);
        });

        group(
          'when its agent writes 200 replies, "Reply 0." to "Reply 199.", which its rail reads, and no page is asked,',
          () {
            setUpAll(() async {
              reads.count = 0;
              await appendLines(path, [
                for (var index = 0; index < 200; index++)
                  claudeReply(
                    'later-$index',
                    'Reply $index.',
                    DateTime.utc(2026, 11, 20, 9, 2, index),
                    tokens: 1000,
                  ),
              ]);
              await until(
                () =>
                    world.list.rowOf(agent.chatId)?.latestMessage ==
                    'Reply 199.',
              );
              await until(() => reads.count > 0);
            });

            test(
              'then its transcript is read for its page all the same: a page read now begins later, so it\'s built anew (S824).',
              () {
                expect(reads.count, greaterThan(0));
              },
            );
          },
        );
      },
    );

    group(
      'Given a working Claude chat, its pages two items at least, read in windows of 512 bytes, whose record holds your message "Plan the parser." and its reply "Planned.", its newest page kept, then 200 replies, "Reply 0." to "Reply 199.", read by its rail,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await worldOf(reads, minItems: 2, window: 512);
          final String path;
          (agent, path) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            kind: AgentKind.claude,
            last: 'Planned.',
            state: 'working',
          );
          await world.streams.page(agent.chatId);
          await appendLines(path, [
            for (var index = 0; index < 200; index++)
              claudeReply(
                'later-$index',
                'Reply $index.',
                DateTime.utc(2026, 11, 20, 9, 2, index),
                tokens: 1000,
              ),
          ]);
          await until(
            () => world.list.rowOf(agent.chatId)?.latestMessage == 'Reply 199.',
          );
        });

        test(
          'when its newest page is asked, '
          'then it holds the newest replies alone, as a page read now does: "Reply 197." to "Reply 199.".',
          () async {
            final page = await world.streams.page(agent.chatId);

            expect(textsOf(page), ['Reply 197.', 'Reply 198.', 'Reply 199.']);
          },
        );
      },
    );

    group(
      'Given a working Claude chat, its pages two items each, whose agent ran two sessions, the first your message "Plan the parser." and its reply "Planned.", the second after it, your message "Run the tests." and its reply "They pass.", its newest page read and the older page read by its cursor,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late String cursor;

        setUpAll(() async {
          world = await worldOf(reads, minItems: 2);
          (agent, path) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            last: 'Planned.',
            kind: AgentKind.claude,
            state: 'working',
          );
          // Written whole before it's the chat's, as the map's tests write
          // theirs: its rail's tail reads it from its end.
          await world.recordFor(agent, [
            claudePrompt(
              'p2',
              'Run the tests.',
              DateTime.utc(2026, 11, 20, 9, 2),
            ),
            claudeReply(
              'r2',
              'They pass.',
              DateTime.utc(2026, 11, 20, 9, 3),
              tokens: 1100,
            ),
          ], session: 'cleared');
          cursor = (await world.streams.page(agent.chatId)).before!;
          await world.streams.page(agent.chatId, before: cursor);
        });

        group(
          'when "Planned." is written over in its record as "Plotted.", in place, and the older page is asked by the cursor again,',
          () {
            late ChatPage older;

            setUpAll(() async {
              final record = File(path);
              final text = await record.readAsString();
              await record.writeAsString(
                text.replaceFirst('"Planned."', '"Plotted."'),
              );
              older = await world.streams.page(agent.chatId, before: cursor);
            });

            test(
              'then it holds your message and "Plotted.": read anew from its transcript.',
              () {
                expect(textsOf(older), ['Plan the parser.', 'Plotted.']);
              },
            );
          },
        );
      },
    );

    group(
      'Given a working Claude chat whose record holds your message "Plan the parser." and its reply "Planned.", its newest page kept, then its reply "Done." read by its rail,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await worldOf(reads);
          (agent, path) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            last: 'Planned.',
            kind: AgentKind.claude,
            state: 'working',
          );
          await world.streams.page(agent.chatId);
          await appendLines(path, [
            claudeReply(
              'r2',
              'Done.',
              DateTime.utc(2026, 11, 20, 9, 2),
              tokens: 1100,
            ),
          ]);
          await until(
            () => world.list.rowOf(agent.chatId)?.latestMessage == 'Done.',
          );
        });

        group(
          'when the app watches the chat and asks its newest page, then its agent writes "Shipped.", which the stream sends, and the app asks its newest page again,',
          () {
            late ChatPage page;
            late List<ChatItem> streamed;
            late ChatPage after;

            setUpAll(() async {
              final events = <ChatEvent>[];
              final watching = world.streams
                  .watch(agent.chatId)
                  .listen(events.add);
              addTearDown(watching.cancel);
              await until(
                () => events.any(
                  (event) => event.kind == ChatEventKind.resync,
                ),
              );
              page = await world.streams.page(agent.chatId);
              await appendLines(path, [
                claudeReply(
                  'r3',
                  'Shipped.',
                  DateTime.utc(2026, 11, 20, 9, 3),
                  tokens: 1200,
                ),
              ]);
              List<ChatItem> sent() => [
                for (final event in events)
                  if (event.kind == ChatEventKind.items) ...?event.items,
              ];
              await until(() => sent().any((item) => item.text == 'Shipped.'));
              streamed = sent();
              after = await world.streams.page(agent.chatId);
            });

            test(
              'then the page holds "Done." and the stream sends "Shipped." alone: each line comes once.',
              () {
                expect(
                  [
                    textsOf(page),
                    [for (final item in streamed) item.text],
                  ],
                  [
                    ['Plan the parser.', 'Planned.', 'Done.'],
                    ['Shipped.'],
                  ],
                );
              },
            );

            test(
              'then the page asked again holds "Shipped." last, as the stream sent it.',
              () {
                expect(
                  [after.items.last.id, after.items.last.text],
                  [streamed.single.id, streamed.single.text],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a working Claude chat whose record holds your message "Plan the parser." and its reply "Planned.", its newest page kept,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await worldOf(reads);
          (agent, _) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            last: 'Planned.',
            kind: AgentKind.claude,
            state: 'working',
          );
          await world.streams.page(agent.chatId);
        });

        group('when the chat is archived and its newest page is asked,', () {
          late int read;

          setUpAll(() async {
            await world.agents.ask(agent.chatId, const m.Archive());
            reads.count = 0;
            await world.streams.page(agent.chatId);
            read = reads.count;
          });

          test(
            'then its transcript is read for it: an archived chat\'s page is let go.',
            () {
              expect(read, greaterThan(0));
            },
          );
        });
      },
    );

    group(
      'Given a working Claude chat whose record holds your message "Plan the parser." and its reply "Planned.", its newest page kept,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await worldOf(reads);
          (agent, _) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            last: 'Planned.',
            kind: AgentKind.claude,
            state: 'working',
          );
          await world.streams.page(agent.chatId);
        });

        group(
          'when its agent\'s terminal ends and its newest page is asked,',
          () {
            late int read;

            setUpAll(() async {
              world.terminals.exit(agent.id);
              await until(
                () =>
                    world.list.rowOf(agent.chatId)?.stopped == AgentStop.exited,
              );
              reads.count = 0;
              await world.streams.page(agent.chatId);
              read = reads.count;
            });

            test(
              'then its transcript is read for no page: an ended chat keeps its turn.',
              () {
                expect(read, 0);
              },
            );
          },
        );
      },
    );

    group(
      'Given, on a clock at 12:00 on 20 November, three idle Claude chats, each record your message and its reply, pages of two items, each map kept: A\'s written at 11:50, B\'s at 10:00, and C\'s at 09:00, its agent working,',
      () {
        final clock = DateTime.utc(2026, 11, 20, 12);
        final reads = Reads();
        late ChatWorld world;
        late Directory kept;
        late Map<String, AgentView> chats;

        setUpAll(() async {
          kept = await scratchFolder();
          world = await worldOf(
            reads,
            minItems: 2,
            now: () => clock,
            maps: MapKeeper(directory: kept.path),
          );
          List<String> record(String name) => [
            claudePrompt(
              '$name-p',
              'Plan $name.',
              DateTime.utc(2026, 11, 20, 8),
            ),
            claudeReply(
              '$name-r',
              'Planned $name.',
              DateTime.utc(2026, 11, 20, 8, 1),
              tokens: 1000,
            ),
          ];
          chats = {
            for (final (name, writtenAt, state) in [
              ('A', DateTime.utc(2026, 11, 20, 11, 50), 'idle'),
              ('B', DateTime.utc(2026, 11, 20, 10), 'idle'),
              ('C', DateTime.utc(2026, 11, 20, 9), 'working'),
            ])
              name: (await chatOf(
                world,
                record(name),
                session: 'session-$name',
                last: 'Planned $name.',
                kind: AgentKind.claude,
                state: state,
                writtenAt: writtenAt,
              )).$1,
          };
        });

        group(
          'when the server warms its chats, and each chat\'s newest page is asked,',
          () {
            late Map<String, int> read;

            setUpAll(() async {
              world.warming.start();
              await world.warming.warmed;
              read = {};
              for (final MapEntry(key: name, value: agent) in chats.entries) {
                reads.count = 0;
                await world.streams.page(agent.chatId);
                read[name] = reads.count;
              }
            });

            test(
              'then A\'s, B\'s and C\'s maps are kept: every chat but an archived one has its map read, as its model holds it.',
              () {
                expect(
                  {
                    for (final MapEntry(key: name, value: agent)
                        in chats.entries)
                      name: File(
                        '${kept.path}/${agent.chatId}.json',
                      ).existsSync(),
                  },
                  {'A': true, 'B': true, 'C': true},
                );
              },
            );

            test(
              'then A\'s, B\'s and C\'s newest pages are read from no transcript: every chat but an archived one keeps its turn.',
              () {
                expect(read, {'A': 0, 'B': 0, 'C': 0});
              },
            );
          },
        );
      },
    );

    group(
      'Given a working Claude chat whose record holds your message "Plan the parser." and its reply "Planned.", and the warming started but held before its first chat,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          final held = Completer<void>();
          addTearDown(held.complete);
          world = await worldOf(reads, warmingPace: () => held.future);
          (agent, _) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            last: 'Planned.',
            kind: AgentKind.claude,
            state: 'working',
          );
          world.warming.start();
        });

        group('when the app asks its newest page and its map,', () {
          late ChatPage page;
          late ChatMap map;

          setUpAll(() async {
            page = await world.streams.page(agent.chatId);
            map = await world.streams.map(agent.chatId);
          });

          test(
            'then the page answers with your message and its reply, built for it.',
            () {
              expect(textsOf(page), ['Plan the parser.', 'Planned.']);
            },
          );

          test(
            'then the map answers with their one stretch, built for it.',
            () {
              expect(
                [
                  for (final stretch in map.stretches)
                    (stretch.messages, stretch.cursor),
                ],
                [(2, null)],
              );
            },
          );
        });
      },
    );
    group(
      'Given a working Claude chat whose record holds your message "Plan the parser." and its reply "Planned.", its newest page not built yet, and a call of yours working, begun just now,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late CallTiming call;

        setUpAll(() async {
          world = await worldOf(reads);
          await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            last: 'Planned.',
            kind: AgentKind.claude,
            state: 'working',
          );
          reads.count = 0;
          call = CallTiming()..begin();
          addTearDown(call.end);
        });

        group(
          'when the warming starts while your call works, and your call ends after,',
          () {
            late int readWhileWorking;

            setUpAll(() async {
              world.warming.start();
              await pumpEventQueue();
              readWhileWorking = reads.count;
              call.end();
              await until(
                () => reads.count > 0,
                what: 'the warming to read the chat',
              );
            });

            test(
              'then the warming reads the chat\'s transcript only once your call ended.',
              () {
                expect((readWhileWorking, reads.count > 0), (0, true));
              },
            );
          },
        );
      },
    );

    group(
      'Given, on a clock at 12:00 on 20 November, a Claude chat whose agent ended, its record your message "Plan the parser." and its reply "Planned.", last written at 09:00, and the server stopped,',
      () {
        final clock = DateTime.utc(2026, 11, 20, 12);
        late ChatWorld first;
        late AgentView agent;

        setUpAll(() async {
          first = await worldOf(Reads(), now: () => clock);
          (agent, _) = await chatOf(
            first,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            last: 'Planned.',
            kind: AgentKind.claude,
            state: 'idle',
            writtenAt: DateTime.utc(2026, 11, 20, 9),
          );
          first.terminals.exit(agent.id);
          await until(
            () => first.list.rowOf(agent.chatId)?.stopped == AgentStop.exited,
          );
          await first.close();
        });

        group(
          'when the server starts again on the same hc and rows, warms its chats, and the chat\'s newest page is asked,',
          () {
            final reads = Reads();
            late ChatPage page;
            late int read;

            setUpAll(() async {
              final world = await worldOf(
                reads,
                now: () => clock,
                core: first.core,
                terminals: first.terminals,
              );
              world.warming.start();
              await world.warming.warmed;
              reads.count = 0;
              page = await world.streams.page(agent.chatId);
              read = reads.count;
            });

            test(
              'then its transcript is read for no page: the server built it as it started.',
              () {
                expect(read, 0);
              },
            );

            test('then it holds your message and its reply.', () {
              expect(textsOf(page), ['Plan the parser.', 'Planned.']);
            });
          },
        );
      },
    );

    group(
      'Given a Claude chat whose agent ended, its record your message "Plan the parser." and its reply "Planned.", its newest page kept,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await worldOf(reads);
          (agent, path) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            last: 'Planned.',
            kind: AgentKind.claude,
            state: 'idle',
          );
          await world.streams.page(agent.chatId);
          world.terminals.exit(agent.id);
          await until(
            () => world.list.rowOf(agent.chatId)?.stopped == AgentStop.exited,
          );
        });

        group(
          'when its record gains the reply "Shipped.", and its newest page is asked, then asked again,',
          () {
            late ChatPage first;
            late ChatPage again;
            late int readAgain;

            setUpAll(() async {
              await appendLines(path, [
                claudeReply(
                  'r2',
                  'Shipped.',
                  DateTime.utc(2026, 11, 20, 9, 2),
                  tokens: 1100,
                ),
              ]);
              first = await world.streams.page(agent.chatId);
              reads.count = 0;
              again = await world.streams.page(agent.chatId);
              readAgain = reads.count;
            });

            test(
              'then the page holds "Shipped." last, read again from its transcript\'s end.',
              () {
                expect(textsOf(first), [
                  'Plan the parser.',
                  'Planned.',
                  'Shipped.',
                ]);
              },
            );

            test(
              'then the page asked again is read from no transcript, and holds it too.',
              () {
                expect(
                  [readAgain, textsOf(again)],
                  [
                    0,
                    ['Plan the parser.', 'Planned.', 'Shipped.'],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a working Claude chat, its pages two items at least, read in windows of 256 bytes, scanning 300 bytes at most, whose record holds your message "Plan the parser." and its replies "One." to "Five.",',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await worldOf(reads, minItems: 2, window: 256, maxScan: 300);
          (agent, _) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              for (final (index, word) in [
                'One.',
                'Two.',
                'Three.',
                'Four.',
                'Five.',
              ].indexed)
                claudeReply(
                  'r${index + 1}',
                  word,
                  DateTime.utc(2026, 11, 20, 9, index + 1),
                  tokens: 1000 + index,
                ),
            ],
            last: 'Five.',
            kind: AgentKind.claude,
            state: 'working',
          );
        });

        group(
          'when its newest page is asked once its turn is kept whole, then each older page by the cursor the newer gave, to the chat\'s start,',
          () {
            late ChatPage newest;
            final older = <ChatPage>[];
            late int read;

            setUpAll(() async {
              await world.streams.page(agent.chatId);
              await world.transcripts.keptWhole(agent.chatId);
              newest = await world.streams.page(agent.chatId);
              reads.count = 0;
              var before = newest.before;
              while (before != null) {
                final page = await world.streams.page(
                  agent.chatId,
                  before: before,
                );
                older.add(page);
                before = page.before;
              }
              read = reads.count;
            });

            test(
              'then the newest page tells its lead: the turn is yours, and the agent\'s words came last before it.',
              () {
                expect(
                  [
                    newest.lead?.yours,
                    newest.lead?.turnEnded,
                    newest.lead?.yourCalls,
                  ],
                  [true, true, isEmpty],
                );
              },
            );

            test(
              'then every older page is read from no transcript, and tells its lead.',
              () {
                expect(
                  [
                    read,
                    for (final page in older) page.lead != null,
                  ],
                  [0, for (final _ in older) true],
                );
              },
            );

            test(
              'then the pages hold the record in order: your message, then "One." to "Five.".',
              () {
                expect(
                  [
                    for (final page in [...older.reversed, newest])
                      ...textsOf(page),
                  ],
                  [
                    'Plan the parser.',
                    'One.',
                    'Two.',
                    'Three.',
                    'Four.',
                    'Five.',
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a working Claude chat, its pages two items at least, read in windows of 256 bytes, scanning 300 bytes at most, its kept turn one page older than its newest at most, whose record holds your message "Plan the parser." and its replies "One." to "Five.",',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await worldOf(
            reads,
            minItems: 2,
            window: 256,
            maxScan: 300,
            turnPages: 1,
          );
          (agent, _) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              for (final (index, word) in [
                'One.',
                'Two.',
                'Three.',
                'Four.',
                'Five.',
              ].indexed)
                claudeReply(
                  'r${index + 1}',
                  word,
                  DateTime.utc(2026, 11, 20, 9, index + 1),
                  tokens: 1000 + index,
                ),
            ],
            last: 'Five.',
            kind: AgentKind.claude,
            state: 'working',
          );
        });

        group(
          'when its newest page is asked once its turn is kept whole, then each older page by the cursor the newer gave, to the chat\'s start,',
          () {
            late ChatPage newest;
            final readEach = <int>[];

            setUpAll(() async {
              await world.streams.page(agent.chatId);
              await world.transcripts.keptWhole(agent.chatId);
              newest = await world.streams.page(agent.chatId);
              var before = newest.before;
              while (before != null) {
                reads.count = 0;
                final page = await world.streams.page(
                  agent.chatId,
                  before: before,
                );
                readEach.add(reads.count);
                before = page.before;
              }
            });

            test(
              'then the newest page goes out with no lead: its turn starts further back than the page it keeps.',
              () {
                expect(newest.lead, isNull);
              },
            );

            test(
              'then the older page it keeps is read from no transcript, and the next is read from its transcript.',
              () {
                expect(readEach.take(2), [0, greaterThan(0)]);
              },
            );
          },
        );
      },
    );

    group(
      'Given an idle Claude chat whose record holds your message "Plan the parser." and its reply "Planned.", and the warming done, which kept its turn,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await worldOf(reads);
          (agent, _) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            last: 'Planned.',
            kind: AgentKind.claude,
            state: 'idle',
          );
          world.warming.start();
          await world.warming.warmed;
          await until(
            () => world.transcripts.keptTurns.containsKey(agent.chatId),
          );
        });

        group('when the chat is archived,', () {
          setUpAll(() async {
            await world.agents.ask(agent.chatId, const m.Archive());
            await until(
              () => !world.transcripts.keptTurns.containsKey(agent.chatId),
            );
          });

          test(
            'then its turn is let go at once, before any page is asked.',
            () {
              expect(
                world.transcripts.keptTurns.containsKey(agent.chatId),
                isFalse,
              );
            },
          );
        });
      },
    );

    group(
      'Given a working Claude chat whose agent ran a session of your message "Plan the parser." and its reply "Planned.", then a cleared one of your message "Run the tests." and its reply "They pass.", its pages three items at least, its turn kept as the server warmed, and the reads of when its first transcript was written held,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;
        late String cleared;
        late HeldWrittenAt held;

        setUpAll(() async {
          final first = '${(await scratchFolder()).path}/first.jsonl';
          held = HeldWrittenAt(first);
          world = await held.run(() => worldOf(reads, minItems: 3));
          addTearDown(held.release);
          (agent, _) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            session: 'first',
            path: first,
            kind: AgentKind.claude,
            last: 'Planned.',
            state: 'working',
          );
          cleared = await world.recordFor(agent, [
            claudePrompt(
              'p2',
              'Run the tests.',
              DateTime.utc(2026, 11, 20, 9, 2),
            ),
            claudeReply(
              'r2',
              'They pass.',
              DateTime.utc(2026, 11, 20, 9, 3),
              tokens: 1100,
            ),
          ], session: 'cleared');
          world.warming.start();
          await world.warming.warmed;
          await until(
            () => world.transcripts.keptTurns.containsKey(agent.chatId),
          );
          held.hold();
        });

        group(
          'when its agent writes "One.", "Two." and "Three.", so its turn is built again in the background, the chat is archived once that build looks at its first transcript, the look let go, and its agent then writes "Later.",',
          () {
            setUpAll(() async {
              await appendLines(cleared, [
                for (final (index, word) in ['One.', 'Two.', 'Three.'].indexed)
                  claudeReply(
                    'r${index + 3}',
                    word,
                    DateTime.utc(2026, 11, 20, 9, index + 4),
                    tokens: 1200 + index,
                  ),
              ]);
              await held.looked;
              await world.agents.ask(agent.chatId, const m.Archive());
              await until(
                () => world.list.rowOf(agent.chatId)?.archivedAt != null,
              );
              held.release();
              await appendLines(cleared, [
                claudeReply(
                  'r6',
                  'Later.',
                  DateTime.utc(2026, 11, 20, 9, 7),
                  tokens: 1300,
                ),
              ]);
              await until(
                () => world.list.rowOf(agent.chatId)?.latestMessage == 'Later.',
              );
            });

            test(
              'then its turn isn\'t kept: the build its archive let go never comes back.',
              () {
                expect(
                  world.transcripts.keptTurns.containsKey(agent.chatId),
                  isFalse,
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a working Claude chat whose agent ran a session of your message "Plan the parser." and its reply "Planned.", then another of its reply "They pass." alone, its rail\'s tail switching to it from the first, so its turn begins in the first, its row reading "They pass." there, its pages two items at least, its turn kept as its newest page was asked, no warming to read it again, and the next read of its first transcript held,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;
        late String cleared;
        late HeldReads held;

        setUpAll(() async {
          final first = '${(await scratchFolder()).path}/first.jsonl';
          held = HeldReads(first);
          world = await held.run(() => worldOf(reads, minItems: 2));
          addTearDown(held.release);
          (agent, _) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            session: 'first',
            path: first,
            kind: AgentKind.claude,
            last: 'Planned.',
            state: 'working',
          );
          // Its rail's tail follows the first before the second begins, so
          // the second is a switch it tells: the row reads "Planned." from
          // the transcript, before its tail may follow it, and a tail that
          // opens once the second is labelled opens on it, telling none.
          await until(
            () => world.list.follows(agent.chatId),
            what: 'its rail\'s tail following its first transcript',
          );
          final switched = world.list.tailEvents.firstWhere(
            (told) =>
                told.chatId == agent.chatId &&
                switch (told.event) {
                  TailSwitched(key: 'cleared') => true,
                  _ => false,
                },
          );
          cleared = await world.recordFor(agent, [
            claudeReply(
              'r2',
              'They pass.',
              DateTime.utc(2026, 11, 20, 9, 3),
              tokens: 1100,
            ),
          ], session: 'cleared');
          // Its newest page is asked once its rail's tail tells it switched
          // to the second, as it tells it when the switch comes after the
          // row: the tail follows the second by then (S427), and a page
          // asked before would be let go as it switches.
          await untilDone(
            switched,
            'its rail\'s tail switching to its second transcript',
          );
          // Its row reads the second from its end, as its tail found it
          // there (S96), back to its turn's start in the first: that read
          // is its Given's, done before the hold, which is the build's.
          await until(
            () => world.list.rowOf(agent.chatId)?.latestMessage == 'They pass.',
            what: 'its row reading "They pass." from its second transcript',
          );
          await world.streams.page(agent.chatId);
          await until(
            () => world.transcripts.keptTurns.containsKey(agent.chatId),
            what: 'its turn kept as its newest page was asked',
          );
          held.holdNext();
        });

        group(
          'when its agent writes "One.", "Two." and "Three.", so its turn is built again in the background, its terminal ends once that build waits reading its first transcript, its record then gains "Four.", and its newest page is asked while that build waits, which is let go once a turn is kept,',
          () {
            final kept = <int>[];
            late ChatPage page;

            setUpAll(() async {
              final keeping = world.transcripts.turnKept
                  .where((turn) => turn.chatId == agent.chatId)
                  .listen((turn) => kept.add(turn.serial));
              addTearDown(keeping.cancel);
              await appendLines(cleared, [
                for (final (index, word) in ['One.', 'Two.', 'Three.'].indexed)
                  claudeReply(
                    'r${index + 3}',
                    word,
                    DateTime.utc(2026, 11, 20, 9, index + 4),
                    tokens: 1200 + index,
                  ),
              ]);
              await held.held;
              world.terminals.exit(agent.id);
              await until(
                () =>
                    world.list.rowOf(agent.chatId)?.stopped == AgentStop.exited,
              );
              await appendLines(cleared, [
                claudeReply(
                  'r6',
                  'Four.',
                  DateTime.utc(2026, 11, 20, 9, 7),
                  tokens: 1300,
                ),
              ]);
              final asking = world.streams.page(agent.chatId);
              await until(() => kept.isNotEmpty);
              held.release();
              page = await asking;
            });

            test(
              'then one turn is kept, built anew for the page, never waiting for the build its ended tail began, and the page ends with "Four." (S185).',
              () {
                expect([kept.length, textsOf(page).last], [1, 'Four.']);
              },
            );
          },
        );
      },
    );

    group(
      'Given an idle Claude chat whose record holds your message "Plan the parser." and its reply "Planned.", archived, and the warming done,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await worldOf(reads);
          (agent, path) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeReply(
                'r1',
                'Planned.',
                DateTime.utc(2026, 11, 20, 9, 1),
                tokens: 1000,
              ),
            ],
            last: 'Planned.',
            kind: AgentKind.claude,
            state: 'idle',
          );
          // Archived, it is paused as Archive pauses one (S168).
          await world.agents.ask(agent.chatId, const m.Archive());
          await world.agents.until(
            agent.chatId,
            (record) => record.stand is m.Paused,
          );
          world.warming.start();
          await world.warming.warmed;
        });

        group('when it\'s taken out of the archive,', () {
          setUpAll(() async {
            await world.agents.ask(agent.chatId, const m.Reopen());
            // Its resume's agent names the session it resumed, as its
            // hook does.
            await until(() => world.agents.agentOf(agent.chatId) != null);
            await world.labelSession(
              world.agents.agentOf(agent.chatId)!.id,
              sessionId: 'session',
              path: path,
              source: 'resume',
            );
            // Its rail's tail follows the session it resumed, which lets go
            // of a turn kept before it and reads it again (S151): the turn
            // read is the one kept after that tail took over, once its
            // label is heard, however late (L475).
            await (await world.transcripts.tailOf(agent.chatId))?.close();
            await until(
              () => world.transcripts.keptTurns.containsKey(agent.chatId),
            );
          });

          test(
            'then its turn is read again in the background, kept before any page is asked.',
            () {
              expect(
                world.transcripts.keptTurns[agent.chatId]?.items,
                2,
              );
            },
          );
        });
      },
    );

    group(
      'Given a working Codex chat, its pages two items at least, read in windows of 256 bytes, scanning 300 bytes at most, whose record holds your message "Run the check.", its command "dart test" running, and its replies "Progress 0." to "Progress 5.", its turn kept, the command on an older page,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late String cursor;

        setUpAll(() async {
          world = await worldOf(reads, minItems: 2, window: 256, maxScan: 300);
          (agent, path) = await chatOf(
            world,
            [
              codexPrompt(
                'p1',
                'Run the check.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              codexCommandCall(
                'call-1',
                'dart test',
                DateTime.utc(2026, 11, 20, 9, 1),
              ),
              for (final (index, word) in [
                'Progress 0.',
                'Progress 1.',
                'Progress 2.',
                'Progress 3.',
                'Progress 4.',
                'Progress 5.',
              ].indexed)
                codexReply(
                  'r$index',
                  word,
                  DateTime.utc(2026, 11, 20, 9, index + 2),
                ),
            ],
            session: 'codex',
            last: 'Progress 5.',
            kind: AgentKind.codex,
            state: 'working',
          );
          cursor = await cursorHolding(world, agent, 'call-1');
        });

        group(
          'when the command\'s output and the reply "Finished." come, the rail reads them, and the older page holding the command is asked,',
          () {
            late ChatPage kept;
            late int read;
            late ChatPage fresh;

            setUpAll(() async {
              // What comes has its kept turn built anew, which reads pages of
              // its own: it stands there until the page is asked.
              final building = Completer<void>();
              final built = Completer<void>();
              world.transcripts.olderWait = () {
                if (!building.isCompleted) building.complete();
                return built.future;
              };
              await appendLines(path, [
                codexCommandOutput(
                  'call-1',
                  'Process exited with code 0',
                  DateTime.utc(2026, 11, 20, 9, 8),
                ),
                codexReply(
                  'done',
                  'Finished.',
                  DateTime.utc(2026, 11, 20, 9, 9),
                ),
              ]);
              await until(
                () =>
                    world.list.rowOf(agent.chatId)?.latestMessage ==
                    'Finished.',
              );
              await untilDone(building.future, 'its kept turn built anew');
              reads.count = 0;
              kept = await world.streams.page(agent.chatId, before: cursor);
              read = reads.count;
              built.complete();
              world.transcripts.keepsNewest = (_) => false;
              fresh = await world.streams.page(agent.chatId, before: cursor);
            });

            test('then the page is read from no transcript.', () {
              expect(read, 0);
            });

            test(
              'then it holds the command no more, as the page read from its transcript now: an ended Codex command draws nothing.',
              () {
                expect(
                  [
                    kept.items.where((item) => item.toolCallId == 'call-1'),
                    idsOf(kept),
                  ],
                  [isEmpty, idsOf(fresh)],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a working Claude chat, its pages two items at least, read in windows of 256 bytes, scanning 300 bytes at most, whose record holds your message "Run the check.", its Bash call running, and its replies "Progress 0." to "Progress 5.", its turn kept, the call on an older page,',
      () {
        final reads = Reads();
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late String cursor;

        setUpAll(() async {
          world = await worldOf(reads, minItems: 2, window: 256, maxScan: 300);
          (agent, path) = await chatOf(
            world,
            [
              claudePrompt(
                'p1',
                'Run the check.',
                DateTime.utc(2026, 11, 20, 9),
              ),
              claudeWork(
                'call-1',
                DateTime.utc(2026, 11, 20, 9, 1),
                size: 5,
              ).first,
              for (final (index, word) in [
                'Progress 0.',
                'Progress 1.',
                'Progress 2.',
                'Progress 3.',
                'Progress 4.',
                'Progress 5.',
              ].indexed)
                claudeReply(
                  'r$index',
                  word,
                  DateTime.utc(2026, 11, 20, 9, index + 2),
                  tokens: 1000 + index,
                ),
            ],
            last: 'Progress 5.',
            kind: AgentKind.claude,
            state: 'working',
          );
          cursor = await cursorHolding(world, agent, 'call-1');
        });

        group(
          'when the call\'s result and the reply "Finished." come, the rail reads them, and the older page holding the call is asked,',
          () {
            late ChatPage kept;
            late int read;
            late ChatPage fresh;

            setUpAll(() async {
              // What comes has its kept turn built anew, which reads pages of
              // its own: it stands there until the page is asked.
              final building = Completer<void>();
              final built = Completer<void>();
              world.transcripts.olderWait = () {
                if (!building.isCompleted) building.complete();
                return built.future;
              };
              await appendLines(path, [
                claudeWork(
                  'call-1',
                  DateTime.utc(2026, 11, 20, 9, 8),
                  size: 5,
                ).last,
                claudeReply(
                  'done',
                  'Finished.',
                  DateTime.utc(2026, 11, 20, 9, 9),
                  tokens: 1010,
                ),
              ]);
              await until(
                () =>
                    world.list.rowOf(agent.chatId)?.latestMessage ==
                    'Finished.',
              );
              await untilDone(building.future, 'its kept turn built anew');
              reads.count = 0;
              kept = await world.streams.page(agent.chatId, before: cursor);
              read = reads.count;
              built.complete();
              world.transcripts.keepsNewest = (_) => false;
              fresh = await world.streams.page(agent.chatId, before: cursor);
            });

            test('then the page is read from no transcript.', () {
              expect(read, 0);
            });

            test(
              'then its Bash call runs no more, as on the page read from its transcript now.',
              () {
                bool? running(ChatPage page) => page.items
                    .where(
                      (item) =>
                          item.kind == ChatItemKind.toolCall &&
                          item.toolCallId == 'call-1',
                    )
                    .singleOrNull
                    ?.running;
                expect([running(kept), running(fresh)], [false, false]);
              },
            );
          },
        );
      },
    );

    group('Given the warming done, with no chat yet,', () {
      final reads = Reads();
      late ChatWorld world;

      setUpAll(() async {
        world = await worldOf(reads);
        world.warming.start();
        await world.warming.warmed;
      });

      group(
        'when a Claude chat is made, its agent idle, its record your message "Plan the parser." and its reply "Planned.", and its newest page is asked once the server kept its turn in the background,',
        () {
          late ChatPage page;
          late int read;

          setUpAll(() async {
            final (agent, _) = await chatOf(
              world,
              [
                claudePrompt(
                  'p1',
                  'Plan the parser.',
                  DateTime.utc(2026, 11, 20, 9),
                ),
                claudeReply(
                  'r1',
                  'Planned.',
                  DateTime.utc(2026, 11, 20, 9, 1),
                  tokens: 1000,
                ),
              ],
              last: 'Planned.',
              kind: AgentKind.claude,
              state: 'idle',
            );
            // What its tail told has the warming read its turn, then its
            // map, each at its own pace: the map's read counts too, and may
            // come once the turn is kept (L558).
            await untilDone(
              world.warming.caughtUp,
              'the warming to keep the chat\'s turn',
            );
            await untilDone(
              world.warming.mapsCaughtUp,
              'the warming to keep the chat\'s map',
            );
            reads.count = 0;
            page = await world.streams.page(agent.chatId);
            read = reads.count;
          });

          test('then its transcript is read for no page.', () {
            expect(read, 0);
          });

          test('then the page holds your message and its reply.', () {
            expect(textsOf(page), ['Plan the parser.', 'Planned.']);
          });
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// How many pages a world's transcripts were read for.
final class Reads {
  var count = 0;
}
