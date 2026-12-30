import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/model/log_text.dart';

// A line of a check's log as it's drawn (A750; design page 149): a terminal's
// colours as the code's, what else it reads left out, and the files it names.

/// The words of [line] that have a colour, each with its kind.
List<(String, CodeKind)> _coloured(LogText line) => [
  for (final token in line.tokens)
    (line.text.substring(token.start, token.end), token.kind),
];

/// The files [text] names, each with its line.
List<(String, int?)> _named(String text) => [
  for (final place in logPlacesIn(text)) (place.path, place.line),
];

void main() {
  test('Given a line written red, then in no colour, '
      "when it's read, "
      'then its words stand alone, those in red as what failed.', () {
    final line = logTextOf('\x1b[31mfailed\x1b[0m after 3 s');

    expect(
      {'text': line.text, 'coloured': _coloured(line)},
      {
        'text': 'failed after 3 s',
        'coloured': [('failed', CodeKind.failed)],
      },
    );
  });

  test('Given a line written in yellow, '
      "when it's read, "
      "then it's in the code's own ink, as Ruddr's gold is yours.", () {
    final line = logTextOf('\x1b[33ma warning\x1b[0m');

    expect(
      {'text': line.text, 'coloured': _coloured(line)},
      {'text': 'a warning', 'coloured': isEmpty},
    );
  });

  test('Given a line written red, the cursor hidden before its first word, '
      "when it's read, "
      'then its words stand alone, those in red as what failed.', () {
    final line = logTextOf('\x1b[31m\x1b[?25lfailed\x1b[0m after 3 s');

    expect(
      {'text': line.text, 'coloured': _coloured(line)},
      {
        'text': 'failed after 3 s',
        'coloured': [('failed', CodeKind.failed)],
      },
    );
  });

  test('Given a line written red, its colour ended as tput ends one, '
      "when it's read, "
      'then its words stand alone, those in red as what failed.', () {
    final line = logTextOf('\x1b[31mfailed\x1b(B\x1b[m after 3 s');

    expect(
      {'text': line.text, 'coloured': _coloured(line)},
      {
        'text': 'failed after 3 s',
        'coloured': [('failed', CodeKind.failed)],
      },
    );
  });

  test('Given a line written over itself, as a download is, '
      "when it's read, "
      'then what it said last stands.', () {
    final line = logTextOf('10 %\r60 %\r100 %');

    expect(line.text, '100 %');
  });

  test('Given a line that names a file and its line with a colon, '
      'when its files are read, '
      'then the file comes with that line.', () {
    expect(_named('  test/tides_test.dart:41:7  tideAt'), [
      ('test/tides_test.dart', 41),
    ]);
  });

  test('Given a line that names a file and its line after a space, '
      'when its files are read, '
      'then the file comes with that line.', () {
    expect(_named('  test/tides_test.dart 41:7  tideAt'), [
      ('test/tides_test.dart', 41),
    ]);
  });

  test('Given a line with an address on the web, '
      'when its files are read, '
      'then none come.', () {
    expect(_named('see https://example.com/docs/tides.html'), isEmpty);
  });

  test('Given a line that says a time and a version, '
      'when its files are read, '
      'then none come.', () {
    expect(_named('09:06:30 resolved station 1.2.3 in 4.5 s'), isEmpty);
  });

  test('Given lines that name files of no extension with their lines, '
      'when their files are read, '
      'then each comes with its line.', () {
    expect(
      [
        _named('Makefile:12: recipe for target tides failed'),
        _named('failed at docker/Dockerfile:17:3'),
      ],
      [
        [('Makefile', 12)],
        [('docker/Dockerfile', 17)],
      ],
    );
  });

  test('Given a line that begins with its time, '
      "when it's read, "
      'then that time stands back.', () {
    final line = logTextOf('09:06:17 station tide: the lock is free');

    expect(
      {'text': line.text, 'coloured': _coloured(line)},
      {
        'text': '09:06:17 station tide: the lock is free',
        'coloured': [('09:06:17', CodeKind.faint)],
      },
    );
  });
}
