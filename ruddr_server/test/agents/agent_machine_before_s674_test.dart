import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// A record a server before S674 kept holds dates and no places: what it has
/// open is judged by them, against each line's own, as that server did,
/// until its turn ends.
void main() {
  const second = Duration(seconds: 1);
  const minute = Duration(minutes: 1);

  /// The end of a turn [before] now, read back at [offset].
  TurnEnded endRead(AgentRun run, Duration before, int offset) => TurnEnded(
    't1',
    at: run.now.subtract(before),
    place: TranscriptPlace(AgentRun.transcript, offset),
    read: true,
  );

  group(
    'Given an agent at work on "t1" on your message, taken a minute ago, as a server before S674 kept its record,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const YourMessage());
        run
          ..ask(Sending('t1', ask: run.lastAsk, form: 'fix the parser'))
          ..ask(LaneAnswered('t1', ask: run.lastAsk))
          ..ask(const Reported('t1', AgentState.working))
          ..pass(second)
          ..ask(Took('t1', form: 'fix the parser', at: run.now, line: 'yours'))
          ..ask(TurnBegan('t1', at: run.now))
          ..pass(minute)
          ..record = storedBeforeS674(run.record);
      });

      test(
        'when the end of the turn before, an hour old, is read back, '
        'then it works still, its message\'s turn open.',
        () {
          run.ask(endRead(run, const Duration(hours: 1), 5000));

          expect(
            (
              run.record.atWork,
              run.record.liveTurns.length,
              run.record.liveAsks.length,
            ),
            (true, 1, 1),
          );
        },
      );

      test(
        'when its turn\'s start is read back, and then the end of the turn before, an hour old, '
        'then it works still, its message\'s turn open.',
        () {
          run
            ..ask(
              TurnBegan(
                't1',
                at: run.now.subtract(minute),
                place: const TranscriptPlace(AgentRun.transcript, 8000),
              ),
            )
            ..ask(endRead(run, const Duration(hours: 1), 5000));

          expect(
            (
              run.record.atWork,
              run.record.liveTurns.length,
              run.record.liveAsks.length,
            ),
            (true, 1, 1),
          );
        },
      );

      test(
        'when its own turn\'s end is read back, from while the server was down, '
        'and hc says it is idle, '
        'then it is Resting.',
        () {
          run
            ..ask(endRead(run, second, 9000))
            ..ask(const Reported('t1', AgentState.idle));

          expect(run.phase, AgentPhase.resting);
        },
      );

      test(
        'when its turn ends, and hc says it is idle, '
        'then it is Resting.',
        () {
          run
            ..ask(TurnEnded('t1', at: run.now))
            ..ask(const Reported('t1', AgentState.idle));

          expect(run.phase, AgentPhase.resting);
        },
      );
    },
  );

  group(
    'Given your message "Go on" typed into an agent on "t1", no line of it read yet, as a server before S674 kept its record,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const YourMessage());
        run
          ..ask(Sending('t1', ask: run.lastAsk, form: 'go on'))
          ..ask(LaneAnswered('t1', ask: run.lastAsk))
          ..ask(const Reported('t1', AgentState.working))
          ..pass(second)
          ..record = storedBeforeS674(run.record);
      });

      test(
        'when a "Go on" from an hour before is read back, with its turn\'s end, '
        'then yours is under way still.',
        () {
          run
            ..ask(
              Took(
                't1',
                form: 'go on',
                at: run.now.subtract(const Duration(hours: 1)),
                line: 'older',
                place: const TranscriptPlace(AgentRun.transcript, 4000),
              ),
            )
            ..ask(endRead(run, const Duration(minutes: 59), 5000));

          expect(
            (run.record.liveTurns.length, run.record.liveAsks.length),
            (1, 1),
          );
        },
      );

      test(
        'when its own line comes, its turn ends, and hc says it is idle, '
        'then it is Resting.',
        () {
          run
            ..ask(Took('t1', form: 'go on', at: run.now, line: 'yours'))
            ..pass(second)
            ..ask(TurnEnded('t1', at: run.now))
            ..ask(const Reported('t1', AgentState.idle));

          expect(run.phase, AgentPhase.resting);
        },
      );
    },
  );

  group(
    'Given your message waiting in the queue of an agent at work on "t1", as a server before S674 kept its record,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..ask(TurnBegan('t1', at: machineEpoch))
          ..pass(minute)
          ..ask(const YourMessage());
        run
          ..ask(Sending('t1', ask: run.lastAsk, form: 'and the lexer'))
          ..ask(LaneAnswered('t1', ask: run.lastAsk))
          ..ask(
            Took('t1', form: 'and the lexer', at: run.now, queued: true),
          )
          ..pass(second)
          ..record = storedBeforeS674(run.record);
      });

      test(
        'when the turn it was queued in ends, '
        'then it waits still.',
        () {
          run.ask(TurnEnded('t1', at: run.now));

          expect(run.record.liveAsks.single.waiting, isTrue);
        },
      );

      test(
        'when a turn begun after it was queued ends, '
        'then it waits no more.',
        () {
          run
            ..ask(TurnBegan('t1', at: run.now))
            ..pass(second)
            ..ask(TurnEnded('t1', at: run.now));

          expect(run.record.liveAsks, isEmpty);
        },
      );
    },
  );

  group(
    'Given your message typed into an agent on "t1", no line of it read, and hc\'s word on it not at rest,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..pass(minute)
          ..ask(const YourMessage());
        run
          ..ask(Sending('t1', ask: run.lastAsk, form: 'go on'))
          ..ask(LaneAnswered('t1', ask: run.lastAsk))
          ..ask(const Reported('t1', AgentState.working))
          ..pass(second);
      });

      test(
        'when a start\'s read finds the newest end a minute before it, a server before S674 keeps that for its rest, and hc says it is idle, '
        'then your message is under way still.',
        () {
          run
            ..ask(AsksRead('t1', endedAt: machineEpoch))
            ..record = storedBeforeS674(run.record)
            ..ask(const Reported('t1', AgentState.idle));

          expect(run.record.liveAsks, hasLength(1));
        },
      );

      test(
        'when a start\'s read finds the newest end after it, a server before S674 keeps that for its rest, and hc says it is idle, '
        'then your message is under way no more.',
        () {
          run
            ..ask(AsksRead('t1', endedAt: run.now))
            ..record = storedBeforeS674(run.record)
            ..ask(const Reported('t1', AgentState.idle));

          expect(run.record.liveAsks, isEmpty);
        },
      );
    },
  );

  group(
    'Given a resting agent on "t1" whose /compact went in a second ago, as a server before S674 kept its record,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..pass(minute)
          ..ask(const UnitCompact('S163'));
        run
          ..ask(Handed('t1', ask: run.lastAsk, at: run.now))
          ..pass(second)
          ..record = storedBeforeS674(run.record);
      });

      test(
        'when an earlier compaction\'s line is read back, '
        'then its own is still under way.',
        () {
          run.ask(
            Compacted(
              't1',
              at: machineEpoch,
              place: const TranscriptPlace(AgentRun.transcript, 400),
            ),
          );

          expect(run.record.compactions.single.phase, CompactionPhase.asked);
        },
      );

      test(
        'when its own line comes, '
        'then its compaction is done.',
        () {
          run.ask(Compacted('t1', at: run.now));

          expect(
            run.record.compactions.single.phase,
            CompactionPhase.compacted,
          );
        },
      );
    },
  );
}
