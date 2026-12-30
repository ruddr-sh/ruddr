import 'dart:convert';
import 'dart:io';

import 'package:yaml/yaml.dart';

/// The page of one run of the walks (S762): a day with Ruddr on each system,
/// walked by hand before a release, on GitHub's own machines, through the
/// workflow `walks.yml`. It says what was walked, whether it holds, then every
/// step in one table: a line a step, a column a system.
///
///     dart run tool/walks.dart page --main <ref> <folder> <file>
///
/// It writes the page, in Markdown, to `<file>`. Run it once `dart pub get
/// --directory tool` has fetched its packages, from the repository's root, whose HEAD is what was walked, with the history it shares with
/// `<ref>`, `main`'s newest. `walks.yml` there lists the walks, each a
/// `system` and a `walk` of a job's matrix, and `<folder>` holds what each
/// wrote, in a folder of its own, `<system>, <walk>`, with its `report.md`.
///
///     dart run tool/walks.dart page --listed <list> <folder> <file>
///
/// That's the page of walks taken on a PC of ours (tool/ci/day_linux.py,
/// S954), read the same way, of those that `<list>` has, `<system>, <walk>` a
/// line. A line there that starts with `# ` is what the page says first.
///
/// Either ends with 1 when the version doesn't hold: a step failed, or a walk
/// left no report, or one with no end.
///
/// A walk's report has a line for each thing it looked at, as each system's
/// own script writes it, and `- **over**` once it came to its end:
///
///     - **held** <the step>
///     - **failed** <the step> [<its picture>; <why>]
///     - **can't read** <the step> [<its picture>; <why>]
///     - **not shown** <the step> [<why>]
///
/// Any other line is the report's own, a note's among them, and never the
/// page's. How long a step took, `(12 s)` at its end, isn't of its words.
Future<void> main(List<String> arguments) async {
  if (arguments case ['page', '--main', final main, final folder, final file]) {
    final walks = walksIn(File('.github/workflows/walks.yml'), folder);
    if (walks.isEmpty) {
      _listsNone('walks.yml');
      return;
    }
    _writePage(
      walks,
      to: file,
      first: await _walkedAt(main),
      left:
          'The pictures of a walk are among the files of this run, named by '
          'its system and itself, as `${walks.first.of}`.',
    );
    return;
  }
  if (arguments case [
    'page',
    '--listed',
    final list,
    final folder,
    final file,
  ]) {
    final lines = File(list).readAsLinesSync();
    final walks = [
      for (final line in lines)
        if (!line.startsWith('# '))
          if (line.split(', ') case [final system, final name])
            Walk.of(system, name, File('$folder/$line/report.md')),
    ];
    if (walks.isEmpty) {
      _listsNone(list);
      return;
    }
    _writePage(
      walks,
      to: file,
      first: [
        for (final line in lines)
          if (line.startsWith('# ')) line.substring(2),
      ].join(' '),
      left:
          'What was typed and read in a walk is word for word in its folder '
          'here, as `${walks.first.of}/screen.txt`.',
    );
    return;
  }
  stderr.writeln(
    'usage: walks.dart page --main <ref> <folder> <file>\n'
    '       walks.dart page --listed <list> <folder> <file>',
  );
  exitCode = 64;
}

void _listsNone(String list) {
  stderr.writeln('walks.dart: $list lists no walk');
  exitCode = 65;
}

/// Writes the page of [walks] in the file [to], what was walked said [first],
/// and ends with 1 when they don't hold.
void _writePage(
  List<Walk> walks, {
  required String to,
  required String first,
  required String left,
}) {
  File(to).writeAsStringSync('$first\n\n${pageOf(walks, left: left)}');
  exitCode = walks.every((walk) => walk.held) ? 0 : 1;
}

/// How a step stands, the worst last: one that a walk takes twice stands as
/// the worse of the two.
enum Stand {
  held('held'),
  notShown('not shown'),
  unread("can't read"),
  failed('failed');

  const Stand(this.words);

