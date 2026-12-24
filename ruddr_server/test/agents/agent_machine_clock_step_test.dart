import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// An agent rests once its turn ends on a computer whose clock steps back
/// and on, as WSL's does (S674): what its transcript's lines answer and
/// which came first are told by where they stand, never by their dates.
void main() {
  const back = Duration(milliseconds: -2400);
  const on = Duration(milliseconds: 2400);
  const second = Duration(seconds: 1);

  /// What [run] typed last.
  Typing typedLast(AgentRun run) => run.effects.whereType<TypeIn>().last.what;

  /// Has you type a task in [terminal] itself, and its agent do it: its turn
  /// begun and ended by its lines alone (mechanics only).
  void doesYourTyping(AgentRun run, String terminal) {
    run
      ..ask(Reported(terminal, AgentState.working))
      ..ask(TurnBegan(terminal, at: run.now))
      ..pass(const Duration(milliseconds: 100))
      ..ask(TurnEnded(terminal, at: run.now))
      ..ask(Reported(terminal, AgentState.idle));
  }

  group(
    'Given a resting agent on "t1" your message is typed into, '
    'and a clock that then steps back by 2.4 s,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const YourMessage());
        run
          ..ask(Sending('t1', ask: run.lastAsk, form: 'your message'))
          ..ask(LaneAnswered('t1', ask: run.lastAsk))
          ..ask(const Reported('t1', AgentState.working))
          ..step(back);
      });

      test(
        'when its line comes, dated before it was typed, and its turn ends, '
        'then it is Resting.',
        () {
          run
            ..ask(Took('t1', form: 'your message', at: run.now))
            ..ask(TurnBegan('t1', at: run.now))
            ..pass(second)
            ..ask(TurnEnded('t1', at: run.now))
            ..ask(const Reported('t1', AgentState.idle));

          expect(run.phase, AgentPhase.resting);
        },
      );

      test(
        'when its line comes, the clock steps on by 2.4 s, and its turn ends, '
        'then it is Resting.',
        () {
          run
            ..ask(Took('t1', form: 'your message', at: run.now))
            ..ask(TurnBegan('t1', at: run.now))
            ..step(on)
            ..pass(second)
            ..ask(TurnEnded('t1', at: run.now))
            ..ask(const Reported('t1', AgentState.idle));

          expect(run.phase, AgentPhase.resting);
        },
      );
    },
  );

  group(
    'Given an agent on "t1" that took your message, '
    'and a clock that steps back by 2.4 s while it works,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const YourMessage());
        run
          ..ask(Sending('t1', ask: run.lastAsk, form: 'your message'))
          ..ask(LaneAnswered('t1', ask: run.lastAsk))
          ..ask(const Reported('t1', AgentState.working))
          ..ask(Took('t1', form: 'your message', at: run.now))
          ..ask(TurnBegan('t1', at: run.now))
          ..pass(second)
          ..step(back);
      });

      test(
        'when its turn ends, dated before it began, '
        'then it is Resting.',
        () {
          run
            ..ask(TurnEnded('t1', at: run.now))
            ..ask(const Reported('t1', AgentState.idle));

          expect(run.phase, AgentPhase.resting);
        },
      );

      test(
        'when its turn ends and another begins, dated before the first began, '
        'then it is at work.',
        () {
          run
            ..ask(TurnEnded('t1', at: run.now))
            ..pass(const Duration(milliseconds: 1))
            ..ask(TurnBegan('t1', at: run.now));

          expect(run.record.atWork, isTrue);
        },
      );
    },
  );

  test(
    'Given an agent whose turn ended, '
    'when the clock steps back by 2.4 s and your next message is typed, taken and its turn ends, '
    'then it is Resting.',
    () {
      final run = AgentRun.restingOn('t1')
        ..ask(TurnBegan('t1', at: machineEpoch))
        ..ask(TurnEnded('t1', at: machineEpoch))
        ..step(back)
        ..ask(const YourMessage());
      run
        ..ask(Sending('t1', ask: run.lastAsk, form: 'your message'))
        ..ask(LaneAnswered('t1', ask: run.lastAsk))
        ..ask(const Reported('t1', AgentState.working))
        ..pass(const Duration(milliseconds: 100))
        ..ask(Took('t1', form: 'your message', at: run.now))
        ..ask(TurnBegan('t1', at: run.now))
        ..pass(const Duration(milliseconds: 100))
        ..ask(TurnEnded('t1', at: run.now))
        ..ask(const Reported('t1', AgentState.idle));

      expect(run.phase, AgentPhase.resting);
    },
  );

  test(
    'Given an agent compacted by your Compact now, '
    'when the clock steps back by 2.4 s, it does a task you type in its terminal, and you pick opus high, '
    'then it compacts first, that task to compact.',
    () {
      final run = AgentRun.restingOn('t1')
        ..hadTurn = true
        ..ask(const CompactNow());
      run
        ..ask(Handed('t1', ask: run.lastAsk, at: run.now))
        ..ask(LaneAnswered('t1', ask: run.lastAsk))
        ..ask(const Reported('t1', AgentState.working))
        ..ask(Compacted('t1', at: run.now))
        ..ask(const Reported('t1', AgentState.idle));

      run.step(back);
      doesYourTyping(run, 't1');
      run.ask(Pick(RunsOn(model: 'opus', effort: 'high')));

      expect(typedLast(run), Typing.compact);
    },
  );

  test(
    'Given an agent compacted by a /compact you typed in its terminal, '
    'when the clock steps back by 2.4 s, it does a task you type there, and you pick opus high, '
    'then it compacts first, that task to compact.',
    () {
      final run = AgentRun.restingOn('t1')
        ..hadTurn = true
        ..ask(const Reported('t1', AgentState.working));
      run
        ..ask(Compacted('t1', at: run.now))
        ..ask(const Reported('t1', AgentState.idle));

      run.step(back);
      doesYourTyping(run, 't1');
      run.ask(Pick(RunsOn(model: 'opus', effort: 'high')));

      expect(typedLast(run), Typing.compact);
    },
  );

  test(
    'Given an agent started fresh, its new session resting on "t2", '
    'when the clock steps back by 2.4 s, it does a task you type there, and you pick opus high, '
    'then it compacts first, that task to compact.',
    () {
      final run = AgentRun.restingOn('t1')..hadTurn = true;
      run.askAll([const StartFresh(), const ProcessEnded('t1')]);
      run.askAll([
        Launched(run.attempt, 't2'),
        const SessionKnown('t2'),
        const Reported('t2', AgentState.idle),
      ]);

      run.step(back);
      doesYourTyping(run, 't2');
      run.ask(Pick(RunsOn(model: 'opus', effort: 'high')));

      expect(typedLast(run), Typing.compact);
    },
  );

  test(
    'Given an agent on "t1" whose turn ended short on capacity, its next try typed in, '
    'when that turn\'s own end comes after all, the try\'s line not come yet, '
    'then its interruption stays until the try gets through.',
    () {
      final run = AgentRun.restingOn('t1')
        ..ask(const Reported('t1', AgentState.working))
        ..ask(TurnBegan('t1', at: machineEpoch))
        ..pass(second);
      run
        ..ask(
          TurnFailed(
            't1',
            interruptionOf(InterruptionCause.capacity, run.now),
          ),
        )
        ..ask(const Reported('t1', AgentState.error))
        ..ask(const NextTry());
      run
        ..ask(Typed('t1', ask: run.lastAsk))
        ..pass(second)
        ..ask(TurnEnded('t1', at: run.now));

      expect(run.record.interruption?.cause, InterruptionCause.capacity);
    },
  );

  group(
    'Given a resting agent on "t1" whose /compact goes in after a line its transcript got,',
    () {
      late AgentRun run;
      late TranscriptPlace before;

      setUp(() {
        run = AgentRun.restingOn('t1');
        before = run.writtenNow();
        run
          ..pass(second)
          ..ask(const UnitCompact('S163'));
        run.ask(Handed('t1', ask: run.lastAsk, at: run.now));
      });

      test(
        'when the clock steps back by 2.4 s and its compaction\'s line comes, dated before its /compact went in, '
        'then its compaction is done.',
        () {
          run
            ..step(back)
            ..ask(Compacted('t1', at: run.now));

          expect(
            run.record.compactions.single.phase,
            CompactionPhase.compacted,
          );
        },
      );

      test(
        'when that line is read again as an earlier compaction\'s, '
        'then its own is still under way.',
        () {
          run.ask(Compacted('t1', at: run.now, place: before));

          expect(run.record.compactions.single.phase, CompactionPhase.asked);
        },
      );
    },
  );

  group(
    'Given an agent whose turn ended on its transcript\'s line at 9,000, and that a `/clear` then moved to another transcript,',
    () {
      const cleared = '/scratch/atlas-cleared.jsonl';
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(
            TurnBegan(
              't1',
              at: machineEpoch,
              place: const TranscriptPlace(AgentRun.transcript, 8000),
            ),
          )
          ..ask(
            TurnEnded(
              't1',
              at: machineEpoch,
              place: const TranscriptPlace(AgentRun.transcript, 9000),
            ),
          )
          ..transcripts.add(cleared);
      });

      test(
        'when a turn begins on that transcript\'s line at 200, '
        'then it is at work.',
        () {
          run.ask(
            TurnBegan(
              't1',
              at: machineEpoch,
              place: const TranscriptPlace(cleared, 200),
            ),
          );

          expect(run.record.atWork, isTrue);
        },
      );

      test(
        'when a turn begins on that transcript\'s line at 200 and ends on its line at 300, '
        'then it is Resting.',
        () {
          run
            ..ask(
              TurnBegan(
                't1',
                at: machineEpoch,
                place: const TranscriptPlace(cleared, 200),
              ),
            )
            ..ask(
              TurnEnded(
                't1',
                at: machineEpoch,
                place: const TranscriptPlace(cleared, 300),
              ),
            );

          expect((run.phase, run.record.atWork), (AgentPhase.resting, false));
        },
      );
    },
  );

  test(
    'Given an agent whose turn ended, and a clock that steps back by 2.4 s every 37.5 s and on again between, '
    'when 750 messages are typed, one every 50 ms of that round, each line half a second after, '
    'then it rests as each turn ends.',
    () {
      // The wall's clock at each moment of the steady one, in a round of
      // 37.5 s: as told, on for its first half, 2.4 s back for its second.
      const round = 37500;
      Duration off(int ms) => ms % round < round ~/ 2 ? Duration.zero : back;

      final atWork = <int>[];
      for (var message = 0; message < 750; message++) {
        final run = AgentRun.restingOn('t1');
        var ms = message * 50;
        void pass(int by) {
          run
            ..pass(Duration(milliseconds: by))
            ..step(off(ms + by) - off(ms));
          ms += by;
        }

        run.ask(const YourMessage());
        run
          ..ask(Sending('t1', ask: run.lastAsk, form: 'your message'))
          ..ask(LaneAnswered('t1', ask: run.lastAsk))
          ..ask(const Reported('t1', AgentState.working));
        pass(500);
        run
          ..ask(Took('t1', form: 'your message', at: run.now))
          ..ask(TurnBegan('t1', at: run.now));
        pass(5000);
        run
          ..ask(TurnEnded('t1', at: run.now))
          ..ask(const Reported('t1', AgentState.idle));
        if (run.phase != AgentPhase.resting) atWork.add(message);
      }

      expect(atWork, isEmpty);
    },
  );
}
