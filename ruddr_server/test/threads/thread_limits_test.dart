import 'dart:async';

import 'package:ruddr_server/src/agents/agent_service.dart' show LiveLine;
import 'package:ruddr_server/src/chats/chat_models.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show resumeLine, resumeNote;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeEnqueue,
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexPrompt,
        codexReply;
import '../chats/support/fake_clock.dart';
import '../chats/support/model_world.dart' show ModelStream;
import '../chats/support/relaunch_fixtures.dart'
    show antigravityErrorStep, antigravityStep;
import '../chats/support/resume_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../machine/support/machine_world.dart';
import '../machine/support/subscriptions.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;

typedef _Agent = ({String agentId, int chatId, String path});

/// A world's machine: its subscriptions, their credentials' file, its
/// accounts' windows and its rooms (mechanics only).
typedef _Machine = ({
  Subscriptions subscriptions,
  String credentials,
  GivenAccounts accounts,
  MachineWorld world,
});

/// A thread's answer is its agent's own words in the turn your message
/// there started, never its limit's notice (S549): the usage limit's line
/// stands in the thread in place of the agent's own words of it, as it
/// does in the chat, with the wait's and the switch's lines that came in
/// that turn, and Claude's informational line after its limit, "set to
/// continue automatically", draws nothing. When the turn goes on, on
/// another subscription or at the reset, what the agent writes then is
/// the thread's answer. Codex's limit never comes as words in its turn,
/// only in its turn's end, nor does Grok's, only in hc's error. So too a
/// lost connection's or capacity's tries in the thread's turn (S244): the
/// run's line stands in the thread for what they drew, the agent's error
/// and Ruddr's resume, and the try that gets through answers it.
void main() {
  final limitAt = DateTime.utc(2026, 12, 20, 17);
  const token = 'sk-ant-oat01-second-made-up';
  const question = 'Which licence fits the server?';
  const answer = 'Apache-2.0, for its patent grant.';
  const tagged = '[thread t1 · Licence] $question';
  const informational =
      'Usage limit reached · set to continue automatically at 9am';
  const spent = 'You have exhausted your quota on this model.';
  const tooLarge = 'API Error: Request is too large';
  const followUp = 'Include what it means for the client.';

  /// Claude's line ending a turn on its week's usage limit, at [at],
  /// resetting at [resetsAt], as Claude Code 2.1.353 writes it.
  String weekLimit(String id, DateTime at, DateTime resetsAt) => claudeApiError(
    id,
    'You\'ve hit your weekly limit · resets 9am',
    at,
    error: 'rate_limit',
    apiError: 'usage_limit_reached',
    resetsAt: resetsAt,
    rateLimitType: 'seven_day',
  );

  /// [items] as their kinds, texts, the subscriptions and resets their
  /// lines name, and their threads, in order.
  List<(ChatItemKind, String?, String?, DateTime?, int?)> shown(
    List<ChatItem> items,
  ) => [
    for (final item in items)
      (
        item.kind,
        item.text,
        item.subscriptionLine?.subscription,
        item.subscriptionLine?.resetsAt,
        item.threadId,
      ),
  ];

  withServerpod(
    'A thread\'s answer after a usage limit or a failed try',
    (builder, _) {
      /// Second kept with room, a Claude chat of [session] on Main, on a
      /// clock at 17:00, its account reading its week all used until
      /// [mainReset], each of its tails waiting on [tailPace] as it opens
      /// when given, and your thread "Licence" started in it from nothing
      /// with [question]: its world, its agent, the thread and its machine.
      Future<
        ({ResumeWorld world, _Agent agent, ChatThread thread, _Machine machine})
      >
      onMainWithSecond(
        String session,
        DateTime mainReset, {
        Future<void>? Function(int chatId)? tailPace,
      }) async {
        final clock = FakeClock(limitAt);
        final subscriptions = await keptSubscriptions(builder);
        await subscriptions.add('Second', token);
        final accounts = GivenAccounts(at: () => limitAt);
        final machine = await MachineWorld.start(
          now: clock.now,
          subscriptions: subscriptions,
          accounts: accounts,
        );
        final credentials = '${(await scratchFolder()).path}/credentials';
        final world = await ResumeWorld.start(
          builder,
          questionWithin: const Duration(seconds: 1),
          clock: clock,
          core: machine.core,
          terminals: machine.terminals,
          subscriptions: subscriptions,
          credentials: credentials,
          rooms: machine.machine,
          threads: true,
          tailPace: tailPace,
        );
        final agent = await world.idleAgent(session);
        accounts.claude = [weekWindow(used: 100, resetsAt: mainReset)];
        await machine.machine.readProviders();
        final thread = await world.threads!.begin(
          agent.chatId,
          question,
          topic: 'Licence',
        );
        return (
          world: world,
          agent: agent,
          thread: thread,
          machine: (
            subscriptions: subscriptions,
            credentials: credentials,
            accounts: accounts,
            world: machine,
          ),
        );
      }

      /// Claude in [agent], of [session], taking your words in the thread at
      /// 17:00, its turn meeting Main's week, resetting at [mainReset], with
      /// Claude's informational line after it, then hc's error; its new
      /// process on Second reporting in and going on with Ruddr's resume,
      /// and Claude answering [answer] and ending its turn: once the thread
      /// has read it.
      Future<void> claudeGoesOnOnSecond(
        ResumeWorld world,
        _Agent agent,
        String session,
        DateTime mainReset,
      ) async {
        await world.writes(agent.path, [
          claudePrompt('p1', tagged, limitAt),
          weekLimit(
            'limit',
            limitAt.add(const Duration(seconds: 10)),
            mainReset,
          ),
          claudeInformational(
            'note',
            informational,
            limitAt.add(const Duration(seconds: 10)),
            parent: 'limit',
          ),
        ]);
        world.clock.moveTo(limitAt.add(const Duration(seconds: 20)));
        await world.status(agent.agentId, 'error');
        await until(
          () => world.runsFor(agent.chatId).length == 2,
          what: 'the restart\'s run',
        );
        final back = world.latestTerminalOf(agent.chatId);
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
        await until(
          () => world.chats.agents.switchLinesOf(agent.chatId).length == 2,
          what: 'its switch\'s line',
        );
        await world.status(back, 'working');
        await world.writes(agent.path, [
          claudePrompt(
            'resume',
            resumeNote,
            limitAt.add(const Duration(seconds: 30)),
          ),
          claudeReply(
            'answer',
            answer,
            limitAt.add(const Duration(seconds: 40)),
            tokens: 9,
          ),
          claudeTurnEnd('end', limitAt.add(const Duration(seconds: 50))),
        ]);
        await world.readThrough(agent.chatId, agent.path);
        await world.threads!.written;
      }

      /// [agent]'s chat's switch lines kept with no thread, as a server
      /// before S549 kept them, and [world] stopped.
      Future<void> stoppedAsBeforeS549(ResumeWorld world, _Agent agent) async {
        await ChatSwitch.db.updateWhere(
          builder.build(),
          columnValues: (t) => [t.threadId(null)],
          where: (t) => t.chatId.equals(agent.chatId),
        );
        await world.close();
      }

      /// A server started again on stopped [world]'s hc, rows and clock,
      /// and on its [machine] where it had one, with its threads, once
      /// they've read on the runs it left going.
      Future<ResumeWorld> startedAgain(
        ResumeWorld world, {
        _Machine? machine,
      }) async {
        final again = await ResumeWorld.start(
          builder,
          questionWithin: const Duration(seconds: 1),
          clock: world.clock,
          core: world.chats.core,
          terminals: world.chats.terminals,
          subscriptions: machine?.subscriptions,
          credentials: machine?.credentials,
          rooms: machine?.world.machine,
          threads: true,
        );
        await again.threads!.written;
        return again;
      }

      group(
        'Given Second kept with room, a Claude chat on Main whose account reads its week all used until Dec 22 at 09:00, and your thread "Licence" started from nothing with "$question",',
        () {
          final mainReset = DateTime.utc(2026, 12, 22, 9);
          late ResumeWorld world;
          late _Agent agent;
          late ChatThread thread;

          setUpAll(() async {
            (:world, :agent, :thread, machine: _) = await onMainWithSecond(
              's549-switch',
              mainReset,
            );
          });

          group(
            'when Claude takes it, its turn meets Main\'s week with Claude\'s informational line "$informational" after it, its new process on Second goes on with Ruddr\'s resume, and Claude answers "$answer" and ends its turn,',
            () {
              final told = <LiveLine>[];
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;

              setUpAll(() async {
                final listening = world.chats.agents.liveLines.listen(
                  told.add,
                );
                addTearDown(listening.cancel);
                await claudeGoesOnOnSecond(
                  world,
                  agent,
                  's549-switch',
                  mainReset,
                );
                inThread = (await world.threads!.page(thread.id!)).items;
                inChat = (await world.chats.transcripts.page(
                  agent.chatId,
                )).items;
              });

              test(
                'then the thread holds your words, Main\'s limit\'s line in place of Claude\'s words of it, the switch\'s line to Second, Ruddr\'s resume and Claude\'s answer, each marked with it.',
                () {
                  expect(shown(inThread), [
                    (ChatItemKind.userText, question, null, null, thread.id),
                    (
                      ChatItemKind.limitReached,
                      null,
                      Subscriptions.main,
                      mainReset,
                      thread.id,
                    ),
                    (
                      ChatItemKind.switchedSubscription,
                      null,
                      'Second',
                      null,
                      thread.id,
                    ),
                    (ChatItemKind.notice, resumeLine, null, null, thread.id),
                    (ChatItemKind.assistantText, answer, null, null, thread.id),
                  ]);
                },
              );

              test(
                'then the chat\'s live lines brought the thread its copies of the limit\'s line and the switch\'s.',
                () {
                  expect(
                    [
                      for (final live in told)
                        if (live.chatId == agent.chatId &&
                            live.line.threadId == thread.id)
                          live.line.kind,
                    ],
                    [
                      ChatItemKind.limitReached,
                      ChatItemKind.switchedSubscription,
                    ],
                  );
                },
              );

              test(
                'then the chat keeps the thread\'s line, Main\'s limit\'s line and the switch\'s, its own, as before.',
                () {
                  expect(shown(inChat), [
                    (
                      ChatItemKind.threadLine,
                      'Licence',
                      null,
                      null,
                      thread.id,
                    ),
                    (
                      ChatItemKind.limitReached,
                      null,
                      Subscriptions.main,
                      mainReset,
                      null,
                    ),
                    (
                      ChatItemKind.switchedSubscription,
                      null,
                      'Second',
                      null,
                      null,
                    ),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given Second kept with room, a Claude chat on Main whose account reads its week all used until Dec 22 at 09:00, your thread "Licence" started from nothing with "$question", and its tails opening from now held,',
        () {
          final mainReset = DateTime.utc(2026, 12, 22, 9);
          final opening = Completer<void>();
          var holding = false;
          late ResumeWorld world;
          late _Agent agent;
          late ChatThread thread;

          setUpAll(() async {
            (:world, :agent, :thread, machine: _) = await onMainWithSecond(
              's549-switch-held',
              mainReset,
              tailPace: (_) => holding ? opening.future : null,
            );
            addTearDown(() {
              if (!opening.isCompleted) opening.complete();
            });
            holding = true;
          });

          group(
            'when Claude takes it, its turn meets Main\'s week, and its new process on Second reports in, its switch\'s line kept before that process\'s tail opens,',
            () {
              late List<ChatItem> inThread;

              setUpAll(() async {
                await world.writes(agent.path, [
                  claudePrompt('p1', tagged, limitAt),
                  weekLimit(
                    'limit',
                    limitAt.add(const Duration(seconds: 10)),
                    mainReset,
                  ),
                ]);
                world.clock.moveTo(limitAt.add(const Duration(seconds: 20)));
                await world.status(agent.agentId, 'error');
                await until(
                  () => world.runsFor(agent.chatId).length == 2,
                  what: 'the restart\'s run',
                );
                final back = world.latestTerminalOf(agent.chatId);
                await world.chats.labelSession(
                  back,
                  sessionId: 's549-switch-held',
                  path: agent.path,
                  source: 'resume',
                );
                await world.status(back, 'idle');
                await until(
                  () =>
                      world.chats.agents.switchLinesOf(agent.chatId).length ==
                      2,
                  what: 'its switch\'s line, its new process\'s tail held',
                );
                inThread = (await world.threads!.page(thread.id!)).items;
              });

              test(
                'then the thread holds the switch\'s line to Second after the limit\'s line, each marked with it.',
                () {
                  expect(shown(inThread), [
                    (ChatItemKind.userText, question, null, null, thread.id),
                    (
                      ChatItemKind.limitReached,
                      null,
                      Subscriptions.main,
                      mainReset,
                      thread.id,
                    ),
                    (
                      ChatItemKind.switchedSubscription,
                      null,
                      'Second',
                      null,
                      thread.id,
                    ),
                  ]);
                },
              );
            },
          );
        },
      );

      /// A Claude chat of [session] at rest with no subscription but Main,
      /// on a clock at 17:00, and your thread "Licence" started in it from
      /// nothing with [question]: its world, its agent and the thread.
      Future<({ResumeWorld world, _Agent agent, ChatThread thread})>
      claudeThread(String session) async {
        final world = await ResumeWorld.start(
          builder,
          questionWithin: const Duration(seconds: 1),
          clock: FakeClock(limitAt),
          threads: true,
        );
        final agent = await world.idleAgent(session);
        final thread = await world.threads!.begin(
          agent.chatId,
          question,
          topic: 'Licence',
        );
        return (world: world, agent: agent, thread: thread);
      }

      /// Claude in [agent] taking your words in the thread at 17:00, its turn
      /// meeting its usage limit, which Claude says resets at [reset], with
      /// Claude's informational line after it, then hc's error: once its
      /// limit's line is kept, and the thread has read its turn.
      Future<void> claudeMeetsLimit(
        ResumeWorld world,
        _Agent agent,
        DateTime reset,
      ) async {
        await world.writes(agent.path, [
          claudePrompt('p1', tagged, limitAt),
          weekLimit('limit', limitAt, reset),
          claudeInformational('note', informational, limitAt, parent: 'limit'),
        ]);
        await world.status(agent.agentId, 'error');
        await until(
          () => world.chats.agents.switchLinesOf(agent.chatId).isNotEmpty,
          what: 'its limit\'s line',
        );
        await world.readThrough(agent.chatId, agent.path);
        await world.threads!.written;
      }

      /// [world]'s clock coming to a minute past [reset], Ruddr's resume
      /// going into [agent]'s Claude, and Claude answering [answer] and
      /// ending its turn: once the thread has read it.
      Future<void> claudeAnswersAtReset(
        ResumeWorld world,
        _Agent agent,
        DateTime reset,
      ) async {
        final at = reset.add(const Duration(minutes: 1));
        world.clock.moveTo(at);
        await until(
          () => world.typedInto(agent.agentId).contains(resumeNote),
          what: 'the resume note',
        );
        await world.status(agent.agentId, 'working');
        await world.writes(agent.path, [
          claudePrompt('resume', resumeNote, at),
          claudeReply(
            'answer',
            answer,
            at.add(const Duration(seconds: 10)),
            tokens: 9,
          ),
          claudeTurnEnd('end', at.add(const Duration(seconds: 20))),
        ]);
        await world.readThrough(agent.chatId, agent.path);
        await world.threads!.written;
      }

      /// An Antigravity chat of [session] at rest, on a clock at now to the
      /// second, as hc dates a status by its own clock, which the world's
      /// runs from; the machine reading Antigravity's account, its Gemini
      /// Models' week used up until three hours on (S640's round 1);
      /// and your thread "Licence" started in it from nothing with
      /// [question]: its world, its agent, the thread, now and the reset.
      Future<
        ({
          ResumeWorld world,
          _Agent agent,
          ChatThread thread,
          DateTime now,
          DateTime reset,
        })
      >
      agyThread(String session) async {
        final now = DateTime.fromMillisecondsSinceEpoch(
          DateTime.now().millisecondsSinceEpoch ~/ 1000 * 1000,
          isUtc: true,
        );
        final reset = now.add(const Duration(hours: 3));
        final clock = FakeClock(now);
        final machine = await MachineWorld.start(
          now: clock.now,
          accounts: GivenAccounts(at: clock.now)
            ..antigravity = [
              weekWindow(
                used: 100,
                resetsAt: reset,
              ).copyWith(name: 'Gemini Models'),
            ],
        );
        await machine.machine.readProviders();
        final world = await ResumeWorld.start(
          builder,
          clock: clock,
          core: machine.core,
          terminals: machine.terminals,
          rooms: machine.machine,
          threads: true,
        );
        final agent = await world.idleAgent(
          session,
          kind: AgentKind.antigravity,
        );
        final thread = await world.threads!.begin(
          agent.chatId,
          question,
          topic: 'Licence',
        );
        return (
          world: world,
          agent: agent,
          thread: thread,
          now: now,
          reset: reset,
        );
      }

      /// agy in [agent] taking your words in the thread at [now], its turn
      /// stopping on its spent quota, its step in agy's words [spent], then
      /// hc saying so, Ruddr's clock a second past hc's as it reads it: once
      /// its limit's line and its wait's are kept, and the thread has read
      /// its turn.
      Future<void> agyMeetsQuota(
        ResumeWorld world,
        _Agent agent,
        DateTime now,
      ) async {
        await world.status(agent.agentId, 'working');
        await world.writes(agent.path, [
          antigravityStep(0, 'USER_INPUT', now, content: tagged),
          antigravityErrorStep(1, spent, now),
        ]);
        await world.readThrough(agent.chatId, agent.path);
        world.clock.moveTo(
          DateTime.now().toUtc().add(const Duration(seconds: 1)),
        );
        await world.status(agent.agentId, 'error', msg: spent);
        await until(
          () => world.chats.agents
              .switchLinesOf(agent.chatId)
              .any((line) => line.kind == ChatItemKind.limitWait),
          what: 'its wait\'s line',
        );
        await world.threads!.written;
      }

      group(
        'Given a Claude chat with no subscription but Main, and your thread "Licence" started from nothing with "$question",',
        () {
          final reset = DateTime.utc(2026, 12, 20, 19, 30);
          late ResumeWorld world;
          late _Agent agent;
          late ChatThread thread;

          setUpAll(() async {
            (:world, :agent, :thread) = await claudeThread('s549-wait');
          });

          group(
            'when Claude takes it and its turn meets its usage limit, which Claude says resets at 19:30, with Claude\'s informational line after it,',
            () {
              late List<ChatItem> inThread;
              late ChatThread after;

              setUpAll(() async {
                await claudeMeetsLimit(world, agent, reset);
                inThread = (await world.threads!.page(thread.id!)).items;
                after = world.threads!
                    .threadsOf(agent.chatId)
                    .singleWhere((each) => each.id == thread.id);
              });

              test(
                'then the thread holds your words and the limit\'s line resetting at 19:30, and no words of Claude\'s.',
                () {
                  expect(shown(inThread), [
                    (ChatItemKind.userText, question, null, null, thread.id),
                    (
                      ChatItemKind.limitReached,
                      null,
                      Subscriptions.main,
                      reset,
                      thread.id,
                    ),
                  ]);
                },
              );

              test(
                'then the thread counts no reply of Claude\'s, and doesn\'t wait on you.',
                () {
                  expect((after.replies, after.waitsOnYou), (0, false));
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat with no subscription but Main, whose turn on your thread "Licence"\'s "$question" met its usage limit, which Claude says resets at 19:30, with Claude\'s informational line after it,',
        () {
          final reset = DateTime.utc(2026, 12, 20, 19, 30);
          late ResumeWorld world;
          late _Agent agent;
          late ChatThread thread;

          setUpAll(() async {
            (:world, :agent, :thread) = await claudeThread('s549-reset');
            await claudeMeetsLimit(world, agent, reset);
          });

          group(
            'when the clock comes to 19:31, Ruddr\'s resume goes in, and Claude answers "$answer" and ends its turn,',
            () {
              late List<ChatItem> inThread;
              late ChatThread after;

              setUpAll(() async {
                await claudeAnswersAtReset(world, agent, reset);
                inThread = (await world.threads!.page(thread.id!)).items;
                after = world.threads!
                    .threadsOf(agent.chatId)
                    .singleWhere((each) => each.id == thread.id);
              });

              test(
                'then the thread holds Claude\'s answer after the limit\'s line and Ruddr\'s resume.',
                () {
                  expect(shown(inThread), [
                    (ChatItemKind.userText, question, null, null, thread.id),
                    (
                      ChatItemKind.limitReached,
                      null,
                      Subscriptions.main,
                      reset,
                      thread.id,
                    ),
                    (ChatItemKind.notice, resumeLine, null, null, thread.id),
                    (ChatItemKind.assistantText, answer, null, null, thread.id),
                  ]);
                },
              );

              test(
                'then the thread counts Claude\'s answer as its one reply, and waits on you.',
                () {
                  expect((after.replies, after.waitsOnYou), (1, true));
                },
              );
            },
          );
        },
      );

      group(
        'Given an Antigravity chat at rest, the machine reading its Gemini Models\' week used up until three hours on, and your thread "Licence" started from nothing with "$question",',
        () {
          late DateTime now;
          late DateTime reset;
          late ResumeWorld world;
          late _Agent agent;
          late ChatThread thread;

          setUpAll(() async {
            (:world, :agent, :thread, :now, :reset) = await agyThread(
              's549-agy-quota',
            );
          });

          group(
            'when agy takes it, its turn stops on its spent quota, its step in agy\'s words "$spent", and hc says so,',
            () {
              late List<ChatItem> inThread;
              late ChatThread after;

              setUpAll(() async {
                await agyMeetsQuota(world, agent, now);
                inThread = (await world.threads!.page(thread.id!)).items;
                after = world.threads!
                    .threadsOf(agent.chatId)
                    .singleWhere((each) => each.id == thread.id);
              });

              test(
                'then the thread holds your words, the limit\'s line with its reset in place of agy\'s notice, and its wait on Main, as a Claude chat\'s on Main alone (S640), and no words of agy\'s.',
                () {
                  expect(shown(inThread), [
                    (ChatItemKind.userText, question, null, null, thread.id),
                    (
                      ChatItemKind.limitReached,
                      null,
                      Subscriptions.main,
                      reset,
                      thread.id,
                    ),
                    (
                      ChatItemKind.limitWait,
                      null,
                      Subscriptions.main,
                      null,
                      thread.id,
                    ),
                  ]);
                },
              );

              test(
                'then the thread counts no reply of agy\'s, and doesn\'t wait on you.',
                () {
                  expect((after.replies, after.waitsOnYou), (0, false));
                },
              );
            },
          );
        },
      );

      group(
        'Given an Antigravity chat, the machine reading its Gemini Models\' week used up until three hours on, whose turn on your thread "Licence"\'s "$question" stopped on its spent quota, its step in agy\'s words "$spent", and hc saying so,',
        () {
          late DateTime reset;
          late ResumeWorld world;
          late _Agent agent;
          late ChatThread thread;

          setUpAll(() async {
            final DateTime now;
            (:world, :agent, :thread, :now, :reset) = await agyThread(
              's549-agy-reset',
            );
            await agyMeetsQuota(world, agent, now);
          });

          group(
            'when the clock comes to a minute past the reset, Ruddr\'s resume goes in, and agy answers "$answer",',
            () {
              late List<ChatItem> inThread;
              late ChatThread after;

              setUpAll(() async {
                final at = reset.add(const Duration(minutes: 1));
                world.clock.moveTo(at);
                await until(
                  () => world.typedInto(agent.agentId).contains(resumeNote),
                  what: 'the resume note',
                );
                await world.status(agent.agentId, 'working');
                await world.writes(agent.path, [
                  antigravityStep(2, 'USER_INPUT', at, content: resumeNote),
                  antigravityStep(
                    3,
                    'PLANNER_RESPONSE',
                    at,
                    content: answer,
                    model: 'gemini-made-up',
                  ),
                ]);
                await world.readThrough(agent.chatId, agent.path);
                await world.threads!.written;
                inThread = (await world.threads!.page(thread.id!)).items;
                after = world.threads!
                    .threadsOf(agent.chatId)
                    .singleWhere((each) => each.id == thread.id);
              });

              test(
                'then the thread holds agy\'s answer after the limit\'s line, its wait on Main (S640) and Ruddr\'s resume.',
                () {
                  expect(shown(inThread), [
                    (ChatItemKind.userText, question, null, null, thread.id),
                    (
                      ChatItemKind.limitReached,
                      null,
                      Subscriptions.main,
                      reset,
                      thread.id,
                    ),
                    (
                      ChatItemKind.limitWait,
                      null,
                      Subscriptions.main,
                      null,
                      thread.id,
                    ),
                    (ChatItemKind.notice, resumeLine, null, null, thread.id),
                    (ChatItemKind.assistantText, answer, null, null, thread.id),
                  ]);
                },
              );

              test(
                'then the thread counts agy\'s answer as its one reply, and waits on you.',
                () {
                  expect((after.replies, after.waitsOnYou), (1, true));
                },
              );
            },
          );
        },
      );

      /// Claude in [agent] taking your words in the thread at 17:00, its
      /// request failing then in its API error line [words], of [error] and
      /// [apiError], hc's error on it told first, as Claude's StopFailure
      /// comes before its line; then its next try, at the time Ruddr gives
      /// it, going in and answering [answer], its turn ending: once its run
      /// of tries ended, and the thread has read its turn.
      Future<void> nextTryAnswers(
        ResumeWorld world,
        _Agent agent, {
        required String words,
        required String error,
        String? apiError,
      }) async {
        await world.writes(agent.path, [claudePrompt('p1', tagged, limitAt)]);
        await until(
          () =>
              world.chats.agents
                  .recordOf(agent.chatId)
                  ?.liveTerminal
                  ?.begunAt ==
              limitAt,
          what: 'its turn',
        );
        await world.status(agent.agentId, 'error');
        await world.writes(agent.path, [
          claudeApiError(
            'e0',
            words,
            limitAt,
            error: error,
            apiError: apiError,
          ),
        ]);
        await until(
          () => world.interruptionOf(agent.chatId) != null,
          what: 'its stop',
        );
        final next = world.interruptionOf(agent.chatId)!.nextTryAt!;
        world.clock.moveTo(next);
        await until(
          () => world.typedInto(agent.agentId).contains(resumeNote),
          what: 'its try',
        );
        await world.status(agent.agentId, 'working');
        await world.writes(agent.path, [
          claudePrompt('n1', resumeNote, next),
          claudeReply(
            'r1',
            answer,
            next.add(const Duration(seconds: 30)),
            tokens: 9,
          ),
          claudeTurnEnd('end', next.add(const Duration(minutes: 1))),
        ]);
        await world.status(agent.agentId, 'idle');
        await until(
          () => world.chats.agents.lostConnectionOf(agent.chatId) == null,
          what: 'its run\'s end',
        );
        await world.readThrough(agent.chatId, agent.path);
        await world.threads!.written;
      }

      group(
        'Given a Claude chat and your thread "Licence" started from nothing with "$question",',
        () {
          late ResumeWorld world;
          late _Agent agent;
          late ChatThread thread;

          setUpAll(() async {
            (:world, :agent, :thread) = await claudeThread('s549-lost');
          });

          group(
            'when Claude takes it at 17:00, its request fails on a lost connection, "API Error: Connection refused", and its next try answers "$answer" and ends its turn,',
            () {
              late List<ChatItem> inThread;
              late ChatThread after;

              setUpAll(() async {
                await nextTryAnswers(
                  world,
                  agent,
                  words: 'API Error: Connection refused',
                  error: 'server_error',
                  apiError: 'connection_failed',
                );
                inThread = (await world.threads!.page(thread.id!)).items;
                after = world.threads!
                    .threadsOf(agent.chatId)
                    .singleWhere((each) => each.id == thread.id);
              });

              test(
                'then the thread holds your words, the lost connection\'s line in place of its try\'s, and Claude\'s answer, each marked with it.',
                () {
                  expect(
                    [
                      for (final item in inThread)
                        (
                          item.kind,
                          item.text,
                          item.lostConnection?.cause,
                          item.threadId,
                        ),
                    ],
                    [
                      (ChatItemKind.userText, question, null, thread.id),
                      (
                        ChatItemKind.lostConnection,
                        null,
                        InterruptionCause.connection,
                        thread.id,
                      ),
                      (ChatItemKind.assistantText, answer, null, thread.id),
                    ],
                  );
                },
              );

              test(
                'then the thread counts Claude\'s answer as its one reply, and waits on you.',
                () {
                  expect((after.replies, after.waitsOnYou), (1, true));
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat and your thread "Licence" started from nothing with "$question",',
        () {
          late ResumeWorld world;
          late _Agent agent;
          late ChatThread thread;

          setUpAll(() async {
            (:world, :agent, :thread) = await claudeThread('s549-capacity');
          });

          group(
            'when Claude takes it at 17:00, its request fails on capacity, "API Error: Repeated 529 Overloaded errors", and its next try answers "$answer" and ends its turn,',
            () {
              late List<ChatItem> inThread;
              late ChatThread after;

              setUpAll(() async {
                await nextTryAnswers(
                  world,
                  agent,
                  words: 'API Error: Repeated 529 Overloaded errors',
                  error: 'server_error',
                );
                inThread = (await world.threads!.page(thread.id!)).items;
                after = world.threads!
                    .threadsOf(agent.chatId)
                    .singleWhere((each) => each.id == thread.id);
              });

              test(
                'then the thread holds your words, the run\'s line in place of its try\'s, and Claude\'s answer, each marked with it.',
                () {
                  expect(
                    [
                      for (final item in inThread)
                        (
                          item.kind,
                          item.text,
                          item.lostConnection?.cause,
                          item.threadId,
                        ),
                    ],
                    [
                      (ChatItemKind.userText, question, null, thread.id),
                      (
                        ChatItemKind.lostConnection,
                        null,
                        InterruptionCause.capacity,
                        thread.id,
                      ),
                      (ChatItemKind.assistantText, answer, null, thread.id),
                    ],
                  );
                },
              );

              test(
                'then the thread counts Claude\'s answer as its one reply, and waits on you.',
                () {
                  expect((after.replies, after.waitsOnYou), (1, true));
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat with no subscription but Main, whose turn on your thread "Licence"\'s "$question" met its usage limit, which Claude says resets at 19:30, with Claude\'s informational line after it, and went on at 19:31 with Ruddr\'s resume and Claude\'s answer "$answer", its limit\'s line kept with no thread, as a server before S549 kept it, and the server stopped,',
        () {
          final reset = DateTime.utc(2026, 12, 20, 19, 30);
          late ResumeWorld first;
          late _Agent agent;
          late ChatThread thread;

          setUpAll(() async {
            (world: first, :agent, :thread) = await claudeThread('s549-before');
            await claudeMeetsLimit(first, agent, reset);
            await claudeAnswersAtReset(first, agent, reset);
            await stoppedAsBeforeS549(first, agent);
          });

          group(
            'when the server starts again on the same hc and rows, and the thread is opened,',
            () {
              late List<ChatItem> inThread;

              setUpAll(() async {
                final world = await startedAgain(first);
                inThread = (await world.threads!.page(thread.id!)).items;
              });

              test(
                'then the thread holds the limit\'s line in place of Claude\'s words of it, Ruddr\'s resume and Claude\'s answer.',
                () {
                  expect(shown(inThread), [
                    (ChatItemKind.userText, question, null, null, thread.id),
                    (
                      ChatItemKind.limitReached,
                      null,
                      Subscriptions.main,
                      reset,
                      thread.id,
                    ),
                    (ChatItemKind.notice, resumeLine, null, null, thread.id),
                    (ChatItemKind.assistantText, answer, null, null, thread.id),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given Second kept with room, a Claude chat on Main whose account reads its week all used until Dec 22 at 09:00, whose turn on your thread "Licence"\'s "$question" met Main\'s week and went on at once on Second, Claude answering "$answer", its limit\'s and its switch\'s lines kept with no thread, as a server before S549 kept them, and the server stopped,',
        () {
          final mainReset = DateTime.utc(2026, 12, 22, 9);
          late ResumeWorld first;
          late ChatThread thread;

          setUpAll(() async {
            final _Agent agent;
            (world: first, :agent, :thread, machine: _) =
                await onMainWithSecond('s549-before-switch', mainReset);
            await claudeGoesOnOnSecond(
              first,
              agent,
              's549-before-switch',
              mainReset,
            );
            await stoppedAsBeforeS549(first, agent);
          });

          group(
            'when the server starts again on the same hc and rows, and the thread is opened,',
            () {
              late List<ChatItem> inThread;

              setUpAll(() async {
                final world = await startedAgain(first);
                inThread = (await world.threads!.page(thread.id!)).items;
              });

              test(
                'then the thread holds Main\'s limit\'s line in place of Claude\'s words of it, the switch\'s line to Second, Ruddr\'s resume and Claude\'s answer.',
                () {
                  expect(shown(inThread), [
                    (ChatItemKind.userText, question, null, null, thread.id),
                    (
                      ChatItemKind.limitReached,
                      null,
                      Subscriptions.main,
                      mainReset,
                      thread.id,
                    ),
                    (
                      ChatItemKind.switchedSubscription,
                      null,
                      'Second',
                      null,
                      thread.id,
                    ),
                    (ChatItemKind.notice, resumeLine, null, null, thread.id),
                    (ChatItemKind.assistantText, answer, null, null, thread.id),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given Second kept with room, a Claude chat on Main whose account reads its week all used until Dec 22 at 09:00, whose turn on your thread "Licence"\'s "$question" met Main\'s week and went on at once on Second, Claude answering "$answer", its limit\'s and its switch\'s lines kept with no thread, as a server before S549 kept them, and the server started again,',
        () {
          final mainReset = DateTime.utc(2026, 12, 22, 9);
          late ResumeWorld world;
          late _Agent agent;
          late ChatThread thread;
          late _Machine machine;

          setUpAll(() async {
            final ResumeWorld first;
            (world: first, :agent, :thread, :machine) = await onMainWithSecond(
              's549-before-pick',
              mainReset,
            );
            await claudeGoesOnOnSecond(
              first,
              agent,
              's549-before-pick',
              mainReset,
            );
            await stoppedAsBeforeS549(first, agent);
            world = await startedAgain(first, machine: machine);
          });

          group(
            'when Main\'s week has reset, Claude rests on Second, you pick Main for the chat, its new process on Main reports in at rest, and the thread is opened,',
            () {
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;

              setUpAll(() async {
                world.clock.moveTo(mainReset.add(const Duration(hours: 1)));
                machine.accounts.claude = [
                  weekWindow(
                    used: 40,
                    resetsAt: mainReset.add(const Duration(days: 7)),
                  ),
                ];
                await machine.world.machine.readProviders();
                await world.status(
                  world.latestTerminalOf(agent.chatId),
                  'idle',
                );
                await world.chats.agents.pickSubscription(agent.chatId, null);
                await until(
                  () => world.runsFor(agent.chatId).length == 3,
                  what: 'its process on Main',
                );
                await world.status(
                  world.latestTerminalOf(agent.chatId),
                  'idle',
                );
                await until(
                  () =>
                      world.chats.agents
                          .switchLinesOf(agent.chatId)
                          .where(
                            (line) =>
                                line.kind == ChatItemKind.switchedSubscription,
                          )
                          .length ==
                      2,
                  what: 'the switch\'s line to Main',
                );
                inThread = (await world.threads!.page(thread.id!)).items;
                inChat = (await world.chats.transcripts.page(
                  agent.chatId,
                )).items;
              });

              test(
                'then the chat holds the switches\' lines to Second and to Main, its own.',
                () {
                  expect(
                    [
                      for (final item in inChat)
                        if (item.kind == ChatItemKind.switchedSubscription)
                          (item.subscriptionLine?.subscription, item.threadId),
                    ],
                    [('Second', null), (Subscriptions.main, null)],
                  );
                },
              );

              test(
                'then the thread holds Main\'s limit\'s line, the switch\'s line to Second, Ruddr\'s resume and Claude\'s answer, and never the switch to Main you made after.',
                () {
                  expect(shown(inThread), [
                    (ChatItemKind.userText, question, null, null, thread.id),
                    (
                      ChatItemKind.limitReached,
                      null,
                      Subscriptions.main,
                      mainReset,
                      thread.id,
                    ),
                    (
                      ChatItemKind.switchedSubscription,
                      null,
                      'Second',
                      null,
                      thread.id,
                    ),
                    (ChatItemKind.notice, resumeLine, null, null, thread.id),
                    (ChatItemKind.assistantText, answer, null, null, thread.id),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat with no subscription but Main, whose turn on your thread "Licence"\'s "$question" met its usage limit, which Claude says resets at 19:30, and waits for it, a server before S549 having counted Claude\'s words of the limit as the thread\'s reply, its limit\'s line kept with no thread, and the server stopped,',
        () {
          final reset = DateTime.utc(2026, 12, 20, 19, 30);
          late ResumeWorld first;
          late _Agent agent;
          late ChatThread thread;

          setUpAll(() async {
            (world: first, :agent, :thread) = await claudeThread(
              's549-before-count',
            );
            await claudeMeetsLimit(first, agent, reset);
            // As a server before S549 counted it: Claude's words of its
            // limit its thread's reply, its turn answered.
            final session = builder.build();
            final row = (await ChatThread.db.findById(session, thread.id!))!;
            await ChatThread.db.updateRow(
              session,
              row.copyWith(
                replies: row.replies + 1,
                lastAt: limitAt,
                agentAt: limitAt,
                lastByAgent: true,
              ),
            );
            await ThreadSpan.db.updateWhere(
              session,
              columnValues: (t) => [t.answered(true)],
              where: (t) =>
                  t.threadId.equals(thread.id!) &
                  t.kind.equals(ThreadSpanKind.turn),
            );
            await stoppedAsBeforeS549(first, agent);
          });

          group(
            'when the server starts again on the same hc and rows,',
            () {
              late ChatThread after;
              late List<ChatItem> inThread;

              setUpAll(() async {
                final world = await startedAgain(first);
                after = world.threads!
                    .threadsOf(agent.chatId)
                    .singleWhere((each) => each.id == thread.id);
                inThread = (await world.threads!.page(thread.id!)).items;
              });

              test(
                'then the thread counts no reply of Claude\'s, and doesn\'t wait on you.',
                () {
                  expect((after.replies, after.waitsOnYou), (0, false));
                },
              );

              test(
                'then the thread holds your words and the limit\'s line in place of Claude\'s words of it.',
                () {
                  expect(shown(inThread), [
                    (ChatItemKind.userText, question, null, null, thread.id),
                    (
                      ChatItemKind.limitReached,
                      null,
                      Subscriptions.main,
                      reset,
                      thread.id,
                    ),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat with no subscription but Main, whose turn on your thread "Licence"\'s "$question" met its usage limit, which Claude says resets at 19:30, and waits for it, your "$followUp" written in the thread at 17:30 and held in Claude\'s queue, a server before S549 having counted Claude\'s words of the limit as the thread\'s reply, its limit\'s line kept with no thread, and the server stopped,',
        () {
          final reset = DateTime.utc(2026, 12, 20, 19, 30);
          final followUpAt = limitAt.add(const Duration(minutes: 30));
          late ResumeWorld first;
          late _Agent agent;
          late ChatThread thread;

          setUpAll(() async {
            (world: first, :agent, :thread) = await claudeThread(
              's549-before-queued',
            );
            await claudeMeetsLimit(first, agent, reset);
            first.clock.moveTo(followUpAt);
            await first.threads!.write(thread.id!, followUp);
            await first.writes(agent.path, [
              claudeEnqueue('[thread t1 · Licence] $followUp', followUpAt),
            ]);
            await first.readThrough(agent.chatId, agent.path);
            // As a server before S549 counted it: Claude's words of its
            // limit its thread's reply, its turn answered, your follow-up
            // its last message still.
            final session = builder.build();
            final row = (await ChatThread.db.findById(session, thread.id!))!;
            await ChatThread.db.updateRow(
              session,
              row.copyWith(replies: row.replies + 1, agentAt: limitAt),
            );
            await ThreadSpan.db.updateWhere(
              session,
              columnValues: (t) => [t.answered(true)],
              where: (t) =>
                  t.threadId.equals(thread.id!) &
                  t.kind.equals(ThreadSpanKind.turn),
            );
            await stoppedAsBeforeS549(first, agent);
          });

          group(
            'when the server starts again on the same hc and rows,',
            () {
              late ChatThread after;

              setUpAll(() async {
                final world = await startedAgain(first);
                after = world.threads!
                    .threadsOf(agent.chatId)
                    .singleWhere((each) => each.id == thread.id);
              });

              test(
                'then the thread\'s latest message is your follow-up, at 17:30.',
                () {
                  expect(
                    (after.lastAt, after.lastByAgent),
                    (followUpAt, false),
                  );
                },
              );

              test(
                'then the thread counts your follow-up alone among its replies, and doesn\'t wait on you.',
                () {
                  expect((after.replies, after.waitsOnYou), (1, false));
                },
              );
            },
          );
        },
      );

      group(
        'Given a Codex chat, the machine reading Codex\'s account, its week full, resetting at 19:00, and your thread "Licence" started from nothing with "$question",',
        () {
          final reset = DateTime.utc(2026, 12, 20, 19);
          late ResumeWorld world;
          late _Agent agent;
          late ChatThread thread;

          setUpAll(() async {
            final clock = FakeClock(limitAt);
            final machine = await MachineWorld.start(
              now: clock.now,
              accounts: GivenAccounts(at: clock.now)
                ..codex = [weekWindow(used: 100, resetsAt: reset)],
            );
            await machine.machine.readProviders();
            world = await ResumeWorld.start(
              builder,
              clock: clock,
              rooms: machine.machine,
              threads: true,
            );
            agent = await world.idleAgent('s549-codex', kind: AgentKind.codex);
            thread = await world.threads!.begin(
              agent.chatId,
              question,
              topic: 'Licence',
            );
          });

          group(
            'when Codex takes it, its turn ends failed on its usage limit, the clock comes to the reset, Ruddr\'s resume goes in, and Codex answers "$answer" and ends its turn,',
            () {
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;
              late ChatThread after;

              setUpAll(() async {
                // Ruddr reads Codex's failure a second after Codex writes
                // it, its clock running on.
                world.clock.moveTo(limitAt.add(const Duration(seconds: 2)));
                await world.writes(agent.path, [
                  codexPrompt('p1', tagged, limitAt),
                  codexFailedEnd(
                    limitAt.add(const Duration(seconds: 1)),
                    'usage_limit_exceeded',
                  ),
                ]);
                await world.status(agent.agentId, 'error');
                await until(
                  () => world.interruptionOf(agent.chatId)?.nextTryAt != null,
                  what: 'its wait for the reset',
                );
                final next = world.interruptionOf(agent.chatId)!.nextTryAt!;
                world.clock.moveTo(next);
                await until(
                  () => world.typedInto(agent.agentId).contains(resumeNote),
                  what: 'the resume note',
                );
                await world.status(agent.agentId, 'working');
                await world.writes(agent.path, [
                  codexPrompt('n1', resumeNote, next),
                  codexReply(
                    'r1',
                    answer,
                    next.add(const Duration(seconds: 5)),
                  ),
                  codexTurnEnd(next.add(const Duration(seconds: 10))),
                ]);
                await world.readThrough(agent.chatId, agent.path);
                await world.threads!.written;
                inThread = (await world.threads!.page(thread.id!)).items;
                inChat = (await world.chats.transcripts.page(
                  agent.chatId,
                )).items;
                after = world.threads!
                    .threadsOf(agent.chatId)
                    .singleWhere((each) => each.id == thread.id);
              });

              test(
                'then the thread holds your words, the limit\'s line resetting at 19:00, its wait on Main (S640), Ruddr\'s resume and Codex\'s answer, each marked with it.',
                () {
                  expect(shown(inThread), [
                    (ChatItemKind.userText, question, null, null, thread.id),
                    (
                      ChatItemKind.limitReached,
                      null,
                      Subscriptions.main,
                      reset,
                      thread.id,
                    ),
                    (
                      ChatItemKind.limitWait,
                      null,
                      Subscriptions.main,
                      null,
                      thread.id,
                    ),
                    (ChatItemKind.notice, resumeLine, null, null, thread.id),
                    (ChatItemKind.assistantText, answer, null, null, thread.id),
                  ]);
                },
              );

              test(
                'then the thread counts Codex\'s answer as its one reply, and waits on you.',
                () {
                  expect((after.replies, after.waitsOnYou), (1, true));
                },
              );

              test(
                'then the chat holds the thread\'s line, the limit\'s line and its wait on Main (S640), its own, and none of Codex\'s answer.',
                () {
                  expect(shown(inChat), [
                    (
                      ChatItemKind.threadLine,
                      'Licence',
                      null,
                      null,
                      thread.id,
                    ),
                    (
                      ChatItemKind.limitReached,
                      null,
                      Subscriptions.main,
                      reset,
                      null,
                    ),
                    (
                      ChatItemKind.limitWait,
                      null,
                      Subscriptions.main,
                      null,
                      null,
                    ),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat and your thread "Licence" started from nothing with "$question",',
        () {
          late ResumeWorld world;
          late _Agent agent;
          late ChatThread thread;

          setUpAll(() async {
            (:world, :agent, :thread) = await claudeThread('s549-too-large');
          });

          group(
            'when Claude takes it at 17:00, and its request fails as too large, "$tooLarge",',
            () {
              late List<ChatItem> inThread;
              late ChatThread after;

              setUpAll(() async {
                await world.writes(agent.path, [
                  claudePrompt('p1', tagged, limitAt),
                  claudeApiError(
                    'e1',
                    tooLarge,
                    limitAt.add(const Duration(seconds: 1)),
                    error: 'invalid_request',
                    apiError: 'prompt_too_long',
                  ),
                ]);
                await world.readThrough(agent.chatId, agent.path);
                await world.threads!.written;
                inThread = (await world.threads!.page(thread.id!)).items;
                after = world.threads!
                    .threadsOf(agent.chatId)
                    .singleWhere((each) => each.id == thread.id);
              });

              test(
                'then the thread counts no reply of Claude\'s, and doesn\'t wait on you.',
                () {
                  expect((after.replies, after.waitsOnYou), (0, false));
                },
              );

              test(
                'then the thread draws the error\'s words as Claude\'s, as its chat draws them (S146).',
                () {
                  expect(shown(inThread), [
                    (ChatItemKind.userText, question, null, null, thread.id),
                    (
                      ChatItemKind.assistantText,
                      tooLarge,
                      null,
                      null,
                      thread.id,
                    ),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat with no subscription but Main, your thread "Licence" started from nothing with "$question", and a device watching the chat,',
        () {
          final reset = DateTime.utc(2026, 12, 20, 19, 30);
          final events = <ChatEvent>[];
          late ResumeWorld world;
          late _Agent agent;
          late ChatThread thread;

          setUpAll(() async {
            (:world, :agent, :thread) = await claudeThread('s549-watched');
            final watching = world.chats.streams
                .watch(agent.chatId)
                .listen(events.add);
            addTearDown(watching.cancel);
            await until(
              () => events.any((event) => event.kind == ChatEventKind.resync),
              what: 'the watch\'s first page',
            );
          });

          group(
            'when Claude takes it, and its turn meets its usage limit, which Claude says resets at 19:30, with Claude\'s informational line after it,',
            () {
              late List<ChatItemKind> told;

              setUpAll(() async {
                List<ChatItem> inThread() => [
                  for (final event in events)
                    for (final item in event.items ?? const <ChatItem>[])
                      if (item.threadId == thread.id) item,
                ];
                await claudeMeetsLimit(world, agent, reset);
                await until(
                  () => inThread().any(
                    (item) => item.kind == ChatItemKind.limitReached,
                  ),
                  what: 'the limit\'s line in the watch',
                );
                told = [
                  for (final item in inThread())
                    if (item.kind == ChatItemKind.assistantText ||
                        item.kind == ChatItemKind.limitReached)
                      item.kind,
                ];
              });

              test(
                'then the watch brought the thread the limit\'s line, and never Claude\'s words of it.',
                () {
                  expect(told, [ChatItemKind.limitReached]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat with no subscription but Main, your thread "Licence" started from nothing with "$question", and a device watching the chats\' models, holding the chat\'s,',
        () {
          final reset = DateTime.utc(2026, 12, 20, 19, 30);
          late ResumeWorld world;
          late _Agent agent;
          late ModelStream device;

          setUpAll(() async {
            (:world, :agent, thread: _) = await claudeThread('s549-modeled');
            final models = ChatModels(
              agents: world.chats.agents,
              list: world.chats.list,
              transcripts: world.chats.transcripts,
              threads: world.threads,
            )..start();
            addTearDown(models.close);
            device = ModelStream(models.watch());
            await device.modelOf(agent.chatId);
          });

          group(
            'when Claude takes it, and its turn meets its usage limit, which Claude says resets at 19:30, with Claude\'s informational line after it,',
            () {
              late List<ChatItemKind> told;

              setUpAll(() async {
                List<ChatItem> inChat() => [
                  for (final event in device.events)
                    if (event.chatId == agent.chatId)
                      for (final item in event.items ?? const <ChatItem>[])
                        item,
                ];
                await claudeMeetsLimit(world, agent, reset);
                await until(
                  () => inChat().any(
                    (item) => item.kind == ChatItemKind.limitReached,
                  ),
                  what: 'the limit\'s line in the models',
                );
                told = [
                  for (final item in inChat())
                    if (item.kind == ChatItemKind.assistantText ||
                        item.kind == ChatItemKind.limitReached)
                      item.kind,
                ];
              });

              test(
                'then the models brought the limit\'s line, the chat\'s and the thread\'s, and never Claude\'s words of it.',
                () {
                  expect(told, [
                    ChatItemKind.limitReached,
                    ChatItemKind.limitReached,
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat with no subscription but Main,',
        () {
          final reset = DateTime.utc(2026, 12, 20, 19, 30);
          late ResumeWorld world;
          late _Agent agent;

          setUpAll(() async {
            world = await ResumeWorld.start(
              builder,
              questionWithin: const Duration(seconds: 1),
              clock: FakeClock(limitAt),
            );
            agent = await world.idleAgent('s549-chat');
          });

          test(
            'when your message in the chat meets its usage limit, which Claude says resets at 19:30, with Claude\'s informational line after it, '
            'then the chat shows your words and the limit\'s line in place of Claude\'s, and nothing of Claude\'s informational line.',
            () async {
              await world.writes(agent.path, [
                claudePrompt('p1', question, limitAt),
                weekLimit('limit', limitAt, reset),
                claudeInformational(
                  'note',
                  informational,
                  limitAt,
                  parent: 'limit',
                ),
              ]);
              await world.status(agent.agentId, 'error');
              await until(
                () => world.chats.agents.switchLinesOf(agent.chatId).isNotEmpty,
                what: 'its limit\'s line',
              );
              await world.readThrough(agent.chatId, agent.path);
              final inChat = (await world.chats.transcripts.page(
                agent.chatId,
              )).items;

              expect(shown(inChat), [
                (ChatItemKind.userText, question, null, null, null),
                (
                  ChatItemKind.limitReached,
                  null,
                  Subscriptions.main,
                  reset,
                  null,
                ),
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude chat with no subscription but Main, whose turn on your thread "Licence"\'s "$question" met its usage limit, which Claude says resets at 19:30, and waits for it,',
        () {
          final reset = DateTime.utc(2026, 12, 20, 19, 30);
          late ResumeWorld world;
          late _Agent agent;
          late ChatThread thread;

          setUpAll(() async {
            (:world, :agent, :thread) = await claudeThread('l689-thread');
            await claudeMeetsLimit(world, agent, reset);
          });

          group(
            'when your "$followUp" written there at 17:20 is refused by the same limit,',
            () {
              final again = limitAt.add(const Duration(minutes: 20));
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;

              setUpAll(() async {
                await world.status(agent.agentId, 'working');
                await world.writes(agent.path, [
                  claudePrompt('p2', '[thread t1 · Licence] $followUp', again),
                  weekLimit('again', again, reset),
                ]);
                await world.status(agent.agentId, 'error');
                await until(
                  () => world.chats.agents.keepsLimit(agent.chatId, at: again),
                  what: 'its refusal',
                );
                await world.readThrough(agent.chatId, agent.path);
                await world.threads!.written;
                inThread = (await world.threads!.page(thread.id!)).items;
                inChat = (await world.chats.transcripts.page(
                  agent.chatId,
                )).items;
              });

              test(
                'then the thread holds the limit\'s line under each of your words (S855).',
                () {
                  expect(shown(inThread), [
                    (ChatItemKind.userText, question, null, null, thread.id),
                    (
                      ChatItemKind.limitReached,
                      null,
                      Subscriptions.main,
                      reset,
                      thread.id,
                    ),
                    (ChatItemKind.userText, followUp, null, null, thread.id),
                    (
                      ChatItemKind.limitReached,
                      null,
                      Subscriptions.main,
                      reset,
                      thread.id,
                    ),
                  ]);
                },
              );

              test(
                'then the chat holds the limit\'s line at each of the two.',
                () {
                  expect(
                    inChat
                        .where((item) => item.kind == ChatItemKind.limitReached)
                        .map((item) => item.at),
                    [limitAt, again],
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