  final String words;
}

/// One step as a walk's report has it: its words, how it stands, and what the
/// report says beside it, its picture and why.
typedef Step = ({String words, Stand stand, String beside});

final _line = RegExp(
  r"^- \*\*(held|failed|can't read|not shown)\*\* (.*?)"
  r'(?: \[(.*)\])?(?: \(\d+ s\))?$',
);

/// The step [line] of a report is; null for any other line.
Step? stepOf(String line) {
  final found = _line.firstMatch(line.trim());
  if (found == null) return null;
  return (
    words: found[2]!.trim(),
    stand: Stand.values.firstWhere((stand) => stand.words == found[1]),
    beside: found[3] ?? '',
  );
}

/// What one walk of one system came to.
final class Walk {
  /// [report]'s, which may not be there.
  Walk.of(this.system, this.name, File report) : told = report.existsSync() {
    if (!told) return;
    // A machine that was stopped can leave half a letter.
    const text = Utf8Codec(allowMalformed: true);
    for (final line in report.readAsLinesSync(encoding: text)) {
      if (line.trim() == '- **over**') over = true;
      final step = stepOf(line);
      if (step == null) continue;
      final before = steps[step.words];
      if (before == null || before.stand.index < step.stand.index) {
        steps[step.words] = step;
      }
    }
  }

  final String system;
  final String name;

  /// What its folder is named.
  String get of => '$system, $name';

  /// Whether it left a report, and whether that one came to its end.
  final bool told;
  bool over = false;

  /// Its steps by their words, in the order it took them.
  final Map<String, Step> steps = {};

  int count(Stand stand) =>
      steps.values.where((step) => step.stand == stand).length;

  /// Whether nothing in it failed, and all of it was walked.
  bool get held => over && steps.isNotEmpty && count(Stand.failed) == 0;
}

/// The walks that [workflow] lists, in its order, each with what it left in
/// [folder].
List<Walk> walksIn(File workflow, String folder) {
  final jobs = (loadYaml(workflow.readAsStringSync()) as YamlMap)['jobs'];
  return [
    for (final job in (jobs as YamlMap).values)
      if (job case {'strategy': {'matrix': {'include': final YamlList listed}}})
        for (final each in listed)
          if (each case {'system': final String system, 'walk': final walk})
            Walk.of(system, '$walk', File('$folder/$system, $walk/report.md')),
  ];
}

/// Whether [walks] hold, what each system's came to, and their table: the
/// steps by their walk, in the order the systems took them. A system that
/// doesn't take a step has nothing there. What they [left] is said before it.
String pageOf(List<Walk> walks, {required String left}) {
  final page = StringBuffer()
    ..writeln(_verdictOf(walks))
    ..writeln();
  final systems = {for (final walk in walks) walk.system};
  for (final system in systems) {
    final its = walks.where((walk) => walk.system == system);
    page.writeln('- **$system:** ${_cameTo(its)}.');
  }
  page
    ..writeln()
    ..writeln(left)
    ..writeln()
    ..writeln('| Step | ${systems.join(' | ')} |')
    ..writeln('|---|${'---|' * systems.length}');
  for (final name in {for (final walk in walks) walk.name}) {
    final its = {
      for (final walk in walks)
        if (walk.name == name) walk.system: walk,
    };
    final steps = _inOrder(its.values);
    if (steps.isEmpty) continue;
    page.writeln('| **$name** |${' |' * systems.length}');
    for (final step in steps) {
      final cells = systems.map((each) => _standing(its[each]?.steps[step]));
      page.writeln('| ${_cell(step)} | ${cells.join(' | ')} |');
    }
  }
  return '$page';
}

String _verdictOf(List<Walk> walks) {
  if (walks.every((walk) => walk.held)) return '**It holds.**';
  final why = [
    if (_sum(walks, Stand.failed) case final many when many > 0)
      '$many ${many == 1 ? 'step' : 'steps'} failed',
    if (walks.where((walk) => !walk.over).length case final many when many > 0)
      "$many ${many == 1 ? 'walk' : 'walks'} didn't come to an end",
  ];
  final said = why.isEmpty ? 'a walk took no step' : why.join(', and ');
  return "**It doesn't hold:** $said.";
}

