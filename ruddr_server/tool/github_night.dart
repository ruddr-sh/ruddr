// The night's checks on GitHub's machines (S635; tool/ci/github_night.sh,
// which team.yaml's `nightly:` line runs): it starts two runs there, waits
// for each to end, takes its artifact `finding` (ci_finding.dart) and says
// what failed as nightly.sh's tests do, so the server's own reading of a
// night (nightly.dart) stays as it is.
//
//   dart run tool/github_night.dart --files
//   dart run tool/github_night.dart
//   dart run tool/github_night.dart <file>...
//   dart run tool/github_night.dart --tagged <tag>
//
// Run it from ruddr_server. The runs:
//
//   github/server_test.dart   night.yml: every server test at this
//                             checkout's commit, and those of the app's and
//                             the tool's that their checks skip (S842);
//   github/release_test.dart  release.yml's rehearsal (S651): each
//                             platform's app, from main as it stands.
//
// --files lists what the night checks, before it starts, a line each: the
// test files that need this machine, those that hold a test tagged `here`
// and those that install a real build, tagged `service`, the server's and the
// app's (L652), which nightly.sh runs here meanwhile; then the two runs,
// each by the name above, that of no file: a night's log is read by names
// that end so. A run passes whole only when its finding shows each thing it
// was to check passing, the server's each test file that isn't this
// machine's and each of the other packages' of a tag GitHub's machines run.
// --tagged lists those of one tag, a line each, from ruddr_server, as
// nightly.sh runs them.
//
// With no argument, it's the night. A test that failed on GitHub and passed
// there by itself is said under its own file, a flake; every other failure
// under its run's name, with what wasn't checked, on one line. A run
// GitHub gave nothing of is one line too, saying why: gh failing for
// [patience], or one still going after [longest], which it cancels, or says
// that it couldn't, or one that left no finding.
//
// A run that couldn't start is no failure, as nothing is known of what it
// checks (S807): one GitHub refuses, which isn't asked for again, one gh
// couldn't ask for within [patience], or one still queued after as long.
// Its report says so, and why, on a line the night's check reads
// (tests_report.dart), and no test is named as failing. Each
// run's result is kept in the checkout's git folder, which stays as the
// night puts the checkout back between its runs.
//
// Given files, as the night's rerun line gives each that failed, it says
// what the kept results say of them: nothing starts on GitHub again. One
// they don't hold is this machine's, and runs here by itself.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'ci_finding.dart';
import 'test_batches.dart' show testFilesOn, testFilesTagged;

/// How long gh may fail, or a run wait for its first machine, before the
/// night goes on without it: a night has the time, and GitHub's or this
/// machine's line comes back.
const patience = Duration(hours: 1);

/// How long a run may take, from its start.
const longest = Duration(hours: 6);

/// How often a run is looked at, and how often at least the night says it
/// waits: its guard ends a run that says nothing for 15 minutes.
const lookEvery = Duration(minutes: 1);
const sayEvery = Duration(minutes: 5);

/// The artifact each run leaves.
const _artifact = 'finding';

/// A run of the night on GitHub: the name it's [listed] by, its [workflow],
/// started with [inputs], and what it's to check, [expected], by the names
/// of its findings.
typedef NightRun = ({
  String listed,
  String workflow,
  Map<String, String> inputs,
  List<String> expected,
});

/// What became of a night's run: its page's [url], once GitHub had it; why
/// it couldn't start, [unstarted]; why GitHub gave no finding of it, [lost];
/// and else its [findings].
typedef NightResult = ({
  String? url,
  String? unstarted,
  String? lost,
  List<Finding> findings,
});

/// The server's tests on GitHub at [commit], and the other packages' beside
/// them, whose files are [expected].
NightRun serverRun(String commit, List<String> expected) => (
  listed: 'github/server_test.dart',
  workflow: 'night.yml',
  inputs: {'commit': commit},
  expected: expected,
);

/// A release's rehearsal on GitHub (S651).
const releaseRun = (
  listed: 'github/release_test.dart',
  workflow: 'release.yml',
  inputs: {'rehearsal': 'true'},
  expected: ['linux', 'windows', 'mac', 'iphone'],
);

