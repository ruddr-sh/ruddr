import 'dart:convert';

import '../generated/protocol.dart';
import '../shell_word.dart';
import 'team_settings.dart' show partHas;

// A land's check a step at a time (S469; SPEC §19, *A check that fails on
// tests alone*, lands-speed/p3 A): its project's check, then each part's
// check and its tests, in the order the settings give them. A step that
// fails ends the check, but a part's tests that fail, and nothing before
// them, run once more in their company, its rerun line given their own
// files, from the worktree as the tests found it; when they pass, the
// check goes on with the parts after. Its script says each step, each
// test that failed and each rerun in its output, on lines of its land's
// key alone, which the server reads in its log once the check ended, here
// or on another machine: the rerun is part of the check, in its worktree
// and on its tree, and the check reports once, after it.

/// A step of a land's check (S469): of its [part], by its name, or the
/// project's, for none; its part's [tests], else its check; its
/// [command], a shell's script; for tests, its part's [rerun] line, none
/// for tests that never run again, and the test files of its part that
/// the land's patches add or change, [changed], from the repository's
/// root, whose failures never run again.
typedef LandStep = ({
  String? part,
  bool tests,
  String command,
  String? rerun,
  List<String> changed,
});

/// The steps of a land at [place] whose patches touch [paths] (S469):
/// with [project], its project's check; then each part one of them is in,
/// in the settings' order, of [only] alone when given, as a check again
/// takes the parts it checks again: its check, then its tests.
List<LandStep> landStepsOf(
  LandPlace place,
  List<String> paths, {
  Set<String>? only,
  bool project = true,
}) => [
  if (project && (place.check?.trim().isNotEmpty ?? false))
    (
      part: null,
      tests: false,
      command: place.check!,
      rerun: null,
      changed: const [],
    ),
  for (final part in place.parts ?? const <LandPart>[])
    if ((only == null || only.contains(part.name)) &&
        paths.any((path) => partHas(part.paths, path))) ...[
      if (part.check?.trim().isNotEmpty ?? false)
        (
          part: part.name,
          tests: false,
          command: part.check!,
          rerun: null,
          changed: const [],
        ),
      if (part.tests?.trim().isNotEmpty ?? false)
        (
          part: part.name,
          tests: true,
          command: part.tests!,
          rerun: (part.rerun?.trim().isNotEmpty ?? false) ? part.rerun : null,
          changed: [
            for (final path in paths)
              if (partHas(part.paths, path) && path.endsWith('_test.dart'))
                path,
          ],
        ),
    ],
];

/// What begins each line a land [key]'s check says of its steps.
String landStepsMark(String key) => 'ruddr-land-$key: ';

/// How many files' failing tests at most run again: more is no flake's.
const mostRerunFiles = 3;

/// The script of land [key]'s check that runs [steps] in turn, from the
/// worktree's top, as a shell's script runs, each in a shell of its own
/// with the check's environment (S469). Its first line says them. It
/// says each step as it starts and its exit as it ends; a step that fails
/// ends the check with its exit, unless it's tests that can run again:
///
/// - Their failing tests are read from their output, as dart test's and
///   flutter test's expanded and failures-only reporters write them: each
///   a line that ends ` [E]`, its file and its name, or `loading` and its
///   file, a batch's test by the file its name starts with. Each is said.
/// - They don't run again for a part with no rerun line, for an exit past
///   127, as a kill's, for no failing test named, one whose file isn't, a
///   file of [LandStep.changed], or more than [mostRerunFiles] files: the
///   check ends with the step's exit, saying why.
/// - Else the worktree is put back as the tests found it: what was made
///   in it since goes, its index comes back as it was, its tracked files
///   from it, and the files git held no copy of, those changed from the
///   index and the untracked ones, ignored or not, as the tools' caches,
///   as they were then; and the rerun line runs, given their files, as
///   their output named them. Its exit is said; one that fails ends the
///   check with it, saying what failed again, and one that passes goes on
///   to the step after.
///
/// It's written for the bash of macOS too, 3.2, as a checker there runs
/// it (S281).
String landStepsScript(String key, List<LandStep> steps) {
  String words(List<String> each) => each.map(shellWord).join(' ');
  final said = [
    for (final step in steps)
      step.part == null
          ? 'the project\'s check'
          : '${step.part} ${step.tests ? 'tests' : 'check'}',
  ].join(', ');
  return [
    '# ruddr-land: $said',
    '_key=${shellWord(key)}',
    '_parts=(${words([for (final step in steps) step.part ?? '-'])})',
    '_kinds=(${words([for (final step in steps) step.tests ? 'tests' : 'check'])})',
    '_commands=(${words([for (final step in steps) step.command])})',
    '_reruns=(${words([for (final step in steps) step.rerun ?? ''])})',
    '_changed=(${words([for (final step in steps) step.changed.join('\n')])})',
    '_most=$mostRerunFiles',
    _stepsBody,
  ].join('\n');
}

