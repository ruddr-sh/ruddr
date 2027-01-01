import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reads_aside.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show chatItem, resumeNote, typedNote;
import 'package:ruddr_server/src/transcripts/chat_map.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../approvals/support/approval_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../threads/support/thread_world.dart';
import '../transcripts/support/counted_parses.dart';
import '../transcripts/support/counted_reads.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show
        claudeCompaction,
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexPrompt,
        codexReply;
import 'support/kept_maps.dart' show keptMapOfCompaction, keptMapOfRules2;
import 'support/link_lines.dart' show claudeOutput, claudeToolUse;
import '../support/sessions.dart';

/// A chat's map (S119; scroll.md, Build notes): its history in stretches
/// of about a page, the oldest first, each with what the thread draws of
/// it and the cursor its page is read with, and where each of its days
/// starts; kept as the chat grows, and told to its open streams.
void main() {
  withServerpod(
    'A chat\'s map',
    (sessionBuilder, endpoints) {
      // The chat's sessions, one a day, as Claude records them.
      final fourteenth = [
        claudePrompt('p1', 'Plan the parser.', DateTime.utc(2026, 11, 14, 12)),
        claudeReply(
          'r1',
          'Planned.',
          DateTime.utc(2026, 11, 14, 12, 1),
          tokens: 40000,
        ),
      ];
      final fifteenth = [
        claudePrompt('p2', 'Run the tests.', DateTime.utc(2026, 11, 15, 12)),
        claudeToolUse('c2', 'Bash', {
          'command': 'dart test',
        }, DateTime.utc(2026, 11, 15, 12, 1)),
        claudeOutput(
          'o2',
          'c2',
          'All tests passed!',
          DateTime.utc(2026, 11, 15, 12, 2),
        ),
        claudeReply(
          'r2',
          'They pass.',
          DateTime.utc(2026, 11, 15, 12, 3),
          tokens: 41000,
        ),
        claudeTurnEnd('e2', DateTime.utc(2026, 11, 15, 12, 4)),
        claudePrompt(
          'm2',
          '<hc from="t7 review">Tests pass on main.</hc>',
          DateTime.utc(2026, 11, 15, 12, 5),
        ),
        claudeReply(
          'r2b',
          'Noted.',
          DateTime.utc(2026, 11, 15, 12, 6),
          tokens: 41500,
        ),
      ];
      final sixteenth = [
        claudePrompt(
          'p3',
          'Compact and go on.',
          DateTime.utc(2026, 11, 16, 12),
        ),
        claudeCompaction(
          'k3',
          DateTime.utc(2026, 11, 16, 12, 1),
          trigger: 'manual',
          before: 41500,
          after: 9000,
        ),
        claudeReply(
          'r3',
          'Going on.',
          DateTime.utc(2026, 11, 16, 12, 2),
          tokens: 9500,
        ),
      ];

      /// Codex's view_image call of the diagram at [at], as it records it.
      String imageCall(DateTime at) => jsonEncode({
        'timestamp': at.toIso8601String(),
        'type': 'response_item',
        'payload': {
          'type': 'function_call',
          'call_id': 'read-image',
          'name': 'view_image',
          'arguments': '{"path":"/tmp/diagram.png"}',
        },
      });

      /// That call's output at [at].
      String imageOutput(DateTime at) => jsonEncode({
        'timestamp': at.toIso8601String(),
        'type': 'response_item',
        'payload': {
          'type': 'function_call_output',
          'call_id': 'read-image',
          'output': 'Image read.',
        },
      });

      /// A chat services world whose pages stop at [minItems] items, two
      /// unless said, so each of these sessions is a page, read in windows
      /// of [window] bytes, with a clock before them all.
      Future<ChatWorld> worldOf({
        int minItems = 2,
        int window = 1024 * 1024,
        TranscriptPager Function(TranscriptPager pager)? counted,
        ReadAside readAside = readOnLoop,
        MapKeeper? maps,
        ChatWorld? before,
        List<ChatItem>? recorded,
      }) => ChatWorld.start(
        sessionBuilder,
        core: before?.core,
        terminals: before?.terminals,
        now: () => DateTime.utc(2026, 11, 13, 12),
        pager: (adapter) {
          final pager = TranscriptPager(
            adapter: adapter,
            minItems: minItems,
            window: window,
          );
          return counted?.call(pager) ?? pager;
        },
        readAside: readAside,
        maps: maps,
        recordedLines: recorded == null ? null : (_) => recorded,
      );

      /// Launches a Claude chat in [world] whose agent ran [sessions] in
      /// their order, each a transcript of its lines, the first labelled at
      /// its startup and each after it by `/clear`; returns its agent and
      /// each transcript's path.
      Future<(AgentView, List<String>)> chatOf(
        ChatWorld world,
        List<(String, List<String>)> sessions,
      ) async {
        final agent = await world.launch();
        final folder = (await scratchFolder()).path;
        final paths = <String>[];
        for (final (index, (session, lines)) in sessions.indexed) {
          final path = '$folder/$session.jsonl';
          await writeLines(path, lines);
          await world.labelSession(
            agent.id,
            sessionId: session,
            path: path,
            source: index == 0 ? 'startup' : 'clear',
            at: 1794600000000 + index * 1000,
          );
          paths.add(path);
        }
        return (agent, paths);
      }

      /// Your message at [at], a call, a compaction, another call and the
      /// agent's reply, each line's id ending in [id].
      List<String> compactedTurn(String id, DateTime at) => [
        claudePrompt('p$id', 'Run the tests.', at),
        for (final (n, minute) in [(1, 1), (2, 4)]) ...[
          claudeToolUse('c$n-$id', 'Bash', {
            'command': 'make test',
          }, at.add(Duration(minutes: minute))),
          claudeOutput(
            'o$n-$id',
            'c$n-$id',
            'ok',
            at.add(Duration(minutes: minute + 1)),
          ),
          if (n == 1)
            claudeCompaction(
              'k$id',
              at.add(const Duration(minutes: 3)),
              trigger: 'auto',
              before: 150000,
              after: 20000,
            ),
        ],
        claudeReply(
          'r$id',
          'They pass.',
          at.add(const Duration(minutes: 6)),
          tokens: 42000,
        ),
        claudeTurnEnd('e$id', at.add(const Duration(minutes: 7))),
      ];

      /// [stretch] as (has a cursor, from, to, messages, runs, lines).
      (bool, DateTime, DateTime, int, int, int) whole(MapStretch stretch) => (
        stretch.cursor != null,
        stretch.from,
        stretch.to,
        stretch.messages,
        stretch.runs,
        stretch.lines,
      );

      /// [day] as (day, stretch, item).
      (String, int, String) dayOf(MapDay day) =>
          (day.day, day.stretch, day.itemId);

      /// The ids of [page]'s items, in its order.
      List<String> idsOf(ChatPage page) => [
        for (final item in page.items) item.id,
      ];

      group(
        'Given a Claude chat whose agent ran three sessions, one a day from 14 to 16 November, each a page: on the 14th your message and its reply; on the 15th your message, a test run and its reply, then another agent\'s mail after its turn and the agent\'s reply to it; on the 16th your message, a compaction and its reply,',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await worldOf();
            (agent, _) = await chatOf(world, [
              ('s-1', fourteenth),
              ('s-2', fifteenth),
              ('s-3', sixteenth),
            ]);
            RuddrServices.chats = world.streams;
            addTearDown(() => RuddrServices.chats = null);
          });

          group('when its map is read through chat.map,', () {
            late ChatMap map;
            late List<List<String>> history;
            late List<List<String>> byCursor;

            setUpAll(() async {
              map = await endpoints.chat.map(
                asOwner(sessionBuilder),
                agent.chatId,
              );
              final pages = [await world.streams.page(agent.chatId)];
              while (pages.last.before != null) {
                pages.add(
                  await world.streams.page(
                    agent.chatId,
                    before: pages.last.before,
                  ),
                );
              }
              history = [for (final page in pages.reversed) idsOf(page)];
              byCursor = [
                for (final stretch in map.stretches)
                  idsOf(
                    await world.streams.page(
                      agent.chatId,
                      before: stretch.cursor,
                    ),
                  ),
              ];
            });

            test(
              'then it has three stretches, one a session, the oldest first, each with a cursor: two bubbles on the 14th; two bubbles and two runs on the 15th, the mail and its reply folded into the second; two bubbles and the compaction\'s run on the 16th (S1032).',
              () {
                expect(
                  [for (final stretch in map.stretches) whole(stretch)],
                  [
                    (
                      true,
                      DateTime.utc(2026, 11, 14, 12),
                      DateTime.utc(2026, 11, 14, 12, 1),
                      2,
                      0,
                      0,
                    ),
                    (
                      true,
                      DateTime.utc(2026, 11, 15, 12),
                      DateTime.utc(2026, 11, 15, 12, 6),
                      2,
                      2,
                      0,
                    ),
                    (
                      true,
                      DateTime.utc(2026, 11, 16, 12),
                      DateTime.utc(2026, 11, 16, 12, 2),
                      2,
                      1,
                      0,
                    ),
                  ],
                );
              },
            );

            test(
              'then its days start at each day\'s message of yours, in its stretch.',
              () {
                expect(
                  [for (final day in map.days) dayOf(day)],
                  [
                    ('2026-11-14', 0, 'p1'),
                    ('2026-11-15', 1, 'p2'),
                    ('2026-11-16', 2, 'p3'),
                  ],
                );
              },
            );

            test(
              'then each stretch\'s cursor reads the page the history reads there.',
              () {
                expect(byCursor, history);
              },
            );
          });

          group(
            'when the thread opens at 15 November, by its day\'s stretch\'s cursor,',
            () {
              late MapDay day;
              late ChatPage page;

              setUpAll(() async {
                final map = await world.streams.map(agent.chatId);
                day = map.days.singleWhere((day) => day.day == '2026-11-15');
                page = await world.streams.page(
                  agent.chatId,
                  before: map.stretches[day.stretch].cursor,
                );
              });

              test(
                'then the page holds that day\'s session, its first message yours, p2.',
                () {
                  expect(
                    (idsOf(page).first, day.itemId, page.items.length),
                    (
                      'p2',
                      'p2',
                      6,
                    ),
                  );
                },
              );

              test(
                'then the page goes on to the 14th\'s, as the history does.',
                () {
                  expect(page.before, isNotNull);
                },
              );
            },
          );
        },
      );

      /// The maps the `map` events in [events] bring.
      List<ChatMap> mapsIn(List<ChatEvent> events) => [
        for (final event in events)
          if (event.kind == ChatEventKind.map) event.map!,
      ];

      /// The events of chat [chatId]'s stream in [world], as the phone
      /// watches it, once it began and the map was read after the stream's
      /// own read, whose changes its `map` events tell.
      Future<List<ChatEvent>> watchedIn(ChatWorld world, int chatId) async {
        final events = <ChatEvent>[];
        final watching = world.streams.watch(chatId).listen(events.add);
        addTearDown(watching.cancel);
        await until(() => events.isNotEmpty);
        await world.streams.map(chatId);
        return events;
      }

      group(
        'Given a Claude chat whose agent ran those three sessions, its map read, watched by the phone,',
        () {
          late String path;
          late List<ChatEvent> events;

          setUpAll(() async {
            final world = await worldOf();
            final (agent, paths) = await chatOf(world, [
              ('s-1', fourteenth),
              ('s-2', fifteenth),
              ('s-3', sixteenth),
            ]);
            path = paths.last;
            events = await watchedIn(world, agent.chatId);
          });

          group(
            'when your message "One more thing." comes at 13:00 on the 16th,',
            () {
              late ChatMap told;

              setUpAll(() async {
                await appendLines(path, [
                  claudePrompt(
                    'p4',
                    'One more thing.',
                    DateTime.utc(2026, 11, 16, 13),
                  ),
                ]);
                await until(() => mapsIn(events).isNotEmpty);
                told = mapsIn(events).single;
              });

              test(
                'then the phone gets the map from its fourth stretch on: the newest, with no cursor, your message\'s bubble alone, and no new day.',
                () {
                  expect(
                    [
                      told.first,
                      [for (final stretch in told.stretches) whole(stretch)],
                      [for (final day in told.days) dayOf(day)],
                    ],
                    [
                      3,
                      [
                        (
                          false,
                          DateTime.utc(2026, 11, 16, 13),
                          DateTime.utc(2026, 11, 16, 13),
                          1,
                          0,
                          0,
                        ),
                      ],
                      isEmpty,
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent ran those three sessions, watched by the phone, whose newest stretch, your message "One more thing." at 13:00 on the 16th, came after its map was read,',
        () {
          late String path;
          late List<ChatEvent> events;

          setUpAll(() async {
            final world = await worldOf();
            final (agent, paths) = await chatOf(world, [
              ('s-1', fourteenth),
              ('s-2', fifteenth),
              ('s-3', sixteenth),
            ]);
            path = paths.last;
            events = await watchedIn(world, agent.chatId);
            await appendLines(path, [
              claudePrompt(
                'p4',
                'One more thing.',
                DateTime.utc(2026, 11, 16, 13),
              ),
            ]);
            await until(() => mapsIn(events).isNotEmpty);
          });

          group('when its reply "Done." comes at 13:01,', () {
            late ChatMap cut;

            setUpAll(() async {
              await appendLines(path, [
                claudeReply(
                  'r4',
                  'Done.',
                  DateTime.utc(2026, 11, 16, 13, 1),
                  tokens: 9800,
                ),
              ]);
              await until(() => mapsIn(events).length == 2);
              cut = mapsIn(events).last;
            });

            test(
              'then the phone gets the fourth stretch cut, with its cursor and both bubbles, from the third on, whose cursor now ends where the fourth begins.',
              () {
                expect(
                  [
                    cut.first,
                    [for (final stretch in cut.stretches) whole(stretch)],
                  ],
                  [
                    2,
                    [
                      (
                        true,
                        DateTime.utc(2026, 11, 16, 12),
                        DateTime.utc(2026, 11, 16, 12, 2),
                        2,
                        1,
                        0,
                      ),
                      (
                        true,
                        DateTime.utc(2026, 11, 16, 13),
                        DateTime.utc(2026, 11, 16, 13, 1),
                        2,
                        0,
                        0,
                      ),
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat whose agent ran a session on the 14th, then another after /clear on the 15th, then paused and resumed that second session, which went on on the 16th,',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await worldOf();
            final List<String> paths;
            (agent, paths) = await chatOf(world, [
              ('s-1', fourteenth),
              ('s-2', fifteenth),
            ]);
            await world.labelSession(
              agent.id,
              sessionId: 's-2',
              path: paths.last,
              source: 'resume',
              at: 1794700000000,
            );
            await appendLines(paths.last, [
              claudePrompt('p5', 'Go on.', DateTime.utc(2026, 11, 16, 9)),
              claudeReply(
                'r5',
                'Going on.',
                DateTime.utc(2026, 11, 16, 9, 1),
                tokens: 42000,
              ),
            ]);
          });

          group('when its map is read,', () {
            late ChatMap map;

            setUpAll(() async {
              map = await world.streams.map(agent.chatId);
            });

            test(
              'then it holds the earlier session\'s stretch, then the resumed one\'s, its lines from before the pause and after.',
              () {
                expect(
                  [for (final stretch in map.stretches) whole(stretch)],
                  [
                    (
                      true,
                      DateTime.utc(2026, 11, 14, 12),
                      DateTime.utc(2026, 11, 14, 12, 1),
                      2,
                      0,
                      0,
                    ),
                    (
                      true,
                      DateTime.utc(2026, 11, 15, 12),
                      DateTime.utc(2026, 11, 16, 9, 1),
                      4,
                      2,
                      0,
                    ),
                  ],
                );
              },
            );

            test(
              'then its days are the 14th in the earlier stretch, and the 15th and 16th in the resumed one.',
              () {
                expect(
                  [for (final day in map.days) dayOf(day)],
                  [
                    ('2026-11-14', 0, 'p1'),
                    ('2026-11-15', 1, 'p2'),
                    ('2026-11-16', 1, 'p5'),
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a Codex chat whose pages stop at two items, its map read while it held your message and the agent\'s view_image call alone, the call with no output yet,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            world = await worldOf();
            agent = await world.launch(kind: AgentKind.codex);
            path = '${(await scratchFolder()).path}/codex-map.jsonl';
            await writeLines(path, [
              codexPrompt(
                'p1',
                'Read the diagram.',
                DateTime.utc(2026, 11, 14, 12),
              ),
              imageCall(DateTime.utc(2026, 11, 14, 12, 1)),
            ]);
            await world.labelSession(
              agent.id,
              sessionId: 'codex-map',
              path: path,
            );
            await world.streams.map(agent.chatId);
          });

          group(
            'when the call\'s output and the agent\'s reply come and the map is read again,',
            () {
              late ChatMap map;

              setUpAll(() async {
                await appendLines(path, [
                  imageOutput(DateTime.utc(2026, 11, 14, 12, 2)),
                  codexReply(
                    'r1',
                    'A parser.',
                    DateTime.utc(2026, 11, 14, 12, 3),
                  ),
                ]);
                map = await world.streams.map(agent.chatId);
              });

              test(
                'then it counts what the history draws now: your message and the reply, two bubbles, and no run, the call\'s line gone with its output.',
                () {
                  expect(
                    [for (final stretch in map.stretches) whole(stretch)],
                    [
                      (
                        true,
                        DateTime.utc(2026, 11, 14, 12),
                        DateTime.utc(2026, 11, 14, 12, 3),
                        2,
                        0,
                        0,
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Codex chat on the default pages, its map read while its one page held 999 of your messages and the agent\'s replies, then the agent\'s view_image call with no output yet,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            world = await worldOf(minItems: 50);
            agent = await world.launch(kind: AgentKind.codex);
            path = '${(await scratchFolder()).path}/codex-many.jsonl';
            final start = DateTime.utc(2026, 11, 14, 12);
            await writeLines(path, [
              for (var i = 0; i < 499; i++) ...[
                codexPrompt(
                  'p$i',
                  'Review the parser.',
                  start.add(Duration(seconds: 2 * i)),
                ),
                codexReply(
                  'r$i',
                  'Reviewed.',
                  start.add(Duration(seconds: 2 * i + 1)),
                ),
              ],
              codexPrompt(
                'p499',
                'Read the diagram.',
                start.add(const Duration(seconds: 998)),
              ),
              imageCall(start.add(const Duration(seconds: 999))),
            ]);
            await world.labelSession(agent.id, sessionId: 'many', path: path);
            await world.streams.map(agent.chatId);
          });

          group(
            'when the call\'s output and the agent\'s reply come and the map is read again,',
            () {
              late ChatMap map;

              setUpAll(() async {
                await appendLines(path, [
                  imageOutput(DateTime.utc(2026, 11, 14, 12, 16, 40)),
                  codexReply(
                    'r-last',
                    'Reviewed.',
                    DateTime.utc(2026, 11, 14, 12, 16, 41),
                  ),
                ]);
                map = await world.streams.map(agent.chatId);
              });

              test(
                'then it counts no run, as the history draws none: a thousand bubbles.',
                () {
                  expect(
                    [
                      for (final stretch in map.stretches)
                        (stretch.messages, stretch.runs, stretch.lines),
                    ],
                    [(1000, 0, 0)],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Codex chat whose pages stop at two items in windows of 400 bytes, whose one session holds your message on the 14th and the agent\'s view_image call with no output yet, then three of your messages with their replies on the 16th,',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await worldOf(window: 400);
            agent = await world.launch(kind: AgentKind.codex);
            final path = '${(await scratchFolder()).path}/codex-held.jsonl';
            await writeLines(path, [
              codexPrompt(
                'p1',
                'Read the diagram.',
                DateTime.utc(2026, 11, 14, 12),
              ),
              imageCall(DateTime.utc(2026, 11, 14, 12, 1)),
              for (var i = 2; i <= 4; i++) ...[
                codexPrompt(
                  'p$i',
                  'Review part $i.',
                  DateTime.utc(2026, 11, 16, 12, 2 * i),
                ),
                codexReply(
                  'r$i',
                  'Reviewed.',
                  DateTime.utc(2026, 11, 16, 12, 2 * i + 1),
                ),
              ],
            ]);
            await world.labelSession(agent.id, sessionId: 'held', path: path);
          });

          group('when its map is read, then each stretch\'s page,', () {
            late ChatMap map;
            late List<List<String>> history;
            late List<List<String>> byCursor;

            setUpAll(() async {
              map = await world.streams.map(agent.chatId);
              final pages = [await world.streams.page(agent.chatId)];
              while (pages.last.before != null) {
                pages.add(
                  await world.streams.page(
                    agent.chatId,
                    before: pages.last.before,
                  ),
                );
              }
              history = [for (final page in pages.reversed) idsOf(page)];
              byCursor = [
                for (final stretch in map.stretches)
                  idsOf(
                    await world.streams.page(
                      agent.chatId,
                      before: stretch.cursor,
                    ),
                  ),
              ];
            });

            test(
              'then the pages the call holds uncut are a stretch each, each cursor reading the page the history reads there.',
              () {
                expect([history.length > 1, byCursor], [true, history]);
              },
            );

            test(
              'then the 14th starts in the stretch whose page holds your message of that day.',
              () {
                final day = map.days.singleWhere(
                  (day) => day.day == '2026-11-14',
                );

                expect(byCursor[day.stretch], contains(day.itemId));
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat of 35 messages, yours and its agent\'s by turns, each of 512 bytes, on pages of six items at least read in windows of 4 KB, its map kept in a folder and read once,',
        () {
          late Directory folder;
          late ChatWorld world;
          late AgentView agent;
          late ChatMap map;
          final messages = [for (var n = 1; n <= 35; n++) 'm$n'];

          setUp(() async {
            folder = await Directory.systemTemp.createTemp('maps.');
            addTearDown(() => folder.delete(recursive: true));
            world = await worldOf(
              minItems: 6,
              window: 4096,
              maps: MapKeeper(directory: folder.path),
            );
            (agent, _) = await chatOf(world, [
              (
                's-1',
                [
                  for (var n = 1; n <= 35; n++)
                    lineOf(
                      512,
                      (text) => n.isOdd
                          ? claudePrompt(
                              'm$n',
                              text,
                              DateTime.utc(2026, 11, 14, 12, n),
                            )
                          : claudeReply(
                              'm$n',
                              text,
                              DateTime.utc(2026, 11, 14, 12, n),
                              tokens: 1000,
                            ),
                    ),
                ],
              ),
            ]);
            map = await world.streams.map(agent.chatId);
          });

          /// The messages each stretch's page holds, read from [on] by the
          /// stretch's cursor.
          Future<List<List<String>>> byCursor(ChatWorld on) async => [
            for (final stretch in map.stretches)
              idsOf(
                await on.streams.page(agent.chatId, before: stretch.cursor),
              ),
          ];

          test(
            'when each of its stretches is read by its cursor, '
            'then they hold every message, in order, none left between two.',
            () async {
              final pages = await byCursor(world);

              expect([for (final page in pages) ...page], messages);
            },
          );

          test(
            'when a server that reads pages in windows of 1 KB takes its place, and each stretch is read by its cursor, '
            'then they hold every message, in order, none left between two.',
            () async {
              await world.close();
              final after = await worldOf(
                minItems: 6,
                window: 1024,
                before: world,
                maps: MapKeeper(directory: folder.path),
              );
              await until(
                () => after.agents.chat(agent.chatId) != null,
                what: 'the chat after the restart',
              );

              final pages = await byCursor(after);

              expect([for (final page in pages) ...page], messages);
            },
          );
        },
      );

      group(
        'Given a Claude chat of 11 messages, yours and its agent\'s by turns, each of 512 bytes, on pages of six items at least read in windows of 4 KB, its map read once,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          /// Message [n], your prompt or the agent's reply, 512 bytes long.
          String message(int n) {
            final at = DateTime.utc(2026, 11, 14, 12, n);
            return lineOf(
              512,
              (text) => n.isOdd
                  ? claudePrompt('m$n', text, at)
                  : claudeReply('m$n', text, at, tokens: 1000),
            );
          }

          setUp(() async {
            world = await worldOf(minItems: 6, window: 4096);
            final (launched, paths) = await chatOf(world, [
              ('s-1', [for (var n = 1; n <= 11; n++) message(n)]),
            ]);
            agent = launched;
            path = paths.single;
            await world.streams.map(agent.chatId);
          });

          test(
            'when 13 more come, its map is read again and each stretch is read by its cursor, '
            'then the stretches hold messages 1 to 11, 12 to 16, fewer than a page, and 17 to 24, none of them twice.',
            () async {
              await appendLines(path, [
                for (var n = 12; n <= 24; n++) message(n),
              ]);
              final map = await world.streams.map(agent.chatId);
              final pages = [
                for (final stretch in map.stretches)
                  idsOf(
                    await world.streams.page(
                      agent.chatId,
                      before: stretch.cursor,
                    ),
                  ),
              ];

              expect(pages, [
                [for (var n = 1; n <= 11; n++) 'm$n'],
                [for (var n = 12; n <= 16; n++) 'm$n'],
                [for (var n = 17; n <= 24; n++) 'm$n'],
              ]);
            },
          );
        },
      );

      group(
        'Given a Codex chat on the default pages whose session on the 14th was left with your message and the agent\'s view_image call with no output, then fifty messages after /clear on the 16th,',
        () {
          late ChatWorld world;
          late AgentView agent;
          var pagesRead = 0;

          setUpAll(() async {
            world = await worldOf(
              minItems: 50,
              counted: (pager) {
                pagesRead++;
                return pager;
              },
            );
            agent = await world.launch(kind: AgentKind.codex);
            final folder = (await scratchFolder()).path;
            await writeLines('$folder/earlier.jsonl', [
              codexPrompt(
                'earlier',
                'Read the diagram.',
                DateTime.utc(2026, 11, 14, 12),
              ),
              imageCall(DateTime.utc(2026, 11, 14, 12, 1)),
            ]);
            await writeLines('$folder/later.jsonl', [
              for (var i = 0; i < 25; i++) ...[
                codexPrompt(
                  'p$i',
                  'Review the lexer.',
                  DateTime.utc(2026, 11, 16, 12, i * 2),
                ),
                codexReply(
                  'r$i',
                  'Reviewed.',
                  DateTime.utc(2026, 11, 16, 12, i * 2 + 1),
                ),
              ],
            ]);
            await world.labelSession(
              agent.id,
              sessionId: 'earlier',
              path: '$folder/earlier.jsonl',
              at: 1794657600000,
            );
            await world.labelSession(
              agent.id,
              sessionId: 'later',
              path: '$folder/later.jsonl',
              source: 'clear',
              at: 1794830400000,
            );
          });

          group('when its map is read, then read again with nothing new,', () {
            late ChatMap map;
            late ChatPage opened;
            late int readAgain;

            setUpAll(() async {
              map = await world.streams.map(agent.chatId);
              final day = map.days.singleWhere(
                (day) => day.day == '2026-11-14',
              );
              opened = await world.streams.page(
                agent.chatId,
                before: map.stretches[day.stretch].cursor,
              );
              pagesRead = 0;
              await world.streams.map(agent.chatId);
              readAgain = pagesRead;
            });

            test(
              'then the 14th opens on its session\'s page, holding your message of that day.',
              () {
                expect(idsOf(opened), contains('earlier'));
              },
            );

            test(
              'then the second read reads no page: the earlier session\'s call, which can\'t end now, holds no cut back.',
              () {
                expect(readAgain, 0);
              },
            );
          });
        },
      );

      group(
        'Given a Codex chat on the default pages whose session on the 14th held twenty-five of your messages with their replies, then the agent\'s view_image call with no output, then your message and its reply after /clear on the 16th, its one page holding both sessions, its map read,',
        () {
          late ChatWorld world;
          late AgentView agent;
          var pagesRead = 0;

          setUpAll(() async {
            world = await worldOf(
              minItems: 50,
              counted: (pager) {
                pagesRead++;
                return pager;
              },
            );
            agent = await world.launch(kind: AgentKind.codex);
            final folder = (await scratchFolder()).path;
            await writeLines('$folder/earlier.jsonl', [
              for (var i = 0; i < 25; i++) ...[
                codexPrompt(
                  'p$i',
                  'Review the parser.',
                  DateTime.utc(2026, 11, 14, 12, i * 2),
                ),
                codexReply(
                  'r$i',
                  'Reviewed.',
                  DateTime.utc(2026, 11, 14, 12, i * 2 + 1),
                ),
              ],
              imageCall(DateTime.utc(2026, 11, 14, 13)),
            ]);
            await writeLines('$folder/later.jsonl', [
              codexPrompt(
                'later',
                'Review the lexer.',
                DateTime.utc(2026, 11, 16, 12),
              ),
              codexReply(
                'later-r',
                'Reviewed.',
                DateTime.utc(2026, 11, 16, 12, 1),
              ),
            ]);
            await world.labelSession(
              agent.id,
              sessionId: 'earlier',
              path: '$folder/earlier.jsonl',
              at: 1794657600000,
            );
            await world.labelSession(
              agent.id,
              sessionId: 'later',
              path: '$folder/later.jsonl',
              source: 'clear',
              at: 1794830400000,
            );
            await world.streams.map(agent.chatId);
          });

          group('when its map is read again with nothing new,', () {
            late int readAgain;

            setUpAll(() async {
              pagesRead = 0;
              await world.streams.map(agent.chatId);
              readAgain = pagesRead;
            });

            test(
              'then it reads no page: the earlier session\'s call holds no cut back, though its page goes on into the current session.',
              () {
                expect(readAgain, 0);
              },
            );
          });
        },
      );

      group(
        'Given a Codex chat on the default pages whose session on the 14th held twenty-five of your messages with their replies, then after /clear on the 16th your message and the agent\'s view_image call with no output yet, its one page holding both sessions, its map read,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String later;

          setUpAll(() async {
            world = await worldOf(minItems: 50);
            agent = await world.launch(kind: AgentKind.codex);
            final folder = (await scratchFolder()).path;
            later = '$folder/later.jsonl';
            await writeLines('$folder/earlier.jsonl', [
              for (var i = 0; i < 25; i++) ...[
                codexPrompt(
                  'p$i',
                  'Review the parser.',
                  DateTime.utc(2026, 11, 14, 12, i * 2),
                ),
                codexReply(
                  'r$i',
                  'Reviewed.',
                  DateTime.utc(2026, 11, 14, 12, i * 2 + 1),
                ),
              ],
            ]);
            await writeLines(later, [
              codexPrompt(
                'later',
                'Read the diagram.',
                DateTime.utc(2026, 11, 16, 12),
              ),
              imageCall(DateTime.utc(2026, 11, 16, 12, 1)),
            ]);
            await world.labelSession(
              agent.id,
              sessionId: 'earlier',
              path: '$folder/earlier.jsonl',
              at: 1794657600000,
            );
            await world.labelSession(
              agent.id,
              sessionId: 'later',
              path: later,
              source: 'clear',
              at: 1794830400000,
            );
            await world.streams.map(agent.chatId);
          });

          group(
            'when the call\'s output and the agent\'s reply come and the map is read again,',
            () {
              late ChatMap map;

              setUpAll(() async {
                await appendLines(later, [
                  imageOutput(DateTime.utc(2026, 11, 16, 12, 2)),
                  codexReply(
                    'later-r',
                    'A parser.',
                    DateTime.utc(2026, 11, 16, 12, 3),
                  ),
                ]);
                map = await world.streams.map(agent.chatId);
              });

              test(
                'then it counts what the history draws now: fifty-two bubbles and no run, the call\'s line gone with its output.',
                () {
                  expect(
                    [
                      for (final stretch in map.stretches)
                        (stretch.messages, stretch.runs, stretch.lines),
                    ],
                    [(52, 0, 0)],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose thread holds your message and fifty of the agent\'s replies, whose server restarted and read its map before its threads started,',
        () {
          late ChatWorld after;
          late int chatId;
          late ThreadService threads;

          setUpAll(() async {
            final before = await ThreadWorld.start(sessionBuilder);
            final chat = await before.claudeChat(session: 'map-thread');
            chatId = chat.chatId;
            final thread = await before.threads.begin(
              chat.chatId,
              'Review the parser.',
              topic: 'Parser',
            );
            final at = DateTime.utc(2026, 11, 16, 9);
            await before.write(
              chat,
              [
                claudePrompt(
                  'p1',
                  '[thread t1 · Parser] Review the parser.',
                  at,
                ),
                for (var i = 0; i < 50; i++)
                  claudeReply(
                    'r$i',
                    'Parser step $i checked.',
                    at.add(Duration(seconds: i + 1)),
                    tokens: 100,
                  ),
                claudeTurnEnd('e1', at.add(const Duration(minutes: 1))),
              ],
              read: () =>
                  before.toldSpanOf(chat, thread.id!) &&
                  before.toldItem(chat, 'r49'),
            );
            await before.close();
            ThreadService? started;
            after = await ChatWorld.start(
              sessionBuilder,
              core: before.chats.core,
              terminals: before.chats.terminals,
              recordedLines: (id) => started?.chatLinesOf(id) ?? [],
              beforeRows: (world) async {
                // As `run` has it: the server serves once its agents start,
                // before its threads do.
                await world.streams.map(chat.chatId);
                started = ThreadService(
                  directory: before.directory.path,
                  withSession: world.withSession,
                  agents: world.agents,
                  transcripts: world.transcripts,
                  team: world.team,
                  list: world.list,
                );
                await started!.start();
                addTearDown(started!.close);
              },
            );
            threads = started!;
            await threads.written;
          });

          group('when its map is read once the threads started,', () {
            late ChatMap map;

            setUpAll(() async {
              map = await after.streams.map(chatId);
            });

            test(
              'then it counts the chat\'s own alone: the thread\'s line, and none of the thread\'s messages.',
              () {
                expect(
                  [
                    for (final stretch in map.stretches)
                      (stretch.messages, stretch.runs, stretch.lines),
                  ],
                  [(0, 0, 1)],
                );
              },
            );
          });
        },
      );

      group(
        'Given a watched Claude chat holding your message, its map read, whose agent waits on an Allow? to run "ls -la",',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String id;
          late List<ChatEvent> events;

          setUpAll(() async {
            world = await ApprovalWorld.start(sessionBuilder);
            agent = await world.launch();
            final transcript = await world.transcriptOf(agent);
            await world.write(transcript, [
              claudePrompt('p1', 'Review the parser.', DateTime.now().toUtc()),
            ]);
            events = <ChatEvent>[];
            final watching = world.streams
                .watch(agent.chatId)
                .listen(events.add);
            addTearDown(watching.cancel);
            await until(
              () => events.any((event) => event.kind == ChatEventKind.resync),
            );
            await world.streams.map(agent.chatId);
            world.block(agent.id, turn: 1);
            id = await world.ask(agent.id, what: 'ls -la');
            await until(
              () => events.any((event) => event.kind == ChatEventKind.approval),
            );
          });

          group(
            'when you allow it, and its line comes with no other line of its transcript,',
            () {
              late ChatMap told;

              setUpAll(() async {
                world.hookTakesReplies();
                await world.approvals.answer(id, allow: true);
                await world.lineOnce(agent.chatId, id);
                await until(() => mapsIn(events).isNotEmpty);
                told = mapsIn(events).last;
              });

              test(
                'then the phone gets the map whose newest stretch holds your message\'s bubble and the Allow?\'s line.',
                () {
                  expect(
                    [
                      told.first,
                      [
                        for (final stretch in told.stretches)
                          (
                            stretch.cursor,
                            stretch.messages,
                            stretch.runs,
                            stretch.lines,
                          ),
                      ],
                    ],
                    [
                      0,
                      [(null, 1, 0, 1)],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent ran those three sessions, on a server that keeps maps in a folder, its map read once,',
        () {
          late ChatWorld before;
          late AgentView agent;
          late Directory folder;
          late ChatMap first;

          setUpAll(() async {
            folder = await Directory.systemTemp.createTemp('maps.');
            addTearDown(() => folder.delete(recursive: true));
            before = await worldOf(maps: MapKeeper(directory: folder.path));
            (agent, _) = await chatOf(before, [
              ('s-1', fourteenth),
              ('s-2', fifteenth),
              ('s-3', sixteenth),
            ]);
            first = await before.streams.map(agent.chatId);
          });

          group('when the server restarts and the map is read again,', () {
            var pagesRead = 0;
            late ChatMap again;

            setUpAll(() async {
              await before.close();
              final after = await worldOf(
                before: before,
                maps: MapKeeper(directory: folder.path),
                counted: (pager) {
                  pagesRead++;
                  return pager;
                },
              );
              await until(
                () => after.agents.chat(agent.chatId) != null,
                what: 'the chat on the server started again',
              );
              pagesRead = 0;
              again = await after.streams.map(agent.chatId);
            });

            test('then it reads no page of the history for it.', () {
              expect(pagesRead, 0);
            });

            test('then it is the map read before the restart.', () {
              expect(again.toJson(), first.toJson());
            });
          });

          group(
            'when the server restarts, and its newest page is asked while its map still loads,',
            () {
              late ChatPage shown;
              late ChatPage page;

              setUpAll(() async {
                shown = await before.streams.page(agent.chatId);
                await before.close();
                final loads = Completer<void>();
                addTearDown(loads.complete);
                final after = await worldOf(
                  before: before,
                  maps: MapKeeper(
                    directory: folder.path,
                    readAside: <R>(read) async {
                      await untilDone(loads.future, 'its map to load');
                      return read();
                    },
                  ),
                );
                await until(
                  () => after.agents.chat(agent.chatId) != null,
                  what: 'the chat on the server started again',
                );
                page = await untilDone(
                  after.streams.page(agent.chatId),
                  'the newest page',
                );
              });

              test(
                'then it comes as it was before the restart, how it leads in from what came before it among it (S840).',
                () {
                  expect(page.lead, isNotNull);
                  expect(page.toJson(), shown.toJson());
                },
              );
            },
          );

          group(
            'when the server restarts, and stops as the map is asked for,',
            () {
              var pagesRead = 0;
              late Object? answer;

              setUpAll(() async {
                await before.close();
                final aside = ReadsAside();
                final after = await worldOf(
                  before: before,
                  maps: MapKeeper(
                    directory: folder.path,
                    readAside: aside.run,
                  ),
                  counted: (pager) {
                    pagesRead++;
                    return pager;
                  },
                );
                await until(
                  () => after.agents.chat(agent.chatId) != null,
                  what: 'the chat on the server started again',
                );
                pagesRead = 0;
                await aside.close();
                answer = await after.streams
                    .map(agent.chatId)
                    .then<Object?>(
                      (map) => map,
                      onError: (Object error) => error,
                    );
              });

              test('then it is refused.', () {
                expect(answer, isA<ReadsOver>());
              });

              test(
                'then no page of the history is read to cut it anew (S828).',
                () {
                  expect(pagesRead, 0);
                },
              );
            },
          );

          group(
            'when the server restarts with no map kept, and stops as the first page of the history is read to cut one,',
            () {
              var pagesRead = 0;
              late Object? answer;

              setUpAll(() async {
                await before.close();
                final none = await Directory.systemTemp.createTemp('maps.');
                addTearDown(() => none.delete(recursive: true));
                void Function()? asFirstRead;
                final after = await worldOf(
                  before: before,
                  maps: MapKeeper(directory: none.path),
                  counted: (pager) {
                    pagesRead++;
                    asFirstRead?.call();
                    return pager;
                  },
                );
                await until(
                  () => after.agents.chat(agent.chatId) != null,
                  what: 'the chat on the server started again',
                );
                pagesRead = 0;
                asFirstRead = after.transcripts.stopReading;
                answer = await after.streams
                    .map(agent.chatId)
                    .then<Object?>(
                      (map) => map,
                      onError: (Object error) => error,
                    );
              });

              test('then it is refused.', () {
                expect(answer, isA<ReadsOver>());
              });

              test('then no page is read after that one (S828).', () {
                expect(pagesRead, 1);
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat of the 14th and the 15th, on a server that keeps maps in a folder, its map read once,',
        () {
          late Directory folder;
          late ChatWorld world;
          late AgentView agent;
          late String session;
          late File kept;
          late String keptBefore;

          setUp(() async {
            folder = await Directory.systemTemp.createTemp('maps.');
            addTearDown(() => folder.delete(recursive: true));
            world = await worldOf(maps: MapKeeper(directory: folder.path));
            final List<String> paths;
            (agent, paths) = await chatOf(world, [
              ('s-1', fourteenth),
              ('s-2', fifteenth),
            ]);
            session = paths.last;
            await world.streams.map(agent.chatId);
            kept = File('${folder.path}/${agent.chatId}.json');
            await until(kept.existsSync, what: 'its map kept');
            keptBefore = await kept.readAsString();
          });

          /// Your question [n] on the 16th and its answer, a page.
          List<String> asked(int n) => [
            claudePrompt(
              'ask-$n',
              'Is step $n done?',
              DateTime.utc(2026, 11, 16, 12, n),
            ),
            claudeReply(
              'answer-$n',
              'Step $n is done.',
              DateTime.utc(2026, 11, 16, 12, n, 30),
              tokens: 42000,
            ),
          ];

          /// Closes [world] and starts a server on the maps it kept, whose
          /// map of the chat it reads, and how many pages for it.
          Future<({ChatMap map, int pagesRead})> restarted() async {
            await world.close();
            var pagesRead = 0;
            final after = await worldOf(
              before: world,
              maps: MapKeeper(directory: folder.path),
              counted: (pager) {
                pagesRead++;
                return pager;
              },
            );
            world = after;
            await until(
              () => after.agents.chat(agent.chatId) != null,
              what: 'the chat after the restart',
            );
            pagesRead = 0;
            final map = await after.streams.map(agent.chatId);
            return (map: map, pagesRead: pagesRead);
          }

          group(
            'when you ask one thing more, its map is read again and the server restarts,',
            () {
              late ChatMap before;
              late String keptAfter;
              late ({ChatMap map, int pagesRead}) again;

              setUp(() async {
                await appendLines(session, asked(1));
                before = await world.streams.map(agent.chatId);
                again = await restarted();
                keptAfter = await kept.readAsString();
              });

              test(
                'then its file holds what it held, and after it a line with the new stretch alone.',
                () {
                  expect(keptAfter, startsWith('$keptBefore\n'));
                  final added =
                      jsonDecode(keptAfter.substring(keptBefore.length))
                          as Map<String, Object?>;
                  expect(added['stretches'], hasLength(1));
                },
              );

              test('then its map is the one read before the restart.', () {
                expect(again.map.toJson(), before.toJson());
              });

              test('then no page of the history is read for it.', () {
                expect(again.pagesRead, 0);
              });
            },
          );

          group(
            'when you ask one thing more, and the server stops halfway through keeping it and starts again,',
            () {
              late ChatMap before;
              late ({ChatMap map, int pagesRead}) again;
              late List<String> linesKept;

              setUp(() async {
                await appendLines(session, asked(1));
                before = await world.streams.map(agent.chatId);
                await world.close();
                final whole = await kept.readAsString();
                await kept.writeAsString(
                  whole.substring(0, (keptBefore.length + whole.length) ~/ 2),
                );
                again = await restarted();
                await world.close();
                linesKept = await kept.readAsLines();
              });

              test('then its map is the one read before the stop.', () {
                expect(again.map.toJson(), before.toJson());
              });

              test('then its file holds whole lines alone again.', () {
                expect(
                  linesKept.map(jsonDecode),
                  everyElement(isA<Map<String, Object?>>()),
                );
              });
            },
          );

          group(
            'when you ask thirty things more, its map read after each, and the server restarts,',
            () {
              late ChatMap before;
              late List<String> linesKept;
              late ({ChatMap map, int pagesRead}) again;

              setUp(() async {
                for (var n = 1; n <= 30; n++) {
                  await appendLines(session, asked(n));
                  before = await world.streams.map(agent.chatId);
                }
                again = await restarted();
                linesKept = await kept.readAsLines();
              });

              test(
                'then its file was written whole on the way: it holds fewer lines than you asked things.',
                () {
                  expect(linesKept, hasLength(lessThan(30)));
                },
              );

              test('then its map is the one read before the restart.', () {
                expect(again.map.toJson(), before.toJson());
              });

              test('then no page of the history is read for it.', () {
                expect(again.pagesRead, 0);
              });
            },
          );
        },
      );

      group(
        "Given a Claude chat of three sessions, one a day from the 14th, a usage limit's line of its server's on the 14th, and its map kept in a folder,",
        () {
          final limit = chatItem(
            id: 'limit:1',
            kind: ChatItemKind.limitReached,
            at: DateTime.utc(2026, 11, 14, 12, 2),
          );
          late ChatWorld before;
          late AgentView agent;
          late Directory folder;
          late ChatMap first;

          setUp(() async {
            folder = await Directory.systemTemp.createTemp('maps.');
            addTearDown(() => folder.delete(recursive: true));
            before = await worldOf(
              maps: MapKeeper(directory: folder.path),
              recorded: [limit],
            );
            (agent, _) = await chatOf(before, [
              ('s-1', fourteenth),
              ('s-2', fifteenth),
              ('s-3', sixteenth),
            ]);
            first = await before.streams.map(agent.chatId);
            await before.close();
          });

          /// The map as a server started again reads it, [recorded] its
          /// chat's lines then, and how many pages of the history it read.
          Future<({ChatMap map, int pages})> readAgain({
            required List<ChatItem> recorded,
          }) async {
            var pages = 0;
            final after = await worldOf(
              before: before,
              maps: MapKeeper(directory: folder.path),
              recorded: recorded,
              counted: (pager) {
                pages++;
                return pager;
              },
            );
            await until(
              () => after.agents.chat(agent.chatId) != null,
              what: 'the chat on the server started again',
            );
            pages = 0;
            final map = await after.streams.map(agent.chatId);
            return (map: map, pages: pages);
          }

          test(
            'kept by a version before limits were told in it, '
            'when the server restarts and the map is read again, '
            'then it is that map, with no page of the history read for it.',
            () async {
              final kept = File('${folder.path}/${agent.chatId}.json');
              final map = jsonDecode(await kept.readAsString()) as Map;
              map
                ..remove('runRules')
                ..['runs'] = '';
              await kept.writeAsString(jsonEncode(map));

              final again = await readAgain(recorded: [limit]);

              expect(
                (again.pages, jsonEncode(again.map.toJson())),
                (0, jsonEncode(first.toJson())),
              );
            },
          );

          test(
            'kept by this version, '
            'when the server restarts, the limit no longer among its lines, and the map is read again, '
            'then the history is read, and the map cut anew.',
            () async {
              final again = await readAgain(recorded: const []);

              expect(again.pages, greaterThan(0));
            },
          );
        },
      );

      group(
        "Given a Claude chat of a session of your message, one of another agent's mail and a note of yours, and one of another message, each answered, whose map the version before a note's answer was a bubble kept: that answer in the mail's run,",
        () {
          late ChatWorld before;
          late AgentView agent;
          late List<String> paths;
          late Directory folder;
          late File kept;

          /// Another agent's mail at [at] and the agent's answer to it, then
          /// your note an hour later, as the server types it, and the answer
          /// to that; each line's id ends in [id].
          List<String> mailThenNote(String id, DateTime at) => [
            claudePrompt(
              'm$id',
              '<hc from="t7 review">Tests pass on main.</hc>',
              at,
            ),
            claudeReply(
              'a$id',
              'Noted.',
              at.add(const Duration(minutes: 1)),
              tokens: 40500,
            ),
            claudeTurnEnd('d$id', at.add(const Duration(minutes: 2))),
            claudePrompt(
              'n$id',
              typedNote([
                'harbor-review page note n3 on lib/mooring.dart:12 at 74271bd · “Can this be fixed?”',
              ]),
              at.add(const Duration(hours: 1)),
            ),
            claudeReply(
              'r$id',
              'It can: the lock goes in the setUp.',
              at.add(const Duration(hours: 1, minutes: 1)),
              tokens: 41000,
            ),
            claudeTurnEnd('e$id', at.add(const Duration(hours: 1, minutes: 2))),
          ];

          setUp(() async {
            folder = await Directory.systemTemp.createTemp('maps.');
            addTearDown(() => folder.delete(recursive: true));
            before = await worldOf(maps: MapKeeper(directory: folder.path));
            (agent, paths) = await chatOf(before, [
              ('s-1', fourteenth),
              ('s-2', mailThenNote('2', DateTime.utc(2026, 11, 15, 11))),
              (
                's-3',
                [
                  claudePrompt('p3', 'Go on.', DateTime.utc(2026, 11, 16, 12)),
                  claudeReply(
                    'r3',
                    'Going on.',
                    DateTime.utc(2026, 11, 16, 12, 1),
                    tokens: 42000,
                  ),
                  claudeTurnEnd('e3', DateTime.utc(2026, 11, 16, 12, 2)),
                ],
              ),
            ]);
            await before.streams.map(agent.chatId);
            await before.close();
            kept = File('${folder.path}/${agent.chatId}.json');
            await kept.writeAsString(
              keptMapOfRules2.replaceAll(
                '@folder',
                File(paths.first).parent.path,
              ),
            );
          });

          /// The chat's map as a server started again reads it, and how many
          /// pages of the history it read for it.
          Future<({ChatWorld world, ChatMap map, int pages})>
          readAgain() async {
            var pages = 0;
            final after = await worldOf(
              before: before,
              maps: MapKeeper(directory: folder.path),
              counted: (pager) {
                pages++;
                return pager;
              },
            );
            await until(
              () => after.agents.chat(agent.chatId) != null,
              what: 'the chat on the server started again',
            );
            pages = 0;
            final map = await after.streams.map(agent.chatId);
            return (world: after, map: map, pages: pages);
          }

          List<(int, int)> countsOf(ChatMap map) => [
            for (final stretch in map.stretches)
              (stretch.messages, stretch.runs),
          ];

          test(
            'when this server reads it, '
            'then its stretches count as they did, with no page of the history read (S992).',
            () async {
              final again = await readAgain();

              expect(
                (again.pages, '${countsOf(again.map)}'),
                (
                  0,
                  '[(2, 0), (0, 1), (2, 0)]',
                ),
              );
            },
          );

          test(
            'when a part of what this version tells in it is gone, and this server reads it, '
            'then it\'s made anew, the note\'s answer a bubble (S992).',
            () async {
              final map = jsonDecode(await kept.readAsString()) as Map;
              map['noted'] = false;
              await kept.writeAsString(jsonEncode(map));

              final again = await readAgain();

              expect('${countsOf(again.map)}', '[(2, 0), (1, 1), (2, 0)]');
            },
          );

          test(
            'when the agent answers another mail and another note of yours on this server, '
            'then that answer is a bubble, and the one before stays in its run (S941, S992).',
            () async {
              final again = await readAgain();
              await appendLines(
                paths.last,
                mailThenNote('4', DateTime.utc(2026, 11, 16, 13)),
              );
              final map = await again.world.streams.map(agent.chatId);

              expect(
                (
                  map.stretches[1].messages,
                  map.stretches.fold(0, (sum, each) => sum + each.messages),
                ),
                (0, 5),
              );
            },
          );

          test(
            'when the agent answers another mail and another note of yours, and a server started again after reads it, '
            'then it reads no page of the history for it either, and each line of the file is one the version before takes (S992).',
            () async {
              final again = await readAgain();
              await appendLines(
                paths.last,
                mailThenNote('4', DateTime.utc(2026, 11, 16, 13)),
              );
              final grown = await again.world.streams.map(agent.chatId);
              await again.world.close();
              before = again.world;
              final last = await readAgain();

              expect(
                (
                  last.pages,
                  '${countsOf(last.map)}',
                  [
                    for (final line in kept.readAsLinesSync())
                      (jsonDecode(line) as Map)['foldRules'],
                  ].join(' '),
                ),
                (0, '${countsOf(grown)}', '2 2'),
              );
            },
          );
        },
      );

      group(
        "Given a Claude chat of a session of your message and its reply, and one of your message, a call, a compaction, a call and the reply, whose map the version before a compaction was a step of its run kept: a line alone between two runs,",
        () {
          late ChatWorld before;
          late AgentView agent;
          late List<String> paths;
          late Directory folder;

          setUp(() async {
            folder = await Directory.systemTemp.createTemp('maps.');
            addTearDown(() => folder.delete(recursive: true));
            before = await worldOf(maps: MapKeeper(directory: folder.path));
            (agent, paths) = await chatOf(before, [
              ('s-1', fourteenth),
              ('s-2', compactedTurn('4', DateTime.utc(2026, 11, 16, 12))),
            ]);
            await before.streams.map(agent.chatId);
            await before.close();
            await File('${folder.path}/${agent.chatId}.json').writeAsString(
              keptMapOfCompaction.replaceAll(
                '@folder',
                File(paths.first).parent.path,
              ),
            );
          });

          /// The chat's map as a server started again reads it, and how many
          /// pages of the history it read for it.
          Future<({ChatWorld world, ChatMap map, int pages})>
          readAgain() async {
            var pages = 0;
            final after = await worldOf(
              before: before,
              maps: MapKeeper(directory: folder.path),
              counted: (pager) {
                pages++;
                return pager;
              },
            );
            await until(
              () => after.agents.chat(agent.chatId) != null,
              what: 'the chat on the server started again',
            );
            pages = 0;
            final map = await after.streams.map(agent.chatId);
            return (world: after, map: map, pages: pages);
          }

          test(
            'when this server reads it, '
            'then its stretches count as they did, with no page of the history read (S1032).',
            () async {
              final again = await readAgain();

              expect(
                (
                  again.pages,
                  [
                    for (final stretch in again.map.stretches)
                      (stretch.messages, stretch.runs, stretch.lines),
                  ].join(' '),
                ),
                (0, '(2, 0, 0) (2, 2, 1)'),
              );
            },
          );

          test(
            'when another such turn comes on this server, '
            'then its compaction is a step of its one run, and the one before stays a line alone (S1032).',
            () async {
              final again = await readAgain();
              await appendLines(
                paths.last,
                compactedTurn('5', DateTime.utc(2026, 11, 16, 13)),
              );
              final map = await again.world.streams.map(agent.chatId);

              final after = map.stretches.skip(2);
              expect(
                (
                  map.stretches[1].runs,
                  map.stretches[1].lines,
                  after.fold(0, (sum, each) => sum + each.runs),
                  after.fold(0, (sum, each) => sum + each.lines),
                ),
                (2, 1, 1, 0),
              );
            },
          );
        },
      );

      group(
        "Given a Claude chat whose session holds your message, Ruddr's resume and the agent's reply, on a server that keeps maps in a folder, its map kept as the fold before team/p29 A left it: the reply in the resume's run, one bubble,",
        () {
          late ChatWorld before;
          late AgentView agent;
          late Directory folder;

          setUpAll(() async {
            folder = await Directory.systemTemp.createTemp('maps.');
            addTearDown(() => folder.delete(recursive: true));
            before = await worldOf(maps: MapKeeper(directory: folder.path));
            (agent, _) = await chatOf(before, [
              (
                's-1',
                [
                  claudePrompt(
                    'ask',
                    'Did the parser pass?',
                    DateTime.utc(2026, 11, 14, 12),
                  ),
                  claudePrompt(
                    'resume',
                    resumeNote,
                    DateTime.utc(2026, 11, 14, 14),
                  ),
                  claudeReply(
                    'reply',
                    'Yes, the parser passed.',
                    DateTime.utc(2026, 11, 14, 14, 1),
                    tokens: 3000,
                  ),
                ],
              ),
            ]);
            await before.streams.map(agent.chatId);
            await before.close();
            // As a server before it kept it: with no rules named, its
            // stretch counting the reply in the resume's run.
            final kept = File('${folder.path}/${agent.chatId}.json');
            final map = jsonDecode(await kept.readAsString()) as Map;
            map.remove('foldRules');
            ((map['stretches'] as List).last as Map)['messages'] = 1;
            (map['fold'] as Map)
              ..['yours'] = false
              ..['inRun'] = true
              ..['joins'] = null;
            await kept.writeAsString(jsonEncode(map));
          });

          group('when the server restarts and the map is read again,', () {
            late ChatMap again;

            setUpAll(() async {
              final after = await worldOf(
                before: before,
                maps: MapKeeper(directory: folder.path),
              );
              await until(
                () => after.agents.chat(agent.chatId) != null,
                what: 'the chat on the server started again',
              );
              again = await after.streams.map(agent.chatId);
            });

            test(
              'then its stretch counts two bubbles, your message and the reply.',
              () {
                expect(
                  [
                    for (final stretch in again.stretches) stretch.messages,
                  ],
                  [2],
                );
              },
            );
          });
        },
      );

      group(
        'Given a Codex chat on pages of at least 50 items, looking no way ahead, whose session on the 14th held ten of your messages with their replies, '
        'then after /clear on the 16th your message and the agent\'s view_image call with no output yet, the lines its map\'s read parses counted,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late Map<String, List<String>> sessions;

          // A map's lines are parsed as they're read aside (S945), once for
          // each time they're read there; one parsed on the loop is counted by
          // its text.
          final aside = CountedReads();
          final parses = <String, int>{};
          const asked = #mapAsked;

          /// How many times each of [lines], all those of the file at [path], was
          /// parsed (mechanics only).
          List<int> timesParsed(String path, List<String> lines) {
            final times = <int>[];
            var start = 0;
            for (final line in lines) {
              final end = start + utf8.encode(line).length;
              final read = aside.ranges.where(
                (range) =>
                    range.path == path &&
                    range.start <= start &&
                    range.end >= end,
              );
              times.add(read.length + (parses[line] ?? 0));
              start = end + 1;
            }
            return times;
          }

          setUpAll(() async {
            world = await worldOf(
              minItems: 50,
              counted: (pager) => TranscriptPager(
                adapter: CountedParses(pager.adapter, parses),
                minItems: pager.minItems,
                window: pager.window,
                lookAhead: 0,
              ),
              readAside: <R>(read) => Zone.current[asked] == true
                  ? aside.run(() async => read())
                  : readOnLoop(read),
            );
            agent = await world.launch(kind: AgentKind.codex);
            final folder = (await scratchFolder()).path;
            final earlier = [
              for (var i = 0; i < 10; i++) ...[
                codexPrompt(
                  'p$i',
                  'Review the parser.',
                  DateTime.utc(2026, 11, 14, 12, i * 2),
                ),
                codexReply(
                  'r$i',
                  'Reviewed.',
                  DateTime.utc(2026, 11, 14, 12, i * 2 + 1),
                ),
              ],
            ];
            final later = [
              codexPrompt(
                'later',
                'Read the diagram.',
                DateTime.utc(2026, 11, 16, 12),
              ),
              imageCall(DateTime.utc(2026, 11, 16, 12, 1)),
            ];
            sessions = {
              '$folder/earlier.jsonl': earlier,
              '$folder/later.jsonl': later,
            };
            for (final MapEntry(key: path, value: lines) in sessions.entries) {
              await writeLines(path, lines);
            }
            await world.labelSession(
              agent.id,
              sessionId: 'earlier',
              path: '$folder/earlier.jsonl',
              at: 1794657600000,
            );
            await world.labelSession(
              agent.id,
              sessionId: 'later',
              path: '$folder/later.jsonl',
              source: 'clear',
              at: 1794830400000,
            );
          });

          test(
            'when its map is read, its one page holding both sessions while the call runs, '
            'then each line of both sessions was parsed once (S475).',
            () async {
              parses.clear();
              await runZoned(
                () => world.streams.map(agent.chatId),
                zoneValues: {asked: true},
              );

              expect(
                [
                  for (final MapEntry(key: path, value: lines)
                      in sessions.entries)
                    timesParsed(path, lines),
                ],
                [
                  for (final lines in sessions.values)
                    [for (final _ in lines) 1],
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