/// Why GitHub gave no finding of a run.
final class _Lost implements Exception {
  _Lost(this.why);

  final String why;
}

/// Why a run couldn't start (S807).
final class _Unstarted implements Exception {
  _Unstarted(this.why);

  final String why;
}

/// GitHub's own no to a call of gh's that failed with [words], in GitHub's
/// words, as `Actions has been disabled for this repository`: another try of
/// it gets the same. Null for what may pass: no answer, an error of GitHub's
/// own, a limit on how often it's asked.
String? refusalIn(String words) {
  final said = RegExp(
    r'HTTP 4(\d\d): (.*?)\.?(?: \(https?://\S+\))?$',
  ).firstMatch(words);
  if (said == null || const {'08', '29'}.contains(said[1])) return null;
  final why = said[2]!;
  return why.toLowerCase().contains('rate limit') ? null : why;
}

/// GitHub's runs, through `gh`: how the night starts one and waits for it.
final class GitHubRuns {
  GitHubRuns({
    required this.gh,
    required this.scratch,
    required this.say,
    DateTime Function()? now,
    Future<void> Function(Duration)? wait,
  }) : _now = now ?? DateTime.now,
       _wait = wait ?? Future.delayed;

  /// Runs gh with the arguments given.
  final Future<({int exit, String out, String err})> Function(List<String>) gh;

  /// A folder of its own, for the artifacts.
  final Directory scratch;

  /// Says a line in the night's log.
  final void Function(String line) say;

  final DateTime Function() _now;
  final Future<void> Function(Duration) _wait;

  /// Starts [run], waits for it to end and takes its finding.
  Future<NightResult> follow(NightRun run) async {
    String? url;
    try {
      final began = _now();
      final started = await _asked(
        [
          'workflow', 'run', run.workflow, //
          '--ref', 'main',
          for (final MapEntry(:key, :value) in run.inputs.entries) ...[
            '-f',
            '$key=$value',
          ],
        ],
        failed: (words, {required late}) {
          if (refusalIn(words) case final why?) {
            throw _Unstarted('GitHub refused it ($why)');
          }
          if (late != null) throw _Unstarted(late);
        },
      );
      final page = RegExp(
        r'https://\S+/actions/runs/(\d+)',
      ).firstMatch(started);
      if (page == null) {
        throw _Lost('gh didn\'t say which run of ${run.workflow} it started');
      }
      url = page[0];
      say('${run.listed}: started, $url');
      final id = page[1]!;
      final ended = await _ended(run, id, began);
      return (
        url: url,
        unstarted: null,
        lost: null,
        findings: await _finding(id, ended),
      );
    } on _Unstarted catch (unstarted) {
      return (
        url: url,
        unstarted: unstarted.why,
        lost: null,
        findings: const <Finding>[],
      );
    } on _Lost catch (lost) {
      return (
        url: url,
        unstarted: null,
        lost: lost.why,
        findings: const <Finding>[],
      );
    }
  }

  /// Waits for run [id] of [run], started at [began], to end: how it did.
  /// One that's late it cancels, tried again while that fails, for
  /// [patience], as it looks on: the run can end, or start, meanwhile.
  Future<String> _ended(NightRun run, String id, DateTime began) async {
    var started = false;
    DateTime? lateSince;
    String? last;
    var said = began;
    while (true) {
      final view = jsonDecode(
        await _asked(['run', 'view', id, '--json', 'status,conclusion']),
      );
      final (status, conclusion) = switch (view) {
        {'status': final String status, 'conclusion': final conclusion} => (
          status,
          '$conclusion',
        ),
        _ => throw _Lost('gh told nothing of its run'),
      };
      if (status == 'completed') return conclusion;
      started = started || status == 'in_progress';
      final now = _now();
      final going = now.difference(began);
      if (going >= longest || !started && going >= patience) {
        lateSince ??= now;
        final how = started
            ? 'it was still going after ${_took(going)}'
            : 'it never started: still $status after ${_took(going)}';
        Exception without(String why) =>
            started ? _Lost('$how, $why') : _Unstarted('$how, $why');
        // Else it would hold machines the day's checks need.
        final cancel = await gh(['run', 'cancel', id]);
        if (cancel.exit == 0) throw without('so it was cancelled');
        final failing = now.difference(lateSince);
        if (failing >= patience) {
          throw without(
            'and gh run cancel failed for ${_took(failing)}, so it may '
            'go on: ${_failed(cancel)}',
          );
        }
        say(
          'gh run cancel failed, so it runs again in a minute: '
          '${_failed(cancel)}',
        );
      } else {
        lateSince = null;
      }
      if (status != last || now.difference(said) >= sayEvery) {
        say('${run.listed}: $status after ${_took(going)}');
        last = status;
        said = now;
      }
      await _wait(lookEvery);
    }
  }

