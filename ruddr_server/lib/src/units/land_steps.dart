import 'dart:convert';

import 'land_record.dart';
import 'package:io/io.dart' show shellSplit;

import '../shell_word.dart';
import 'tests_report.dart';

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
// and on its tree, and the check reports once, after it. A part that lists
// its test files stops its tests at their first failure (S487), which runs
// again then: when it fails again, the check ends there, and when it
// passes, the files that didn't pass whole run after it, through its
// rerun line, as one more run of its tests. Each run of a step goes under
// that step's guard, its part's, else the one its check was started with,
// its checker's, else its project's, named for the guard's history by its
// part and its kind (S537), so it's sized from that step's last runs,
// never from the check's as a whole. The script holds its parts' guards
// alone: a land keeps it from one checker to the next, and each runs it
// under its own.
//
// It imports nothing of the protocol's, whose models take a machine of
// GitHub's long to compile: each job there runs its tests through it too
// (S619; tool/ci_tests.dart). What reads a land's place for its steps is
// apart (land_place_steps.dart).

/// A step of a land's check (S469): of its [part], by its name, or the
/// project's, for none; its part's [tests], else its check; its
/// [command], a shell's script; for tests, its part's [rerun] line, none
/// for tests that never run again; its part's [files] line, which prints
/// its test files, a path a line, for tests that stop at their first
/// failure, none for tests that run to their end (S487); the test
/// files of its part that the land's patches add or change, [changed],
/// from the repository's root, whose failures never run again; and its
/// part's [guard] words, its runs' over those its check was started with
/// (S537; [landGuardVariable]), a command handed its log and its command,
/// none for none.
typedef LandStep = ({
  String? part,
  bool tests,
  String command,
  String? rerun,
  String? files,
  List<String> changed,
  String? guard,
});

/// [guard], guard words, run from [checkout], its project's own checkout
/// (L481): their command, the word after their leading assignments, when
/// it's a path from the repository's top, as
/// `.agents/skills/…/guarded-test.sh`, made that path in [checkout], so a
/// check in a land's worktree, on any branch, runs the one guard that
/// keeps one ledger for every run on the machine (S450), never the copy
/// its worktree holds. Every other word stays as written, and words with
/// no such command, as `sh guard.sh`, an absolute path or a command on the
/// `PATH`, or that don't split as a shell splits them, stay whole. None
/// for none.
String? guardFrom(String? guard, String checkout) {
  if (guard == null) return null;
  for (final word in _shellWords.allMatches(guard)) {
    final List<String> split;
    try {
      split = shellSplit(word[0]!);
    } on FormatException {
      return guard;
    }
    if (split.length != 1) return guard;
    final command = split.single;
    if (_assignment.hasMatch(command)) continue;
    if (command.startsWith('/') ||
        command.startsWith('~') ||
        !command.contains('/') ||
        word[0]!.contains(RegExp(r'[$`]'))) {
      return guard;
    }
    final path = command.startsWith('./') ? command.substring(2) : command;
    return guard.replaceRange(
      word.start,
      word.end,
      shellWord('$checkout/$path'),
    );
  }
  return guard;
}

/// A shell's word as written, quotes and escapes kept, up to the blank
/// after it.
final _shellWords = RegExp(
  r'''(?:[^\s'"\\]+|'[^']*'|"(?:[^"\\]|\\.)*"|\\.)+''',
);

/// A shell's assignment word, its name then `=`.
final _assignment = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*=');

/// The variable a check's script is started with that holds the guard
/// words its steps run under when their part names none (S537): its
/// checker's, else its project's, empty for none. The script reads it
/// once and leaves it out of what its steps see, so a land checked in a
/// step's tests never takes it.
const landGuardVariable = 'RUDDR_LAND_GUARD';

/// The variable a check's script is started with that names the file its
/// steps' guards write why into, one line, should one stop its run for
/// this machine's room, its memory, the disk or the drive (L483; the
/// guard's `GUARD_ROOM`): a check here, so one stopped so checks again,
/// never failing its units. The script reads it once and gives it to its
/// steps' guards alone, never to what they run, so a guard in a step's
/// tests never writes it.
const landRoomVariable = 'RUDDR_LAND_ROOM';

/// What the guard's history names step [step]'s runs by (S537; the guard's
/// `GUARD_KEY`): a land's, or with [alone] a nightly's, then its part, `-`
/// for its project's own check, and its kind, as `land app tests`; with
/// [rerun], its tests' runs of a few of their files, through their rerun
/// line, `land app rerun`, so they never size the step's whole run.
String landStepName(LandStep step, {bool alone = false, bool rerun = false}) =>
    '${alone ? 'nightly' : 'land'} ${step.part ?? '-'} '
    '${rerun
        ? 'rerun'
        : step.tests
        ? 'tests'
        : 'check'}';

/// What begins each line a land [key]'s check says of its steps.
String landStepsMark(String key) => 'ruddr-land-$key: ';

/// How many files' failing tests at most run again, in a step: more is no
/// flake's.
const mostRerunFiles = 3;

/// How long tests that stop at their first failure (S487;
/// [LandStep.files]) have, once their output names it, to end on their
/// own, as dart test's `--fail-fast` ends them, its report whole, before
/// the check ends them, as flutter test's goes on compiling the files it
/// hasn't started; in seconds.
const stopGrace = 5;

/// How long a run's output has to reach the check once the run's process
/// group is gone, in seconds (S487): the pipe it wrote holds what it
/// hadn't read yet, which a loaded machine takes a while to pass on, and
/// a process that left the group can still hold it open, which is then
/// ended.
const outputDrain = 30;

