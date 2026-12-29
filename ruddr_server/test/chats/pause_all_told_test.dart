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
/// until Pause now (S708; handbrake/p2 C). And whom it would take, and whom
/// it holds (S771): one set from the question to the last one back, which
/// loses a chat only as it ends, or as you archive, delete or resume it by
/// itself.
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

      /// Whom a sheet that reads [told] counts: those that come back, those
      /// held, or with neither those Pause all would take (mechanics only).
      List<int> countedIn(PauseAllTold told) => told.returning.isNotEmpty
          ? told.returning
          : told.holds!.isNotEmpty
          ? told.holds!
          : told.takes!;

      /// Whom a sheet open from now on counts, each time it's told (mechanics
      /// only).
      List<List<int>> countedFromNow() {
        final counted = <List<int>>[];
        final watch = world.pauses.watchAll().listen(
          (told) => counted.add(countedIn(told)),
        );
        addTearDown(watch.cancel);
        return counted;
      }

      /// What a watch open from now on is first told that reads as [reads]
      /// wants, and how many rows Pause all holds just then (mechanics only).
      Future<({PauseAllTold told, int heldRows})> watchOnce(
        bool Function(PauseAllTold told) reads,
      ) => untilDone(
        world.pauses.watchAll().where(reads).map((told) {
          final rows = world.list.rows;
          return (
            told: told,
            heldRows: rows.where((row) => row.inPauseAll ?? false).length,
          );
        }).first,
        'what the watch is told',
      );

      /// [chat]'s program exits, hc keeping its finished terminal, and its
      /// chat ends (mechanics only).
      Future<void> exits(AgentView chat) async {
        await world.transcripts.transcriptsOf(chat.chatId);
        world.terminals.exit(chat.id);
        await until(
          () => world.agents.recordOf(chat.chatId)?.stand is m.Ended,
          what: 'its end',
        );
      }

      group('Given three chats at rest,', () {
        late AgentView one;
        late AgentView two;
        late AgentView three;

        setUp(() async {
          (one, _) = await idleChat(world, 'pt-one');
          (two, _) = await idleChat(world, 'pt-two');
          (three, _) = await idleChat(world, 'pt-three');
        });

        test(
          'when the third\'s program exits, its terminal listed still, '
          'then the watch says that Pause all would take the first two, and holds none.',
          () async {
            await exits(three);
            final told = await toldNow();

            expect(told.takes, [one.chatId, two.chatId]);
            expect(told.holds, isEmpty);
          },
        );

        test(
          'when the third\'s program exits as a sheet asks about all three, '
          'then the sheet is told of the first two.',
          () async {
            final counted = countedFromNow();
            await toldNow();
            await exits(three);
            await pumpEventQueue();

            expect(counted, [
              [one.chatId, two.chatId, three.chatId],
              [one.chatId, two.chatId],
            ]);
          },
        );

        test(
          'when you delete the third as a sheet asks about all three, '
          'then the sheet is told of the first two.',
          () async {
            final counted = countedFromNow();
            await toldNow();
            await world.agents.forget([three.chatId]);
            await pumpEventQueue();

            expect(counted, [
              [one.chatId, two.chatId, three.chatId],
              [one.chatId, two.chatId],
            ]);
          },
        );

        test(
          'when the third\'s program exits while hc starts a new chat\'s, and hc then refuses that one, '
          'then a sheet that asks is told of the first two.',
          () async {
            final counted = countedFromNow();
            await toldNow();
            final answer = world.core.onCall;
            world.core.onCall = (method, params) async {
              if (method == 'terminal.run') {
                await exits(three);
                world.terminals.refuseRun = 'spawn_failed';
              }
              return answer(method, params);
            };
            await expectLater(world.launch(), throwsA(isA<AgentException>()));
            await pumpEventQueue();

            expect(counted.last, [one.chatId, two.chatId]);
          },
        );

        test(
          'when the third\'s program exits as a sheet asks, and Pause all is pulled, '
          'then the watch says that it holds the first two, and would take no other.',
          () async {
            await toldNow();
            await exits(three);
            await world.pauses.pauseAll();
            await untilPaused([one, two]);
            final told = await toldNow();

            expect(told.holds, [one.chatId, two.chatId]);
            expect(told.takes, isEmpty);
          },
        );

        test(
          'when Pause all is pulled and all three have stopped, '
          'then an open sheet is told of all three at every step.',
          () async {
            final counted = countedFromNow();
            await toldNow();
            await world.pauses.pauseAll();
            await untilPaused([one, two, three]);
            await pumpEventQueue();

            expect(
              counted,
              everyElement([one.chatId, two.chatId, three.chatId]),
            );
          },
        );

        test(
          'when Pause all is pulled, '
          'then the watch names all three as held, and by when they stop, before the first row says so.',
          () async {
            final holding = watchOnce((told) => told.holds!.isNotEmpty);
            await world.pauses.pauseAll();
            final (:told, :heldRows) = await holding;

            expect(told.holds, [one.chatId, two.chatId, three.chatId]);
            expect(told.stopsBy, minuteAt);
            expect(heldRows, 0);
          },
        );

        test(
          'when Pause all is pulled compacting large contexts first, '
          'then the watch says so, and names no time, as it first names them held.',
          () async {
            final holding = watchOnce((told) => told.holds!.isNotEmpty);
            await world.pauses.pauseAll(compactFirst: true);
            final (:told, heldRows: _) = await holding;

            expect([told.compactFirst, told.stopsBy], [true, null]);
          },
        );

        test(
          'when Cancel comes while Pause all is still being pulled, '
          'then all three are let go.',
          () async {
            final pulled = world.pauses.pauseAll();
            await world.pauses.resumeAll();
            await pulled;
            await toldOnce((told) => told.returning.isEmpty, what: 'all back');
            final told = await toldNow();

            expect(told.holds, isEmpty);
          },
        );
      });

      group(
        'Given three chats with `sleep 600` left running that Pause all paused,',
        () {
          late AgentView one;
          late AgentView two;
          late AgentView three;

          setUp(() async {
            (one, _) = await idleChat(
              world,
              'pt-first',
              leftRunning: 'sleep 600',
            );
            (two, _) = await idleChat(
              world,
              'pt-second',
              leftRunning: 'sleep 600',
            );
            (three, _) = await idleChat(
              world,
              'pt-third',
              leftRunning: 'sleep 600',
            );
            await world.pauses.pauseAll();
            await untilPaused([one, two, three]);
          });

          test(
            'when Resume all is pulled on another device, and all are back, '
            'then an open sheet is told of all three at every step.',
            () async {
              final counted = countedFromNow();
              await toldNow();
              await world.pauses.resumeAll();
              await world.readyResumed(one);
              await world.readyResumed(two);
              await world.readyResumed(three);
              await toldOnce(
                (told) => told.returning.isEmpty,
                what: 'all back',
              );
              await pumpEventQueue();

              expect(
                counted,
                everyElement([one.chatId, two.chatId, three.chatId]),
              );
            },
          );

          test(
            'when Resume all is pulled on another device, '
            'then the watch names all three as coming back before the first row is let go.',
            () async {
              final coming = watchOnce((told) => told.returning.isNotEmpty);
              await world.pauses.resumeAll();
              final (:told, :heldRows) = await coming;

              expect(told.returning, [one.chatId, two.chatId, three.chatId]);
              expect(heldRows, 3);
            },
          );

          test(
            'when Resume all is pulled, and each is in its new terminal, none having reported yet, '
            'then the watch names all three as coming back, and as those Pause all would take.',
            () async {
              await world.pauses.resumeAll();
              await until(
                () => [one, two, three].every((chat) {
                  final record = world.agents.recordOf(chat.chatId);
                  return record?.stand is m.Moving &&
                      record?.liveTerminal != null;
                }),
                what: 'each in its new terminal',
              );
              final told = await toldNow();

              expect(told.returning, [one.chatId, two.chatId, three.chatId]);
              expect(told.takes, [one.chatId, two.chatId, three.chatId]);
            },
          );

          test(
            'when you archive the third, '
            'then the watch says that Pause all holds the first two.',
            () async {
              await world.pauses.archive(three.chatId);
              final told = await toldNow();

              expect(told.holds, [one.chatId, two.chatId]);
            },
          );

          test(
            'when you delete the third, '
            'then an open sheet is told that Pause all holds the first two.',
            () async {
              final counted = countedFromNow();
              await toldNow();
              await world.agents.forget([three.chatId]);
              await pumpEventQueue();

              expect(counted, [
                [one.chatId, two.chatId, three.chatId],
                [one.chatId, two.chatId],
              ]);
            },
          );

          test(
            'when you delete all three, '
            'then the watch says that Pause all holds none.',
            () async {
              await world.agents.forget([one.chatId, two.chatId, three.chatId]);
              final told = await toldNow();

              expect(told.holds, isEmpty);
            },
          );

          test(
            'when Resume all is pulled, and you delete the third once it\'s back, the other two on their way, '
            'then the watch says that the first two come back.',
            () async {
              await world.pauses.resumeAll();
              await world.readyResumed(three);
              await until(
                () => world.agents.recordOf(three.chatId)?.stand is m.Running,
                what: 'the third back',
              );
              await world.agents.forget([three.chatId]);
              final told = await toldNow();

              expect(told.returning, [one.chatId, two.chatId]);
            },
          );

          test(
            'when you resume the third by itself, '
            'then the watch says that Pause all holds the first two.',
            () async {
              await world.agents.resume(three.chatId);
              await world.readyResumed(three);
              final told = await toldNow();

              expect(told.holds, [one.chatId, two.chatId]);
            },
          );

          test(
            'when Resume all is pulled, and Pause all again before any is back, '
            'then the watch says that Pause all holds all three, never that they come back too.',
            () async {
              final both = <PauseAllTold>[];
              final watch = world.pauses.watchAll().listen((told) {
                if (told.holds!.isEmpty || told.returning.isEmpty) return;
                both.add(told);
              });
              addTearDown(watch.cancel);
              await world.pauses.resumeAll();
              await world.pauses.pauseAll();
              await pumpEventQueue();
              final told = await toldNow();

              expect(told.holds, [one.chatId, two.chatId, three.chatId]);
              expect(both, isEmpty);
            },
          );
        },
      );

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
          'when you archive it, '
          'then the watch says that Pause all would take none.',
          () async {
            await world.pauses.archive(chat.chatId);
            final told = await toldNow();

            expect(told.takes, isEmpty);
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
        'Given a coordinator and its member "implementer", both with `sleep 600` left running and paused by Pause all, the coordinator\'s launch held as Resume all is pulled,',
        () {
          late AgentView coordinator;
          late AgentView member;
          late void Function() release;

          setUp(() async {
            (coordinator, member) = await teamOf(
              world,
              'pt-team',
              leftRunning: 'sleep 600',
            );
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
        'Given two Claude chats with `sleep 600` left running that Pause all paused, the first\'s launch held and hc refusing the second\'s as Resume all is pulled,',
        () {
          late AgentView held;
          late AgentView refused;
          late void Function() release;

          setUp(() async {
            (held, _) = await idleChat(
              world,
              'pt-held',
              leftRunning: 'sleep 600',
            );
            (refused, _) = await idleChat(
              world,
              'pt-refused',
              leftRunning: 'sleep 600',
            );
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
        'Given two Claude chats with `sleep 600` left running that Pause all paused, the first\'s launch held as Resume all is pulled, the second back,',
        () {
          late AgentView held;
          late AgentView back;

          setUp(() async {
            (held, _) = await idleChat(
              world,
              'pt-late',
              leftRunning: 'sleep 600',
            );
            (back, _) = await idleChat(
              world,
              'pt-back',
              leftRunning: 'sleep 600',
            );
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