  /// The finding run [id], which ended as [conclusion], left.
  Future<List<Finding>> _finding(String id, String conclusion) async {
    final left = jsonDecode(
      await _asked([
        'api',
        'repos/{owner}/{repo}/actions/runs/$id/artifacts?name=$_artifact',
      ]),
    );
    if (left case {'artifacts': [_, ...]}) {
      final folder = Directory('${scratch.path}/$id');
      await _asked(
        ['run', 'download', id, '--name', _artifact, '--dir', folder.path],
        // What a call that failed left of it, gh won't write over.
        before: () {
          if (folder.existsSync()) folder.deleteSync(recursive: true);
        },
      );
      try {
        return findingsOf(
          File('${folder.path}/finding.json').readAsStringSync(),
        );
      } on FileSystemException {
        throw _Lost('its artifact $_artifact holds no finding.json');
      } on FormatException catch (error) {
        throw _Lost('its finding.json can\'t be read: ${error.message}');
      }
    }
    throw _Lost('it ended as $conclusion and left no finding');
  }

  /// What gh prints for [args], [before] run ahead of each try: tried
  /// again while it fails, for [patience]. Each failure's words go to
  /// [failed] first, with what's said once it's [late], which may throw for
  /// them.
  Future<String> _asked(
    List<String> args, {
    void Function()? before,
    void Function(String words, {required String? late})? failed,
  }) async {
    final since = _now();
    while (true) {
      before?.call();
      final ran = await gh(args);
      if (ran.exit == 0) return ran.out;
      final words = _failed(ran);
      final failing = _now().difference(since);
      final call = 'gh ${args.take(2).join(' ')}';
      final late = failing >= patience
          ? '$call failed for ${_took(failing)}: $words'
          : null;
      failed?.call(words, late: late);
      if (late != null) throw _Lost(late);
      say('$call failed, so it runs again in a minute: $words');
      await _wait(lookEvery);
    }
  }
}

/// Why [ran], a call of gh's, failed: its own words, else its exit.
String _failed(({int exit, String out, String err}) ran) =>
    switch (_oneLine(ran.err)) {
      '' => 'exit ${ran.exit}',
      final words => words,
    };

/// [took] in words, as a night's line says it: `6 h`, `1 h 24 min`,
/// `12 min`.
String _took(Duration took) => [
  if (took.inHours > 0) '${took.inHours} h',
  if (took.inHours == 0 || took.inMinutes % 60 > 0)
    '${took.inMinutes % 60} min',
].join(' ');

String _oneLine(String words) => words.trim().replaceAll(RegExp(r'\s+'), ' ');

/// [run] and its [result] as the night keeps them for its rerun line, and
/// back.
String keptResult(NightRun run, NightResult result) => jsonEncode({
  'listed': run.listed,
  'workflow': run.workflow,
  'inputs': run.inputs,
  'expected': run.expected,
  'url': result.url,
  'unstarted': result.unstarted,
  'lost': result.lost,
  'findings': jsonDecode(findingJson(result.findings)),
});
(NightRun, NightResult) resultKept(String json) => switch (jsonDecode(json)) {
  {
    'listed': final String listed,
    'workflow': final String workflow,
    'inputs': final Map<String, Object?> inputs,
    'expected': final List<Object?> expected,
    'url': final String? url,
    'unstarted': final String? unstarted,
    'lost': final String? lost,
    'findings': final List<Object?> findings,
  } =>
    (
      (
        listed: listed,
        workflow: workflow,
        inputs: inputs.cast(),
        expected: expected.cast(),
      ),
      (
        url: url,
        unstarted: unstarted,
        lost: lost,
        findings: findingsOf(jsonEncode(findings)),
      ),
    ),
  final other => throw FormatException('no night\'s result', other),
};

