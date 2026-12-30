import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart' show asOwner;
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/held_reads.dart' show HeldReads;
import 'support/boots.dart';
import 'support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeCommandCall,
        claudePrompt,
        claudeReply,
        claudeTaskNotice,
        claudeTaskStarted,
        claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';
import 'support/pull_world.dart';

/// What this PC's restart does to a Pause all that stands (S700; startup.md,
/// The agents after a restart; shell.md, A handbrake, not a button;
/// handbrake/p3 A): told by its boot, never by the server's own start, it
/// lifts it as Resume all does, unless you turned that off. A chat you
/// paused by itself stays paused. The boot's own record is
/// late_start_test's.
void main() {
  final startedAt = DateTime.utc(2026, 12, 24, 18, 40);
  final pulledAt = DateTime.utc(2026, 12, 24, 18, 42);
  final restartedAt = DateTime.utc(2026, 12, 24, 18, 50);
  final againAt = DateTime.utc(2026, 12, 24, 19, 10);

  withServerpod(
    'Pause all across a restart of this PC',
    (builder, endpoints) {
      late FakeClock clock;
      late Roles roles;
      late Boots boots;
      late PauseWorld world;

      /// Starts this PC's server, on hc's [core] and [terminals] once it had
      /// one before, its pauses looked at once [beforePauses] ran, all its
      /// records squared with hc before it (mechanics only).
      Future<void> startServer({
        FakeHcCore? core,
        FakeTerminals? terminals,
        Future<void> Function()? beforePauses,
      }) async => world = await PauseWorld.start(
        builder,
        core: core,
        terminals: terminals,
        pullClock: clock,
        roles: roles,
        lateStart: boots.start(),
        beforePauses: beforePauses == null
            ? null
            : (starting) async {
                world = starting;
                await world.agents.ready;
                await beforePauses();
              },
      );

      /// The server alone stops and starts again, as an install's does.
      Future<void> restartServer() async {
        await world.close();
        await startServer(core: world.core, terminals: world.terminals);
      }

      /// This PC restarts at [at], every terminal gone with it, and starts
      /// its server a minute later, once [startsFirst] ran, its pauses
      /// looked at once [beforePauses] did.
      Future<void> restartPc({
        required DateTime at,
        Future<void> Function()? startsFirst,
        Future<void> Function()? beforePauses,
      }) async {
        await world.close();
        world.terminals.restartedPc();
        boots.restarted(at: at);
        clock.moveTo(at.add(const Duration(minutes: 1)));
        await startsFirst?.call();
        await startServer(
          core: world.core,
          terminals: world.terminals,
          beforePauses: beforePauses,
        );
      }

      /// A PC with no chat and your switch never turned, its server started
      /// at 18:40.
      Future<void> newPc() async {
        await noEarlierChats(builder);
        await PauseAllChoice.db.deleteWhere(
          builder.build(),
          where: (t) => t.id > 0,
        );
        clock = FakeClock(startedAt);
        roles = await teamRoles();
        boots = await Boots.on(clock);
        await startServer();
      }

      /// Waits until each of [chats] is paused (mechanics only).
      Future<void> untilPaused(List<AgentView> chats) => until(
        () => chats.every(
          (chat) => world.agents.recordOf(chat.chatId)?.stand is m.Paused,
        ),
        what: 'each paused',
      );

      /// Waits until each of [chats] has a new terminal that hasn't reported
      /// (mechanics only).
      Future<void> untilJoining(List<AgentView> chats) => until(
        () => chats.every((chat) {
          final record = world.agents.recordOf(chat.chatId);
          return record?.stand is m.Moving && record?.liveTerminal != null;
        }),
        what: 'each in its new terminal',
      );

      /// [chat] back at rest in its new terminal, its way back over
      /// (mechanics only).
      Future<void> untilBack(AgentView chat) async {
        await world.readyResumed(chat);
        await until(
          () => world.agents.recordOf(chat.chatId)?.stand is m.Running,
          what: 'chat ${chat.chatId} back',
        );
      }

      /// Pause all, pulled at [at], once each of [chats] stopped.
      Future<void> pullAt(DateTime at, List<AgentView> chats) async {
        clock.moveTo(at);
        await world.pauses.pauseAll();
        await untilPaused(chats);
      }

      /// [chat] back at rest in its new terminal, naming [session] again, at
      /// [path], as Claude does as it resumes: without it, no pause has it
      /// to come back to. Told what ended, it runs `sleep 600` again.
      Future<AgentView> backNaming(
        AgentView chat,
        String session,
        String path,
      ) async {
        final back = await world.readyResumed(chat);
        await world.labelSession(back.id, sessionId: session, path: path);
        await goesOnLeaving(world, back, path, leftRunning: 'sleep 600');
        return back;
      }

      /// Holds [chat]'s launches in hc from now on, the next server's too,
      /// until what it returns is called: one held as this PC restarts never
      /// runs.
      void Function() holdRunOf(AgentView chat) {
        final released = Completer<void>();
        void release() {
          if (!released.isCompleted) released.complete();
        }

        addTearDown(release);
        final answer = world.core.onCall;
        world.core.onCall = (method, params) async {
          final labels = params['labels'] as Map?;
          if (method == 'terminal.run' &&
              labels?['ruddr.chat'] == '${chat.chatId}') {
            final boot = boots.boot;
            await untilDone(released.future, 'the held launch let go');
            if (boots.boot != boot) return Completer<Object?>().future;
          }
          return answer(method, params);
        };
        return release;
      }

      /// What a watch opened now is told at once (mechanics only).
      Future<PauseAllTold> toldNow() => world.pauses.watchAll().first;

      /// What a watch is told once nobody comes back any more (mechanics
      /// only).
      Future<PauseAllTold> toldAllBack() => untilDone(
        world.pauses.watchAll().firstWhere((told) => told.returning.isEmpty),
        'all back',
      );

      /// The chats hc was asked to run since its first [asked] calls, in
      /// their order.
      List<int> ranAfter(int asked) => [
        for (final (method, params) in world.core.calls.skip(asked))
          if (method == 'terminal.run')
            int.parse((params['labels']! as Map)['ruddr.chat']! as String),
      ];

      /// Whether Pause all holds each of [chats], as its row says.
      List<bool> held(List<AgentView> chats) => [
        for (final chat in chats) world.stateOf(chat.chatId).inPauseAll,
      ];

      group(
        'Given a coordinator, its member and a chat of no team, each with `sleep 600` left running, and a chat you had paused by itself, as Pause all stands since 18:42, your switch never turned,',
        () {
          late AgentView coordinator;
          late AgentView member;
          late AgentView alone;
          late AgentView yours;

          setUpAll(() async {
            await newPc();
            (coordinator, member) = await teamOf(
              world,
              's700-lift',
              leftRunning: 'sleep 600',
            );
            (alone, _) = await idleChat(
              world,
              's700-alone',
              leftRunning: 'sleep 600',
            );
            (yours, _) = await world.pausedChat('s700-yours');
            await pullAt(pulledAt, [coordinator, member, alone]);
          });

          group('when this PC restarts at 18:50 and its server starts,', () {
            late PauseAllTold told;
            late List<Object?> memberRow;
            late List<int> ranBefore;
            late List<int> ran;
            late PauseAllTold toldLast;
            late DateTime? yoursPausedAt;

            setUpAll(() async {
              final asked = world.core.calls.length;
              final release = holdRunOf(coordinator);
              await restartPc(at: restartedAt);
              told = await toldNow();
              await rowRead(
                world.list,
                member.chatId,
                (row) => row.resuming == true,
              );
              final row = world.list.rowOf(member.chatId)!;
              memberRow = [row.resuming, row.inPauseAll];
              // Its coordinator's launch held, the chat of no team is back:
              // a member that didn't wait would have been started by then.
              await world.readyResumed(alone);
              ranBefore = ranAfter(asked);
              release();
              await world.readyResumed(coordinator);
              await world.readyResumed(member);
              toldLast = await toldAllBack();
              ran = ranAfter(asked);
              yoursPausedAt = world.stateOf(yours.chatId).pausedAt;
            });

            test(
              'then the sheet is told that the three come back, and that the PC restarted at 18:50.',
              () {
                expect(told.returning, [
                  coordinator.chatId,
                  member.chatId,
                  alone.chatId,
                ]);
                expect(told.restartedAt, restartedAt);
              },
            );

            test(
              'then the member\'s row says it resumes while it waits for its coordinator, held no longer, as an app from before reads it.',
              () {
                expect(memberRow, [true, false]);
              },
            );

            test(
              'then the member isn\'t started before its coordinator is back.',
              () {
                expect(ranBefore, isNot(contains(member.chatId)));
              },
            );

            test('then each of the three is started once.', () {
              expect(
                ran,
                unorderedEquals([
                  coordinator.chatId,
                  member.chatId,
                  alone.chatId,
                ]),
              );
            });

            test(
              'then, once all are back, the sheet is told of no return and no restart.',
              () {
                expect(toldLast.returning, isEmpty);
                expect(toldLast.restartedAt, isNull);
              },
            );

            test('then the chat you had paused stays paused.', () {
              expect(yoursPausedAt, isNotNull);
            });
          });
        },
      );

      group(
        'Given seven chats with `sleep 600` left running that Pause all holds since 18:42, its sheet open,',
        () {
          late List<AgentView> seven;

          /// Whom the sheet counts, each time it's told: those coming back,
          /// those held, as the rows say them until the server knows its
          /// agents, or with neither those Pause all would take.
          late List<List<int>> counted;

          /// How many rows Pause all still holds, each time one moves before
          /// the sheet is told who comes back.
          late List<int> heldUntold;

          setUpAll(() async {
            await newPc();
            seven = [
              for (var chat = 1; chat <= 7; chat++)
                (await idleChat(
                  world,
                  's771-$chat',
                  leftRunning: 'sleep 600',
                )).$1,
            ];
            await pullAt(pulledAt, seven);
          });

          group(
            'when this PC restarts at 18:50 and all seven are back,',
            () {
              setUpAll(() async {
                counted = [];
                heldUntold = [];
                List<int> heldRows() => [
                  for (final row in world.list.rows)
                    if (row.inPauseAll ?? false) row.chatId,
                ]..sort();
                await restartPc(
                  at: restartedAt,
                  beforePauses: () async {
                    await world.list.ready;
                    PauseAllTold? told;
                    final watch = world.pauses.watchAll().listen((it) {
                      told = it;
                      counted.add(switch (it) {
                        PauseAllTold(returning: [_, ...]) => it.returning,
                        PauseAllTold(holds: null) => heldRows(),
                        PauseAllTold(holds: [_, ...]) => it.holds!,
                        _ => it.takes!,
                      });
                    });
                    final rows = world.list.changes.listen((_) {
                      if (told?.returning.isNotEmpty ?? false) return;
                      heldUntold.add(heldRows().length);
                    });
                    addTearDown(watch.cancel);
                    addTearDown(rows.cancel);
                    await pumpEventQueue();
                  },
                );
                for (final chat in seven) {
                  await world.readyResumed(chat);
                }
                await toldAllBack();
              });

              test(
                'then the sheet is told of all seven at every step.',
                () {
                  expect(
                    counted,
                    everyElement(
                      unorderedEquals([for (final chat in seven) chat.chatId]),
                    ),
                  );
                },
              );

              test(
                'then no row is let go before the sheet is told who comes back.',
                () {
                  expect(heldUntold, everyElement(7));
                },
              );
            },
          );
        },
      );

      group(
        'Given three chats with `sleep 600` left running that Resume all let go of, each in its new terminal, none having reported yet,',
        () {
          late List<AgentView> three;

          setUp(() async {
            await newPc();
            three = [
              for (var chat = 1; chat <= 3; chat++)
                (await idleChat(
                  world,
                  's771-way-$chat',
                  leftRunning: 'sleep 600',
                )).$1,
            ];
            await pullAt(pulledAt, three);
            await world.pauses.resumeAll();
            await untilJoining(three);
          });

          /// The first a watch is told, opened before the server knows its
          /// agents, that says whom Pause all holds (mechanics only).
          Future<PauseAllTold> firstWhole() => untilDone(
            world.pauses.watchAll().firstWhere((told) => told.holds != null),
            'the first word of whom it holds',
          );

          test(
            'when the server alone starts again, '
            'then the first word of whom Pause all holds names all three as coming back.',
            () async {
              late Future<PauseAllTold> first;
              await world.close();
              await startServer(
                core: world.core,
                terminals: world.terminals,
                beforePauses: () async {
                  first = firstWhole();
                },
              );
              final told = await first;

              expect(told.returning, [for (final chat in three) chat.chatId]);
              expect(told.holds, isEmpty);
            },
          );

          test(
            'when this PC restarts at 18:50, '
            'then the first word of whom Pause all holds names all three as coming back, and the restart.',
            () async {
              late Future<PauseAllTold> first;
              await restartPc(
                at: restartedAt,
                beforePauses: () async {
                  first = firstWhole();
                },
              );
              final told = await first;

              expect(told.returning, [for (final chat in three) chat.chatId]);
              expect(told.holds, isEmpty);
              expect(told.restartedAt, restartedAt);
            },
          );
        },
      );

      group(
        'Given two chats with `sleep 600` left running that Pause all holds since 18:42,',
        () {
          late AgentView one;
          late AgentView two;
          late String onePath;
          late String twoPath;

          setUp(() async {
            await newPc();
            (one, onePath) = await idleChat(
              world,
              's700-one',
              leftRunning: 'sleep 600',
            );
            (two, twoPath) = await idleChat(
              world,
              's700-two',
              leftRunning: 'sleep 600',
            );
            await pullAt(pulledAt, [one, two]);
          });

          test('when the server alone starts again, '
              'then Pause all holds both still.', () async {
            await restartServer();

            expect(held([one, two]), [true, true]);
          });

          test(
            'when the server leaves with a Ruddr that is uninstalled, and starts again once this PC restarted and Ruddr is put in again, '
            'then Pause all holds both still (A554).',
            () async {
              await boots.running.forget();
              await restartPc(at: restartedAt);

              expect(held([one, two]), [true, true]);
            },
          );

          test(
            'when the server alone starts again, and a sheet opens before it knows its agents, '
            'then the sheet isn\'t told whom Pause all holds yet.',
            () async {
              late PauseAllTold told;
              await world.close();
              world = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
                pullClock: clock,
                roles: roles,
                lateStart: boots.start(),
                beforePauses: (starting) async => told = await untilDone(
                  starting.pauses.watchAll().first,
                  'what it\'s told at once',
                ),
              );

              expect(told.holds, isNull);
            },
          );

          test('when you turn the switch off and this PC restarts, '
              'then Pause all holds both still.', () async {
            await world.pauses.setResumesAfterRestart(false);
            await restartPc(at: restartedAt);

            expect(held([one, two]), [true, true]);
          });

          test(
            'when this PC restarts with the switch off, you turn it on, and the server alone starts again, '
            'then Pause all holds both still.',
            () async {
              await world.pauses.setResumesAfterRestart(false);
              await restartPc(at: restartedAt);
              await world.pauses.setResumesAfterRestart(true);
              await restartServer();

              expect(held([one, two]), [true, true]);
            },
          );

          test(
            'when this PC restarts with the switch off, you turn it on, and it restarts again, '
            'then both come back.',
            () async {
              await world.pauses.setResumesAfterRestart(false);
              await restartPc(at: restartedAt);
              await world.pauses.setResumesAfterRestart(true);
              await restartPc(at: againAt);
              await world.readyResumed(one);
              await world.readyResumed(two);

              expect(held([one, two]), [false, false]);
            },
          );

          test(
            'when this PC restarts and its server stops as it starts, before hc answered it, and starts again, '
            'then both come back.',
            () async {
              await restartPc(
                at: restartedAt,
                startsFirst: () => boots.start().begin(),
              );
              await world.readyResumed(one);
              await world.readyResumed(two);

              expect(held([one, two]), [false, false]);
            },
          );

          test(
            'when this PC restarts, both are back, you pull Pause all again, and the server alone starts again, '
            'then Pause all holds both still.',
            () async {
              await restartPc(at: restartedAt);
              final back = [
                await backNaming(one, 's700-one', onePath),
                await backNaming(two, 's700-two', twoPath),
              ];
              await toldAllBack();
              await pullAt(againAt, back);
              await restartServer();

              expect(held([one, two]), [true, true]);
            },
          );

          test(
            'when this PC restarts, both are back, you pull Pause all again, and then Resume all, '
            'then the sheet is told that both come back, and of no restart.',
            () async {
              await restartPc(at: restartedAt);
              final back = [
                await backNaming(one, 's700-one', onePath),
                await backNaming(two, 's700-two', twoPath),
              ];
              await toldAllBack();
              await pullAt(againAt, back);
              final release = holdRunOf(two);
              await world.pauses.resumeAll();
              final told = await toldNow();
              release();

              expect(told.returning, [one.chatId, two.chatId]);
              expect(told.restartedAt, isNull);
            },
          );

          test(
            'when this PC restarts, you pull Pause all again before the second is back, and the server alone starts again, '
            'then Pause all holds both still.',
            () async {
              final release = holdRunOf(two);
              await restartPc(at: restartedAt);
              final first = await backNaming(one, 's700-one', onePath);
              clock.moveTo(againAt);
              await world.pauses.pauseAll();
              release();
              await untilPaused([first, two]);
              await restartServer();

              expect(held([one, two]), [true, true]);
            },
          );

          test(
            'when this PC restarts, the first is back and you pause it, and the server alone starts again before the second is back, '
            'then the sheet is told that the second alone comes back, and of 18:50\'s restart.',
            () async {
              holdRunOf(two);
              await restartPc(at: restartedAt);
              final back = await backNaming(one, 's700-one', onePath);
              await untilBack(one);
              await world.pauses.pause(one.chatId);
              await untilPaused([back]);
              await restartServer();
              final told = await toldNow();

              expect(told.returning, [two.chatId]);
              expect(told.restartedAt, restartedAt);
            },
          );

          test(
            'when this PC restarts, the first is back and stops at its usage limit until 22:00, and the server alone starts again before the second is back, '
            'then the sheet is told that both come back, and the first waits for its limit still.',
            () async {
              holdRunOf(two);
              await restartPc(at: restartedAt);
              await backNaming(one, 's700-one', onePath);
              await untilBack(one);
              await world.agents.turnFailed(
                one.chatId,
                Interruption(
                  cause: InterruptionCause.usageLimit,
                  since: clock.now(),
                  nextTryAt: DateTime.utc(2026, 12, 24, 22),
                ),
              );
              await restartServer();
              final told = await toldNow();
              // A move of the rules alone, through its record's own queue:
              // what the start asked of it is taken by then.
              await pumpEventQueue();
              await world.agents.ask(one.chatId, const m.TeamMoved());

              expect(told.returning, [one.chatId, two.chatId]);
              expect(
                world.agents.recordOf(one.chatId)?.stand,
                isA<m.Interrupted>(),
              );
            },
          );

          test(
            'when this PC restarts, the first is back, and it restarts again at 19:10 before the second is, '
            'then the second comes back, the sheet told of 19:10\'s restart.',
            () async {
              final release = holdRunOf(two);
              await restartPc(at: restartedAt);
              await world.readyResumed(one);
              await restartPc(at: againAt);
              final told = await toldNow();
              release();
              await world.readyResumed(two);

              expect(told.returning, [two.chatId]);
              expect(told.restartedAt, againAt);
            },
          );
        },
      );

      group(
        'Given two chats with `sleep 600` left running that Pause all held, both started again as this PC restarted at 18:50, neither having reported yet in its new terminal,',
        () {
          late AgentView one;
          late AgentView two;

          setUp(() async {
            await newPc();
            (one, _) = await idleChat(
              world,
              's700-one',
              leftRunning: 'sleep 600',
            );
            (two, _) = await idleChat(
              world,
              's700-two',
              leftRunning: 'sleep 600',
            );
            await pullAt(pulledAt, [one, two]);
            await restartPc(at: restartedAt);
            await untilJoining([one, two]);
          });

          test(
            'when it restarts again at 19:10, '
            'then both come back, the sheet told of 19:10\'s restart.',
            () async {
              final asked = world.core.calls.length;
              await restartPc(at: againAt);
              final told = await toldNow();
              await world.readyResumed(one);
              await world.readyResumed(two);

              expect(told.returning, [one.chatId, two.chatId]);
              expect(told.restartedAt, againAt);
              expect(
                ranAfter(asked),
                unorderedEquals([one.chatId, two.chatId]),
              );
            },
          );

          test(
            'when it restarts again at 19:10, and hc has started both again before the server looks at whom Pause all let go of, '
            'then the sheet is told that both come back, and of 19:10\'s restart.',
            () async {
              await restartPc(
                at: againAt,
                beforePauses: () => untilJoining([one, two]),
              );
              final told = await toldNow();

              expect(told.returning, [one.chatId, two.chatId]);
              expect(told.restartedAt, againAt);
            },
          );

          test(
            'when it restarts again at 19:10, and the server looks at whom Pause all let go of before hc has started either, '
            'then the sheet is told that both come back, and of 19:10\'s restart.',
            () async {
              holdRunOf(one);
              holdRunOf(two);
              await restartPc(at: againAt);
              final told = await toldNow();

              expect(told.returning, [one.chatId, two.chatId]);
              expect(told.restartedAt, againAt);
            },
          );

          test(
            'when it restarts again at 19:10, and hc has started the first alone as the server looks at whom Pause all let go of, '
            'then the sheet is told that both come back, and of 19:10\'s restart.',
            () async {
              holdRunOf(two);
              await restartPc(
                at: againAt,
                beforePauses: () => untilJoining([one]),
              );
              final told = await toldNow();

              expect(told.returning, [one.chatId, two.chatId]);
              expect(told.restartedAt, againAt);
            },
          );

          test(
            'when it restarts again at 19:10, and the first is back at rest before the server looks at whom Pause all let go of, the second not started yet, '
            'then the sheet is told that both come back, and of 19:10\'s restart.',
            () async {
              holdRunOf(two);
              await restartPc(
                at: againAt,
                beforePauses: () => untilBack(one),
              );
              final told = await toldNow();

              expect(told.returning, [one.chatId, two.chatId]);
              expect(told.restartedAt, againAt);
            },
          );

          test(
            'when it restarts again at 19:10, and both are back at rest before the server looks at whom Pause all let go of, '
            'then the sheet is told of no return and no restart.',
            () async {
              await restartPc(
                at: againAt,
                beforePauses: () async {
                  await untilBack(one);
                  await untilBack(two);
                },
              );
              final told = await toldNow();

              expect(told.returning, isEmpty);
              expect(told.restartedAt, isNull);
            },
          );

          test(
            'when the server alone starts again, '
            'then neither is started a second time.',
            () async {
              final asked = world.core.calls.length;
              await restartServer();
              await world.readyResumed(one);
              await world.readyResumed(two);
              await toldAllBack();

              expect(ranAfter(asked), isEmpty);
            },
          );

          test(
            'when the first\'s agent ends by itself while no server runs, and the server alone starts again, '
            'then the first stands stopped by that exit, not started again (S168, S770).',
            () async {
              final asked = world.core.calls.length;
              final first = world.agents.agentOf(one.chatId)!.id;
              await world.close();
              world.terminals.finishedAway(first, reason: 'exited');
              await startServer(core: world.core, terminals: world.terminals);
              await world.readyResumed(two);
              await toldAllBack();

              expect(ranAfter(asked), isEmpty);
              expect(world.agents.endedComingBack(one.chatId), isTrue);
            },
          );
        },
      );

      group(
        'Given a coordinator, its member and a chat of no team, each with `sleep 600` left running, that Pause all holds, a message of yours waiting in the member\'s chat, which you had paused and it was waking as you pulled, and the coordinator\'s next launch held in hc,',
        () {
          late AgentView coordinator;
          late AgentView member;
          late AgentView alone;
          late void Function() release;

          setUp(() async {
            await newPc();
            (coordinator, member) = await teamOf(
              world,
              's700-waking',
              leftRunning: 'sleep 600',
            );
            (alone, _) = await idleChat(
              world,
              's700-beside',
              leftRunning: 'sleep 600',
            );
            await world.pauses.pause(member.chatId);
            await untilPaused([member]);
            final wakes = holdRunOf(member);
            await world.agents.sendToChat(
              member.chatId,
              'Go on with the tides',
            );
            clock.moveTo(pulledAt);
            await world.pauses.pauseAll();
            wakes();
            await untilPaused([coordinator, member, alone]);
            release = holdRunOf(coordinator);
          });

          test(
            'when this PC restarts and a chat of no team is back, '
            'then the member isn\'t started before its coordinator is.',
            () async {
              final asked = world.core.calls.length;
              await restartPc(at: restartedAt);
              await world.readyResumed(alone);
              final ran = ranAfter(asked);
              release();
              await world.readyResumed(coordinator);
              await world.readyResumed(member);

              expect(ran, isNot(contains(member.chatId)));
            },
          );
        },
      );

      group('Given no Pause all and your switch never turned,', () {
        setUp(() async {
          await newPc();
          RuddrServices.pauses = world.pauses;
          addTearDown(() => RuddrServices.pauses = null);
        });

        test('when an app watches Pause all, '
            'then it\'s told that a restart brings the agents back.', () async {
          final told = await untilDone(
            endpoints.agents.watchPauseAll(asOwner(builder)).first,
            'what the watch tells at once',
          );

          expect(told.resumesAfterRestart, isTrue);
        });

        test('when one app turns the switch off, '
            'then another that watches is told so.', () async {
          final told = <bool?>[];
          final watching = endpoints.agents
              .watchPauseAll(asOwner(builder, app: 2))
              .listen((event) => told.add(event.resumesAfterRestart));
          addTearDown(watching.cancel);
          await until(() => told.isNotEmpty, what: 'the watch\'s first');
          await endpoints.agents.setResumesAfterRestart(
            asOwner(builder),
            false,
          );
          await until(() => told.length == 2, what: 'the switch told');

          expect(told, [true, false]);
        });

        test('when you turn the switch off and the server starts again, '
            'then an app is told it\'s off still.', () async {
          await world.pauses.setResumesAfterRestart(false);
          await restartServer();
          final told = await toldNow();

          expect(told.resumesAfterRestart, isFalse);
        });
      });

      group(
        'Given a Claude chat running `sleep 600` in its turn, `dart run bin/serve.dart` and `sleep 300` left running in the background, and one at rest, as Pause all was pulled at 18:42,',
        () {
          final cutAt = pulledAt.add(const Duration(seconds: 20));
          late PullWorld pc;
          late PulledAgent atWork;
          late PulledAgent atRest;

          setUpAll(() async {
            await newPc();
            await world.close();
            pc = await PullWorld.start(builder, at: startedAt);
            atWork = await pc.inTurn(
              's700-work',
              lines: [
                claudePrompt('u1', 'Check the parser.', startedAt),
                claudeBackgroundCall(
                  'b1',
                  'dart run bin/serve.dart',
                  startedAt,
                ),
                claudeTaskStarted('b1', startedAt),
                claudeBackgroundCall('b2', 'sleep 300', startedAt),
                claudeTaskStarted('b2', startedAt),
                claudeCommandCall('c1', 'sleep 600', startedAt),
              ],
              leftRunning: 2,
              screen: '✢ Pondering… (3s · ↓ 45 tokens)\n',
            );
            atRest = await pc.atRest(
              's700-rest',
              lines: [
                claudePrompt('u1', 'Read the notes.', startedAt),
                claudeReply('r1', 'Read.', startedAt, tokens: 40000),
                claudeTurnEnd('e1', startedAt),
              ],
            );
            await pc.pullAt(pulledAt);
            await pc.untilPaused(atRest);
          });

          group(
            'when this PC restarts 20 seconds later, `sleep 300` having reported back once its server had stopped, its transcript read last,',
            () {
              late List<String> told;
              late int restingRuns;

              setUpAll(() async {
                final reads = HeldReads(atWork.path)..hold();
                addTearDown(reads.release);
                await pc.restartPc(
                  at: cutAt,
                  reads: reads,
                  last: {
                    atWork: [
                      claudeTaskNotice(
                        'b2',
                        'Background command "sleep 300" completed',
                        cutAt,
                      ),
                    ],
                  },
                );
                reads.release();
                told = await pc.toldBack(atWork, count: 1);
                restingRuns = await pc.runsInTime(atRest);
              });

              test(
                'then the one still at its step comes back, told what the restart ended: its turn, and the command that hadn\'t reported back.',
                () {
                  expect(told, [
                    'hc restarted at 18:42, ending your turn and the '
                        'command you had running, `dart run bin/serve.dart`: '
                        'look at what it had done before you run it again, '
                        'then continue where you stopped.',
                  ]);
                },
              );

              test('then the one at rest isn\'t started again (S783).', () {
                expect(restingRuns, 1);
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat that this PC\'s restart at 18:43 stopped at its step under Pause all, `dart run bin/serve.dart` left running, and started again, its new terminal silent yet,',
        () {
          final cutAt = DateTime.utc(2026, 12, 24, 18, 43);
          late PullWorld pc;
          late PulledAgent atWork;

          setUp(() async {
            await newPc();
            await world.close();
            pc = await PullWorld.start(builder, at: startedAt);
            atWork = await pc.inTurn(
              's700-twice',
              lines: [
                claudePrompt('u1', 'Check the parser.', startedAt),
                claudeBackgroundCall(
                  'b1',
                  'dart run bin/serve.dart',
                  startedAt,
                ),
                claudeTaskStarted('b1', startedAt),
                claudeCommandCall('c1', 'sleep 600', startedAt),
              ],
              leftRunning: 1,
              screen: '✢ Pondering… (3s · ↓ 45 tokens)\n',
            );
            await pc.pullAt(pulledAt);
            await pc.restartPc(at: cutAt);
            await pc.untilJoining(atWork);
          });

          test(
            'when this PC restarts again at 19:10, '
            'then it comes back, told what 18:43\'s ended.',
            () async {
              await pc.restartPc(at: againAt);
              final told = await pc.toldBack(atWork, count: 1, runs: 3);

              expect(told, [
                'hc restarted at 18:43, ending your turn and the command '
                    'you had running, `dart run bin/serve.dart`: look at what '
                    'it had done before you run it again, then continue where '
                    'you stopped.',
              ]);
            },
          );

          test(
            'when this PC restarts again at 19:10, and the line that tells it so is being typed before the server looks at whom Pause all let go of, '
            'then the sheet is told that it comes back, and of 19:10\'s restart.',
            () async {
              pc.answersNoTyping();
              await pc.restartPc(
                at: againAt,
                beforePauses: () async {
                  await pc.untilJoining(atWork);
                  await pc.untilTelling(atWork);
                },
              );
              final told = await pc.sheetNow();

              expect(told.returning, [atWork.chatId]);
              expect(told.restartedAt, againAt);
            },
          );

          test(
            'when you pull Pause all again at 18:50, and this PC restarts again at 19:10, '
            'then it comes back.',
            () async {
              await pc.pullAt(restartedAt);
              await pc.restartPc(at: againAt);
              await pc.toldBack(atWork, count: 0, runs: 3);
              await pc.untilBack(atWork);

              expect(pc.standOf(atWork), isA<m.Running>());
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
