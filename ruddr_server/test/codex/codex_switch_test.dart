import 'dart:io';

import 'package:ruddr_server/src/chats/auto_resume.dart' show usageResetOf;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_folders.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../chats/support/resume_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../machine/support/machine_world.dart';
import '../machine/support/subscriptions.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;

/// Codex's switch at a limit (S572; subscriptions.md, *The switch, at the
/// limit*, *Codex's subscriptions*: the contract's, as Claude's and
/// Grok's): a Codex chat whose week runs out goes on at once on its
/// login with room, its process restarted in that login's home, its
/// session resumed as it ran, then "Continue where you stopped.", its two
/// lines saying what ran out and where it went. One pinned where it runs
/// waits for its reset there.
void main() {
  final limitAt = DateTime.utc(2026, 12, 23, 17);
  final mainReset = DateTime.utc(2026, 12, 26, 20, 55);
  final secondReset = DateTime.utc(2026, 12, 28, 9);

  /// The `terminal.run`s [world]'s hc was asked for chat [chatId], in
  /// order, as given.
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

  /// Keeps Second, its login in [home]: its id.
  Future<int?> addSecond(Subscriptions subscriptions, String home) async =>
      (await subscriptions.addLogin(
        AgentKind.codex,
        'Second',
        '$home/auth.json',
      )).id!;

  withServerpod(
    'Codex\'s switch at a limit',
    (builder, _) {
      /// An idle Codex chat of [session] on Main, Main's account reading its
      /// week all used until Dec 26 at 20:55, and what [logins] keeps of
      /// Codex's other logins, given the store and a home of its own among
      /// Codex's login folders, whose account reads its week 20% used: its
      /// world, the id [logins] gives, that home, Main's home, and its
      /// agent. The world's chats read their agent's reset as the server
      /// does, from the machine's windows.
      Future<
        ({
          ResumeWorld world,
          int? second,
          String home,
          String main,
          ({String agentId, int chatId, String path}) agent,
        })
      >
      onMainOutOfItsWeek(
        String session, {
        required Future<int?> Function(Subscriptions subscriptions, String home)
        logins,
      }) async {
        final clock = FakeClock(limitAt);
        final folder = (await scratchFolder()).path;
        final main = '$folder/main';
        await Directory('$main/sessions').create(recursive: true);
        final home = await LoginFolders(
          '$folder/logins',
        ).make(AgentKind.codex);
        final subscriptions = await keptSubscriptions(builder);
        final second = await logins(subscriptions, home);
        final accounts = GivenAccounts(at: () => limitAt);
        final machine = await MachineWorld.start(
          now: clock.now,
          subscriptions: subscriptions,
          accounts: accounts,
        );
        final world = await ResumeWorld.start(
          builder,
          clock: clock,
          core: machine.core,
          terminals: machine.terminals,
          subscriptions: subscriptions,
          credentials: '$folder/credentials',
          rooms: machine.machine,
          resetOf: (vendor) => usageResetOf(
            machine.machine.machine.remaining ?? const [],
            vendor,
          ),
          homes: {AgentKind.codex: main},
        );
        final agent = await world.idleAgent(session, kind: AgentKind.codex);
        accounts.codex = [weekWindow(used: 100, resetsAt: mainReset)];
        accounts.logins['$home/auth.json'] = [
          weekWindow(used: 20, resetsAt: secondReset),
        ];
        await machine.machine.readProviders();
        return (
          world: world,
          second: second,
          home: home,
          main: main,
          agent: agent,
        );
      }

      group(
        'Given Second kept, its account reading its week 20% used, and an idle Codex chat on Main, whose account reads its week all used until Dec 26 at 20:55,',
        () {
          late ResumeWorld world;
          late int second;
          late String home;
          late String main;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            final made = await onMainOutOfItsWeek(
              's572-on-main',
              logins: addSecond,
            );
            world = made.world;
            second = made.second!;
            home = made.home;
            main = made.main;
            agent = made.agent;
          });

          group(
            'when its turn stops at 17:00 on its usage limit, and its new process reports in,',
            () {
              late Map<String, Object?> restart;

              setUpAll(() async {
                await world.writes(agent.path, [
                  codexFailedEnd(limitAt, 'usage_limit_exceeded'),
                ]);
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
              });

              test(
                'then its process restarts in Second\'s home, its databases Main\'s, resuming its session.',
                () {
                  final argv = (restart['argv']! as List).cast<String>();
                  final env = restart['env']! as Map;

                  expect(
                    [
                      env['CODEX_HOME'],
                      env['CODEX_SQLITE_HOME'],
                      argv.sublist(argv.length - 2),
                    ],
                    [
                      home,
                      main,
                      ['resume', 's572-on-main'],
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
                'then its lines say Main\'s week ran out, resetting Dec 26 at 20:55, then that it switched to Second.',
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
                        ),
                    ],
                    [
                      (
                        ChatItemKind.limitReached,
                        Subscriptions.main,
                        UsageWindowKind.week,
                        mainReset,
                      ),
                      (
                        ChatItemKind.switchedSubscription,
                        'Second',
                        null,
                        null,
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
        'Given Second kept, its account reading its week 20% used, and an idle Codex chat on Main, pinned there, whose account reads its week all used until Dec 26 at 20:55,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            final made = await onMainOutOfItsWeek(
              's572-pinned',
              logins: addSecond,
            );
            world = made.world;
            agent = made.agent;
            await world.chats.agents.pinSubscription(
              agent.chatId,
              pinned: true,
            );
          });

          test(
            'when its turn stops at 17:00 on its usage limit, '
            'then it waits for Main\'s week, going on Dec 26 at 20:55 where it runs, its process not restarted.',
            () async {
              await world.writes(agent.path, [
                codexFailedEnd(limitAt, 'usage_limit_exceeded'),
              ]);
              await world.status(agent.agentId, 'idle');
              await until(
                () => world.interruptionOf(agent.chatId)?.lastAt == limitAt,
                what: 'its limit',
              );
              final told = world.interruptionOf(agent.chatId)!;

              expect(
                [
                  told.switchingTo,
                  told.waitsFor,
                  told.waitsOn,
                  told.goesOnAt,
                  runsFor(world, agent.chatId).length,
                ],
                [null, LimitWait.itsReset, Subscriptions.main, mainReset, 1],
              );
            },
          );
        },
      );

      group(
        'Given no login of Codex\'s but Main, ever, and an idle Codex chat on Main, whose account reads its week all used until Dec 26 at 20:55,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            final made = await onMainOutOfItsWeek(
              's572-main-alone',
              logins: (subscriptions, home) async => null,
            );
            world = made.world;
            agent = made.agent;
          });

          test(
            'when its turn stops at 17:00 on its usage limit, '
            'then it waits as before Codex took subscriptions, on no subscription, its next try a minute past Dec 26 at 20:55 (S572\'s answer A).',
            () async {
              await world.writes(agent.path, [
                codexFailedEnd(limitAt, 'usage_limit_exceeded'),
              ]);
              await world.status(agent.agentId, 'idle');
              await until(
                () => world.interruptionOf(agent.chatId)?.lastAt == limitAt,
                what: 'its limit',
              );

              final told = world.interruptionOf(agent.chatId)!;

              expect(
                [told.waitsFor, told.waitsOn, told.nextTryAt],
                [null, null, mainReset.add(const Duration(minutes: 1))],
              );
            },
          );
        },
      );

      group(
        'Given Codex\'s Second added and removed since, and an idle Codex chat on Main, whose account reads its week all used until Dec 26 at 20:55,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            final made = await onMainOutOfItsWeek(
              's572-had-second',
              logins: (subscriptions, home) async {
                final second = await addSecond(subscriptions, home);
                await subscriptions.remove(second!);
                return null;
              },
            );
            world = made.world;
            agent = made.agent;
          });

          test(
            'when its turn stops at 17:00 on its usage limit, '
            'then it waits as Claude\'s and Grok\'s do, for room on any of its logins, going on Dec 26 at 20:55 (S572\'s answer A).',
            () async {
              await world.writes(agent.path, [
                codexFailedEnd(limitAt, 'usage_limit_exceeded'),
              ]);
              await world.status(agent.agentId, 'idle');
              await until(
                () => world.interruptionOf(agent.chatId)?.lastAt == limitAt,
                what: 'its limit',
              );
              final told = world.interruptionOf(agent.chatId)!;

              expect(
                [told.waitsFor, told.waitsOn, told.goesOnAt],
                [LimitWait.room, null, mainReset],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