/// What the night says of a run: its [lines], as dart test's reporters
/// write them, how much passed, then each failing test's line and its
/// words; its json [report]'s events, as dart test writes them; and
/// whether anything [failed], a flake too, or couldn't start.
typedef Told = ({List<String> lines, List<String> report, bool failed});

/// What the night says of [run], whose result is [result] (Told): its
/// flakes under their own files, with [flakes], and every other failure,
/// and what wasn't checked, under its own name. Each failing test is told,
/// however many: its night's line says how many of them it names, and a file
/// none is told of would read as one that passed (S807; nightly.dart).
Told toldOf(NightRun run, NightResult result, {bool flakes = true}) {
  if (result.unstarted case final why?) {
    return (
      lines: ['${run.listed}: not started: $why'],
      report: [
        jsonEncode({'type': 'unstarted', 'path': run.listed, 'why': why}),
      ],
      failed: true,
    );
  }
  final checked = {for (final each in result.findings) each.name: each};
  final flaky = [
    if (flakes)
      for (final each in result.findings)
        if (isFlake(each)) each,
  ];
  final broken = [
    for (final each in result.findings)
      if (!passed(each))
        for (final (:name, :words) in each.again ?? each.failures)
          (name: '${each.name}: $name', words: words),
  ];
  final missing = [
    for (final each in run.expected)
      if (!checked.containsKey(each)) each,
  ];
  final page = result.url == null ? '' : ' · ${result.url}';
  final failures = [
    if (result.lost case final lost?)
      (file: run.listed, name: '$lost$page', words: '')
    else ...[
      for (final each in flaky)
        for (final (:name, :words) in each.failures)
          (file: each.name, name: name, words: words),
      for (final (:name, :words) in broken)
        (file: run.listed, name: name, words: words),
      if (missing.isNotEmpty)
        (
          file: run.listed,
          name:
              'not run: ${missing.take(3).join(', ')}'
              '${missing.length > 3 ? ' and ${missing.length - 3} more' : ''}'
              '$page',
          words: missing.length > 3 ? missing.join('\n') : '',
        ),
    ],
  ];
  final whole = result.findings.where(passed).length;
  return (
    lines: [
      '+$whole: ${run.listed}: $whole of '
          '${{...run.expected, ...checked.keys}.length} passed$page',
      for (final (index, (:file, :name, :words)) in failures.indexed) ...[
        '+$whole -${index + 1}: $file: ${_oneLine(name)} [E]',
        // Indented, so none reads as a test's own line.
        for (final line in LineSplitter.split(words)) '  $line',
      ],
    ],
    report: suiteReport(run.listed, {
      for (final each in {...run.expected, ...checked.keys})
        each: switch (checked[each]) {
          final finding? => passed(finding),
          null => null,
        },
    }),
    failed: failures.isNotEmpty,
  );
}

/// The json report of the suite [path], as dart test writes one: a test for
/// each of [tests], by its name, that passed, or didn't, or never ran, for
/// null, which its count tells.
List<String> suiteReport(String path, Map<String, bool?> tests) => [
  jsonEncode({'protocolVersion': '0.1.2', 'type': 'start', 'time': 0}),
  jsonEncode({
    'suite': {'id': 0, 'platform': 'vm', 'path': path},
    'type': 'suite',
    'time': 0,
  }),
  jsonEncode({
    'group': {
      'id': 1,
      'suiteID': 0,
      'parentID': null,
      'name': '',
      'testCount': tests.length,
    },
    'type': 'group',
    'time': 0,
  }),
  for (final (index, MapEntry(key: name, value: passed))
      in tests.entries.indexed)
    if (passed != null) ...[
      jsonEncode({
        'test': {
          'id': index + 2,
          'name': name,
          'suiteID': 0,
          'groupIDs': [1],
        },
        'type': 'testStart',
        'time': 0,
      }),
      jsonEncode({
        'testID': index + 2,
        'result': passed ? 'success' : 'failure',
        'skipped': false,
        'hidden': false,
        'type': 'testDone',
        'time': 0,
      }),
    ],
];