/// What [landStepsScript] runs, its steps given before it.
const _stepsBody = r'''
_tab=$(printf '\t')
_mark() { printf 'ruddr-land-%s: %s\n' "$_key" "$*"; }
_scratch=$(mktemp -d "${TMPDIR:-/tmp}/ruddr-land.XXXXXX") || exit 70
trap 'rm -rf -- "$_scratch"' EXIT
# The worktree's paths, a line each, from its top, the repository's own
# left out.
_paths() { find . -path ./.git -prune -o -print | LC_ALL=C sort; }
# Notes the worktree as its tests find it: its paths; its index, as a
# tree; and a copy, in one archive, of each file git holds no copy of
# then: each tracked one changed from the index, and each untracked one,
# ignored or not, such as a cache an earlier step made.
_snapshot() {
  _paths > "$_scratch/before" || return 1
  git write-tree > "$_scratch/tree" || return 1
  { git diff --name-only -z && git ls-files --others -z; } \
    > "$_scratch/changed" || return 1
  : > "$_scratch/there" || return 1
  while IFS= read -r -d '' _file; do
    if [ -e "$_file" ] || [ -L "$_file" ]; then
      printf '%s\0' "$_file" >> "$_scratch/there" || return 1
    fi
  done < "$_scratch/changed"
  rm -f -- "$_scratch/kept.tar" || return 1
  if [ -s "$_scratch/there" ]; then
    tar -cf "$_scratch/kept.tar" --null -T "$_scratch/there" || return 1
  fi
}
# Puts the worktree back as _snapshot found it: each path made since goes,
# the index comes back as it was, each tracked file changed since comes
# back from it, and each file _snapshot noted comes back from its archive
# as it was then, or goes if it wasn't there.
_restore() {
  _paths > "$_scratch/after" || return 1
  awk 'NR == FNR { seen[$0] = 1; next } /^\.\// && !($0 in seen)' \
    "$_scratch/before" "$_scratch/after" | tr '\n' '\0' > "$_scratch/new" ||
    return 1
  xargs -0 rm -rf -- < "$_scratch/new" || return 1
  git read-tree "$(cat "$_scratch/tree")" || return 1
  git diff --name-only -z > "$_scratch/now" || return 1
  if [ -s "$_scratch/now" ]; then
    xargs -0 git checkout -- < "$_scratch/now" || return 1
  fi
  xargs -0 rm -rf -- < "$_scratch/changed" || return 1
  if [ -s "$_scratch/kept.tar" ]; then
    tar -xpf "$_scratch/kept.tar" || return 1
  fi
}
# Each failing test the output on its input names, a line each: its own
# file, a tab, its name; ? for a file it doesn't name. A line is dart
# test's, its time first or not, as its expanded and its failures-only
# reporters write them; a batch names each of its files' groups by the
# file's path (tool/test_batches.dart), so a test whose name starts with
# one, in a batch or a run of one file that names none, is that file's.
_failing() {
  awk '
    / \[E\]$/ &&
        match($0, /^([0-9]+:[0-9]+ )?\+[0-9]+( ~[0-9]+)?( -[0-9]+)?: /) {
      rest = substr($0, RLENGTH + 1)
      rest = substr(rest, 1, length(rest) - 4)
      if (rest ~ /^loading [^ ]*_test\.dart$/) {
        file = substr(rest, 9); name = ""
      } else {
        file = "?"; name = rest
        if (match(rest, /^[^ ]*_test\.dart: /)) {
          file = substr(rest, 1, RLENGTH - 2); name = substr(rest, RLENGTH + 1)
        }
        if ((file == "?" || file ~ /(^|\/)\.dart_tool\/test_batches\/[^\/]*$/) &&
            match(name, /^[^ ]*_test\.dart /)) {
          file = substr(name, 1, RLENGTH - 1); name = substr(name, RLENGTH + 1)
        }
      }
      if (!((file "\t" name) in seen)) {
        seen[file "\t" name] = 1
        print file "\t" name
      }
    }
  '
}
# Says each failing test in the output in file $1.
_sayFailing() {
  _failing < "$1" > "$_scratch/failing"
  while IFS="$_tab" read -r _file _name; do
    _mark "failing $_file $_name"
  done < "$_scratch/failing"
}
# Why step $1's tests, which ended with exit $2, don't run again, in _why;
# none for those that do, their files in $_scratch/files.
_rerunnable() {
  _why=
  _sayFailing "$_scratch/out"
  if [ -z "${_reruns[$1]}" ]; then
    _why="its part gives no line to run them again"
  elif [ "$_snapped" != 1 ]; then
    _why="its worktree couldn't be noted as they found it"
  elif [ "$2" -gt 127 ]; then
    _why="they ended with exit $2, as a kill ends them"
  elif [ ! -s "$_scratch/failing" ]; then
    _why="their output names no failing test"
  else
    cut -f1 < "$_scratch/failing" | LC_ALL=C sort -u > "$_scratch/files"
    _count=$(wc -l < "$_scratch/files" | tr -d ' ')
    printf '%s\n' "${_changed[$1]}" > "$_scratch/ours"
    if grep -qx '?' "$_scratch/files"; then
      _why="a failing test's file isn't named"
    elif [ "$_count" -gt "$_most" ]; then
      _why="$_count files failed, more than $_most"
    else
      while IFS= read -r _file; do
        while IFS= read -r _own; do
          [ -n "$_own" ] || continue
          case $_own in "$_file" | */"$_file") _why="its patch changes $_own" ;; esac
          case $_file in */"$_own") _why="its patch changes $_own" ;; esac
        done < "$_scratch/ours"
      done < "$_scratch/files"
    fi
  fi
}
_root=$PWD
for _i in "${!_commands[@]}"; do
  cd "$_root" || exit 70
  _snapped=0
  if [ "${_kinds[$_i]}" = tests ] && [ -n "${_reruns[$_i]}" ]; then
    _snapshot && _snapped=1
  fi
  _mark "step $_i starts ${_parts[$_i]} ${_kinds[$_i]}"
  if [ "${_kinds[$_i]}" = tests ]; then
    /bin/bash -c "${_commands[$_i]}" ruddr-land 2>&1 | tee "$_scratch/out"
    _status=${PIPESTATUS[0]}
  else
    /bin/bash -c "${_commands[$_i]}" ruddr-land
    _status=$?
  fi
  _mark "step $_i exit $_status"
  [ "$_status" = 0 ] && continue
  [ "${_kinds[$_i]}" = tests ] || exit "$_status"
  _rerunnable "$_i" "$_status"
  if [ -z "$_why" ] && ! _restore; then
    _why="its worktree couldn't be put back as they found it"
  fi
  if [ -n "$_why" ]; then
    _mark "no rerun: $_why"
    exit "$_status"
  fi
  _files=()
  while IFS= read -r _file; do
    _files[${#_files[@]}]=$_file
  done < "$_scratch/files"
  _mark "rerun $_i starts ${_files[*]}"
  /bin/bash -c "${_reruns[$_i]}" ruddr-land "${_files[@]}" 2>&1 |
    tee "$_scratch/rerun"
  _status=${PIPESTATUS[0]}
  _mark "rerun $_i exit $_status"
  if [ "$_status" != 0 ]; then
    _sayFailing "$_scratch/rerun"
    exit "$_status"
  fi
done
exit 0
''';

