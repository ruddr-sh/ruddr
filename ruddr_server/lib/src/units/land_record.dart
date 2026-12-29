/// The one record of what a land's check here ran (S885; lands.md, *Checked on
/// your machine*), which GitHub is told green on, and on nothing else: neither
/// its exit nor its log says that everything it was given ran.
///
/// The check writes it itself, as its last act, once every step of its plan
/// passed, and puts it in place whole, by a rename (land_steps.dart). It says
/// which check it is of, and for each part the files its files line gave,
/// those a report of its tests shows passing whole, those that run on other
/// platforms alone, and how many tests were green, red and skipped. A rerun
/// writes nothing of its own: each file stands by its one report that counts.
library;

import 'dart:convert';
import 'dart:io';

/// The record a check is to write (S885): at [path], as [of]'s, the check it
/// is and no other, and each file, from its worktree, whose tests don't run on
/// this machine, by its `@TestOn` ([elsewhere]).
typedef LandRecordTo = ({String path, String of, List<String> elsewhere});

/// A step a check is to run, as [landPlanOf] reads its plan: the project's
/// own, or a [part]'s, its [tests] or its check, and whether a files line
/// [lists] what they are to run.
typedef LandPlanned = ({String? part, bool tests, bool lists});

const _planMark = '# ruddr-land-plan: ';

/// The line of its script that says what a check of [steps] is to run, for
/// [landPlanOf].
String landPlanLine(Iterable<LandPlanned> steps) =>
    '$_planMark${jsonEncode([
      for (final (:part, :tests, :lists) in steps) {'part': part, 'tests': tests, 'lists': lists},
    ])}';

/// What the check [script] is to run, by its plan's line; null for one that
/// says none.
List<LandPlanned>? landPlanOf(String script) {
  for (final line in LineSplitter.split(script).take(3)) {
    if (!line.startsWith(_planMark)) continue;
    return [
      for (final step in jsonDecode(line.substring(_planMark.length)) as List)
        if (step case {
          'part': final String? part,
          'tests': final bool tests,
          'lists': final bool lists,
        })
          (part: part, tests: tests, lists: lists),
    ];
  }
  return null;
}

/// What a check's record comes to ([landRecordAt]): how many tests were
/// [green], and why it doesn't stand for a pass, null when it does.
typedef LandRecordSays = ({int green, String? short});

/// Reads the record at [path] as the one of the check [of], which was to run
/// [plan]. It stands for a pass only when it's there, whole, that check's own,
/// and holds each step of the plan, with every file a part was given ended, or
/// for another platform, and no test red.
Future<LandRecordSays> landRecordAt(
  String path, {
  required String of,
  required List<LandPlanned>? plan,
}) async {
  LandRecordSays short(String why) => (green: 0, short: why);
  if (plan == null) {
    return short('its check\'s script doesn\'t say what it was to run');
  }
  final String text;
  try {
    text = await File(path).readAsString();
  } on FileSystemException {
    return short('its check left no record of what ran');
  }
  final record = _Record.read(text);
  if (record == null) {
    return short('its check\'s record of what ran can\'t be read');
  }
  if (record.of != of) {
    return short('its check\'s record of what ran is another check\'s');
  }
  final missing = <({String part, String file})>[];
  for (final (at, planned) in plan.indexed) {
    final name = planned.part ?? _project;
    final kind = planned.tests ? 'tests' : 'check';
    final ran = record.parts.elementAtOrNull(at);
    if (ran == null || ran.name != name || ran.kind != kind) {
      return short(
        name == _project
            ? 'its check\'s record says nothing of the project\'s own check'
            : 'its check\'s record says nothing of the $name part\'s $kind',
      );
    }
    if (!planned.tests) continue;
    if (planned.lists) {
      if (ran.unlisted case final why?) {
        return short(
          'nothing tells whether the $name part\'s tests all ran: $why',
        );
      }
      if (ran.given.isEmpty) {
        return short('the $name part\'s files line gave no file to run');
      }
    }
    missing.addAll([
      for (final file in ran.given)
        if (!ran.ended.contains(file) && !ran.elsewhere.contains(file))
          (part: name, file: file),
    ]);
    if (ran.red > 0) {
      return short(
        'the $name part\'s tests ended with exit 0, ${ran.red} of them red',
      );
    }
  }
  if (record.parts.length > plan.length) {
    return short('its check\'s record holds more than it was to run');
  }
  if (missing.isNotEmpty) return short(_missingWords(missing));
  return (
    green: record.parts.fold(0, (sum, part) => sum + part.green),
    short: null,
  );
}

/// What a check whose record is short of [files] says of it: how many of each
/// part's, the first three of them all named.
String _missingWords(List<({String part, String file})> files) {
  const named = 3;
  final parts = <String, int>{};
  for (final (:part, file: _) in files) {
    parts[part] = (parts[part] ?? 0) + 1;
  }
  final whose = [
    for (final MapEntry(key: part, value: count) in parts.entries)
      '${count == 1 ? 'a file' : '$count files'} the $part part lists',
  ];
  return '${whose.join(' and ')} never ran whole, though its tests passed: '
      '${[
        for (final each in files.take(named)) each.file,
        if (files.length > named) '${files.length - named} more',
      ].join(', ')}';
}

/// How a script's steps name the project's own check, which is no part's.
const _project = '-';

/// A record's text, read.
final class _Record {
  _Record(this.of);

  final String of;
  final parts = <_Part>[];

  /// The record [text] holds; null for none, one cut short, or one with a
  /// line that says nothing it knows.
  static _Record? read(String text) {
    final lines = const LineSplitter().convert(text);
    if (lines.length < 3 ||
        lines.first != 'ruddr-land-record 1' ||
        !lines[1].startsWith('of ') ||
        lines.last != 'end') {
      return null;
    }
    final record = _Record(lines[1].substring(3));
    for (final line in lines.sublist(2, lines.length - 1)) {
      final space = line.indexOf(' ');
      if (space < 0) return null;
      final said = line.substring(space + 1);
      if (line.substring(0, space) == 'part') {
        final [kind, ...name] = said.split(' ');
        record.parts.add(_Part(kind, name.join(' ')));
        continue;
      }
      final part = record.parts.lastOrNull;
      if (part == null) return null;
      switch (line.substring(0, space)) {
        case 'in':
          break;
        case 'unlisted':
          part.unlisted = said;
        case 'given':
          part.given.add(said);
        case 'ended':
          part.ended.add(said);
        case 'elsewhere':
          part.elsewhere.add(said);
        case 'tests':
          final counts = [
            for (final count in said.split(' ')) ?int.tryParse(count),
          ];
          if (counts case [final green, final red, final _]) {
            part
              ..green = green
              ..red = red
              ..counted = true;
          } else {
            return null;
          }
        default:
          return null;
      }
    }
    // A part's tests end with their counts.
    final whole = record.parts.every(
      (part) => part.kind != 'tests' || part.counted,
    );
    return whole ? record : null;
  }
}

/// A step, as a record says it ran: its [kind], `tests` or `check`, and its
/// part's [name].
final class _Part {
  _Part(this.kind, this.name);

  final String kind;
  final String name;
  final given = <String>[];
  final ended = <String>{};
  final elsewhere = <String>{};

  /// Why no list tells what its tests were to run; null when one does.
  String? unlisted;
  var green = 0;
  var red = 0;
  var counted = false;
}
