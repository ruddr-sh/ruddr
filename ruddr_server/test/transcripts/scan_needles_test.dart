import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ruddr_server/src/generated/protocol.dart' show KeptScan;
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart' show scratchFolder;

/// A transcript's scan finds the lines that hold what it looks for over the whole
/// stretch it read, skipping most of its bytes (S1050): the very lines that a look
/// at each line by itself finds, in their order. Made-up stretches.
void main() {
  /// The lines of [stretch] that a scan which looks for [needles] reads.
  List<String> scanned(String stretch, List<String> needles) =>
      (_Scan(needles)..take(utf8.encode(stretch))).lines;

  /// The whole lines of [stretch] that hold one of [needles], each line looked at
  /// by itself.
  List<String> oneByOne(String stretch, List<String> needles) => [
    for (final line in stretch.split('\n')..removeLast())
      if (needles.any(line.contains)) line,
  ];

  test(
    'Given a stretch in which "create" starts one line and "github.com/" ends another, '
    'when it is scanned for both, '
    'then those two lines are read, as one by one.',
    () {
      const stretch =
          'create a buoy\nnothing here\nsee github.com/\nnor here\n';
      const needles = ['github.com/', 'create'];

      final read = scanned(stretch, needles);

      expect(
        [read, oneByOne(stretch, needles)],
        [
          ['create a buoy', 'see github.com/'],
          ['create a buoy', 'see github.com/'],
        ],
      );
    },
  );

  test(
    'Given a stretch whose one line is "create" alone, '
    'when it is scanned for "create", '
    'then that line is read, as one by one.',
    () {
      const stretch = 'create\n';
      const needles = ['create'];

      final read = scanned(stretch, needles);

      expect(
        [read, oneByOne(stretch, needles)],
        [
          ['create'],
          ['create'],
        ],
      );
    },
  );

  test(
    'Given a stretch in which a line\'s end cuts "create" in two, and a later line holds it whole, '
    'when it is scanned for "create", '
    'then the later line alone is read, as one by one.',
    () {
      const stretch = 'we cre\nate it\nwe create it\n';
      const needles = ['create'];

      final read = scanned(stretch, needles);

      expect(
        [read, oneByOne(stretch, needles)],
        [
          ['we create it'],
          ['we create it'],
        ],
      );
    },
  );

  test(
    'Given a stretch in which "create" follows a carriage return, in one line amid it and in one that ends with another, '
    'when it is scanned for "create", '
    'then both lines are read whole, as one by one.',
    () {
      const stretch = 'one\rcreate two\nthree\r\n\rcreate\r\n';
      const needles = ['create'];

      final read = scanned(stretch, needles);

      expect(
        [read, oneByOne(stretch, needles)],
        [
          ['one\rcreate two', '\rcreate\r'],
          ['one\rcreate two', '\rcreate\r'],
        ],
      );
    },
  );

  test(
    'Given a stretch with a line that holds "create" twice and "github.com/" once, '
    'when it is scanned for both, '
    'then that line is read once, as one by one.',
    () {
      const stretch = 'nothing\ncreate, create github.com/\nnothing\n';
      const needles = ['github.com/', 'create'];

      final read = scanned(stretch, needles);

      expect(
        [read, oneByOne(stretch, needles)],
        [
          ['create, create github.com/'],
          ['create, create github.com/'],
        ],
      );
    },
  );

  test(
    'Given a stretch whose last line holds "create" and has no end yet, '
    'when it is scanned for "create", '
    'then the line before it alone is read, as one by one.',
    () {
      const stretch = 'create one\ncreate two';
      const needles = ['create'];

      final read = scanned(stretch, needles);

      expect(
        [read, oneByOne(stretch, needles)],
        [
          ['create one'],
          ['create one'],
        ],
      );
    },
  );

  test(
    'Given a stretch with empty lines around one that holds "create", '
    'when it is scanned for "create", '
    'then that line alone is read, as one by one.',
    () {
      const stretch = '\n\ncreate\n\n';
      const needles = ['create'];

      final read = scanned(stretch, needles);

      expect(
        [read, oneByOne(stretch, needles)],
        [
          ['create'],
          ['create'],
        ],
      );
    },
  );

  test(
    'Given a stretch in which "tide" stands inside what else is looked for, "tides out", cut short in one line and whole in the next, '
    'when it is scanned for "tides out" and "tide", '
    'then both lines are read, as one by one.',
    () {
      const stretch = 'tides ou\nthe tides out\ntid\n';
      const needles = ['tides out', 'tide'];

      final read = scanned(stretch, needles);

      expect(
        [read, oneByOne(stretch, needles)],
        [
          ['tides ou', 'the tides out'],
          ['tides ou', 'the tides out'],
        ],
      );
    },
  );

  test(
    'Given a scan that looks for "ebb" too once it read a line with "flood", and a stretch with "ebb" on both sides of one, '
    'when it scans that, '
    'then of the two it reads the later alone.',
    () {
      final scan = _Scan(['flood'], after: ['flood', 'ebb']);

      scan.take(utf8.encode('ebb one\nflood\nebb two\n'));

      expect(scan.lines, ['flood', 'ebb two']);
    },
  );

  test(
    'Given a transcript of three lines in which the end of its first megabyte cuts a "create" in two, '
    'when it is scanned for "create", '
    'then that line is read whole, between the two around it, as one by one.',
    () async {
      const needles = ['create'];
      const megabyte = 1024 * 1024;
      const first = 'create one';
      final cut = '${'.' * (megabyte - first.length - 1 - 3)}create two';
      final path = '${(await scratchFolder()).path}/claude.jsonl';
      final stretch = '$first\n$cut\ncreate three\n';
      await File(path).writeAsString(stretch);
      if (stretch.substring(megabyte - 3, megabyte + 3) != 'create') {
        throw StateError('the megabyte ends elsewhere');
      }

      final read = _Scan(needles)..readTo(path, stretch.length);

      expect(
        [read.lines, oneByOne(stretch, needles)],
        [
          [first, cut, 'create three'],
          [first, cut, 'create three'],
        ],
      );
    },
  );

  test(
    'Given a transcript of a short line, one of 3 MB with "create" at its end, one of 1.5 MB without, and a short one, '
    'when it is scanned for "create", '
    'then the short ones and the longest are read whole, as one by one.',
    () async {
      const needles = ['create'];
      final longest = '${'tide ' * 600000}create';
      final path = '${(await scratchFolder()).path}/claude.jsonl';
      final stretch = 'create one\n$longest\n${'ebb ' * 375000}\ncreate two\n';
      await File(path).writeAsString(stretch);

      final read = _Scan(needles)..readTo(path, stretch.length);

      // Told by their lengths, as a failure would print them whole.
      expect(
        [
          [for (final line in read.lines) line.length],
          read.lines.join('\n') == oneByOne(stretch, needles).join('\n'),
        ],
        [
          [10, longest.length, 10],
          true,
        ],
      );
    },
  );

  test(
    'Given 20,000 made-up stretches of the letters and the ends of what the agents\' scans look for, '
    'when each is scanned, '
    'then the lines read are those of a look at each by itself, in their order.',
    () {
      // Made again as they were by the same seed.
      final random = Random(1050);
      const looksFor = [
        ['github.com/', 'create'],
        ['github.com/', 'create', '"task_started"', 'call_output'],
        ['"background"', '"ended"', '"ends"'],
        ['_tool_call', 'function_call', '"task_complete"'],
        ['ab', 'aab', 'b'],
      ];
      final wrong = <String>[];
      var held = 0;
      for (var n = 0; n < 20000; n++) {
        final needles = looksFor[n % looksFor.length];
        final stretch = StringBuffer();
        for (var piece = random.nextInt(24); piece > 0; piece--) {
          final needle = needles[random.nextInt(needles.length)];
          final from = random.nextInt(needle.length);
          stretch.write(
            switch (random.nextInt(6)) {
              0 => '\n',
              1 => '\r',
              2 => 'é',
              3 => needle,
              4 => needle.substring(from),
              _ => needle.substring(0, from),
            },
          );
        }
        final plain = oneByOne('$stretch', needles);
        if (plain.isNotEmpty) held++;
        if (jsonEncode(scanned('$stretch', needles)) != jsonEncode(plain)) {
          wrong.add('$needles in ${jsonEncode('$stretch')}');
        }
      }

      expect((wrong.join('\n'), held > 5000), ('', true));
    },
  );
}

/// A scan that keeps each line it reads: those that hold one of [_looksFor], or,
/// once it read one, of [_after].
final class _Scan extends TranscriptScan {
  _Scan(List<String> looksFor, {List<String>? after})
    : _looksFor = ScanNeedles(looksFor),
      _after = ScanNeedles(after ?? looksFor);

  final ScanNeedles _looksFor, _after;
  final lines = <String>[];

  @override
  ScanNeedles get needles => lines.isEmpty ? _looksFor : _after;

  @override
  void read(String line) => lines.add(line);

  @override
  String get reading => 'made up';

  @override
  KeptScan kept(KeptScan row) => row;

  @override
  void restore(KeptScan row) {}

  @override
  Iterable<LeftRun> get runs => const [];
}