/// The script of land [key]'s check that runs [steps] in turn, from the
/// worktree's top, as a shell's script runs, each in a shell of its own
/// with the check's environment (S469). Its first line says them. It
/// says each step as it starts and its exit as it ends; a step that fails
/// ends the check with its exit, unless it's tests that can run again:
///
/// - Their failing tests are read from their output, as dart test's and
///   flutter test's expanded and failures-only reporters write them: each
///   a line that ends ` [E]`, its file and its name, or `loading` and its
///   file, a batch's test by the file its name starts with. A line is read
///   through a leading `[<batch>] `, as tool/ci/app.sh names its batches'
///   lines (S538). Each is said.
/// - They don't run again for a part with no rerun line, for an exit past
///   127, as a kill's, for no failing test named, one whose file isn't, a
///   file of [LandStep.changed], or more than [mostRerunFiles] files: the
///   check ends with the step's exit, saying why.
/// - An exit of 255 is a kill's only when the out-of-memory killer
///   stopped something in the check's cgroup, as the guard counts its
///   oom_kills, from its memory.events ([memoryEvents] when given; none
///   where there's no such file, as on a Mac, where the guard counts none
///   either). Else it's the test runner's own crash, as dart test ends at
///   255 on an error of its own, and they run again as for any failure,
///   when their part lists their files, which tells the ones the crash
///   left unrun (L460). Either is said, a crash with its failing tests'
///   files. A step under a guard ran in a cgroup of its guard's, never
///   the check's, and its guard ends it at 137 on any kill it counts
///   (S398), so its 255 is a crash's (S537).
/// - Else the worktree is put back as the tests found it: what was made
///   in it since goes, its index comes back as it was, its tracked files
///   from it, and the files git held no copy of, those changed from the
///   index and the untracked ones, ignored or not, as the tools' caches,
///   as they were then; and the rerun line runs, given their files, as
///   their output named them. Its exit is said; one that fails ends the
///   check with it, saying what failed again, and one that passes goes on
///   to the step after.
///
/// Tests whose part lists its files ([LandStep.files]) stop at their first
/// failure (S487). Their files line runs first, its paths from the folder
/// it ends in, the part's; one that fails leaves them to run as their
/// line says, and their first failure ends the check, as it says, since
/// nothing tells which of their files ran. Once their output names a failing test, they have [grace]
/// seconds to end, as dart test's `--fail-fast` ends them, and are then
/// ended, their process group sent INT, then TERM, then KILL, [grace]
/// seconds apart while it's there, their exit then 1, as their tests
/// failed; a test their output names as failing once they're being ended
/// failed of it, as flutter test's files still loading do, and runs among
/// the rest of them. Whatever of a run's group outlives it is ended as it
/// ends, so
/// nothing a run leaves holds the check. Each run of them, and of their
/// rerun line, writes dart test's json report at `$RUDDR_TESTS_REPORT`,
/// where the script says, which tells the files that passed whole, and,
/// for a failing test whose file their output doesn't name, its file.
/// Their failures don't run again when their first run's report names a
/// file their files line doesn't list, or counts more than it names and
/// than it lists (its allSuites). Once their rerun passes, the worktree is
/// put back as they found it again, and the files their files line listed
/// that no run of theirs passed whole, nor the rerun's, each path whole,
/// run through their rerun line, said as the rest of them; one that fails
/// runs again as a first failure does, at most [mostRerunFiles] files
/// failing in the step, and one that passes goes on to the step after.
/// A listed file that names the platforms it runs on (`@TestOn`) may go
/// uncounted, as a run on another leaves it out, and a rest of such files
/// alone that runs no test, its exit 79, passes (L439).
/// A TERM, a HUP or an INT the check gets ends their run too.
///
/// Each run of a step, its check, its tests, their rerun and their rest,
/// goes under the step's guard words, its part's ([LandStep.guard]), else
/// those its check was started with ([landGuardVariable]; S537), when
/// there are some, as the guard takes a run: given its log, in the check's
/// own scratch, named by the run and the land, then its command, the
/// step's line in a shell of its own; named for the guard's history by the
/// step, `GUARD_KEY` ([landStepName]), so it's sized from that step's last
/// whole runs, their rerun and their rest by a name of their own, as they
/// run a few of the step's files; its output passed on as it comes,
/// `GUARD_ECHO`, as the check reads it, the guard's own words among it;
/// and the file a stop for this machine's room is said in, `GUARD_ROOM`,
/// as its check was started with it ([landRoomVariable]; L483), which the
/// step's line runs without.
/// The end of tests that stop at their first failure sends its INT to the
/// guard alone, which passes it on to its run, a session of its own, and
/// marks it cut short, so it teaches the step's history nothing; a TERM,
/// _grace seconds after, goes to the guard's process group, as the guard
/// ends its run then. That shell notes its process group first, for a
/// stop (S510) and for what's left of it once it ends. A step with no
/// guard words runs bare, as before.
///
/// A check its stop can end (Landing.start, its [landRunsVariable]) notes
/// each process group it runs in, its own, each run's of tests that stop
/// at their first failure and its output's reader's, and the shell of each
/// run under a guard, as it starts and as it ended (S510): so a stop ends
/// them itself, whatever a guard over them does, and what starts as it's
/// stopped ends at once.
///
/// With [alone], as a project's nightly runs its tests (S473;
/// lands-speed/p5 C), tests run to their end whatever fails, and their
/// reports, never their exits, say whether they passed (the ruling on
/// S473's round 3):
///
/// - Their files line runs first, as for tests that stop at their first
///   failure: the list of their files is made before they start.
/// - Each run of them writes its json report at `$RUDDR_TESTS_REPORT`, as
///   above, and the files it shows passing whole are kept.
/// - Their exit only picks what runs again: when it isn't 0, each failing
///   file runs again by itself, however many failed, the worktree put back
///   before each, its exit said; one past 127, as a kill's, or none that
///   can, runs none, as above, a crash's 255 with no kill counted running
///   them (L460).
/// - Then each file of their list that no run's report shows passing
///   whole is said, failing when their output named a test of it failing,
///   else not run, and how many of the listed passed whole. They passed
///   only when every listed file did, and the check goes on; else it ends
///   with their exit, 1 when that was 0. With no list, as when their files
///   line fails or their part gives none, none passed whole, as it says.
///   One that couldn't start, as its report says (S807; tests_report.dart),
///   is said so, with why, and as neither.
///
/// With [record], as a check GitHub is told of (S885), it writes what ran as
/// its last act, once every step passed ([LandRecord]), and says what it's to
/// run in a line of its own ([landPlanOf]). Each part's files line runs before
/// its tests then, whether or not they run again, and a rerun's files are
/// among the rest of them until a report shows them passing whole.
///
/// It's written for the bash of macOS too, 3.2, as a checker there runs
/// it (S281).
String landStepsScript(
  String key,
  List<LandStep> steps, {
  int grace = stopGrace,
  bool alone = false,
  LandRecordTo? record,
  String? memoryEvents,
}) {
  String words(List<String> each) => each.map(shellWord).join(' ');
  final said = [
    for (final step in steps)
      step.part == null
          ? 'the project\'s check'
          : '${step.part} ${step.tests ? 'tests' : 'check'}',
  ].join(', ');
  return [
    '# ruddr-land: $said',
    if (record != null)
      landPlanLine([
        for (final step in steps)
          (part: step.part, tests: step.tests, lists: step.files != null),
      ]),
    '_key=${shellWord(key)}',
    '_parts=(${words([for (final step in steps) step.part ?? '-'])})',
    '_kinds=(${words([for (final step in steps) step.tests ? 'tests' : 'check'])})',
    '_commands=(${words([for (final step in steps) step.command])})',
    '_reruns=(${words([for (final step in steps) step.rerun ?? ''])})',
    '_lists=(${words([for (final step in steps) step.files ?? ''])})',
    '_changed=(${words([for (final step in steps) step.changed.join('\n')])})',
    '_guards=(${words([for (final step in steps) step.guard ?? ''])})',
    '_names=(${words([for (final step in steps) landStepName(step, alone: alone)])})',
    '_rerunNames=(${words([for (final step in steps) landStepName(step, alone: alone, rerun: true)])})',
    '_most=$mostRerunFiles',
    '_grace=$grace',
    '_alone=${alone ? 1 : 0}',
    '_record=${shellWord(record?.path ?? '')}',
    '_recordOf=${shellWord(record?.of ?? '')}',
    '_elsewhere=(${words(record?.elsewhere ?? const [])})',
    '_drain=$outputDrain',
    '_events=${shellWord(memoryEvents ?? '')}',
    testsReportShell,
    _stepsBody,
  ].join('\n');
}