/// The tags of the server's tests that need this machine, those that
/// install a real build and the agents' live runs (S849) among them, as
/// nightly.sh runs them here.
const serverTagsHere = ['here', 'service', 'live'];

/// The tags of the tests that the night of the repository at [root] runs of
/// each package but the server's, by its folder: those on GitHub's machines
/// and those [here], as tool/ci/nightly.sh lists them in its lines
/// `<package>_away="…"` and `<package>_here="…"`, their one list (S842).
///
/// Throws [FileSystemException] when the script can't be read.
Map<String, ({List<String> away, List<String> here})> othersAtNight(
  String root,
) {
  final script = File('$root/tool/ci/nightly.sh').readAsStringSync();
  final listed = {
    for (final line in RegExp(
      r'^(\w+)_(away|here)="([^"]*)"$',
      multiLine: true,
    ).allMatches(script))
      (line[1]!, line[2]!): [
        for (final tag in line[3]!.split(' '))
          if (tag.isNotEmpty) tag,
      ],
  };
  return {
    for (final (package, _) in listed.keys)
      package: (
        away: listed[(package, 'away')] ?? const [],
        here: listed[(package, 'here')] ?? const [],
      ),
  };
}

/// The test files of [package] in the repository at [root] that hold a test
/// of one of [tags], sorted, each from ruddr_server.
List<String> _filesOf(String root, String package, List<String> tags) => [
  ...{
    for (final tag in tags)
      for (final file in testFilesTagged('$root/$package', ['test'], tag))
        '../$package/$file',
  },
]..sort();

/// The test files the night of the repository at [root] runs, each from
/// ruddr_server: [here], those that need this machine, those tagged `here`
/// and those that install a real build, the server's, then the app's (L652);
/// and [away], on GitHub's, the server's others that run on such a machine,
/// then those of the other packages' tags there (S842).
({List<String> away, List<String> here}) nightFilesIn(String root) {
  final server = '$root/ruddr_server';
  final others = othersAtNight(root).entries;
  final here = [
    ...{
      for (final tag in serverTagsHere)
        ...testFilesTagged(server, ['test'], tag),
    }.toList()..sort(),
    for (final MapEntry(key: package, value: tags) in others)
      ..._filesOf(root, package, tags.here),
  ];
  return (
    away: [
      for (final file in testFilesOn(server, ['test']))
        if (!here.contains(file)) file,
      for (final MapEntry(key: package, value: tags) in others)
        ..._filesOf(root, package, tags.away),
    ],
    here: here,
  );
}

/// The test files tagged [tag] that the night of the repository at [root]
/// runs of the packages but the server's, each from ruddr_server.
List<String> othersTagged(String root, String tag) => [
  for (final MapEntry(key: package, value: (:away, :here)) in othersAtNight(
    root,
  ).entries)
    if (away.contains(tag) || here.contains(tag))
      ..._filesOf(root, package, [tag]),
];

/// The night of the checkout this package is in.
final class _Night {
  late final _files = nightFilesIn(Directory.current.parent.path);

  /// The test files that need this machine, from ruddr_server.
  List<String> get here => _files.here;

  /// The night's two runs, at [commit].
  List<NightRun> runsAt(String commit) => [
    serverRun(commit, _files.away),
    releaseRun,
  ];

  /// Where the runs' results are kept, in the checkout's git folder.
  static Future<Directory> _kept() async => Directory(
    '${await _git(['rev-parse', '--absolute-git-dir'])}/github_night',
  );

  static Future<String> _git(List<String> args) async {
    final ran = await Process.run('git', args);
    if (ran.exitCode != 0) throw StateError('git ${args.first}: ${ran.stderr}');
    return '${ran.stdout}'.trim();
  }

