import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show isResumeNote;
import 'package:test/test.dart';

import '../../chats/support/fake_clock.dart';
import '../../chats/support/pause_chats.dart' show noEarlierChats;
import '../../chats/support/pause_world.dart';
import '../../chats/support/relaunch_fixtures.dart' show transcriptOf;
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../transcripts/support/fixtures.dart' show appendLines;

/// What an agent that keeps a goal writes of it, each in its own words: its
/// transcript's lines, or its own store's (mechanics only).
abstract base class GoalAgent {
  AgentKind get kind;

  /// Its home, where it keeps a store of its own.
  Map<AgentKind, String> get homes => const {};

  /// Makes its store anew, for one that has one.
  Future<void> start() async {}

  /// What it tells hc as it writes a message, for one whose step hc's words
  /// alone tell; null for one whose screen does.
  String? get writing => null;

  /// Launches it in [world], reporting [session], a turn ended, at rest.
  Future<AgentView> launch(PauseWorld world, String session);

  /// You set the goal [objective] at [at], and it starts a turn toward it.
  List<String> sets(String session, String objective, DateTime at);

  /// Its turn stopped at [at] by its key, whoever pressed it, its goal with it.
  List<String> stopped(String session, DateTime at);

  /// Its turn ended by itself at [at], its goal under way still.
  List<String> endsTurn(String session, DateTime at);

  /// Its goal was met at [at], in the turn that ends with it.
  List<String> meets(String session, DateTime at);

  /// It takes [typed] into a turn at [at], and works toward its goal in it.
  List<String> takes(String session, String typed, DateTime at);

  /// Its process ended at [at] while it worked toward its goal: what's written
  /// of it by the time it's back.
  List<String> killed(String session, DateTime at) => const [];
}

