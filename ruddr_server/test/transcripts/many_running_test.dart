import 'package:ruddr_server/src/antigravity/antigravity_reads.dart'
    show AntigravityTasks;
import 'package:ruddr_server/src/claude/claude_reads.dart' show BackgroundTasks;
import 'package:ruddr_server/src/codex/codex_reads.dart' show CodexCommands;
import 'package:ruddr_server/src/grok/grok_reads.dart' show GrokCommands;
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:test/test.dart';

import '../antigravity/support/antigravity_steps.dart';
import '../chats/support/compaction_world.dart'
    show claudeBackgroundCall, claudeTaskStarted;
import 'support/fixtures.dart';

/// Eight commands an agent left running at once (S975; chat.md, *What runs
/// under its agent*): each agent's transcript tells every one, the oldest
/// first, each under an id of its own.
void main() {
  DateTime at(int minute) => DateTime.utc(2026, 12, 29, 9, minute);

  /// What the reader [readerOf] makes of a transcript of [lines] tells runs.
  Future<List<LeftRun>> runsOf(
    BackgroundReader Function(String path) readerOf,
    List<String> lines,
  ) async {
    final path = '${(await scratchFolder()).path}/session.jsonl';
    await writeLines(path, lines);
    return (await readerOf(path).left()).runs;
  }

  /// Eight, `sleep 1` to `sleep 8`, in the order they were started.
  final eight = [for (var each = 1; each <= 8; each++) 'sleep $each'];

  void expectEight(List<LeftRun> runs) => expect(
    [
      [for (final run in runs) run.words],
      {for (final run in runs) run.id}.length,
    ],
    [eight, 8],
  );

  test(
    'Given Claude\'s session that left `sleep 1` to `sleep 8` running, '
    'when what runs is read, '
    'then all eight run, the oldest first, each by an id of its own.',
    () async {
      expectEight(
        await runsOf(BackgroundTasks.new, [
          for (var each = 1; each <= 8; each++) ...[
            claudeBackgroundCall('b$each', 'sleep $each', at(each)),
            claudeTaskStarted('b$each', at(each)),
          ],
        ]),
      );
    },
  );

  test(
    'Given Codex\'s session that left `sleep 1` to `sleep 8` running, '
    'when what runs is read, '
    'then all eight run, the oldest first, each by an id of its own.',
    () async {
      // The probe's `sleep 10; echo waited`: its call, and its output, which
      // names the session it runs on in.
      final probe = fixtureLines('codex/background_commands.jsonl');
      expectEight(
        await runsOf(CodexCommands.new, [
          for (var each = 1; each <= 8; each++)
            for (final line in [probe[38], probe[40]])
              swapped(line, {
                'call_58dfd6bb0c8f4717b8687dc01676d7f8': 'call_$each',
                'sleep 10; echo waited': 'sleep $each',
                r'\"session_id\":9292': '\\"session_id\\":900$each',
                '2026-11-10T21:06': '2026-11-10T21:1$each',
              }),
        ]),
      );
    },
  );

  test(
    'Given Grok\'s session that left `sleep 1` to `sleep 8` running, '
    'when what runs is read, '
    'then all eight run, the oldest first, each by an id of its own.',
    () async {
      // The probe's `sleep 300`: its call, which names the task it left.
      final call = fixtureLines('grok/background.jsonl')[5];
      expectEight(
        await runsOf(GrokCommands.new, [
          for (var each = 1; each <= 8; each++)
            swapped(call, {
              'bac30fbc-6c7a-4740-ba61-0079945b84c2:2': 'turn:$each',
              'sleep 300': 'sleep $each',
              '"background":"448782"': '"background":"44870$each"',
              '2026-12-14T05:08': '2026-12-14T05:1$each',
            }),
        ]),
      );
    },
  );

  test(
    'Given Antigravity\'s session that left `sleep 1` to `sleep 8` running, '
    'when what runs is read, '
    'then all eight run, the oldest first, each by an id of its own.',
    () async {
      expectEight(
        await runsOf(AntigravityTasks.new, [
          for (var each = 1; each <= 8; each++) ...[
            antigravityRuns(each * 2 - 1, 'sleep $each', at(each)),
            antigravityGoesOn(
              each * 2,
              'sleep $each',
              at(each),
              task: 'c1/task-$each',
            ),
          ],
        ]),
      );
    },
  );
}
