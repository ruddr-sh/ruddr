import 'dart:io';

import 'package:ruddr_server/src/units/test_file_tags.dart';
import 'package:test/test.dart';

import '../projects/support/folders.dart';

/// Which files a check here may leave out (S885): those whose `@TestOn`, as
/// dart test reads it, leaves out this machine, a Linux one or a Mac.
void main() {
  /// Writes a test file whose library annotations are [annotations]; returns
  /// its path (mechanics only).
  Future<String> fileWith(String annotations) async {
    final path = '${await scratchFolder('runs-here')}/a_test.dart';
    await File(
      path,
    ).writeAsString('${annotations}library;\n\nvoid main() {}\n');
    return path;
  }

  test(
    'Given a test file that names no platform, '
    'when a check here leaves it out, then it was to run here.',
    () async {
      expect(runsHere(await fileWith('')), isTrue);
    },
  );

  test(
    'Given a test file for Windows alone, '
    'when a check here leaves it out, then it was left out rightly.',
    () async {
      expect(runsHere(await fileWith("@TestOn('windows')\n")), isFalse);
    },
  );

  test(
    'Given a test file for the Dart VM, by its name dart-vm, '
    'when a check here leaves it out, then it was to run here.',
    () async {
      expect(runsHere(await fileWith("@TestOn('dart-vm')\n")), isTrue);
    },
  );

  test(
    'Given a test file whose platforms are written as two strings, Windows, then Linux or macOS, '
    'when a check here leaves it out, then it was to run here.',
    () async {
      final file = await fileWith("@TestOn('windows' ' || linux || mac-os')\n");

      expect(runsHere(file), isTrue);
    },
  );

  test(
    'Given a test file for browsers alone, '
    'when a check here leaves it out, then it was left out rightly.',
    () async {
      expect(runsHere(await fileWith("@TestOn('browser')\n")), isFalse);
    },
  );

  test(
    'Given a test file whose platforms dart test can\'t read, '
    'when a check here leaves it out, then it was to run here.',
    () async {
      expect(runsHere(await fileWith("@TestOn('windows ||')\n")), isTrue);
    },
  );

  test(
    'Given a list that names a file that isn\'t there, '
    'when a check here leaves it out, then it was to run here.',
    () async {
      final folder = await scratchFolder('runs-here');

      expect(runsHere('$folder/gone_test.dart'), isTrue);
    },
  );
}