/// The variables a check its stop can end starts with (S510;
/// Landing.start): the file it notes its process groups in, and the word of
/// its start there. Its steps run without them.
const landRunsVariable = 'RUDDR_LAND_RUNS';
const landStartVariable = 'RUDDR_LAND_START';

/// What [landStepsScript] runs, its steps given before it.
const _stepsBody = r'''
_tab=$(printf '\t')
_mark() { printf 'ruddr-land-%s: %s\n' "$_key" "$*"; }
_scratch=$(mktemp -d "${TMPDIR:-/tmp}/ruddr-land.XXXXXX") || exit 70
trap 'rm -rf -- "$_scratch"' EXIT
_runs=${RUDDR_LAND_RUNS:-}
_start=${RUDDR_LAND_START:-}
# The guard words of the steps whose part names none: its checker's, else
# its project's, as its start gives them (S537).
_landGuard=${RUDDR_LAND_GUARD:-}
# The file its steps' guards say a stop for this machine's room in, none
# for none (L483).
_landRoom=${RUDDR_LAND_ROOM:-}
unset RUDDR_LAND_RUNS RUDDR_LAND_START RUDDR_LAND_GUARD RUDDR_LAND_ROOM
# Says the guard words its steps run under when their part names none, the
# guard's path among them, from its project's checkout (L481).
[ -z "$_landGuard" ] || printf 'ruddr-land guard: %s\n' "$_landGuard"
# Notes the process group process $1 is in, with when its leader started,
# in file $_runs, under the check's start $_start, then fails if a stop came
# since that start (S510): a shell of this check's runs it first for its
# own, and for each job it starts in a group of its own. A stop notes itself
# there before it reads the groups, so each group is one it sees or one
# that sees it. The leader's start is its clock ticks since boot, else, on
# a Mac, its date in UTC (SystemReader.startOf). Nothing with no such file.
_joins='
_noted() {
  [ -n "$_runs" ] || return 0
  _group=$(ps -o pgid= -p "$1" | tr -d " ")
  [ -n "$_group" ] || return 0
  if [ -r "/proc/$_group/stat" ]; then
    _since=$(sed "s/^.*) //" "/proc/$_group/stat" | cut -d " " -f 20)
  else
    _since=$(echo $(LC_ALL=C TZ=UTC ps -o lstart= -p "$_group") | tr " " _)
  fi
  printf "group %s %s %s\\n" "$_start" "$_group" "$_since" >> "$_runs"
  awk -v start="$_start" '"'"'
    $1 == "start" && $2 == start { runs = 1 }
    $1 == "stopped" { runs = 0 }
    END { exit !runs }
  '"'"' "$_runs"
}
'
eval "$_joins"
_noted $$ || exit 143
# What the shell of a step's run does first, given _joins before it (S510,
# S537): notes its process group, which a guard gives a session of its own,
# so a stop ends it whatever the guard does, and says it in the file
# $_innerAt names, for what's left of it once it ends; then drops what was
# the check's and the guard's, so the step's line runs without them.
_lead='
_noted $$ || exit 143
if [ -n "${_innerAt:-}" ]; then
  ps -o pgid= -p $$ | tr -d " " > "$_innerAt"
fi
unset -f _noted
unset _runs _start _group _since _innerAt GUARD_KEY GUARD_ECHO GUARD_ROOM
'
# The words that run line $2 of step $1, given the words after it, into
# _job (S537): a shell of its own, which says _lead first with _leading 1;
# under the step's guard words, its part's, else _landGuard, when there
# are some, always so, the guard given its log in the check's scratch,
# named by the run and the land, the run's name for its history,
# GUARD_KEY, _name as its caller sets it, GUARD_ECHO, to pass the run's
# output on as it comes, and GUARD_ROOM, _landRoom, for a stop for this
# machine's room (L483). Its guard is the job's own process, as bash runs
# a line of one command in its own place, so a stop's INT reaches it.
_jobOf() {
  _g=$1
  _l=$2
  shift 2
  _guard=${_guards[$_g]:-$_landGuard}
  if [ -n "$_guard" ]; then
    _job=(env "_runs=$_runs" "_start=$_start" "_innerAt=$_scratch/inner"
      "GUARD_KEY=$_name" GUARD_ECHO=1 "GUARD_ROOM=$_landRoom"
      /bin/bash -c "$_guard \"\$@\"" ruddr-guard
      "$_scratch/$(printf '%s' "$_name" | tr ' ' -).$_key.log"
      /bin/bash -c "$_joins$_lead$_l" ruddr-land "$@")
  elif [ "$_leading" = 1 ]; then
    _job=(env "_runs=$_runs" "_start=$_start" "_innerAt=$_scratch/inner"
      /bin/bash -c "$_joins$_lead$_l" ruddr-land "$@")
  else
    _job=(/bin/bash -c "$_l" ruddr-land "$@")
  fi
}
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
# reporters write them, read through a leading [<batch>], as
# tool/ci/app.sh names its batches' lines (S538); a batch names each of
# its files' groups by the file's path (tool/test_batches.dart), so a test
# whose name starts with one, in a batch or a run of one file that names
# none, is that file's.
# A test that didn't complete, as dart test's --fail-fast names those
# still running as it stops, didn't fail (S487). A batch that fails to
# load is its files' that the compiler's errors under it name, each a file
# that failed to load (S473); ? when they name none of its files, as when
# lib itself fails.
_failing() {
  awk '
    { sub(/^\[[^] ]+\] /, "") }
    function say(file, name) {
      if (!((file "\t" name) in seen)) {
        seen[file "\t" name] = 1
        print file "\t" name
      }
    }
    function ended() {
      if (batch != "" && !named) say("?", "loading " batch)
      batch = ""; named = 0
    }
    batch != "" && /^  [^ :]*_test\.dart:[0-9]+:[0-9]+: Error: / {
      file = substr($0, 3); sub(/:[0-9]+:[0-9]+: Error: .*$/, "", file)
      say(file, ""); named = 1
      next
    }
    batch != "" && !/^  / { ended() }
    / \[E\]$/ && !/ - did not complete \[E\]$/ &&
        match($0, /^([0-9]+:[0-9]+ )?\+[0-9]+( ~[0-9]+)?( -[0-9]+)?: /) {
      rest = substr($0, RLENGTH + 1)
      rest = substr(rest, 1, length(rest) - 4)
      if (rest ~ /^loading [^ ]*_test\.dart$/) {
        file = substr(rest, 9); name = ""
        if (file ~ /(^|\/)\.dart_tool\/test_batches\/[^\/]*$/) {
          batch = file; named = 0
          next
        }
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
      say(file, name)
    }
    END { ended() }
  '
}
# Says each failing test in the output in file $1, those before
# $_scratch/cut's count of its lines when the run was ended (_watched).
# One whose file the
# output doesn't name, as dart test's run of one file names none, takes
# it from the run's json report: the file of the test of that name that
# failed there, else the one file the report names (S487).
_sayFailing() {
  if [ -s "$_scratch/cut" ]; then
    head -n "$(cat "$_scratch/cut")" "$1" | _failing > "$_scratch/failing"
  else
    _failing < "$1" > "$_scratch/failing"
  fi
  if grep -q "^?$_tab" "$_scratch/failing" && [ -s "$_scratch/report" ]; then
    _reportNamed "$_folder" "$_scratch/report" < "$_scratch/failing" \
      > "$_scratch/named" &&
      mv -f -- "$_scratch/named" "$_scratch/failing"
  fi
  while IFS="$_tab" read -r _file _name; do
    _mark "failing $_file $_name"
  done < "$_scratch/failing"
}
# Passes its input on as it comes, and notes $_scratch/failed once a line
# names a failing test, as _failing reads them, through a leading
# [<batch>] (S487, S538). A failing test
# named once the run is being ended, $_scratch/stopped there, failed of
# that, as flutter test's files still loading fail then: the lines before
# its are noted, their count in $_scratch/cut, as those that tell what
# failed. A file of such a test passed no run whole, so it runs among the
# rest of them.
_watched() {
  awk -v failed="$_scratch/failed" -v stopped="$_scratch/stopped" \
      -v cut="$_scratch/cut" '
    { print; fflush(); line = $0; sub(/^\[[^] ]+\] /, "", line) }
    line ~ / \[E\]$/ && line !~ / - did not complete \[E\]$/ &&
        line ~ /^([0-9]+:[0-9]+ )?\+[0-9]+( ~[0-9]+)?( -[0-9]+)?: / {
      if (!told) {
        printf "" > failed
        close(failed)
        told = 1
      } else if (!cutting) {
        there = (getline mark < stopped) >= 0
        close(stopped)
        if (there) {
          print NR - 1 > cut
          close(cut)
          cutting = 1
        }
      }
    }
  '
}
# Whether process group $1 is still there.
_there() { kill -0 -- "-$1" 2> /dev/null; }
# Waits while process group $1 is there, $2 seconds at most, else
# _grace.
_awhile() {
  _waited=0
  while _there "$1" && [ "$_waited" -lt $((${2:-$_grace} * 10)) ]; do
    sleep 0.1
    _waited=$((_waited + 1))
  done
}
# Ends process group $1, each signal of $2 and after it KILL sent while
# it's still there, _grace seconds apart (S487).
_endGroup() {
  for _signal in $2 KILL; do
    _there "$1" || return 0
    kill "-$_signal" -- "-$1" 2> /dev/null
    _awhile "$1"
  done
  return 0
}
# Whether run $1 is over: its line ended, as _run notes in $_scratch/ran,
# or its process group is gone.
_over() { [ -e "$_scratch/ran" ] || ! _there "$1"; }
# Ends run $1's process group once $_scratch/failed is there, _grace
# seconds after unless it was over by then, noting so in $_scratch/stopped:
# an INT first, as dart test's ends its tests then and writes its report
# whole, then a TERM, then a KILL, while it's there (S487). A run under a
# guard, _guard, takes that INT in its guard alone, process $1, which
# passes it on to its run, cut short; then its group the TERM, _grace
# seconds after, while it's there, as the guard ends its run then (S537).
# It ends by itself once the run is over, looking each tenth of a
# second: nothing signals it, as a subshell just forked still runs the
# check's own traps on a signal, its EXIT trap taking the check's scratch
# with it (L438).
_ender() {
  while [ ! -e "$_scratch/failed" ]; do
    _over "$1" && return 0
    sleep 0.1
  done
  _looked=0
  while ! _over "$1" && [ "$_looked" -lt $((_grace * 10)) ]; do
    sleep 0.1
    _looked=$((_looked + 1))
  done
  _over "$1" && return 0
  : > "$_scratch/stopped"
  if [ -n "$_guard" ]; then
    kill -INT "$1" 2> /dev/null
    _awhile "$1"
    _endGroup "$1" TERM
  else
    _endGroup "$1" 'INT TERM'
  fi
}
# Ends the run going, when one is, as the check is ended (S487).
_endRun() {
  if [ -n "$_pid" ]; then
    kill -TERM -- "-$_pid" 2> /dev/null
  fi
  return 0
}
# Runs line $1 of step _i, given the words after it, under the step's
# guard when it has one (_jobOf), its output to the check's and to file
# $_out, its exit in _status. Its report goes to $RUDDR_TESTS_REPORT,
# and the files it shows passing whole join $_scratch/done (S487, S473),
# and what each of its files ran, $_scratch/counts (S885).
# With _stop, it runs in a process group of its own, ended once its output
# names a failing test (_watched, _ender), its exit then 1. Once its line
# ends, noted in $_scratch/ran, it waits for _ender to see so, and
# whatever of its group outlives it is ended, and of the session its guard
# gave it, and its output's reader
# _drain seconds on, should one that left its group hold the output open:
# nothing of a run holds the check past it.
_run() {
  _line=$1
  shift
  RUDDR_TESTS_REPORT=$_scratch/report
  export RUDDR_TESTS_REPORT
  rm -f -- "$RUDDR_TESTS_REPORT" "$_scratch/failed" "$_scratch/stopped" \
    "$_scratch/cut" "$_scratch/pipe" "$_scratch/ran" "$_scratch/inner"
  if [ "$_stop" != 1 ]; then
    _leading=0
    _jobOf "$_i" "$_line" "$@"
    "${_job[@]}" 2>&1 | tee "$_out"
    _status=${PIPESTATUS[0]}
    _reportCounts=$_scratch/counts \
      _reportPassedWhole "$_folder" "$RUDDR_TESTS_REPORT" >> "$_scratch/done"
    _reportUnstarted "$_folder" "$RUDDR_TESTS_REPORT" >> "$_scratch/unstarted"
    _reportChanged "$_folder" "$RUDDR_TESTS_REPORT" >> "$_scratch/changed"
    return 0
  fi
  mkfifo "$_scratch/pipe" || exit 70
  # A stop's TERM till its output's reader is noted waits for the note to
  # see the stop (S510): ended then, this shell would leave the reader, in
  # a group no stop knows of yet, and its run's open of the pipe, to run
  # on.
  _term=
  trap '_term=1' TERM
  _leading=1
  _jobOf "$_i" "$_line" "$@"
  set -m
  "${_job[@]}" < /dev/null > "$_scratch/pipe" 2>&1 &
  _pid=$!
  { _watched < "$_scratch/pipe" | tee "$_out"; } &
  _reader=$!
  set +m
  # Its output's reader writes the check's log: a stop ends it too. Its
  # run's shell notes its own group (_lead), and a stop's TERM to this one
  # ends a guard still waiting for room (_endRun).
  _noted "$_reader"
  _seen=$?
  trap - TERM
  if [ "$_seen" != 0 ] || [ -n "$_term" ]; then
    _endGroup "$_pid" TERM
    _endGroup "$_reader" ''
    exit 143
  fi
  _ender "$_pid" &
  _ending=$!
  wait "$_pid"
  _status=$?
  : > "$_scratch/ran"
  wait "$_ending" 2> /dev/null
  _endGroup "$_pid" TERM
  # And what's left in the session a guard gave its run, should the guard
  # have left it (S537).
  _inner=$(cat "$_scratch/inner" 2> /dev/null)
  if [ -n "$_inner" ] && [ "$_inner" != "$_pid" ]; then
    _endGroup "$_inner" TERM
  fi
  if [ -n "$_runs" ]; then
    echo "ended $_start $_pid" >> "$_runs"
  fi
  _pid=
  _awhile "$_reader" "$_drain"
  _endGroup "$_reader" ''
  wait "$_reader" 2> /dev/null
  if [ -n "$_runs" ]; then
    echo "ended $_start $_reader" >> "$_runs"
  fi
  if [ -e "$_scratch/stopped" ]; then
    _status=1
  fi
  _reportCounts=$_scratch/counts \
    _reportPassedWhole "$_folder" "$RUDDR_TESTS_REPORT" >> "$_scratch/done"
  return 0
}
# Runs step $1's files line, the paths it prints into $_scratch/all, and
# the folder it ends in into _folder (S487): the folder its paths are
# from, as are its tests' json paths, theirs or made so. Fails, its exit
# in _listed, when the line does, or ends before it says its folder.
_list() {
  rm -f -- "$_scratch/folder"
  _folderAt=$_scratch/folder /bin/bash -c "${_lists[$1]}"'
_listed=$?
printf "%s\n" "$PWD" > "$_folderAt"
exit "$_listed"' ruddr-land > "$_scratch/all"
  _listed=$?
  [ "$_listed" = 0 ] || return 1
  [ -s "$_scratch/folder" ] || { _listed=70; return 1; }
  _folder=$(cat "$_scratch/folder")
}
# The files of $_scratch/all, a line each, that $_scratch/done doesn't
# hold, each path whole as rel says it (S487), into $_scratch/rest.
_rest() {
  awk -v folder="$_folder" "$_reportAwk"'
    FILENAME == ARGV[1] { if ($0 != "") passed[rel($0)] = 1; next }
    {
      file = rel($0)
      if (file != "" && !(file in passed)) print file
    }
  ' "$_scratch/done" "$_scratch/all" > "$_scratch/rest"
}
# The kills of the out-of-memory killer the check's cgroup counted so far,
# as the guard counts its oom_kills (L460): from the memory.events of
# _events when given, else of the cgroup this shell is in, as /proc says
# it; 0 with no such file to read, as on a Mac.
_kills() {
  _at=$_events
  if [ -z "$_at" ] && [ -r "/proc/$$/cgroup" ]; then
    _at=/sys/fs/cgroup$(sed -n 's/^0:://p' "/proc/$$/cgroup")/memory.events
  fi
  if [ -n "$_at" ] && [ -r "$_at" ]; then
    awk '$1 == "oom_kill" { n = $2 } END { print n + 0 }' "$_at"
  else
    echo 0
  fi
}
# Says how step $1's tests, which ended with exit 255, ended (L460): on a
# kill, when the check's cgroup counted one (_kills), _killed their count;
# else on the test runner's own crash, as dart test ends at 255 on an
# error of its own, in the files of the failing tests $_scratch/failing
# names, _crashed then 1. A step under a guard (_jobOf) ran in a cgroup of
# its guard's, not this shell's, and its guard ends it at 137 on any kill
# it counts (S398; S537): its 255 is a crash's.
_ended255() {
  _killed=0
  [ -n "${_guards[$1]:-$_landGuard}" ] || _killed=$(_kills)
  if [ "$_killed" -gt 0 ]; then
    _mark "killed $1: exit 255, after kills of the out-of-memory killer: $_killed counted"
    return 0
  fi
  _crashed=1
  _in=$(cut -f1 < "$_scratch/failing" | LC_ALL=C sort -u | paste -s -d ' ' -)
  _mark "crashed $1: exit 255, with no kill counted, the test runner's own crash, in ${_in:-no file its output names}"
}
# Why step $1's tests, which ended with exit $2, don't run again, in _why;
# none for those that do, their files in $_scratch/files. _tried files of
# the step ran again before. Tests that stopped at their first failure
# don't when their first run's report, in $_scratch/first, shows that
# their files line doesn't list all their files (S487;
# _reportListWhole), nor those whose files line failed (_unlisted), as
# nothing tells which of their files ran. An exit of 255 is a kill's only
# when a kill was counted (_ended255); else they run again as for any
# failure, but only when their files line listed them, which tells the
# files the crash left unrun.
_rerunnable() {
  _why=
  _sayFailing "$_scratch/out"
  _crashed=0
  _killed=0
  [ "$2" = 255 ] && _ended255 "$1"
  if [ -z "${_reruns[$1]}" ]; then
    _why="its part gives no line to run them again"
  elif [ "$_snapped" != 1 ]; then
    _why="its worktree couldn't be noted as they found it"
  elif [ "$_killed" -gt 0 ]; then
    _why="they ended with exit $2 after kills of the out-of-memory killer, $_killed counted, as a kill ends them"
  elif [ "$2" -gt 127 ] && [ "$_crashed" != 1 ]; then
    _why="they ended with exit $2, as a kill ends them"
  elif [ "$_crashed" = 1 ] && [ "$_listing" != 1 ]; then
    _why="they ended with exit 255, the test runner's own crash, and no files line tells which of their files ran"
  elif [ ! -s "$_scratch/failing" ]; then
    _why="their output names no failing test"
  elif [ -n "$_unlisted" ]; then
    _why=$_unlisted
  elif [ "$_stop" = 1 ] && [ "$_tried" = 0 ] &&
      _why=$(_reportListWhole "$_folder" "$_scratch/all" "$_scratch/first") &&
      [ -n "$_why" ]; then
    _why="their files line doesn't list all their files: $_why"
  else
    _why=
    cut -f1 < "$_scratch/failing" | LC_ALL=C sort -u > "$_scratch/files"
    _count=$(($(wc -l < "$_scratch/files" | tr -d ' ') + _tried))
    printf '%s\n' "${_changed[$1]}" > "$_scratch/ours"
    if grep -qx '?' "$_scratch/files"; then
      _why="a failing test's file isn't named"
    elif [ "$_alone" != 1 ] && [ "$_count" -gt "$_most" ]; then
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
# Runs a nightly's tests step $1 on, which ended with exit $2 (S473): when
# that isn't 0, each of its failing files again by itself, the worktree
# put back before each, the files' list on its own descriptor, as a rerun
# may read its input; then says how whole its list passed (_whole), and
# fails unless it all did.
_aloneTests() {
  : > "$_scratch/reruns"
  if [ "$2" != 0 ]; then
    _rerunnable "$1" "$2"
    if [ -n "$_why" ]; then
      _mark "no rerun: $_why"
    else
      while IFS= read -r _file <&3; do
        if ! _restore; then
          _mark "no rerun: its worktree couldn't be put back as they found it"
          break
        fi
        _mark "rerun $1 starts $_file"
        _out=$_scratch/rerun
        _name=${_rerunNames[$1]}
        _run "${_reruns[$1]}" "$_file" < /dev/null
        _mark "rerun $1 exit $_status"
        cat -- "$_scratch/rerun" >> "$_scratch/reruns"
        [ "$_status" = 0 ] || _sayFailing "$_scratch/rerun"
      done 3< "$_scratch/files"
    fi
  fi
  # What their reports said changed and fails nothing (S917), once where a
  # rerun said it again.
  awk '!said[$0]++' "$_scratch/changed" > "$_scratch/changes"
  while IFS="$_tab" read -r _file _what; do
    _mark "changed $_file $_what"
  done < "$_scratch/changes"
  _whole
}
# Says each file of $_scratch/all, the step's list, that no run's report
# showed passing whole ($_scratch/done): failing, when its first run's or
# a rerun's output named a test of it failing; else as one that couldn't
# start, and why, when a report said so ($_scratch/unstarted; S807); else
# not run; then how many of the listed passed whole (S473). Fails unless every listed file did,
# and with no list, as its files line failed or its part gives none.
_whole() {
  if [ "$_listing" != 1 ]; then
    _mark "not whole: ${_unlisted:-their part lists no files}"
    return 1
  fi
  { _failing < "$_scratch/out" && _failing < "$_scratch/reruns"; } |
    cut -f1 > "$_scratch/named"
  awk -v folder="$_folder" "$_reportAwk"'
    FILENAME == ARGV[1] { if ($0 != "") passed[rel($0)] = 1; next }
    FILENAME == ARGV[2] { if ($0 != "") named[rel($0)] = 1; next }
    FILENAME == ARGV[3] {
      at = index($0, "\t")
      why[substr($0, 1, at - 1)] = substr($0, at + 1)
      next
    }
    {
      file = rel($0)
      if (file == "" || (file in listed)) next
      listed[file] = 1
      total++
      if (file in passed) { whole++; next }
      if (file in named) print "failing\t" file
      else if (file in why) print "unstarted\t" file "\t" why[file]
      else print "not run\t" file
    }
    END { print "whole\t" whole + 0 "\t" total + 0 }
  ' "$_scratch/done" "$_scratch/named" "$_scratch/unstarted" "$_scratch/all" \
    > "$_scratch/whole"
  _missing=0
  _of=0
  while IFS="$_tab" read -r _how _file _count; do
    if [ "$_how" = whole ]; then
      _mark "whole $_file of $_count"
      _of=$_count
    elif [ "$_how" = unstarted ]; then
      _mark "unstarted $_file $_count"
      _missing=1
    else
      _mark "not whole $_file $_how"
      _missing=1
    fi
  done < "$_scratch/whole"
  [ "$_missing" = 0 ] && [ "$_of" -gt 0 ]
}
# Adds what step $1 ran to the record, once it passed (S885; land_record.dart):
# nothing with none to write. For tests, each file their files line gave,
# those a report shows passing whole and those that run elsewhere alone,
# as the server said (_elsewhere), or why no list tells them; then how many
# tests were green, red and skipped, by each file's one report that stands:
# its last that shows it whole, else its last.
_recorded() {
  [ -n "$_record" ] || return 0
  {
    printf 'part %s %s\n' "${_kinds[$1]}" "${_parts[$1]}"
    [ "${_kinds[$1]}" = tests ] || return 0
    if [ "$_listing" = 1 ]; then
      printf 'in %s\n' "$_folder"
    else
      : > "$_scratch/all"
      printf 'unlisted %s\n' "$_unlisted"
    fi
    for _each in "${_elsewhere[@]}"; do
      printf '%s/%s\n' "$_root" "$_each"
    done > "$_scratch/elsewhere"
    awk -v folder="$_folder" -v listing="$_listing" "$_reportAwk"'
      FILENAME == ARGV[1] { apart[$0] = 1; next }
      FILENAME == ARGV[2] {
        split($0, at, "\t")
        file = substr($0, length(at[1] at[2] at[3] at[4]) + 5)
        if (at[1] != 1 && (file in whole)) next
        if (at[1] == 1) whole[file] = 1
        green[file] = at[2]; red[file] = at[3]; skipped[file] = at[4]
        next
      }
      {
        file = rel($0)
        if (file == "" || (file in given)) next
        given[file] = 1
        print "given " file
        if (file in whole) print "ended " file
        else if ((folder "/" file) in apart) print "elsewhere " file
      }
      END {
        for (file in green) {
          if (listing == 1 && !(file in given)) continue
          g += green[file]; r += red[file]; s += skipped[file]
        }
        print "tests " g + 0 " " r + 0 " " s + 0
      }
    ' "$_scratch/elsewhere" "$_scratch/counts" "$_scratch/all"
  } >> "$_scratch/record"
}
_root=$PWD
_pid=
trap '_endRun; exit 129' HUP
trap '_endRun; exit 130' INT
trap '_endRun; exit 143' TERM
: > "$_scratch/record"
for _i in "${!_commands[@]}"; do
  cd "$_root" || exit 70
  _snapped=0
  _stop=0
  _folder=
  _unlisted=
  _listing=0
  if [ "${_kinds[$_i]}" = tests ] &&
      { [ -n "${_reruns[$_i]}" ] || [ "$_alone" = 1 ] || [ -n "$_record" ]; }; then
    if [ -n "${_lists[$_i]}" ]; then
      if _list "$_i"; then
        _listing=1
      else
        _unlisted="their files line failed with exit $_listed"
        [ "$_alone" = 1 ] || _mark "no stop: $_unlisted"
      fi
    fi
    if [ -n "${_reruns[$_i]}" ] || [ "$_alone" = 1 ]; then
      _snapshot && _snapped=1
      if [ "$_snapped" = 1 ] && [ "$_listing" = 1 ] && [ "$_alone" != 1 ]; then
        _stop=1
      fi
    fi
  fi
  _mark "step $_i starts ${_parts[$_i]} ${_kinds[$_i]}"
  if [ "${_kinds[$_i]}" = tests ]; then
    : > "$_scratch/done"
    : > "$_scratch/counts"
    : > "$_scratch/unstarted"
    : > "$_scratch/changed"
    _out=$_scratch/out
    _name=${_names[$_i]}
    _run "${_commands[$_i]}"
    if [ -e "$_scratch/report" ]; then
      cp -- "$_scratch/report" "$_scratch/first"
    else
      : > "$_scratch/first"
    fi
  else
    _leading=0
    _name=${_names[$_i]}
    _jobOf "$_i" "${_commands[$_i]}"
    "${_job[@]}"
    _status=$?
  fi
  _mark "step $_i exit $_status"
  [ "$_status" = 0 ] && _recorded "$_i"
  if [ "$_alone" = 1 ] && [ "${_kinds[$_i]}" = tests ]; then
    _ended=$_status
    _aloneTests "$_i" "$_ended" && continue
    [ "$_ended" = 0 ] && exit 1
    exit "$_ended"
  fi
  [ "$_status" = 0 ] && continue
  [ "${_kinds[$_i]}" = tests ] || exit "$_status"
  _tried=0
  while :; do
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
    _tried=$((_tried + ${#_files[@]}))
    _mark "rerun $_i starts ${_files[*]}"
    _out=$_scratch/rerun
    _name=${_rerunNames[$_i]}
    _run "${_reruns[$_i]}" "${_files[@]}"
    _mark "rerun $_i exit $_status"
    if [ "$_status" != 0 ]; then
      _sayFailing "$_scratch/rerun"
      [ "$_status" = 255 ] && _ended255 "$_i"
      exit "$_status"
    fi
    if [ "$_stop" != 1 ]; then
      _recorded "$_i"
      break
    fi
    # The rest of them: the files their files line listed that no run of
    # theirs passed whole (S487); with a record to write, by their reports
    # alone, so one its rerun left out is among them (S885).
    [ -n "$_record" ] || printf '%s\n' "${_files[@]}" >> "$_scratch/done"
    if ! _restore; then
      _mark "no rest: the worktree couldn't be put back as they found it"
      exit 70
    fi
    _rest
    if [ ! -s "$_scratch/rest" ]; then
      _recorded "$_i"
      break
    fi
    _left=()
    while IFS= read -r _file; do
      _left[${#_left[@]}]=$_file
    done < "$_scratch/rest"
    _mark "rest $_i starts ${#_left[@]} files"
    _out=$_scratch/out
    _name=${_rerunNames[$_i]}
    _run "${_reruns[$_i]}" "${_left[@]}"
    # No test ran, as dart test's and flutter test's exit 79 says, of
    # files that each name the platforms they run on: none is this one's,
    # and they pass, as in their first run (L439).
    if [ "$_status" = 79 ] && _reportPlatformed "$_folder" "${_left[@]}"; then
      _mark "rest $_i ran no test, each of its files for another platform"
      _status=0
    fi
    _mark "rest $_i exit $_status"
    if [ "$_status" = 0 ]; then
      _recorded "$_i"
      break
    fi
  done
done
# The record, put in place whole, is its last act: a check that ends before
# leaves none, and one that can't write it neither.
if [ -n "$_record" ]; then
  {
    printf 'ruddr-land-record 1\nof %s\n' "$_recordOf"
    cat -- "$_scratch/record"
    echo end
  } > "$_record.new" && mv -f -- "$_record.new" "$_record"
fi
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
/// the [files] it ran, the tests of them that [failing] first, the
/// [first] run's output, its own [output], the tests it said failing
/// [again] (S473), and its [exit], none for one that didn't end.
final class LandRerun {
  LandRerun({
    required this.step,
    required this.part,
    required this.files,
    required this.failing,
    required this.first,
  });

  final int step;
  final String part;
  final List<String> files;
  final List<LandTest> failing;
  final String first;
  final output = StringBuffer();
  final again = <LandTest>[];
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
/// most; none for a test it doesn't name. A line is read through a leading
/// `[<batch>] `, as tool/ci/app.sh names its batches' lines, and only the
/// failing line's batch's are read, as the batches' lines come between
/// each other's (S538). A line of a run of one file, which names none, is
/// its test's when it says its name alone (S619). With [whole], its stack and its blank lines too, and
/// however many lines it wrote, as a job on GitHub says it (S619).
String failureIn(String output, LandTest test, {bool whole = false}) {
  bool fails(String line) =>
      line.endsWith(' [E]') &&
      _reported.hasMatch(line) &&
      (test.name.isNotEmpty &&
              line.replaceFirst(_reported, '') == '${test.name} [E]' ||
          line.contains(test.file) &&
              (test.name.isEmpty
                  ? line.contains('loading ')
                  : line.endsWith(' ${test.name} [E]')));
  final said = [
    for (final line in const LineSplitter().convert(output))
      (
        batch: _batched.firstMatch(line)?[1],
        line: line.replaceFirst(_batched, ''),
      ),
  ];
  final failed = said.where((each) => fails(each.line)).firstOrNull;
  if (failed == null) return '';
  final lines = [
    for (final each in said)
      if (each.batch == failed.batch) each.line,
  ];
  final at = lines.indexWhere(fails);
  // Back to the test's line before its failing one: what it wrote since.
  var from = at;
  while (from > 0 && !_reported.hasMatch(lines[from - 1])) {
    from--;
  }
  final wrote = lines.sublist(from, at);
  final banner = wrote.lastIndexWhere(_exceptionBanner.hasMatch);
  if (whole) {
    return [
      lines[at],
      if (banner >= 0) ...wrote.skip(banner),
      ...lines.skip(at + 1).takeWhile((line) => !_reported.hasMatch(line)),
    ].join('\n').trimRight();
  }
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

/// The name of the batch a line came from, as tool/ci/app.sh puts it
/// before each line, `[batch_007] `, as [landStepsScript] reads it too.
final _batched = RegExp(r'^\[([^\] ]+)\] ');

/// A line of a stack trace, as the guard's digest leaves them out.
final _stack = RegExp(r'^\s*(#\d|package:|dart:|<asynchronous|\(elided)');

/// How a land [key]'s check ran, as its [log] says (S469;
/// [landStepsScript]): its [steps] in turn, the [reruns] of its tests,
/// the tests its last tests step that failed named [failing] (S473), why
/// they didn't run again, [noRerun], and why the rest of tests that
/// stopped at their first failure couldn't run once their rerun passed,
/// [noRest] (S487). Tests run alone, as a nightly's (S473), say how
/// [whole] their list passed, each listed file that didn't, [notWhole],
/// each that couldn't start, [unstarted] (S807), and, with no list, why,
/// [noList], and what their reports say [changed] that fails nothing (S917).
/// A check from before S469, or one whose log is gone, says no step.
final class LandStepsRan {
  LandStepsRan._(
    this.steps,
    this.reruns,
    this.failing,
    this.noRerun,
    this.noRest,
    this.whole,
    this.notWhole,
    this.unstarted,
    this.changed,
    this.noList,
  );

  factory LandStepsRan.read(String log, String key) {
    final mark = landStepsMark(key);
    final steps = <LandStepRan>[];
    final reruns = <LandRerun>[];
    String? noRerun;
    String? noRest;
    ({int passed, int listed})? whole;
    final notWhole = <({String file, bool failing})>[];
    final unstarted = <({String file, String why})>[];
    final changed = <({String file, String what})>[];
    String? noList;
    // The output of the tests step that runs, of the rest of its tests,
    // or of its rerun.
    StringBuffer? into;
    var output = StringBuffer();
    // The tests the last run of a tests step that failed named, for its
    // rerun.
    var failing = <LandTest>[];
    // Whether what's said failing now failed again, in a rerun: its
    // findings tell it from its output.
    var rerunning = false;
    // The last step, as it ended so far: a rerun that passes, or the
    // rest of its tests, says how it ends (S487).
    void ends(int? exit) {
      if (steps.isEmpty) return;
      final last = steps.removeLast();
      steps.add((part: last.part, tests: last.tests, exit: exit));
    }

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
          ends(int.tryParse(exit));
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
        case ['failing', final file, ...final name] when reruns.isNotEmpty:
          reruns.last.again.add((file: file, name: name.join(' ')));
        case ['no', 'rerun:', ...final why]:
          noRerun = why.join(' ');
        case ['no', 'rest:', ...final why]:
          noRest = why.join(' ');
          ends(null);
        case ['rerun', final _, 'exit', final exit]:
          into = null;
          final code = int.tryParse(exit);
          if (reruns.isNotEmpty) reruns.last.exit = code;
          // Tests whose rerun passed passed, unless the rest of them fail.
          if (code == 0) ends(0);
        case ['rerun', final step, 'starts', ...final files]:
          final rerun = LandRerun(
            step: int.tryParse(step) ?? -1,
            part: steps.lastOrNull?.part ?? '',
            files: files,
            // Its own files', as a nightly runs each by itself (S473); all
            // of them, a land's.
            failing: [
              for (final test in failing)
                if (files.contains(test.file)) test,
            ],
            first: output.toString(),
          );
          reruns.add(rerun);
          into = rerun.output;
          rerunning = true;
        case ['rest', final _, 'starts', ...]:
          output = StringBuffer();
          into = output;
          failing = [];
          rerunning = false;
        case ['rest', final _, 'exit', final exit]:
          into = null;
          ends(int.tryParse(exit));
        case ['whole', final passed, 'of', final listed]:
          whole = (
            passed: int.tryParse(passed) ?? 0,
            listed: int.tryParse(listed) ?? 0,
          );
        case ['not', 'whole:', ...final why]:
          noList = why.join(' ');
        case ['not', 'whole', final file, ...final how]:
          notWhole.add((file: file, failing: how.join(' ') == 'failing'));
        case ['unstarted', final file, ...final why]:
          unstarted.add((file: file, why: why.join(' ')));
        case ['changed', final file, ...final what]:
          changed.add((file: file, what: what.join(' ')));
      }
    }
    return LandStepsRan._(
      steps,
      reruns,
      failing,
      noRerun,
      noRest,
      whole,
      notWhole,
      unstarted,
      changed,
      noList,
    );
  }

  final List<LandStepRan> steps;
  final List<LandRerun> reruns;
  final List<LandTest> failing;
  final String? noRerun;
  final String? noRest;
  final ({int passed, int listed})? whole;
  final List<({String file, bool failing})> notWhole;

  /// The listed files that couldn't start, each with why, as GitHub refusing
  /// its machines (S807): nothing is known of them, so none is in [notWhole].
  final List<({String file, String why})> unstarted;

  /// What a listed file's report says changed and fails nothing, as an agent's
  /// new version that a live run met (S917).
  final List<({String file, String what})> changed;
  final String? noList;

  /// The tests that failed it, as its last run of them named them: those that
  /// failed again, else those that never ran again (S885); none for a step
  /// that failed on something else.
  List<LandTest> get failedTests => switch (rerunOfFailed) {
    final rerun? => rerun.again,
    null => failed == null ? const [] : failing,
  };

  /// Whether tests run alone passed whole (S473; the ruling on S473's
  /// round 3): their list held files, and each passed whole in a report
  /// of their run or of its own rerun. A check that said no such count,
  /// as one that ended before it, didn't.
  bool get passedWhole => switch (whole) {
    (:final passed, :final listed) =>
      listed > 0 && passed == listed && notWhole.isEmpty,
    null => false,
  };

  /// Whether what kept tests run alone from passing whole is only that some
  /// couldn't start (S807): every other listed file passed whole.
  bool get unstartedAlone => switch (whole) {
    (:final passed, :final listed) =>
      unstarted.isNotEmpty && passed + unstarted.length == listed,
    null => false,
  };

  /// The step that failed: the last said, as a step that fails ends the
  /// check, when it ended with an exit not 0, or didn't end, its tests'
  /// rerun that passed and the rest of them after it ending it as they
  /// did; none for steps that each passed, or none said.
  LandStepRan? get failed {
    final last = steps.lastOrNull;
    if (last == null || last.exit == 0) return null;
    return last;
  }

  /// What a check that ended with [exit] says of it (S469; SPEC §19, *A
  /// check that fails on tests alone*): the step that failed, the
  /// project's check, said as [project], or a part's check or tests, by
  /// its name, with its exit; for tests, why they didn't run again, or
  /// that they failed again, with their rerun's exit, or, once their rerun
  /// passed, why the rest of them couldn't run (S487). One that says no
  /// step failed, as a check from before S469, says its check failed with
  /// [exit].
  String failedWords(int exit, {String project = 'the project\'s check'}) {
    final failed = this.failed;
    if (failed == null) return 'its check failed with exit $exit';
    final step = _named(failed, project);
    if (failed.tests && noRest != null) {
      return '$step ran again in their company and passed, but the rest of '
          'them couldn\'t run: $noRest';
    }
    final words = '$step failed with exit ${failed.exit ?? exit}';
    if (rerunOfFailed case final rerun?) {
      return '$words, and again as they ran once more in their company, '
          'with exit ${rerun.exit ?? exit}';
    }
    if (failed.tests && noRerun != null) {
      return '$words, not run again: $noRerun';
    }
    return words;
  }

  /// The step the check started last, as [failedWords] names it: the one it's
  /// at while it runs (S905); null for a check that started none.
  String? lastWords({String project = 'the project\'s check'}) =>
      switch (steps.lastOrNull) {
        null => null,
        final step => _named(step, project),
      };

  static String _named(LandStepRan step, String project) => switch (step.part) {
    null => project,
    final part => 'the $part part\'s ${step.tests ? 'tests' : 'check'}',
  };

  /// The rerun of [failed]'s tests, when they ran again and failed again:
  /// the last of its step's, as one that fails ends the check.
  LandRerun? get rerunOfFailed {
    if (failed == null) return null;
    final last = reruns
        .where((rerun) => rerun.step == steps.length - 1)
        .lastOrNull;
    return last == null || last.passed ? null : last;
  }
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
