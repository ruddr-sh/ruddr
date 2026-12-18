import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart'
    show appendLines, scratchFolder, tailEventsOf, writeLines;
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/link_lines.dart' show claudeOutput, claudeToolUse;
import 'support/model_world.dart';

/// A call's end reaches every view that holds it (S279, round 1): the
/// stream tells it of a call its app's newest page holds; the models tell
/// it of a thread's call they told; a thread's page reads it past the
/// thread's span; an older transcript's page reads its call ended once the
/// chat moved on, however the cursor came there; and the kept turn's fill
/// and its older page both hold it ended. A tail that starts on a thread's
/// open turn finds its call there, as the live tail drew it.
void main() {
  final start = DateTime.utc(2026, 12, 2, 9);
  final called = start.add(const Duration(seconds: 1));
  final ended = start.add(const Duration(seconds: 2));

  withServerpod(
    'A call\'s end, in each view that holds it',
    (builder, _) {
      group(
        'Given a working Claude chat whose newest page, read by its app after its stream\'s resync, holds its Bash call of `make test` running,',
        () {
          late ModelWorld world;
          late AgentView agent;
          late String path;
          late ChatItem call;
          late List<ChatEvent> events;

          setUpAll(() async {
            world = await ModelWorld.start(builder);
            final chats = world.chats;
            agent = await chats.launch();
            chats.terminals.status(agent.id, 'working');
            path = await chats.recordFor(agent, [
              claudePrompt('p1', 'Run the tests.', start),
              claudeToolUse('c1', 'Bash', {'command': 'make test'}, called),
            ], session: 'watched');
            await until(
              () =>
                  chats.list.rowOf(agent.chatId)?.runningCommand == 'make test',
              what: 'its row to run `make test`',
            );
            events = <ChatEvent>[];
            final watching = chats.streams
                .watch(agent.chatId)
                .listen(events.add);
            addTearDown(watching.cancel);
            await until(
              () => events.any((event) => event.kind == ChatEventKind.resync),
              what: 'its resync',
            );
            call = (await chats.streams.page(
              agent.chatId,
            )).items.singleWhere((item) => item.toolCallId == 'c1');
          });

          test(
            'when its turn ends with no result for the call, '
            'then its stream tells the call the page holds, no longer running.',
            () async {
              await appendLines(path, [claudeTurnEnd('e1', ended)]);
              await until(
                () => events.any(
                  (event) => event.kind == ChatEventKind.turnFinished,
                ),
                what: 'its turn\'s end told',
              );

              final updates = [
                for (final event in events)
                  for (final item in event.items ?? <ChatItem>[])
                    if (item.id == call.id) item.running,
              ];
              expect(call.running, isTrue);
              expect(updates, [false]);
            },
          );
        },
      );

      group(
        'Given an idle Claude chat with its thread "Checks", watched by its models and its stream, whose thread\'s own turn then runs its Bash call of `make test`, which its models tell the thread running, then a second device watching its models,',
        () {
          late ModelWorld world;
          late AgentView agent;
          late ChatThread thread;
          late String path;
          late ModelStream models;
          late ModelStream later;
          late List<ChatEvent> events;

          setUpAll(() async {
            world = await ModelWorld.start(builder);
            final chats = world.chats;
            agent = await chats.launch();
            chats.terminals.status(agent.id, 'idle');
            await until(
              () =>
                  chats.list.rowOf(agent.chatId)?.status?.state ==
                  AgentState.idle,
              what: 'its row at rest',
            );
            thread = await world.threads.begin(
              agent.chatId,
              'Run the tests.',
              topic: 'Checks',
            );
            path = await chats.recordFor(agent, const [], session: 'threaded');
            models = world.watch();
            await models.modelOf(agent.chatId);
            events = <ChatEvent>[];
            final watching = chats.streams
                .watch(agent.chatId)
                .listen(events.add);
            addTearDown(watching.cancel);
            await until(
              () => events.any((event) => event.kind == ChatEventKind.resync),
              what: 'its resync',
            );
            chats.terminals.status(agent.id, 'working');
            await appendLines(path, [
              claudePrompt('p1', '[thread t1 · Checks] Run the tests.', start),
              claudeToolUse('c1', 'Bash', {'command': 'make test'}, called),
            ]);
            await models.until(
              (_) => models
                  .after(agent.chatId)
                  .any(
                    (event) =>
                        event.items?.any(
                          (item) =>
                              item.toolCallId == 'c1' &&
                              item.running &&
                              item.threadId == thread.id,
                        ) ??
                        false,
                  ),
              what: 'the thread\'s call told running',
            );
            later = world.watch();
            await later.modelOf(agent.chatId);
          });

          group(
            'when the thread\'s turn ends without a result and both devices receive the chat\'s next reply "Noted.",',
            () {
              late List<(int?, bool)> firstDeviceCalls;
              late List<bool> laterDeviceCalls;
              late ChatPage page;

              setUpAll(() async {
                final from = models.after(agent.chatId).length;
                await appendLines(path, [
                  claudeTurnEnd('e1', ended),
                  claudeReply(
                    'noted',
                    'Noted.',
                    ended.add(const Duration(seconds: 1)),
                    tokens: 1000,
                  ),
                ]);
                bool told(ModelStream device) => device
                    .after(agent.chatId)
                    .any(
                      (event) =>
                          event.items?.any((item) => item.id == 'noted') ??
                          false,
                    );
                await until(
                  () => told(models) && told(later),
                  what: 'both devices told "Noted."',
                );
                await until(
                  () => events.any(
                    (event) => event.kind == ChatEventKind.turnFinished,
                  ),
                  what: 'its turn\'s end told',
                );
                await world.threads.written;
                page = await world.threads.page(thread.id!);
                firstDeviceCalls = [
                  for (final event in models.after(agent.chatId).skip(from))
                    for (final item in event.items ?? <ChatItem>[])
                      if (item.toolCallId == 'c1')
                        (item.threadId, item.running),
                ];
                laterDeviceCalls = [
                  for (final event in later.after(agent.chatId))
                    for (final item in event.items ?? <ChatItem>[])
                      if (item.toolCallId == 'c1') item.running,
                ];
              });

              test(
                'then its models tell the thread its call, no longer running.',
                () {
                  expect(firstDeviceCalls, [(thread.id, false)]);
                },
              );

              test(
                'then its models tell the second device nothing of the call, which it never held.',
                () {
                  expect(laterDeviceCalls, isEmpty);
                },
              );

              test('then the thread\'s page holds its call ended.', () {
                expect(
                  page.items
                      .singleWhere((item) => item.toolCallId == 'c1')
                      .running,
                  isFalse,
                );
              });
            },
          );
        },
      );

      group(
        'Given an idle Claude chat with its thread "Directory", watched by its models,',
        () {
          late ModelWorld world;
          late AgentView agent;
          late ChatThread thread;
          late String path;
          late ModelStream models;

          setUpAll(() async {
            world = await ModelWorld.start(builder);
            final chats = world.chats;
            agent = await chats.launch();
            chats.terminals.status(agent.id, 'idle');
            await until(
              () =>
                  chats.list.rowOf(agent.chatId)?.status?.state ==
                  AgentState.idle,
              what: 'its row at rest',
            );
            thread = await world.threads.begin(
              agent.chatId,
              'Print the current directory.',
              topic: 'Directory',
            );
            path = await chats.recordFor(agent, const [], session: 'batched');
            models = world.watch();
            await models.modelOf(agent.chatId);
          });

          group(
            'when the thread\'s own turn runs its Bash call of `pwd`, written with its result and the reply "The directory is /tmp/checkout." at once,',
            () {
              late List<TailItems> told;
              late List<(int?, bool)> calls;

              setUpAll(() async {
                final chats = world.chats;
                told = [];
                final tail = chats.list.tailEvents.listen((event) {
                  if (event case (
                    chatId: final chatId,
                    event: final TailItems items,
                  ) when chatId == agent.chatId) {
                    told.add(items);
                  }
                });
                addTearDown(tail.cancel);
                chats.terminals.status(agent.id, 'working');
                await appendLines(path, [
                  claudePrompt(
                    'p1',
                    '[thread t1 · Directory] Print the current directory.',
                    start,
                  ),
                  claudeToolUse('c1', 'Bash', {'command': 'pwd'}, called),
                  claudeOutput('r1', 'c1', '/tmp/checkout', ended),
                  claudeReply(
                    'reported',
                    'The directory is /tmp/checkout.',
                    ended.add(const Duration(seconds: 1)),
                    tokens: 1000,
                  ),
                ]);
                await models.until(
                  (_) => models
                      .after(agent.chatId)
                      .any(
                        (event) =>
                            event.items?.any(
                              (item) => item.id == 'reported',
                            ) ??
                            false,
                      ),
                  what: 'the reply told',
                );
                calls = [
                  for (final event in models.after(agent.chatId))
                    for (final item in event.items ?? <ChatItem>[])
                      if (item.kind == ChatItemKind.toolCall &&
                          item.toolCallId == 'c1')
                        (item.threadId, item.running),
                ];
              });

              test(
                'then its tail tells the call and its end in one read.',
                () {
                  expect(
                    [
                      for (final items in told)
                        if (items.items.any(
                          (item) =>
                              item.kind == ChatItemKind.toolCall &&
                              item.toolCallId == 'c1',
                        ))
                          [
                            for (final call in items.ended)
                              (call.toolCallId, call.threadId),
                          ],
                    ],
                    [
                      [('c1', thread.id)],
                    ],
                  );
                },
              );

              test(
                'then its models tell the thread its call once, whole and no longer running.',
                () {
                  expect(calls, [(thread.id, false)]);
                },
              );
            },
          );
        },
      );

      group(
        'Given an idle Claude chat with its thread "Checks", whose thread\'s own open turn runs its Bash call of `make test`, as the chat\'s live tail told it,',
        () {
          late ModelWorld world;
          late AgentView agent;
          late ChatThread thread;
          late List<ChatItem> told;

          setUpAll(() async {
            world = await ModelWorld.start(builder);
            final chats = world.chats;
            agent = await chats.launch();
            chats.terminals.status(agent.id, 'idle');
            await until(
              () =>
                  chats.list.rowOf(agent.chatId)?.status?.state ==
                  AgentState.idle,
              what: 'its row at rest',
            );
            thread = await world.threads.begin(
              agent.chatId,
              'Run the tests.',
              topic: 'Checks',
            );
            final path = await chats.recordFor(
              agent,
              const [],
              session: 'seeded',
            );
            final live = await chats.transcripts.follow(agent.chatId);
            final events = tailEventsOf(live!);
            chats.terminals.status(agent.id, 'working');
            await appendLines(path, [
              claudePrompt('p1', '[thread t1 · Checks] Run the tests.', start),
              claudeToolUse('c1', 'Bash', {'command': 'make test'}, called),
            ]);
            List<ChatItem> calls() => [
              for (final event in events.whereType<TailItems>())
                for (final item in event.items)
                  if (item.kind == ChatItemKind.toolCall) item,
            ];
            await until(() => calls().isNotEmpty, what: 'its call told');
            told = calls();
          });

          test(
            'when a tail of the chat starts at its transcript\'s end, '
            'then the call it finds running is the thread\'s, by the id and the place the live tail told it with.',
            () async {
              final tail = await world.chats.transcripts.follow(agent.chatId);
              addTearDown(() => tail?.close());

              expect(
                [
                  for (final call in tail!.running)
                    (call.id, call.wholeAt, call.threadId),
                ],
                [
                  for (final call in told) (call.id, call.wholeAt, thread.id),
                ],
              );
            },
          );
        },
      );

      test(
        'Given a chat whose first transcript holds an unanswered Bash call, then a /clear onto a second, its pages one item at least, its newest not kept, '
        'when its page before the newest, which holds the first transcript\'s, is read, '
        'then the call reads ended.',
        () async {
          final chats = await ChatWorld.start(
            builder,
            pager: (adapter) => TranscriptPager(
              adapter: adapter,
              minItems: 1,
              firstWindow: 512,
            ),
          );
          final agent = await chats.launch();
          await chats.recordFor(agent, [
            claudePrompt('p1', 'Run the tests.', start),
            claudeToolUse('c1', 'Bash', {'command': 'make test'}, called),
          ], session: 'first');
          final second = '${(await scratchFolder()).path}/second.jsonl';
          final later = start.add(const Duration(minutes: 1));
          await writeLines(second, [claudePrompt('p2', 'Start again.', later)]);
          await chats.labelSession(
            agent.id,
            sessionId: 'second',
            path: second,
            source: 'clear',
            at: later.millisecondsSinceEpoch,
          );
          chats.transcripts.keepsNewest = (_) => false;
          final newest = await chats.transcripts.page(agent.chatId);

          final previous = await chats.transcripts.page(
            agent.chatId,
            before: newest.before!,
          );

          expect(
            previous.items
                .singleWhere((item) => item.toolCallId == 'c1')
                .running,
            isFalse,
          );
        },
      );

      group(
        'Given an idle Claude chat with its thread "Checks", whose thread\'s own turn runs its Bash call of `make test` in the chat\'s first transcript, which the thread\'s page holds running, then a /clear onto a second,',
        () {
          late ModelWorld world;
          late ChatThread thread;
          late bool? runningBefore;

          setUpAll(() async {
            world = await ModelWorld.start(builder);
            final chats = world.chats;
            final agent = await chats.launch();
            chats.terminals.status(agent.id, 'idle');
            await until(
              () =>
                  chats.list.rowOf(agent.chatId)?.status?.state ==
                  AgentState.idle,
              what: 'its row at rest',
            );
            thread = await world.threads.begin(
              agent.chatId,
              'Run the tests.',
              topic: 'Checks',
            );
            final first = await chats.recordFor(
              agent,
              const [],
              session: 'first',
            );
            final models = world.watch();
            await models.modelOf(agent.chatId);
            chats.terminals.status(agent.id, 'working');
            await appendLines(first, [
              claudePrompt('p1', '[thread t1 · Checks] Run the tests.', start),
              claudeToolUse('c1', 'Bash', {'command': 'make test'}, called),
            ]);
            await models.until(
              (_) => models
                  .after(agent.chatId)
                  .any(
                    (event) =>
                        event.items?.any(
                          (item) =>
                              item.toolCallId == 'c1' &&
                              item.threadId == thread.id,
                        ) ??
                        false,
                  ),
              what: 'the thread\'s call told',
            );
            await world.threads.written;
            runningBefore =
                (await world.threads.page(
                      thread.id!,
                    )).items
                    .where((item) => item.toolCallId == 'c1')
                    .singleOrNull
                    ?.running;
            final later = start.add(const Duration(minutes: 1));
            final second = '${(await scratchFolder()).path}/second.jsonl';
            await writeLines(second, [
              claudePrompt('p2', 'Start again.', later),
            ]);
            await chats.labelSession(
              agent.id,
              sessionId: 'second',
              path: second,
              source: 'clear',
              at: later.millisecondsSinceEpoch,
            );
          });

          test(
            'when the app opens the thread again, '
            'then its page holds the call ended.',
            () async {
              final reopened = await world.threads.page(thread.id!);

              expect(runningBefore, isTrue);
              expect(
                reopened.items
                    .singleWhere((item) => item.toolCallId == 'c1')
                    .running,
                isFalse,
              );
            },
          );
        },
      );

      group(
        'Given a coordinator\'s chat, its pages two items at least, read in windows of 256 bytes, scanning 300 bytes at most, whose record holds your message "Run the tests.", its Bash call of `make test` running, and its replies "Update 0." to "Update 5.", its turn kept with a fill above it for a view 240 points high, and its call both in that fill and on an older page,',
        () {
          late ModelWorld world;
          late int chatId;
          late String path;
          late String cursor;
          late bool callOnNewest;
          late bool? runningInFillBefore;
          late bool? runningOnOlderBefore;

          ChatItem? callIn(List<ChatItem> items) =>
              items.where((item) => item.toolCallId == 'c1').singleOrNull;

          setUpAll(() async {
            world = await ModelWorld.start(
              builder,
              pager: (adapter) => TranscriptPager(
                adapter: adapter,
                minItems: 2,
                window: 256,
                firstWindow: 256,
                maxScan: 300,
              ),
            );
            final chat = await world.chatWith('app', [
              claudePrompt('p1', 'Run the tests.', start),
              claudeToolUse('c1', 'Bash', {'command': 'make test'}, called),
              for (final (index, words) in [
                'Update 0.',
                'Update 1.',
                'Update 2.',
                'Update 3.',
                'Update 4.',
                'Update 5.',
              ].indexed)
                claudeReply(
                  'r$index',
                  words,
                  ended.add(Duration(seconds: index)),
                  tokens: 1000 + index,
                ),
            ], last: 'Update 5.');
            chatId = chat.chatId;
            final models = world.watch(
              view: ChatView(
                form: 'desktop',
                height: 240,
                textWidth: 400,
                lineHeight: 10,
                glyphWidth: 10,
                bubbleExtra: 10,
                rowHeight: 10,
                cardHeight: 50,
              ),
            );
            await models.modelOf(chatId);
            await world.chats.transcripts.keptWhole(chatId);
            var page = await world.chats.streams.page(chatId);
            callOnNewest = callIn(page.items) != null;
            final before = (await world.chats.transcripts.turn(chatId)).turn;
            runningInFillBefore = callIn(before.items)?.running;
            while (callIn(page.items) == null && page.before != null) {
              cursor = page.before!;
              page = await world.chats.streams.page(chatId, before: cursor);
            }
            runningOnOlderBefore = callIn(page.items)?.running;
            path = (await world.chats.transcripts.transcriptsOf(
              chatId,
            )).single.path;
          });

          group(
            'when its turn ends without a result and the rail reads its next reply "Noted.",',
            () {
              late ChatTurn turn;
              late ChatPage older;

              setUpAll(() async {
                await appendLines(path, [
                  claudeTurnEnd('e1', ended.add(const Duration(seconds: 6))),
                  claudeReply(
                    'noted',
                    'Noted.',
                    ended.add(const Duration(seconds: 7)),
                    tokens: 1010,
                  ),
                ]);
                await until(
                  () =>
                      world.chats.list.rowOf(chatId)?.latestMessage == 'Noted.',
                  what: 'its rail read "Noted."',
                );
                turn = (await world.chats.transcripts.turn(chatId)).turn;
                older = await world.chats.streams.page(chatId, before: cursor);
              });

              test('then the call stops running in the fill.', () {
                expect(callOnNewest, isFalse);
                expect(runningInFillBefore, isTrue);
                expect(callIn(turn.items)?.running, isFalse);
              });

              test('then the call stops running on its older page.', () {
                expect(runningOnOlderBefore, isTrue);
                expect(callIn(older.items)?.running, isFalse);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