/// The contract every agent that keeps a goal holds as it's resumed (S787;
/// goals.md, *A resume brings each back as it ran*): a goal that Ruddr stopped,
/// by Pause now, Pause all or a restart, goes on, once, by [resumeInput]
/// or by the line that tells its agent what was cut; one you stopped stays as
/// you left it. One that Ruddr took between two turns toward its goal comes back
/// as one at work does: its agent wasn't at rest. What goes in then is
/// [betweenTurns]: [resumeInput], or nothing for one that goes on by itself. An
/// agent whose goal waits for your message once its turn ends, as Claude's, has
/// nothing under way there: null.
void goalsContract(
  GoalAgent goal, {
  required String resumeInput,
  List<String>? betweenTurns,
}) {
  const objective = 'The build is green';
  withServerpod(
    '${goal.kind.name}\'s goal on a resume',
    (builder, _) {
      late PauseWorld world;
      late AgentView agent;
      late String session;
      late String path;

      DateTime now() => DateTime.now().toUtc();

      /// The world's services over its core, as the server starts again
      /// (mechanics only).
      Future<void> startAgain() async {
        await world.close();
        world = await PauseWorld.start(
          builder,
          core: world.core,
          terminals: world.terminals,
          homes: goal.homes,
        );
      }

      /// Has its agent stop its turn at its stop key, Esc by hc's interrupt or
      /// Ctrl+C, writing [lines] of it, then rest, hc's count of its turns
      /// moved (mechanics only).
      void stopsAtItsKey(List<String> Function() lines) {
        Future<void> stops(String terminal) async {
          await appendLines(path, lines());
          final turn = world.terminals.records[terminal]!['turn']! as int;
          world.terminals.status(terminal, 'idle', turn: turn + 1);
        }

        world.terminals
          ..onInterrupt = ((terminal) => unawaited(stops(terminal)))
          ..onKeys = (terminal, keys) {
            if (!keys.contains('ctrl+c')) return;
            unawaited(
              Future<void>.delayed(Duration.zero, () => stops(terminal)),
            );
          };
      }

      /// Its agent at rest, in a world whose pulls tell the time by [clock]
      /// where given, and whose terminals wait [stopWait] for what they end
      /// (mechanics only).
      Future<void> atRestIn({
        FakeClock? clock,
        Duration stopWait = const Duration(seconds: 10),
      }) async {
        await noEarlierChats(builder);
        await goal.start();
        world = await PauseWorld.start(
          builder,
          homes: goal.homes,
          pullClock: clock,
          stopWait: stopWait,
        );
        session = 's787-${DateTime.now().microsecondsSinceEpoch}';
        agent = await goal.launch(world, session);
        path = transcriptOf(world, agent);
        stopsAtItsKey(() => goal.stopped(session, now()));
      }

      /// You set the goal, and its agent works toward it, each line of it read
      /// (mechanics only).
      Future<void> worksToward(String objective) async {
        await world.status(agent.id, 'working');
        await appendLines(path, goal.sets(session, objective, now()));
        await until(
          () => switch (world.agents.goalOf!(agent.chatId)) {
            ChatGoal(objective: final read, :final state)
                when read == objective =>
              state == ChatGoalState.working ||
                  state == ChatGoalState.unchecked ||
                  state == ChatGoalState.checking,
            _ => false,
          },
          what: 'its goal read under way',
        );
      }

      /// Its goal stopped by you, in the turn it works in (mechanics only).
      Future<void> youStopIt(String terminal) async {
        await appendLines(path, goal.stopped(session, now()));
        await world.status(terminal, 'idle');
        await until(
          () => switch (world.agents.goalOf!(agent.chatId)?.state) {
            ChatGoalState.paused || ChatGoalState.waiting => true,
            _ => false,
          },
          what: 'its goal read stopped',
        );
      }

      /// The agent that comes back for [before], at rest, on its session
      /// (mechanics only).
      Future<AgentView> backFrom(AgentView before) async {
        final back = await world.readyResumed(before);
        await world.labelSession(
          back.id,
          sessionId: session,
          path: path,
          source: 'resume',
        );
        await world.untilTailReads(back.chatId, path);
        return back;
      }

      /// Waits until its record [holds] what's said of it, and fails with [what]
      /// once that never comes: the record's own wait gives up in silence
      /// (mechanics only).
      Future<void> recordHolds(
        bool Function(m.AgentRecord record) holds, {
        required String what,
      }) async {
        final held = await world.agents.until(
          agent.chatId,
          holds,
          timeout: hangAfter,
        );
        if (held == null) throw TimeoutException('waited for $what', hangAfter);
      }

      Future<void> untilPaused() => recordHolds(
        (record) => record.stand is m.Paused,
        what: 'its agent paused',
      );

      /// The server reads how its agent's turn stood as its terminal ended, or
      /// was lost, which a resume waits for (S783, S852): automatic resume does,
      /// which PauseWorld leaves off (mechanics only).
      Future<void> readsWhatEnded() async {
        await world.list.readLoss(agent.chatId);
        final ended = world.agents.recordOf(agent.chatId)?.latestTerminal;
        if (ended != null && ended.lossUnread) {
          await world.agents.tellLossUnread(agent.chatId, ended.address);
        }
      }

      /// Waits until its record has it at rest and owes its goal no resume: the
      /// one that went in is known by its line, or none was to go in, as Ruddr
      /// looks at once an agent that came back first rests (mechanics only).
      Future<void> owesNoGoal() => recordHolds(
        (record) =>
            record.phase == m.AgentPhase.resting &&
            !(record.liveTerminal?.owesGoal ?? false),
        what: 'its agent at rest, its goal owed no resume',
      );

      /// Has [back] take what was typed into it last into a turn (mechanics
      /// only).
      Future<void> takesIt(AgentView back) async {
        await until(
          () => world.typedInto(back.id).isNotEmpty,
          what: 'something typed',
        );
        final typed = world.typedInto(back.id).last;
        await world.status(back.id, 'working');
        await appendLines(path, goal.takes(session, typed, now()));
        await world.list.readToEnd(agent.chatId);
      }

      /// Has [back] take what was typed into it last into a turn, which you
      /// stop, and waits until nothing more is due (mechanics only).
      Future<void> takesItAndYouStop(AgentView back) async {
        await takesIt(back);
        await youStopIt(back.id);
        await world.list.readToEnd(agent.chatId);
        await owesNoGoal();
      }

      /// Waits until the goal that Ruddr took between two turns goes on in [back]:
      /// once it took what goes in for it, or, where nothing does, once none is
      /// due (mechanics only).
      Future<void> goesOn(AgentView back) async {
        if (betweenTurns?.isEmpty ?? true) return owesNoGoal();
        await takesIt(back);
        await recordHolds(
          (record) => !(record.liveTerminal?.owesGoal ?? false),
          what: 'its goal\'s resume known by its line',
        );
      }

      test(
        'Given an agent at work toward its goal, which no read tells any more, '
        'when you press Pause now, '
        'then it pauses.',
        () async {
          await atRestIn(stopWait: const Duration(milliseconds: 100));
          await worksToward(objective);
          final never = Completer<void>();
          addTearDown(never.complete);
          world.goalsWait.add(never.future);

          await untilDone(
            world.pauses.pause(agent.chatId, now: true),
            'Pause now to answer',
          );

          expect(
            world.agents.recordOf(agent.chatId)?.stand,
            isA<m.Paused>(),
          );
        },
      );

      group('Given an agent at work toward its goal, which Pause now stopped,', () {
        setUp(() async {
          await atRestIn();
          await worksToward(objective);
          await world.pauses.pause(agent.chatId, now: true);
        });

        group(
          'when you resume it and let its goal go on until you stop it,',
          () {
            late List<String> typed;
            late int before;
            late int after;

            Future<int> ownerMessages() async => (await world.transcripts.page(
              agent.chatId,
            )).items.where((item) => item.kind == ChatItemKind.userText).length;

            setUp(() async {
              before = await ownerMessages();
              await world.agents.resume(agent.chatId);
              final back = await backFrom(agent);
              await takesItAndYouStop(back);
              typed = world.typedInto(back.id).toList();
              after = await ownerMessages();
            });

            test('then Ruddr puts its goal back going once.', () {
              expect(typed, [resumeInput]);
            });

            test('then the thread has no additional messages from you.', () {
              expect(after, before);
            });
          },
        );

        test(
          'when the server starts again and you resume it, and it goes on until you stop it, '
          'then Ruddr put its goal back going once.',
          () async {
            await startAgain();
            await world.agents.resume(agent.chatId);
            final back = await backFrom(agent);
            await takesItAndYouStop(back);

            expect(world.typedInto(back.id), [resumeInput]);
          },
        );

        test(
          'when you send "Go on." to bring it back and stop the turn it starts, '
          'then "Go on." went in alone.',
          () async {
            await world.agents.sendToChat(agent.chatId, 'Go on.');
            final back = await backFrom(agent);
            await takesItAndYouStop(back);

            expect(world.typedInto(back.id), ['Go on.']);
          },
        );

        test(
          'when you set its goal again, which brings it back, and stop the turn it starts, '
          'then your "/goal" went in alone.',
          () async {
            await world.agents.sendToChat(agent.chatId, '/goal $objective');
            final back = await backFrom(agent);
            await until(
              () => world.typedInto(back.id).isNotEmpty,
              what: 'your goal typed',
            );
            await world.status(back.id, 'working');
            await appendLines(path, goal.sets(session, objective, now()));
            await world.list.readToEnd(agent.chatId);
            await youStopIt(back.id);
            await world.list.readToEnd(agent.chatId);
            await owesNoGoal();

            expect(world.typedInto(back.id), ['/goal $objective']);
          },
        );

        test(
          'when you resume it, and pause it again before it first rests, and resume it once more, '
          'then Ruddr put its goal back going once.',
          () async {
            await world.agents.resume(agent.chatId);
            await until(
              () => world.resumedAgentOf(agent) != null,
              what: 'its new terminal',
            );
            final starting = world.resumedAgentOf(agent)!;
            await world.labelSession(
              starting.id,
              sessionId: session,
              path: path,
              source: 'resume',
            );
            await world.pauses.pause(agent.chatId, now: true);
            await world.agents.resume(agent.chatId);
            final back = await backFrom(starting);
            await takesItAndYouStop(back);

            expect(
              [world.typedInto(starting.id), world.typedInto(back.id)],
              [
                isEmpty,
                [resumeInput],
              ],
            );
          },
        );

        test(
          'when you resume it, stop the turn its goal goes on in, pause it, and resume it again, '
          'then nothing goes in the second time.',
          () async {
            await world.agents.resume(agent.chatId);
            final back = await backFrom(agent);
            await takesItAndYouStop(back);
            await world.pauses.pause(agent.chatId);
            await world.agents.resume(agent.chatId);
            final again = await backFrom(back);
            await owesNoGoal();

            expect(world.typedInto(again.id), isEmpty);
          },
        );

        test(
          'when you resume it, stop the turn its goal goes on in, pause it before Ruddr has read that you did, and resume it again, '
          'then nothing goes in the second time.',
          () async {
            await world.agents.resume(agent.chatId);
            final back = await backFrom(agent);
            final readNow = world.agents.goalRead!;
            await readNow(agent.chatId);
            // The read of its goal under way tells it as its terminal ends, and
            // the one after, which finds it stopped, once it has paused; or both
            // as soon as Ruddr waits for them.
            final going = Completer<void>();
            final stopped = Completer<void>();
            void tells(Completer<void> read) {
              if (!read.isCompleted) read.complete();
            }

            world.goalsTell.addAll([going.future, stopped.future]);
            world.terminals.onKill = (_) => tells(going);
            world.agents.goalRead = (chatId) {
              tells(going);
              tells(stopped);
              return readNow(chatId);
            };
            await takesIt(back);
            await until(
              () => world.goalsTell.length == 1,
              what: 'its goal read under way, and not told yet',
            );
            await youStopIt(back.id);
            await world.list.readToEnd(agent.chatId);
            await owesNoGoal();
            await world.pauses.pause(agent.chatId);
            tells(stopped);
            await readNow(agent.chatId);
            await world.agents.resume(agent.chatId);
            final again = await backFrom(back);
            await owesNoGoal();

            expect(world.typedInto(again.id), isEmpty);
          },
        );
      });

      test(
        'Given an agent at work toward its goal since before the server started again, which Pause now stopped, '
        'when you resume it, and it goes on until you stop it, '
        'then Ruddr put its goal back going once.',
        () async {
          await atRestIn();
          await worksToward(objective);
          await startAgain();
          await until(
            () => world.agents.goalOf!(agent.chatId) != null,
            what: 'the goal already under way before the server started',
          );
          await world.pauses.pause(agent.chatId, now: true);

          await world.agents.resume(agent.chatId);
          final back = await backFrom(agent);
          await takesItAndYouStop(back);

          expect(world.typedInto(back.id), [resumeInput]);
        },
      );

      test(
        'Given an agent at work toward its goal, which Pause all stopped at once, '
        'when you resume all, and it goes on until you stop it, '
        'then Ruddr put its goal back going once.',
        () async {
          await atRestIn();
          await worksToward(objective);
          await world.pauses.pauseAll(now: true);
          await untilPaused();

          await world.pauses.resumeAll();
          final back = await backFrom(agent);
          await takesItAndYouStop(back);

          expect(world.typedInto(back.id), [resumeInput]);
        },
      );

      test(
        'Given an agent at work toward its goal, whose turn Pause all cut at its minute, '
        'when you resume all, and it goes on until you stop it, '
        'then the line that tells it what was cut went in alone.',
        () async {
          final clock = FakeClock(DateTime.now());
          await atRestIn(clock: clock);
          await worksToward(objective);
          await world.pauses.pauseAll();
          clock.moveTo(clock.now().add(const Duration(seconds: 61)));
          await untilPaused();
          await appendLines(path, goal.killed(session, now()));
          await readsWhatEnded();

          await world.pauses.resumeAll();
          final back = await backFrom(agent);
          await takesItAndYouStop(back);

          expect(world.typedInto(back.id), [
            predicate<String>(isResumeNote, 'Ruddr\'s line of what was cut'),
          ]);
        },
      );

      test(
        'Given an agent at work toward its goal as your PC restarted, '
        'when the server starts again and you resume it, and it goes on until you stop it, '
        'then the line that tells it of the restart went in alone.',
        () async {
          await atRestIn();
          await worksToward(objective);
          await world.close();
          world.terminals.restartedPc();
          await appendLines(path, goal.killed(session, now()));

          await startAgain();
          await until(
            () =>
                world.agents.recordOf(agent.chatId)?.latestTerminal?.phase ==
                m.TerminalPhase.lost,
            what: 'hc reporting the terminal lost in the restart',
          );
          await readsWhatEnded();
          await world.agents.resume(agent.chatId);
          final back = await backFrom(agent);
          await takesItAndYouStop(back);

          expect(world.typedInto(back.id), [
            predicate<String>(isResumeNote, 'Ruddr\'s line of the restart'),
          ]);
        },
      );

      /// Its turn ends by itself, writing [lines], and its record has it at rest
      /// (mechanics only).
      Future<void> restsAfter(List<String> lines) async {
        await appendLines(path, lines);
        await world.list.readToEnd(agent.chatId);
        await world.status(agent.id, 'idle');
      }

      /// Whether its agent comes back, once Resume all let go of it (mechanics
      /// only): on its way, or at rest with no process.
      Future<bool> comesBack() async {
        await until(
          () =>
              world.resumedAgentOf(agent) != null ||
              world.agents.asleep(agent.chatId),
          what: 'its start, or its rest',
        );
        return world.resumedAgentOf(agent) != null;
      }

      group('Given an agent writing toward its goal as you pull Pause all,', () {
        setUp(() async {
          await atRestIn(clock: FakeClock(DateTime.now()));
          await worksToward(objective);
          // On a step, so that the pause waits for its turn's end, rather than
          // cutting the turn between two of its steps.
          await world.status(agent.id, 'working', words: goal.writing);
          await world.pauses.pauseAll();
        });

        if (betweenTurns != null) {
          test(
            'when its turn ends by itself with its goal under way, and you resume all, '
            'then it comes back and its goal goes on.',
            () async {
              await restsAfter(goal.endsTurn(session, now()));
              await untilPaused();
              await appendLines(path, goal.killed(session, now()));
              await world.pauses.resumeAll();
              final back = await backFrom(agent);
              await goesOn(back);

              expect(world.typedInto(back.id), betweenTurns);
            },
          );
        }

        test(
          'when its turn ends as it meets its goal, read only as its terminal is to end, and you resume all, '
          'then it stays at rest.',
          () async {
            final read = Completer<void>();
            world.goalsWait.add(read.future);
            await restsAfter(goal.meets(session, now()));
            await recordHolds(
              (record) =>
                  record.stand is m.Paused ||
                  (record.openPause?.marked ?? false),
              what: 'its pause at its mark',
            );
            read.complete();
            await untilPaused();
            await world.pauses.resumeAll();

            expect(await comesBack(), isFalse);
          },
        );

        test(
          'when you stop its goal, and resume all, '
          'then it stays at rest.',
          () async {
            await youStopIt(agent.id);
            await untilPaused();
            await world.pauses.resumeAll();

            expect(await comesBack(), isFalse);
          },
        );
      });

      if (betweenTurns != null) {
        group('Given an agent between two turns toward its goal,', () {
          setUp(() async {
            await atRestIn();
            await worksToward(objective);
            await restsAfter(goal.endsTurn(session, now()));
          });

          /// Your PC restarts, [written] by then, and the server reads what it
          /// lost (mechanics only).
          Future<void> restartsPc(List<String> written) async {
            await world.close();
            world.terminals.restartedPc();
            await appendLines(path, written);
            await startAgain();
            await until(
              () =>
                  world.agents.recordOf(agent.chatId)?.latestTerminal?.phase ==
                  m.TerminalPhase.lost,
              what: 'hc reporting the terminal lost in the restart',
            );
            await world.list.readLoss(agent.chatId);
            await recordHolds(
              (record) => !record.lossToRead,
              what: 'what the restart ended read',
            );
          }

          test(
            'when your PC restarts, '
            'then it is interrupted, as one at work is.',
            () async {
              await restartsPc(goal.killed(session, now()));

              expect(
                world.agents.recordOf(agent.chatId)!.openInterruption?.ended,
                {m.RestartEnded.goal},
              );
            },
          );

          test(
            'when your PC restarts and it comes back, '
            'then its goal goes on.',
            () async {
              await restartsPc(goal.killed(session, now()));
              await world.agents.resume(agent.chatId);
              final back = await backFrom(agent);
              await goesOn(back);

              expect(world.typedInto(back.id), betweenTurns);
            },
          );

          test(
            'when Ruddr\'s server starts again, and then your PC restarts and it comes back, '
            'then its goal goes on.',
            () async {
              await startAgain();
              await recordHolds(
                (record) => switch (record.liveTerminal?.status) {
                  null || AgentState.unknown => false,
                  _ => true,
                },
                what: 'hc\'s word of its terminal',
              );
              await restartsPc(goal.killed(session, now()));
              await world.agents.resume(agent.chatId);
              final back = await backFrom(agent);
              await goesOn(back);

              expect(world.typedInto(back.id), betweenTurns);
            },
          );

          test(
            'when it meets its goal as your PC restarts, '
            'then it stays at rest.',
            () async {
              await restartsPc(goal.meets(session, now()));

              expect(world.agents.asleep(agent.chatId), isTrue);
            },
          );
        });
      }

      test('Given an agent whose goal you stopped before pausing the agent, '
          'when you resume it, '
          'then nothing goes into it.', () async {
        await atRestIn();
        await worksToward(objective);
        await youStopIt(agent.id);
        await world.pauses.pause(agent.chatId, now: true);

        await world.agents.resume(agent.chatId);
        final back = await backFrom(agent);
        await owesNoGoal();

        expect(world.typedInto(back.id), isEmpty);
      });

      test('Given an agent at work without a goal, which Pause now stopped, '
          'when you resume it, '
          'then nothing goes into it.', () async {
        await atRestIn();
        stopsAtItsKey(() => const []);
        await world.status(agent.id, 'working');
        await world.pauses.pause(agent.chatId, now: true);

        await world.agents.resume(agent.chatId);
        final back = await backFrom(agent);
        await owesNoGoal();

        expect(world.typedInto(back.id), isEmpty);
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
