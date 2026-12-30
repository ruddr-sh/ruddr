import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/awake.dart' show AwakeFacts;
import 'package:ruddr_server/src/machine/awake_reads.dart';
import 'package:test/test.dart';

import '../calls/support/call_world.dart';
import '../chats/support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeEnqueue,
        claudePrompt,
        claudeTaskNotice,
        claudeTaskStarted;
import '../chats/support/fake_clock.dart';
import '../chats/support/resume_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import '../units/support/land_gates.dart';
import '../units/support/land_pool.dart';
import '../units/support/unit_world.dart';
import 'support/awake_world.dart';

/// What each chat's agent holds the computer awake by (S892; machine.md, *Awake
/// while your agents work*), as the server's own services know it: each kind
/// of work as it begins and ends, what waits for you, and when it goes on.
void main() {
  withServerpod(
    'What an agent holds the computer by',
    (sessionBuilder, _) {
      /// What [world]'s chats hold by, as the server reads them, and how many
      /// times it was told that something moved (mechanics only).
      ({AwakeFacts Function(Teammate) of, int Function() moves}) readsOf(
        UnitWorld world,
      ) {
        var moves = 0;
        final reads = AwakeReads(
          agents: world.chats.agents,
          list: world.chats.list,
          decisions: world.decisions,
          landsFor: () => world.units.landsFor,
          wakeAt: world.wakes.timeOf,
          loopAt: (_) => null,
        )..follow(() => moves++);
        world.units.onLands = () => moves++;
        world.wakes.onTimes = () => moves++;
        addTearDown(reads.close);
        return (of: (chat) => reads.facts()[chat.chatId]!, moves: () => moves);
      }

      group('Given a coordinator and its implementer, both at rest,', () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late ({AwakeFacts Function(Teammate) of, int Function() moves}) reads;

        setUp(() async {
          world = await UnitWorld.start(
            sessionBuilder,
            team: quietTeam,
            // Told that its implementer rests with no unit (S439), the
            // coordinator works as those words go in: they stay out of here.
            gather: const Duration(hours: 1),
          );
          coordinator = await world.coordinator();
          await world.firstTurnEnds(coordinator);
          await world.status(coordinator, 'idle');
          implementer = await world.member(
            coordinator,
            'implementer',
            name: 'server-implementer',
          );
          reads = readsOf(world);
          await until(
            () => !reads.of(coordinator).works && !reads.of(implementer).works,
            what: 'both holding by no work',
          );
        });

        test(
          'when nothing moves, '
          'then neither holds by anything.',
          () {
            const nothing = (
              works: false,
              waits: null,
              resumes: null,
              paused: false,
            );

            expect(reads.of(coordinator), nothing);
            expect(reads.of(implementer), nothing);
          },
        );

        test(
          'when the implementer takes a turn on "Read the docs", and ends it, '
          'then it works from the one to the other, each told as it comes.',
          () async {
            final before = reads.moves();
            await world.chats.agents.sendToChat(
              implementer.chatId,
              'Read the docs',
            );
            await world.takeTyped(implementer);
            await world.status(implementer, 'working');
            await until(
              () =>
                  world.chats.list.rowOf(implementer.chatId)?.atWork == true &&
                  reads.of(implementer).works,
              what: 'the implementer holding by its work',
            );
            final begun = reads.moves();
            await world.endTurn(implementer);
            await world.status(implementer, 'idle');
            await until(
              () => !reads.of(implementer).works,
              what: 'the implementer holding by no work',
            );

            expect(begun, greaterThan(before));
            expect(reads.moves(), greaterThan(begun));
            expect(reads.of(coordinator).works, isFalse);
          },
        );

        test(
          'when you send the implementer a message, '
          'then it works as the words go in, its agent not at work yet.',
          () async {
            ({bool works, bool atWork})? during;
            world.chats.terminals.answeringSend = (terminal, _) {
              if (terminal != implementer.agent.id) return;
              during ??= (
                works: reads.of(implementer).works,
                atWork:
                    world.chats.list.rowOf(implementer.chatId)?.atWork ?? false,
              );
            };
            await world.chats.agents.sendToChat(
              implementer.chatId,
              'Read the docs',
            );
            await until(() => during != null, what: 'the words going in');

            expect(during, (works: true, atWork: false));
          },
        );

        test(
          'when the implementer leaves a command running past its turn, and it ends, '
          'then it works until the command ends.',
          () async {
            await world.taskStarts(implementer, 'sleep', command: 'sleep 600');
            await world.endTurn(implementer);
            await world.status(implementer, 'idle');
            await until(
              () => reads.of(implementer).works,
              what: 'the implementer holding by its work',
            );
            await world.taskEnds(implementer, 'sleep');

            await until(
              () => !reads.of(implementer).works,
              what: 'the implementer holding by no work',
            );
          },
        );

        test(
          'when the implementer asks to be woken in three hours, and then drops it, '
          'then it goes on by itself at that time, and no more.',
          () async {
            final at = DateTime.now().add(const Duration(hours: 3)).toUtc();
            final asked = await world.wakes.at(
              implementer.token,
              '${at.toIso8601String().substring(0, 16)}Z',
            );
            final resumes = reads.of(implementer).resumes;
            await world.wakes.drop(
              implementer.token,
              asked.split(' ').first,
            );

            expect(resumes?.difference(at).inMinutes, 0);
            expect(reads.of(implementer).resumes, isNull);
          },
        );

        test(
          'when the coordinator opens a decision and rests on it, and then withdraws it, '
          'then it waits for you from the one to the other.',
          () async {
            await world.decisions.open(
              coordinator.token,
              topic: 'search',
              kind: DecisionKind.one,
              waits: true,
              markdown: _empty,
            );
            await until(
              () => reads.of(coordinator).waits != null,
              what: 'the coordinator waiting for you',
            );
            final since = reads.of(coordinator).waits!;
            await world.decisions.withdraw(
              coordinator.token,
              'search/p1',
              'Not now.',
            );

            await until(
              () => reads.of(coordinator).waits == null,
              what: 'the coordinator waiting for you no more',
            );

            expect(since.isAfter(DateTime.now()), isFalse);
          },
        );

        test(
          'when you pause the implementer, and its agent is paused, '
          'then it holds by nothing.',
          () async {
            await world.chats.pause(
              implementer.chatId,
              session: 'awake-paused',
            );
            await until(
              () => reads.of(implementer).paused,
              what: 'the implementer paused',
            );

            expect(reads.of(implementer).works, isFalse);
          },
        );
      });

      group(
        'Given a coordinator at work, and its member "implementer", at work too,',
        () {
          late CallWorld world;
          late Teammate coordinator;
          late Teammate member;
          late AwakeReads reads;

          AwakeFacts of(Teammate chat) => reads.facts()[chat.chatId]!;

          setUp(() async {
            world = await CallWorld.start(
              sessionBuilder,
              roles: await teamRoles(),
            );
            coordinator = await coordinatorIn(world.chats);
            member = await startIn(
              world.chats,
              coordinator,
              'implementer',
              name: 'implementer',
            );
            await readyIn(world.chats, member);
            final at = DateTime.now().toUtc();
            await world.beginTurnOf(
              coordinator.agent,
              claudePrompt('see', 'See to the release', at),
              at: at,
            );
            await world.beginTurnOf(
              member.agent,
              claudePrompt('fix', 'Fix the parser', at),
              at: at,
            );
            reads = AwakeReads(
              agents: world.chats.agents,
              list: world.chats.list,
              decisions: world.decisions.decisions,
              landsFor: () => const {},
              wakeAt: (_) => null,
              loopAt: (_) => null,
            );
            addTearDown(reads.close);
            await until(
              () => of(coordinator).works && of(member).works,
              what: 'both at work',
            );
          });

          test(
            'when the coordinator asks you Allow? for git push, '
            'then it waits for you since it asked, and works no more.',
            () async {
              await world.ask(coordinator.agent, 'git push origin main');

              final row = world.chats.list.rowOf(coordinator.chatId)!;
              expect(
                [of(coordinator).works, of(coordinator).waits],
                [false, row.pendingApprovals.single.requestedAt],
              );
            },
          );

          test(
            'when you send the coordinator a message while its Allow? waits, '
            'then it still works by none, as that message waits for your answer.',
            () async {
              await world.ask(coordinator.agent, 'git push origin main');
              await world.chats.agents.sendToChat(
                coordinator.chatId,
                'And tag it',
              );
              await until(
                () =>
                    world.chats.agents.recordOf(coordinator.chatId)!.held == 1,
                what: 'the message held',
              );

              expect(of(coordinator).works, isFalse);
              expect(of(coordinator).waits, isNotNull);
            },
          );

          test(
            'when the coordinator\'s program ends by itself with exit 1, '
            'then it waits for you since it ended.',
            () async {
              await world.exit(coordinator.agent, 1);

              final record =
                  world.chats.terminals.records[coordinator.agent.id]!;
              expect(
                [of(coordinator).works, of(coordinator).waits],
                [
                  false,
                  DateTime.fromMillisecondsSinceEpoch(
                    record['finished_ms']! as int,
                    isUtc: true,
                  ),
                ],
              );
            },
          );

          test(
            'when the member asks Allow? for git push, and its coordinator passes it on to you, '
            'then it waits for you only from then on.',
            () async {
              await world.ask(member.agent, 'git push origin main');
              await until(
                () => world.chats.asks.owes(coordinator.chatId),
                what: 'the coordinator told',
              );
              final before = of(member);
              final ask = await MemberAsk.db.findFirstRow(
                sessionBuilder.build(),
                where: (t) => t.chatId.equals(member.chatId),
              );
              await world.chats.asks.forward(ask!, 'Yours to allow.');
              await until(
                () => of(member).waits != null,
                what: 'the member waiting for you',
              );

              expect([before.works, before.waits], [false, null]);
            },
          );
        },
      );

      group(
        'Given a coordinator that left "dart test" running, and asks you Allow? for git push,',
        () {
          late CallWorld world;
          late Teammate coordinator;
          late String transcript;
          late AwakeReads reads;

          /// The computer as it's kept awake [hours] after the coordinator
          /// asked, for what the server reads of it now: whether it's held, and
          /// for how many agents at work and waiting for you.
          ({bool held, int working, int waiting}) heldAt(int hours) {
            final facts = reads.facts()[coordinator.chatId]!;
            final computer = AwakeWorld(facts.waits!)
              ..says(
                coordinator.chatId,
                works: facts.works,
                waits: facts.waits,
                resumes: facts.resumes,
              )
              ..passes(Duration(hours: hours));
            return (
              held: computer.holds,
              working: computer.awakeNow.working,
              waiting: computer.awakeNow.waiting,
            );
          }

          Set<String> running() => world.chats.agents
              .recordOf(coordinator.chatId)!
              .liveTerminal!
              .tasks;

          setUp(() async {
            world = await CallWorld.start(
              sessionBuilder,
              roles: await teamRoles(),
            );
            coordinator = await coordinatorIn(world.chats);
            final at = DateTime.now().toUtc();
            await world.beginTurnOf(
              coordinator.agent,
              claudePrompt('see', 'See to the release', at),
              at: at,
            );
            transcript = (await world.transcriptOf(coordinator.agent)).path;
            await appendLines(transcript, [
              claudeBackgroundCall('tests', 'dart test', at),
              claudeTaskStarted('tests', at),
            ]);
            await until(() => running().isNotEmpty, what: 'the command read');
            await world.ask(coordinator.agent, 'git push origin main');
            reads = AwakeReads(
              agents: world.chats.agents,
              list: world.chats.list,
              decisions: world.decisions.decisions,
              landsFor: () => const {},
              wakeAt: (_) => null,
              loopAt: (_) => null,
            );
            addTearDown(reads.close);
          });

          test(
            'when you answer neither within 11 hours nor within 13, '
            'then the computer is held all along, for one agent at work.',
            () {
              const held = (held: true, working: 1, waiting: 0);

              expect([heldAt(11), heldAt(13)], [held, held]);
            },
          );

          test(
            'when that command ends, and you answer neither within 11 hours nor within 13, '
            'then the computer is held at 11 hours, for one agent that waits for you, and not at 13.',
            () async {
              await appendLines(transcript, [
                claudeTaskNotice(
                  'tests',
                  'Tests passed',
                  DateTime.now().toUtc(),
                ),
              ]);
              await until(() => running().isEmpty, what: 'its end read');

              expect(
                [heldAt(11), heldAt(13)],
                [
                  (held: true, working: 0, waiting: 1),
                  (held: false, working: 0, waiting: 0),
                ],
              );
            },
          );
        },
      );

      group(
        'Given S80, passed, whose land\'s check waits at its gate, every agent at rest,',
        () {
          late LandPool pool;
          late ({AwakeFacts Function(Teammate) of, int Function() moves}) reads;
          late GatedCheck check;

          setUp(() async {
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    check: '${ownGateCheck(scripts, 'app')}'
''',
              passed: {
                'S80': {'s80.txt': 'S80\n'},
              },
            );
            reads = readsOf(pool.world);
            await pool.land('S80');
            check = (await untilGated(pool.scripts, 1)).single;
          });

          test(
            'when the check passes, and its unit landed, '
            'then its coordinator worked until then, as Ruddr ran it for it.',
            () async {
              final during = reads.of(pool.coordinator).works;
              await sayAt(check, 'pass');
              await pool.world.units.lands;

              expect(during, isTrue);
              expect(pool.world.units.landsFor, isEmpty);
            },
          );
        },
      );

      /// What [world]'s chats hold by, as the server reads them on [clock]
      /// (mechanics only).
      AwakeReads readsAt(ResumeWorld world, FakeClock clock) {
        final reads = AwakeReads(
          agents: world.chats.agents,
          list: world.chats.list,
          decisions: world.decisionWorld!.decisions,
          landsFor: () => const {},
          wakeAt: (_) => null,
          loopAt: (_) => null,
          now: clock.now,
        );
        addTearDown(reads.close);
        return reads;
      }

      /// The turn of [agent] ends at [at] on its usage limit, which resets at
      /// [resetsAt], and its row has it (mechanics only).
      Future<void> stopsAtLimit(
        ResumeWorld world,
        ({String agentId, int chatId, String path}) agent, {
        required DateTime at,
        required DateTime resetsAt,
      }) async {
        await world.writes(agent.path, [
          claudeApiError(
            'e1',
            'You\'ve hit your limit',
            at,
            error: 'rate_limit',
            apiError: 'usage_limit_reached',
            resetsAt: resetsAt,
          ),
        ]);
        await world.status(agent.agentId, 'error');
        await until(
          () => world.interruptionOf(agent.chatId) != null,
          what: 'its limit read',
        );
      }

      group(
        'Given a Claude agent whose turn ended at 17:00 on its usage limit, which resets at 19:30,',
        () {
          late ResumeWorld world;
          late int chatId;
          late AwakeReads reads;

          setUp(() async {
            final clock = FakeClock(DateTime.utc(2026, 11, 20, 17));
            world = await ResumeWorld.start(
              sessionBuilder,
              clock: clock,
              checks: true,
            );
            final agent = await world.idleAgent('awake-limit');
            chatId = agent.chatId;
            await stopsAtLimit(
              world,
              agent,
              at: clock.now(),
              resetsAt: DateTime.utc(2026, 11, 20, 19, 30),
            );
            reads = readsAt(world, clock);
          });

          test(
            'when the server reads what it holds by, '
            'then it goes on by itself a minute after its limit resets, and waits for nothing of yours.',
            () {
              final facts = reads.facts()[chatId]!;

              expect(
                [facts.works, facts.waits, facts.resumes],
                [false, null, DateTime.utc(2026, 11, 20, 19, 31)],
              );
            },
          );

          test(
            'when another chat\'s agent sends it a message, '
            'then it still works by none, as that message waits for the reset too.',
            () async {
              final other = await world.idleAgent('awake-other');
              await world.chats.agents.sendToChat(
                chatId,
                'One',
                caller: other.agentId,
              );
              await until(
                () => world.chats.agents.recordOf(chatId)!.held == 1,
                what: 'the message held',
              );

              expect(reads.facts()[chatId]!.works, isFalse);
            },
          );
        },
      );

      test(
        'Given a Claude agent at work, with your "And the tests" waiting in its own queue, '
        'when its usage limit stops its turn, which resets in three days, '
        'then it works by none, as that message waits for the reset too.',
        () async {
          final clock = FakeClock(DateTime.utc(2026, 11, 20, 17));
          final world = await ResumeWorld.start(
            sessionBuilder,
            clock: clock,
            checks: true,
          );
          final agent = await world.idleAgent('awake-queued');
          await world.writes(agent.path, [
            claudePrompt('fix', 'Fix the parser', clock.now()),
          ]);
          await world.status(agent.agentId, 'working');
          await world.chats.agents.sendToChat(agent.chatId, 'And the tests');
          await world.writes(agent.path, [
            claudeEnqueue('And the tests', clock.now()),
          ]);
          await until(
            () => world.chats.agents
                .recordOf(agent.chatId)!
                .liveAsks
                .any((it) => it.waiting),
            what: 'the message in its own queue',
          );
          final reads = readsAt(world, clock);
          final before = reads.facts()[agent.chatId]!.works;

          await stopsAtLimit(
            world,
            agent,
            at: clock.now(),
            resetsAt: DateTime.utc(2026, 11, 23, 17),
          );

          final facts = reads.facts()[agent.chatId]!;
          expect(
            [before, facts.works, facts.resumes],
            [true, false, DateTime.utc(2026, 11, 23, 17, 1)],
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A decision's page, with one option.
const _empty =
    '# Which empty state ships first?\n\n'
    'The list has none yet.\n\n'
    '## A. A line of words {rec}\n'
    'It says what to do next.\n';
