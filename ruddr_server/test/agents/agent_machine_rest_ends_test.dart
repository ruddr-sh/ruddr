import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';
import 'support/paused_runs.dart';

/// A turn hc's rest ends, for an agent whose transcript writes one your Esc
/// stopped as one its terminal's end cut, with no end of its own (S732's
/// probe of Antigravity): what tells the two apart is hc's last word, rest
/// after your Esc, work before its terminal's end.
void main() {
  group('Given an Antigravity in a turn with no end in its transcript,', () {
    late AgentRun run;

    setUp(() => run = atWorkOn('t1', kind: AgentKind.antigravity));

    group('when hc says it rests, as your Esc stops it,', () {
      setUp(() => run.ask(const Reported('t1', AgentState.idle)));

      test('then its turn is over.', () {
        expect(run.record.turnOpen, isFalse);
      });

      test('then it is settled, so a pause can proceed.', () {
        expect(run.record.settled, isTrue);
      });
    });

    test(
      'when this PC\'s restart takes its terminal as it works, '
      'then an interruption is open, for it to go on.',
      () {
        run.askAll([
          const TerminalLost('t1'),
          const TranscriptsRead(lost: 't1', atRest: false, forLoss: true),
        ]);

        expect(run.record.openInterruption, isNotNull);
      },
    );
  });

  group('Given Antigravity at rest after Esc stopped its turn,', () {
    late AgentRun run;

    setUp(() {
      run = atWorkOn('t1', kind: AgentKind.antigravity)
        ..ask(const Reported('t1', AgentState.idle));
    });

    test(
      'when this PC\'s restart takes its terminal, '
      'then nothing brings it back by itself.',
      () {
        run.askAll([
          const TerminalLost('t1'),
          const TranscriptsRead(lost: 't1', atRest: false, forLoss: true),
        ]);

        expect(run.record.openInterruption, isNull);
      },
    );

    test(
      'when this PC\'s restart takes its terminal, and its transcript reads as open the very turn you stopped, '
      'then nothing brings it back by itself.',
      () {
        final stopped = run.record.liveTerminal!;
        run
          ..ask(const TerminalLost('t1'))
          ..ask(
            TranscriptsRead(
              lost: 't1',
              atRest: false,
              turnIn: stopped.placeAt(stopped.begunIn),
              forLoss: true,
            ),
          );

        expect(run.record.openInterruption, isNull);
      },
    );

    test(
      'when a task\'s end begins another turn with the server down, which this PC\'s restart cuts, '
      'then an interruption is open for that turn to go on.',
      () {
        run
          ..ask(const TerminalLost('t1'))
          ..ask(
            TranscriptsRead(
              lost: 't1',
              atRest: false,
              turnIn: run.writtenNow(),
              forLoss: true,
            ),
          );

        expect(run.record.openInterruption, isNotNull);
      },
    );

    test(
      'when a message of yours begins its next turn, '
      'then that turn is open.',
      () {
        run.askAll([
          TurnBegan('t1', at: run.now),
          const Reported('t1', AgentState.working),
        ]);

        expect(run.record.turnOpen, isTrue);
      },
    );
  });

  test(
    'Given an Antigravity turn that ended in its transcript and the agent at rest, '
    'when a background task ends while the server is down and a PC restart cuts the resulting turn, '
    'then an interruption is open for that turn to resume.',
    () {
      final run = atWorkOn('t1', kind: AgentKind.antigravity);
      run.askAll([
        TurnEnded('t1', at: run.now),
        const Reported('t1', AgentState.idle),
      ]);

      run.askAll([
        const TerminalLost('t1'),
        const TranscriptsRead(lost: 't1', atRest: false, forLoss: true),
      ]);

      expect(run.record.openInterruption, isNotNull);
    },
  );

  test(
    'Given a Claude in a turn, whose transcript writes its end after hc\'s word, '
    'when hc says it rests, '
    'then its turn is open until its transcript ends it.',
    () {
      final run = atWorkOn('t1')..ask(const Reported('t1', AgentState.idle));

      expect(run.record.turnOpen, isTrue);
    },
  );
}
