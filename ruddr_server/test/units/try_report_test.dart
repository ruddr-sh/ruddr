import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/units/try_report.dart';
import 'package:test/test.dart';

import '../projects/support/folders.dart' show scratchFolder;

/// What a try's member is told of its report (S679): how many of its tests
/// failed, each with its own lines, and each machine whose run says nothing
/// of a test, within what a chat takes.
void main() {
  test(
    'Given a report whose 12 tests ran with none failing, a machine whose tests didn\'t compile and one GitHub lost, '
    'when its words are read, '
    'then they name both, the first with the last lines of its output.',
    () async {
      final folder = await _report({
        'result.json': jsonEncode({
          'passed': false,
          'tests': 12,
          'failed': const <Object?>[],
          'unfinished': ['app-2'],
          'outside': [
            {'machine': 'units-1', 'why': 'it ended with exit 1'},
          ],
        }),
        'machines/units-1/output.txt':
            'Compiling\nError: no such name: harbor\n',
      });

      expect(
        await tryWords(folder, where: 'its report is there'),
        'failed · 12 tests ran, none failing · its report is there\n'
        'app-2 didn\'t end: GitHub lost it, or it ran past its time\n'
        'units-1: it ended with exit 1, no test of it failing\n'
        '  Compiling\n'
        '  Error: no such name: harbor',
      );
    },
  );

  test(
    'Given a report of 187 MB to fetch, whose two machines left 100 and 90 MB of captures, and 8 and 4 MB of output, '
    'when its size is read, '
    'then it says how large it is, and how much of it its captures are (L590).',
    () async {
      final folder = await _report({'result.json': '{}'});
      await _sized('$folder/machines/app-1/captures/rail.png', megabytes: 100);
      await _sized('$folder/machines/app-2/captures/lane.png', megabytes: 90);
      await _sized('$folder/machines/app-1/output.txt', megabytes: 8);
      await _sized('$folder/machines/app-2/output.txt', megabytes: 4);

      expect(
        await trySize(folder, 187 * 1024 * 1024),
        'it\'s 187 MB to fetch, and holds 202 MB, 190 MB of it captures',
      );
    },
  );

  test(
    'Given a report of 49 MB to fetch, '
    'when its size is read, '
    'then nothing is said of it (L590).',
    () async {
      final folder = await _report({'result.json': '{}'});

      expect(await trySize(folder, 49 * 1024 * 1024), isNull);
    },
  );

  test(
    'Given a report whose 9 tests passed, with six files left out as each is tagged here, their paths some 60 characters long, and one as it runs on a Mac alone, '
    'when its words are read, '
    'then they say it passed, and name each file left out whole, by why.',
    () async {
      final folder = await _report({
        'result.json': jsonEncode({
          'passed': true,
          'tests': 9,
          'failed': const <Object?>[],
          'unfinished': const <Object?>[],
          'outside': const <Object?>[],
          'left': {
            'ruddr_server/test/pairing/pairs_a_phone_by_its_code_test.dart':
                'is tagged here',
            'ruddr_server/test/pairing/pairs_a_phone_by_its_link_test.dart':
                'is tagged here',
            'ruddr_server/test/pairing/names_a_dock_by_its_tide_test.dart':
                'runs on mac-os alone',
            'ruddr_server/test/pairing/pairs_a_second_computer_test.dart':
                'is tagged here',
            'ruddr_server/test/pairing/forgets_a_phone_it_paired_test.dart':
                'is tagged here',
            'ruddr_server/test/pairing/pairs_again_after_a_reset_test.dart':
                'is tagged here',
            'ruddr_server/test/pairing/refuses_a_code_used_once_test.dart':
                'is tagged here',
          },
        }),
      });

      expect(
        await tryWords(folder, where: 'its report is there'),
        'passed · 9 tests · its report is there\n'
        'left out, as each is tagged here:\n'
        '  ruddr_server/test/pairing/pairs_a_phone_by_its_code_test.dart\n'
        '  ruddr_server/test/pairing/pairs_a_phone_by_its_link_test.dart\n'
        '  ruddr_server/test/pairing/pairs_a_second_computer_test.dart\n'
        '  ruddr_server/test/pairing/forgets_a_phone_it_paired_test.dart\n'
        '  ruddr_server/test/pairing/pairs_again_after_a_reset_test.dart\n'
        '  ruddr_server/test/pairing/refuses_a_code_used_once_test.dart\n'
        'left out, as it runs on mac-os alone:\n'
        '  ruddr_server/test/pairing/names_a_dock_by_its_tide_test.dart',
      );
    },
  );

  test(
    'Given a report refused for 30 paths, each a line with why, '
    'when its words are read, '
    'then they name the 30.',
    () async {
      final refused = [
        for (var at = 10; at < 40; at++) 'test/a${at}_test.dart isn\'t there',
      ].join('\n');
      final folder = await _report({'refused.txt': '$refused\n'});

      expect(
        await tryWords(folder, where: 'its report is there'),
        'ran nothing: $refused',
      );
    },
  );

  test(
    'Given a report refused for 200 paths, each a line with why, '
    'when its words are read, '
    'then they keep within a mail\'s lines, count the rest, and say where it is.',
    () async {
      final folder = await _report({
        'refused.txt': [
          for (var at = 0; at < 200; at++) 'test/a${at}_test.dart isn\'t there',
        ].join('\n'),
      });

      final words = (await tryWords(
        folder,
        where: 'its report is there',
      )).split('\n');

      expect(
        [words.length, ...words.skip(tryMailLines)],
        [
          tryMailLines + 2,
          'and ${200 - tryMailLines} more, in its report',
          'its report is there',
        ],
      );
    },
  );

  test(
    'Given a report of 200 tests that failed, each with one line, '
    'when its words are read, '
    'then they keep within a mail\'s lines, and count the rest.',
    () async {
      final folder = await _report({
        'result.json': jsonEncode({
          'passed': false,
          'tests': 200,
          'failed': [
            for (var at = 0; at < 200; at++)
              {'file': 'test/a_test.dart', 'name': 'test $at', 'words': 'no'},
          ],
          'unfinished': const <Object?>[],
          'outside': const <Object?>[],
        }),
      });

      final words = (await tryWords(folder, where: 'there')).split('\n');

      expect(
        [words.length <= tryMailLines + 2, words.last],
        [true, 'and ${200 - (words.length - 2) ~/ 2} more, in its report'],
      );
    },
  );

  test(
    'Given a report of a failed test whose matcher printed 200,000 characters on one line, and a machine whose last line has 1,000, '
    'when its words are read, '
    'then each of those lines is cut, ending in …, and the rest stand.',
    () async {
      final long = 'x' * 200000;
      final folder = await _report({
        'result.json': jsonEncode({
          'passed': false,
          'tests': 1,
          'failed': [
            {
              'file': 'test/a_test.dart',
              'name': 'the rail shows',
              'words': 'Expected: a rail\n  Actual: $long',
            },
          ],
          'unfinished': const <Object?>[],
          'outside': [
            {'machine': 'units-1', 'why': 'it ended with exit 1'},
          ],
        }),
        'machines/units-1/output.txt': 'Compiling\n${'x' * 1000}\n',
      });

      final words = await tryWords(folder, where: 'its report is there');

      String cut(String start) => '${start.padRight(tryLineChars - 1, 'x')}…';
      expect(
        words,
        'failed · 1 of 1 test · its report is there\n'
        'test/a_test.dart · the rail shows\n'
        '  Expected: a rail\n'
        '${cut('    Actual: ')}\n'
        'units-1: it ended with exit 1, no test of it failing\n'
        '  Compiling\n'
        '${cut('  ')}',
      );
    },
  );

  test(
    'Given a report whose result was cut short, '
    'when its words are read, '
    'then they say it can\'t be read, and where it is.',
    () async {
      final folder = await _report({'result.json': '{"passed": tr'});

      expect(
        await tryWords(folder, where: 'its report is there'),
        'ended with a result that can\'t be read · its report is there',
      );
    },
  );
}

/// A folder holding [files], each its path and its text.
Future<String> _report(Map<String, String> files) async {
  final folder = await scratchFolder('report');
  for (final MapEntry(key: path, value: text) in files.entries) {
    await File('$folder/$path').create(recursive: true);
    await File('$folder/$path').writeAsString(text);
  }
  return folder;
}

/// Makes the file [path], [megabytes] large.
Future<void> _sized(String path, {required int megabytes}) async {
  final file = await File(path).create(recursive: true);
  final open = await file.open(mode: FileMode.write);
  await open.truncate(megabytes * 1024 * 1024);
  await open.close();
}
