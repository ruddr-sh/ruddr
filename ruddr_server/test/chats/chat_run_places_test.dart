import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart'
    show fiveHoursWindow, weekWindow;
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/counted_reads.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show
        claudePrompt,
        claudeReply,
        codexCommandCall,
        codexCommandOutput,
        codexPrompt;
import 'support/fake_clock.dart';
import 'support/limit_world.dart';
import 'support/link_lines.dart' show claudeOutput, claudeToolUse, codexCommand;
import 'support/model_world.dart';
import 'support/resume_world.dart' show claudeApiError;

/// Every line of a run says its run and its place in it (S238; A174): its
/// run by the id of the run's first line, its place from 0, the same on
/// every page, in the turn, the fill and the live tail; a page that begins
/// mid-run names the run open in its lead; a rest names its run, the place
/// of its first line and how many it stands for, so its range reads whole
/// by its run's places. Each line's own mark tells the transcript's from
/// Ruddr's (S242), so a page that moves to another chat moves none of a
/// run's places, and a line the tail takes out moves those after it live
/// as on a page.
void main() {
  withServerpod('A run\'s places', (sessionBuilder, _) {
    /// Your message [text] and the agent's [calls] calls `b1` on, each
    /// with its output, from 09:00 on, a second apart.
    List<String> batch(String text, int calls) => [
      claudePrompt('p1', text, at(0)),
      for (var n = 1; n <= calls; n++) ...[
        claudeToolUse('b$n', 'Bash', {'command': 'echo $n'}, at(2 * n - 1)),
        claudeOutput('o$n', 'b$n', '$n', at(2 * n)),
      ],
    ];

    /// A world whose pages stop at two items, read in windows of 512
    /// bytes, as a long chat's are read in pages; its decisions' clock
    /// [now] when given.
    Future<ModelWorld> pagedWorld({DateTime Function()? now}) async =>
        ModelWorld.start(
          sessionBuilder,
          roles: await teamRoles(),
          now: now,
          pager: (TranscriptAdapter adapter) => TranscriptPager(
            adapter: adapter,
            minItems: 2,
            window: 512,
            firstWindow: 512,
          ),
        );

    /// Each item of [items] by its id, with its run and its place.
    Map<String, (String?, int?)> placesOf(Iterable<ChatItem> items) => {
      for (final item in items) item.id: (item.runId, item.runAt),
    };

    group(
      'Given a coordinator whose record holds your message "Run the tests.", three calls, their outputs and its reply "Done.",',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await ModelWorld.start(
            sessionBuilder,
            roles: await teamRoles(),
          );
          chat = await world.chatWith('app', [
            ...batch('Run the tests.', 3),
            claudeReply('r1', 'Done.', at(10), tokens: 1000),
          ], last: 'Done.');
        });

        group('when its newest page is read,', () {
          late ChatPage page;

          setUpAll(() async {
            page = await world.chats.transcripts.page(chat.chatId);
          });

          test(
            'then its three calls are one run, named by the first, at places 0 to 2.',
            () {
              expect(
                placesOf(
                  page.items.where(
                    (item) => item.kind == ChatItemKind.toolCall,
                  ),
                ),
                {
                  'b1-call': ('b1-call', 0),
                  'b2-call': ('b1-call', 1),
                  'b3-call': ('b1-call', 2),
                },
              );
            },
          );

          test(
            'then your message is in no run, and its reply, a bubble, takes the place after the calls, b1\'s run at 3.',
            () {
              expect(
                placesOf(
                  page.items.where(
                    (item) =>
                        item.kind == ChatItemKind.userText ||
                        item.kind == ChatItemKind.assistantText,
                  ),
                ),
                {'p1': (null, null), 'r1': ('b1-call', 3)},
              );
            },
          );
        });
      },
    );

    group(
      'Given a coordinator whose record holds your message "Run the batch.", eight calls, their outputs and its reply "Done.", read in pages of two items,',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await pagedWorld();
          chat = await world.chatWith('app', [
            ...batch('Run the batch.', 8),
            claudeReply('r1', 'Done.', at(20), tokens: 1000),
          ], last: 'Done.');
        });

        group(
          "when a device opens the models' stream, and you scroll up page by page to your message,",
          () {
            late List<({ChatPageLead? lead, List<ChatItem> items})> pages;

            setUpAll(() async {
              final model = await world.watch().modelOf(chat.chatId);
              pages = [(lead: model.turn.lead, items: model.turn.items)];
              var before = model.turn.before;
              while (before != null &&
                  !pages.last.items.any((item) => item.id == 'p1')) {
                final history = await world.models.historyBefore(
                  chat.chatId,
                  before,
                );
                pages.add((lead: history.lead, items: history.items));
                before = history.before;
              }
            });

            test(
              'then its calls read over the pages are placed as the run read whole: b1 to b8 at 0 to 7.',
              () {
                expect(
                  placesOf([
                    for (final page in pages)
                      ...page.items.where(
                        (item) => item.kind == ChatItemKind.toolCall,
                      ),
                  ]),
                  {
                    'b1-call': ('b1-call', 0),
                    'b2-call': ('b1-call', 1),
                    'b3-call': ('b1-call', 2),
                    'b4-call': ('b1-call', 3),
                    'b5-call': ('b1-call', 4),
                    'b6-call': ('b1-call', 5),
                    'b7-call': ('b1-call', 6),
                    'b8-call': ('b1-call', 7),
                  },
                );
              },
            );

            test(
              'then each page but your message\'s names the run b1 open in its lead, at the place its next call takes, as many as the calls on the pages before it.',
              () {
                final midRun = [
                  for (final (index, page) in pages.indexed)
                    if (!page.items.any((item) => item.id == 'p1')) index,
                ];

                expect(
                  [
                    for (final index in midRun)
                      (pages[index].lead?.runId, pages[index].lead?.runAt),
                  ],
                  [
                    for (final index in midRun)
                      (
                        'b1-call',
                        [
                          for (final older in pages.skip(index + 1))
                            ...older.items.where(
                              (item) => item.kind == ChatItemKind.toolCall,
                            ),
                        ].length,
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
      'Given a coordinator whose record holds your message "Run the batch.", 120 calls, their outputs and the reply "Done.", and then your message "Ship it." and its reply "Shipped.", read in pages of two items,',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await pagedWorld();
          chat = await world.chatWith('app', [
            ...batch('Run the batch.', 120),
            claudeReply('r1', 'Done.', at(300), tokens: 1000),
            claudePrompt('p2', 'Ship it.', at(310)),
            claudeReply('r2', 'Shipped.', at(320), tokens: 1000),
          ], last: 'Shipped.');
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream, and its turn comes kept whole,",
          () {
            late List<ChatItem> turn;

            setUpAll(() async {
              turn = (await world.wholeModelOf(
                world.watch(view: desktop),
                chat.chatId,
              )).turn.items;
            });

            test(
              "then the run's rest names its run, b1's, the place of its first line, 0, and its count, 116.",
              () {
                expect(
                  [
                    for (final item in turn)
                      if (item.kind == ChatItemKind.runRest)
                        (item.runId, item.runAt, item.wholeLength),
                  ],
                  [('b1-call', 0, 116)],
                );
              },
            );

            test(
              'then the last four calls follow it at places 116 to 119.',
              () {
                expect(
                  placesOf(
                    turn.where((item) => item.kind == ChatItemKind.toolCall),
                  ),
                  {
                    'b117-call': ('b1-call', 116),
                    'b118-call': ('b1-call', 117),
                    'b119-call': ('b1-call', 118),
                    'b120-call': ('b1-call', 119),
                  },
                );
              },
            );
          },
        );

        group(
          "when a desktop that tells its view 100 high opens the models' stream, and its turn comes kept whole, "
          "and the run's rest is read whole, page by page back from its cursor to the place it begins at,",
          () {
            late ChatItem rest;
            late List<ChatItem> read;

            setUpAll(() async {
              final model = await world.wholeModelOf(
                world.watch(view: desktop),
                chat.chatId,
              );
              rest = model.turn.items.singleWhere(
                (item) => item.kind == ChatItemKind.runRest,
              );
              read = await readBack(world, chat.chatId, rest);
            });

            test(
              'then the lines read in its run, at its 116 places from 0, are its first 116 calls, in order.',
              () {
                expect(
                  [
                    for (final item in read)
                      if (item.runId == rest.runId &&
                          item.runAt! >= rest.runAt! &&
                          item.runAt! < rest.runAt! + rest.wholeLength!)
                        item.id,
                  ],
                  [for (var n = 1; n <= 116; n++) 'b$n-call'],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds your message "Run the batch.", 120 calls and their outputs, its decision parser/p1 opened at 09:00:41, after b21, and your note "Pratt, please" on it at 09:02:41, after b81, then the reply "Done.", your message "Ship it." and its reply "Shipped.", read in pages of two items,',
      () {
        late DateTime clock;
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          clock = at(0);
          world = await ModelWorld.start(
            sessionBuilder,
            roles: await teamRoles(),
            now: () => clock,
            pager: (TranscriptAdapter adapter) => TranscriptPager(
              adapter: adapter,
              minItems: 2,
              window: 512,
              firstWindow: 512,
            ),
          );
          chat = await world.chatWith('app', [
            ...batch('Run the batch.', 120),
            claudeReply('r1', 'Done.', at(300), tokens: 1000),
            claudePrompt('p2', 'Ship it.', at(310)),
            claudeReply('r2', 'Shipped.', at(320), tokens: 1000),
          ], last: 'Shipped.');
          clock = at(41);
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
          clock = at(161);
          await world.world.decisions.note(
            id,
            version: 1,
            pin: 'q',
            text: 'Pratt, please',
          );
        });

        group(
          "when a desktop that tells its view 100 high opens the models' stream, and its turn comes kept whole,",
          () {
            late List<ChatItem> turn;

            setUpAll(() async {
              turn = (await world.wholeModelOf(
                world.watch(view: desktop),
                chat.chatId,
              )).turn.items;
            });

            test(
              'then the lines of the run after the card, before its open ones, are two rests around your note\'s line, b22 to b81 at 21 and b82 to b116 at 81, the note\'s line in none.',
              () {
                expect(
                  [
                    for (final item in turn)
                      if (item.kind == ChatItemKind.runRest ||
                          item.kind == ChatItemKind.decisionLine)
                        (item.kind, item.runId, item.runAt, item.wholeLength),
                  ],
                  [
                    (ChatItemKind.runRest, 'b1-call', 21, 60),
                    (ChatItemKind.decisionLine, null, null, null),
                    (ChatItemKind.runRest, 'b1-call', 81, 35),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds your message "Run the batch.", 40 calls and their outputs, read in pages of two items,',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await pagedWorld();
          chat = await world.chatWith(
            'app',
            batch('Run the batch.', 40),
            last: 'Run the batch.',
          );
        });

        group(
          "when a device opens the models' stream, and you scroll up page by page to your message, each page's reads counted,",
          () {
            late int size;
            late List<({String path, int start, int end})> reads;

            setUpAll(() async {
              final path = (await world.chats.transcripts.transcriptsOf(
                chat.chatId,
              )).last.path;
              size = await File(path).length();
              final model = await world.watch().modelOf(chat.chatId);
              final counted = CountedReads(only: (read) => read == path);
              var before = model.turn.before;
              while (before != null) {
                final cursor = before;
                final history = await counted.run(
                  () => world.models.historyBefore(chat.chatId, cursor),
                );
                if (history.items.any((item) => item.id == 'p1')) break;
                before = history.before;
              }
              reads = counted.ranges;
            });

            test(
              'then the run is read back once, never for each page above it: past the look-ahead after each page, no byte is read more than four times, its page\'s, the next page\'s lead\'s, and a line split between them.',
              () {
                final times = List.filled(size, 0);
                for (final read in reads.where((read) => read.end < size)) {
                  for (var at = read.start; at < read.end; at++) {
                    times[at]++;
                  }
                }

                expect(
                  times.reduce((a, b) => a > b ? a : b),
                  lessThanOrEqualTo(4),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds your message "Run the batch.", 120 calls and their outputs, and then your message "Ship it." and its reply "Shipped.", read in pages of two items,',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await pagedWorld();
          chat = await world.chatWith('app', [
            ...batch('Run the batch.', 120),
            claudePrompt('p2', 'Ship it.', at(300)),
            claudeReply('r2', 'Shipped.', at(310), tokens: 1000),
          ], last: 'Shipped.');
        });

        group(
          "when a desktop that tells its view 30 high opens the models' stream, and its turn comes kept whole,",
          () {
            late ChatTurn turn;

            setUpAll(() async {
              turn = (await world.wholeModelOf(
                world.watch(view: desktop.copyWith(height: 30)),
                chat.chatId,
              )).turn;
            });

            test(
              "then the turn's lead names the run b1 open, at the place of the run's first call it holds at its top.",
              () {
                final first = turn.items.firstWhere(
                  (item) => item.kind == ChatItemKind.toolCall,
                );

                expect(
                  (turn.lead?.runId, turn.lead?.runAt),
                  (
                    'b1-call',
                    first.runAt,
                  ),
                );
              },
            );

            test('then the run\'s last call, b120, is at place 119.', () {
              expect(
                placesOf(turn.items)['b120-call'],
                ('b1-call', 119),
              );
            });
          },
        );
      },
    );

    group(
      'Given a device\'s stream holding the model of a coordinator whose record holds your message "Run the batch.", three calls and their outputs, its agent working,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late String path;
        late ModelStream stream;

        setUpAll(() async {
          world = await ModelWorld.start(
            sessionBuilder,
            roles: await teamRoles(),
          );
          chat = await world.chatWith(
            'app',
            batch('Run the batch.', 3),
            last: 'Run the batch.',
          );
          path = (await world.chats.transcripts.transcriptsOf(
            chat.chatId,
          )).last.path;
          world.chats.terminals.status(chat.agent.id, 'working');
          stream = world.watch();
          await stream.modelOf(chat.chatId);
        });

        group('when the agent writes its fourth call,', () {
          late ChatItem told;

          setUpAll(() async {
            await appendLines(path, [
              claudeToolUse('b4', 'Bash', {'command': 'echo 4'}, at(7)),
            ]);
            await stream.until(
              (_) => stream
                  .after(chat.chatId)
                  .any(
                    (event) =>
                        event.items?.any((item) => item.id == 'b4-call') ??
                        false,
                  ),
              what: 'the fourth call',
            );
            told = [
              for (final event in stream.after(chat.chatId)) ...?event.items,
            ].singleWhere((item) => item.id == 'b4-call');
          });

          test(
            'then the stream brings it in the run of b1, at its next place, 3.',
            () {
              expect((told.runId, told.runAt), ('b1-call', 3));
            },
          );
        });
      },
    );

    group(
      'Given a device\'s stream holding the model of a coordinator whose record holds your message "Check the parser." at 09:00:00 and its call b1 at 09:00:01, its agent working,',
      () {
        late DateTime clock;
        late ModelWorld world;
        late Teammate chat;
        late String path;
        late ModelStream stream;

        setUp(() async {
          clock = at(3);
          world = await ModelWorld.start(
            sessionBuilder,
            roles: await teamRoles(),
            now: () => clock,
          );
          chat = await world.chatWith('app', [
            claudePrompt('p1', 'Check the parser.', at(0)),
            claudeToolUse('b1', 'Bash', {'command': 'make test'}, at(1)),
          ], last: 'Check the parser.');
          path = (await world.chats.transcripts.transcriptsOf(
            chat.chatId,
          )).last.path;
          world.chats.terminals.status(chat.agent.id, 'working');
          stream = world.watch();
          await stream.modelOf(chat.chatId);
        });

        /// Opens the agent's decision parser/p1 now, and waits for its card
        /// on the stream; returns its id.
        Future<int> openParser() async {
          await world.world.decisions.open(
            chat.token,
            topic: 'parser',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Which parser?\n## A. Pratt {rec}\n## B. Recursive descent',
          );
          await stream.until(
            (_) => told(stream, chat.chatId).any(
              (item) => item.kind == ChatItemKind.decisionCard,
            ),
            what: 'the decision\'s card',
          );
          return (await world.world.rowsOf(
            chat,
          )).singleWhere((row) => row.topic == 'parser').id!;
        }

        /// Writes the agent's call b2 at [seconds], and waits for the stream
        /// to bring it.
        Future<void> callB2(int seconds) async {
          await appendLines(path, [
            claudeToolUse('b2', 'Bash', {
              'command': 'ruddr decision open',
            }, at(seconds)),
          ]);
          await stream.until(
            (_) =>
                told(stream, chat.chatId).any((item) => item.id == 'b2-call'),
            what: 'the call b2',
          );
        }

        group(
          'when its agent opens decision parser/p1 at 09:00:03, its card comes, and its tail then reads the call b2 at 09:00:02 that opened it,',
          () {
            late String card;
            late Map<String, (String?, int?)> live;
            late Map<String, (String?, int?)> paged;

            setUp(() async {
              card = 'decision:${await openParser()}';
              await callB2(2);
              live = placesOf(await heldLive(stream, chat.chatId));
              paged = placesOf(await freshPage(world, chat.chatId));
            });

            test(
              'then b1 and b2 hold b1\'s run at 0 and 1, and the decision\'s card none, live as on a fresh read of its page.',
              () {
                expect(
                  [
                    for (final places in [live, paged])
                      (places['b1-call'], places['b2-call'], places[card]),
                  ],
                  [
                    (('b1-call', 0), ('b1-call', 1), (null, null)),
                    (('b1-call', 0), ('b1-call', 1), (null, null)),
                  ],
                );
              },
            );
          },
        );

        group(
          'when its agent opens decision parser/p1 at 09:00:03, you note "Pratt, please" on it at 09:00:05, and its tail then reads the call b2 at 09:00:04,',
          () {
            late String note;
            late Map<String, (String?, int?)> live;
            late Map<String, (String?, int?)> paged;

            setUp(() async {
              final id = await openParser();
              clock = at(5);
              await world.world.decisions.note(
                id,
                version: 1,
                pin: 'q',
                text: 'Pratt, please',
              );
              await stream.until(
                (_) => told(stream, chat.chatId).any(
                  (item) => item.kind == ChatItemKind.decisionLine,
                ),
                what: 'your note\'s line',
              );
              note = told(
                stream,
                chat.chatId,
              ).lastWhere((item) => item.kind == ChatItemKind.decisionLine).id;
              await callB2(4);
              live = placesOf(await heldLive(stream, chat.chatId));
              paged = placesOf(await freshPage(world, chat.chatId));
            });

            test(
              'then b1 and b2 hold b1\'s run at 0 and 1, and your note\'s line none, live as on a fresh read of its page.',
              () {
                expect(
                  [
                    for (final places in [live, paged])
                      (places['b1-call'], places['b2-call'], places[note]),
                  ],
                  [
                    (('b1-call', 0), ('b1-call', 1), (null, null)),
                    (('b1-call', 0), ('b1-call', 1), (null, null)),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a device\'s stream holding the model of a coordinator whose record holds your message "Draw the picker." at 09:00:00 and its calls b1 at 09:00:01 and b2 at 09:00:04, with its page design opened at 09:00:02,',
      () {
        late DateTime clock;
        late ModelWorld world;
        late String repository;
        late Teammate first;
        late ModelStream stream;

        setUp(() async {
          clock = at(2);
          world = await ModelWorld.start(sessionBuilder, now: () => clock);
          repository = await gitRepository(name: 'app');
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          first = await world.chatWith(
            'app',
            [
              claudePrompt('p1', 'Draw the picker.', at(0)),
              claudeToolUse('b1', 'Bash', {'command': 'echo one'}, at(1)),
              claudeToolUse('b2', 'Bash', {'command': 'echo two'}, at(4)),
            ],
            last: 'Draw the picker.',
            repository: repository,
          );
          await world.world.pages.open(
            first.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          stream = world.watch();
          await stream.modelOf(first.chatId);
        });

        /// Has a second coordinator take design at [seconds], and waits for
        /// its move's line in the first chat; then the first one's tail
        /// reads the call b3 at [seconds] and one, and the stream brings it.
        Future<void> moveThenCallB3(int seconds) async {
          final second = await world.world.coordinatorBeside(first);
          clock = at(seconds);
          await world.world.pages.open(
            second.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          await stream.until(
            (_) => told(stream, first.chatId).any(
              (item) => item.pageEntry?.kind == PageEntryKind.move,
            ),
            what: 'the move\'s line',
          );
          final path = (await world.chats.transcripts.transcriptsOf(
            first.chatId,
          )).last.path;
          await appendLines(path, [
            claudeToolUse('b3', 'Bash', {
              'command': 'echo three',
            }, at(seconds + 1)),
          ]);
          await stream.until(
            (_) =>
                told(stream, first.chatId).any((item) => item.id == 'b3-call'),
            what: 'the call b3',
          );
        }

        group(
          'when a second coordinator takes design at 09:00:05, its move\'s line comes, and the first one\'s tail then reads the call b3 at 09:00:06,',
          () {
            late Map<String, (String?, int?)> live;
            late List<ChatItem> fresh;

            setUp(() async {
              await moveThenCallB3(5);
              live = placesOf(await heldLive(stream, first.chatId));
              fresh = await freshPage(world, first.chatId);
            });

            test(
              'then b1 to b3 hold b1\'s run at 0 to 2 live as on a fresh read of its page, which holds no card.',
              () {
                final paged = placesOf(fresh);
                expect(
                  [
                    for (final places in [live, paged])
                      [
                        for (final id in ['b1-call', 'b2-call', 'b3-call'])
                          places[id],
                      ],
                    fresh.any((item) => item.kind == ChatItemKind.pageCard),
                  ],
                  [
                    [('b1-call', 0), ('b1-call', 1), ('b1-call', 2)],
                    [('b1-call', 0), ('b1-call', 1), ('b1-call', 2)],
                    false,
                  ],
                );
              },
            );
          },
        );

        group(
          'when its agent publishes design\'s second version at 09:00:03, a second coordinator takes design at 09:00:05, its move\'s line comes, and the first one\'s tail then reads the call b3 at 09:00:06,',
          () {
            late Map<String, (String?, int?)> live;
            late List<ChatItem> fresh;

            setUp(() async {
              clock = at(3);
              await writeIn(repository, 'design/index.html', '<p>Revised</p>');
              await world.world.pages.publish(first.token, topic: 'design');
              await moveThenCallB3(5);
              live = placesOf(await heldLive(stream, first.chatId));
              fresh = await freshPage(world, first.chatId);
            });

            test(
              'then b1 to b3 hold b1\'s run at 0 to 2 live as on a fresh read of its page, which holds neither the card nor the version\'s line.',
              () {
                final paged = placesOf(fresh);
                expect(
                  [
                    for (final places in [live, paged])
                      [
                        for (final id in ['b1-call', 'b2-call', 'b3-call'])
                          places[id],
                      ],
                    fresh.any(
                      (item) =>
                          item.kind == ChatItemKind.pageCard ||
                          item.pageEntry?.kind == PageEntryKind.version,
                    ),
                  ],
                  [
                    [('b1-call', 0), ('b1-call', 1), ('b1-call', 2)],
                    [('b1-call', 0), ('b1-call', 1), ('b1-call', 2)],
                    false,
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a device\'s stream holding the model of a coordinator whose record holds your message "Draw the picker." and its calls b1 to b8 with their outputs, read in pages of two items, its page design opened at 09:00:02, between b1 and b2, its newest page past the card,',
      () {
        late DateTime clock;
        late ModelWorld world;
        late String repository;
        late Teammate first;
        late ModelStream stream;

        setUp(() async {
          clock = at(2);
          world = await ModelWorld.start(
            sessionBuilder,
            roles: await teamRoles(),
            now: () => clock,
            pager: (TranscriptAdapter adapter) => TranscriptPager(
              adapter: adapter,
              minItems: 2,
              window: 512,
              firstWindow: 512,
            ),
          );
          repository = await gitRepository(name: 'app');
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          first = await world.chatWith(
            'app',
            batch('Draw the picker.', 8),
            last: 'Draw the picker.',
            repository: repository,
          );
          await world.world.pages.open(
            first.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          stream = world.watch();
          await stream.modelOf(first.chatId);
        });

        group(
          'when a second coordinator takes design at 09:00:20, its move\'s line comes, and the first one\'s tail then reads the call b9 at 09:00:21,',
          () {
            late Map<String, (String?, int?)> live;
            late Map<String, (String?, int?)> paged;

            setUp(() async {
              final second = await world.world.coordinatorBeside(first);
              clock = at(20);
              await world.world.pages.open(
                second.token,
                file: '$repository/design/index.html',
                topic: 'design',
              );
              await stream.until(
                (_) => told(stream, first.chatId).any(
                  (item) => item.pageEntry?.kind == PageEntryKind.move,
                ),
                what: 'the move\'s line',
              );
              final path = (await world.chats.transcripts.transcriptsOf(
                first.chatId,
              )).last.path;
              await appendLines(path, [
                claudeToolUse('b9', 'Bash', {'command': 'echo 9'}, at(21)),
              ]);
              await stream.until(
                (_) => told(
                  stream,
                  first.chatId,
                ).any((item) => item.id == 'b9-call'),
                what: 'the call b9',
              );
              live = placesOf(await heldLive(stream, first.chatId));
              paged = placesOf(await freshPage(world, first.chatId));
            });

            test(
              'then b9 holds b1\'s run at 8 live as on a fresh read of its page, as does every call both hold.',
              () {
                final both = [
                  for (final id in live.keys)
                    if (id.endsWith('-call') && paged.containsKey(id)) id,
                ];
                expect(
                  [
                    live['b9-call'],
                    paged['b9-call'],
                    for (final id in both) live[id] == paged[id],
                  ],
                  [
                    ('b1-call', 8),
                    ('b1-call', 8),
                    for (final _ in both) true,
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a device\'s stream holding the model of a working Codex chat whose record holds your message "Print the verdict." at 09:00, its running call call-1 of `echo ready` at 09:01, and the command command-1 it ran, with its output "ready", at 09:01:01,',
      () {
        late ModelWorld world;
        late AgentView agent;
        late String path;
        late ModelStream stream;
        late ChatModel opened;

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder);
          agent = await world.chats.launch(kind: AgentKind.codex);
          await world.chats.report(agent.id, 'working');
          path = await world.chats.recordFor(agent, [
            codexPrompt(
              'p1',
              'Print the verdict.',
              DateTime.utc(2026, 11, 20, 9),
            ),
            codexCommandCall(
              'call-1',
              'echo ready',
              DateTime.utc(2026, 11, 20, 9, 1),
            ),
            codexCommand(
              'command-1',
              'echo ready',
              'ready',
              DateTime.utc(2026, 11, 20, 9, 1, 1),
            ),
          ], session: 's242-codex-output');
          await until(
            () =>
                world.chats.list.rowOf(agent.chatId)?.latestMessage ==
                'Print the verdict.',
            what: 'the Codex chat to read its prompt',
          );
          stream = world.watch();
          opened = await stream.modelOf(agent.chatId);
        });

        group(
          'when the call\'s output alone comes at 09:01:02, which takes the running call out,',
          () {
            late ChatModelEvent removal;
            late ChatPage page;

            setUpAll(() async {
              await appendLines(path, [
                codexCommandOutput(
                  'call-1',
                  'ready',
                  DateTime.utc(2026, 11, 20, 9, 1, 2),
                ),
              ]);
              await stream.until(
                (_) => stream
                    .after(agent.chatId)
                    .any(
                      (event) => event.removedIds?.contains('call-1') ?? false,
                    ),
                what: 'the running call to go',
              );
              removal = stream
                  .after(agent.chatId)
                  .firstWhere(
                    (event) => event.removedIds?.contains('call-1') ?? false,
                  );
              page = await world.chats.transcripts.page(agent.chatId);
            });

            test(
              'then the stream tells command-1 again at the first place of a run of its own, command-1\'s at 0, where it stood second in call-1\'s, as the page read now holds it.',
              () {
                (String?, int?) placeIn(Iterable<ChatItem> items) {
                  final item = items.singleWhere(
                    (item) => item.id == 'command-1',
                  );
                  return (item.runId, item.runAt);
                }

                expect(
                  [
                    placeIn(opened.turn.items),
                    placeIn(removal.items ?? const []),
                    placeIn(page.items),
                  ],
                  [('call-1', 1), ('command-1', 0), ('command-1', 0)],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a desktop\'s stream, its view 100 high, holding the model of a coordinator, its turn come kept whole, whose record holds your message "Draw the picker.", its calls b1 to b20 with their outputs and its reply "Done.", read in pages of two items, its page design opened at 09:00:02, between b1 and b2, and its second version published at 09:00:06, between b3 and b4, both in the run\'s rest its fill holds,',
      () {
        late DateTime clock;
        late ModelWorld world;
        late String repository;
        late String record;
        late Teammate first;
        late ModelStream stream;
        late List<ChatItem> before;

        setUpAll(() async {
          clock = at(2);
          world = await pagedWorld(now: () => clock);
          repository = await gitRepository(name: 'app');
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          first = await world.world.coordinatorInRepository(repository);
          record = await world.world.recordFor(first, [
            ...batch('Draw the picker.', 20),
            claudeReply('r1', 'Done.', at(50), tokens: 1000),
          ], session: 'app-session');
          await until(
            () =>
                world.chats.list.rowOf(first.chatId)?.latestMessage == 'Done.',
          );
          await world.world.pages.open(
            first.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          clock = at(6);
          await writeIn(repository, 'design/index.html', '<p>Revised</p>');
          await world.world.pages.publish(first.token, topic: 'design');
          stream = world.watch(view: desktop);
          before = (await world.wholeModelOf(stream, first.chatId)).turn.items;
        });

        group(
          'when a second coordinator takes design at 09:00:55, its move\'s line comes, and then your message "Ship it." and its call s1 come, its turn moving on,',
          () {
            late List<ChatItem> after;

            setUpAll(() async {
              final second = await world.world.coordinatorBeside(first);
              clock = at(55);
              await world.world.pages.open(
                second.token,
                file: '$repository/design/index.html',
                topic: 'design',
              );
              await stream.until(
                (_) => told(stream, first.chatId).any(
                  (item) => item.pageEntry?.kind == PageEntryKind.move,
                ),
                what: 'the move\'s line',
              );
              await appendLines(record, [
                claudePrompt('p2', 'Ship it.', at(56)),
                claudeToolUse('s1', 'Bash', {'command': 'make ship'}, at(57)),
                claudeOutput('so1', 's1', 'shipped', at(58)),
              ]);
              await stream.until(
                (_) => stream
                    .after(first.chatId)
                    .any(
                      (event) =>
                          event.kind == ChatModelEventKind.turn &&
                          event.turn!.items.any((item) => item.id == 's1-call'),
                    ),
                what: 'the turn to move on past the call s1',
              );
              after = stream
                  .after(first.chatId)
                  .lastWhere((event) => event.kind == ChatModelEventKind.turn)
                  .turn!
                  .items;
            });

            test(
              'then b1, the rests for b2 on and b4 on, and b17 to b20 keep the places they held before the move: 0, 1 for two, 3 for thirteen, then 16 to 19.',
              () {
                List<(String, int?, int?)> runOf(List<ChatItem> items) => [
                  for (final item in items)
                    if (item.runId == 'b1-call' &&
                        (item.kind == ChatItemKind.toolCall ||
                            item.kind == ChatItemKind.runRest))
                      (
                        item.id,
                        item.runAt,
                        item.kind == ChatItemKind.runRest
                            ? item.wholeLength
                            : null,
                      ),
                ];
                const places = [
                  ('b1-call', 0, null),
                  ('rest:b2-call', 1, 2),
                  ('rest:b4-call', 3, 13),
                  ('b17-call', 16, null),
                  ('b18-call', 17, null),
                  ('b19-call', 18, null),
                  ('b20-call', 19, null),
                ];
                expect([runOf(before), runOf(after)], [places, places]);
              },
            );

            test(
              'then no place of b1\'s run is claimed twice, a rest\'s by each of the places it stands for.',
              () {
                final claims = [
                  for (final item in after)
                    if (item.runId == 'b1-call')
                      for (
                        var place = item.runAt!;
                        place <
                            item.runAt! +
                                (item.kind == ChatItemKind.runRest
                                    ? item.wholeLength!
                                    : 1);
                        place++
                      )
                        place,
                ];
                expect(claims.toSet().length, claims.length);
              },
            );
          },
        );
      },
    );

    group(
      'Given a device\'s stream holding the model of a coordinator whose record holds your message "Where are the notes?" at 09:00:00, its reply "In the docs folder." at 09:00:01, then your message "Run the batch." and its calls b1 to b8 with their outputs, its newest page beginning after the reply, in b1\'s run,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late ModelStream stream;

        setUp(() async {
          world = await pagedWorld();
          chat = await world.chatWith('app', [
            claudePrompt('p0', 'Where are the notes?', at(0)),
            claudeReply('r0', 'In the docs folder.', at(1), tokens: 1000),
            claudePrompt('p1', 'Run the batch.', at(2)),
            for (var n = 1; n <= 8; n++) ...[
              claudeToolUse('b$n', 'Bash', {
                'command': 'echo $n',
              }, at(2 * n + 1)),
              claudeOutput('o$n', 'b$n', '$n', at(2 * n + 2)),
            ],
          ], last: 'Run the batch.');
          stream = world.watch();
          await stream.modelOf(chat.chatId);
        });

        group(
          'when you begin a thread "Which file?" on its reply, the thread\'s line comes at the reply\'s time, and its tail then reads the call b9 at 09:00:19,',
          () {
            late Map<String, (String?, int?)> live;
            late Map<String, (String?, int?)> paged;

            setUp(() async {
              await world.threads.begin(
                chat.chatId,
                'Which file?',
                fromItem: 'r0',
              );
              await stream.until(
                (_) => told(stream, chat.chatId).any(
                  (item) => item.kind == ChatItemKind.threadLine,
                ),
                what: 'the thread\'s line',
              );
              final path = (await world.chats.transcripts.transcriptsOf(
                chat.chatId,
              )).last.path;
              await appendLines(path, [
                claudeToolUse('b9', 'Bash', {'command': 'echo 9'}, at(19)),
              ]);
              await stream.until(
                (_) => told(
                  stream,
                  chat.chatId,
                ).any((item) => item.id == 'b9-call'),
                what: 'the call b9',
              );
              live = placesOf(await heldLive(stream, chat.chatId));
              paged = placesOf(await freshPage(world, chat.chatId));
            });

            test(
              'then b9 holds b1\'s run at 8 live as on a fresh read of its page.',
              () {
                expect(
                  [live['b9-call'], paged['b9-call']],
                  [('b1-call', 8), ('b1-call', 8)],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Main and Second with room, and a Claude chat on Second whose record holds your message "Run the batch." at 08:57 and its calls b1 at 08:58 and b2 at 08:59,',
      () {
        final limitAt = DateTime.utc(2026, 11, 27, 9);
        final withRoom = [
          fiveHoursWindow(used: 30, resetsAt: DateTime.utc(2026, 11, 27, 14)),
          weekWindow(used: 20, resetsAt: DateTime.utc(2026, 11, 29, 4)),
        ];
        late LimitWorld world;
        late ({String agentId, int chatId, String path}) agent;

        setUp(() async {
          world = await LimitWorld.start(
            sessionBuilder,
            clock: FakeClock(limitAt),
            main: withRoom,
            others: {'Second': withRoom},
          );
          agent = await world.chatOn('Second', 's238-limit');
          await world.chats.writes(agent.path, [
            claudePrompt(
              'p1',
              'Run the batch.',
              limitAt.subtract(const Duration(minutes: 3)),
            ),
            claudeToolUse('b1', 'Bash', {
              'command': 'echo 1',
            }, limitAt.subtract(const Duration(minutes: 2))),
            claudeToolUse('b2', 'Bash', {
              'command': 'echo 2',
            }, limitAt.subtract(const Duration(minutes: 1))),
          ]);
        });

        test(
          'when its turn stops on Second\'s five hours at 09:00, and its page is read, '
          'then the limit\'s line, under the id of Claude\'s own line of it, carries that line\'s place, b1\'s run at 2.',
          () async {
            await world.limitOf(
              agent,
              id: 'limit',
              at: limitAt,
              resetsAt: DateTime.utc(2026, 11, 27, 14),
              rateLimitType: 'five_hour',
            );
            final page = await world.chats.chats.transcripts.page(
              agent.chatId,
            );

            final limit = page.items.singleWhere(
              (item) => item.kind == ChatItemKind.limitReached,
            );
            expect((limit.runId, limit.runAt), ('b1-call', 2));
          },
        );
      },
    );

    group(
      'Given a review of branch picker in a coordinator\'s chat,',
      () {
        late DateTime clock;
        late DecisionWorld world;
        late String repository;
        late Teammate chat;
        late int pageId;

        setUp(() async {
          clock = DateTime.utc(2026, 11, 15, 10);
          world = await DecisionWorld.start(sessionBuilder, now: () => clock);
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          chat = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(chat.chatId)).id!;
        });

        group(
          'when the agent commits a fix to picker at 10:20, and the chat\'s newest page is read,',
          () {
            late ChatItem commit;

            setUp(() async {
              final review = await world.reviewViewing(pageId);
              clock = DateTime.utc(2026, 11, 15, 10, 30);
              final fix = await commitChanges(
                repository,
                'fix: Name the picker',
                branch: 'picker',
                at: '2026-11-15T10:20:00Z',
                files: {
                  'lib/picker.dart': numberedLines(3, replaced: {2: 'named 2'}),
                },
              );
              await until(
                () => review.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.head == fix,
                ),
                what: 'the review to see the new head',
              );
              commit = (await world.streams.page(chat.chatId)).items
                  .singleWhere(
                    (item) => item.pageEntry?.kind == PageEntryKind.commit,
                  );
            });

            test(
              'then its commit\'s line, Ruddr\'s own, is in no run.',
              () {
                expect((commit.runId, commit.runAt), (null, null));
              },
            );
          },
        );
      },
    );

    /// A world whose pages stop at two items, read in windows of 512 bytes,
    /// each page's lead read back 2 KB at most: less than a run of forty
    /// calls, as a long run's start lies past the 8 MB a lead reads.
    Future<ModelWorld> shortLeadWorld() async => ModelWorld.start(
      sessionBuilder,
      roles: await teamRoles(),
      pager: (TranscriptAdapter adapter) => TranscriptPager(
        adapter: adapter,
        minItems: 2,
        window: 512,
        firstWindow: 512,
        maxScan: 2048,
      ),
    );

    /// Your message "Run the batch.", forty calls and their outputs, then
    /// your message "Ship it." and its reply "Shipped.".
    final fortyCalls = [
      ...batch('Run the batch.', 40),
      claudePrompt('p2', 'Ship it.', at(100)),
      claudeReply('r2', 'Shipped.', at(110), tokens: 1000),
    ];

    group(
      'Given a coordinator whose record holds your message "Run the batch.", 40 calls and their outputs, then your message "Ship it." and its reply "Shipped.", read in pages of two items, each page\'s lead read back 2 KB at most, less than the run, its map never read,',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await shortLeadWorld();
          chat = await world.chatWith('app', fortyCalls, last: 'Shipped.');
        });

        test(
          'when its newest page is read, '
          'then its lead leaves the run open before it untold, the run\'s start past what the lead reads.',
          () async {
            final page = await world.chats.transcripts.page(chat.chatId);

            expect((page.lead?.runId, page.lead?.runAt), (null, null));
          },
        );
      },
    );

    group(
      'Given a coordinator whose record holds your message "Run the batch.", 40 calls and their outputs, then your message "Ship it." and its reply "Shipped.", read in pages of two items, each page\'s lead read back 2 KB at most, less than the run, its map read, '
      "and the server's warming done, before any device told its view,",
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await shortLeadWorld();
          chat = await world.chatWith('app', fortyCalls, last: 'Shipped.');
          await world.chats.transcripts.map(chat.chatId);
          // Its turn, kept whole before any view, filled for the first
          // view behind it as `run` fills it (S521).
          world.chats.warming.start();
          await world.chats.warming.warmed;
        });

        test(
          'when its newest page is read, '
          'then its lead names the run of b1 open before it, at the forty places its calls took, as the map tells it.',
          () async {
            final page = await world.chats.transcripts.page(chat.chatId);

            expect((page.lead?.runId, page.lead?.runAt), ('b1-call', 40));
          },
        );

        group(
          "when a desktop that tells its view 100 high opens the models' stream, and its turn comes kept whole,",
          () {
            late List<ChatItem> turn;

            setUpAll(() async {
              turn = (await world.wholeModelOf(
                world.watch(view: desktop),
                chat.chatId,
              )).turn.items;
            });

            test(
              'then the run\'s rest stands for its first 36 places in the run of b1, and its last four calls take the places 36 to 39 after it.',
              () {
                expect(
                  [
                    for (final item in turn)
                      if (item.kind == ChatItemKind.runRest ||
                          item.kind == ChatItemKind.toolCall)
                        (item.id, item.runId, item.runAt, item.wholeLength),
                  ],
                  [
                    ('rest:b1-call', 'b1-call', 0, 36),
                    ('b37-call', 'b1-call', 36, null),
                    ('b38-call', 'b1-call', 37, null),
                    ('b39-call', 'b1-call', 38, null),
                    ('b40-call', 'b1-call', 39, null),
                  ],
                );
              },
            );
          },
        );

        group(
          "when a desktop that tells its view 100 high opens the models' stream, and its turn comes kept whole, "
          "and the run's rest is read back from its cursor,",
          () {
            late List<ChatItem> read;

            setUpAll(() async {
              final turn = (await world.wholeModelOf(
                world.watch(view: desktop),
                chat.chatId,
              )).turn;
              read = await readBack(
                world,
                chat.chatId,
                turn.items.singleWhere(
                  (item) => item.kind == ChatItemKind.runRest,
                ),
              );
            });

            test(
              'then the lines at its 36 places, by its run, are the run\'s first 36 calls, b1 to b36, in order.',
              () {
                expect(
                  [
                    for (final item in read)
                      if (item.runId == 'b1-call' &&
                          item.runAt != null &&
                          item.runAt! < 36)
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

    /// A Claude agent's chat in a world whose pages stop at two items, read
    /// in windows of 512 bytes, its recorded lines its runs of tries of a
    /// lost connection (S244), as `run` has them.
    Future<(ChatWorld, AgentView)> triedWorld() async {
      late final ChatWorld world;
      world = await ChatWorld.start(
        sessionBuilder,
        pager: (TranscriptAdapter adapter) => TranscriptPager(
          adapter: adapter,
          minItems: 2,
          window: 512,
          firstWindow: 512,
        ),
        recordedLines: (chatId) => world.agents.lostConnectionLinesOf(chatId),
      );
      return (world, await world.launch());
    }

    /// The agent's calls [from] to [to], each with its output, the call
    /// `b<n>` at [start] seconds on and its output a second after, two
    /// seconds apart.
    List<String> calls(int from, int to, {required int start}) => [
      for (var n = from; n <= to; n++) ...[
        claudeToolUse(
          'b$n',
          'Bash',
          {'command': 'echo $n'},
          at(start + 2 * (n - from)),
        ),
        claudeOutput('o$n', 'b$n', '$n', at(start + 2 * (n - from) + 1)),
      ],
    ];

    /// Your message "Run the batch." and the agent's calls b1 to b20.
    final firstTwenty = [
      claudePrompt('p1', 'Run the batch.', at(0)),
      ...calls(1, 20, start: 1),
    ];

    /// Its connection refused at 09:00:41, Ruddr's "Continue where you
    /// stopped." at 09:00:42, the calls b21 to b40 from 09:00:43, then your
    /// message "Ship it." and its reply "Shipped.".
    final triedThenTwenty = [
      claudeApiError(
        'e1',
        'API Error: Connection refused',
        at(41),
        error: 'server_error',
        apiError: 'connection_failed',
      ),
      claudePrompt('resume1', resumeNote, at(42)),
      ...calls(21, 40, start: 43),
      claudePrompt('p2', 'Ship it.', at(100)),
      claudeReply('r2', 'Shipped.', at(110), tokens: 1000),
    ];

    /// The run of tries from 09:00:41, of one try, back at 09:00:43.
    ChatLostConnection oneTry(int chatId) => ChatLostConnection(
      chatId: chatId,
      cause: InterruptionCause.connection,
      since: at(41),
      tries: 1,
      words: 'API Error: Connection refused',
      endedAt: at(43),
      endedFor: LostConnectionEnd.back,
    );

    group(
      'Given a Claude agent whose record holds your message "Run the batch.", calls b1 to b20, its connection refused, Ruddr\'s one try, calls b21 to b40, then your message "Ship it." and its reply "Shipped.", read in pages of two items, its run of tries recorded and then its map read,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, agent) = await triedWorld();
          await world.recordFor(agent, [
            ...firstTwenty,
            ...triedThenTwenty,
          ], session: 'tried');
          await world.agents.keepLostConnection(oneTry(agent.chatId));
          await world.transcripts.map(agent.chatId);
        });

        test(
          'when its newest page is read, '
          'then its lead names the run of b1 open before it, at the forty places its calls took, the try left out.',
          () async {
            final page = await world.transcripts.page(agent.chatId);

            expect((page.lead?.runId, page.lead?.runAt), ('b1-call', 40));
          },
        );
      },
    );

    group(
      'Given a Claude agent whose record holds your message "Run the batch.", calls b1 to b20, its connection refused, Ruddr\'s one try, calls b21 to b40, then your message "Ship it." and its reply "Shipped.", read in pages of two items, its map read before its run of tries was recorded,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, agent) = await triedWorld();
          await world.recordFor(agent, [
            ...firstTwenty,
            ...triedThenTwenty,
          ], session: 'tried');
          await world.transcripts.map(agent.chatId);
        });

        test(
          'when its run of tries is recorded and its newest page read, '
          'then its lead names the run of b1 open before it, at the forty places its calls took, the try left out.',
          () async {
            await world.agents.keepLostConnection(oneTry(agent.chatId));
            final page = await world.transcripts.page(agent.chatId);

            expect((page.lead?.runId, page.lead?.runAt), ('b1-call', 40));
          },
        );
      },
    );

    group(
      'Given a Claude agent whose record holds your message "Run the batch." and calls b1 to b20, read in pages of two items, its map read, then its connection refused, Ruddr\'s one try, calls b21 to b40, your message "Ship it." and its reply "Shipped." written after, with its run of tries recorded,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          (world, agent) = await triedWorld();
          final path = await world.recordFor(
            agent,
            firstTwenty,
            session: 'tried',
          );
          await world.transcripts.map(agent.chatId);
          await appendLines(path, triedThenTwenty);
          await world.agents.keepLostConnection(oneTry(agent.chatId));
        });

        test(
          'when its newest page is read, '
          'then its lead names the run of b1 open before it, at the forty places its calls took, the try left out.',
          () async {
            final page = await world.transcripts.page(agent.chatId);

            expect((page.lead?.runId, page.lead?.runAt), ('b1-call', 40));
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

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

/// 09:00 on 28 November, [seconds] seconds on.
DateTime at(int seconds) => DateTime.utc(2026, 11, 28, 9, 0, seconds);

/// The items of chat [chatId]'s history read back from [rest]'s cursor,
/// a page at a time, to the page that holds the line at the place the
/// rest begins at, by its run, oldest first.
Future<List<ChatItem>> readBack(
  ModelWorld world,
  int chatId,
  ChatItem rest,
) async {
  final pages = <List<ChatItem>>[];
  String? before = rest.wholeAt;
  while (before != null) {
    final history = await world.models.historyBefore(chatId, before);
    pages.insert(0, history.items);
    if (history.items.any(
      (item) => item.runId == rest.runId && item.runAt == rest.runAt,
    )) {
      break;
    }
    before = history.before;
  }
  return [for (final page in pages) ...page];
}

/// Each item chat [chatId]'s stream holds now: its latest model's turn,
/// then what it told after, in order, an item told again after its first.
Future<List<ChatItem>> heldLive(ModelStream stream, int chatId) async => [
  ...(await stream.modelOf(chatId)).turn.items,
  for (final event in stream.after(chatId)) ...[
    ...?event.turn?.items,
    ...?event.items,
  ],
];

/// Chat [chatId]'s newest page, read fresh from its transcripts: the page
/// the server keeps of it let go first.
Future<List<ChatItem>> freshPage(ModelWorld world, int chatId) async {
  world.chats.transcripts.keepsNewest = (_) => false;
  return (await world.chats.transcripts.page(chatId)).items;
}

/// Every item chat [chatId]'s stream told after its latest model, in turn
/// events and live lines, in order.
List<ChatItem> told(ModelStream stream, int chatId) => [
  for (final event in stream.after(chatId)) ...?event.turn?.items,
  for (final event in stream.after(chatId)) ...?event.items,
];
