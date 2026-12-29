import 'dart:io';

/// Plays the agent machine's generated runs over more seeds than a land does
/// (S751; agent_machine_generated_test), as a try, from `ruddr_server/`:
///
///     dart run test/agents/support/wide_runs.dart <first seed> <how many>
///
/// Its test files, one for each 8,000 seeds, which GitHub's machines share,
/// are written for the try alone, and gone once it's asked.
Future<void> main(List<String> args) async {
  final [first, count] = switch (args.map(int.tryParse).toList()) {
    [final first?, final count?] when first > 0 && count > 0 => [first, count],
    _ => () {
      stderr.writeln('wide_runs <first seed> <how many>');
      exit(64);
    }(),
  };
  const perTest = 4000;
  const perFile = 2 * perTest;
  final files = <String>[];
  try {
    for (var from = first; from < first + count; from += perFile) {
      final path = 'test/agents/agent_machine_wide_${from}_test.dart';
      files.add(path);
      File(path).writeAsStringSync(
        _file([
          for (
            var seed = from;
            seed < from + perFile && seed < first + count;
            seed += perTest
          )
            (seed, (first + count - seed).clamp(1, perTest)),
        ]),
      );
    }
    await _run('git', ['add', '-N', ...files]);
    await _run('ruddr', ['unit', 'try', ...files]);
  } finally {
    await _run('git', ['reset', '-q', '--', ...files]);
    for (final path in files) {
      File(path).deleteSync();
    }
  }
}

/// A test file that plays [parts], each its first seed and how many.
String _file(List<(int, int)> parts) => [
  "import 'package:test/test.dart';",
  '',
  "import 'agent_machine_generated_test.dart' show brokenRuns;",
  '',
  'void main() {',
  for (final (first, count) in parts) ...[
    '  test(',
    "    'Given the $count seeded runs from $first on, '",
    "    'when each step is asked, '",
    "    'then after every one the record keeps the model\\'s rules.',",
    '    () => expect(brokenRuns(first: $first, count: $count), isEmpty),',
    '  );',
  ],
  '}',
  '',
].join('\n');

Future<void> _run(String program, List<String> args) async {
  final run = await Process.start(
    program,
    args,
    mode: ProcessStartMode.inheritStdio,
  );
  if (await run.exitCode case final code when code != 0) exitCode = code;
}
