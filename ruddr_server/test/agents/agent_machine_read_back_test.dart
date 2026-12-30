import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// A turn that began and ended while the server was away, which hc never told
/// it of: its start reads that end in the transcript (S984).
void main() {
  const minute = Duration(minutes: 1);

  Interruption stoppedNow(InterruptionCause cause) => Interruption(
    cause: cause,
    since: machineEpoch,
    lastAt: machineEpoch,
    attempt: 0,
  );

  group('Given an agent on "t1" stopped on Claude at capacity,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.interruptedOn(
        't1',
        stoppedNow(InterruptionCause.capacity),
      );
    });

    test(
      'when a start reads that a turn since ended by itself, '
      'then it is stopped no more.',
      () {
        run
          ..pass(minute)
          ..ask(
            TurnEnded(
              't1',
              at: run.now,
              place: run.writtenNow(),
              read: true,
              byItself: true,
            ),
          );

        expect(run.record.openInterruption, isNull);
      },
    );

    test(
      'when a start reads the end of a turn from before its stop, '
      'then it is stopped still.',
      () {
        run
          ..pass(minute)
          ..ask(
            TurnEnded(
              't1',
              at: machineEpoch.subtract(minute),
              place: run.writtenNow(),
              read: true,
              byItself: true,
            ),
          );

        expect(run.record.openInterruption, isNotNull);
      },
    );
  });

  test(
    'Given an agent on "t1" that a refused login stopped, '
    'when a start reads that a turn since ended by itself, '
    'then its stop stands until that login works.',
    () {
      final run = AgentRun.interruptedOn(
        't1',
        stoppedNow(InterruptionCause.login),
      )..pass(minute);

      run.ask(
        TurnEnded(
          't1',
          at: run.now,
          place: run.writtenNow(),
          read: true,
          byItself: true,
        ),
      );

      expect(run.record.openInterruption, isNotNull);
    },
  );
}
