import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// Which message a line of an agent's transcript shows went in (S857), in the
/// agent's record: the one its ask typed, told by [WentIn] with what held it,
/// so it goes from there and no other does. An ask outlives its terminal while a
/// line written as that ended may still show it.
void main() {
  /// Each of [run]'s messages told gone in, by the held one it was and the line
  /// that shows it (mechanics only).
  List<(int?, String, bool)> wentIn(AgentRun run) => [
    for (final it in run.effects.whereType<WentIn>())
      (it.held, it.line, it.queued),
  ];

  /// What [run] told of your sends' lines: each drawn by one, and each that no
  /// line comes for any more (mechanics only).
  List<AgentEffect> sendsTold(AgentRun run) => [
    for (final it in run.effects)
      if (it is SendTyped || it is Lineless) it,
  ];

  /// Types into [run]'s "t1" its next message, which reads as [form], held
  /// message [held], or your [send], hc answering it (mechanics only).
  void types(AgentRun run, String form, {int? held, String? send}) {
    run.ask(const YourMessage());
    final ask = run.lastAsk;
    run.askAll([
      Sending('t1', ask: ask, form: form, held: held, send: send),
      LaneAnswered('t1', ask: ask),
    ]);
  }

  /// [run]'s "t1"'s transcript showing at its end that its agent took a message
  /// reading as [form], or, [queued], has it in its queue, by [line] (mechanics
  /// only).
  void shows(
    AgentRun run,
    String form, {
    required String line,
    bool queued = false,
  }) => run
    ..pass(const Duration(seconds: 1))
    ..ask(Took('t1', form: form, at: run.now, queued: queued, line: line));

  group(
    'Given an agent on "t1", held messages 7 and 8, both "Same", typed into it,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1');
        types(run, 'same', held: 7);
        types(run, 'same', held: 8);
      });

      test('when its transcript shows "Same" by line-1, '
          'then 7 went in, and 8 didn\'t.', () {
        shows(run, 'same', line: 'line-1');

        expect(wentIn(run), [(7, 'line-1', false)]);
      });

      test('when its transcript shows "Same" by line-1, read twice, '
          'then 7 alone went in.', () {
        shows(run, 'same', line: 'line-1');
        shows(run, 'same', line: 'line-1');

        expect(wentIn(run), [(7, 'line-1', false)]);
      });

      test('when its transcript shows "Same" by line-1 and by line-2, '
          'then 7 went in by the first and 8 by the second.', () {
        shows(run, 'same', line: 'line-1');
        shows(run, 'same', line: 'line-2');

        expect(wentIn(run), [(7, 'line-1', false), (8, 'line-2', false)]);
      });

      test('when its transcript shows "Another", '
          'then none of them went in.', () {
        shows(run, 'another', line: 'line-1');

        expect(wentIn(run), isEmpty);
      });

      test(
        'when its agent queues the first by queue-1, then takes it by line-1, '
        'then 7 went in, told as it was queued and as it was taken, and 8 didn\'t.',
        () {
          shows(run, 'same', line: 'queue-1', queued: true);
          shows(run, 'same', line: 'line-1');

          expect(wentIn(run), [(7, 'queue-1', true), (7, 'line-1', false)]);
        },
      );

      test(
        'when the server starts again, and its transcript shows "Same" by line-1, '
        'then 7 went in, and 8 didn\'t.',
        () {
          run.restart([
            HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
          ]);
          shows(run, 'same', line: 'line-1');

          expect(wentIn(run), [(7, 'line-1', false)]);
        },
      );

      test(
        'when its terminal ends, and its transcript, read back, shows "Same" by line-1, '
        'then 7 went in, and 8 didn\'t.',
        () {
          run.ask(const ProcessEnded('t1'));
          shows(run, 'same', line: 'line-1');

          expect(wentIn(run), [(7, 'line-1', false)]);
        },
      );

      test(
        'when its terminal ends, the server starts again, and its transcript, read back, shows "Same" by line-1, read twice, '
        'then 7 alone went in.',
        () {
          run
            ..ask(const ProcessEnded('t1'))
            ..restart(const []);
          shows(run, 'same', line: 'line-1');
          shows(run, 'same', line: 'line-1');

          expect(wentIn(run), [(7, 'line-1', false)]);
        },
      );

      test(
        'when its terminal ends and its transcript was read to its end, and then shows "Same" by line-1, '
        'then none of them went in: each waits to be typed again.',
        () {
          run.askAll(const [ProcessEnded('t1'), ReadToEnd('t1')]);
          shows(run, 'same', line: 'line-1');

          expect(wentIn(run), isEmpty);
        },
      );
    },
  );

  group(
    'Given a paused agent resumed on "t2", held message 7, "Same", typed into it before its session named the transcript it goes on in,',
    () {
      late AgentRun run;
      late TranscriptPlace before;

      setUp(() {
        run = AgentRun.pausedFrom('t1')..ask(const Resume());
        before = run.writtenNow();
        final (:path, :offset) = (
          path: before.path,
          offset: run.writtenNow().offset,
        );
        run
          ..transcripts.clear()
          ..askAll([
            Launched(
              run.attempt,
              't2',
              resumedAt: (path: path, offset: offset),
            ),
            const Reported('t2', AgentState.idle),
            const YourMessage(),
          ]);
        final ask = run.lastAsk;
        run.askAll([
          Sending('t2', ask: ask, form: 'same', held: 7),
          LaneAnswered('t2', ask: ask),
        ]);
      });

      test(
        'when its session names that transcript, its terminal ends, and the transcript, read back, shows "Same" by line-1 since, '
        'then 7 went in.',
        () {
          run
            ..askAll([
              const SessionKnown('t2', transcripts: [AgentRun.transcript]),
              const ProcessEnded('t2'),
            ])
            ..pass(const Duration(seconds: 1))
            ..ask(
              Took(
                't2',
                form: 'same',
                at: run.now,
                line: 'line-1',
                place: run.writtenNow(),
              ),
            );

          expect(wentIn(run), [(7, 'line-1', false)]);
        },
      );

      test(
        'when its session names that transcript, which, read whole, shows "Same" from before it was resumed, '
        'then 7 didn\'t go in by it.',
        () {
          run
            ..ask(const SessionKnown('t2', transcripts: [AgentRun.transcript]))
            ..ask(
              Took(
                't2',
                form: 'same',
                at: run.now.subtract(const Duration(hours: 1)),
                line: 'older',
                place: before,
              ),
            );

          expect(wentIn(run), isEmpty);
        },
      );
    },
  );

  test(
    'Given an agent on "t1", its transcript showing "Same" already, '
    'when "Same", held message 7, is typed into it, and that older line is read back, '
    'then 7 didn\'t go in by it.',
    () {
      final run = AgentRun.restingOn('t1');
      final (:at, :place) = (at: run.now, place: run.writtenNow());
      run.pass(const Duration(seconds: 1));
      types(run, 'same', held: 7);
      run.ask(Took('t1', form: 'same', at: at, line: 'before', place: place));

      expect(wentIn(run), isEmpty);
    },
  );

  test(
    'Given an agent on "t1", "Same" typed straight into it, its Enter held by a question, '
    'when it\'s kept as held message 7, and its transcript shows it by line-1, '
    'then 7 went in.',
    () {
      final run = AgentRun.restingOn('t1')..ask(const YourMessage());
      final ask = run.lastAsk;
      run.askAll([
        Sending('t1', ask: ask, form: 'same', send: 'app-1'),
        HeldAs('t1', ask: ask, held: 7),
      ]);
      shows(run, 'same', line: 'line-1');

      expect(wentIn(run), [(7, 'line-1', false)]);
    },
  );

  group(
    'Given an agent on "t1", held message 7, "Same", typed into it, queued by queue-1 and pulled back out of its queue by pull-1, the server holding it still,',
    () {
      late AgentRun run;
      late Pulled pull;

      setUp(() {
        run = AgentRun.workingOn('t1');
        types(run, 'same', held: 7);
        shows(run, 'same', line: 'queue-1', queued: true);
        pull = Pulled(
          't1',
          form: 'same',
          at: run.now,
          line: 'pull-1',
          stillHeld: const {7},
        );
        run
          ..pass(const Duration(seconds: 1))
          ..ask(pull);
      });

      test(
        'when you press Enter on it in its terminal, its transcript showing it by line-1, '
        'then 7 went in by that line.',
        () {
          shows(run, 'same', line: 'line-1');

          expect(wentIn(run), [(7, 'queue-1', true), (7, 'line-1', false)]);
        },
      );

      test(
        'when it goes into that queue again, by queue-2, '
        'then 7 waits there.',
        () {
          shows(run, 'same', line: 'queue-2', queued: true);

          expect(wentIn(run), [(7, 'queue-1', true), (7, 'queue-2', true)]);
        },
      );

      test(
        'when the server starts again and reads queue-1 and pull-1 once more, '
        'then 7 is typed still, in no queue.',
        () {
          run
            ..restart([
              HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
            ])
            ..ask(
              Took(
                't1',
                form: 'same',
                at: pull.at!,
                queued: true,
                line: 'queue-1',
              ),
            )
            ..ask(pull);

          expect(
            [for (final it in run.record.liveAsks) (it.held, it.waiting)],
            [(7, false)],
          );
        },
      );
    },
  );

  group(
    'Given an agent on "t1", held message 7, "Same", waiting in its queue as it moves to another transcript, as a `/clear` does,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1');
        types(run, 'same', held: 7);
        shows(run, 'same', line: 'queue-1', queued: true);
        run.transcripts.add('/scratch/atlas-cleared.jsonl');
      });

      test(
        'when held message 8, "Same", is typed into it, and that transcript shows "Same" by line-1, '
        'then 8 went in by it.',
        () {
          types(run, 'same', held: 8);
          shows(run, 'same', line: 'line-1');

          expect(wentIn(run).last, (8, 'line-1', false));
        },
      );

      test(
        'when that transcript shows "Same" by line-1, nothing else typed, as a session that goes on in another file does, '
        'then 7 went in by it.',
        () {
          shows(run, 'same', line: 'line-1');

          expect(wentIn(run).last, (7, 'line-1', false));
        },
      );
    },
  );

  test(
    'Given an agent on "t1", held messages 7 and 8, both "Same", typed into it and queued, '
    'when both are pulled back at once, the server holding them still, '
    'then both are typed still, in no queue.',
    () {
      final run = AgentRun.workingOn('t1');
      types(run, 'same', held: 7);
      types(run, 'same', held: 8);
      shows(run, 'same', line: 'queue-1', queued: true);
      final first = run.now;
      shows(run, 'same', line: 'queue-2', queued: true);
      final second = run.now;
      run
        ..pass(const Duration(seconds: 1))
        ..askAll([
          Pulled(
            't1',
            form: 'same',
            at: first,
            line: 'pull-1',
            stillHeld: const {7, 8},
          ),
          Pulled(
            't1',
            form: 'same',
            at: second,
            line: 'pull-2',
            stillHeld: const {7, 8},
          ),
        ]);

      expect(
        [for (final it in run.record.liveAsks) (it.held, it.waiting)],
        [(7, false), (8, false)],
      );
    },
  );

  test(
    'Given an agent on "t1", held message 7, "Same", typed into it and queued, its row gone since, '
    'when it is pulled back, '
    'then nothing of it is on its way: you have it in its box.',
    () {
      final run = AgentRun.workingOn('t1');
      types(run, 'same', held: 7);
      shows(run, 'same', line: 'queue-1', queued: true);
      final queuedAt = run.now;
      run
        ..pass(const Duration(seconds: 1))
        ..ask(Pulled('t1', form: 'same', at: queuedAt, line: 'pull-1'));

      expect(run.record.liveAsks, isEmpty);
    },
  );

  group(
    'Given an agent on "t1" that took your "Same", sent as app-1, with no line of it,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const YourMessage());
        final ask = run.lastAsk;
        run
          ..askAll([
            Sending('t1', ask: ask, form: 'same', send: 'app-1'),
            LaneAnswered('t1', ask: ask),
          ])
          ..pass(const Duration(seconds: 1))
          ..ask(TookUnseen('t1', ask: ask));
      });

      test('when its line comes late, '
          'then app-1 is drawn by it.', () {
        shows(run, 'same', line: 'line-1');

        expect(sendsTold(run), [const SendTyped('app-1', 'line-1')]);
      });

      test('when the server starts again, and its line is read then, '
          'then app-1 is drawn by it.', () {
        run.restart([
          HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
        ]);
        shows(run, 'same', line: 'line-1');

        expect(sendsTold(run), [const SendTyped('app-1', 'line-1')]);
      });

      test('when its transcript shows "Another", '
          'then no line of app-1 is waited for any more.', () {
        shows(run, 'another', line: 'line-1');

        expect(sendsTold(run), [const Lineless('app-1')]);
      });

      test(
        'when its terminal ends, and its transcript, read to its end, shows none of it, '
        'then no line of app-1 is waited for any more.',
        () {
          run.askAll(const [ProcessEnded('t1'), ReadToEnd('t1')]);

          expect(sendsTold(run), [const Lineless('app-1')]);
        },
      );
    },
  );

  group(
    'Given an agent on "t1" whose box kept your "Same", sent as app-1, its Enter lost,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const YourMessage());
        final ask = run.lastAsk;
        run.askAll([
          Sending('t1', ask: ask, form: 'same', send: 'app-1'),
          LaneAnswered('t1', ask: ask),
          LeftInBox('t1', ask: ask, stays: true),
        ]);
      });

      test(
        'when its transcript shows "Same", as you press that Enter in its terminal, '
        'then app-1 is drawn by that line.',
        () {
          shows(run, 'same', line: 'line-1');

          expect(sendsTold(run), [const SendTyped('app-1', 'line-1')]);
        },
      );

      test(
        'when its transcript shows "Another" first, and then "Same", '
        'then app-1 is drawn by its own line.',
        () {
          shows(run, 'another', line: 'line-1');
          shows(run, 'same', line: 'line-2');

          expect(sendsTold(run), [const SendTyped('app-1', 'line-2')]);
        },
      );

      test(
        'when app-1 is sent again, and its transcript shows "Same" once, '
        'then app-1 is drawn by that line, once.',
        () {
          types(run, 'same', send: 'app-1');
          shows(run, 'same', line: 'line-1');

          expect(sendsTold(run), [const SendTyped('app-1', 'line-1')]);
        },
      );
    },
  );

  test(
    'Given an agent on "t1" that took held message 7, "Same", with no line of it, '
    'when that stands in its chat as your send app-1, and its line comes late, '
    'then app-1 is drawn by it.',
    () {
      final run = AgentRun.restingOn('t1');
      types(run, 'same', held: 7);
      final ask = run.lastAsk;
      run
        ..pass(const Duration(seconds: 1))
        ..askAll([
          TookUnseen('t1', ask: ask),
          SentAs('t1', ask: ask, send: 'app-1'),
        ]);
      shows(run, 'same', line: 'line-1');

      expect(sendsTold(run), [const SendTyped('app-1', 'line-1')]);
    },
  );

  test(
    'Given an agent on "t1" that took "Same" by line-1, nothing else on its way, '
    'when it takes "Another" by line-2, '
    'then its record keeps line-2 alone: no line before it can be another\'s.',
    () {
      final run = AgentRun.restingOn('t1');
      types(run, 'same', held: 7);
      shows(run, 'same', line: 'line-1');
      types(run, 'another', held: 8);
      shows(run, 'another', line: 'line-2');

      expect(run.record.liveTerminal?.proven.keys, ['line-2']);
    },
  );
}
