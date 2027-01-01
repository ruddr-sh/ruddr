import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart' show MapRead;
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/turn_fill.dart' show FillView;
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart' show asOwner;
import '../team/support/team_support.dart';
import '../transcripts/support/counted_reads.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart'
    show claudeCompaction, claudePrompt, claudeReply, takenWithImage;
import 'support/link_lines.dart' show claudeOutput, claudeToolUse;
import 'support/model_world.dart';

/// A page of a chat's history is as long as what you see of it (S598): as
/// a device asks for it by pieces, it holds what the thread draws, each
/// message, line alone and run whole, read from where the chat's map says
/// each starts, so every page adds something you see; a run comes as its
/// last four lines and a rest for its places before them, which reads
/// back whole as it opens. An older app's page holds the transcripts'
/// items, as before.
void main() {
  withServerpod('A chat\'s history by pieces', (sessionBuilder, endpoints) {
    /// A world whose pages stop at [minItems] items, read in windows of
    /// [window] bytes, on the clock [now] where given, its chats' recorded
    /// lines with its threads' lines where it [withThreads], as the
    /// server's are.
    Future<ModelWorld> worldOf({
      required int minItems,
      required int window,
      DateTime Function()? now,
      bool withThreads = false,
    }) async {
      late final ModelWorld world;
      return world = await ModelWorld.start(
        sessionBuilder,
        roles: await teamRoles(),
        now: now,
        recordedLinesRead: withThreads
            ? (chatId, read) async => [
                ...await read(),
                ...world.threads.chatLinesOf(chatId),
              ]
            : null,
        pager: (TranscriptAdapter adapter) => TranscriptPager(
          adapter: adapter,
          minItems: minItems,
          window: window,
          firstWindow: window,
        ),
      );
    }

    /// The agent's calls of Bash `b[from]` to `b[to]`, each with its
    /// output, from [start] on, a second apart, the output of `b[to]`
    /// left out where it [runs].
    List<String> calls(
      int from,
      int to, {
      required DateTime start,
      bool runs = false,
    }) => [
      for (var n = from; n <= to; n++) ...[
        claudeToolUse(
          'b$n',
          'Bash',
          {'command': 'echo $n'},
          start.add(Duration(seconds: 2 * (n - from))),
        ),
        if (!runs || n < to)
          claudeOutput(
            'o$n',
            'b$n',
            '$n',
            start.add(Duration(seconds: 2 * (n - from) + 1)),
          ),
      ],
    ];

    /// The pages of chat [chatId]'s history in [world] above [before], read
    /// by pieces one after the other to the chat's start, newest first.
    Future<List<ChatHistory>> scrollUp(
      ModelWorld world,
      int chatId,
      String? before,
    ) async {
      final pages = <ChatHistory>[];
      var next = before;
      while (next != null) {
        final page = await world.models.historyBefore(
          chatId,
          next,
          pieces: true,
        );
        pages.add(page);
        next = page.before;
      }
      return pages;
    }

    group(
      'Given a coordinator whose record holds your messages "Step 1." to "Step 10.", each with its reply "Done 1." to "Done 10.", then your message "Run the long batch.", the agent\'s 1,500 calls of Bash, each with its output, its reply "Long batch done.", then your message "Ship it." and its reply "Shipped.", read in pages of 50 items, and its map read,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late List<String> lines;
        late String path;

        setUpAll(() async {
          world = await worldOf(minItems: 50, window: 64 * 1024);
          lines = [
            for (var n = 1; n <= 10; n++) ...[
              claudePrompt('s$n', 'Step $n.', at(-100 + 6 * n)),
              claudeReply('d$n', 'Done $n.', at(-97 + 6 * n), tokens: 1000),
            ],
            claudePrompt('p1', 'Run the long batch.', at(0)),
            ...calls(1, 1500, start: at(1)),
            claudeReply('r1', 'Long batch done.', at(3001), tokens: 1000),
            claudePrompt('p2', 'Ship it.', at(3010)),
            claudeReply('r2', 'Shipped.', at(3020), tokens: 1000),
          ];
          chat = await world.chatWith('app', lines, last: 'Shipped.');
          path = (await world.chats.transcripts.transcriptsOf(
            chat.chatId,
          )).last.path;
          await world.chats.transcripts.map(chat.chatId);
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream, its turn comes kept whole, and you scroll up by pieces from its top to the chat's start,",
          () {
            late List<List<ChatItem>> pages;
            late CountedReads counted;

            setUpAll(() async {
              counted = CountedReads(only: (read) => read == path);
              pages = await counted.run(() async {
                final model = await world.wholeModelOf(
                  world.watch(view: desktop),
                  chat.chatId,
                );
                return [
                  model.turn.items,
                  for (final page in await scrollUp(
                    world,
                    chat.chatId,
                    model.turn.before,
                  ))
                    page.items,
                ];
              });
            });

            test(
              'then two pages or more are read above the turn, and each adds a message or a run you see.',
              () {
                final seen = piecesOf(pages.first).toSet();
                expect(
                  [
                    pages.length - 1 >= 2,
                    for (final page in pages.skip(1))
                      piecesOf(page).where(seen.add).isNotEmpty,
                  ],
                  everyElement(isTrue),
                );
              },
            );

            test(
              "then the run's places run on from 0 to its last call's, 1,499, each held once, a rest's as many as it stands for.",
              () {
                final places = [
                  for (final page in pages.reversed)
                    for (final item in page)
                      if (item.kind == ChatItemKind.runRest)
                        for (var at = 0; at < item.wholeLength!; at++)
                          item.runAt! + at
                      else if (item.kind == ChatItemKind.toolCall)
                        item.runAt!,
                ];
                expect(places, [for (var at = 0; at < 1500; at++) at]);
              },
            );

            test(
              'then no read reaches the line of its 750th call, in the middle its rest stands for.',
              () {
                // The ten steps' lines and your message's, then each call's
                // and its output's.
                final middle = utf8
                    .encode(
                      lines
                          .take(20 + 1 + 2 * 749)
                          .map((line) => '$line\n')
                          .join(),
                    )
                    .length;
                expect(
                  counted.ranges.where(
                    (read) => read.start <= middle && read.end > middle,
                  ),
                  isEmpty,
                );
              },
            );
          },
        );

        group(
          "when a desktop that tells its view 100 high opens the models' stream, its turn comes kept whole, you scroll up by pieces from its top, "
          "and the run's rest is read back page by page from its cursor,",
          () {
            late ChatItem rest;
            late List<ChatItem> read;

            setUpAll(() async {
              final model = await world.wholeModelOf(
                world.watch(view: desktop),
                chat.chatId,
              );
              rest = [
                ...model.turn.items,
                for (final page in await scrollUp(
                  world,
                  chat.chatId,
                  model.turn.before,
                ))
                  ...page.items,
              ].singleWhere((item) => item.kind == ChatItemKind.runRest);
              read = await readBack(world, chat.chatId, rest);
            });

            test(
              'then its calls come in order, from b1 to the last it stands for, none twice.',
              () {
                expect(
                  [
                    for (final item in read)
                      if (item.kind == ChatItemKind.toolCall &&
                          item.runAt! < rest.runAt! + rest.wholeLength!)
                        item.id,
                  ],
                  [for (var n = 1; n <= rest.wholeLength!; n++) 'b$n-call'],
                );
              },
            );
          },
        );

        group(
          "when an older app asks for the page above the chat's newest page,",
          () {
            late ChatHistory page;

            setUpAll(() async {
              // The endpoint reads the server's chat models.
              RuddrServices.chatModels = world.models;
              addTearDown(() => RuddrServices.chatModels = null);
              final newest = await world.chats.transcripts.page(chat.chatId);
              page = await endpoints.chat.history(
                asOwner(sessionBuilder),
                chat.chatId,
                newest.before!,
              );
            });

            test(
              "then its page holds 50 of the transcripts' items or more, the run's calls among them, and no rest.",
              () {
                expect(
                  (
                    page.items.length >= 50,
                    page.items.any(
                      (item) => item.kind == ChatItemKind.toolCall,
                    ),
                    page.items.any(
                      (item) => item.kind == ChatItemKind.runRest,
                    ),
                  ),
                  (true, true, false),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record starts with the agent\'s 30 calls of Bash, each with its output, before any message of yours, then your message "Ship it." and its reply "Shipped.", read in pages of two items, and its map read,',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await worldOf(minItems: 2, window: 512);
          chat = await world.chatWith('app', [
            ...calls(1, 30, start: at(0)),
            claudePrompt('p1', 'Ship it.', at(100)),
            claudeReply('r1', 'Shipped.', at(110), tokens: 1000),
          ], last: 'Shipped.');
          await world.chats.transcripts.map(chat.chatId);
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream, its turn comes kept whole, and you scroll up by pieces from its top to the chat's start,",
          () {
            late List<List<ChatItem>> pages;

            setUpAll(() async {
              final model = await world.wholeModelOf(
                world.watch(view: desktop),
                chat.chatId,
              );
              pages = [
                model.turn.items,
                for (final page in await scrollUp(
                  world,
                  chat.chatId,
                  model.turn.before,
                ))
                  page.items,
              ];
            });

            test(
              'then the chat begins with the run, a rest for its first 26 places from 0, then its last four calls, b27 to b30.',
              () {
                expect(
                  [
                    for (final page in pages.reversed)
                      for (final item in page)
                        if (item.kind == ChatItemKind.runRest)
                          'rest ${item.runAt} ${item.wholeLength}'
                        else if (item.kind == ChatItemKind.toolCall)
                          item.id,
                  ],
                  [
                    'rest 0 26',
                    'b27-call',
                    'b28-call',
                    'b29-call',
                    'b30-call',
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds your message "Run the batch." and the agent\'s 40 calls of Bash, each with its output but the 40th, which still runs, read in pages of two items, and its map read,',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await worldOf(minItems: 2, window: 512);
          chat = await world.chatWith('app', [
            claudePrompt('p1', 'Run the batch.', at(0)),
            ...calls(1, 40, start: at(1), runs: true),
          ], last: 'Run the batch.');
          await world.chats.transcripts.map(chat.chatId);
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream, its turn comes kept whole, and you scroll up by pieces from its top to the chat's start,",
          () {
            late List<ChatItem> held;

            setUpAll(() async {
              final model = await world.wholeModelOf(
                world.watch(view: desktop),
                chat.chatId,
              );
              held = [
                for (final page in [
                  for (final page in await scrollUp(
                    world,
                    chat.chatId,
                    model.turn.before,
                  ))
                    page.items,
                ].reversed)
                  ...page,
                ...model.turn.items,
              ];
            });

            test(
              "then the run's places run on from 0 to its 40th call's, 39, each held once, a rest's as many as it stands for.",
              () {
                final places = [
                  for (final item in held)
                    if (item.kind == ChatItemKind.runRest)
                      for (var at = 0; at < item.wholeLength!; at++)
                        item.runAt! + at
                    else if (item.kind == ChatItemKind.toolCall)
                      item.runAt!,
                ];
                expect(places, [for (var at = 0; at < 40; at++) at]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds your message "Run the batch." and the agent\'s calls b1 to b20, each with its output, then its second transcript, where the agent goes on with calls b21 to b40 and its reply "Done.", then your message "Ship it." and its reply "Shipped.", read in pages of two items, and its map read,',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await worldOf(minItems: 2, window: 512);
          chat = await world.chatWith('app', [
            claudePrompt('p1', 'Run the batch.', at(0)),
            ...calls(1, 20, start: at(1)),
          ], last: 'Run the batch.');
          await world.world.recordFor(chat, [
            ...calls(21, 40, start: at(41)),
            claudeReply('r1', 'Done.', at(90), tokens: 1000),
            claudePrompt('p2', 'Ship it.', at(100)),
            claudeReply('r2', 'Shipped.', at(110), tokens: 1000),
          ], session: 'app-second');
          await until(
            () =>
                world.chats.list.rowOf(chat.chatId)?.latestMessage ==
                'Shipped.',
            what: 'its row to read "Shipped." from its second transcript',
          );
          await world.chats.transcripts.map(chat.chatId);
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream, its turn comes kept whole, and you scroll up by pieces from its top to the chat's start,",
          () {
            late List<ChatItem> held;

            setUpAll(() async {
              final model = await world.wholeModelOf(
                world.watch(view: desktop),
                chat.chatId,
              );
              held = [
                for (final page in [
                  for (final page in await scrollUp(
                    world,
                    chat.chatId,
                    model.turn.before,
                  ))
                    page.items,
                ].reversed)
                  ...page,
                ...model.turn.items,
              ];
            });

            test(
              'then the run comes as one across the switch, a rest for its first 36 places from 0, then its last four calls, b37 to b40.',
              () {
                expect(
                  [
                    for (final item in held)
                      if (item.kind == ChatItemKind.runRest)
                        'rest ${item.runAt} ${item.wholeLength}'
                      else if (item.kind == ChatItemKind.toolCall)
                        item.id,
                  ],
                  [
                    'rest 0 36',
                    'b37-call',
                    'b38-call',
                    'b39-call',
                    'b40-call',
                  ],
                );
              },
            );
          },
        );

        group(
          "when a desktop that tells its view 100 high opens the models' stream, its turn comes kept whole, you scroll up by pieces from its top, "
          "and the run's rest is read back page by page from its cursor,",
          () {
            late ChatItem rest;
            late List<ChatItem> read;

            setUpAll(() async {
              final model = await world.wholeModelOf(
                world.watch(view: desktop),
                chat.chatId,
              );
              rest = [
                ...model.turn.items,
                for (final page in await scrollUp(
                  world,
                  chat.chatId,
                  model.turn.before,
                ))
                  ...page.items,
              ].singleWhere((item) => item.kind == ChatItemKind.runRest);
              read = await readBack(world, chat.chatId, rest);
            });

            test(
              'then its calls come in order across the switch, b1 to b36, none twice.',
              () {
                expect(
                  [
                    for (final item in read)
                      if (item.kind == ChatItemKind.toolCall &&
                          item.runAt! < rest.runAt! + rest.wholeLength!)
                        item.id,
                  ],
                  [for (var n = 1; n <= 36; n++) 'b$n-call'],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds your message "Run the batch.", the agent\'s calls b1 to b20, each with its output, its record compacted, then calls b21 to b40 and its reply "Done.", then your message "Ship it." and its reply "Shipped.", read in pages of two items, and its map read,',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await worldOf(minItems: 2, window: 512);
          chat = await world.chatWith('app', [
            claudePrompt('p1', 'Run the batch.', at(0)),
            ...calls(1, 20, start: at(1)),
            claudeCompaction(
              'k1',
              at(41),
              trigger: 'auto',
              before: 150000,
              after: 20000,
            ),
            ...calls(21, 40, start: at(42)),
            claudeReply('r1', 'Done.', at(90), tokens: 1000),
            claudePrompt('p2', 'Ship it.', at(100)),
            claudeReply('r2', 'Shipped.', at(110), tokens: 1000),
          ], last: 'Shipped.');
          await world.chats.transcripts.map(chat.chatId);
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream, its turn comes kept whole, and you scroll up by pieces from its top to the chat's start,",
          () {
            late List<String> held;

            setUpAll(() async {
              final model = await world.wholeModelOf(
                world.watch(view: desktop),
                chat.chatId,
              );
              final pages = await scrollUp(
                world,
                chat.chatId,
                model.turn.before,
              );
              held = [
                for (final item in [
                  for (final page in pages.reversed) ...page.items,
                  ...model.turn.items,
                ])
                  if (item.kind == ChatItemKind.runRest)
                    'rest ${item.runAt} ${item.wholeLength}'
                  else if (item.kind == ChatItemKind.toolCall)
                    item.id
                  else if (item.kind == ChatItemKind.compaction)
                    'compacted',
              ];
            });

            test(
              'then the compaction stands where it came, between the run before it and the run after it, each a rest for its first 16 places, then its last four calls.',
              () {
                expect(held, [
                  'rest 0 16',
                  'b17-call',
                  'b18-call',
                  'b19-call',
                  'b20-call',
                  'compacted',
                  'rest 0 16',
                  'b37-call',
                  'b38-call',
                  'b39-call',
                  'b40-call',
                ]);
              },
            );
          },
        );
      },
    );
    test(
      'Given a coordinator whose record holds your message "Run the batch.", the agent\'s calls b1 to b40, its record compacted after every fifth but the last, its reply "Done.", then your message "Ship it." and its reply "Shipped.", its map read, '
      'when a device that told no view scrolls up by pieces from "Ship it." to the chat\'s start, '
      'then the first page holds the run whole, with its seven compactions, and the next your message before it (S1032).',
      () async {
        final world = await worldOf(minItems: 2, window: 512);
        final chat = await world.chatWith('app', [
          claudePrompt('p1', 'Run the batch.', at(0)),
          for (var part = 0; part < 8; part++) ...[
            ...calls(5 * part + 1, 5 * part + 5, start: at(1 + 11 * part)),
            if (part < 7)
              claudeCompaction(
                'k$part',
                at(11 + 11 * part),
                trigger: 'auto',
                before: 150000,
                after: 20000,
              ),
          ],
          claudeReply('r1', 'Done.', at(90), tokens: 1000),
          claudePrompt('p2', 'Ship it.', at(100)),
          claudeReply('r2', 'Shipped.', at(110), tokens: 1000),
        ], last: 'Shipped.');
        await world.chats.transcripts.map(chat.chatId);
        final turn = await world.chats.transcripts.turn(chat.chatId);

        final pages = await scrollUp(world, chat.chatId, turn.turn.before);

        expect(
          [
            for (final page in pages)
              page.items
                  .where((item) => item.kind == ChatItemKind.compaction)
                  .length,
          ],
          [7, 0],
        );
      },
    );

    group(
      'Given a coordinator whose record holds your message "Run the batch." and the agent\'s twelve calls of Bash, each with its output, its decision parser/p1 opened before them, '
      'and your note "Pratt, please" on it recorded after the eighth call\'s output, before the ninth call, then its reply "Done.", your messages "Ship it." and "Confirm delivery." each with its reply, read in pages of two items, and its map read,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late String before;

        setUpAll(() async {
          var clock = at(0);
          world = await worldOf(minItems: 2, window: 512, now: () => clock);
          chat = await world.chatWith('app', [
            claudePrompt('p1', 'Run the batch.', at(0)),
            for (var n = 1; n <= 12; n++) ...[
              claudeToolUse('b$n', 'Bash', {'command': 'echo $n'}, at(3 * n)),
              claudeOutput('o$n', 'b$n', '$n', at(3 * n + 1)),
            ],
            claudeReply('r1', 'Done.', at(40), tokens: 1000),
            claudePrompt('p2', 'Ship it.', at(45)),
            claudeReply('r2', 'Shipped.', at(48), tokens: 1000),
            claudePrompt('p3', 'Confirm delivery.', at(51)),
            claudeReply('r3', 'Delivered.', at(55), tokens: 1000),
          ], last: 'Delivered.');
          clock = at(2);
          await world.world.decisions.open(
            chat.token,
            topic: 'parser',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Which parser?\n## A. Pratt {rec}\n## B. Recursive descent',
          );
          final id = (await world.world.rowsOf(
            chat,
          )).singleWhere((row) => row.topic == 'parser').id!;
          clock = at(26);
          await world.world.decisions.note(
            id,
            version: 1,
            pin: 'q',
            text: 'Pratt, please',
          );
          await world.chats.transcripts.map(chat.chatId);
          before = (await world.chats.transcripts.page(chat.chatId)).before!;
        });

        test(
          "when the page above the chat's newest page is read by pieces, "
          "then the note stands between the run's rest and its last four calls, b9 to b12.",
          () async {
            final page = await world.models.historyBefore(
              chat.chatId,
              before,
              pieces: true,
            );

            expect(
              [
                for (final item in page.items)
                  if (item.kind == ChatItemKind.runRest)
                    item.id
                  else if (item.kind == ChatItemKind.decisionLine)
                    'note'
                  else if (item.kind == ChatItemKind.toolCall)
                    item.id,
              ],
              [
                'rest:b1-call',
                'note',
                'b9-call',
                'b10-call',
                'b11-call',
                'b12-call',
              ],
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds your messages "Go 10." to "Go 17.", each with its reply, its decision parser/p1 opened after them, then your message "Run the batch." and the agent\'s twelve calls of Bash, each with its output, '
      'and your note "Pratt, please" on it recorded after the eighth call\'s output, before the ninth call, then its reply "Done.", read in pages of two items, its map read, and its newest turn read and kept whole for a device whose view is 100 high,',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          var clock = at(0);
          world = await worldOf(minItems: 2, window: 512, now: () => clock);
          world.chats.transcripts.fillView = () =>
              FillView.of(desktop.copyWith(height: 100));
          chat = await world.chatWith('app', [
            for (var n = 10; n < 18; n++) ...[
              claudePrompt('p$n', 'Go $n.', earlier(300 - 10 * n)),
              claudeReply(
                'r$n',
                'Went $n.',
                earlier(298 - 10 * n),
                tokens: 1000,
              ),
            ],
            claudePrompt('p1', 'Run the batch.', at(0)),
            for (var n = 1; n <= 12; n++) ...[
              claudeToolUse('b$n', 'Bash', {'command': 'echo $n'}, at(3 * n)),
              claudeOutput('o$n', 'b$n', '$n', at(3 * n + 1)),
            ],
            claudeReply('r1', 'Done.', at(60), tokens: 1000),
          ], last: 'Done.');
          clock = earlier(100);
          await world.world.decisions.open(
            chat.token,
            topic: 'parser',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Which parser?\n## A. Pratt {rec}\n## B. Recursive descent',
          );
          final id = (await world.world.rowsOf(
            chat,
          )).singleWhere((row) => row.topic == 'parser').id!;
          clock = at(26);
          await world.world.decisions.note(
            id,
            version: 1,
            pin: 'q',
            text: 'Pratt, please',
          );
          final transcripts = world.chats.transcripts;
          await transcripts.map(chat.chatId);
          await transcripts.turn(chat.chatId);
          await transcripts.keptWhole(chat.chatId);
        });

        test(
          'when your messages "Go 2." and "Go 3." come, each with its reply, its map and its newest turn read again after each, '
          'then its newest turn holds the run from the rest of its first eight calls, then the note, then its last four calls, b9 to b12.',
          () async {
            final transcripts = world.chats.transcripts;
            final record = (await transcripts.transcriptsOf(
              chat.chatId,
            )).single.path;
            for (final n in [2, 3]) {
              await appendLines(record, [
                claudePrompt('p$n', 'Go $n.', at(60 + 10 * n)),
                claudeReply('r$n', 'Went $n.', at(62 + 10 * n), tokens: 1000),
              ]);
              await until(
                () =>
                    world.chats.list.rowOf(chat.chatId)?.latestMessage ==
                    'Went $n.',
                what: 'the reply "Went $n." to reach the chat\'s row',
              );
              await transcripts.map(chat.chatId);
              await transcripts.turn(chat.chatId);
              await transcripts.keptWhole(chat.chatId);
            }
            final turn = (await transcripts.turn(chat.chatId)).turn;

            expect(
              [
                for (final item in turn.items)
                  if (item.kind == ChatItemKind.runRest)
                    '${item.id} ${item.wholeLength}'
                  else if (item.kind == ChatItemKind.decisionLine)
                    'note'
                  else if (item.kind == ChatItemKind.toolCall)
                    item.id,
              ],
              [
                'rest:b1-call 8',
                'note',
                'b9-call',
                'b10-call',
                'b11-call',
                'b12-call',
              ],
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds your message "Start." and its reply "Ready.", then your message "Look" with an image and t7\'s mail, which Claude wrote on one line with it, and its reply "Seen.", '
      'then your message "Ship it." and its reply "Shipped.", read in pages of two items, its map read, and a device whose view is 20 high,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late String before;

        setUpAll(() async {
          // Windows shorter than a line: its newest page may begin at any.
          world = await worldOf(minItems: 2, window: 64);
          chat = await world.chatWith('app', [
            claudePrompt('p1', 'Start.', at(1)),
            claudeReply('r1', 'Ready.', at(2), tokens: 1000),
            takenWithImage(
              'taken',
              '[Image #1]Look<hc from="t7 review">Two bugs in x.rs</hc>',
              at(3),
            ),
            claudeReply('r2', 'Seen.', at(4), tokens: 1000),
            claudePrompt('p3', 'Ship it.', at(9)),
            claudeReply('r3', 'Shipped.', at(10), tokens: 1000),
          ], last: 'Shipped.');
          await world.chats.transcripts.map(chat.chatId);
          before = (await world.chats.transcripts.page(chat.chatId)).before!;
          world.chats.transcripts.fillView = () =>
              FillView.of(desktop.copyWith(height: 20));
        });

        test(
          "when the page above the chat's newest page is read by pieces, then the page above that, "
          'then the first starts at the mail, and your "Look" comes once, in the page above it.',
          () async {
            final first = await world.models.historyBefore(
              chat.chatId,
              before,
              pieces: true,
            );
            final above = await world.models.historyBefore(
              chat.chatId,
              first.before!,
              pieces: true,
            );

            expect(
              [
                first.items.first.id,
                [
                  for (final item in [...above.items, ...first.items])
                    if (item.id == 'taken') 'Look',
                ],
                above.items.any((item) => item.id == 'taken'),
              ],
              [
                'taken:joined',
                ['Look'],
                isTrue,
              ],
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds your messages "Where are the notes?", "Check the examples." and "Ship it.", each with its reply, its chat\'s recorded lines with its threads\' lines, read in pages of two items, and its map read,',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await worldOf(minItems: 2, window: 512, withThreads: true);
          chat = await world.chatWith('app', [
            claudePrompt('p1', 'Where are the notes?', at(0)),
            claudeReply('r1', 'In the docs folder.', at(1), tokens: 1000),
            claudePrompt('p2', 'Check the examples.', at(10)),
            claudeReply('r2', 'Checked.', at(11), tokens: 1000),
            claudePrompt('p3', 'Ship it.', at(20)),
            claudeReply('r3', 'Shipped.', at(21), tokens: 1000),
          ], last: 'Shipped.');
          await world.chats.transcripts.map(chat.chatId);
        });

        test(
          'when you start a thread "Which file?" from its first reply, and its map is read, '
          'then the thread\'s line stands at that reply\'s time, and the map is kept as it was cut, not cut anew.',
          () async {
            final thread = await world.threads.begin(
              chat.chatId,
              'Which file?',
              fromItem: 'r1',
            );
            final map = await world.chats.transcripts.mapRead(chat.chatId);

            expect(
              (thread.fromAt, map.read == MapRead.cutAnew),
              (
                at(1),
                false,
              ),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// What [items] shows you, piece by piece as the thread draws them: each
/// of your messages and the agent's words by its id, and a run once, by
/// its run, its calls and its rest folded in it.
List<String> piecesOf(List<ChatItem> items) => [
  for (final item in items)
    if (item.kind == ChatItemKind.userText ||
        item.kind == ChatItemKind.assistantText)
      item.id
    else if (item.kind == ChatItemKind.toolCall ||
        item.kind == ChatItemKind.runRest)
      'run ${item.runId}',
];

/// A desktop's view 100 high, whose bubble of one line is 20 high and a
/// run 10, its lines 40 characters long.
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

/// 09:00 on 22 December, [seconds] seconds on.
DateTime at(int seconds) => DateTime.utc(2026, 12, 22, 9, 0, seconds);

/// [seconds] seconds before 09:00 on 22 December.
DateTime earlier(int seconds) => at(0).subtract(Duration(seconds: seconds));
