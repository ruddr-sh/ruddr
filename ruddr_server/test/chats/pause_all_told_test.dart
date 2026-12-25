import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart' show asOwner;
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart' show claudeCommandCall;
import 'support/fake_clock.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// What Pause all's sheet reads beside the chats' rows (S699; SPEC §21;
/// agents.watchPauseAll): by when its last agent stops, a minute after the
/// pull, until all have; and the chats Resume all brings back, those back
/// already too, until all are, one that can't come back holding it no
/// longer than the others. Each chat it lets go of says on its row that it
/// resumes from that moment, a member's that waits for its coordinator too.
/// Pulled with Compact large contexts first, it says so, and names no time
/// until Pause now (S708; handbrake/p2 C).
void main() {
  final pulledAt = DateTime.utc(2026, 12, 24, 18, 42);
  final minuteAt = DateTime.utc(2026, 12, 24, 18, 43);

  withServerpod(
    'What Pause all tells',
    (builder, endpoints) {
      late PauseWorld world;
      late FakeClock clock;

      setUp(() async {
        await noEarlierChats(builder);
        clock = FakeClock(pulledAt);
        world = await PauseWorld.start(
          builder,
          pullClock: clock,
          roles: await teamRoles(),
        );
      });

      /// What a watch opened now is told at once (mechanics only).
      Future<PauseAllTold> toldNow() => world.pauses.watchAll().first;

      /// Waits until a watch reads as [reads] wants, and returns what it was
      /// told then (mechanics only).
      Future<PauseAllTold> toldOnce(
        bool Function(PauseAllTold told) reads, {
        required String what,
      }) => untilDone(world.pauses.watchAll().firstWhere(reads), what);

      /// Waits until each of [chats] is paused (mechanics only).
      Future<void> untilPaused(List<AgentView> chats) async {
        for (final chat in chats) {
          await until(
            () => world.agents.recordOf(chat.chatId)?.stand is m.Paused,
            what: 'its pause',
          );
        }
      }

      test(
        'Given no Pause all, '
        'when your app watches it, '
        'then it\'s told at once that nothing stops and nobody comes back.',
        () async {
          RuddrServices.pauses = world.pauses;
          addTearDown(() => RuddrServices.pauses = null);
          final told = await untilDone(
            endpoints.agents.watchPauseAll(asOwner(builder)).first,
            'what the watch tells at once',
          );

          expect(
            [told.stopsBy, told.returning, told.compactFirst],
            [null, isEmpty, false],
          );
        },
      );

      group('Given a Claude chat running `sleep 600` in its turn,', () {
        late AgentView chat;

        setUp(() async {
          final String path;
          (chat, path) = await idleChat(world, 'pt-running');
          await typedTurn(world, chat, path, 'Check the parser.');
          await appendLines(path, [
            claudeCommandCall('c1', 'sleep 600', DateTime.now()),
          ]);
          await until(
            () =>
                world.agents.recordOf(chat.chatId)?.liveTerminal?.inTurn ??
                false,
            what: 'its turn in its record',
          );
        });

        test(
          'when Pause all is pulled at 18:42, '
          'then the watch says it stops by 18:43.',
          () async {
            await world.pauses.pauseAll();
            final told = await toldNow();

            expect(told.stopsBy, minuteAt);
          },
        );

        test(
          'when Pause all is pulled and it has stopped, '
          'then the watch names no time any more.',
          () async {
            await world.pauses.pauseAll();
            clock.moveTo(minuteAt);
            await untilPaused([chat]);
            final told = await toldNow();

            expect(told.stopsBy, isNull);
          },
        );

        test(
          'when Pause all is pulled at 18:42, canceled, and pulled again at 18:42:30, '
          'then the watch says it stops by 18:43:30.',
          () async {
            await world.pauses.pauseAll();
            await world.pauses.resumeAll();
            clock.moveTo(pulledAt.add(const Duration(seconds: 30)));
            await world.pauses.pauseAll();
            final told = await toldNow();

            expect(told.stopsBy, minuteAt.add(const Duration(seconds: 30)));
          },
        );

        test(
          'when Pause all is pulled compacting large contexts first, '
          'then the watch says so, and names no time.',
          () async {
            await world.pauses.pauseAll(compactFirst: true);
            final told = await toldNow();

            expect([told.compactFirst, told.stopsBy], [true, null]);
          },
        );

        test(
          'when Pause all is held, compacting nobody, '
          'then the watch says that it compacts nobody.',
          () async {
            await world.pauses.pauseAll();
            final told = await toldNow();

            expect(told.compactFirst, false);
          },
        );

        test(
          'when Pause all is pulled compacting large contexts first, and Pause now is pressed at 18:45, '
          'then the watch says it stops by 18:46, on that same Pause all.',
          () async {
            await world.pauses.pauseAll(compactFirst: true);
            clock.moveTo(DateTime.utc(2026, 12, 24, 18, 45));
            await world.pauses.pauseAll(now: true);
            final told = await toldNow();

            expect(
              [told.compactFirst, told.stopsBy],
              [true, DateTime.utc(2026, 12, 24, 18, 46)],
            );
          },
        );

        test(
          'when Pause all is pulled compacting large contexts first, and it has stopped, its context under the threshold, '
          'then the watch says so still, and names no time.',
          () async {
            await world.pauses.pauseAll(compactFirst: true);
            clock.moveTo(minuteAt);
            await untilPaused([chat]);
            final told = await toldNow();

            expect([told.compactFirst, told.stopsBy], [true, null]);
          },
        );

        test(
          'when Pause all is pulled compacting large contexts first, and Resume all lets go of it, '
          'then the watch says it no more.',
          () async {
            await world.pauses.pauseAll(compactFirst: true);
            await world.pauses.resumeAll();
            final told = await toldNow();

            expect(told.compactFirst, false);
          },
        );
      });

      group(
        'Given a coordinator and its member "implementer", both at rest and paused by Pause all, the coordinator\'s launch held as Resume all is pulled,',
        () {
          late AgentView coordinator;
          late AgentView member;
          late void Function() release;

          setUp(() async {
            (coordinator, member) = await teamOf(world, 'pt-team');
            await world.pauses.pauseAll();
            await untilPaused([coordinator, member]);
            final reached = Completer<void>();
            release = world.holdLaunchOf(coordinator.chatId, reached: reached);
            await world.pauses.resumeAll();
            await untilDone(reached.future, 'the coordinator\'s launch');
          });

          test(
            'when a watch opens just then, '
            'then it\'s told that both come back.',
            () async {
              final told = await toldNow();

              expect(
                told.returning,
                unorderedEquals([coordinator.chatId, member.chatId]),
              );
            },
          );

          test(
            'when the member waits for its coordinator, '
            'then its row says it resumes, held no longer.',
            () async {
              await rowRead(
                world.list,
                member.chatId,
                (row) => row.resuming == true,
              );

              final row = world.list.rowOf(member.chatId)!;
              expect([row.resuming, row.inPauseAll], [true, false]);
            },
          );

          test(
            'when both are back, '
            'then the watch is told that nobody comes back any more.',
            () async {
              release();
              await world.readyResumed(coordinator);
              await world.readyResumed(member);
              final told = await toldOnce(
                (told) => told.returning.isEmpty,
                what: 'both back',
              );

              expect(
                [
                  told.returning,
                  world.agentOf(coordinator.chatId)?.live,
                  world.agentOf(member.chatId)?.live,
                ],
                [isEmpty, true, true],
              );
            },
          );
        },
      );

      group(
        'Given two Claude chats at rest that Pause all paused, the first\'s launch held and hc refusing the second\'s as Resume all is pulled,',
        () {
          late AgentView held;
          late AgentView refused;
          late void Function() release;

          setUp(() async {
            (held, _) = await idleChat(world, 'pt-held');
            (refused, _) = await idleChat(world, 'pt-refused');
            await world.pauses.pauseAll();
            await untilPaused([held, refused]);
            final reached = Completer<void>();
            release = world.holdLaunchOf(held.chatId, reached: reached);
            world.terminals.refuseRun = 'spawn_failed';
            await world.pauses.resumeAll();
            await untilDone(reached.future, 'the first\'s launch');
          });

          test(
            'when the second couldn\'t come back, '
            'then its row says it\'s paused, resuming no longer.',
            () async {
              await rowRead(
                world.list,
                refused.chatId,
                (row) => row.resuming != true && row.pausedAt != null,
              );

              final row = world.list.rowOf(refused.chatId)!;
              expect(
                [row.resuming, row.inPauseAll, row.pausedAt != null],
                [false, false, true],
              );
            },
          );

          test(
            'when the second couldn\'t come back and the first is back, '
            'then the watch is told that nobody comes back any more.',
            () async {
              await rowRead(
                world.list,
                refused.chatId,
                (row) => row.resuming != true && row.pausedAt != null,
              );
              world.terminals.refuseRun = null;
              release();
              await world.readyResumed(held);
              final told = await toldOnce(
                (told) => told.returning.isEmpty,
                what: 'the first back',
              );

              expect(
                [told.returning, world.agentOf(held.chatId)?.live],
                [isEmpty, true],
              );
            },
          );
        },
      );

      group(
        'Given two Claude chats at rest that Pause all paused, the first\'s launch held as Resume all is pulled, the second back,',
        () {
          late AgentView held;
          late AgentView back;

          setUp(() async {
            (held, _) = await idleChat(world, 'pt-late');
            (back, _) = await idleChat(world, 'pt-back');
            await world.pauses.pauseAll();
            await untilPaused([held, back]);
            final reached = Completer<void>();
            world.holdLaunchOf(held.chatId, reached: reached);
            await world.pauses.resumeAll();
            await untilDone(reached.future, 'the first\'s launch');
            await world.readyResumed(back);
            // Its record has it back too, which the fleet shows first.
            await until(
              () => world.agents.recordOf(back.chatId)?.stand is m.Running,
              what: 'its return in its record',
            );
          });

          test(
            'when a watch opens, '
            'then it names both: the one back already counts among them.',
            () async {
              final told = await toldNow();

              expect(
                told.returning,
                unorderedEquals([held.chatId, back.chatId]),
              );
            },
          );

          test(
            'when you pause the second again, '
            'then the watch names the first alone.',
            () async {
              await world.pauses.begin(back.chatId);
              final told = await toldNow();

              expect(told.returning, [held.chatId]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