  /// The night: whether everything passed at once.
  Future<bool> run() async {
    final runs = runsAt(await _git(['rev-parse', 'HEAD']));
    final scratch = await Directory.systemTemp.createTemp('github_night.');
    try {
      final github = GitHubRuns(gh: _gh, scratch: scratch, say: stdout.writeln);
      final (hereExit, results) = await (
        _nightlyHere(here),
        Future.wait(runs.map(github.follow)),
      ).wait;
      final kept = await _kept();
      await kept.create(recursive: true);
      var whole = hereExit == 0;
      for (final (index, run) in runs.indexed) {
        // This machine's files ran there too, but for their tests that need
        // it: here they run whole.
        final result = (
          url: results[index].url,
          unstarted: results[index].unstarted,
          lost: results[index].lost,
          findings: [
            for (final each in results[index].findings)
              if (!here.contains(each.name)) each,
          ],
        );
        await File(
          '${kept.path}/${run.workflow}.json',
        ).writeAsString(keptResult(run, result));
        if (!_say(toldOf(run, result))) whole = false;
      }
      return whole;
    } finally {
      await scratch.delete(recursive: true);
    }
  }

  /// Says each of [files] that failed again, by what GitHub's runs of the
  /// night found of it, and runs those that are this machine's by
  /// themselves: whether they all passed.
  Future<bool> again(List<String> files) async {
    final kept = await _kept();
    final results = [
      if (await kept.exists())
        await for (final each in kept.list())
          if (each is File) resultKept(await each.readAsString()),
    ];
    final ours = <String>[];
    var whole = true;
    for (final file in files) {
      final its = results.where((each) => each.$1.listed == file).firstOrNull;
      if (its case (final run, final result)?) {
        if (!_say(toldOf(run, result, flakes: false))) whole = false;
      } else if (results.any(
        (each) => each.$2.findings.any(
          (finding) => finding.name == file && isFlake(finding),
        ),
      )) {
        _say((
          lines: ['+1: $file: passed by itself on GitHub'],
          report: suiteReport(file, {file: true}),
          failed: false,
        ));
      } else {
        ours.add(file);
      }
    }
    if (ours.isNotEmpty && await _nightlyHere(ours) != 0) whole = false;
    return whole;
  }

  /// Runs [files] here, each by itself, as nightly.sh does: its exit.
  Future<int> _nightlyHere(List<String> files) async {
    if (files.isEmpty) return 0;
    final ran = await Process.start(
      '../tool/ci/nightly.sh',
      files,
      mode: ProcessStartMode.inheritStdio,
    );
    return ran.exitCode;
  }

  /// Says [told], its report joining the check's, when the check gives one:
  /// whether nothing failed.
  bool _say(Told told) {
    told.lines.forEach(stdout.writeln);
    if (Platform.environment['RUDDR_TESTS_REPORT'] case final report?
        when report.isNotEmpty) {
      File(report).writeAsStringSync(
        '${told.report.join('\n')}\n',
        mode: FileMode.append,
      );
    }
    return !told.failed;
  }

  /// gh with [args], in this checkout, ended after 2 minutes, as a call
  /// that hangs.
  static Future<({int exit, String out, String err})> _gh(
    List<String> args,
  ) async {
    final ran = await Process.run('timeout', [
      '-k',
      '10',
      '120',
      'gh',
      ...args,
    ]);
    return (
      exit: ran.exitCode,
      out: '${ran.stdout}',
      err: ran.exitCode == 124 ? 'no answer in 2 min' : '${ran.stderr}',
    );
  }
}

Future<void> main(List<String> args) async {
  final night = _Night();
  switch (args) {
    case ['--files']:
      night.here.forEach(stdout.writeln);
      for (final run in night.runsAt('')) {
        stdout.writeln(run.listed);
      }
    case ['--tagged', final tag]:
      othersTagged(
        Directory.current.parent.path,
        tag,
      ).forEach(stdout.writeln);
    case []:
      if (!await night.run()) exitCode = 1;
    default:
      if (!await night.again(args)) exitCode = 1;
  }
}
