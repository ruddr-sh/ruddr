import 'dart:io';

import 'package:ruddr_server/src/units/tests_report.dart';
import 'package:test/test.dart';

import '../projects/support/folders.dart' show scratchFolder;
import 'support/flutter_reports.dart';

/// The shell functions that read dart test's json reports (S487), called
/// as any script calls them, with nothing of a land around them.
void main() {
  test(
    'Given two reports of tests run from the folder app, one naming its files by their absolute paths, as flutter test\'s does, test/a_test.dart passing whole and test/b_test.dart\'s test passing with its tearDownAll started but not ended, the other naming test/c_test.dart by its relative path, passing whole, '
    'when _reportPassedWhole reads them, '
    'then it prints test/a_test.dart and test/c_test.dart, as from app.',
    () async {
      final folder = await scratchFolder('reports');
      final app = '$folder/app';
      await File('$folder/first.json').writeAsString('''
{"type":"start"}
{"count":2,"type":"allSuites"}
{"suite":{"id":0,"path":"$app/test/a_test.dart"},"type":"suite"}
{"group":{"id":1,"suiteID":0,"parentID":null,"name":"","testCount":1},"type":"group"}
{"test":{"id":2,"name":"a test","suiteID":0,"groupIDs":[1]},"type":"testStart"}
{"testID":2,"result":"success","hidden":false,"type":"testDone"}
{"suite":{"id":3,"path":"$app/test/b_test.dart"},"type":"suite"}
{"group":{"id":4,"suiteID":3,"parentID":null,"name":"","testCount":1},"type":"group"}
{"test":{"id":5,"name":"b test","suiteID":3,"groupIDs":[4]},"type":"testStart"}
{"testID":5,"result":"success","hidden":false,"type":"testDone"}
{"test":{"id":6,"name":"(tearDownAll)","suiteID":3,"groupIDs":[4]},"type":"testStart"}
''');
      await File('$folder/second.json').writeAsString('''
{"type":"start"}
{"count":1,"type":"allSuites"}
{"suite":{"id":0,"path":"test/c_test.dart"},"type":"suite"}
{"group":{"id":1,"suiteID":0,"parentID":null,"name":"","testCount":1},"type":"group"}
{"test":{"id":2,"name":"c test","suiteID":0,"groupIDs":[1]},"type":"testStart"}
{"testID":2,"result":"success","hidden":false,"type":"testDone"}
''');

      final printed = await _shell(
        '_reportPassedWhole "$app" "$folder/first.json" "$folder/second.json"',
      );

      expect(printed.split('\n')..sort(), [
        '',
        'test/a_test.dart',
        'test/c_test.dart',
      ]);
    },
  );

  test(
    'Given a list of test/a_test.dart alone and a report of a run that counts two files and names test/a_test.dart, ended before it named the other, '
    'when _reportListWhole reads them, '
    'then it says the run counts two files where the list holds one.',
    () async {
      final folder = await scratchFolder('reports');
      await File('$folder/list').writeAsString('test/a_test.dart\n');
      await File('$folder/report.json').writeAsString('''
{"type":"start"}
{"count":2,"type":"allSuites"}
{"suite":{"id":0,"path":"test/a_test.dart"},"type":"suite"}
''');

      final printed = await _shell(
        '_reportListWhole "$folder" "$folder/list" "$folder/report.json"',
      );

      expect(printed, 'a run counts 2 files, the list holds 1\n');
    },
  );

  test(
    'Given a list of test/a_test.dart alone and a report of a run that counts two files and names both, test/b_test.dart too, '
    'when _reportListWhole reads them, '
    'then it says the list misses test/b_test.dart.',
    () async {
      final folder = await scratchFolder('reports');
      await File('$folder/list').writeAsString('test/a_test.dart\n');
      await File('$folder/report.json').writeAsString('''
{"type":"start"}
{"count":2,"type":"allSuites"}
{"suite":{"id":0,"path":"test/a_test.dart"},"type":"suite"}
{"suite":{"id":1,"path":"test/b_test.dart"},"type":"suite"}
''');

      final printed = await _shell(
        '_reportListWhole "$folder" "$folder/list" "$folder/report.json"',
      );

      expect(printed, 'the list misses test/b_test.dart\n');
    },
  );

  test(
    'Given a list of test/a_test.dart and test/b_test.dart and a report of a run that counts two files and names both, '
    'when _reportListWhole reads them, '
    'then it prints nothing, the list whole.',
    () async {
      final folder = await scratchFolder('reports');
      await File(
        '$folder/list',
      ).writeAsString('test/a_test.dart\ntest/b_test.dart\n');
      await File('$folder/report.json').writeAsString('''
{"type":"start"}
{"count":2,"type":"allSuites"}
{"suite":{"id":0,"path":"test/a_test.dart"},"type":"suite"}
{"suite":{"id":1,"path":"test/b_test.dart"},"type":"suite"}
''');

      final printed = await _shell(
        '_reportListWhole "$folder" "$folder/list" "$folder/report.json"',
      );

      expect(printed, '');
    },
  );

  test(
    'Given a plan of two batches, the first holding test/a_test.dart and test/c_test.dart, the second test/b_test.dart, a list of test/a_test.dart and test/c_test.dart, and a report of a run that counts the two batches and names the first, ended before it named the second, '
    'when _reportListWhole reads them, '
    'then it says the list misses test/b_test.dart.',
    () async {
      final folder = await scratchFolder('reports');
      await _batch(folder, 'batch_000_test.dart', [
        'test/a_test.dart',
        'test/c_test.dart',
      ]);
      await _batch(folder, 'batch_001_test.dart', ['test/b_test.dart']);
      await File(
        '$folder/list',
      ).writeAsString('test/a_test.dart\ntest/c_test.dart\n');
      await File('$folder/report.json').writeAsString('''
{"type":"start"}
{"count":2,"type":"allSuites"}
{"suite":{"id":0,"path":".dart_tool/test_batches/batch_000_test.dart"},"type":"suite"}
''');

      final printed = await _shell(
        '_reportListWhole "$folder" "$folder/list" "$folder/report.json"',
      );

      expect(printed, 'the list misses test/b_test.dart\n');
    },
  );

  test(
    'Given a plan of one batch holding test/a_test.dart and test/c_test.dart, a list of the two, and a report of a run that counts the batch and a file run beside it, and names the batch, ended before it named the file, '
    'when _reportListWhole reads them, '
    'then it says the run plans three files where the list holds two.',
    () async {
      final folder = await scratchFolder('reports');
      await _batch(folder, 'batch_000_test.dart', [
        'test/a_test.dart',
        'test/c_test.dart',
      ]);
      await File(
        '$folder/list',
      ).writeAsString('test/a_test.dart\ntest/c_test.dart\n');
      await File('$folder/report.json').writeAsString('''
{"type":"start"}
{"count":2,"type":"allSuites"}
{"suite":{"id":0,"path":".dart_tool/test_batches/batch_000_test.dart"},"type":"suite"}
''');

      final printed = await _shell(
        '_reportListWhole "$folder" "$folder/list" "$folder/report.json"',
      );

      expect(printed, 'a run plans 3 files, the list holds 2\n');
    },
  );

  test(
    'Given a plan of two batches, the first holding test/a_test.dart and test/c_test.dart, the second test/b_test.dart, a list of the three, and a report of a run that counts the two batches and names the first, ended before it named the second, '
    'when _reportListWhole reads them, '
    'then it prints nothing, the list whole.',
    () async {
      final folder = await scratchFolder('reports');
      await _batch(folder, 'batch_000_test.dart', [
        'test/a_test.dart',
        'test/c_test.dart',
      ]);
      await _batch(folder, 'batch_001_test.dart', ['test/b_test.dart']);
      await File(
        '$folder/list',
      ).writeAsString('test/a_test.dart\ntest/b_test.dart\ntest/c_test.dart\n');
      await File('$folder/report.json').writeAsString('''
{"type":"start"}
{"count":2,"type":"allSuites"}
{"suite":{"id":0,"path":".dart_tool/test_batches/batch_000_test.dart"},"type":"suite"}
''');

      final printed = await _shell(
        '_reportListWhole "$folder" "$folder/list" "$folder/report.json"',
      );

      expect(printed, '');
    },
  );

  test(
    'Given a list from the folder app of test/a_test.dart, test/b_test.dart and test/windows_test.dart, whose library runs on Windows alone (@TestOn), '
    'and flutter test\'s report of its run of the three on Linux, ended at test/a_test.dart\'s failure, which counts the two files it loads, '
    'when _reportListWhole reads them, '
    'then it prints nothing, the list whole (L439).',
    () async {
      final folder = await scratchFolder('reports');
      final app = '$folder/app';
      await _file('$app/test/windows_test.dart', windowsOnly);
      await _file('$folder/list', _abWindows);
      await _file('$folder/report.json', flutterReportStopped(app));

      final printed = await _shell(
        '_reportListWhole "$app" "$folder/list" "$folder/report.json"',
      );

      expect(printed, '');
    },
  );

  test(
    'Given a list from the folder app of test/a_test.dart, test/b_test.dart and test/windows_test.dart, none of whose libraries names its platforms, '
    'and flutter test\'s report of a run ended at test/a_test.dart\'s failure, which counts two files, '
    'when _reportListWhole reads them, '
    'then it says the run counts two files where the list holds three (L439).',
    () async {
      final folder = await scratchFolder('reports');
      final app = '$folder/app';
      await _file('$app/test/windows_test.dart', _passing);
      await _file('$folder/list', _abWindows);
      await _file('$folder/report.json', flutterReportStopped(app));

      final printed = await _shell(
        '_reportListWhole "$app" "$folder/list" "$folder/report.json"',
      );

      expect(printed, 'a run counts 2 files, the list holds 3\n');
    },
  );

  test(
    'Given a list of test/a_test.dart, test/b_test.dart and test/windows_test.dart, whose library runs on Windows alone (@TestOn), '
    'and a report of a run that counts one file and names none, '
    'when _reportListWhole reads them, '
    'then it says the run counts one file where the list holds two to three (L439).',
    () async {
      final folder = await scratchFolder('reports');
      await _file('$folder/test/windows_test.dart', windowsOnly);
      await _file('$folder/list', _abWindows);
      await _file('$folder/report.json', '''
{"type":"start"}
{"count":1,"type":"allSuites"}
''');

      final printed = await _shell(
        '_reportListWhole "$folder" "$folder/list" "$folder/report.json"',
      );

      expect(
        printed,
        'a run counts 1 files, the list holds 3, '
        '1 of them naming their platforms, so 2 to 3\n',
      );
    },
  );

  test(
    'Given a plan of two batches, the first holding test/a_test.dart and test/c_test.dart, the second test/b_test.dart, a list of the three and test/windows_test.dart, whose library runs on Windows alone (@TestOn), '
    'and a report of a run that counts the two batches and names the first, ended before it named the second, '
    'when _reportListWhole reads them, '
    'then it prints nothing, the list whole (L439).',
    () async {
      final folder = await scratchFolder('reports');
      await _batch(folder, 'batch_000_test.dart', [
        'test/a_test.dart',
        'test/c_test.dart',
      ]);
      await _batch(folder, 'batch_001_test.dart', ['test/b_test.dart']);
      await _file('$folder/test/windows_test.dart', windowsOnly);
      await _file(
        '$folder/list',
        'test/a_test.dart\ntest/b_test.dart\ntest/c_test.dart\n'
            'test/windows_test.dart\n',
      );
      await _file('$folder/report.json', '''
{"type":"start"}
{"count":2,"type":"allSuites"}
{"suite":{"id":0,"path":".dart_tool/test_batches/batch_000_test.dart"},"type":"suite"}
''');

      final printed = await _shell(
        '_reportListWhole "$folder" "$folder/list" "$folder/report.json"',
      );

      expect(printed, '');
    },
  );

  group(
    'Given test/windows_test.dart, whose library runs on Windows alone (@TestOn), and test/b_test.dart, which names no platform,',
    () {
      late String folder;

      setUpAll(() async {
        folder = await scratchFolder('reports');
        await _file('$folder/test/windows_test.dart', windowsOnly);
        await _file('$folder/test/b_test.dart', _passing);
      });

      test(
        'when _reportPlatformed is asked of test/windows_test.dart alone, '
        'then it succeeds (L439).',
        () async {
          final printed = await _shell(
            '_reportPlatformed "$folder" test/windows_test.dart && echo yes',
          );

          expect(printed, 'yes\n');
        },
      );

      test(
        'when _reportPlatformed is asked of test/windows_test.dart and test/b_test.dart, '
        'then it fails (L439).',
        () async {
          final printed = await _shell(
            '_reportPlatformed "$folder" test/windows_test.dart '
            'test/b_test.dart || echo no',
          );

          expect(printed, 'no\n');
        },
      );
    },
  );

  test(
    'Given a report of a run of test/b_test.dart alone, '
    'when _reportNamed reads its failing test "b test", whose file is ?, as dart test\'s run of one file names none, '
    'then it prints it as test/b_test.dart\'s.',
    () async {
      final folder = await scratchFolder('reports');
      await File('$folder/report.json').writeAsString('''
{"type":"start"}
{"count":1,"type":"allSuites"}
{"suite":{"id":0,"path":"test/b_test.dart"},"type":"suite"}
''');

      final printed = await _shell(
        'printf "?\\tb test\\n" | '
        '_reportNamed "$folder" "$folder/report.json"',
      );

      expect(printed, 'test/b_test.dart\tb test\n');
    },
  );
}

