import 'package:ruddr_client/cli_answer.dart';
import 'package:test/test.dart';

/// What the app reads of a tool's output (S615): a refusal of the agents'
/// CLI and a last line that is a path, the same from the lines a device is
/// sent as from the whole output.
void main() {
  /// [count] lines of a test run's output, which neither reader reads.
  String testRun(int count) => [
    for (var line = 1; line <= count; line++)
      'ok $line · test/parser_test.dart',
  ].join('\n');

  /// What the app reads of [output]: its refusal, and its path.
  List<String?> readOf(String? output) => [
    cliRefusalOf(output ?? ''),
    worktreePathOf(output ?? ''),
  ];

  test("Given an output of 200 lines under the CLI's refusal, "
      'when its lines the app reads are taken, '
      'then they are the refusal alone, read as from the whole.', () {
    final output =
        'refused: no member implementer in this team\n${testRun(200)}\n';

    final lines = cliAnswerOf(output);

    expect(
      [lines, readOf(lines)],
      ['refused: no member implementer in this team', readOf(output)],
    );
  });

  test("Given an output of 200 lines with the CLI's failure last, "
      'when its lines the app reads are taken, '
      'then they are the failure alone, read as from the whole.', () {
    final output = '${testRun(200)}\n  failed: the branch exists\n\n';

    final lines = cliAnswerOf(output);

    expect(
      [lines, readOf(lines)],
      ['failed: the branch exists', readOf(output)],
    );
  });

  test("Given an output of 200 lines with the worktree's path last, "
      'when its lines the app reads are taken, '
      'then they are the path alone, read as from the whole.', () {
    final output = '${testRun(200)}\n/srv/atlas/.worktrees/parser\n';

    final lines = cliAnswerOf(output);

    expect(
      [lines, readOf(lines)],
      ['/srv/atlas/.worktrees/parser', readOf(output)],
    );
  });

  test('Given an output with a message not sent among 200 lines, '
      'and a path last, '
      'when its lines the app reads are taken, '
      'then they are both, in their order, read as from the whole.', () {
    final output =
        '${testRun(100)}\nnot sent: tester is paused\n${testRun(100)}\n'
        '/srv/atlas/.worktrees/parser';

    final lines = cliAnswerOf(output);

    expect(
      [lines, readOf(lines)],
      [
        'not sent: tester is paused\n/srv/atlas/.worktrees/parser',
        readOf(output),
      ],
    );
  });

  test(
    'Given an output of 200 lines, its first a path and its last none, with no refusal, '
    'when its lines the app reads are taken, '
    'then there are none, read as from the whole.',
    () {
      final output = '/srv/atlas\n${testRun(200)}\n';

      final lines = cliAnswerOf(output);

      expect([lines, readOf(lines)], [null, readOf(output)]);
    },
  );
}
