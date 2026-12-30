import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/fake_accounts.dart';
import '../machine/support/given_accounts.dart';
import '../machine/support/machine_world.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd, codexPrompt;
import 'support/fake_clock.dart';
import 'support/limit_screens.dart';
import 'support/limit_world.dart';
import 'support/resume_world.dart';
import 'support/watched_thread.dart';

typedef _Agent = ({String agentId, int chatId, String path});

/// A line of a chat as these tests read it: its kind, the words of a message,
/// and when a limit resets or its wait resumes.
typedef _Line = (ChatItemKind, String?, DateTime?);

/// A usage limit is one in its chat (S855; subscriptions.md, The switch, at
/// the limit), from its first refusal to its reset, a switch or your word: its
/// line, and when its agent resumes, are the server's alone, the same in the
/// chat that's open as it comes, in one opened again, and on its row.
void main() {
  final at = DateTime.utc(2026, 11, 27, 9);
  final fiveHoursBack = DateTime.utc(2026, 11, 27, 14);
  final secondWeekBack = DateTime.utc(2026, 11, 29, 4);
  final mainWeekBack = DateTime.utc(2026, 11, 30, 14);

  final secondWithRoom = [
    fiveHoursWindow(used: 30, resetsAt: fiveHoursBack),
    weekWindow(used: 20, resetsAt: secondWeekBack),
  ];

  DateTime after(int minutes) => at.add(Duration(minutes: minutes));

  _Line lineOf(ChatItem item) => (
    item.kind,
    switch (item.kind) {
      ChatItemKind.fromAgent ||
      ChatItemKind.userText ||
      ChatItemKind.assistantText => item.text,
      _ => null,
    },
    item.subscriptionLine?.resetsAt ?? item.subscriptionLine?.goesOnAt,
  );

  _Line limitUntil(DateTime? reset) => (ChatItemKind.limitReached, null, reset);
  _Line waitUntil(DateTime minute) => (ChatItemKind.limitWait, null, minute);
  _Line mail(String words) => (ChatItemKind.fromAgent, words, null);

  /// [world]'s chat of [agent] as its newest page draws it, as one that's
  /// opened again.
  Future<List<_Line>> openedAgain(LimitWorld world, _Agent agent) async {
    final page = await world.chats.chats.transcripts.page(agent.chatId);
    return page.items.map(lineOf).toList();
  }

  DateTime? resumesOnRow(LimitWorld world, _Agent agent) =>
      world.chats.chats.list.rowOf(agent.chatId)?.interruption?.resumesAt;

  /// [prompt], a line that went into [agent] at [at], and the turn it starts
  /// refused by its usage limit, its error the line [id], which names
  /// [resetsAt] and the window [rateLimitType].
  Future<void> refused(
    LimitWorld world,
    _Agent agent,
    String prompt, {
    required String id,
    required DateTime at,
    required DateTime? resetsAt,
    required String? rateLimitType,
  }) async {
    world.clock.moveTo(at);
    await world.chats.status(agent.agentId, 'working');
    await world.chats.writes(agent.path, [prompt]);
    await world.limitOf(
      agent,
      id: id,
      at: at,
      resetsAt: resetsAt,
      rateLimitType: rateLimitType,
    );
    await world.chats.readThrough(agent.chatId, agent.path);
  }

  /// [words] of another agent coming to [agent] at [at], refused as [refused].
  Future<void> mailRefused(
    LimitWorld world,
    _Agent agent,
    String words, {
    required DateTime at,
    required DateTime? resetsAt,
    required String? rateLimitType,
  }) => refused(
    world,
    agent,
    claudePrompt('mail-$words', '<hc from="t9 helper">$words</hc>', at),
    id: 'limit-$words',
    at: at,
    resetsAt: resetsAt,
    rateLimitType: rateLimitType,
  );

  withServerpod(
    'A usage limit, one in its chat',
    (builder, _) {
      /// A Claude chat of [session] on Second, whose turn stopped on its usage
      /// limit at 09:00, which named [resetsAt] and the window
      /// [rateLimitType], and waits, as Main's week is all used; and an app
      /// that has it open since.
      Future<({LimitWorld world, _Agent agent, WatchedThread thread})> waiting(
        String session, {
        required DateTime? resetsAt,
        required String? rateLimitType,
      }) async {
        final world = await LimitWorld.start(
          builder,
          clock: FakeClock(at),
          main: [weekWindow(used: 100, resetsAt: mainWeekBack)],
          others: {'Second': secondWithRoom},
        );
        final agent = await world.chatOn('Second', session);
        final thread = await WatchedThread.open(
          world.chats.chats,
          agent.chatId,
        );
        await world.limitOf(
          agent,
          id: 'limit',
          at: at,
          resetsAt: resetsAt,
          rateLimitType: rateLimitType,
        );
        await until(
          () => thread.lines.any((line) => line.kind == ChatItemKind.limitWait),
          what: 'its wait\'s line',
        );
        return (world: world, agent: agent, thread: thread);
      }

      group(
        'Given a Claude chat open in an app, waiting on Second since 09:00 for its five hours, which reset at 14:00,',
        () {
          group(
            'when fourteen messages of other agents come from 09:05 on, each turn refused by the same limit, and the server starts again,',
            () {
              final expected = [
                limitUntil(fiveHoursBack),
                waitUntil(fiveHoursBack.add(const Duration(minutes: 1))),
                for (var n = 1; n <= 14; n++) mail('Mail $n'),
              ];
              late List<_Line> live;
              late List<_Line> again;
              late List<_Line> restarted;

              setUpAll(() async {
                final (:world, :agent, :thread) = await waiting(
                  's855-mails',
                  resetsAt: fiveHoursBack,
                  rateLimitType: 'five_hour',
                );
                for (var n = 1; n <= 14; n++) {
                  await mailRefused(
                    world,
                    agent,
                    'Mail $n',
                    at: after(5 * n),
                    resetsAt: fiveHoursBack,
                    rateLimitType: 'five_hour',
                  );
                }
                await until(
                  () => thread.lines.any((line) => line.text == 'Mail 14'),
                  what: 'the last message in the open chat',
                );
                live = thread.lines.map(lineOf).toList();
                again = await openedAgain(world, agent);
                await world.chats.close();
                await world.restartChats();
                await until(
                  () => world.chats.chats.agents.chat(agent.chatId) != null,
                  what: 'its chat, read back',
                );
                restarted = await openedAgain(world, agent);
              });

              test(
                'then the open chat holds the limit\'s line, its wait\'s, and the fourteen messages.',
                () {
                  expect(live, expected);
                },
              );

              test('then the chat opened again holds the same.', () {
                expect(again, expected);
              });

              test('then it holds the same after the restart.', () {
                expect(restarted, expected);
              });
            },
          );

          group(
            'when a message comes at 09:05, its turn refused by the same five hours, which reset at 15:00 now,',
            () {
              final minute = DateTime.utc(2026, 11, 27, 15, 1);
              final expected = [
                limitUntil(DateTime.utc(2026, 11, 27, 15)),
                waitUntil(minute),
                mail('One'),
              ];
              late List<_Line> live;
              late List<_Line> again;
              late DateTime? row;

              setUpAll(() async {
                final (:world, :agent, :thread) = await waiting(
                  's855-moved',
                  resetsAt: fiveHoursBack,
                  rateLimitType: 'five_hour',
                );
                await mailRefused(
                  world,
                  agent,
                  'One',
                  at: after(5),
                  resetsAt: DateTime.utc(2026, 11, 27, 15),
                  rateLimitType: 'five_hour',
                );
                await until(
                  () => thread.lines.map(lineOf).contains(waitUntil(minute)),
                  what: 'the wait\'s new minute in the open chat',
                );
                live = thread.lines.map(lineOf).toList();
                again = await openedAgain(world, agent);
                row = resumesOnRow(world, agent);
              });

              test(
                'then the open chat\'s two lines say 15:00 and 15:01, and no other came.',
                () {
                  expect(live, expected);
                },
              );

              test('then the chat opened again holds the same.', () {
                expect(again, expected);
              });

              test('then its row says it resumes at 15:01 too.', () {
                expect(row, minute);
              });
            },
          );

          group(
            'when Second\'s week, out until Nov 29 too, and those five hours refuse the messages of other agents in turn, from 09:05 to 09:20,',
            () {
              final expected = [
                limitUntil(fiveHoursBack),
                waitUntil(fiveHoursBack.add(const Duration(minutes: 1))),
                mail('One'),
                limitUntil(secondWeekBack),
                waitUntil(secondWeekBack.add(const Duration(minutes: 1))),
                mail('Two'),
                mail('Three'),
                mail('Four'),
              ];
              late List<_Line> live;
              late List<_Line> again;

              setUpAll(() async {
                final (:world, :agent, :thread) = await waiting(
                  's855-in-turn',
                  resetsAt: fiveHoursBack,
                  rateLimitType: 'five_hour',
                );
                await mailRefused(
                  world,
                  agent,
                  'One',
                  at: after(5),
                  resetsAt: secondWeekBack,
                  rateLimitType: 'seven_day',
                );
                await mailRefused(
                  world,
                  agent,
                  'Two',
                  at: after(10),
                  resetsAt: fiveHoursBack,
                  rateLimitType: 'five_hour',
                );
                await mailRefused(
                  world,
                  agent,
                  'Three',
                  at: after(15),
                  resetsAt: secondWeekBack,
                  rateLimitType: 'seven_day',
                );
                await mailRefused(
                  world,
                  agent,
                  'Four',
                  at: after(20),
                  resetsAt: fiveHoursBack,
                  rateLimitType: 'five_hour',
                );
                await until(
                  () => thread.lines.any((line) => line.text == 'Four'),
                  what: 'the last message in the open chat',
                );
                live = thread.lines.map(lineOf).toList();
                again = await openedAgain(world, agent);
              });

              test(
                'then the open chat says each of the two limits once, with its wait.',
                () {
                  expect(live, expected);
                },
              );

              test('then the chat opened again holds the same.', () {
                expect(again, expected);
              });
            },
          );

          test(
            'when your "Any news?" goes in at 09:05, refused by the same limit, '
            'then what refused it is said after it, in the open chat and in the one opened again.',
            () async {
              final (:world, :agent, :thread) = await waiting(
                's855-yours',
                resetsAt: fiveHoursBack,
                rateLimitType: 'five_hour',
              );
              final minute = fiveHoursBack.add(const Duration(minutes: 1));
              final expected = [
                limitUntil(fiveHoursBack),
                waitUntil(minute),
                (ChatItemKind.userText, 'Any news?', null),
                limitUntil(fiveHoursBack),
                waitUntil(minute),
              ];

              await refused(
                world,
                agent,
                claudePrompt('yours', 'Any news?', after(5)),
                id: 'limit-yours',
                at: after(5),
                resetsAt: fiveHoursBack,
                rateLimitType: 'five_hour',
              );
              await until(
                () => thread.lines.length >= expected.length,
                what: 'its limit\'s lines in the open chat',
              );

              expect(
                (
                  live: thread.lines.map(lineOf).join('\n'),
                  again: (await openedAgain(world, agent)).join('\n'),
                ),
                (live: expected.join('\n'), again: expected.join('\n')),
              );
            },
          );

          group(
            'when you resume it at 10:00, and the same limit refuses it,',
            () {
              late DateTime? going;
              late List<_Line> live;
              late List<_Line> again;
              late DateTime? row;

              setUpAll(() async {
                final (:world, :agent, :thread) = await waiting(
                  's855-resumed',
                  resetsAt: fiveHoursBack,
                  rateLimitType: 'five_hour',
                );
                world.clock.moveTo(after(60));
                await world.chats.resume.resumeNow(agent.chatId);
                await until(
                  () =>
                      world.chats.typedInto(agent.agentId).contains(resumeNote),
                  what: 'its resume',
                );
                going = resumesOnRow(world, agent);
                await refused(
                  world,
                  agent,
                  claudePrompt('resume', resumeNote, after(60)),
                  id: 'limit-resumed',
                  at: after(60),
                  resetsAt: fiveHoursBack,
                  rateLimitType: 'five_hour',
                );
                List<_Line> limits(Iterable<ChatItem> lines) => [
                  for (final line in lines)
                    if (line.subscriptionLine != null) lineOf(line),
                ];
                await until(
                  () => limits(thread.lines).length >= 4,
                  what: 'its limit\'s lines in the open chat',
                );
                live = limits(thread.lines);
                final page = await world.chats.chats.transcripts.page(
                  agent.chatId,
                );
                again = limits(page.items);
                row = resumesOnRow(world, agent);
              });

              final expected = [
                limitUntil(fiveHoursBack),
                waitUntil(after(60)),
                limitUntil(fiveHoursBack),
                waitUntil(fiveHoursBack.add(const Duration(minutes: 1))),
              ];

              test(
                'then its row said 10:00 as it went in, the minute you resumed it.',
                () {
                  expect(going, after(60));
                },
              );

              test(
                'then the open chat says the limit again, and its wait until 14:01.',
                () {
                  expect(live, expected);
                },
              );

              test('then the chat opened again holds the same lines.', () {
                expect(again, expected);
              });

              test('then its row says it resumes at 14:01.', () {
                expect(row, DateTime.utc(2026, 11, 27, 14, 1));
              });
            },
          );

          test(
            'when an app from before S855 reads its row, '
            'then it finds the times it reads the minute from, Ruddr\'s try at 14:01 past the reset at 14:00, and that minute is the one the row says.',
            () async {
              final (:world, :agent, thread: _) = await waiting(
                's855-older-app',
                resetsAt: fiveHoursBack,
                rateLimitType: 'five_hour',
              );

              final read = world.chats.chats.list
                  .rowOf(agent.chatId)!
                  .interruption!;

              final minute = DateTime.utc(2026, 11, 27, 14, 1);
              expect(
                (read.goesOnAt, read.nextTryAt, read.resumesAt),
                (fiveHoursBack, minute, minute),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat open in an app, waiting on Second since 09:00 on a usage limit that named neither its window nor its reset,',
        () {
          group(
            'when messages of other agents come at 09:05 and 09:10, each refused so, and so is Ruddr\'s own try,',
            () {
              late List<_Line> live;
              late List<_Line> again;
              late DateTime tried;
              late DateTime? row;

              setUpAll(() async {
                final (:world, :agent, :thread) = await waiting(
                  's855-unknown',
                  resetsAt: null,
                  rateLimitType: null,
                );
                for (final (words, minutes) in [('One', 5), ('Two', 10)]) {
                  await mailRefused(
                    world,
                    agent,
                    words,
                    at: after(minutes),
                    resetsAt: null,
                    rateLimitType: null,
                  );
                }
                tried = resumesOnRow(world, agent)!;
                world.clock.moveTo(tried);
                await until(
                  () =>
                      world.chats.typedInto(agent.agentId).contains(resumeNote),
                  what: 'Ruddr\'s try',
                );
                await refused(
                  world,
                  agent,
                  claudePrompt('try', resumeNote, tried),
                  id: 'limit-tried',
                  at: tried,
                  resetsAt: null,
                  rateLimitType: null,
                );
                row = resumesOnRow(world, agent);
                await until(
                  () => thread.lines.any(
                    (line) => line.subscriptionLine?.goesOnAt == row,
                  ),
                  what: 'the wait\'s new minute in the open chat',
                );
                List<_Line> drawn(Iterable<ChatItem> lines) => [
                  for (final line in lines)
                    if (line.ruddrResume != true) lineOf(line),
                ];
                live = drawn(thread.lines);
                final page = await world.chats.chats.transcripts.page(
                  agent.chatId,
                );
                again = drawn(page.items);
              });

              test(
                'then the open chat holds the limit\'s line and its wait\'s once, that one the minute its row says, and the messages.',
                () {
                  expect(live, [
                    limitUntil(null),
                    waitUntil(row!),
                    mail('One'),
                    mail('Two'),
                  ]);
                },
              );

              test('then the chat opened again holds the same.', () {
                expect(again, live);
              });

              test(
                'then its row says a minute after the try it was refused at.',
                () {
                  expect(row!.isAfter(tried), isTrue);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat open in an app, on Second, whose five hours reset at 14:00, its screen asking at 400 microseconds past 09:00 what to do at its session limit, before any line of it,',
        () {
          group(
            'when a message of another agent comes at 09:05, refused by the same five hours,',
            () {
              final expected = [
                limitUntil(fiveHoursBack),
                waitUntil(fiveHoursBack.add(const Duration(minutes: 1))),
                mail('One'),
              ];
              late List<_Line> live;
              late List<_Line> again;

              setUpAll(() async {
                final world = await LimitWorld.start(
                  builder,
                  clock: FakeClock(at.add(const Duration(microseconds: 400))),
                  main: [weekWindow(used: 100, resetsAt: mainWeekBack)],
                  others: {'Second': secondWithRoom},
                );
                final agent = await world.chatOn('Second', 's855-question');
                final thread = await WatchedThread.open(
                  world.chats.chats,
                  agent.chatId,
                );
                world.chats.chats.terminals.screens[agent.agentId] =
                    claudeLimitScreen([
                      stopAndWait,
                      upgradePlan,
                    ], said: '● You\'ve hit your session limit · resets 2pm');
                await world.chats.status(agent.agentId, 'blocked');
                await until(
                  () => thread.lines.any(
                    (line) => line.kind == ChatItemKind.limitWait,
                  ),
                  what: 'its limit, from its question',
                );

                await mailRefused(
                  world,
                  agent,
                  'One',
                  at: after(5),
                  resetsAt: fiveHoursBack,
                  rateLimitType: 'five_hour',
                );
                await until(
                  () => thread.lines.any((line) => line.text == 'One'),
                  what: 'the message in the open chat',
                );
                live = thread.lines.map(lineOf).toList();
                again = await openedAgain(world, agent);
              });

              test('then the open chat says the limit and its wait once.', () {
                expect(live, expected);
              });

              test('then the chat opened again holds the same.', () {
                expect(again, expected);
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat open in an app, on Main, whose week runs out at 09:00, and Second with room,',
        () {
          group(
            'when it moves to Second, and at 10:00 Second\'s five hours run out, until 14:00,',
            () {
              late List<_Line> live;
              late List<_Line> again;

              setUpAll(() async {
                final world = await LimitWorld.start(
                  builder,
                  clock: FakeClock(at),
                  main: [weekWindow(used: 100, resetsAt: mainWeekBack)],
                  others: {'Second': secondWithRoom},
                );
                final agent = await world.chatOn('Main', 's855-moves');
                final thread = await WatchedThread.open(
                  world.chats.chats,
                  agent.chatId,
                );
                await world.limitOf(
                  agent,
                  id: 'week',
                  at: at,
                  resetsAt: mainWeekBack,
                  rateLimitType: 'seven_day',
                );
                await world.movedBy(agent.chatId, launches: 2);
                final moved = (
                  agentId: world.chats.latestTerminalOf(agent.chatId),
                  chatId: agent.chatId,
                  path: agent.path,
                );
                await world.chats.chats.labelSession(
                  moved.agentId,
                  sessionId: 's855-moves',
                  path: moved.path,
                  source: 'resume',
                );
                await world.chats.chats.holdsTranscript(
                  moved.chatId,
                  moved.path,
                );
                await mailRefused(
                  world,
                  moved,
                  'One',
                  at: after(60),
                  resetsAt: fiveHoursBack,
                  rateLimitType: 'five_hour',
                );
                List<_Line> limits(Iterable<ChatItem> lines) => [
                  for (final line in lines)
                    if (line.subscriptionLine != null) lineOf(line),
                ];
                await until(
                  () => thread.lines.any(
                    (line) => line.kind == ChatItemKind.limitWait,
                  ),
                  what: 'its wait on Second in the open chat',
                );
                live = limits(thread.lines);
                final page = await world.chats.chats.transcripts.page(
                  agent.chatId,
                );
                again = limits(page.items);
              });

              test(
                'then the open chat holds Main\'s limit, the switch, and Second\'s limit with its wait.',
                () {
                  expect(live, [
                    limitUntil(mainWeekBack),
                    (ChatItemKind.switchedSubscription, null, null),
                    limitUntil(fiveHoursBack),
                    waitUntil(fiveHoursBack.add(const Duration(minutes: 1))),
                  ]);
                },
              );

              test('then the chat opened again holds the same lines.', () {
                expect(again, live);
              });
            },
          );
        },
      );

      group(
        'Given a Codex chat open in an app, its week all used until Dec 10 at 04:50 as its account reads, and its usage limit, which names no window and no reset, met at 09:00 on Dec 8,',
        () {
          group(
            'when its account reads that week\'s reset at 06:00 since, and a message of another agent comes at 09:30, refused too,',
            () {
              final minute = DateTime.utc(2026, 12, 10, 6, 1);
              final expected = [
                limitUntil(DateTime.utc(2026, 12, 10, 6)),
                waitUntil(minute),
              ];
              late List<_Line> live;
              late List<_Line> again;
              late DateTime? row;

              setUpAll(() async {
                Map<String, Object?> weekUsedUntil(DateTime resetsAt) => {
                  'primary': codexWindow(
                    used: 100,
                    minutes: 10080,
                    resetsAt: resetsAt,
                  ),
                };
                List<_Line> limits(Iterable<ChatItem> lines) => [
                  for (final line in lines)
                    if (line.subscriptionLine != null) lineOf(line),
                ];
                final clock = FakeClock(DateTime.utc(2026, 12, 8, 9));
                final accounts = await FakeAccounts.start();
                await accounts.codexHolds(
                  rateLimits: weekUsedUntil(DateTime.utc(2026, 12, 10, 4, 50)),
                  resetsLeft: 0,
                );
                final machine = await MachineWorld.start(
                  accounts: ProviderAccounts(
                    reads: {AgentKind.codex: accounts.codex},
                    now: clock.now,
                  ),
                  accountsEvery: const Duration(hours: 1),
                  now: clock.now,
                );
                final world = await ResumeWorld.start(
                  builder,
                  clock: clock,
                  rooms: machine.machine,
                );
                await machine.machine.readProviders();
                final agent = await world.idleAgent(
                  's855-codex',
                  kind: AgentKind.codex,
                );
                final thread = await WatchedThread.open(
                  world.chats,
                  agent.chatId,
                );
                await world.writes(agent.path, [
                  codexFailedEnd(clock.now(), 'usage_limit_exceeded'),
                ]);
                await until(
                  () => limits(thread.lines).length == 2,
                  what: 'its limit\'s two lines',
                );

                await accounts.codexHolds(
                  rateLimits: weekUsedUntil(DateTime.utc(2026, 12, 10, 6)),
                  resetsLeft: 0,
                );
                await machine.machine.readProviders();
                final refusedAt = DateTime.utc(2026, 12, 8, 9, 30);
                clock.moveTo(refusedAt);
                await world.status(agent.agentId, 'working');
                await world.writes(agent.path, [
                  codexPrompt(
                    'mail',
                    '<hc from="t9 helper">One</hc>',
                    refusedAt,
                  ),
                  codexFailedEnd(refusedAt, 'usage_limit_exceeded'),
                ]);
                await until(
                  () => world.interruptionOf(agent.chatId)?.lastAt == refusedAt,
                  what: 'its second refusal',
                );
                await until(
                  () => limits(thread.lines).contains(waitUntil(minute)),
                  what: 'the wait\'s new minute in the open chat',
                );
                live = limits(thread.lines);
                final page = await world.chats.transcripts.page(agent.chatId);
                again = limits(page.items);
                row = world.chats.list
                    .rowOf(agent.chatId)
                    ?.interruption
                    ?.resumesAt;
              });

              test(
                'then the open chat\'s two lines say 06:00 and 06:01, and no other came.',
                () {
                  expect(live, expected);
                },
              );

              test('then the chat opened again holds the same lines.', () {
                expect(again, expected);
              });

              test('then its row says it resumes at 06:01 too.', () {
                expect(row, minute);
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat open in an app, which waits for you since 15:00, six hours after it lost its connection,',
        () {
          group(
            'when your "Any news?" at 15:10 meets its usage limit, until 19:30, and so does a message of another agent at 15:20,',
            () {
              final expected = [
                (ChatItemKind.limitReached, DateTime.utc(2026, 11, 27, 19, 30)),
              ];
              late List<(ChatItemKind, DateTime?)> live;
              late List<(ChatItemKind, DateTime?)> again;
              late DateTime? waitsSince;

              setUpAll(() async {
                final world = await ResumeWorld.start(
                  builder,
                  clock: FakeClock(at),
                );
                final agent = await world.idleAgent('s855-waits-for-you');
                final thread = await WatchedThread.open(
                  world.chats,
                  agent.chatId,
                );
                String lost(String id, DateTime at) => claudeApiError(
                  id,
                  'API Error: Connection refused',
                  at,
                  error: 'server_error',
                  apiError: 'connection_failed',
                );
                await world.writes(agent.path, [lost('lost', at)]);
                await world.status(agent.agentId, 'error');
                await until(
                  () => world.interruptionOf(agent.chatId) != null,
                  what: 'its lost connection',
                );
                final gaveUp = DateTime.utc(2026, 11, 27, 15);
                for (var tries = 1; ; tries++) {
                  final next = world.interruptionOf(agent.chatId)!.nextTryAt!;
                  if (!next.isBefore(gaveUp)) break;
                  world.clock.moveTo(next);
                  await until(
                    () => world.typedInto(agent.agentId).length == tries,
                    what: 'try $tries',
                  );
                  await world.writes(agent.path, [
                    claudePrompt('try-$tries', resumeNote, next),
                    lost('lost-$tries', next),
                  ]);
                  await until(
                    () => world.interruptionOf(agent.chatId)?.lastAt == next,
                    what: 'try $tries lost',
                  );
                }
                world.clock.moveTo(gaveUp);
                await until(
                  () =>
                      world.interruptionOf(agent.chatId)?.waitsForYouSince !=
                      null,
                  what: 'its wait for you',
                );

                Future<void> meetsLimit(
                  String id,
                  String words,
                  DateTime at,
                ) async {
                  world.clock.moveTo(at);
                  await world.writes(agent.path, [
                    claudePrompt(id, words, at),
                    claudeApiError(
                      'limit-$id',
                      'You\'ve hit your limit · resets 7:30pm',
                      at,
                      error: 'rate_limit',
                      apiError: 'usage_limit_reached',
                      resetsAt: DateTime.utc(2026, 11, 27, 19, 30),
                      rateLimitType: 'five_hour',
                    ),
                  ]);
                  await until(
                    () => world.interruptionOf(agent.chatId)?.lastAt == at,
                    what: 'its limit, met on $id',
                  );
                }

                await meetsLimit(
                  'yours',
                  'Any news?',
                  DateTime.utc(2026, 11, 27, 15, 10),
                );
                await meetsLimit(
                  'mail',
                  '<hc from="t9 helper">One</hc>',
                  DateTime.utc(2026, 11, 27, 15, 20),
                );
                await until(
                  () => thread.lines.any((line) => line.text == 'One'),
                  what: 'the last message in the open chat',
                );
                List<(ChatItemKind, DateTime?)> limits(
                  Iterable<ChatItem> lines,
                ) => [
                  for (final line in lines)
                    if (line.subscriptionLine != null ||
                        line.failureCause == InterruptionCause.usageLimit)
                      (line.kind, line.subscriptionLine?.resetsAt),
                ];
                live = limits(thread.lines);
                final page = await world.chats.transcripts.page(agent.chatId);
                again = limits(page.items);
                waitsSince = world
                    .interruptionOf(agent.chatId)
                    ?.waitsForYouSince;
              });

              test(
                'then the open chat says the limit once, under your message.',
                () {
                  expect(live, expected);
                },
              );

              test('then the chat opened again holds the same.', () {
                expect(again, expected);
              });

              test('then it waits for you still.', () {
                expect(waitsSince, isNotNull);
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat at rest open in an app, a line of a skill that changed all that began its turn, which nobody asked anything in,',
        () {
          group('when its usage limit refuses that turn,', () {
            late List<(ChatItemKind, bool)> live;
            late List<(ChatItemKind, bool)> again;

            setUpAll(() async {
              final world = await LimitWorld.start(
                builder,
                clock: FakeClock(at),
                main: [weekWindow(used: 100, resetsAt: mainWeekBack)],
                others: {'Second': secondWithRoom},
              );
              final agent = await world.chatOn('Second', 's855-unasked');
              await world.chats.writes(agent.path, [
                claudePrompt('before', 'Look at the tests.', after(-10)),
                claudeReply('passed', 'They pass.', after(-10), tokens: 9),
                claudeTurnEnd('end', after(-10)),
              ]);
              await world.chats.readThrough(agent.chatId, agent.path);
              final thread = await WatchedThread.open(
                world.chats.chats,
                agent.chatId,
              );
              await world.chats.writes(agent.path, [
                claudePrompt(
                  'changed',
                  '<ruddr-watch>\n'
                      'Ruddr\'s `ruddr:ruddr` skill changed since you loaded it: '
                      'load it again with the Skill tool.\n'
                      '</ruddr-watch>',
                  at,
                ),
                claudeApiError(
                  'limit',
                  'You\'ve hit your limit · resets 2pm',
                  at,
                  error: 'rate_limit',
                  apiError: 'usage_limit_reached',
                  resetsAt: fiveHoursBack,
                  rateLimitType: 'five_hour',
                ),
              ]);
              await world.chats.readThrough(agent.chatId, agent.path);
              List<(ChatItemKind, bool)> drawn(Iterable<ChatItem> lines) => [
                for (final line in lines)
                  (
                    line.kind,
                    line.failureCause == InterruptionCause.usageLimit,
                  ),
              ];
              final page = await world.chats.chats.transcripts.page(
                agent.chatId,
              );
              again = drawn(page.items);
              await until(
                () => thread.lines.length >= again.length,
                what: 'all of it in the open chat',
              );
              live = drawn(thread.lines);
            });

            test(
              'then the open chat says so in Claude\'s own words, as Ruddr has no line for it.',
              () {
                expect(live.where((line) => line.$2), hasLength(1));
              },
            );

            test('then the chat opened again holds the same.', () {
              expect(again, live);
            });
          });
        },
      );

      group(
        'Given a Claude chat waiting on Second since 09:00 for its five hours, which reset at 14:00, a message refused at 09:05, as a server before S855 kept them, its wait\'s line naming the reset,',
        () {
          group('when this server starts,', () {
            late List<_Line> again;
            late DateTime? row;

            setUpAll(() async {
              final (:world, :agent, thread: _) = await waiting(
                's855-from-before',
                resetsAt: fiveHoursBack,
                rateLimitType: 'five_hour',
              );
              await mailRefused(
                world,
                agent,
                'One',
                at: after(5),
                resetsAt: fiveHoursBack,
                rateLimitType: 'five_hour',
              );
              final held = world.chats.interruptionOf(agent.chatId)!;
              await world.chats.close();
              // As that server kept them (mechanics only).
              await world.chats.chats.agents.turnFailed(
                agent.chatId,
                held.copyWith(resumesAt: null),
              );
              final session = builder.build();
              final lines = await ChatSwitch.db.find(
                session,
                where: (t) => t.chatId.equals(agent.chatId),
              );
              await ChatSwitch.db.update(session, [
                for (final line in lines)
                  line.copyWith(
                    limitId: null,
                    goesOnAt: line.waitsFor == null ? null : fiveHoursBack,
                  ),
              ]);

              await world.restartChats();
              await until(
                () => resumesOnRow(world, agent) != null,
                what: 'its wait taken up',
              );
              again = await openedAgain(world, agent);
              row = resumesOnRow(world, agent);
            });

            test(
              'then the chat holds the limit\'s line and its wait\'s once, that one saying 14:01, and the message.',
              () {
                expect(again, [
                  limitUntil(fiveHoursBack),
                  waitUntil(DateTime.utc(2026, 11, 27, 14, 1)),
                  mail('One'),
                ]);
              },
            );

            test('then its row says 14:01.', () {
              expect(row, DateTime.utc(2026, 11, 27, 14, 1));
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
