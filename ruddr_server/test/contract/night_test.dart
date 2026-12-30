import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/live/night.dart';
import 'support/kit.dart';
import 'support/live_runs.dart';

/// The night's live run (S849; tool/live/night.dart), on copies of the kits and
/// a stand-in claude whose account answers as its kit recorded it. A run to its
/// end, with the suite it runs, is in night_suite_test.dart.
void main() {
  group(
    "Given a claude that says it's 2.1.999, newer than its kit's, signed in with room on its limits, at 02:30,",
    () {
      late Directory kits;
      late Directory kept;
      late List<String> liveRunner;

      setUp(() async {
        liveRunner = await liveRun();
        kits = await kitsWith(version: '2.1.999');
        await accountOf(kits, login: 'logged_in', usage: 'logged_in');
        kept = Directory('${kits.parent.path}/kept');
      });

      /// The night's of it, whose live run is [runner].
      NightRuns nights({
        List<String>? runner,
        List<String> arguments = const [],
        Map<String, String> environment = const {},
        List<String>? said,
      }) => NightRuns(
        folder: kept,
        kits: kits.path,
        runner: runner ?? liveRunner,
        arguments: arguments,
        environment: {
          ...Platform.environment,
          'PATH': '${kits.parent.path}/bin:${Platform.environment['PATH']}',
          ...environment,
        },
        now: () => DateTime(2026, 12, 28, 2, 30),
        say: (said ?? []).add,
      );

      test(
        "when the night meets it, and its first turn's end gives its duration as a string, "
        "then it fails, naming the recording, the line and the field, the kits as they were and no version kept as met.",
        () async {
          final run = await runOf(
            kits,
            line: (line) => {
              for (final MapEntry(:key, :value) in line.entries)
                key: key == 'durationMs' ? '$value' : value,
            },
          );
          final before = await _contentOf(kits);
          final line = turnEndIn(run, 'transcripts/turn.jsonl');

          final end = await nights(
            arguments: ['--recorded', run.path],
          ).meet('claude');

          expect((end as Differs).differs, [
            'claude: transcripts/turn.jsonl:$line: durationMs: a string, where '
                "its kit's is a number",
            'claude: transcripts/turn.jsonl: no subtype=turn_duration type=system '
                "line holds durationMs as a number, as its kit's "
                'transcripts/turn.jsonl:$line does',
          ]);
          expect(await _contentOf(kits), before);
          expect(File('${kept.path}/met.json').existsSync(), isFalse);
        },
      );

      test(
        'when the night meets it, and its live run passes, saying one thing as it was and one CHANGED, '
        'then it met it, and names what changed, by the agent and its version (S917).',
        () async {
          final live = File('${kits.parent.path}/live.dart');
          await live.writeAsString('''
void main() {
  const said = '2026-12-28T02:31:00.000 claude: a way in without typing:';
  print('\$said a message at rest: taken, as on 2.1.358');
  print('\$said a message after an Esc: taken. CHANGED: refused on 2.1.358');
  print('\$said 1 CHANGED since 2.1.358: weigh it again');
}
''');

          final end = await nights(runner: [live.path]).meet('claude');

          expect((end as Met).changed, [
            'Claude 2.1.999: a way in without typing: a message after an Esc: '
                'taken. CHANGED: refused on 2.1.358',
          ]);
        },
      );

      test(
        'when the night meets it, and its live run says one thing CHANGED and fails, '
        'then it differs, and names what changed too, no difference (S917).',
        () async {
          final live = File('${kits.parent.path}/live.dart');
          await live.writeAsString('''
import 'dart:io';

void main() {
  print('2026-12-28T02:31:00.000 claude: tide: high. CHANGED: low on 2.1.358');
  print('claude: launch.json: the run recorded none of it');
  exitCode = 1;
}
''');

          final end = await nights(runner: [live.path]).meet('claude');

          expect(
            [(end as Differs).differs, end.changed],
            [
              ['claude: launch.json: the run recorded none of it'],
              ['Claude 2.1.999: tide: high. CHANGED: low on 2.1.358'],
            ],
          );
        },
      );

      test(
        'when the night meets it from an agent\'s own session, '
        "then the live run has neither the agent's name nor its terminal's, and a copy of the kits.",
        () async {
          final noted = File('${kits.parent.path}/noted.json');
          final live = File('${kits.parent.path}/live.dart');
          await live.writeAsString('''
import 'dart:convert';
import 'dart:io';

void main(List<String> args) => File('${noted.path}').writeAsStringSync(
  jsonEncode({
    'agent': Platform.environment['RUDDR_AGENT'],
    'terminal': Platform.environment['HC_TERMINAL_ID'],
    'kits': args[args.indexOf('--kits') + 1],
  }),
);
''');

          await nights(
            runner: [live.path],
            environment: {'RUDDR_AGENT': 'mara', 'HC_TERMINAL_ID': 'w1'},
          ).meet('claude');

          final had = jsonDecode(await noted.readAsString()) as Map;
          expect(
            [had['agent'], had['terminal'], had['kits'] == kits.path],
            [null, null, false],
          );
        },
      );

      test(
        'when the night meets it with two test jobs of its own, '
        'then the live run is given them, for its suite.',
        () async {
          final noted = File('${kits.parent.path}/jobs');
          final live = File('${kits.parent.path}/live.dart');
          await live.writeAsString('''
import 'dart:io';

void main() => File('${noted.path}').writeAsStringSync(
  '\${Platform.environment['RUDDR_TEST_JOBS']}',
);
''');

          await nights(
            runner: [live.path],
            environment: {'RUDDR_TEST_JOBS': '2'},
          ).meet('claude');

          expect(await noted.readAsString(), '2');
        },
      );

      test(
        "when a run that failed left its recordings the night before, and tonight's passes, "
        "then the night keeps its kit as tonight's made it, in their place, with the version it met.",
        () async {
          final before = File('${kept.path}/claude/run/turn.jsonl');
          await before.create(recursive: true);
          final live = File('${kits.parent.path}/live.dart');
          await live.writeAsString('''
import 'dart:io';

void main(List<String> args) => File(
  '\${args[args.indexOf('--kits') + 1]}/claude/transcripts/turn.jsonl',
).writeAsStringSync('of tonight');
''');

          await nights(runner: [live.path]).meet('claude');

          expect(
            [
              await File(
                '${kept.path}/claude/transcripts/turn.jsonl',
              ).readAsString(),
              File('${kept.path}/claude/kit.yaml').existsSync(),
              before.existsSync(),
              await File('${kept.path}/met.json').readAsString(),
            ],
            ['of tonight', true, false, '{"claude":"2.1.999"}\n'],
          );
        },
      );

      test(
        "when a stop cuts its run short, its raw recordings there still, "
        'then the night keeps what it had sanitized alone.',
        () async {
          final live = File('${kits.parent.path}/live.dart');
          await live.writeAsString('''
import 'dart:io';

void main(List<String> args) {
  final run = '\${args[args.indexOf('--scratch') + 1]}/ruddr-live.1/claude';
  for (final path in ['raw/usage.jsonl', 'run/usage/logged_in.jsonl']) {
    File('\$run/\$path').createSync(recursive: true);
  }
  exit(143);
}
''');

          await nights(runner: [live.path]).meet('claude');

          final left = Directory('${kept.path}/claude');
          expect(
            [
              for (final entry in left.listSync(recursive: true))
                if (entry is File) entry.path.substring(left.path.length + 1),
            ],
            ['ruddr-live.1/claude/run/usage/logged_in.jsonl'],
          );
        },
      );

      test(
        'when the night met 2.1.999 the night before, '
        'then nothing runs, as it is no newer.',
        () async {
          await kept.create();
          await File(
            '${kept.path}/met.json',
          ).writeAsString('{"claude":"2.1.999"}\n');

          final end = await nights(
            runner: ['${kits.parent.path}/none.dart'],
          ).meet('claude');

          expect(
            (end as NothingNew).why,
            '2.1.999 is no newer than the last a night met, 2.1.999',
          );
        },
      );
    },
  );

  group("Given a claude that says it's 2.1.999, newer than its kit's,", () {
    late Directory kits;

    setUp(() async => kits = await kitsWith(version: '2.1.999'));

    /// How the night ends that meets it at [hour].
    Future<NightEnd> meetsAt(int hour) => NightRuns(
      folder: Directory('${kits.parent.path}/kept'),
      kits: kits.path,
      runner: ['${kits.parent.path}/none.dart'],
      environment: {
        ...Platform.environment,
        'PATH': '${kits.parent.path}/bin:${Platform.environment['PATH']}',
      },
      now: () => DateTime(2026, 12, 28, hour),
      say: (_) {},
    ).meet('claude');

    test('when it is signed out as the night meets it, '
        'then nothing runs, and the night says so.', () async {
      await accountOf(kits, login: 'logged_out', usage: 'logged_out');

      final end = await meetsAt(2);

      expect(
        (end as NotRun).why,
        "Claude 2.1.999 waits for a live run: it's signed out",
      );
    });

    test("when its week's limit is used up as the night meets it, "
        'then nothing runs, and the night says so.', () async {
      await accountOf(kits, login: 'logged_in', usage: 'logged_in', used: 100);

      final end = await meetsAt(2);

      expect(
        (end as NotRun).why,
        'Claude 2.1.999 waits for a live run: its limit is used up',
      );
    });

    test('when the guard gives the night its room at 06:00, '
        'then nothing runs, and the night says so.', () async {
      await accountOf(kits, login: 'logged_in', usage: 'logged_in');

      final end = await meetsAt(6);

      expect(
        (end as NotRun).why,
        'Claude 2.1.999 waits for a live run: the guard had no room before 06:00',
      );
    });
  });

  test("Given a claude of its kit's own version, "
      'when the night meets it, '
      'then nothing runs, as it is no newer.', () async {
    final version = Kit.named('claude').cli;
    final kits = await kitsWith(version: version);

    final end = await NightRuns(
      folder: Directory('${kits.parent.path}/kept'),
      kits: kits.path,
      runner: ['${kits.parent.path}/none.dart'],
      environment: {
        ...Platform.environment,
        'PATH': '${kits.parent.path}/bin:${Platform.environment['PATH']}',
      },
      now: () => DateTime(2026, 12, 28, 2, 30),
      say: (_) {},
    ).meet('claude');

    expect(
      (end as NothingNew).why,
      "$version is no newer than its kit's, $version",
    );
  });
}

/// Every file under [folder], by its path, with what it holds.
Future<Map<String, String>> _contentOf(Directory folder) async => {
  for (final entry in folder.listSync(recursive: true))
    if (entry is File) entry.path: base64Encode(await entry.readAsBytes()),
};
