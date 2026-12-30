import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/decisions/ask_sent.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show resumeNote, routineNote, typedNote;
import 'package:test/test.dart';

import '../decisions/support/asks.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../machine/support/machine_world.dart';
import '../machine/support/subscriptions.dart';
import '../transcripts/image_paths_test.dart' show enqueueLine, png;
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/compaction_world.dart'
    show
        claudeDequeue,
        claudeEnqueue,
        claudeImagePrompt,
        claudePrompt,
        claudeRemove,
        claudeReply,
        claudeTakenMidTurn,
        claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/limit_screens.dart';
import 'support/pick_fixtures.dart' show listing;
import 'support/resume_world.dart';

/// How long Ruddr looks for Claude's limit question at a limit here: a
/// second, as no scenario of this file shows it after its limit, where the
/// server looks 10 s (S447).
const _questionWithin = Duration(seconds: 1);

/// The switch at a limit (S204; subscriptions.md, The switch, at the
/// limit): a Claude chat whose turn its subscription's usage limit stops
/// goes on at once with the first other one that has room, its process
/// restarted on it, its session, model and effort as they ran, then
/// "Continue where you stopped."; its lines say which ran out and where it
/// went. With none left, its limit is tried at its reset, as before.
void main() {
  final limitAt = DateTime.utc(2026, 11, 25, 17);
  final mainReset = DateTime.utc(2026, 11, 27, 9);
  const token = 'sk-ant-oat01-second-made-up';

  /// The `terminal.run`s [world]'s hc was asked for chat [chatId], in
  /// order: argv, environment and labels, as given.
  List<Map<String, Object?>> runsFor(ResumeWorld world, int chatId) => [
    for (final (method, params) in world.chats.core.calls)
      if (method == 'terminal.run' &&
          (params['labels'] as Map?)?['ruddr.chat'] == '$chatId')
        params,
  ];

  /// The terminal [world]'s hc made for chat [chatId]'s latest run.
  String latestTerminalOf(ResumeWorld world, int chatId) => world
      .chats
      .terminals
      .records
      .entries
      .lastWhere(
        (entry) => (entry.value['labels'] as Map)['ruddr.chat'] == '$chatId',
      )
      .key;

  /// Claude's line ending a turn on its usage limit, at [at], resetting at
  /// [resetsAt], as Claude Code 2.1.330 writes it.
  String usageLimit(String id, DateTime at, DateTime resetsAt) =>
      claudeApiError(
        id,
        'You\'ve hit your limit · resets ${resetsAt.toIso8601String()}',
        at,
        error: 'rate_limit',
        apiError: 'usage_limit_reached',
        resetsAt: resetsAt,
      );

  withServerpod(
    'Claude\'s switch at a limit',
    (builder, _) {
      /// An idle Claude chat of [session] on Main, its account reading
      /// [main], and Second kept, which no chat ran on yet, on [clock], at
      /// 17:00 unless given, its images kept in [images] when given: its
      /// world, Second's id and its agent.
      Future<
        ({
          ResumeWorld world,
          int second,
          ({String agentId, int chatId, String path}) agent,
        })
      >
      onMain(
        String session, {
        required List<UsageWindow> main,
        FakeClock? clock,
        ChatImages? images,
      }) async {
        clock ??= FakeClock(limitAt);
        final subscriptions = await keptSubscriptions(builder);
        final second = (await subscriptions.add('Second', token)).id!;
        final machine = await MachineWorld.start(
          now: clock.now,
          subscriptions: subscriptions,
          accounts: GivenAccounts(claude: main, at: () => limitAt),
        );
        await machine.machine.readProviders();
        final world = await ResumeWorld.start(
          builder,
          questionWithin: _questionWithin,
          clock: clock,
          core: machine.core,
          terminals: machine.terminals,
          subscriptions: subscriptions,
          credentials: '${(await scratchFolder()).path}/credentials',
          rooms: machine.machine,
          images: images,
        );
        return (
          world: world,
          second: second,
          agent: await world.idleAgent(session),
        );
      }

      /// Has [agent]'s turn, at work, stop at 17:00 on Main's usage limit as
      /// Claude's limit question holds its queue, then its new process report
      /// in on its session, [session], take its resume and go to work: its
      /// chat's [runs]th run. Returns its terminal (mechanics only).
      Future<String> goneOn(
        ResumeWorld world,
        ({String agentId, int chatId, String path}) agent, {
        required String session,
        int runs = 2,
      }) async {
        world.chats.terminals.status(
          agent.agentId,
          'blocked',
          kind: 'question',
        );
        await world.chats.agents.until(
          agent.chatId,
          (record) => record.liveTerminal?.status == AgentState.blocked,
          timeout: hangAfter,
        );
        await world.writes(agent.path, [
          usageLimit('limit', limitAt, mainReset),
        ]);
        await until(
          () => runsFor(world, agent.chatId).length == runs,
          what: 'the restart\'s run',
        );
        final back = latestTerminalOf(world, agent.chatId);
        await world.chats.labelSession(
          back,
          sessionId: session,
          path: agent.path,
          source: 'resume',
        );
        await until(
          () => world.chats.list.follows(agent.chatId),
          what: 'its tail on its new process',
        );
        await world.status(back, 'idle');
        await until(
          () => world.typedInto(back).contains(resumeNote),
          what: 'the resume note on its new process',
        );
        await world.status(back, 'working');
        return back;
      }

      /// Waits until the [count] messages kept for chat [chatId]'s new process
      /// are typed into it, as its record holds them once hc answers
      /// (mechanics only).
      Future<void> typedAgain(ResumeWorld world, int chatId, int count) =>
          world.chats.agents.until(
            chatId,
            (record) =>
                record.held == 0 &&
                record.liveAsks
                        .where(
                          (it) =>
                              it.what == m.Typing.held &&
                              it.phase == m.AskPhase.typed,
                        )
                        .length ==
                    count,
            timeout: hangAfter,
          );

      /// A Claude chat of [session] at work on Main, a second before 17:00, with
      /// no other subscription to go on with: its world, its images' store, its
      /// clock and its agent.
      Future<
        ({
          ResumeWorld world,
          ChatImages images,
          FakeClock clock,
          ({String agentId, int chatId, String path}) agent,
        })
      >
      onMainAlone(String session) async {
        final clock = FakeClock(limitAt.subtract(const Duration(seconds: 1)));
        final images = ChatImages(
          directory: '${(await scratchFolder()).path}/images',
          now: clock.now,
        );
        final world = await ResumeWorld.start(
          builder,
          questionWithin: _questionWithin,
          clock: clock,
          images: images,
        );
        final agent = await world.idleAgent(session);
        await world.status(agent.agentId, 'working');
        return (world: world, images: images, clock: clock, agent: agent);
      }

      /// Where [images] keeps the one picture that went into [agent] with
      /// [words].
      String pictureIn(
        ResumeWorld world,
        ChatImages images,
        ({String agentId, int chatId, String path}) agent,
        String words,
      ) {
        final typed = world
            .typedInto(agent.agentId)
            .singleWhere((text) => text.startsWith(words));
        return images.pathOf(
          agent.chatId,
          images.readBack(agent.chatId, typed).ids.single,
        );
      }

      /// Has [agent]'s turn stop at 17:00 on its usage limit, and waits until its
      /// chat holds it (mechanics only).
      Future<void> stopsAtLimit(
        ResumeWorld world,
        ({String agentId, int chatId, String path}) agent, {
        required FakeClock clock,
      }) async {
        clock.moveTo(limitAt);
        await world.writes(agent.path, [
          usageLimit('limit', limitAt, mainReset),
        ]);
        await world.status(agent.agentId, 'error');
        await until(
          () => world.interruptionOf(agent.chatId) != null,
          what: 'its interruption',
        );
      }

      /// Has Claude take [taken], all its queue holds, from there at 17:01, and
      /// answer, then rest, and waits until nothing typed waits for its line
      /// (mechanics only).
      Future<void> takesQueue(
        ResumeWorld world,
        ({String agentId, int chatId, String path}) agent,
        List<String> taken, {
        required FakeClock clock,
      }) async {
        final at = limitAt.add(const Duration(minutes: 1));
        clock.moveTo(at);
        await world.status(agent.agentId, 'working');
        await world.writes(agent.path, [
          for (final line in taken) ...[claudeDequeue(at), line],
          claudeReply('answered', 'Done.', at, tokens: 9),
          claudeTurnEnd('answered-end', at),
        ]);
        await world.status(agent.agentId, 'idle');
        await world.chats.agents.until(
          agent.chatId,
          (record) =>
              !(record.liveTerminal?.queued ?? false) &&
              record.liveAsks.every((it) => it.what != m.Typing.message),
          timeout: hangAfter,
        );
      }

      group(
        'Given Second kept, which no chat ran on yet, and a Claude chat on Main, on opus at high effort, whose account reads its week all used until Nov 27 at 09:00,',
        () {
          late ResumeWorld world;
          late int second;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            final clock = FakeClock(limitAt);
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.add('Second', token)).id!;
            final accounts = GivenAccounts(at: () => limitAt);
            final machine = await MachineWorld.start(
              now: clock.now,
              subscriptions: subscriptions,
              accounts: accounts,
            );
            world = await ResumeWorld.start(
              builder,
              questionWithin: _questionWithin,
              clock: clock,
              core: machine.core,
              terminals: machine.terminals,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              rooms: machine.machine,
            );
            agent = await world.idleAgent(
              's204-on-main',
              model: 'opus',
              effort: 'high',
            );
            accounts.claude = [weekWindow(used: 100, resetsAt: mainReset)];
            await machine.machine.readProviders();
          });

          group(
            'when its turn stops at 17:00 on Main\'s usage limit, which Claude says resets then, and its new process reports in,',
            () {
              late Interruption? switching;
              late Map<String, Object?> restart;
              late ChatPage page;

              setUpAll(() async {
                world.chats.terminals.onRun = (_) {
                  switching = world.interruptionOf(agent.chatId);
                };
                await world.writes(agent.path, [
                  usageLimit('limit', limitAt, mainReset),
                ]);
                await world.status(agent.agentId, 'error');
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'the restart\'s run',
                );
                restart = runsFor(world, agent.chatId).last;
                final back = latestTerminalOf(world, agent.chatId);
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).contains(resumeNote),
                  what: 'the resume note on its new process',
                );
                await until(
                  () =>
                      world.chats.agents.switchLinesOf(agent.chatId).length ==
                      2,
                  what: 'its switch\'s line',
                );
                page = await world.chats.transcripts.page(agent.chatId);
              });

              test(
                'then its process restarts through the shell that reads Second\'s token, resuming its session on opus at high effort.',
                () {
                  final argv = (restart['argv']! as List).cast<String>();
                  final shell = LoginShell.bash.credential(
                    LaunchRecipe.credentialVariable,
                  );

                  expect(
                    [
                      argv.take(shell.length),
                      File(argv[shell.length]).readAsStringSync(),
                      [
                        for (final flag in ['--resume', '--model', '--effort'])
                          argv[argv.indexOf(flag) + 1],
                      ],
                    ],
                    [
                      shell,
                      token,
                      ['s204-on-main', 'opus', 'high'],
                    ],
                  );
                },
              );

              test('then its chat runs on Second from here.', () {
                expect(
                  world.chats.agents.chat(agent.chatId)?.subscriptionId,
                  second,
                );
              });

              test(
                'then "Continue where you stopped." goes into its new process, as Ruddr\'s.',
                () {
                  expect(
                    world
                        .typedInto(latestTerminalOf(world, agent.chatId))
                        .where((text) => text.contains(resumeNote)),
                    hasLength(1),
                  );
                },
              );

              test(
                'then as its process restarted, its row said it switches to Second.',
                () {
                  expect(switching?.switchingTo, 'Second');
                },
              );

              test(
                'then its lines say Main\'s week ran out, resetting Nov 27 at 09:00, then that it switched to Second, on opus at high effort.',
                () {
                  expect(
                    [
                      for (final line in world.chats.agents.switchLinesOf(
                        agent.chatId,
                      ))
                        (
                          line.kind,
                          line.subscriptionLine?.subscription,
                          line.subscriptionLine?.window,
                          line.subscriptionLine?.resetsAt,
                          line.subscriptionLine?.runsOn?.model,
                          line.subscriptionLine?.runsOn?.effort,
                        ),
                    ],
                    [
                      (
                        ChatItemKind.limitReached,
                        Subscriptions.main,
                        UsageWindowKind.week,
                        mainReset,
                        null,
                        null,
                      ),
                      (
                        ChatItemKind.switchedSubscription,
                        'Second',
                        null,
                        null,
                        'opus',
                        'high',
                      ),
                    ],
                  );
                },
              );

              test(
                'then its page draws the limit\'s line in place of Claude\'s own words of it.',
                () {
                  expect(
                    [
                      for (final item in page.items)
                        if (item.id == 'limit') item.kind,
                    ],
                    [ChatItemKind.limitReached],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Main, whose account reads room again, and a Claude chat on Second,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            final clock = FakeClock(limitAt);
            final subscriptions = await keptSubscriptions(builder);
            final second = (await subscriptions.add('Second', token)).id!;
            final machine = await MachineWorld.start(
              now: clock.now,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [weekWindow(used: 40, resetsAt: mainReset)],
                at: () => limitAt,
              ),
            );
            await machine.machine.readProviders();
            world = await ResumeWorld.start(
              builder,
              questionWithin: _questionWithin,
              clock: clock,
              core: machine.core,
              terminals: machine.terminals,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () async => second,
              rooms: machine.machine,
            );
            agent = await world.idleAgent('s204-on-second');
          });

          group(
            'when its turn stops at 17:00 on Second\'s usage limit, resetting Nov 30, and its new process reports in,',
            () {
              late Map<String, Object?> restart;

              setUpAll(() async {
                await world.writes(agent.path, [
                  usageLimit('limit', limitAt, DateTime.utc(2026, 11, 30)),
                ]);
                await world.status(agent.agentId, 'error');
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'the restart\'s run',
                );
                restart = runsFor(world, agent.chatId).last;
                final back = latestTerminalOf(world, agent.chatId);
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).contains(resumeNote),
                  what: 'the resume note on its new process',
                );
              });

              test(
                'then it goes on with Main, through the login shell, with no token\'s variable in its command line, environment or labels.',
                () {
                  expect(
                    [
                      world.chats.agents.chat(agent.chatId)?.subscriptionId,
                      (restart['argv']! as List).take(
                        LoginShell.bash.exec.length,
                      ),
                      '$restart',
                    ],
                    [
                      isNull,
                      LoginShell.bash.exec,
                      isNot(contains(LaunchRecipe.credentialVariable)),
                    ],
                  );
                },
              );

              test(
                'then its lines say Second ran out, then that it switched to Main.',
                () {
                  expect(
                    [
                      for (final line in world.chats.agents.switchLinesOf(
                        agent.chatId,
                      ))
                        (line.kind, line.subscriptionLine?.subscription),
                    ],
                    [
                      (ChatItemKind.limitReached, 'Second'),
                      (ChatItemKind.switchedSubscription, Subscriptions.main),
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Main, whose account reads its week all used until Nov 27 at 09:00, and a Claude chat on Second,',
        () {
          late ResumeWorld world;
          late int second;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            final clock = FakeClock(limitAt);
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.add('Second', token)).id!;
            final machine = await MachineWorld.start(
              now: clock.now,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [weekWindow(used: 100, resetsAt: mainReset)],
                at: () => limitAt,
              ),
            );
            await machine.machine.readProviders();
            world = await ResumeWorld.start(
              builder,
              questionWithin: _questionWithin,
              clock: clock,
              core: machine.core,
              terminals: machine.terminals,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () async => second,
              rooms: machine.machine,
            );
            agent = await world.idleAgent('s204-none-left');
          });

          group(
            'when its turn stops at 17:00 on Second\'s usage limit, which Claude says resets Nov 30, so none has room,',
            () {
              late Interruption? told;

              setUpAll(() async {
                await world.writes(agent.path, [
                  usageLimit('limit', limitAt, DateTime.utc(2026, 11, 30)),
                ]);
                await world.status(agent.agentId, 'error');
                await until(
                  () => world.interruptionOf(agent.chatId) != null,
                  what: 'its interruption',
                );
                told = world.interruptionOf(agent.chatId);
              });

              test(
                'then it stays on Second, on its own process, switching to none.',
                () {
                  expect(
                    [
                      world.chats.agents.chat(agent.chatId)?.subscriptionId,
                      runsFor(world, agent.chatId),
                      told?.switchingTo,
                    ],
                    [second, hasLength(1), isNull],
                  );
                },
              );

              test(
                'then it waits for room until the first week known to reset, Main\'s, Nov 27 at 09:00, tried a minute after it (S219, rule 4).',
                () {
                  expect(
                    [
                      told?.waitsFor,
                      told?.waitsOn,
                      told?.goesOnAt,
                      told?.nextTryAt,
                    ],
                    [
                      LimitWait.room,
                      null,
                      DateTime.utc(2026, 11, 27, 9),
                      DateTime.utc(2026, 11, 27, 9, 1),
                    ],
                  );
                },
              );

              test(
                'then its line says Second ran out, resetting Nov 30, and none says it switched.',
                () {
                  expect(
                    [
                      for (final line in world.chats.agents.switchLinesOf(
                        agent.chatId,
                      ))
                        if (line.kind != ChatItemKind.limitWait)
                          (
                            line.kind,
                            line.subscriptionLine?.subscription,
                            line.subscriptionLine?.resetsAt,
                          ),
                    ],
                    [
                      (
                        ChatItemKind.limitReached,
                        'Second',
                        DateTime.utc(2026, 11, 30),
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
        'Given Second kept, and a Claude chat on Main at work, whose account reads its week all used until Nov 27 at 09:00, with your message "Please go on with the next point." in Claude\'s own queue,',
        () {
          const queued = 'Please go on with the next point.';
          late ResumeWorld world;
          late int second;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            final clock = FakeClock(
              limitAt.subtract(const Duration(minutes: 2)),
            );
            (:world, :second, :agent) = await onMain(
              's204-queued',
              main: [weekWindow(used: 100, resetsAt: mainReset)],
              clock: clock,
            );
            await world.status(agent.agentId, 'working');
            await world.chats.agents.sendToChat(agent.chatId, queued);
            await world.writes(agent.path, [
              claudeEnqueue(
                queued,
                limitAt.subtract(const Duration(minutes: 1)),
              ),
            ]);
            await until(
              () =>
                  world.chats.transcripts.queuedOf(agent.chatId).isNotEmpty &&
                  (world.chats.agents
                          .recordOf(agent.chatId)
                          ?.liveTerminal
                          ?.queued ??
                      false),
              what: 'your message in Claude\'s queue',
            );
            clock.moveTo(limitAt);
          });

          group(
            'when Claude\'s limit question holds its queue as its turn stops at 17:00 on Main\'s usage limit, and its new process reports in and goes to work,',
            () {
              late String back;

              setUpAll(() async {
                world.chats.terminals.status(
                  agent.agentId,
                  'blocked',
                  kind: 'question',
                );
                await world.chats.agents.until(
                  agent.chatId,
                  (record) => record.liveTerminal?.status == AgentState.blocked,
                );
                await world.writes(agent.path, [
                  usageLimit('limit', limitAt, mainReset),
                ]);
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'the restart\'s run',
                );
                back = latestTerminalOf(world, agent.chatId);
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).contains(resumeNote),
                  what: 'the resume note on its new process',
                );
                await world.status(back, 'working');
                await until(
                  () => world
                      .typedInto(back)
                      .any(
                        (text) => text.contains(queued),
                      ),
                  what: 'your queued message on its new process',
                );
              });

              test('then it restarts on Second.', () {
                expect(
                  world.chats.agents.chat(agent.chatId)?.subscriptionId,
                  second,
                );
              });

              test(
                'then your queued message goes into its new process once, after "Continue where you stopped.".',
                () {
                  expect(
                    [
                      for (final text in world.typedInto(back))
                        if (text.contains(resumeNote))
                          'note'
                        else if (text.contains(queued))
                          'queued',
                    ],
                    ['note', 'queued'],
                  );
                },
              );

              test(
                'then Claude\'s queue no longer shows it queued.',
                () {
                  expect(
                    world.chats.transcripts.queuedOf(agent.chatId),
                    isEmpty,
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Second kept, and a Claude chat on Main at work, whose account reads its week all used until Nov 27 at 09:00, with the server\'s watch "unit S296 is yours" in Claude\'s own queue,',
        () {
          const watch = '<ruddr-watch>\nunit S296 is yours\n</ruddr-watch>';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            final clock = FakeClock(
              limitAt.subtract(const Duration(minutes: 2)),
            );
            (:world, second: _, :agent) = await onMain(
              's296-watch',
              main: [weekWindow(used: 100, resetsAt: mainReset)],
              clock: clock,
            );
            await world.status(agent.agentId, 'working');
            await world.writes(agent.path, [
              claudeEnqueue(
                watch,
                limitAt.subtract(const Duration(minutes: 1)),
              ),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.queued ?? false,
            );
            clock.moveTo(limitAt);
          });

          group(
            'when Claude\'s limit question holds its queue as its turn stops at 17:00 on Main\'s usage limit, its new process reports in on its session and goes to work, and its transcript then shows its resume taken, the watch queued again and taken mid-turn, and that turn ended,',
            () {
              late String back;
              late bool waited;
              late m.AgentRecord? record;

              setUpAll(() async {
                world.chats.terminals.status(
                  agent.agentId,
                  'blocked',
                  kind: 'question',
                );
                await world.chats.agents.until(
                  agent.chatId,
                  (record) => record.liveTerminal?.status == AgentState.blocked,
                );
                await world.writes(agent.path, [
                  usageLimit('limit', limitAt, mainReset),
                ]);
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'the restart\'s run',
                );
                back = latestTerminalOf(world, agent.chatId);
                await world.chats.labelSession(
                  back,
                  sessionId: 's296-watch',
                  path: agent.path,
                  source: 'resume',
                );
                await until(
                  () => world.chats.list.follows(agent.chatId),
                  what: 'its tail on its new process',
                );
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).contains(resumeNote),
                  what: 'the resume note on its new process',
                );
                await world.status(back, 'working');
                await until(
                  () => world.typedInto(back).contains(watch),
                  what: 'the watch on its new process',
                );
                final at = limitAt.add(const Duration(seconds: 1));
                await world.writes(agent.path, [
                  claudePrompt('resume', resumeNote, at),
                  claudeEnqueue(watch, at.add(const Duration(seconds: 1))),
                ]);
                final queued = await world.chats.agents.until(
                  agent.chatId,
                  (record) => record.liveAsks.any(
                    (it) => it.what == m.Typing.held && it.waiting,
                  ),
                  timeout: hangAfter,
                );
                waited = queued != null;
                await world.writes(agent.path, [
                  claudeRemove(watch, at.add(const Duration(seconds: 2))),
                  claudeTakenMidTurn(
                    'watch',
                    watch,
                    at.add(const Duration(seconds: 2)),
                  ),
                  claudeTurnEnd('end', at.add(const Duration(seconds: 3))),
                ]);
                await world.status(back, 'idle');
                record = await world.chats.agents.until(
                  agent.chatId,
                  (record) => record.phase == m.AgentPhase.resting,
                  timeout: hangAfter,
                );
              });

              test(
                'then the watch goes into its new process once, after "Continue where you stopped.".',
                () {
                  expect(world.typedInto(back), [resumeNote, watch]);
                },
              );

              test(
                'then the watch\'s ask reads as waiting in Claude\'s queue once its enqueue is read, as yours does.',
                () {
                  expect(waited, isTrue);
                },
              );

              test(
                'then it rests: the watch\'s take mid-turn proves its own ask (S296, R1).',
                () {
                  expect(record?.phase, m.AgentPhase.resting);
                },
              );
            },
          );
        },
      );

      group(
        'Given Second kept, and a Claude chat on Main at work, whose account reads its week all used until Nov 27 at 09:00, with a wake\'s note, a unit\'s note and t7\'s mail joined as one message in Claude\'s own queue,',
        () {
          const wake = '<ruddr-watch>\nwake w1 · try 1 passed\n</ruddr-watch>';
          const step =
              '<ruddr-watch>\nunit U2 · passed, round 1\n</ruddr-watch>';
          const mail = '<hc from="t7">U1 is ready</hc>';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            final clock = FakeClock(
              limitAt.subtract(const Duration(minutes: 2)),
            );
            (:world, second: _, :agent) = await onMain(
              's697-joined',
              main: [weekWindow(used: 100, resetsAt: mainReset)],
              clock: clock,
            );
            await world.status(agent.agentId, 'working');
            await world.writes(agent.path, [
              claudeEnqueue(
                '$wake$step$mail',
                limitAt.subtract(const Duration(minutes: 1)),
              ),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.queued ?? false,
              timeout: hangAfter,
            );
            clock.moveTo(limitAt);
          });

          group(
            'when Claude\'s limit question holds its queue as its turn stops at 17:00 on Main\'s usage limit, its new process goes on with its session, and its transcript then shows its resume taken, all three taken again as one message, and that turn ended,',
            () {
              late String back;
              late m.AgentRecord? record;

              setUpAll(() async {
                back = await goneOn(world, agent, session: 's697-joined');
                await typedAgain(world, agent.chatId, 3);
                final at = limitAt.add(const Duration(seconds: 1));
                await world.writes(agent.path, [
                  claudePrompt('resume', resumeNote, at),
                  claudeTakenMidTurn(
                    'again',
                    '$wake$step$mail',
                    at.add(const Duration(seconds: 1)),
                  ),
                  claudeTurnEnd('end', at.add(const Duration(seconds: 2))),
                ]);
                await world.status(back, 'idle');
                record = await world.chats.agents.until(
                  agent.chatId,
                  (record) => record.phase == m.AgentPhase.resting,
                  timeout: hangAfter,
                );
              });

              test(
                'then each goes into its new process by itself, once, after "Continue where you stopped." (S697).',
                () {
                  expect(world.typedInto(back), [resumeNote, wake, step, mail]);
                },
              );

              test(
                'then it rests: that line proves each of the three (S697).',
                () {
                  expect(record?.phase, m.AgentPhase.resting);
                },
              );
            },
          );
        },
      );

      group(
        'Given Second kept, and a Claude chat on Main at work, whose account reads its week all used until Nov 27 at 09:00, with t7\'s mail alone in Claude\'s own queue,',
        () {
          const mail = '<hc from="t7">U1 is ready</hc>';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            final clock = FakeClock(
              limitAt.subtract(const Duration(minutes: 2)),
            );
            (:world, second: _, :agent) = await onMain(
              's697-mail',
              main: [weekWindow(used: 100, resetsAt: mainReset)],
              clock: clock,
            );
            await world.status(agent.agentId, 'working');
            await world.writes(agent.path, [
              claudeEnqueue(
                mail,
                limitAt.subtract(const Duration(minutes: 1)),
              ),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.queued ?? false,
              timeout: hangAfter,
            );
            clock.moveTo(limitAt);
          });

          group(
            'when Claude\'s limit question holds its queue as its turn stops at 17:00 on Main\'s usage limit, its new process goes on with its session, and its transcript then shows its resume taken, the mail taken again, and that turn ended,',
            () {
              late String back;
              late m.AgentRecord? record;

              setUpAll(() async {
                back = await goneOn(world, agent, session: 's697-mail');
                await typedAgain(world, agent.chatId, 1);
                final at = limitAt.add(const Duration(seconds: 1));
                await world.writes(agent.path, [
                  claudePrompt('resume', resumeNote, at),
                  claudeTakenMidTurn(
                    'again',
                    mail,
                    at.add(const Duration(seconds: 1)),
                  ),
                  claudeTurnEnd('end', at.add(const Duration(seconds: 2))),
                ]);
                await world.status(back, 'idle');
                record = await world.chats.agents.until(
                  agent.chatId,
                  (record) => record.phase == m.AgentPhase.resting,
                  timeout: hangAfter,
                );
              });

              test(
                'then the mail goes into its new process once, after "Continue where you stopped." (S697).',
                () {
                  expect(world.typedInto(back), [resumeNote, mail]);
                },
              );

              test(
                'then it rests: that line proves the mail (S697).',
                () {
                  expect(record?.phase, m.AgentPhase.resting);
                },
              );
            },
          );
        },
      );

      group(
        'Given Second kept, and a Claude chat on Main that t7\'s mail brought back from its pause, whose account reads its week all used until Nov 27 at 09:00, at work with that mail in Claude\'s own queue,',
        () {
          const words = 'U1 is ready';
          const mail = '<hc from="t7">$words</hc>';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            final clock = FakeClock(
              limitAt.subtract(const Duration(minutes: 2)),
            );
            final ({String agentId, int chatId, String path}) paused;
            (:world, second: _, agent: paused) = await onMain(
              's881-mail',
              main: [weekWindow(used: 100, resetsAt: mainReset)],
              clock: clock,
            );
            await world.pauses.pause(paused.chatId);
            await world.chats.agents.sendToChat(
              paused.chatId,
              words,
              caller: 't7',
            );
            await until(
              () => runsFor(world, paused.chatId).length == 2,
              what: 'its agent back',
            );
            final back = latestTerminalOf(world, paused.chatId);
            agent = (agentId: back, chatId: paused.chatId, path: paused.path);
            await world.chats.labelSession(
              back,
              sessionId: 's881-mail',
              path: agent.path,
              source: 'resume',
            );
            await until(
              () => world.chats.list.follows(agent.chatId),
              what: 'its tail once it\'s back',
            );
            await world.status(back, 'idle');
            await until(
              () => world.typedInto(back).isNotEmpty,
              what: 'the mail typed',
            );
            await world.status(back, 'working');
            await world.writes(agent.path, [
              claudeEnqueue(
                mail,
                limitAt.subtract(const Duration(minutes: 1)),
              ),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveAsks.any((ask) => ask.waiting),
              timeout: hangAfter,
            );
            clock.moveTo(limitAt);
          });

          group(
            'when Claude\'s limit question holds its queue as its turn stops at 17:00 on Main\'s usage limit, its new process goes on with its session, and its transcript then shows its resume taken, the mail taken again, and that turn ended,',
            () {
              late String back;

              setUpAll(() async {
                back = await goneOn(
                  world,
                  agent,
                  session: 's881-mail',
                  runs: 3,
                );
                await until(
                  () => world.typedInto(back).length > 1,
                  what: 'the mail typed again',
                );
                final at = limitAt.add(const Duration(seconds: 1));
                await world.writes(agent.path, [
                  claudePrompt('resume', resumeNote, at),
                  claudeTakenMidTurn(
                    'again',
                    mail,
                    at.add(const Duration(seconds: 1)),
                  ),
                  claudeTurnEnd('end', at.add(const Duration(seconds: 2))),
                ]);
                await world.status(back, 'idle');
                await world.chats.agents.until(
                  agent.chatId,
                  (record) => record.phase == m.AgentPhase.resting,
                  timeout: hangAfter,
                );
              });

              test(
                'then the mail goes into its new process once, after "Continue where you stopped.".',
                () {
                  expect(
                    [
                      for (final typed in world.typedInto(back))
                        typed.contains(words),
                    ],
                    [false, true],
                  );
                },
              );

              test(
                'then nothing of it waits for the chat\'s next pause.',
                () {
                  expect(world.chats.agents.heldOf(agent.chatId), isEmpty);
                },
              );
            },
          );
        },
      );

      group(
        'Given Second kept, and a Claude chat on Main at work, whose account reads its week all used until Nov 27 at 09:00, with your "Look at the logs" and t7\'s mail joined as one message in Claude\'s own queue,',
        () {
          const mail = '<hc from="t7">U1 is ready</hc>';
          const words = 'Look at the logs';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            final clock = FakeClock(
              limitAt.subtract(const Duration(minutes: 2)),
            );
            (:world, second: _, :agent) = await onMain(
              's697-words',
              main: [weekWindow(used: 100, resetsAt: mainReset)],
              clock: clock,
            );
            await world.status(agent.agentId, 'working');
            await world.chats.agents.sendToChat(agent.chatId, words);
            await world.writes(agent.path, [
              claudeEnqueue(
                '$words$mail',
                limitAt.subtract(const Duration(minutes: 1)),
              ),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.queued ?? false,
              timeout: hangAfter,
            );
            clock.moveTo(limitAt);
          });

          group(
            'when Claude\'s limit question holds its queue as its turn stops at 17:00 on Main\'s usage limit, its new process goes on with its session, and its transcript then shows its resume taken, both taken again as one message, and that turn ended,',
            () {
              late String back;
              late m.AgentRecord? record;

              setUpAll(() async {
                back = await goneOn(world, agent, session: 's697-words');
                await typedAgain(world, agent.chatId, 2);
                final at = limitAt.add(const Duration(seconds: 1));
                await world.writes(agent.path, [
                  claudePrompt('resume', resumeNote, at),
                  claudeTakenMidTurn(
                    'again',
                    '$mail$words',
                    at.add(const Duration(seconds: 1)),
                  ),
                  claudeTurnEnd('end', at.add(const Duration(seconds: 2))),
                ]);
                await world.status(back, 'idle');
                record = await world.chats.agents.until(
                  agent.chatId,
                  (record) => record.phase == m.AgentPhase.resting,
                  timeout: hangAfter,
                );
              });

              test(
                'then each goes into its new process by itself, once, after "Continue where you stopped." (S697).',
                () {
                  expect(world.typedInto(back), [resumeNote, mail, words]);
                },
              );

              test(
                'then it rests: that line proves both (S697).',
                () {
                  expect(record?.phase, m.AgentPhase.resting);
                },
              );
            },
          );
        },
      );

      group(
        'Given Second kept, and a Claude chat on Main at work, whose account reads its week all used until Nov 27 at 09:00, with your "Look at the moorings" asked of PR #11 in Claude\'s own queue,',
        () {
          const url = 'https://github.com/acme/harbor/pull/11';
          const words = 'Look at the moorings';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            final clock = FakeClock(
              limitAt.subtract(const Duration(minutes: 2)),
            );
            (:world, second: _, :agent) = await onMain(
              's900-ask',
              main: [weekWindow(used: 100, resetsAt: mainReset)],
              clock: clock,
            );
            await world.status(agent.agentId, 'working');
            final (:yours, :after) = askSent(
              words,
              boxes: const {},
              rest: [url],
            );
            await world.chats.agents.sendToChat(
              agent.chatId,
              yours,
              after: after,
            );
            await world.writes(agent.path, [
              claudeEnqueue(
                '$yours$after',
                limitAt.subtract(const Duration(minutes: 1)),
              ),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.queued ?? false,
              timeout: hangAfter,
            );
            clock.moveTo(limitAt);
          });

          test(
            'when Claude\'s limit question holds its queue as its turn stops at 17:00 on Main\'s usage limit, and its new process goes on with its session, '
            'then the ask goes into its new process once, whole, after "Continue where you stopped." (S900).',
            () async {
              final back = await goneOn(world, agent, session: 's900-ask');
              await typedAgain(world, agent.chatId, 1);

              expect(world.typedInto(back), [
                resumeNote,
                askTyped(words, [url]),
              ]);
            },
          );
        },
      );

      group(
        'Given Second kept, and a Claude chat on Main at work, whose account reads its week all used until Nov 27 at 09:00, with your "[Image #2] is too dark" asked of PR #11, your note there with an image, in Claude\'s own queue, joined in its box to a unit\'s step before it,',
        () {
          const url = 'https://github.com/acme/harbor/pull/11';
          const words = '[Image #2] is too dark';
          final step = typedNote(['unit S1 is yours']);
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;
          late String note;

          setUpAll(() async {
            final clock = FakeClock(
              limitAt.subtract(const Duration(minutes: 2)),
            );
            final images = ChatImages(
              directory: '${(await scratchFolder()).path}/images',
              now: clock.now,
            );
            (:world, second: _, :agent) = await onMain(
              's918-ask',
              main: [weekWindow(used: 100, resetsAt: mainReset)],
              clock: clock,
              images: images,
            );
            final dock = images.save(agent.chatId, [
              ChatImage(name: 'dock.png', bytes: png),
            ]).single;
            note = ChatImages.watchLineWith(
              'pr-harbor-11 note n1 on lib/dock.dart:1 · “Too long”',
              [dock],
              1,
            );
            await world.status(agent.agentId, 'working');
            final (:yours, :after) = askSent(
              words,
              boxes: const {},
              rest: [url, note],
            );
            await world.chats.agents.typeFor(agent.chatId, step);
            await world.chats.agents.sendToChat(
              agent.chatId,
              yours,
              after: after,
            );
            await world.writes(agent.path, [
              claudeEnqueue(
                '$step[Image #1]$yours$after'.replaceFirst('\n$dock', ''),
                limitAt.subtract(const Duration(minutes: 1)),
              ),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.queued ?? false,
              timeout: hangAfter,
            );
            clock.moveTo(limitAt);
          });

          test(
            'when Claude\'s limit question holds its queue as its turn stops at 17:00 on Main\'s usage limit, and its new process goes on with its session, '
            'then the step and the ask each go into its new process once, the ask whole, its note\'s image with it, after "Continue where you stopped." (S918, S919).',
            () async {
              final back = await goneOn(world, agent, session: 's918-ask');
              await typedAgain(world, agent.chatId, 2);

              expect(world.typedInto(back), [
                resumeNote,
                step,
                askTyped(words, [url, note]),
              ]);
            },
          );
        },
      );

      group(
        'Given Second kept, and a Claude chat on Main at work, whose account reads its week all used until Nov 27 at 09:00, with Claude\'s own "/rate-limit-options" and then your message "Please go on with the next point." in Claude\'s own queue,',
        () {
          const limitMenu = '/rate-limit-options';
          const queued = 'Please go on with the next point.';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            final clock = FakeClock(
              limitAt.subtract(const Duration(minutes: 2)),
            );
            (:world, second: _, :agent) = await onMain(
              's220-limit-menu',
              main: [weekWindow(used: 100, resetsAt: mainReset)],
              clock: clock,
            );
            await world.status(agent.agentId, 'working');
            await world.chats.agents.sendToChat(agent.chatId, queued);
            await world.writes(agent.path, [
              claudeEnqueue(
                limitMenu,
                limitAt.subtract(const Duration(seconds: 70)),
              ),
              claudeEnqueue(
                queued,
                limitAt.subtract(const Duration(minutes: 1)),
              ),
            ]);
            await until(
              () => world.chats.transcripts.queuedOf(agent.chatId).isNotEmpty,
              what: 'your message in Claude\'s queue',
            );
            clock.moveTo(limitAt);
          });

          group(
            'when Claude\'s limit question holds its queue as its turn stops at 17:00 on Main\'s usage limit, and its new process reports in and goes to work,',
            () {
              late String back;

              setUpAll(() async {
                world.chats.terminals.status(
                  agent.agentId,
                  'blocked',
                  kind: 'question',
                );
                await world.chats.agents.until(
                  agent.chatId,
                  (record) => record.liveTerminal?.status == AgentState.blocked,
                );
                await world.writes(agent.path, [
                  usageLimit('limit', limitAt, mainReset),
                ]);
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'the restart\'s run',
                );
                back = latestTerminalOf(world, agent.chatId);
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).contains(resumeNote),
                  what: 'the resume note on its new process',
                );
                await world.status(back, 'working');
                await until(
                  () => world
                      .typedInto(back)
                      .any((text) => text.contains(queued)),
                  what: 'your queued message on its new process',
                );
              });

              test(
                'then only your queued message goes into its new process after "Continue where you stopped.", never Claude\'s own "/rate-limit-options".',
                () {
                  expect(
                    [
                      for (final text in world.typedInto(back))
                        if (text.contains(resumeNote))
                          'note'
                        else if (text.contains(queued))
                          'queued'
                        else if (text.contains(limitMenu))
                          'limit menu',
                    ],
                    ['note', 'queued'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Second kept, which has room, and a Claude chat on Main, whose account reads its week all used until Nov 27 at 09:00,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            (:world, second: _, :agent) = await onMain(
              's182-switches',
              main: [weekWindow(used: 100, resetsAt: mainReset)],
            );
          });

          group(
            'when its turn stops at 17:00 on Main\'s usage limit, Claude\'s limit question on its screen, '
            'and its new process reports in,',
            () {
              late Interruption? switching;

              setUpAll(() async {
                final terminals = world.chats.terminals;
                terminals.screens[agent.agentId] = claudeLimitScreen([
                  stopAndWait,
                  waitHere,
                  upgradePlan,
                ]);
                terminals.onKeys = (terminal, keys) {
                  if (terminal == agent.agentId) {
                    terminals.screens[terminal] = claudeHeldScreen();
                  }
                };
                world.chats.terminals.onRun = (_) {
                  switching = world.interruptionOf(agent.chatId);
                };
                await world.writes(agent.path, [
                  usageLimit('limit', limitAt, mainReset),
                ]);
                await world.status(agent.agentId, 'error');
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'the restart\'s run',
                );
                final back = latestTerminalOf(world, agent.chatId);
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).contains(resumeNote),
                  what: 'the resume note on its new process',
                );
              });

              test(
                'then its limit question is answered on its old process\'s screen, its wait option pressed once, as Ruddr answers it in every case (S219).',
                () {
                  expect(
                    [
                      for (final press in world.chats.terminals.pressed)
                        if (press.startsWith('${agent.agentId} ')) press,
                    ],
                    ['${agent.agentId} 2'],
                  );
                },
              );

              test(
                'then as it switched, its row told the switch to Second, and no answer.',
                () {
                  expect(
                    [switching?.switchingTo, switching?.answeredAt],
                    ['Second', null],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Second kept, and a Claude chat on Main, whose account reads its week all used until Nov 27 at 09:00,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            (:world, second: _, :agent) = await onMain(
              's204-refused',
              main: [weekWindow(used: 100, resetsAt: mainReset)],
            );
          });

          test(
            'when its turn stops at 17:00 on Main\'s usage limit and hc refuses its new process, '
            'then it\'s tried again a minute later, at 17:01, still switching to Second.',
            () async {
              world.chats.terminals.refuseRun = 'spawn_failed';
              await world.writes(agent.path, [
                usageLimit('limit', limitAt, mainReset),
              ]);
              await until(
                () =>
                    runsFor(world, agent.chatId).length == 2 &&
                    world.interruptionOf(agent.chatId)?.nextTryAt != null,
                what: 'its next try after the refused process',
              );

              expect(
                [
                  world.interruptionOf(agent.chatId)?.nextTryAt,
                  world.interruptionOf(agent.chatId)?.switchingTo,
                ],
                [limitAt.add(const Duration(minutes: 1)), 'Second'],
              );
            },
          );

          group(
            'when its turn stops at 17:00 on Main\'s usage limit, hc refuses its new process, then takes the next, and you resume it, and that process reports in,',
            () {
              late Map<String, Object?> third;
              late String back;

              setUp(() async {
                world.chats.terminals.refuseRun = 'spawn_failed';
                await world.writes(agent.path, [
                  usageLimit('limit', limitAt, mainReset),
                ]);
                await until(
                  () =>
                      runsFor(world, agent.chatId).length == 2 &&
                      world.interruptionOf(agent.chatId)?.nextTryAt != null,
                  what: 'its next try after the refused process',
                );
                world.chats.terminals.refuseRun = null;
                await world.resume.resumeNow(agent.chatId);
                await until(
                  () => runsFor(world, agent.chatId).length == 3,
                  what: 'its resume\'s run',
                );
                third = runsFor(world, agent.chatId).last;
                back = latestTerminalOf(world, agent.chatId);
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).contains(resumeNote),
                  what: 'the resume note on its new process',
                );
                await until(
                  () =>
                      world.chats.agents.switchLinesOf(agent.chatId).length ==
                      2,
                  what: 'its switch\'s line',
                );
              });

              test(
                'then that process runs through the shell that reads Second\'s token, resuming its session, and "Continue where you stopped." goes into it once.',
                () {
                  final argv = (third['argv']! as List).cast<String>();
                  final shell = LoginShell.bash.credential(
                    LaunchRecipe.credentialVariable,
                  );

                  expect(
                    [
                      argv.take(shell.length),
                      File(argv[shell.length]).readAsStringSync(),
                      argv[argv.indexOf('--resume') + 1],
                      world
                          .typedInto(back)
                          .where((text) => text.contains(resumeNote)),
                    ],
                    [shell, token, 's204-refused', hasLength(1)],
                  );
                },
              );

              test(
                'then its lines say Main ran out, then that it switched to Second.',
                () {
                  expect(
                    [
                      for (final line in world.chats.agents.switchLinesOf(
                        agent.chatId,
                      ))
                        (line.kind, line.subscriptionLine?.subscription),
                    ],
                    [
                      (ChatItemKind.limitReached, Subscriptions.main),
                      (ChatItemKind.switchedSubscription, 'Second'),
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Main, whose account reads its week all used until Nov 27 at 09:00, and a Claude chat on Second, whose own week reads all used until Nov 30 at 12:00,',
        () {
          final secondReset = DateTime.utc(2026, 11, 30, 12);
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            final clock = FakeClock(limitAt);
            final subscriptions = await keptSubscriptions(builder);
            final second = (await subscriptions.add('Second', token)).id!;
            final machine = await MachineWorld.start(
              now: clock.now,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [weekWindow(used: 100, resetsAt: mainReset)],
                at: () => limitAt,
              ),
            );
            world = await ResumeWorld.start(
              builder,
              questionWithin: _questionWithin,
              clock: clock,
              core: machine.core,
              terminals: machine.terminals,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () async => second,
              rooms: machine.machine,
            );
            agent = await world.idleAgent('s204-second-full');
            machine.limits(agent.agentId, {
              'at': secondsOf(limitAt),
              'seven_day': {
                'used_percentage': 100,
                'resets_at': secondsOf(secondReset),
              },
            });
            final events = machine.watching();
            await machine.machine.readProviders();
            await until(
              () =>
                  events.lastOrNull?.machine?.providers
                      ?.expand(
                        (provider) =>
                            provider.subscriptions ?? <ProviderSubscription>[],
                      )
                      .any(
                        (row) =>
                            row.id == second && row.outUntil == secondReset,
                      ) ??
                  false,
              what: 'Second\'s week all used',
            );
          });

          test(
            'when its turn stops at 17:00 on its usage limit, Claude\'s error saying no reset, '
            'then its limit\'s line goes by Second\'s own reset, Nov 30 at 12:00, and its next try by the first week known to reset, Main\'s, a minute past Nov 27 at 09:00 (S219, rule 4).',
            () async {
              await world.writes(agent.path, [
                claudeApiError(
                  'limit',
                  'You\'ve hit your limit',
                  limitAt,
                  error: 'rate_limit',
                  apiError: 'usage_limit_reached',
                ),
              ]);
              await until(
                () => world.interruptionOf(agent.chatId) != null,
                what: 'its interruption',
              );

              expect(
                [
                  world.chats.agents
                      .switchLinesOf(agent.chatId)
                      .where((line) => line.kind == ChatItemKind.limitReached)
                      .single
                      .subscriptionLine
                      ?.resetsAt,
                  world.interruptionOf(agent.chatId)?.nextTryAt,
                ],
                [secondReset, DateTime.utc(2026, 11, 27, 9, 1)],
              );
            },
          );
        },
      );
      group(
        'Given Second kept, and a Claude chat on Main at work, whose account reads its week all used until Nov 27 at 09:00, with your message "Describe this receipt." and receipt.png in Claude\'s own queue,',
        () {
          const receipt = 'Describe this receipt.';
          late ResumeWorld world;
          late ChatImages images;
          late ({String agentId, int chatId, String path}) agent;
          late List<String> sent;

          setUpAll(() async {
            final clock = FakeClock(
              limitAt.subtract(const Duration(seconds: 2)),
            );
            images = ChatImages(
              directory: '${(await scratchFolder()).path}/images',
              now: clock.now,
            );
            (:world, second: _, :agent) = await onMain(
              's204-receipt',
              main: [weekWindow(used: 100, resetsAt: mainReset)],
              clock: clock,
              images: images,
            );
            await world.status(agent.agentId, 'working');
            await world.chats.agents.sendToChat(
              agent.chatId,
              receipt,
              images: [ChatImage(name: 'receipt.png', bytes: png)],
            );
            sent = images
                .readBack(agent.chatId, world.typedInto(agent.agentId).single)
                .ids;
            await world.writes(agent.path, [
              enqueueLine(
                '[Image #1]$receipt',
                limitAt.subtract(const Duration(seconds: 1)),
              ),
            ]);
            await until(
              () =>
                  world.chats.transcripts
                      .queuedOf(agent.chatId)
                      .singleOrNull
                      ?.images
                      ?.isNotEmpty ??
                  false,
              what: 'your queued message with its image',
            );
            clock.moveTo(limitAt);
          });

          group(
            'when Claude\'s limit question holds its queue as its turn stops at 17:00 on Main\'s usage limit, and its new process reports in and goes to work,',
            () {
              late String again;

              setUpAll(() async {
                world.chats.terminals.status(
                  agent.agentId,
                  'blocked',
                  kind: 'question',
                );
                await world.chats.agents.until(
                  agent.chatId,
                  (record) => record.liveTerminal?.status == AgentState.blocked,
                );
                await world.writes(agent.path, [
                  usageLimit('limit', limitAt, mainReset),
                ]);
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'the restart\'s run',
                );
                final back = latestTerminalOf(world, agent.chatId);
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).contains(resumeNote),
                  what: 'the resume note on its new process',
                );
                await world.status(back, 'working');
                await until(
                  () => world
                      .typedInto(back)
                      .any(
                        (text) => text.contains(receipt),
                      ),
                  what: 'your queued message on its new process',
                );
                again = world
                    .typedInto(back)
                    .singleWhere((text) => text.contains(receipt));
              });

              test(
                'then your message goes into its new process as you sent it, its words with receipt.png.',
                () {
                  final back = images.readBack(agent.chatId, again);

                  expect(
                    [back.text, back.ids],
                    [receipt, allOf(hasLength(1), sent)],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Second kept, and a Claude chat on Main at work, whose account reads its week all used until Nov 27 at 09:00, with your "Check the lexer.", "Describe this receipt." with receipt.png and "Check the parser." in Claude\'s own queue,',
        () {
          const before = 'Check the lexer.';
          const receipt = 'Describe this receipt.';
          const after = 'Check the parser.';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;
          late String picture;

          setUpAll(() async {
            final clock = FakeClock(
              limitAt.subtract(const Duration(seconds: 2)),
            );
            final images = ChatImages(
              directory: '${(await scratchFolder()).path}/images',
              now: clock.now,
            );
            (:world, second: _, :agent) = await onMain(
              's919-between',
              main: [weekWindow(used: 100, resetsAt: mainReset)],
              clock: clock,
              images: images,
            );
            await world.status(agent.agentId, 'working');
            await world.chats.agents.sendToChat(agent.chatId, before);
            await world.chats.agents.sendToChat(
              agent.chatId,
              receipt,
              images: [ChatImage(name: 'receipt.png', bytes: png)],
            );
            await world.chats.agents.sendToChat(agent.chatId, after);
            final typed = world.typedInto(agent.agentId)[1];
            picture = images.pathOf(
              agent.chatId,
              images.readBack(agent.chatId, typed).ids.single,
            );
            await world.writes(agent.path, [
              for (final (index, recorded) in [
                before,
                '[Image #1]$receipt',
                after,
              ].indexed)
                claudeEnqueue(
                  recorded,
                  limitAt.subtract(Duration(milliseconds: 900 - index)),
                ),
            ]);
            await until(
              () => world.chats.transcripts.queuedOf(agent.chatId).length == 3,
              what: 'your three messages in Claude\'s queue',
            );
            clock.moveTo(limitAt);
          });

          test(
            'when Claude\'s limit question holds its queue as its turn stops at 17:00 on Main\'s usage limit, and its new process goes on with its session, '
            'then each goes into its new process once, in that order, receipt.png with its words (S919).',
            () async {
              final back = await goneOn(world, agent, session: 's919-between');
              await typedAgain(world, agent.chatId, 3);

              expect(world.typedInto(back), [
                resumeNote,
                before,
                '$receipt\n$picture',
                after,
              ]);
            },
          );
        },
      );

      group(
        'Given Second kept, and a Claude chat on Main at work, whose account reads its week all used until Nov 27 at 09:00, with a routine\'s run that names its project\'s plan.png in Claude\'s own queue,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;
          late String run;

          setUpAll(() async {
            final clock = FakeClock(
              limitAt.subtract(const Duration(minutes: 2)),
            );
            final plan = File('${(await scratchFolder()).path}/plan.png');
            await plan.writeAsBytes(Uint8List.sublistView(png));
            run = routineNote(
              name: 'The plan',
              instructions: 'Compare it with the code.\n${plan.path}',
            );
            (:world, second: _, :agent) = await onMain(
              's919-routine',
              main: [weekWindow(used: 100, resetsAt: mainReset)],
              clock: clock,
              images: ChatImages(
                directory: '${(await scratchFolder()).path}/images',
                now: clock.now,
              ),
            );
            await world.status(agent.agentId, 'working');
            await world.chats.agents.typeFor(agent.chatId, run);
            await world.writes(agent.path, [
              claudeEnqueue(
                '[Image #1]${run.replaceFirst('\n${plan.path}', '')}',
                limitAt.subtract(const Duration(minutes: 1)),
              ),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.queued ?? false,
              timeout: hangAfter,
            );
            clock.moveTo(limitAt);
          });

          test(
            'when Claude\'s limit question holds its queue as its turn stops at 17:00 on Main\'s usage limit, and its new process goes on with its session, '
            'then the run goes into its new process once, with the image it names (S919).',
            () async {
              final back = await goneOn(world, agent, session: 's919-routine');
              await typedAgain(world, agent.chatId, 1);

              expect(world.typedInto(back), [resumeNote, run]);
            },
          );
        },
      );

      group(
        'Given a Claude chat at work with no other subscription, your "Describe this receipt." with receipt.png alone in Claude\'s own queue,',
        () {
          const receipt = 'Describe this receipt.';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;
          late FakeClock clock;
          late String picture;

          setUpAll(() async {
            final ChatImages images;
            (:world, :images, :clock, :agent) = await onMainAlone('s919-stays');
            await world.chats.agents.sendToChat(
              agent.chatId,
              receipt,
              images: [ChatImage(name: 'receipt.png', bytes: png)],
            );
            picture = pictureIn(world, images, agent, receipt);
            await world.writes(agent.path, [
              claudeEnqueue(
                '[Image #1]$receipt',
                limitAt.subtract(const Duration(seconds: 1)),
              ),
            ]);
            await until(
              () => world.chats.transcripts.queuedOf(agent.chatId).length == 1,
              what: 'your message in Claude\'s queue',
            );
          });

          test(
            'when its turn stops at 17:00 on its usage limit, and Claude then takes its queue itself and answers, '
            'then your message went in once, with receipt.png (S919).',
            () async {
              await stopsAtLimit(world, agent, clock: clock);
              await takesQueue(world, agent, [
                claudeImagePrompt(
                  'receipt',
                  '[Image #1]$receipt',
                  limitAt.add(const Duration(minutes: 1)),
                  images: 1,
                ),
              ], clock: clock);

              expect(
                world.typedInto(agent.agentId).where((it) => it != resumeNote),
                ['$receipt\n$picture'],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat at work with no other subscription, your "Check the lexer.", "Describe this receipt." with receipt.png and "Check the parser." in Claude\'s own queue,',
        () {
          const before = 'Check the lexer.';
          const receipt = 'Describe this receipt.';
          const after = 'Check the parser.';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;
          late FakeClock clock;
          late String picture;

          setUpAll(() async {
            final ChatImages images;
            (:world, :images, :clock, :agent) = await onMainAlone(
              's919-stays-between',
            );
            await world.chats.agents.sendToChat(agent.chatId, before);
            await world.chats.agents.sendToChat(
              agent.chatId,
              receipt,
              images: [ChatImage(name: 'receipt.png', bytes: png)],
            );
            await world.chats.agents.sendToChat(agent.chatId, after);
            picture = pictureIn(world, images, agent, receipt);
            await world.writes(agent.path, [
              for (final (index, recorded) in [
                before,
                '[Image #1]$receipt',
                after,
              ].indexed)
                claudeEnqueue(
                  recorded,
                  limitAt.subtract(Duration(milliseconds: 900 - index)),
                ),
            ]);
            await until(
              () => world.chats.transcripts.queuedOf(agent.chatId).length == 3,
              what: 'your three messages in Claude\'s queue',
            );
          });

          test(
            'when its turn stops at 17:00 on its usage limit, and Claude then takes its queue itself and answers, '
            'then each went in once, in that order, receipt.png with its words (S919).',
            () async {
              final takenAt = limitAt.add(const Duration(minutes: 1));
              await stopsAtLimit(world, agent, clock: clock);
              await takesQueue(world, agent, [
                claudePrompt('before', before, takenAt),
                claudeImagePrompt(
                  'receipt',
                  '[Image #1]$receipt',
                  takenAt,
                  images: 1,
                ),
                claudePrompt('after', after, takenAt),
              ], clock: clock);

              expect(
                world.typedInto(agent.agentId).where((it) => it != resumeNote),
                [before, '$receipt\n$picture', after],
              );
            },
          );
        },
      );

      group(
        'Given Main, whose account reads its week all used until Nov 27 at 09:00, and a Claude chat on Second on sonnet, whose five hours read all used until 18:00 and its Opus week until Nov 30 at 12:00,',
        () {
          final fiveHoursReset = DateTime.utc(2026, 11, 25, 18);
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            final clock = FakeClock(limitAt);
            final subscriptions = await keptSubscriptions(builder);
            final second = (await subscriptions.add('Second', token)).id!;
            final machine = await MachineWorld.start(
              now: clock.now,
              subscriptions: subscriptions,
              accounts: GivenAccounts(
                claude: [weekWindow(used: 100, resetsAt: mainReset)],
                at: () => limitAt,
              ),
            );
            world = await ResumeWorld.start(
              builder,
              questionWithin: _questionWithin,
              clock: clock,
              core: machine.core,
              terminals: machine.terminals,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () async => second,
              rooms: machine.machine,
            );
            agent = await world.idleAgent(
              's204-sonnet-on-second',
              model: 'sonnet',
              effort: 'high',
            );
            machine.limits(agent.agentId, {
              'at': secondsOf(limitAt),
              'five_hour': {
                'used_percentage': 100,
                'resets_at': secondsOf(fiveHoursReset),
              },
              'model_scoped': [
                {
                  'display_name': 'Opus',
                  'utilization': 100,
                  'resets_at': DateTime.utc(2026, 11, 30, 12).toIso8601String(),
                },
              ],
            });
            final events = machine.watching();
            await machine.machine.readProviders();
            await until(
              () =>
                  events.lastOrNull?.machine?.providers
                      ?.expand(
                        (provider) =>
                            provider.subscriptions ?? <ProviderSubscription>[],
                      )
                      .any(
                        (row) =>
                            row.id == second && row.outUntil == fiveHoursReset,
                      ) ??
                  false,
              what: 'Second\'s five hours all used',
            );
          });

          test(
            'when its turn stops at 17:00 on its usage limit, Claude\'s error saying no reset, '
            'then its limit\'s line and its next try go by its five hours\' reset, at 18:00, the Opus week apart.',
            () async {
              await world.writes(agent.path, [
                claudeApiError(
                  'limit',
                  'You\'ve hit your limit',
                  limitAt,
                  error: 'rate_limit',
                  apiError: 'usage_limit_reached',
                ),
              ]);
              await until(
                () => world.interruptionOf(agent.chatId) != null,
                what: 'its interruption',
              );

              expect(
                [
                  world.chats.agents
                      .switchLinesOf(agent.chatId)
                      .where((line) => line.kind == ChatItemKind.limitReached)
                      .single
                      .subscriptionLine
                      ?.resetsAt,
                  world.interruptionOf(agent.chatId)?.nextTryAt,
                ],
                [
                  fiveHoursReset,
                  fiveHoursReset.add(const Duration(minutes: 1)),
                ],
              );
            },
          );
        },
      );

      /// Main, its account reading its week [mainUsed]% used until
      /// [mainWeek], models.yaml naming Opus and Fable, and a Fable chat of
      /// [session] on Second, on [clock], its status line reading its week
      /// [secondUsed]% used until [secondWeek] and its Fable week
      /// [fableUsed]% used until [fableReset]; new chats start from there
      /// where the machine's room says, as the server wires it: its world,
      /// Second's id and the Fable chat's agent.
      Future<
        ({
          ResumeWorld world,
          int second,
          ({String agentId, int chatId, String path}) agent,
        })
      >
      fableOnSecond(
        String session, {
        required FakeClock clock,
        required double mainUsed,
        required DateTime mainWeek,
        required double secondUsed,
        required DateTime secondWeek,
        required double fableUsed,
        required DateTime fableReset,
      }) async {
        final subscriptions = await keptSubscriptions(builder);
        final second = (await subscriptions.add('Second', token)).id!;
        final machine = await MachineWorld.start(
          now: clock.now,
          subscriptions: subscriptions,
          accounts: GivenAccounts(
            claude: [weekWindow(used: mainUsed, resetsAt: mainWeek)],
            at: () => limitAt,
          ),
        );
        final world = await ResumeWorld.start(
          builder,
          questionWithin: _questionWithin,
          clock: clock,
          core: machine.core,
          terminals: machine.terminals,
          subscriptions: subscriptions,
          credentials: '${(await scratchFolder()).path}/credentials',
          startsOn: () async => second,
          rooms: machine.machine,
          models: await listing(
            'claude:\n'
            '  models:\n'
            '    Opus: claude-opus-5-5\n'
            '    Fable: claude-fable-5-2\n',
          ),
        );
        final agent = await world.idleAgent(session, model: 'Fable');
        machine.limits(agent.agentId, {
          'at': secondsOf(limitAt),
          'seven_day': {
            'used_percentage': secondUsed,
            'resets_at': secondsOf(secondWeek),
          },
          'model_scoped': [
            {
              'display_name': 'Fable',
              'utilization': fableUsed,
              'resets_at': fableReset.toIso8601String(),
            },
          ],
        });
        final events = machine.watching();
        await machine.machine.readProviders();
        await until(
          () =>
              events.lastOrNull?.machine?.providers
                  ?.expand(
                    (provider) =>
                        provider.subscriptions ?? <ProviderSubscription>[],
                  )
                  .any(
                    (row) =>
                        row.id == second &&
                        (row.windows ?? const <UsageWindow>[]).any(
                          (window) => window.kind == UsageWindowKind.model,
                        ),
                  ) ??
              false,
          what: 'Second\'s Fable week',
        );
        world.chats.agents.startsOn = machine.machine.startsOn;
        return (world: world, second: second, agent: agent);
      }

      group(
        "Given Main, whose account reads its week 40% used until Nov 30, models.yaml naming Opus and Fable, and a Fable chat on Second, whose status line reads its week 30% used until Nov 28, before Main's, and its Fable week 90% used until Nov 29 at 12:00,",
        () {
          final fableReset = DateTime.utc(2026, 11, 29, 12);
          late ResumeWorld world;
          late int second;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            (:world, :second, :agent) = await fableOnSecond(
              's500-fable-on-second',
              clock: FakeClock(limitAt),
              mainUsed: 40,
              mainWeek: DateTime.utc(2026, 11, 30),
              secondUsed: 30,
              secondWeek: DateTime.utc(2026, 11, 28),
              fableUsed: 90,
              fableReset: fableReset,
            );
          });

          group(
            'when its turn stops at 17:00 on its usage limit, which Claude says resets Nov 29 at 12:00, as Second\'s Fable week does, its new process reports in, and then an Opus chat launches,',
            () {
              late AgentView opus;

              setUpAll(() async {
                await world.writes(agent.path, [
                  usageLimit('limit', limitAt, fableReset),
                ]);
                await world.status(agent.agentId, 'error');
                await until(
                  () => runsFor(world, agent.chatId).length == 2,
                  what: 'the restart\'s run',
                );
                final back = latestTerminalOf(world, agent.chatId);
                await world.status(back, 'idle');
                await until(
                  () => world.typedInto(back).contains(resumeNote),
                  what: 'the resume note on its new process',
                );
                opus = await world.chats.launch(model: 'Opus');
              });

              test(
                'then the Fable chat runs on Main from here, where Fable has room (S500).',
                () {
                  expect(
                    world.chats.agents.chat(agent.chatId)?.subscriptionId,
                    isNull,
                  );
                },
              );

              test(
                'then the Opus chat starts on Second, its Fable week holding out Fable\'s chats alone (S500).',
                () {
                  expect(
                    world.chats.agents.chat(opus.chatId)?.subscriptionId,
                    second,
                  );
                },
              );
            },
          );
        },
      );

      group(
        "Given Main, whose account reads its week 40% used until Nov 30, models.yaml naming Opus and Fable, and a Fable chat on Second, whose status line reads its week 30% used until Nov 28, before Main's, and its Fable week 90% used until Nov 29 at 12:00,",
        () {
          final fableReset = DateTime.utc(2026, 11, 29, 12);
          late ResumeWorld world;
          late int second;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            (:world, :second, :agent) = await fableOnSecond(
              's500-fable-question-first',
              clock: FakeClock(limitAt),
              mainUsed: 40,
              mainWeek: DateTime.utc(2026, 11, 30),
              secondUsed: 30,
              secondWeek: DateTime.utc(2026, 11, 28),
              fableUsed: 90,
              fableReset: fableReset,
            );
          });

          group(
            "when Claude's limit question shows first, naming no window, then its line, which resets Nov 29 at 12:00 as Second's Fable week does, and then an Opus chat launches,",
            () {
              late AgentView opus;

              setUpAll(() async {
                final terminals = world.chats.terminals;
                terminals.onKeys = (terminal, keys) {
                  if (terminal == agent.agentId) {
                    terminals.screens[terminal] = claudeHeldScreen();
                  }
                };
                terminals.screens[agent.agentId] = claudeLimitScreen([
                  stopAndWait,
                  waitHere,
                ]);
                await world.status(agent.agentId, 'blocked');
                await until(
                  () =>
                      world.interruptionOf(agent.chatId)?.waitsFor ==
                      LimitWait.itsReset,
                  what: 'the limit its question told',
                );
                await world.writes(agent.path, [
                  usageLimit('limit', limitAt, fableReset),
                ]);
                await until(
                  () =>
                      world.interruptionOf(agent.chatId)?.resetsAt ==
                      fableReset,
                  what: 'its line\'s reset',
                );
                opus = await world.chats.launch(model: 'Opus');
              });

              test(
                "then the Opus chat starts on Second, its Fable week holding out Fable's chats alone (S500).",
                () {
                  expect(
                    world.chats.agents.chat(opus.chatId)?.subscriptionId,
                    second,
                  );
                },
              );

              test(
                "then the Fable chat's limit line, as its line corrects it, names Fable's own week, which resets Nov 29 at 12:00 (S502).",
                () {
                  expect(
                    [
                      for (final line in world.chats.agents.switchLinesOf(
                        agent.chatId,
                      ))
                        if (line.kind == ChatItemKind.limitReached)
                          [
                            line.subscriptionLine?.window,
                            line.subscriptionLine?.model,
                            line.subscriptionLine?.resetsAt,
                          ],
                    ],
                    [
                      [UsageWindowKind.model, 'Fable', fableReset],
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
