import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_folders.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../agents/support/agent_boxes.dart' show codexScreen;
import '../chats/support/compaction_world.dart'
    show codexLeftRunning, codexPrompt;
import '../chats/support/fake_clock.dart';
import '../chats/support/resume_world.dart';
import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../machine/support/machine_world.dart';
import '../machine/support/subscriptions.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/codex_goals.dart';

/// A goal of Codex's that its account's limit stopped, which nobody paused,
/// goes on as its chat does (S534; goals.md, *A resume brings each back as it
/// ran*): at the limit's reset, or on another account, what goes in is its
/// `/goal resume`, in place of "Continue where you stopped.", and Codex's
/// `Resume paused goal?` is answered Resume. One you paused stays paused, its
/// chat going on. The limit's own words are its source's (0.180): no account of
/// the probe's reached one.
void main() {
  final limitAt = DateTime.utc(2026, 12, 23, 17);
  final reset = DateTime.utc(2026, 12, 26, 20, 55);
  final asked =
      Kit.named('codex').json('screens/goal_resume.json')['text']! as String;

  withServerpod(
    'A goal of Codex\'s at its limit',
    (builder, _) {
      late CodexGoals goals;
      late FakeClock clock;
      late MachineWorld machine;
      late GivenAccounts accounts;
      late Subscriptions subscriptions;
      late String credentials;
      late ResumeWorld world;
      late ({String agentId, int chatId, String path}) agent;
      late String session;

      /// The chats' services on [clock], and on the hc they left when they ran
      /// before (mechanics only).
      Future<ResumeWorld> chats() => ResumeWorld.start(
        builder,
        clock: clock,
        core: machine.core,
        terminals: machine.terminals,
        subscriptions: subscriptions,
        credentials: credentials,
        rooms: machine.machine,
        homes: {AgentKind.codex: goals.home},
      );

      /// Has a Codex that comes back ask `Resume paused goal?` at the third
      /// read of its screen, its box drawn until then, and until a key answers
      /// it; `1`, Resume goal, puts its goal going, and its rollout tells it and
      /// the turn it starts, through to its end (mechanics only).
      void asksAsItComesBack() {
        final reads = <String, int>{};
        machine.terminals
          ..onRun = ((terminal) {
            machine.terminals.screens[terminal] = codexScreen('');
          })
          ..onRead = (terminal) {
            if (terminal == agent.agentId) return;
            final read = reads[terminal] = (reads[terminal] ?? 0) + 1;
            if (read == 3) machine.terminals.screens[terminal] = asked;
          }
          ..onKeys = (terminal, keys) {
            machine.terminals.screens[terminal] = codexScreen('');
            if (keys.first == '1') {
              goals.put(
                session,
                objective: 'The build is green',
                status: 'active',
                setAt: limitAt,
                changedAt: clock.now(),
              );
              File(agent.path).writeAsStringSync(
                [
                  codexGoalNoteLine(
                    'n1',
                    'User set goal status: "active".',
                    clock.now(),
                  ),
                  codexGoalTurn('t1', clock.now()),
                  codexTurnEnd(clock.now()),
                ].map((line) => '$line\n').join(),
                mode: FileMode.append,
              );
            }
          };
      }

      /// The terminal the chat comes back in, on its rollout, reporting in at
      /// rest (mechanics only).
      Future<String> back() async {
        await until(
          () => world.runsFor(agent.chatId).length == 2,
          what: 'its resume',
        );
        final terminal = world.latestTerminalOf(agent.chatId);
        await world.chats.labelSession(
          terminal,
          sessionId: session,
          path: agent.path,
          source: 'resume',
        );
        await world.status(terminal, 'idle');
        return terminal;
      }

      /// Waits until the chat goes on in [terminal], then sends it [message],
      /// typed after all that went in before (mechanics only).
      Future<void> goesOnTo(String terminal, String message) async {
        await until(
          () => world.interruptionOf(agent.chatId) == null,
          what: 'its try over',
        );
        await world.chats.agents.sendToChat(agent.chatId, message);
        await until(
          () => world.typedInto(terminal).contains(message),
          what: 'your message',
        );
      }

      setUp(() async {
        clock = FakeClock(limitAt);
        goals = await CodexGoals.start();
        session = 's534-${DateTime.now().microsecondsSinceEpoch}';
        accounts = GivenAccounts(at: clock.now)
          ..codex = [weekWindow(used: 100, resetsAt: reset)];
        subscriptions = await keptSubscriptions(builder);
        credentials = '${(await scratchFolder()).path}/credentials';
        machine = await MachineWorld.start(
          now: clock.now,
          subscriptions: subscriptions,
          accounts: accounts,
        );
        world = await chats();
        agent = await world.idleAgent(session, kind: AgentKind.codex);
        machine.terminals.screens[agent.agentId] = codexScreen('');
        asksAsItComesBack();
      });

      /// Has the chat's turn stop at [limitAt] on its account's limit, its goal
      /// "The build is green" standing [status] then, as Codex names it, and
      /// waits for its next try, a minute past [reset] (mechanics only).
      Future<void> stoppedWith(String status) async {
        goals.put(
          session,
          objective: 'The build is green',
          status: status,
          setAt: limitAt,
        );
        await machine.machine.readProviders();
        await world.writes(agent.path, [
          codexFailedEnd(limitAt, 'usage_limit_exceeded'),
        ]);
        await until(
          () =>
              world.interruptionOf(agent.chatId)?.nextTryAt ==
              reset.add(const Duration(minutes: 1)),
          what: 'its wait for the reset',
        );
      }

      group(
        'Given a Codex chat its account\'s limit stopped until Dec 26 at 20:55, its goal stopped with it,',
        () {
          setUp(() => stoppedWith('usage_limited'));

          test(
            'when the reset comes, its goal\'s turn runs to its end, and you send "And the docs?", '
            'then only "/goal resume", once, went in before it.',
            () async {
              clock.moveTo(reset.add(const Duration(minutes: 1)));
              await until(
                () => world.typedInto(agent.agentId).isNotEmpty,
                what: 'its goal going on',
              );
              final at = clock.now();
              goals.put(
                session,
                objective: 'The build is green',
                status: 'complete',
                setAt: limitAt,
                changedAt: at,
              );
              await world.writes(agent.path, [
                codexGoalNoteLine('n1', 'User set goal status: "active".', at),
                codexGoalTurn('t1', at),
                codexTurnEnd(at),
              ]);
              await world.chats.agents.sendToChat(
                agent.chatId,
                'And the docs?',
              );
              await until(
                () => world.typedInto(agent.agentId).contains('And the docs?'),
                what: 'your message',
              );

              expect(world.typedInto(agent.agentId), [
                '/goal resume',
                'And the docs?',
              ]);
            },
          );

          group(
            'when the PC restarts at 18:00, the reset comes, Codex, back, asks "Resume paused goal?" a moment after it rests, and you send "And the docs?" once its goal goes on,',
            () {
              late String terminal;

              setUp(() async {
                await world.close();
                machine.terminals.restartedPc();
                clock.moveTo(DateTime.utc(2026, 12, 23, 18));
                world = await chats();
                clock.moveTo(reset.add(const Duration(minutes: 1)));
                terminal = await back();
                await goesOnTo(terminal, 'And the docs?');
              });

              test('then it is answered 1, Resume goal, once.', () {
                expect(machine.terminals.pressed, ['$terminal 1']);
              });

              test('then "And the docs?" alone is typed into it.', () {
                expect(world.typedInto(terminal), ['And the docs?']);
              });
            },
          );

          test(
            'when the PC restarts at 18:00, you resume it then, its limit still standing, and Codex, back, asks "Resume paused goal?" a moment after it rests, '
            'then it is answered 2, Leave paused, and "Continue where you stopped." goes in.',
            () async {
              await world.close();
              machine.terminals.restartedPc();
              clock.moveTo(DateTime.utc(2026, 12, 23, 18));
              world = await chats();
              await world.resume.resumeNow(agent.chatId);
              final terminal = await back();
              await until(
                () => world.typedInto(terminal).isNotEmpty,
                what: 'its resume',
              );

              expect(
                [machine.terminals.pressed, world.typedInto(terminal)],
                [
                  ['$terminal 2'],
                  [resumeNote],
                ],
              );
            },
          );
        },
      );

      test(
        'Given a Codex chat its account\'s limit stopped until Dec 26 at 20:55, its goal stopped with it, `sleep 900` left running in the background, '
        'when the PC restarts at 18:00, the reset comes, and its agent, back, ends the turn of the line that names `sleep 900`, '
        'then its goal goes on after that line, "/goal resume".',
        () async {
          await world.writes(
            agent.path,
            codexLeftRunning(7, 'sleep 900', limitAt),
          );
          await world.chats.agents.until(
            agent.chatId,
            (record) => record.liveTerminal?.tasks.isNotEmpty ?? false,
            timeout: hangAfter,
          );
          await stoppedWith('usage_limited');
          await world.close();
          machine.terminals.restartedPc();
          clock.moveTo(DateTime.utc(2026, 12, 23, 18));
          world = await chats();
          clock.moveTo(reset.add(const Duration(minutes: 1)));
          final terminal = await back();
          await until(
            () => world.typedInto(terminal).isNotEmpty,
            what: 'the line',
          );
          await world.writes(agent.path, [
            codexPrompt('p1', world.typedInto(terminal).first, clock.now()),
            codexTurnEnd(clock.now()),
          ]);
          await until(
            () => world.typedInto(terminal).length == 2,
            what: 'its goal going on',
          );

          expect(world.typedInto(terminal), [
            contains('`sleep 900`'),
            '/goal resume',
          ]);
        },
      );

      group(
        'Given a Codex chat its account\'s limit stopped until Dec 26 at 20:55, its goal paused by you before,',
        () {
          setUp(() => stoppedWith('paused'));

          test(
            'when the reset comes, '
            'then "Continue where you stopped." alone goes in, and its goal stays paused.',
            () async {
              clock.moveTo(reset.add(const Duration(minutes: 1)));
              await until(
                () => world.typedInto(agent.agentId).isNotEmpty,
                what: 'its resume',
              );

              expect(
                [world.typedInto(agent.agentId), goals.statusOf(session)],
                [
                  [resumeNote],
                  'paused',
                ],
              );
            },
          );

          test(
            'when the PC restarts at 18:00, the reset comes, and Codex, back, asks "Resume paused goal?" a moment after it rests, '
            'then it is answered 2, Leave paused, and "Continue where you stopped." goes in.',
            () async {
              await world.close();
              machine.terminals.restartedPc();
              clock.moveTo(DateTime.utc(2026, 12, 23, 18));
              world = await chats();
              clock.moveTo(reset.add(const Duration(minutes: 1)));
              final terminal = await back();
              await until(
                () => world.typedInto(terminal).isNotEmpty,
                what: 'its resume',
              );

              expect(
                [machine.terminals.pressed, world.typedInto(terminal)],
                [
                  ['$terminal 2'],
                  [resumeNote],
                ],
              );
            },
          );
        },
      );

      test(
        'Given a Codex chat on Main, whose week is all used, its goal under way, and Second, a login whose week is 20% used, '
        'when Main\'s limit stops its turn and its goal, Codex, back on Second, asks "Resume paused goal?" a moment after it rests, and you send "And the docs?" once its goal goes on, '
        'then it is answered 1, Resume goal, with "And the docs?" alone typed into it.',
        () async {
          final home = await LoginFolders(
            '${(await scratchFolder()).path}/logins',
          ).make(AgentKind.codex);
          await subscriptions.addLogin(
            AgentKind.codex,
            'Second',
            '$home/auth.json',
          );
          accounts.logins['$home/auth.json'] = [
            weekWindow(used: 20, resetsAt: DateTime.utc(2026, 12, 28, 9)),
          ];
          await machine.machine.readProviders();
          goals.put(
            session,
            objective: 'The build is green',
            status: 'usage_limited',
            setAt: limitAt,
          );
          await world.writes(agent.path, [
            codexFailedEnd(limitAt, 'usage_limit_exceeded'),
          ]);
          final terminal = await back();
          await goesOnTo(terminal, 'And the docs?');

          expect(
            [machine.terminals.pressed, world.typedInto(terminal)],
            [
              ['$terminal 1'],
              ['And the docs?'],
            ],
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