/// test/a_test.dart, test/b_test.dart and test/windows_test.dart, a line
/// each, as a files line prints them.
const _abWindows =
    'test/a_test.dart\ntest/b_test.dart\ntest/windows_test.dart\n';

/// A test file's text that names no platform.
const _passing = '''
import 'package:test/test.dart';

void main() {
  test('b test', () => expect(1, 1));
}
''';

/// Writes [text] at [path], its folders made (mechanics only).
Future<void> _file(String path, String text) async {
  final file = File(path);
  await file.create(recursive: true);
  await file.writeAsString(text);
}

/// Writes batch [name] of the plan in [folder], as tool/test_batches.dart
/// writes one, holding [files], a group each (mechanics only).
Future<void> _batch(String folder, String name, List<String> files) async {
  final batch = File('$folder/.dart_tool/test_batches/$name');
  await batch.create(recursive: true);
  await batch.writeAsString(
    [
      'void main() {',
      for (final (at, file) in files.indexed) "  group('$file', t$at.main);",
      '}',
      '',
    ].join('\n'),
  );
}

/// What bash prints running [call] after the report functions (mechanics
/// only).
Future<String> _shell(String call) async {
  final ran = await Process.run('/bin/bash', [
    '-c',
    '$testsReportShell\n$call',
  ]);
  if (ran.exitCode != 0) throw StateError('$call: ${ran.stderr}');
  return ran.stdout as String;
}