/// A test a check's output named as failing (S469; [landStepsScript]):
/// its own [file], as the output named it, and its [name] within it, none
/// for a file that failed to load.
typedef LandTest = ({String file, String name});

/// A step of a land's check as its log says it ran (S469): of its [part],
/// none for the project's check; its part's [tests], else its check; and
/// its [exit], none for one that didn't end.
typedef LandStepRan = ({String? part, bool tests, int? exit});

/// A rerun of a part's tests as a land's log says it ran (S469): its
/// [step], by its place among the check's steps, and that step's [part];
/// the tests that [failing] first, the [first] run's output, its own
/// [output], and its [exit], none for one that didn't end.
final class LandRerun {
  LandRerun({
    required this.step,
    required this.part,
    required this.failing,
    required this.first,
  });

  final int step;
  final String part;
  final List<LandTest> failing;
  final String first;
  final output = StringBuffer();
  int? exit;

  /// Whether it passed: its tests' first failures were flakes.
  bool get passed => exit == 0;

  /// What [test]'s first run said as it failed (S469), as [failureIn]
  /// reads it; none for a test the first run doesn't name.
  String failureOf(LandTest test) => failureIn(first, test);
}

/// How many of a failing test's lines a flake's record keeps (S469).
const mostFailureLines = 12;

