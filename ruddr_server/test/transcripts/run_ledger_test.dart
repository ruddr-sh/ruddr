import 'package:ruddr_server/src/antigravity/antigravity_reads.dart'
    show AntigravityTasks;
import 'package:ruddr_server/src/claude/claude_reads.dart' show BackgroundTasks;
import 'package:ruddr_server/src/codex/codex_reads.dart' show CodexCommands;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:ruddr_server/src/transcripts/run_ledger.dart';
import 'package:test/test.dart';

import '../antigravity/support/antigravity_steps.dart';
import 'support/fixtures.dart';
import 'support/subagent_sessions.dart';

/// What became of each thing an agent ran beside its turns, as its transcript
/// tells it (S976; chat.md, *What runs under its agent*): how it ended, when,
/// the tokens it took and how long it ran; what a call that started one is
/// marked by, and a command's view reads. On S974's and S975's probes, and
/// S732's of Antigravity 1.6.4.
void main() {
  Future<RunLedger> ledgerOf(
    BackgroundReader Function(String path) readerOf,
    List<String> lines,
  ) async {
    final path = '${(await scratchFolder()).path}/session.jsonl';
    await writeLines(path, lines);
    return (await readerOf(path).ran())!;
  }

  group(
    'Given Claude\'s session that ran five subagents and two commands, and was resumed after its process went (claude/subagents.jsonl),',
    () {
      group('when what it ran is read,', () {
        late RunLedger ran;

        setUpAll(() async {
          ran = await ledgerOf(
            BackgroundTasks.new,
            fixtureLines('claude/subagents.jsonl'),
          );
        });

        test(
          'then "Count the notes", in the background, is done, with the tokens and the time its notice tells.',
          () {
            final RanRun(:end, :tokens, :took) = ran.latest(claudeCounts)!;
            expect(
              (end?.how, end?.at, tokens, took),
              (
                RunEnding.done,
                DateTime.utc(2026, 12, 29, 18, 6, 55, 782),
                14734,
                const Duration(milliseconds: 22742),
              ),
            );
          },
        );

        test(
          'then "Read one note", which its turn waited for, is done, with the tokens and the time its result tells.',
          () {
            final RanRun(:end, :tokens, :took) = ran.latest(claudeReads)!;
            expect(
              (end?.how, tokens, took),
              (RunEnding.done, 15424, const Duration(milliseconds: 2065)),
            );
          },
        );

        test('then "Stop me" was stopped, as its agent stopped it.', () {
          final end = ran.latest(claudeStops)!.end;
          expect(
            (end?.how, end?.at),
            (RunEnding.stopped, DateTime.utc(2026, 12, 29, 18, 7, 20, 659)),
          );
        });

        test(
          'then "Wait a long while" was cut as its process went, at no time told.',
          () {
            final end = ran.latest(claudeWaits)!.end;
            expect((end?.how, end?.at), (RunEnding.restart, null));
          },
        );

        test(
          'then "Tick three times" has its command, the file it printed to, and its exit code.',
          () {
            final RanRun(:command, :printsTo, :end) = ran.latest('bt7ayjr6x')!;
            expect(
              (command, printsTo?.split('/').last, end?.how, end?.exitCode),
              (
                'for i in 1 2 3; do echo tick \$i; sleep 8; done',
                'bt7ayjr6x.output',
                RunEnding.done,
                0,
              ),
            );
          },
        );
      });
    },
  );

  group(
    'Given Claude\'s session whose subagent "Read one note" ended and was started again by a message, and whose turn waited for "Wait here" until you interrupted it (claude/subagent_again.jsonl),',
    () {
      group('when what it ran is read,', () {
        late RunLedger ran;

        setUpAll(() async {
          ran = await ledgerOf(
            BackgroundTasks.new,
            fixtureLines('claude/subagent_again.jsonl'),
          );
        });

        test(
          'then "Read one note" ran twice, each with its own end, and the message\'s call started the second.',
          () {
            final both = [
              for (final each in ran.runs)
                if (each.run.words == 'Read one note') each,
            ];
            expect(
              (
                both.length,
                both.first.end?.how,
                both.last.end?.how,
                both.last.end!.at!.isAfter(both.first.end!.at!),
                ran.runOf(both.last.run.call!)?.id,
              ),
              (2, RunEnding.done, RunEnding.done, true, both.first.id),
            );
          },
        );

        test('then "Wait here" was stopped.', () {
          final waited = ran.runs.singleWhere(
            (each) => each.run.words == 'Wait here',
          );
          expect(waited.end?.how, RunEnding.stopped);
        });
      });
    },
  );

  test(
    'Given Claude\'s notice that its subagent "Count the notes" failed, "API Error: 529 Overloaded", '
    'when what it ran is read, '
    'then that one failed, and why is those words.',
    () async {
      final lines = fixtureLines('claude/subagents.jsonl');
      final ran = await ledgerOf(BackgroundTasks.new, [
        ...lines.take(70),
        swapped(lines[70], {
          '<status>completed<': '<status>failed<',
          r'Agent \"Count the notes\" finished':
              r'Agent \"Count the notes\" failed: API Error: 529 Overloaded',
        }),
      ]);

      final end = ran.latest(claudeCounts)!.end;
      expect(
        (end?.how, end?.why),
        (RunEnding.failed, 'API Error: 529 Overloaded'),
      );
    },
  );

  group(
    'Given Codex\'s session whose count_txt completed, was given a task again and completed, was sent a message, and was interrupted in a third (codex/subagent_again.jsonl),',
    () {
      group('when what it ran is read,', () {
        late RunLedger ran;

        setUpAll(() async {
          ran = await ledgerOf(
            CodexCommands.new,
            fixtureLines('codex/subagent_again.jsonl'),
          );
        });

        test('then it ran three times: done, done and stopped.', () {
          expect(
            [for (final each in ran.runs) each.end?.how],
            [RunEnding.done, RunEnding.done, RunEnding.stopped],
          );
        });

        test(
          'then the call that sent it a message opens it too, and says no end of its.',
          () {
            // The probe's `send_message`, at its line 59.
            final sent = RegExp(
              r'"id":"(call_[a-z0-9]+)"',
            ).firstMatch(fixtureLines('codex/subagent_again.jsonl')[58])![1]!;
            final run = ran.runOf(sent);
            expect((run?.id, run?.end), (codexCountsAgain, null));
          },
        );
      });
    },
  );

  test(
    'Given Antigravity\'s session whose `dart test` it left running, task c1/task-2, exited with code 1, '
    'when what it ran is read, '
    'then that command failed, by that code, and its log\'s file is the one its result named.',
    () async {
      final at = DateTime.utc(2026, 12, 29, 9);
      final ran = await ledgerOf(AntigravityTasks.new, [
        antigravityRuns(1, 'dart test', at),
        antigravityGoesOn(2, 'dart test', at, task: 'c1/task-2'),
        swapped(
          antigravityTaskTold(
            3,
            at.add(const Duration(seconds: 25)),
            task: 'c1/task-2',
            ended: 'finished',
          ),
          {'exited with code 0': 'exited with code 1'},
        ),
      ]);

      final RanRun(:printsTo, :end) = ran.latest('c1/task-2')!;
      expect(
        (end?.how, end?.exitCode, printsTo),
        (RunEnding.failed, 1, '/home/you/.gemini/c1/task-2.log'),
      );
    },
  );

  test(
    'Given a hundred commands Claude left running that ended, and a subagent that ended before them, '
    'when what it ran is read, '
    'then it holds the subagent and the newest 64 of them.',
    () {
      final ran = RunLedger();
      final at = DateTime.utc(2026, 12, 29, 9);
      void ranOne(String id, BackgroundRunKind kind) {
        ran
          ..started(LeftRun(id: id, kind: kind, since: at))
          ..ended(id, RunEnd(how: RunEnding.done));
      }

      ranOne('subagent', BackgroundRunKind.subagent);
      for (var each = 1; each <= 100; each++) {
        ranOne('b$each', BackgroundRunKind.command);
      }

      expect(
        (
          ran.runs.length,
          ran.latest('subagent') != null,
          ran.latest('b36') != null,
          ran.latest('b37') != null,
        ),
        (65, true, false, true),
      );
    },
  );
}
