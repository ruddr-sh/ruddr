import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// Claude asks its terminal once, as it starts, whether it takes a status,
/// and with hc standing still then it tells none for as long as it runs
/// (S763; docs/probes/s763-mute-claude.md). Its start runs again on a new
/// process, and what waits for it goes in there, once.
void main() {
  group(
    'Given a member resting on "t1", started fresh on "t2", its session in, a message waiting,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..askAll([
            const StartFresh(byRole: true),
            const ProcessEnded('t1'),
          ]);
        run
          ..ask(Launched(run.attempt, 't2'))
          ..askAll([const SessionKnown('t2'), const TheirMessage()])
          ..effects.clear();
      });

      test('when "t2" is found to tell no status, '
          'then "t2" ends, and nothing is typed into it.', () {
        run.ask(const FoundMute('t2'));

        expect(run.effects, [const EndTerminal('t2')]);
      });

      test('when "t2" is found to tell no status and ends, '
          'then the same start runs again, on a session of its own.', () {
        final before = run.attempt;

        run
          ..askAll([const FoundMute('t2')])
          ..effects.clear()
          ..ask(const ProcessEnded('t2'));

        expect(run.effects, [Launch(before, LaunchKind.fresh, begins: true)]);
      });

      test('when "t2" is found to tell no status, '
          'then its row says it comes back, and no stop.', () {
        run.ask(const FoundMute('t2'));

        expect(
          (
            AgentMachine.wireOf(run.record).resuming,
            AgentMachine.stopIdentityOf(run.record),
          ),
          (true, null),
        );
      });

      test(
        'when "t2" is found to tell no status, and asks something before it ends, '
        'then its row still says it comes back, and no stop.',
        () {
          run.askAll([
            const FoundMute('t2'),
            const Reported('t2', AgentState.blocked),
          ]);

          expect(
            (
              AgentMachine.wireOf(run.record).resuming,
              AgentMachine.stopIdentityOf(run.record),
            ),
            (true, null),
          );
        },
      );

      test(
        'when "t2" is found to tell no status, asks something before it ends, and your message comes, '
        'then "t2" is ended once.',
        () {
          run.askAll([
            const FoundMute('t2'),
            const Reported('t2', AgentState.blocked),
            const YourMessage(),
          ]);

          expect(run.effects.whereType<EndTerminal>(), [
            const EndTerminal('t2'),
          ]);
        },
      );

      test('when "t2" is found to tell no status, and "t3" in its place rests, '
          'then the message goes into "t3", once.', () {
        run
          ..askAll([const FoundMute('t2'), const ProcessEnded('t2')])
          ..askAll([
            Launched(run.attempt, 't3'),
            const SessionKnown('t3'),
            const Reported('t3', AgentState.idle),
            const Reported('t3', AgentState.idle),
          ]);

        expect(
          [
            for (final it in run.effects)
              if (it case TypeIn(:final terminal, :final what))
                (terminal, what),
          ],
          [('t3', Typing.held)],
        );
      });

      test(
        'when "t2" is found to tell no status, and the server restarts once it ended, '
        'then the same start runs again.',
        () {
          final before = run.attempt;

          run
            ..ask(const FoundMute('t2'))
            ..effects.clear()
            ..restart([]);

          expect(run.effects, [Launch(before, LaunchKind.fresh, begins: true)]);
        },
      );

      test('when "t2" reports idle and is found to tell no status after it, '
          'then it goes on in "t2".', () {
        run
          ..ask(const Reported('t2', AgentState.idle))
          ..effects.clear()
          ..ask(const FoundMute('t2'));

        expect(run.effects, isEmpty);
        expect(run.record.live?.terminal, 't2');
      });

      test(
        'when "t2" tells that it asks something, and is found to tell no status after it, '
        'then it goes on in "t2".',
        () {
          run
            ..ask(const Reported('t2', AgentState.blocked))
            ..effects.clear()
            ..ask(const FoundMute('t2'));

          expect(run.effects, isEmpty);
          expect(run.record.live?.terminal, 't2');
        },
      );

      test('when "t2" and the three after it are each found to tell no status, '
          'then the last one stays.', () {
        run
          ..askAll([const FoundMute('t2'), const ProcessEnded('t2')])
          ..askAll([Launched(run.attempt, 't3'), const SessionKnown('t3')])
          ..askAll([const FoundMute('t3'), const ProcessEnded('t3')])
          ..askAll([Launched(run.attempt, 't4'), const SessionKnown('t4')])
          ..askAll([const FoundMute('t4'), const ProcessEnded('t4')])
          ..askAll([Launched(run.attempt, 't5'), const SessionKnown('t5')])
          ..effects.clear()
          ..ask(const FoundMute('t5'));

        expect(run.effects, isEmpty);
        expect(run.record.live?.terminal, 't5');
      });

      test(
        'when "t2" is found to tell no status, a rename holding its project, '
        'then it stays on "t2".',
        () {
          run.projectHeld = true;

          run.ask(const FoundMute('t2'));

          expect(run.effects, isEmpty);
          expect(run.record.live?.terminal, 't2');
        },
      );
    },
  );

  group(
    'Given a chat whose first agent is up on "t1", its session in, its first words typed into it all the same, their turn under way,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched(by: Asker.agent)
          ..askAll([
            const Launched(1, 't1'),
            const SessionKnown('t1'),
            const TheirMessage(),
          ]);
        run
          ..askAll([
            Sending('t1', ask: run.lastAsk, form: 'its first words'),
            Typed('t1', ask: run.lastAsk),
            LaneAnswered('t1', ask: run.lastAsk),
            Took(
              't1',
              form: 'its first words',
              at: run.now,
              line: 'line-1',
            ),
          ])
          ..effects.clear();
      });

      test('when "t1" is found to tell no status, '
          'then it goes on in "t1".', () {
        run.ask(const FoundMute('t1'));

        expect(run.effects, isEmpty);
        expect(run.record.live?.terminal, 't1');
      });

      test('when "t1" is found to tell no status, and that turn ends, '
          'then an agent starts in its place, on the session it had.', () {
        run
          ..ask(const FoundMute('t1'))
          ..pass(const Duration(minutes: 1));
        run.askAll([
          TurnEnded('t1', at: run.now),
          const ProcessEnded('t1'),
        ]);

        expect(run.effects, [
          const EndTerminal('t1'),
          Launch(run.attempt, LaunchKind.resume),
        ]);
      });
    },
  );

  group(
    'Given a chat you started on "t1", its session in, your message refused by hc as it still starts, and waiting,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched()
          ..askAll([
            const Launched(1, 't1'),
            const SessionKnown('t1'),
            const YourMessage(),
          ]);
        run
          ..askAll([
            NotTyped('t1', ask: run.lastAsk),
            const Held(yours: true),
          ])
          ..effects.clear();
      });

      test('when "t1" is found to tell no status and ends, '
          'then an agent starts in its place, on a session of its own.', () {
        run.askAll([const FoundMute('t1'), const ProcessEnded('t1')]);

        expect(run.effects, [
          const EndTerminal('t1'),
          Launch(run.attempt, LaunchKind.resume, begins: true),
        ]);
      });
    },
  );

  group(
    'Given a chat you started on "t1", its session in, your message left in its box, never taken,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched()
          ..askAll([
            const Launched(1, 't1'),
            const SessionKnown('t1'),
            const YourMessage(),
          ]);
        run
          ..askAll([
            Typed('t1', ask: run.lastAsk),
            LeftInBox('t1', ask: run.lastAsk),
          ])
          ..effects.clear();
      });

      test('when "t1" is found to tell no status and ends, '
          'then an agent starts in its place, on a session of its own.', () {
        run.askAll([const FoundMute('t1'), const ProcessEnded('t1')]);

        expect(run.effects, [
          const EndTerminal('t1'),
          Launch(run.attempt, LaunchKind.resume, begins: true),
        ]);
      });
    },
  );

  group(
    'Given a member resting on "t1", started fresh on "t2", its session in, a turn typed by hand there over,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..askAll([
            const StartFresh(byRole: true),
            const ProcessEnded('t1'),
          ]);
        run
          ..askAll([
            Launched(run.attempt, 't2'),
            const SessionKnown('t2'),
            TurnBegan('t2', at: run.now),
          ])
          ..pass(const Duration(minutes: 1));
        run
          ..ask(TurnEnded('t2', at: run.now))
          ..effects.clear();
      });

      test(
        'when "t2" is found to tell no status and ends, '
        'then an agent starts in its place, on the session with that turn.',
        () {
          run.askAll([const FoundMute('t2'), const ProcessEnded('t2')]);

          expect(run.effects, [
            const EndTerminal('t2'),
            Launch(run.attempt, LaunchKind.resume),
          ]);
        },
      );
    },
  );

  group(
    'Given Codex at rest on "t1", your message moving its chat to Claude, up on "t2", its session in,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1', kind: AgentKind.codex)
          ..askAll([
            const PickAgent(NextChoice(AgentKind.claude)),
            const YourMessage(handsOver: true),
            const ProcessEnded('t1', killed: true),
          ]);
        run
          ..askAll([
            Launched(run.attempt, 't2'),
            const SessionKnown('t2'),
          ])
          ..effects.clear();
      });

      test(
        'when "t2" is found to tell no status and ends, '
        'then Claude starts again in its place, on a session of its own.',
        () {
          run.askAll([const FoundMute('t2'), const ProcessEnded('t2')]);

          expect(run.effects, [
            const EndTerminal('t2'),
            Launch(
              run.attempt,
              LaunchKind.handover,
              role: const RoleChoice(null),
              next: const NextChoice(AgentKind.claude),
              begins: true,
            ),
          ]);
        },
      );

      test(
        'when a turn typed by hand there is over, and "t2" is found to tell no status and ends, '
        'then Claude starts again in its place, on the session with that turn.',
        () {
          run
            ..ask(TurnBegan('t2', at: run.now))
            ..pass(const Duration(minutes: 1))
            ..ask(TurnEnded('t2', at: run.now))
            ..effects.clear()
            ..askAll([const FoundMute('t2'), const ProcessEnded('t2')]);

          expect(run.effects, [
            const EndTerminal('t2'),
            Launch(run.attempt, LaunchKind.resume),
          ]);
        },
      );

      test('when "t2" is found to tell no status, and "t3" in its place rests, '
          'then your message goes into "t3".', () {
        run
          ..askAll([const FoundMute('t2'), const ProcessEnded('t2')])
          ..askAll([
            Launched(run.attempt, 't3'),
            const SessionKnown('t3'),
            const Reported('t3', AgentState.idle),
          ]);

        expect(
          run.effects.last,
          TypeIn('t3', Typing.held, ask: run.lastAsk, batch: run.lastBatch),
        );
      });

      test(
        'when "t2" is found to tell no status, and "t3" in its place ends as it starts, '
        'then the chat is Codex\'s again.',
        () {
          run
            ..askAll([const FoundMute('t2'), const ProcessEnded('t2')])
            ..ask(Launched(run.attempt, 't3'))
            ..ask(const ProcessEnded('t3', exitCode: 1));

          expect(run.record.kind, AgentKind.codex);
        },
      );
    },
  );

  group(
    'Given Codex at rest on "t1", your message moving its chat back to the Claude it had, up on "t2", its session in,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1', kind: AgentKind.codex)
          ..askAll([
            const PickAgent(NextChoice(AgentKind.claude, back: true)),
            const YourMessage(handsOver: true),
            const ProcessEnded('t1', killed: true),
          ]);
        run
          ..askAll([
            Launched(run.attempt, 't2'),
            const SessionKnown('t2'),
          ])
          ..effects.clear();
      });

      test('when "t2" is found to tell no status and ends, '
          'then Claude starts again in its place, on the session it had.', () {
        run.askAll([const FoundMute('t2'), const ProcessEnded('t2')]);

        expect(run.effects, [
          const EndTerminal('t2'),
          Launch(run.attempt, LaunchKind.resume),
        ]);
      });
    },
  );

  group(
    'Given a chat whose first agent is up on "t1", its session in, its first words waiting,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched(by: Asker.agent)
          ..askAll([
            const TheirMessage(),
            const Launched(1, 't1'),
            const SessionKnown('t1'),
          ])
          ..effects.clear();
      });

      test('when "t1" is found to tell no status and ends, '
          'then an agent starts in its place, on a session of its own.', () {
        run.askAll([const FoundMute('t1'), const ProcessEnded('t1')]);

        expect(run.effects, [
          const EndTerminal('t1'),
          Launch(run.attempt, LaunchKind.resume, begins: true),
        ]);
      });

      test(
        'when "t1" is found to tell no status, and an agent starts in its place on "t2", '
        'then its session holds nothing (S770).',
        () {
          run
            ..askAll([const FoundMute('t1'), const ProcessEnded('t1')])
            ..ask(Launched(run.attempt, 't2'));

          expect(run.record.holdsNothing, isTrue);
        },
      );

      test('when "t1" is found to tell no status, and "t2" in its place rests, '
          'then its first words go into "t2".', () {
        run
          ..askAll([const FoundMute('t1'), const ProcessEnded('t1')])
          ..askAll([
            Launched(run.attempt, 't2'),
            const SessionKnown('t2'),
            const Reported('t2', AgentState.idle),
          ]);

        expect(
          run.effects.last,
          TypeIn('t2', Typing.held, ask: run.lastAsk, batch: run.lastBatch),
        );
      });

      test(
        'when you stop it, and "t1" is found to tell no status before it ends, '
        'then nothing starts in its place.',
        () {
          run.askAll([
            const Stop(),
            const FoundMute('t1'),
            const ProcessEnded('t1', killed: true),
          ]);

          expect(run.effects, [const EndTerminal('t1')]);
        },
      );

      test('when "t1" is found to tell no status as Pause ends it, '
          'then it pauses, and nothing starts.', () {
        final by = run.now.add(const Duration(minutes: 1));
        run.askAll([
          Pause(by: by),
          PauseDue(by),
          const FoundMute('t1'),
          const ProcessEnded('t1'),
        ]);

        expect(run.phase, AgentPhase.paused);
        expect(run.effects.whereType<Launch>(), isEmpty);
      });
    },
  );

  group(
    'Given an agent paused after its turns, resumed on "t2", its session in,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1')..ask(const Resume());
        run
          ..askAll([Launched(run.attempt, 't2'), const SessionKnown('t2')])
          ..effects.clear();
      });

      test('when "t2" is found to tell no status and ends, '
          'then it resumes again, on the session it had.', () {
        final before = run.attempt;

        run.askAll([const FoundMute('t2'), const ProcessEnded('t2')]);

        expect(run.effects, [
          const EndTerminal('t2'),
          Launch(before, LaunchKind.resume),
        ]);
      });
    },
  );

  group(
    'Given an agent relaunched under the launch now as work came, on "t2", its session in,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..askAll([
            const Owes(OwedLaunch.behind),
            const WorkCame(),
            const ProcessEnded('t1'),
          ]);
        run
          ..askAll([Launched(run.attempt, 't2'), const SessionKnown('t2')])
          ..effects.clear();
      });

      test('when "t2" is found to tell no status and ends, '
          'then it relaunches again, on the session it had.', () {
        final before = run.attempt;

        run.askAll([const FoundMute('t2'), const ProcessEnded('t2')]);

        expect(run.effects, [
          const EndTerminal('t2'),
          Launch(before, LaunchKind.resume),
        ]);
      });
    },
  );

  group(
    'Given an agent that stands stopped on "t2", its session in, found to tell no status four times over,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..askAll([const StartFresh(), const ProcessEnded('t1')]);
        run
          ..askAll([Launched(run.attempt, 'a1'), const SessionKnown('a1')])
          ..askAll([const FoundMute('a1'), const ProcessEnded('a1')])
          ..askAll([Launched(run.attempt, 'a2'), const SessionKnown('a2')])
          ..askAll([const FoundMute('a2'), const ProcessEnded('a2')])
          ..askAll([Launched(run.attempt, 'a3'), const SessionKnown('a3')])
          ..askAll([const FoundMute('a3'), const ProcessEnded('a3')])
          ..askAll([Launched(run.attempt, 't2'), const SessionKnown('t2')])
          ..ask(const FoundMute('t2'))
          ..pass(AgentMachine.noStatusAfter)
          ..ask(NoStatus(run.attempt))
          ..effects.clear();
      });

      test('when nothing more comes, '
          'then its row says it stopped with no status.', () {
        expect(
          AgentMachine.stopIdentityOf(run.record)?.kind,
          AgentStop.noStatus,
        );
      });

      test('when you send it a message, '
          'then "t2" ends, for the message to go into its next agent.', () {
        run.ask(const YourMessage());

        expect(run.effects, [const Hold(), const EndTerminal('t2')]);
        expect(run.record.held, 1);
      });

      test('when another agent sends it a message, '
          'then "t2" ends, for the message to go into its next agent.', () {
        run.ask(const TheirMessage());

        expect(run.effects, [const Hold(), const EndTerminal('t2')]);
        expect(run.record.held, 1);
      });

      test(
        'when a turn typed by hand is under way there, and you send it a message, '
        'then an agent starts in its place, on the session with that turn.',
        () {
          run
            ..askAll([
              TurnBegan('t2', at: run.now),
              const YourMessage(),
            ])
            ..effects.clear()
            ..ask(const ProcessEnded('t2'));

          expect(run.effects, [Launch(run.attempt, LaunchKind.resume)]);
        },
      );

      test('when you write it a note, '
          'then "t2" ends, for the note to go into its next agent.', () {
        run.ask(const YourNote());

        expect(run.effects, [const EndTerminal('t2')]);
      });

      test(
        'when "t2" tells it rests after all, then that it stopped on an error, and you send it a message, '
        'then the message goes into "t2".',
        () {
          run.askAll([
            const Reported('t2', AgentState.idle),
            const Reported('t2', AgentState.error),
            const ErrorRead('t2'),
            const YourMessage(),
          ]);

          expect(run.effects, [
            TypeIn('t2', Typing.message, ask: run.lastAsk),
          ]);
        },
      );

      test(
        'when the server starts again, hc telling that "t2" stopped on an error, and you send it a message, '
        'then the message goes into "t2".',
        () {
          run
            ..restart([
              HcTerminal('t2', createdAt: run.now, status: AgentState.error),
            ])
            ..askAll([const ErrorRead('t2'), const YourMessage()]);

          expect(run.effects, [
            TypeIn('t2', Typing.message, ask: run.lastAsk),
          ]);
        },
      );

      test('when you resume it, '
          'then "t2" ends, and an agent starts in its place.', () {
        run.askAll([const Resume(), const ProcessEnded('t2')]);

        expect(run.effects, [
          const EndTerminal('t2'),
          isA<Launch>().having((it) => it.begins, 'begins', isTrue),
        ]);
      });
    },
  );
}