/// What [test] said as it failed in [output], a run's output (S469; the
/// guard's digest): its line; then, for a widget test, the exception block
/// Flutter's test framework writes before that line, from its banner to
/// where it says the stack starts; then the lines after it till the next
/// test's; blank ones and those of a stack left out, [mostFailureLines] at
/// most; none for a test it doesn't name.
String failureIn(String output, LandTest test) {
  final lines = const LineSplitter().convert(output);
  final at = lines.indexWhere(
    (line) =>
        line.endsWith(' [E]') &&
        _reported.hasMatch(line) &&
        line.contains(test.file) &&
        (test.name.isEmpty
            ? line.contains('loading ')
            : line.endsWith(' ${test.name} [E]')),
  );
  if (at < 0) return '';
  // Back to the test's line before its failing one: what it wrote since.
  var from = at;
  while (from > 0 && !_reported.hasMatch(lines[from - 1])) {
    from--;
  }
  final wrote = lines.sublist(from, at);
  final banner = wrote.lastIndexWhere(_exceptionBanner.hasMatch);
  return [
    lines[at],
    if (banner >= 0)
      ...wrote
          .skip(banner + 1)
          .takeWhile((line) => !line.startsWith(_exceptionStack))
          .where((line) => line.trim().isNotEmpty),
    ...lines
        .skip(at + 1)
        .takeWhile((line) => !_reported.hasMatch(line))
        .where((line) => line.trim().isNotEmpty && !_stack.hasMatch(line)),
  ].take(mostFailureLines).join('\n');
}

/// The banner Flutter's test framework writes over a widget test's
/// exception, before its failing line, as the guard's digest reads it.
final _exceptionBanner = RegExp('EXCEPTION CAUGHT BY');

/// How that block says its stack starts, where the digest stops reading it.
const _exceptionStack = 'When the exception was thrown';

