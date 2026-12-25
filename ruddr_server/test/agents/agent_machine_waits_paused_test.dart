import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';
import 'support/paused_runs.dart';

/// What an agent a pause took as it waited on your Allow? owes the line of,
/// as it's back (S744; handbrake/p1 A): its turn, and what it waited for,
/// however little of it was read since. A restart alone leaves it to wait
/// for you (startup.md).
void main() {
  const minute = Duration(minutes: 1);
  const push = WaitedFor('a1', tool: 'Bash', summary: 'git push');
  const pushDenied = WaitedFor(
    'a1',
    tool: 'Bash',
    summary: 'git push',
    denied: true,
  );

  /// What [run]'s live terminal owes the line of: its turn, and the summary
  /// of what it waited for.
  (bool?, String?) owedBy(AgentRun run) {
    final owed = run.record.liveTerminal?.owesLine;
    return (owed?.turn, owed?.waited?.summary);
  }

  group(
    'Given a Claude on "t1" that waits on your Allow? for `git push`, its pause a minute at most,',
    () {
      late AgentRun run;
      late DateTime by;

      setUp(() {
        run = atWorkOn('t1')
          ..ask(
            const Reported(
              't1',
              AgentState.blocked,
              asks: true,
              waitsFor: push,
            ),
          );
        by = run.now.add(minute);
        run.ask(Pause(by: by));
      });

      test(
        'when that minute is over and you resume it on "t2", '
        'then it owes the line of its turn, and of `git push` (handbrake/p1 A).',
        () {
          run.ask(PauseDue(by));
          endsInTurn(run, 't1');
          resumesOn(run, 't2');

          expect(owedBy(run), (true, 'git push'));
        },
      );

      test(
        'when that minute is over, its transcript\'s read giving no answer, and you resume it on "t2", '
        'then it owes the line of its turn, and of `git push`, all the same.',
        () {
          run
            ..ask(PauseDue(by))
            ..ask(const ProcessEnded('t1', killed: true))
            ..ask(const LossUnread('t1'));
          resumesOn(run, 't2');

          expect(owedBy(run), (true, 'git push'));
        },
      );

      test(
        'when that minute is over, and you resume it before it stopped, '
        'then it owes the line of its turn, and of `git push`, on "t2".',
        () {
          run
            ..ask(PauseDue(by))
            ..ask(const Resume())
            ..ask(const ProcessEnded('t1', killed: true));
          upOn(run, 't2');

          expect(owedBy(run), (true, 'git push'));
        },
      );

      test(
        'when a restart loses "t1" before that minute, and you resume it on "t2", '
        'then it owes the line of its turn, and of `git push`.',
        () {
          run
            ..ask(const TerminalLost('t1'))
            ..ask(
              const TranscriptsRead(lost: 't1', atRest: false, forLoss: true),
            );
          resumesOn(run, 't2');

          expect(owedBy(run), (true, 'git push'));
        },
      );

      test(
        'when your Deny is in as that minute ends, and you resume it on "t2", '
        'then it owes the line of its turn, and of nothing it waited for.',
        () {
          run
            ..ask(
              const Reported('t1', AgentState.blocked, waitsFor: pushDenied),
            )
            ..ask(PauseDue(by));
          endsInTurn(run, 't1');
          resumesOn(run, 't2');

          expect(owedBy(run), (true, null));
        },
      );
    },
  );

  group(
    'Given a Claude on "t1" at work again in its turn, once you denied its `git push`,',
    () {
      late AgentRun run;

      setUp(() {
        run = atWorkOn('t1')
          ..askAll([
            const Reported(
              't1',
              AgentState.blocked,
              asks: true,
              waitsFor: push,
            ),
            const Reported('t1', AgentState.blocked, waitsFor: pushDenied),
            const Reported('t1', AgentState.working),
          ]);
      });

      /// The summaries of what you denied "t1", as its record has them.
      List<String> denied() => [
        ...?run.record.liveTerminal?.denied.map((it) => it.summary),
      ];

      test(
        'when it waits on you for another command, '
        'then its record holds `git push` as denied still.',
        () {
          run.ask(
            const Reported(
              't1',
              AgentState.blocked,
              asks: true,
              waitsFor: WaitedFor('a2', tool: 'Bash', summary: 'git status'),
            ),
          );

          expect(denied(), ['git push']);
        },
      );

      test(
        'when it rests, '
        'then its record holds nothing as denied.',
        () {
          run.ask(const Reported('t1', AgentState.idle));

          expect(denied(), isEmpty);
        },
      );
    },
  );

  group(
    'Given a Claude on "t1" that waits on your Allow? for `git push`, never paused,',
    () {
      late AgentRun run;

      setUp(() {
        run = atWorkOn('t1')
          ..ask(
            const Reported(
              't1',
              AgentState.blocked,
              asks: true,
              waitsFor: push,
            ),
          );
      });

      test(
        'when a restart loses "t1", and you resume it on "t2", '
        'then it owes no line: it waits for you (startup.md).',
        () {
          run.ask(const TerminalLost('t1'));
          resumesOn(run, 't2');

          expect(run.record.liveTerminal?.owesLine, isNull);
        },
      );
    },
  );
}
