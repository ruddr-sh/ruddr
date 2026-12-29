import 'package:ruddr_server/src/agents/agent_program.dart';
import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/antigravity/antigravity_program.dart';
import 'package:ruddr_server/src/antigravity/antigravity_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart'
    show ChatItemKind, KeptScan;
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:test/test.dart';

import '../chats/support/relaunch_fixtures.dart' show antigravityStep;
import '../transcripts/support/fixtures.dart';
import 'support/antigravity_steps.dart';

/// What Antigravity's screen and transcript tell of the step it's on, of a
/// step cut short and of a command that outlived its call's wait (S732's
/// probe, on 1.6.4), as a pause reads them (test/chats/
/// pause_steps_agents_test.dart holds the pause itself).
void main() {
  final at = DateTime.utc(2026, 12, 26, 5, 38);

  /// The transcript [lines], in a file of its own.
  Future<String> written(List<String> lines) async {
    final path = '${(await scratchFolder()).path}/steps.jsonl';
    await writeLines(path, lines);
    return path;
  }

  Future<bool?> restOf(String path) async => (await summarize(
    [TranscriptFile(key: 's732', path: path)],
    const AntigravityAdapter(),
    session: 's732',
  )).sessionAtRest;

  Future<List<String?>> leftIn(BackgroundReader reader) async => [
    for (final command in (await reader.left()).commands) command.command,
  ];

  const program = AntigravityProgram();

  test(
    'Given Antigravity writing above "Generating...", '
    'when its terminal screen is read, '
    'then it writes a message.',
    () {
      final step = program.stepOn(
        '> Describe a small harbor.\n\n'
        '  The harbor sits inside a crescent.\n\n'
        '  A dozen boats are moored\n'
        '⣷ Generating...\n└ Tip: Use /settings.\n────\n>\n────\n',
      );

      expect(step, AgentStep.message);
    },
  );

  test(
    'Given Antigravity writing above "Running command... 8s" with its last call still shown, '
    'when its terminal screen is read, '
    'then it writes a message.',
    () {
      final step = program.stepOn(
        '● Ran (echo harbor) (ctrl+o to expand)\n\n'
        '  A harbor is a sheltered body\n'
        '⣻ Running command... 8s\n────\n>\n────\n',
      );

      expect(step, AgentStep.message);
    },
  );

  test(
    'Given a two-row user message right above "Generating...", '
    'when its terminal screen is read, '
    'then it is on no step.',
    () {
      final step = program.stepOn(
        '> Explain what a tide is, then run the\n  call.\n'
        '⣟ Generating...\n────\n>\n────\n',
      );

      expect(step, AgentStep.none);
    },
  );

  test(
    'Given Antigravity writing with what it thought of still on its working row, '
    'when its terminal screen is read, '
    'then it writes a message.',
    () {
      final step = program.stepOn(
        '> Describe a small harbor.\n\n▸ Thought for 3s\n\n'
        '  The small harbor rests in a crescent\n'
        '⣟ Target word count requires two paragraphs\n────\n>\n────\n',
        asked: 'Describe a small harbor.',
      );

      expect(step, AgentStep.message);
    },
  );

  test(
    'Given your message of three paragraphs, its last wrapped over two rows right above "Generating...", '
    'when its terminal screen is read, '
    'then it is on no step.',
    () {
      final step = program.stepOn(
        '> You will write about a small harbor.\n\n      Its tide is slow.\n\n'
        '  Without any tool, describe it in\n  two paragraphs.\n'
        '⣷ Generating...\n────\n>\n────\n',
        asked:
            'You will write about a small harbor.\n\n    Its tide is slow.\n\n'
            'Without any tool, describe it in two paragraphs.',
      );

      expect(step, AgentStep.none);
    },
  );

  test(
    'Given Antigravity writing under your message of two paragraphs, '
    'when its terminal screen is read, '
    'then it writes a message.',
    () {
      final step = program.stepOn(
        '> You will write about a small harbor.\n\n  Describe it.\n\n'
        '  The small harbor rests\n⣷ Generating...\n────\n>\n────\n',
        asked: 'You will write about a small harbor.\n\nDescribe it.',
      );

      expect(step, AgentStep.message);
    },
  );

  test(
    'Given Antigravity writing a reply that opens with the last paragraph of your message, '
    'when its terminal screen is read, '
    'then it writes a message.',
    () {
      final step = program.stepOn(
        '> Copy this line, then explain it.\n\n  The tide is coming in.\n\n'
        '▸ Thought for 3s\n\n'
        '  The tide is coming in.\n⣷ Generating...\n────\n>\n────\n',
        asked: 'Copy this line, then explain it.\n\nThe tide is coming in.',
      );

      expect(step, AgentStep.message);
    },
  );

  test(
    'Given your long message, its start scrolled off the screen, right above "Generating...", '
    'when its terminal screen is read, '
    'then it is on no step.',
    () {
      final step = program.stepOn(
        '  Its tide is slow.\n\n  Describe it.\n'
        '⣷ Generating...\n────\n>\n────\n',
        asked:
            'You will write about a small harbor.\n\nIts tide is slow.\n\n'
            'Describe it.',
      );

      expect(step, AgentStep.none);
    },
  );

  test(
    'Given Antigravity waiting for a task with its reply above its box and no working row, '
    'when its terminal screen is read, '
    'then it is on no step.',
    () {
      final step = program.stepOn(
        '  Waiting for the command to finish.\n────\n>\n────\n'
        '  ● [02:50:59] sleep 40 running\n',
      );

      expect(step, AgentStep.none);
    },
  );

  group(
    'Given an Antigravity conversation whose last step was cut half written,',
    () {
      late String path;

      setUpAll(() async {
        path = await written([
          antigravityStep(
            0,
            'USER_INPUT',
            at,
            content: 'Describe a small harbor.',
          ),
          antigravityCutStep(1, at, words: 'The harbor sits in'),
        ]);
      });

      test(
        'when it is summarized, '
        'then its turn is open still.',
        () async {
          final rests = await restOf(path);

          expect(rests, isFalse);
        },
      );

      test(
        'when its chat history is read, '
        'then the partial reply is still there.',
        () async {
          final page = await const TranscriptPager(
            adapter: AntigravityAdapter(),
          ).page([TranscriptFile(key: 's732', path: path)]);

          expect(
            [
              for (final item in page.items)
                if (item.kind == ChatItemKind.assistantText) item.text,
            ],
            ['The harbor sits in'],
          );
        },
      );
    },
  );

  test(
    'Given an Antigravity conversation whose last step was cut as it thought, '
    'when it is summarized, '
    'then its turn is open still.',
    () async {
      final path = await written([
        antigravityStep(0, 'USER_INPUT', at, content: 'Check it.'),
        antigravityCutStep(1, at, words: null),
      ]);

      final rests = await restOf(path);

      expect(rests, isFalse);
    },
  );

  group(
    'Given an Antigravity conversation that ended its turn waiting for `sleep 25; echo tide`, its task,',
    () {
      late String path;

      setUp(() async {
        path = await written([
          antigravityStep(0, 'USER_INPUT', at, content: 'Check it.'),
          antigravityRuns(1, 'sleep 25; echo tide', at),
          antigravityGoesOn(2, 'sleep 25; echo tide', at, task: 'c1/task-2'),
          antigravityStep(
            3,
            'PLANNER_RESPONSE',
            at,
            content: 'Waiting for the command to finish.',
            model: 'gemini-4-hydrogen-low',
          ),
        ]);
      });

      test(
        'when what it left running is read, '
        'then it is that command.',
        () async {
          final left = await leftIn(AntigravityTasks(path));

          expect(left, ['sleep 25; echo tide']);
        },
      );

      group('when agy tells its model that the task finished,', () {
        late List<String?> left;
        late bool? rests;

        setUp(() async {
          final reader = AntigravityTasks(path);
          await reader.left();
          await appendLines(path, [
            antigravityTaskTold(4, at, task: 'c1/task-2', ended: 'finished'),
          ]);
          left = await leftIn(reader);
          rests = await restOf(path);
        });

        test('then nothing it left runs.', () {
          expect(left, isEmpty);
        });

        test('then a turn is open again.', () {
          expect(rests, isFalse);
        });
      });

      test(
        'when another task\'s end is told, '
        'then that command runs still.',
        () async {
          await appendLines(path, [
            antigravityTaskTold(4, at, task: 'c1/task-9', ended: 'finished'),
          ]);

          final left = await leftIn(AntigravityTasks(path));

          expect(left, ['sleep 25; echo tide']);
        },
      );

      test(
        'when its session is back and agy tells its model that the task was canceled, '
        'then nothing it left runs.',
        () async {
          await appendLines(path, [
            antigravityTaskTold(
              4,
              at,
              task: 'c1/task-2',
              ended: 'was canceled',
            ),
          ]);

          final left = await leftIn(AntigravityTasks(path));

          expect(left, isEmpty);
        },
      );

      test(
        'when its session is back and agy tells its model that every task was stopped, '
        'then nothing it left runs.',
        () async {
          await appendLines(path, [antigravityAllStopped(4, at)]);

          final left = await leftIn(AntigravityTasks(path));

          expect(left, isEmpty);
        },
      );

      test(
        'when a scan kept of it is taken by a reader that starts there, '
        'then that command runs still.',
        () async {
          final reader = AntigravityTasks(path)..keepIn(_Keeper(null), 1);
          await reader.left();
          final next = AntigravityTasks(path)
            ..keepIn(_Keeper(reader.kept()), 1);

          final left = await leftIn(next);

          expect(left, ['sleep 25; echo tide']);
        },
      );
    },
  );
}

/// Keeps [row] alone, as a server that starts finds it.
final class _Keeper implements ScanKeeper {
  _Keeper(this.row);

  final KeptScan? row;

  @override
  Future<KeptScan?> keptAt(String path) async => row;

  @override
  void moved(BackgroundReader reader) {}

  @override
  void log(String message) {}
}