/// A test's line of dart test's expanded or failures-only reporter: its
/// time, or not, and its counts.
final _reported = RegExp(r'^(\d+:\d+ )?\+\d+( ~\d+)?( -\d+)?: ');

/// A line of a stack trace, as the guard's digest leaves them out.
final _stack = RegExp(r'^\s*(#\d|package:|dart:|<asynchronous|\(elided)');

/// How a land [key]'s check ran, as its [log] says (S469;
/// [landStepsScript]): its [steps] in turn, the [reruns] of its tests,
/// and why the tests that failed last didn't run again, [noRerun]. A check
/// from before S469, or one whose log is gone, says no step.
final class LandStepsRan {
  LandStepsRan._(this.steps, this.reruns, this.noRerun);

  factory LandStepsRan.read(String log, String key) {
    final mark = landStepsMark(key);
    final steps = <LandStepRan>[];
    final reruns = <LandRerun>[];
    String? noRerun;
    // The output of the tests step that runs, or of its rerun.
    StringBuffer? into;
    var output = StringBuffer();
    // The tests the last tests step that failed named, for its rerun.
    var failing = <LandTest>[];
    // Whether what's said failing now failed again, in a rerun: its
    // findings tell it from its output.
    var rerunning = false;
    for (final line in const LineSplitter().convert(log)) {
      if (!line.startsWith(mark)) {
        into?.writeln(line);
        continue;
      }
      final said = line.substring(mark.length);
      final words = said.split(' ');
      switch (words) {
        case ['step', final _, 'exit', final exit]:
          into = null;
          if (steps.isNotEmpty) {
            final last = steps.removeLast();
            steps.add((
              part: last.part,
              tests: last.tests,
              exit: int.tryParse(exit),
            ));
          }
          failing = [];
          rerunning = false;
        case ['step', final _, 'starts', final part, final kind]:
          final tests = kind == 'tests';
          steps.add((
            part: part == '-' ? null : part,
            tests: tests,
            exit: null,
          ));
          output = StringBuffer();
          into = tests ? output : null;
        case ['failing', final file, ...final name] when !rerunning:
          failing.add((file: file, name: name.join(' ')));
        case ['no', 'rerun:', ...final why]:
          noRerun = why.join(' ');
        case ['rerun', final _, 'exit', final exit]:
          into = null;
          if (reruns.isNotEmpty) reruns.last.exit = int.tryParse(exit);
        case ['rerun', final step, 'starts', ...]:
          final rerun = LandRerun(
            step: int.tryParse(step) ?? -1,
            part: steps.lastOrNull?.part ?? '',
            failing: failing,
            first: output.toString(),
          );
          reruns.add(rerun);
          into = rerun.output;
          rerunning = true;
      }
    }
    return LandStepsRan._(steps, reruns, noRerun);
  }

  final List<LandStepRan> steps;
  final List<LandRerun> reruns;
  final String? noRerun;

  /// The step that failed: the last said, as a step that fails ends the
  /// check, when it ended with an exit not 0, or didn't end, and isn't
  /// tests whose rerun passed, after which the check went on; none for
  /// steps that each passed, or none said.
  LandStepRan? get failed {
    final last = steps.lastOrNull;
    if (last == null || last.exit == 0) return null;
    final on = steps.length - 1;
    if (reruns.any((rerun) => rerun.step == on && rerun.passed)) return null;
    return last;
  }

  /// The rerun of [failed]'s tests, when they ran again and failed again.
  LandRerun? get rerunOfFailed => failed == null
      ? null
      : reruns
            .where((rerun) => rerun.step == steps.length - 1 && !rerun.passed)
            .lastOrNull;
}

/// [lines] without those a land [key]'s check says of its steps (S469),
/// as what failed is told without them.
String withoutStepLines(String lines, String key) {
  final mark = landStepsMark(key);
  return const LineSplitter()
      .convert(lines)
      .where((line) => !line.startsWith(mark))
      .join('\n');
}