/// What the walks of one system came to, the worst first.
String _cameTo(Iterable<Walk> walks) {
  final stood = [
    for (final stand in Stand.values.reversed)
      if (_sum(walks, stand) case final many when many > 0)
        '$many ${stand.words}',
  ];
  final silent = walks.where((walk) => !walk.told);
  final stopped = walks.where((walk) => walk.told && !walk.over);
  return [
    stood.isEmpty ? 'nothing was walked' : stood.join(', '),
    if (silent.isNotEmpty) 'no report from ${_namesOf(silent)}',
    if (stopped.isNotEmpty) 'cut short: ${_namesOf(stopped)}',
  ].join('; ');
}

String _namesOf(Iterable<Walk> walks) =>
    walks.map((walk) => walk.name).join(', ');

int _sum(Iterable<Walk> walks, Stand stand) =>
    walks.fold(0, (sum, walk) => sum + walk.count(stand));

/// Every step of [walks], one walk on each system. A system's own go before
/// the next one it shares with those before it, after what they have there.
List<String> _inOrder(Iterable<Walk> walks) {
  final words = <String>[];
  for (final walk in walks) {
    final own = <String>[];
    for (final step in walk.steps.keys) {
      final there = words.indexOf(step);
      if (there < 0) {
        own.add(step);
      } else {
        words.insertAll(there, own);
        own.clear();
      }
    }
    words.addAll(own);
  }
  return words;
}

String _standing(Step? step) => switch (step) {
  null => '',
  (stand: Stand.held, words: _, beside: _) => 'held',
  (:final stand, words: _, beside: '') => '**${stand.words}**',
  (:final stand, words: _, :final beside) =>
    '**${stand.words}:** ${_cell(beside)}',
};

String _cell(String words) => words.replaceAll('|', r'\|');

/// Which files are the walks' own, whose changes don't change what's walked.
final _walks = RegExp(
  r'^(ruddr_flutter/(windows|linux)/[a-z_0-9]*look[a-z_0-9]*\.(sh|ps1|py)'
  r'|ruddr_flutter/windows/package/look_wsl\.sh'
  r'|ruddr_flutter/windows/who_starts\.ps1'
  r'|tool/ci/(day|look)_[a-z_0-9]*\.(sh|py|swift)'
  r'|\.github/workflows/(look|walks)\.yml'
  r'|tool/(test/)?walks(_test)?\.dart)$',
);

/// What HEAD is: its commit, and the files outside the walks that differ from
/// [main]'s newest, whichever of the two changed them.
Future<String> _walkedAt(String main) async {
  final head = await _git(['rev-parse', '--short=9', 'HEAD']);
  final since = await _git(['rev-list', '--count', 'HEAD..$main']);
  final changed = [
    for (final file in (await _git([
      'diff',
      '--name-only',
      '--no-renames',
      main,
      'HEAD',
    ])).split('\n'))
      if (file.isNotEmpty && !_walks.hasMatch(file)) file,
  ];
  final without = switch (since) {
    '0' => '',
    '1' => ', without its newest commit',
    _ => ', without its $since newest commits',
  };
  if (changed.isEmpty) return '**`main` as it is**, at $head$without.';
  return [
    '**Not `main` as it is.** '
        '${without.isEmpty ? head : '$head$without,'} differs from it in '
        '${changed.length == 1 ? 'one file' : '${changed.length} files'}:',
    '',
    for (final file in changed) '- `$file`',
  ].join('\n');
}

Future<String> _git(List<String> arguments) async {
  final ran = await Process.run('git', arguments);
  if (ran.exitCode != 0) {
    throw ProcessException('git', arguments, '${ran.stderr}', ran.exitCode);
  }
  return '${ran.stdout}'.trim();
}
