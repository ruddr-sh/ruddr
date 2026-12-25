import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/limit_screens.dart';
import 'support/limit_world.dart';
import 'support/resume_world.dart';

/// One usage limit, whatever order its evidence comes in (S219; the
/// coordinator's rulings a and b, server-reviewer's point 1): Claude's
/// line, hc's error and its question on the screen. A limit never reads as
/// an error or a block, and its question is answered whenever it shows.
void main() {
  final at = DateTime.utc(2026, 11, 27, 9);
  final fiveHoursBack = DateTime.utc(2026, 11, 27, 14);

  /// An account's both windows with room: Main has a five-hour window of
  /// its own here, so a chat on Second waits for Second's five hours.
  final bothWithRoom = [
    fiveHoursWindow(used: 30, resetsAt: fiveHoursBack),
    weekWindow(used: 20, resetsAt: DateTime.utc(2026, 11, 29, 4)),
  ];

  /// Claude's line ending a turn on Second's five hours at 09:00.
  String fiveHoursLine(String id) => claudeApiError(
    id,
    'You\'ve hit your session limit · resets 2pm',
    at,
    error: 'rate_limit',
    apiError: 'usage_limit_reached',
    resetsAt: fiveHoursBack,
    rateLimitType: 'five_hour',
  );

  withServerpod(
    'A usage limit\'s evidence',
    (builder, _) {
      group(
        'Given Main with a five-hour window of its own, and a Claude chat on Second,',
        () {
          late LimitWorld world;

          setUp(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: bothWithRoom,
              others: {'Second': bothWithRoom},
            );
          });

          test(
            'when Claude writes its five hours\' line and hc says error at once, '
            'then its row never reads a stop, and one limit line is kept.',
            () async {
              final agent = await world.chatOn('Second', 's219-at-once');
              final stops = world.stopsOf(agent.chatId);

              await world.chats.writes(agent.path, [fiveHoursLine('limit')]);
              world.chats.chats.terminals.status(agent.agentId, 'error');
              await until(
                () =>
                    world.chats.interruptionOf(agent.chatId)?.waitsFor != null,
                what: 'its limit',
              );

              expect(
                [
                  stops.whereType<AgentStop>(),
                  world.chats.chats.agents
                      .switchLinesOf(agent.chatId)
                      .where((line) => line.kind == ChatItemKind.limitReached)
                      .length,
                ],
                [isEmpty, 1],
              );
            },
          );

          test(
            'when its five hours\' line is read first, then hc says error, '
            'then its row never reads a stop, and one limit line is kept.',
            () async {
              final agent = await world.chatOn('Second', 's219-line-first');
              final stops = world.stopsOf(agent.chatId);

              await world.chats.writes(agent.path, [fiveHoursLine('limit')]);
              await until(
                () =>
                    world.chats.interruptionOf(agent.chatId)?.waitsFor != null,
                what: 'its limit',
              );
              await world.chats.status(agent.agentId, 'error');

              expect(
                [
                  stops.whereType<AgentStop>(),
                  world.chats.chats.agents
                      .switchLinesOf(agent.chatId)
                      .where((line) => line.kind == ChatItemKind.limitReached)
                      .length,
                ],
                [isEmpty, 1],
              );
            },
          );

          test(
            'when hc says error with no line in its transcript, its row reading the error, then its five hours\' line comes, '
            'then its stop goes: its limit holds it, and no stop stands.',
            () async {
              final agent = await world.chatOn('Second', 's219-late-line');
              await world.chats.status(agent.agentId, 'error');
              await until(
                () =>
                    world.chats.chats.list.rowOf(agent.chatId)?.stopped ==
                    AgentStop.error,
                what: 'its error',
              );

              await world.chats.writes(agent.path, [fiveHoursLine('limit')]);
              await until(
                () =>
                    world.chats.interruptionOf(agent.chatId)?.waitsFor != null,
                what: 'its limit',
              );
              await until(
                () =>
                    world.chats.chats.list.rowOf(agent.chatId)?.stopped == null,
                what: 'its stop gone',
              );

              final row = world.chats.chats.list.rowOf(agent.chatId)!;
              expect(world.chats.chats.list.stopNeedingYou(row), isNull);
            },
          );

          test(
            'when its question shows first, naming no window, hc saying it is blocked, then its five hours\' line comes, '
            'then one limit line is kept, its window the line\'s, and it waits for Second\'s five hours.',
            () async {
              final agent = await world.chatOn('Second', 's219-menu-first');
              final terminals = world.chats.chats.terminals;
              terminals.onKeys = (terminal, keys) {
                if (terminal == agent.agentId) {
                  terminals.screens[terminal] = claudeHeldScreen();
                }
              };
              terminals.screens[agent.agentId] = claudeLimitScreen([
                stopAndWait,
                waitHere,
              ]);
              await world.chats.status(agent.agentId, 'blocked');
              await until(
                () => world.chats.interruptionOf(agent.chatId) != null,
                what: 'its limit from its question',
              );

              await world.chats.writes(agent.path, [fiveHoursLine('limit')]);
              await until(
                () =>
                    world.chats.interruptionOf(agent.chatId)?.window ==
                    UsageWindowKind.fiveHours,
                what: 'its line\'s window',
              );

              final told = world.chats.interruptionOf(agent.chatId)!;
              expect(
                [
                  world.chats.chats.agents
                      .switchLinesOf(agent.chatId)
                      .where((line) => line.kind == ChatItemKind.limitReached)
                      .map((line) => line.subscriptionLine?.window),
                  told.waitsFor,
                  told.switchingTo,
                ],
                [
                  [UsageWindowKind.fiveHours],
                  LimitWait.itsReset,
                  null,
                ],
              );
            },
          );

          test(
            'when its turn stops on its five hours, and its question shows only after the look\'s first read, '
            'then its wait option\'s key is pressed, once.',
            () async {
              final agent = await world.chatOn('Second', 's219-late-menu');
              final terminals = world.chats.chats.terminals;
              var reads = 0;
              terminals.answeringRead = (terminal) {
                if (terminal != agent.agentId || ++reads != 1) return;
                terminals.screens[terminal] = claudeLimitScreen([
                  stopAndWait,
                  waitHere,
                ]);
              };
              terminals.onKeys = (terminal, keys) {
                if (terminal == agent.agentId) {
                  terminals.screens[terminal] = claudeHeldScreen();
                }
              };

              await world.chats.writes(agent.path, [fiveHoursLine('limit')]);
              await world.chats.status(agent.agentId, 'error');
              await until(
                () => terminals.pressed.any(
                  (press) => press.startsWith('${agent.agentId} '),
                ),
                what: 'its key',
              );

              expect(
                [
                  for (final press in terminals.pressed)
                    if (press.startsWith('${agent.agentId} ')) press,
                ],
                ['${agent.agentId} 2'],
              );
            },
          );

          test(
            'when its turn stops on its five hours, its question showing only once the look gave up, hc then saying it is blocked, '
            'then its wait option\'s key is pressed, once (this morning\'s path, 06:22).',
            () async {
              final agent = await world.chatOn('Second', 's219-blocked-menu');
              final terminals = world.chats.chats.terminals;
              terminals.onKeys = (terminal, keys) {
                if (terminal == agent.agentId) {
                  terminals.screens[terminal] = claudeHeldScreen();
                }
              };
              await world.chats.writes(agent.path, [fiveHoursLine('limit')]);
              await world.chats.status(agent.agentId, 'error');
              await until(
                () => world.chats.logLines.any(
                  (line) => line.contains('asks nothing Ruddr answers'),
                ),
                what: 'the look giving up',
              );

              terminals.screens[agent.agentId] = claudeLimitScreen([
                stopAndWait,
                waitHere,
              ]);
              await world.chats.status(agent.agentId, 'blocked');
              await until(
                () => terminals.pressed.any(
                  (press) => press.startsWith('${agent.agentId} '),
                ),
                what: 'its key',
              );

              expect(
                [
                  for (final press in terminals.pressed)
                    if (press.startsWith('${agent.agentId} ')) press,
                  world.chats.chats.list.rowOf(agent.chatId)?.stopped,
                ],
                ['${agent.agentId} 2', null],
              );
            },
          );

          test(
            'when its five hours\' line is written while the server is down, hc saying error, and the server starts again, '
            'then it holds its usage limit, and its row reads no stop.',
            () async {
              final agent = await world.chatOn('Second', 's219-while-down');
              await world.chats.close();
              await world.chats.writes(agent.path, [fiveHoursLine('limit')]);
              world.chats.chats.terminals.status(agent.agentId, 'error');

              await world.restartChats();
              await until(
                () =>
                    world.chats.interruptionOf(agent.chatId)?.waitsFor !=
                        null ||
                    world.chats.chats.list.rowOf(agent.chatId)?.stopped != null,
                what: 'its limit or a stop',
              );

              expect(
                [
                  world.chats.interruptionOf(agent.chatId)?.cause,
                  world.chats.chats.list.rowOf(agent.chatId)?.stopped,
                ],
                [InterruptionCause.usageLimit, null],
              );
            },
          );

          test(
            'when, the server down, its turn ends, the next stops on its five hours, dated 2 s before that end by a clock that stepped back, hc says error, and the server starts again, '
            'then it holds its usage limit, and its row reads no stop (S674).',
            () async {
              final agent = await world.chatOn('Second', 's674-limit-stepped');
              await world.chats.close();
              await world.chats.writes(agent.path, [
                claudeTurnEnd('ended', at.add(const Duration(seconds: 2))),
                fiveHoursLine('limit'),
              ]);
              world.chats.chats.terminals.status(agent.agentId, 'error');

              await world.restartChats();
              await until(
                () =>
                    world.chats.interruptionOf(agent.chatId)?.waitsFor !=
                        null ||
                    world.chats.chats.list.rowOf(agent.chatId)?.stopped != null,
                what: 'its limit or a stop',
              );

              expect(
                [
                  world.chats.interruptionOf(agent.chatId)?.cause,
                  world.chats.chats.list.rowOf(agent.chatId)?.stopped,
                ],
                [InterruptionCause.usageLimit, null],
              );
            },
          );

          test(
            'when its turn stops on its five hours, you pause it and resume it, and hc says error while the server is down, which then starts again, '
            'then its row reads the error: that limit was an earlier process\'s.',
            () async {
              final agent = await world.chatOn('Second', 's219-earlier-limit');
              await world.chats.writes(agent.path, [fiveHoursLine('earlier')]);
              await world.chats.status(agent.agentId, 'error');
              await until(
                () => world.chats.interruptionOf(agent.chatId) != null,
                what: 'its limit held',
              );
              await world.chats.chats.pause(
                agent.chatId,
                session: 's219-earlier-limit',
              );
              await world.chats.chats.agents.resume(agent.chatId);
              await until(
                () => world.chats.runsFor(agent.chatId).length == 2,
                what: 'its resume',
              );
              final back = world.chats.latestTerminalOf(agent.chatId);
              await world.chats.chats.labelSession(
                back,
                sessionId: 's219-earlier-limit',
                path: agent.path,
                source: 'resume',
              );
              await world.chats.close();
              world.chats.chats.terminals.status(back, 'error');

              await world.restartChats();
              await until(
                () =>
                    world.chats.interruptionOf(agent.chatId) != null ||
                    world.chats.chats.list.rowOf(agent.chatId)?.stopped != null,
                what: 'its stop or a limit',
              );

              expect(
                [
                  world.chats.interruptionOf(agent.chatId)?.cause,
                  world.chats.chats.list.rowOf(agent.chatId)?.stopped,
                ],
                [null, AgentStop.error],
              );
            },
          );

          test(
            'when Ruddr\'s `/compact` goes in, and its question shows with no option that waits, over "Error during compaction: You\'ve hit your 5-hour limit", hc saying it is blocked, '
            'then it holds its usage limit, and its row reads no stop.',
            () async {
              final agent = await world.chatOn('Second', 's219-no-wait');
              await world.chats.resume.compactor.compact(agent.chatId);
              await until(
                () => world.chats.typedInto(agent.agentId).contains('/compact'),
                what: 'its /compact',
              );

              world.chats.chats.terminals.screens[agent.agentId] =
                  claudeLimitScreen(
                    [stopAndWait, upgradePlan],
                    said:
                        '  ⎿  Error during compaction: You\'ve hit your '
                        '5-hour limit',
                  );
              await world.chats.status(agent.agentId, 'blocked');
              await until(
                () =>
                    world.chats.interruptionOf(agent.chatId) != null ||
                    world.chats.chats.list.rowOf(agent.chatId)?.stopped != null,
                what: 'its limit or a stop',
              );

              expect(
                [
                  world.chats.interruptionOf(agent.chatId)?.cause,
                  world.chats.chats.list.rowOf(agent.chatId)?.stopped,
                ],
                [InterruptionCause.usageLimit, null],
              );
            },
          );

          test(
            'when its turn stops on Second\'s week, Main having room, its question on its screen, and the look\'s first read of it comes back only as hc says it is blocked, '
            'then its wait option\'s key is pressed before its process is stopped for its move.',
            () async {
              final agent = await world.chatOn('Second', 's219-move-answer');
              final terminals = world.chats.chats.terminals;
              final core = world.machine.core;
              terminals.screens[agent.agentId] = claudeLimitScreen(
                [stopAndWait, waitHere],
                said: '● You\'ve hit your weekly limit · resets Sunday',
              );
              terminals.onKeys = (terminal, keys) {
                if (terminal == agent.agentId) {
                  terminals.screens[terminal] = claudeHeldScreen();
                }
              };
              final firstRead = Completer<void>();
              final readBack = Completer<void>();
              addTearDown(() {
                if (!readBack.isCompleted) readBack.complete();
              });
              terminals.answeringRead = (terminal) async {
                if (terminal != agent.agentId || firstRead.isCompleted) return;
                firstRead.complete();
                await readBack.future;
              };
              final answers = core.onCall;
              core.onCall = (method, params) {
                // A process stopped while the read waits lets it go, as the
                // move would.
                if (method == 'terminal.kill' &&
                    params['terminal'] == agent.agentId &&
                    !readBack.isCompleted) {
                  readBack.complete();
                }
                return answers(method, params);
              };

              await world.chats.writes(agent.path, [
                claudeApiError(
                  'limit',
                  'You\'ve hit your weekly limit · resets Sunday',
                  at,
                  error: 'rate_limit',
                  apiError: 'usage_limit_reached',
                  resetsAt: DateTime.utc(2026, 11, 29, 4),
                  rateLimitType: 'seven_day',
                ),
              ]);
              await firstRead.future;
              await world.chats.status(agent.agentId, 'blocked');
              if (!readBack.isCompleted) readBack.complete();
              await until(
                () => core.calls.any(
                  (call) =>
                      call.$1 == 'terminal.kill' &&
                      call.$2['terminal'] == agent.agentId,
                ),
                what: 'its process stopped',
              );

              expect(
                [
                  for (final (method, params) in core.calls)
                    if ((method == 'terminal.keys' ||
                            method == 'terminal.kill') &&
                        params['terminal'] == agent.agentId)
                      method,
                ],
                ['terminal.keys', 'terminal.kill'],
              );
            },
          );

          test(
            'when its question shows first, naming no window, the server starts again, and its five hours\' line then comes twice, dated after its question showed, '
            'then one report of its limit remains, corrected to its line\'s five hours.',
            () async {
              final agent = await world.chatOn('Second', 's219-menu-restart');
              final terminals = world.chats.chats.terminals;
              terminals.onKeys = (terminal, keys) {
                if (terminal == agent.agentId) {
                  terminals.screens[terminal] = claudeHeldScreen();
                }
              };
              terminals.screens[agent.agentId] = claudeLimitScreen([
                stopAndWait,
                waitHere,
              ]);
              await world.chats.status(agent.agentId, 'blocked');
              await until(
                () => world.chats.interruptionOf(agent.chatId) != null,
                what: 'its limit from its question',
              );
              await world.chats.close();
              await world.restartChats();
              final corrections = <ChatItem>[];
              final watch = world.chats.chats.agents.liveLines
                  .where((live) => live.chatId == agent.chatId)
                  .listen((live) => corrections.add(live.line));
              addTearDown(watch.cancel);

              final line = claudeApiError(
                'limit',
                'You\'ve hit your session limit · resets 2pm',
                at.add(const Duration(seconds: 30)),
                error: 'rate_limit',
                apiError: 'usage_limit_reached',
                resetsAt: fiveHoursBack,
                rateLimitType: 'five_hour',
              );
              await world.chats.writes(agent.path, [line, line]);
              await until(
                () =>
                    corrections
                        .where((item) => item.kind == ChatItemKind.limitReached)
                        .length ==
                    2,
                what: 'its line read twice',
              );
              final reports = await SubscriptionLimit.db.find(
                builder.build(),
                where: (t) => t.chatId.equals(agent.chatId),
              );

              expect(
                [
                  for (final report in reports) (report.window, report.until),
                ],
                [(UsageWindowKind.fiveHours, fiveHoursBack)],
              );
            },
          );

          test(
            'when its question shows first, naming no window, then its five hours\' line comes, '
            'then a watcher of its run holds one limit line for it, naming its five hours.',
            () async {
              final agent = await world.chatOn('Second', 's219-one-line');
              final events = <ChatEvent>[];
              final watch = world.chats.chats.streams
                  .watch(agent.chatId)
                  .listen(events.add);
              addTearDown(watch.cancel);
              final terminals = world.chats.chats.terminals;
              terminals.onKeys = (terminal, keys) {
                if (terminal == agent.agentId) {
                  terminals.screens[terminal] = claudeHeldScreen();
                }
              };
              terminals.screens[agent.agentId] = claudeLimitScreen([
                stopAndWait,
                waitHere,
              ]);
              // The limit lines a watcher of its run holds now, each as it
              // was last told, by id.
              Map<String, ChatItem> held() {
                final held = <String, ChatItem>{};
                for (final event in events) {
                  for (final id in event.removedIds ?? const <String>[]) {
                    held.remove(id);
                  }
                  for (final item in event.items ?? const <ChatItem>[]) {
                    if (item.kind == ChatItemKind.limitReached) {
                      held[item.id] = item;
                    }
                  }
                }
                return held;
              }

              await world.chats.status(agent.agentId, 'blocked');
              await until(
                () => held().isNotEmpty,
                what: 'its limit line from its question',
              );
              final question = held().keys.single;

              await world.chats.writes(agent.path, [fiveHoursLine('limit')]);
              await until(
                () =>
                    !held().containsKey(question) &&
                    events.any(
                      (event) =>
                          event.items?.any(
                            (item) =>
                                item.kind == ChatItemKind.limitReached &&
                                item.subscriptionLine?.window ==
                                    UsageWindowKind.fiveHours,
                          ) ??
                          false,
                    ),
                what: 'its line\'s window, in its question\'s line\'s place',
              );

              expect(
                [
                  for (final line in held().values)
                    line.subscriptionLine?.window,
                ],
                [UsageWindowKind.fiveHours],
              );
            },
          );
        },
      );

      group(
        'Given Main with a five-hour window of its own, and a Claude chat on Second whose hc said error before any line told why, its row reading the error, as at 06:07,',
        () {
          late LimitWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await LimitWorld.start(
              builder,
              clock: FakeClock(at),
              main: bothWithRoom,
              others: {'Second': bothWithRoom},
            );
            agent = await world.chatOn('Second', 's219-runs-again');
            await world.chats.status(agent.agentId, 'error');
            await until(
              () =>
                  world.chats.chats.list.rowOf(agent.chatId)?.stopped ==
                  AgentStop.error,
              what: 'its error',
            );
          });

          group(
            'when it runs again, a turn of yours in its terminal, its coordinator\'s compaction asked as it runs, and its turn ends,',
            () {
              late List<String> typedInTurn;
              late AgentStop? stopAfter;

              setUpAll(() async {
                final turnAt = at.add(const Duration(minutes: 5));
                world.clock.moveTo(turnAt);
                await world.chats.status(agent.agentId, 'working');
                await world.chats.writes(agent.path, [
                  claudePrompt('prompt', 'Go on.', turnAt),
                ]);
                await world.chats.chats.agents.until(
                  agent.chatId,
                  (record) => record.atWork,
                );
                await world.chats.resume.compactor.compactMember(
                  agent.chatId,
                );
                await world.chats.writes(agent.path, [
                  claudeReply('reply', 'Done.', turnAt, tokens: 2000),
                ]);
                typedInTurn = [...world.chats.typedInto(agent.agentId)];
                await world.chats.writes(agent.path, [
                  claudeTurnEnd('end', turnAt),
                ]);
                await world.chats.status(agent.agentId, 'idle');
                await until(
                  () =>
                      world.chats.typedInto(agent.agentId).contains('/compact'),
                  what: 'its /compact',
                );
                stopAfter = world.chats.chats.list.rowOf(agent.chatId)?.stopped;
              });

              test('then its row reads no stop.', () {
                expect(stopAfter, isNull);
              });

              test(
                'then its coordinator\'s `/compact` goes in at its turn\'s end, and not before.',
                () {
                  expect(
                    [typedInTurn, world.chats.typedInto(agent.agentId)],
                    [
                      <String>[],
                      ['/compact'],
                    ],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
