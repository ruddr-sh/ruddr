#!/usr/bin/env bash
# Runs a test command with a run-scoped TMPDIR, inside a cgroup that caps its memory and CPUs, as soon as the machine
# has the memory, CPUs and disk for it.
# On a Mac (S281), by uname, what Linux reads from /proc, systemd and util-linux comes from the Mac's own tools, on the
# bash it ships, 3.2: free memory as Activity Monitor counts it (vm_stat, hw.memsize), idle CPUs from iostat, the load
# from sysctl, flock and setsid through perl. With no cgroup there, the run is niced to 10, its memory is what its
# process group holds (ps), and it is killed once that passes its cap, as well as when free memory falls under
# MIN_AVAILABLE_MB, so the Mac's own use comes first; its CPU cap is noted, never enforced; the drive floor is WSL's.
# Everything else, its settings, profiles, history, ledger, summary and digest, is the same on both.
# Usage: guarded-test.sh <log-file> <command...>
#   A run that is `flutter test` itself writes no kernel to the disk after its tree's first; one in a script writes the
#   app's 150 MB each time (S760).
# One guard for the machine (L526): a copy started from a worktree hands its run, its words, its environment and its
# folder as they were, over to the copy at the same path in its repository's main checkout, the one git's common
# directory sits in, before it reads or writes anything, so every run on the machine waits in one line by one set of
# rules, whatever its tree's base. It runs itself where that checkout has no copy, where it is that checkout's own,
# as on GitHub's runners and in a clone, and with GUARD_OWN_COPY=1.
# A run starts without GIT_DIR, GIT_WORK_TREE and GIT_INDEX_FILE (L526): set by another repository's tool, they made
# Flutter read its own version through them, from a repository not its own, and every `pub get` on the machine failed
# (23 December, 04:10). The guard says on its standard error which of them it unset.
# Env: GUARD_PROFILE (default suite) - the run's hard caps, a cgroup with no swap:
#        small  6G,  4 CPUs - a few test files at -j 4 or less;
#        suite  13G, 8 CPUs - the Flutter suite at -j 8, with the 1 GB its temporary files hold in memory at once;
#        server 16G, 8 CPUs - the server suite.
#      MAX_MEMORY (e.g. 8G or 512M), MAX_CPUS - override the profile's caps.
#      MIN_AVAILABLE_MB (default 6144) - the free memory the machine always keeps. When MemAvailable drops below it, the
#        run that started last of those of the lowest GUARD_CPU_WEIGHT is killed, and the next one only while it's still
#        short (S801).
#      MIN_DISK_MB (default 10240) - the disk room the machine always keeps. A run is killed when the room drops below
#        it.
#      MAX_QUIET_SECONDS (default 900) - a run whose log gets nothing for this long is killed: a test spinning in a
#        loop never yields to its own timeout (2026-11-15: four flutter_testers spun a core each for four hours). 0 never.
#      SAMPLE_SECONDS (default 5) - how often a run checks the machine and takes its measures.
#      GUARD_CACHE_DAYS (default 3) - after each run, the Flutter test cache files of its working directory that no run
#        wrote for this many days are deleted (see below).
#      GUARD_TMP_ROOT (default: see "temporary files" below) - parent of the TMPDIR, wherever it is.
#      GUARD_MEMORY (default /dev/shm) - the folder in memory, a tmpfs, that the runs' temporary files go in on Linux;
#        one on another filesystem takes none.
#      GUARD_CPU_WEIGHT (default 20) - the run's cgroup CPU weight among the other guarded runs; a land's check takes 100
#        (team.yaml's guard), so under load the members' and reviewers' runs yield to it and its tests' waits hold
#        (2026-11-23: three test/chats waits ran out at a load of 15 to 25 in two land checks, each passing alone).
#        A run waiting for room also holds its place by it: no run of a lower weight starts while it waits (S400).
#      GUARD_STATE (default /tmp/guarded-test-<uid>) - the ledger of the guarded runs going on the machine and the
#        history of their memory and disk peaks, shared by every guarded run of this user.
#      GUARD_BOOT (default /proc/sys/kernel/random/boot_id) - the file that names this boot of a Linux machine, so no
#        run from before a restart counts as going (S765).
#      GUARD_DRIVE (default ~/.config/guarded-test/drive) - a file with a line a disk, `<min free bytes> <path>`: a path
#        on the drive that holds the disk, such as /mnt/c for WSL's ext4.vhdx on C:, and the free space that drive must
#        keep (the owner, disk/p4, 2026-12-04: "Change the cap to space available on C instead of WSL size"). A line of
#        / itself sets the room Linux's own disk has for a run to start, in place of the 25 GB below (S764).
#      GUARD_STOPPED (default none) - a file the guard writes why into, one line, when it stops the run itself: for
#        memory, the disk, the drive or a quiet log. A land's check on another machine sets it, so a check the guard
#        there stops goes back to the queue and checks again here, never failing its unit (S438).
#      GUARD_ROOM (default none) - a file the guard writes why into, one line, when it stops the run itself for this
#        machine's room: its memory, the disk or the drive, never the run's own cap or a quiet log, which are the run's.
#        A land's check here sets it for each of its steps, so a check the guard stops for room checks again, never
#        failing or splitting its units (L483).
#      GUARD_KEY (default none) - the run's name in the history, in place of its command's words, so its runs are sized
#        from the last ones of that name whatever their words: a land's check runs each of its steps under the guard
#        named `land <part> <kind>`, as `land app tests`, `-` for its project's own check, and a rerun of a few of its
#        tests' files `land <part> rerun`, so a step is sized from that step's last whole runs in any land, whose words
#        differ (S537). The history keeps each name's last five runs beyond its last 500 lines.
#      GUARD_ECHO (default 0) - 1 writes the run's output to the guard's own output too, as it comes, as well as to
#        its log: a land's check reads each step's output as the step runs, its failing tests among it (S537).
#      GUARD_WAIT (default 1) - 0 starts the run at once, whatever room the machine has and whatever run waits, its
#        CPU cap at what is free, at least 1: for a test of what the guard does around its run, on a machine whose
#        room isn't the test's (S412: in a test on a GitHub runner, a land's guard waited for 14 GB of disk room in
#        a /dev/shm of 3.9 GB until the test timed out). Its floors, MIN_AVAILABLE_MB and MIN_DISK_MB, still hold.
#      GUARD_OWN_COPY (default 0) - 1 runs this copy, never the main checkout's: for the guard's own tests, which test
#        their tree's copy, and its author's runs of a copy they changed (L526).
#      GUARD_CPU_WAIT (default 1) - 0 starts the run once the machine has its memory and disk, without waiting for
#        idle CPUs, its CPU cap its own from the start: its GUARD_CPU_WEIGHT shares the CPUs with the runs already
#        going, as a land's check takes them (team.yaml's guard; S450: at a load of 27 on 15 CPUs, a server land
#        waited 17 to 24 of its 45 to 65 minutes for 3 idle CPUs, and a commit-only land up to 21 for its 5 s check).
#        Its place in the line and the memory and disk rules hold as with 1.
#      GUARD_DUE_SECONDS (default 1200) - how long the run waits for room before it is due: from then on, no run of its
#        weight that came after it starts until it has, one with GUARD_CPU_WAIT=0 too (L518: on 22 December twenty
#        members' runs waited up to 163 minutes while newer ones took the room that came). 0 makes it due at once.
#      GUARD_DUMPS (default 0) - 1 leaves each program of the run that crashes the dump of its memory it would have with
#        no guard. With 0 a dump holds some KB, none of its memory (L749: on 29 December a browser that crashed ten
#        times in three minutes wrote 37 GB on Windows' drive, which was left with 0.3 GB). A Mac's stay as they are.
#      GUARD_LOOK_SECONDS (default 25) - how long a look at a disk or at systemd may take before it's asked to end (L762),
#        and killed five seconds on, with all it started. One that ran over, as on a disk that hangs, says nothing: a
#        sample then judges nothing, and a run that waits looks again. A Mac has no timeout(1), so its looks no limit.
# A run counts among those going while its process group is there (S765), whatever its guard manages to write: on 25
#   December 2026 a busy disk held three runs' guards past their leases of 60 s, so the ledger said none was going, and
#   new ones started beside them. From when it has its room until its command starts, its guard's own process counts for
#   it.
# Its temporary files (S592) - on Linux they go in memory, in $GUARD_MEMORY/guarded-test-<uid>, unless the folder
#   in memory is missing, isn't a tmpfs, or its free space is short of the memory the run expects, which its files
#   count in, as its cgroup charges them to it; then they go in <repo>/.ruddr/scratch, as on a Mac. GUARD_TMP_ROOT
#   names the folder itself, wherever it is. A run's folder is guarded-test-run.<its guard's pid>.XXXXXX, a name no
#   other tool's folder takes; at its start, a run deletes those in guarded-test-<uid>, the guards' own folder in
#   memory, whatever its GUARD_TMP_ROOT, of the runs no longer going, which a guard killed outright left behind: those
#   whose guard has ended and whose scope is no longer going. It deletes nothing in a folder GUARD_TMP_ROOT names,
#   which others may share, nor a folder of another name.
#   Each test file of the app compiles to 157 MB, written twice into the run's folder: on disk, 75 GB for one land's
#   check of the app.
# A browser a run leaves running ends with it (L750), however it ends: each program whose command names a
#   --user-data-dir in the run's folder is asked to end, by its pid, and killed after five seconds. A snap moves its
#   Chromium into a scope of its own, so the end of the run's doesn't reach it (on 29 December eight of them stood, the
#   oldest for 33 hours). At its start, a run does the same for the runs no longer going whose folders were in memory. A
#   browser whose profile is anywhere else, as under the home folder, goes on, and so does one of a run still going.
# A run starts on the machine's resources alone, unless GUARD_WAIT is 0, sized again each time it looks for room, so
# a run of its name that ended as it waited counts (S592). Its history is that of the runs with their files where its
# own go, in memory or on disk, the folder in memory taking them when it has room for the memory they expect there:
#   memory - it expects the highest peak its profile and command, or its GUARD_KEY, reached in their last five runs,
#     and a quarter more. With no history of its own, it expects what the middle one of the last 20 runs of its kind and
#     profile took, once there are five (S801; [kind_of]): a kind is `flutter test` or `dart test`, how many of its test
#     files run at once and how many it names, and any other command is of one kind. While there are fewer, it expects
#     what 98 in 100 of its profile's last 200 runs without a GUARD_KEY took, and its cap where that is lower, while
#     they are under 20 and for a run with a GUARD_KEY (S797: most runs name other test files than any before them, and
#     each held 6 GB for the 2 it took; at 95 in 100, runs of one kind started together would have left less than
#     MIN_AVAILABLE_MB free, by a replay of a day's). It starts when MemAvailable covers that, what the runs already
#     going may still grow into (their expected peak less their cgroup's use now) and MIN_AVAILABLE_MB.
#     Half of a kind takes more than its middle one, so the memory may run short now and then. One run stops then, not
#     each that sees it: the one that started last of the lowest GUARD_CPU_WEIGHT at once, and each next one three
#     samples after, while it's still short, so a land's step goes only when nothing lighter is left. By a replay of 35
#     hours of runs, none would have been stopped, and they'd have waited half as long as at 98 in 100; with 8 GB less
#     on the machine, 5 of some 1,400, and a ninth as long (S801).
#   CPUs - unless GUARD_CPU_WAIT is 0, it starts when at least half its CPUs are idle on the machine, over two
#     seconds, less the CPUs of the runs started in the last 30 seconds, which may not show yet. Its CPU cap starts at
#     what is free, up to its own, and rises as CPUs free up.
#   order - while a run of a higher GUARD_CPU_WEIGHT waits for room, as a land's check does, no run of a lower one
#     starts, so the many members' runs can't take the CPUs that free up before the land can. A waiting run keeps its
#     place in $GUARD_STATE/waiting, renewed as it polls and dropped once it starts or ends; a place not renewed for
#     20 s, a guard killed outright, holds no one. While others stand before it, a run looks at that file alone, every
#     3 s with up to three of them and every 10 s from ten on: it sizes itself and reads the machine once none does
#     (S872: on 28 December, 109 waiting runs that did both at each look took 3 CPUs, and started most of the thousand
#     programs a second this machine started). Runs of the same weight start as their room comes, a small one
#     passing a large one that has no room yet, until one of them has waited GUARD_DUE_SECONDS: that one is due, and no
#     run of its weight that came after it starts before it does, the oldest of several due first. A heavier run
#     still goes before a due one. The line a waiting run prints says how many runs stand before it and when it is
#     due, or since when.
#   disk - its disk is its TMPDIR, when not in RAM, and what the build and .dart_tool folders of its working directory
#     grew. It expects the highest its profile and command, or its GUARD_KEY, took in their last five runs, and a
#     quarter more, or while it has no history, what its profile's runs take: with its TMPDIR in RAM, what their build
#     folders grew in a clean worktree (S592, 12-22, as peak_disk_mb), 189M for small (4 server test files at -j 4;
#     4 of the app's took 166M), 168M for suite (the app's whole land list at -j 8) and 306M for server (the
#     server's whole land batches at -j 8), and nothing in a used one, from those 8 small files run again; and on
#     disk 4G for small and server, 16G for suite. It
#     starts when the room on the disk of its working directory covers that, what the runs going may still write
#     (their expected disk less what they took so far) and MIN_DISK_MB. The room is the disk's free space and, with
#     GUARD_DRIVE, at most the drive's free space over its floor. While the drive is under its floor, no run starts
#     and every run is killed.
#     On Linux, no run starts either while / has less than 25 GB free for its users, whatever GUARD_DRIVE says of other
#     drives (S764): WSL's disk ends short of what C: can hold, so Linux can fill up with C: far from it. A run already
#     going goes on till MIN_DISK_MB. Where a line of GUARD_DRIVE names a folder on that same disk, its floor counts in
#     place of the 25 GB. A Mac and GitHub's runners, told by GITHUB_ACTIONS, have no such floor.
# A run takes the Flutter its repository pins (A379): the nearest .fvmrc from its working directory up names a
#   version, and the run has that Flutter's bin, its Dart with it, first on its PATH, from fvm's versions folder,
#   $FVM_CACHE_PATH/versions, else fvm/versions in the home of whoever runs it, whatever HOME says, as a reviewer's run
#   has a scratch one (review-test.sh). So a land's check, a nightly and a member's run test what the
#   repository builds with, whatever Flutter the machine's own PATH holds. One that isn't installed there refuses the
#   run with exit 2 before it waits, saying how to install it. With no .fvmrc, the run takes its PATH as it is.
# Flutter keeps one incremental test cache file, about the size of the app's dill, per set of dart-defines under
# build/test_cache/build and never deletes one; each run rewrites the one of its own defines, but for a run that keeps
# it in memory, below. A deleted one costs the next run with those defines one full compile.
# That file, the kernel, stays in memory in a run of `flutter test` whose temporary files do (S760): 150 MB of the app's,
#   which each run wrote to the disk anew. Flutter takes its build folder from its settings file alone, so the run gets a
#   settings folder of its own in its TMPDIR's folder, by XDG_CONFIG_HOME: a link to each entry of the one it stands in
#   for, so git and the rest read what they would, and a copy of Flutter's own settings with that one line more. All
#   else Flutter builds for its tests, their assets first, stays in the tree's build/ (A379), where two links of the
#   run's name stand till it ends. The
#   run first copies there the kernel the tree's last run with its defines used, and once it ended by itself, the guard
#   puts its own in the tree where the tree has none of its defines, or one it is more than a tenth bigger than: so a
#   tree writes each a few times at most, as its runs reach more of the app, till GUARD_CACHE_DAYS clears it. A kernel
#   from before an edit serves too, as the compiler compares each source with the one it holds.
#   GUARD_FLUTTER_SETTINGS tells the run the folder Flutter reads its settings in otherwise, for a test that builds an
#   app with Flutter and looks for it in build/. A run that isn't `flutter test` in so many words, as `flutter build` or
#   a script, or that names a device or an integration test, which build an app, writes in the tree as before.
# A failed run prints a digest of its failures after its summary: each test, its message without the stack, and
# where the expectation failed.
# A run in whose cgroup the out-of-memory killer stopped anything fails with 137, whatever its command returned (S398):
# systemd stops such a scope with SIGTERM, and the flutter tool exits 0 on it, with its tests unrun. The guard reads
# the kills from the scope's own record, its cgroup's memory.events while it lasts and the unit's Result=oom-kill,
# which outlasts it, and its summary counts them as oom_kills.
# An INT once its run started, as a land's stop sends it (S537), goes on to the run's process group, which then ends as
# it would with no guard, writing its report whole; the run is cut short, so it fails with 130 whatever its command
# returned, and its peaks teach the history nothing. A second INT ends the guard and its run at once.
# A run the guard kills itself, for its cap, the machine's room or a quiet log, fails with 137 whatever its command
# returned, when that was 0, and with its command's own exit otherwise (L502): the flutter tool exits 0 on the guard's
# TERM, with its tests unrun, and a land reads an exit past 127 as a kill's, never running its tests again.
# Never edit this file in place while a run uses it: bash reads it by offset. Replace it with a rename.
set -uo pipefail
# Before anything reads git, the hand-over below too, no other repository's git variables (L526).
guard_git_set=""
for guard_git in GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE; do
  [[ -n ${!guard_git+set} ]] && guard_git_set="${guard_git_set:+$guard_git_set }$guard_git"
done
if [[ -n $guard_git_set ]]; then
  echo "GUARD: unset ${guard_git_set}, which would point the run's git at another repository" >&2
  unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
fi
unset guard_git guard_git_set
# The copy at this one's path in its repository's main checkout runs the run in its place, unless it is this one
# (L526). It comes before anything else, the log's folder too: the other copy may be of another version.
if ! [[ ${GUARD_OWN_COPY:-0} =~ ^[01]$ ]]; then
  echo "GUARD: GUARD_OWN_COPY must be 1, to run this copy, or 0, to hand over to the main checkout's, got '${GUARD_OWN_COPY}'" >&2
  exit 2
fi
if [[ ${GUARD_OWN_COPY:-0} == 0 ]]; then
  guard_here=$(dirname "${BASH_SOURCE[0]}")
  guard_common=$(git -C "$guard_here" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
  guard_prefix=$(git -C "$guard_here" rev-parse --show-prefix 2>/dev/null)
  if [[ $guard_common == */.git ]]; then
    guard_main=${guard_common%/.git}/${guard_prefix}$(basename "${BASH_SOURCE[0]}")
    if [[ -f $guard_main && -r $guard_main && ! $guard_main -ef ${BASH_SOURCE[0]} ]]; then
      exec "$BASH" "$guard_main" "$@"
    fi
  fi
  unset guard_here guard_common guard_prefix guard_main
fi
# A TERM ends the run wherever it lands (S510). What reads the guard's words may be gone by then, as a land's runner is,
# stopped with it, and the guard would die of the next one, bash's own on a tool the TERM ended, before it stopped its
# run: so a broken pipe only fails that write. A handler, never '', which the run would start with too.
trap : PIPE
os=$(uname -s)
log=${1:?log file}; shift
mkdir -p "$(dirname "$log")"
profile=${GUARD_PROFILE:-suite}
# The disk a run with no history expects, with its TMPDIR on disk and in RAM (S592).
case $profile in
  small) default_memory=6G; default_cpus=4; disk_mb_on_disk=4096; disk_mb_in_ram=189 ;;
  suite) default_memory=13G; default_cpus=8; disk_mb_on_disk=16384; disk_mb_in_ram=168 ;;
  server) default_memory=16G; default_cpus=8; disk_mb_on_disk=4096; disk_mb_in_ram=306 ;;
  *) echo "GUARD: unknown GUARD_PROFILE '${profile}' (small, suite or server)" >&2; exit 2 ;;
esac
max_memory=${MAX_MEMORY:-$default_memory}
cpus=${MAX_CPUS:-$default_cpus}
if [[ $os == Darwin ]]; then
  cores=$(sysctl -n hw.ncpu)
else
  cores=$(nproc)
fi
min_mb=${MIN_AVAILABLE_MB:-6144}
min_disk_mb=${MIN_DISK_MB:-10240}
sample=${SAMPLE_SECONDS:-5}
quiet_limit=${MAX_QUIET_SECONDS:-900}
cache_days=${GUARD_CACHE_DAYS:-3}
weight=${GUARD_CPU_WEIGHT:-20}
wait_room=${GUARD_WAIT:-1}
cpu_wait=${GUARD_CPU_WAIT:-1}
due_seconds=${GUARD_DUE_SECONDS:-1200}
echo_output=${GUARD_ECHO:-0}
dumps=${GUARD_DUMPS:-0}
look_seconds=${GUARD_LOOK_SECONDS:-25}
top=$(git rev-parse --show-toplevel 2>/dev/null)
given_root=${GUARD_TMP_ROOT:-}
scratch_root=${top:-$PWD}/.ruddr/scratch
# A Mac has no /dev/shm: its runs' TMPDIR goes in the scratch.
memory_root=""
[[ $os == Darwin ]] || memory_root=${GUARD_MEMORY:-/dev/shm}/guarded-test-$(id -u)
state=${GUARD_STATE:-/tmp/guarded-test-$(id -u)}
# The runs going, a file each (S765; runs_going).
going=$state/going
drive_config=${GUARD_DRIVE:-$HOME/.config/guarded-test/drive}
# What Linux's own disk, /, has free for a run to start, in bytes (S764): the guard's own floor, nothing where it keeps
# none, and the one in force, which a line of GUARD_DRIVE sets while it's there.
own_floor=25000000000
[[ $os == Darwin || -n ${GITHUB_ACTIONS:-} ]] && own_floor=""
linux_floor=$own_floor
lease_seconds=60
wait_seconds=20
ramp_seconds=30
# The runs with no name that size one with no history of its own: the last ones of its kind, and how many it takes
# (S801), or else the last ones of its profile (S797); and where theirs go when a line doesn't say.
kind_runs=20
kind_needs=5
unseen_runs=200
usual_files=memory
[[ $os == Darwin ]] && usual_files=disk
cpu_cap=$cpus
# The samples the memory stays short for before the next run's turn to stop comes (S801).
turn_samples=3

# Runs the words given, a function's or a program's, in a child, what they print going to $said, waits for it, and
# returns as it ended (L762). bash loses, now and then, a TERM that comes as it reads what a command prints, by `$(…)` or
# `<(…)`: 11 of 1,944, and none of 1,945 that came as it waited for a child. The guard then went on as if nobody had
# asked it to stop, for its run's whole length. So from where its traps stand until its cleanup, which ignores both, the
# guard's own shell reads nothing by either: what needs one goes in here, and it reads $said.
apart() {
  local got
  # In a process group of its own, so that all it started ends with it.
  set -m
  "$@" > "$said" &
  child=$!
  set +m
  # A signal that doesn't end the guard, as the INT it passes on to its run, ends the wait alone: it waits again while
  # the child is there. One that ended as the signal came has said nothing ([end_child]).
  while wait "$child" 2>/dev/null; got=$?; kill -0 "$child" 2>/dev/null; do :; done
  end_child
  return "$got"
}

# Ends the guard's child in hand, if any, with all it started and left. It never waits for it: where a signal comes as
# the child ends, bash forgets that it did, and would wait for its next child to end, the run itself.
end_child() {
  [[ -n $child ]] || return 0
  disown "$child" 2>/dev/null
  kill -KILL -- "-$child" 2>/dev/null
  child=""
}

# Runs the words given, those that reach a disk or systemd, which may never answer, in place of the guard's child it's
# called in, under timeout(1): a TERM once $look_seconds passed, then a KILL, to the child's whole process group. It
# holds programs alone, so a function goes in a bash of its own, with this guard's functions and variables as they are,
# never the script's file, which another version may have replaced since the run started.
limited() {
  if [[ $os == Darwin ]]; then
    "$@"
    return
  fi
  exec timeout -k 5 "$look_seconds" "$BASH" -c '. /dev/fd/9; exec 9<&-; set -uo pipefail; "$@"' guard "$@" \
    9< <(declare -f; declare -p $(compgen -v -X '![a-z]*'))
}

to_mb() {
  case $1 in
    *[gG]) echo $(( ${1%[gG]} * 1024 )) ;;
    *[mM]) echo $(( ${1%[mM]} )) ;;
    *) echo "GUARD: memory sizes need a G or M suffix, got '$1'" >&2; return 1 ;;
  esac
}

cap_mb=$(to_mb "$max_memory") || exit 2
if ! [[ $cpus =~ ^[1-9][0-9]*$ ]] || (( cpus > cores )); then
  echo "GUARD: MAX_CPUS must be a whole number from 1 to the machine's ${cores} CPUs, got '${cpus}'" >&2
  exit 2
fi
if ! [[ $quiet_limit =~ ^[0-9]+$ ]]; then
  echo "GUARD: MAX_QUIET_SECONDS must be a whole number, 0 for never, got '${quiet_limit}'" >&2
  exit 2
fi
if ! [[ $weight =~ ^[1-9][0-9]*$ ]] || (( weight > 10000 )); then
  echo "GUARD: GUARD_CPU_WEIGHT must be a whole number from 1 to 10000, got '${weight}'" >&2
  exit 2
fi
if ! [[ $wait_room =~ ^[01]$ ]]; then
  echo "GUARD: GUARD_WAIT must be 1, to wait for room, or 0, to start at once, got '${wait_room}'" >&2
  exit 2
fi
if ! [[ $cpu_wait =~ ^[01]$ ]]; then
  echo "GUARD: GUARD_CPU_WAIT must be 1, to wait for idle CPUs, or 0, to start on memory and disk alone, got '${cpu_wait}'" >&2
  exit 2
fi
if ! [[ $due_seconds =~ ^[0-9]+$ ]]; then
  echo "GUARD: GUARD_DUE_SECONDS must be a whole number, 0 for due at once, got '${due_seconds}'" >&2
  exit 2
fi
if ! [[ $echo_output =~ ^[01]$ ]]; then
  echo "GUARD: GUARD_ECHO must be 1, to write the run's output to the guard's own too, or 0, to its log alone, got '${echo_output}'" >&2
  exit 2
fi
if ! [[ $dumps =~ ^[01]$ ]]; then
  echo "GUARD: GUARD_DUMPS must be 1, to leave the run's crashes their dumps of memory, or 0, for none, got '${dumps}'" >&2
  exit 2
fi
if ! [[ $look_seconds =~ ^[1-9][0-9]*$ ]]; then
  echo "GUARD: GUARD_LOOK_SECONDS must be a whole number from 1, got '${look_seconds}'" >&2
  exit 2
fi
if ! [[ $sample =~ ^[1-9][0-9]*$ && $cache_days =~ ^[1-9][0-9]*$ ]]; then
  echo "GUARD: SAMPLE_SECONDS and GUARD_CACHE_DAYS must be whole numbers from 1, got '${sample}' and '${cache_days}'" >&2
  exit 2
fi
# Reads the drives of $drive_config, the floor of each in $drive_floors and its path in $drive_paths, and Linux's own
# floor, from a line of /, or the guard's own where no line has it. Fails, with the last ones kept, when the file can't
# be read or a line of it is wrong: a floor can be lowered or taken out while a run waits, and the run that then starts
# is held to the floors it started under.
drive_floors=(); drive_paths=()
read_drives() {
  local floor path linux=$own_floor floors=() paths=() lines=0
  [[ -r $drive_config ]] || return 1
  while read -r floor path || [[ -n $floor ]]; do
    [[ -z $floor ]] && continue
    [[ $floor =~ ^[1-9][0-9]*$ && -n $path ]] || return 1
    lines=$(( lines + 1 ))
    if [[ $path == / && -n $linux ]]; then
      linux=$floor
    else
      floors+=("$floor"); paths+=("$path")
    fi
  done < "$drive_config"
  (( lines )) || return 1
  linux_floor=$linux
  drive_floors=(${floors[@]+"${floors[@]}"}); drive_paths=(${paths[@]+"${paths[@]}"})
}
if [[ -r $drive_config ]] && ! read_drives; then
  echo "GUARD: ${drive_config} needs a line for each disk, <min free bytes> <path>" >&2
  exit 2
fi
# The Flutter the run's repository pins in its nearest .fvmrc, first on its PATH (see above).
pin_dir=$PWD
while [[ ! -f $pin_dir/.fvmrc && $pin_dir != / ]]; do pin_dir=$(dirname "$pin_dir"); done
if [[ -f $pin_dir/.fvmrc ]]; then
  pin=$pin_dir/.fvmrc
  pinned=$(sed -n 's/.*"flutter"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$pin" | head -n 1)
  if [[ -z $pinned ]]; then
    echo "GUARD: ${pin} names no Flutter; it needs \"flutter\": \"<version>\"" >&2
    exit 2
  fi
  # A name's own home, ~<name>, is the system's word on it; ~ alone is HOME's.
  pinned_sdk=${FVM_CACHE_PATH:-$(eval "echo ~$(id -un)")/fvm}/versions/$pinned
  if [[ ! -x $pinned_sdk/bin/flutter ]]; then
    echo "GUARD: ${pin} pins Flutter ${pinned}, which isn't in ${pinned_sdk%/*}; install it beside the others with \`fvm install ${pinned}\`" >&2
    exit 2
  fi
  PATH=$pinned_sdk/bin:$PATH
  export PATH
fi

mkdir -p "$state/disk" "$going"
if [[ -n $given_root ]]; then
  mkdir -p "$given_root"
elif [[ -n $memory_root ]] && ! { [[ -d ${memory_root%/*} ]] && mkdir -p "$memory_root" 2>/dev/null; }; then
  memory_root=""
fi
ledger_file=$state/ledger
waiting_file=$state/waiting
history_file=$state/history
# The second a run last stopped for the machine's memory, once it gave its own back (S801).
short_file=$state/stopped_for_memory
id="$(date +%s%N).$$"
# What the ledger calls the run, in one word, as its lines are read by their words: its weight, for the guards that ask
# whose turn it is to stop, and its log, any space in it a _ (S801). Guards from before read it whole, as a name.
label=$weight:${log##*/}
label=${label//[[:space:]]/_}
scope="guarded-test-${id}.scope"
disk_file=$state/disk/$id
# What the guard's child in hand prints, and its pid, none while there's none ([apart]).
said=$state/said.$id
child=""
# This run's process group (S765; runs_going): its guard's own process until its command starts.
group=$$
# The command's history key: its repository, its folder there and its words without the worktree's path, so the suite
# learns from the suite's runs in every worktree; or with GUARD_KEY, that name in place of its words (S537), marked as a
# name, so no command's words read as it. A peak is kept by where the run's files were, in memory or on disk, so each
# learns from its own (S592): the key holds that too ([key_of]), and the line of a run with no name says it, for the runs
# with no history of their own (S797; [unseen_mb]).
named=${GUARD_KEY:-}
words="$*"
[[ -n $top ]] && words=${words//"$top"/}
common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
if [[ -n $named ]]; then
  key_words=$(printf '%s|%s|%s|%s|named' "$profile" "$common" "${PWD#"$top"}" "$named")
else
  key_words=$(printf '%s|%s|%s|%s' "$profile" "$common" "${PWD#"$top"}" "$words")
fi
# The history key of the run with its files where $1 says, memory or disk.
key_of() { printf '%s|%s' "$key_words" "$1" | cksum | cut -d' ' -f1; }
key=$(key_of disk)

# The kind of run a command is, given its words (S801): `<tool>/<at once>/<files>` for `flutter test` and `dart test`,
# with how many of its test files run at once, `all` of them or its -j where that is fewer, and how many it names: `few`
# for one or two, `some` for up to eight, `many`, or a `folder`, when it names one or nothing; and `other` for any other
# command, a script that runs such a test among them.
kind_of() {
  local tool=${1##*/} word at_once="" files=0 many=folder folder=0
  if [[ $tool != flutter && $tool != dart ]] || [[ ${2:-} != test ]]; then
    echo other
    return
  fi
  shift 2
  while (( $# )); do
    word=$1; shift
    case $word in
      -j|--concurrency) at_once=${1:-}; (( $# )) && shift ;;
      -j*) at_once=${word#-j} ;;
      --concurrency=*) at_once=${word#*=} ;;
      -*) ;;
      *.dart*) files=$(( files + 1 )) ;;
      *) [[ -d $word ]] && folder=1 ;;
    esac
  done
  [[ $at_once =~ ^[1-9][0-9]*$ ]] || at_once=all
  if (( files && ! folder )); then
    many=many
    (( files <= 8 )) && many=some
    (( files <= 2 )) && many=few
    [[ $at_once != all ]] && (( at_once >= files )) && at_once=all
  fi
  echo "$tool/$at_once/$many"
}
kind=$(kind_of "$@")
min_cpus=$(( (cpus + 1) / 2 ))

# What differs by OS (S281): each function's Linux body is as it was, and a Mac's does the same with its own tools.
if [[ $os == Darwin ]]; then
  # The Mac's free memory in MB: its RAM less its apps' memory (anonymous pages not purgeable), the wired pages and the
  # compressor's.
  available_mb() {
    vm_stat | awk -v total="$(sysctl -n hw.memsize)" '
      /page size of/ { for (i = 1; i < NF; i++) if ($i == "of") page = $(i + 1) }
      { n = $NF; sub(/\.$/, "", n) }
      /^Anonymous pages:/ { anonymous = n }
      /^Pages purgeable:/ { purgeable = n }
      /^Pages wired down:/ { wired = n }
      /^Pages occupied by compressor:/ { compressor = n }
      END { print int((total - (anonymous - purgeable + wired + compressor) * page) / 1048576) }'
  }

  # The CPUs idle over the next two seconds, in hundredths: iostat's last sample's idle share of all the cores.
  idle_now() { iostat -n 0 -c 2 -w 2 | awk -v n="$cores" 'END { print int($3 * n) }'; }

  # The one minute load.
  load_now() { sysctl -n vm.loadavg | awk '{print $2}'; }

  # Takes the lock on descriptor 8, as flock(1) does: perl's flock holds it till the subshell closes the descriptor.
  lock_8() { perl -MFcntl=:flock -e 'open(my $f, ">&=", 8) or exit 1; flock($f, LOCK_EX) or exit 1'; }

  # What another guarded run, by its id, holds now, in MB: with no cgroup to read, none, so the runs going may still
  # grow into all they expect.
  run_held_mb() { echo 0; }

  # A file's modification time, in seconds.
  mtime_of() { stat -f %m -- "$1"; }

  # This boot of the machine; - when the Mac doesn't say.
  boot_now() { sysctl -n kern.bootsessionuuid 2>/dev/null || echo -; }

  # When process $1 started, by its date in UTC, as the land's steps note it (S510); fails once it ended.
  started_at() {
    local state since
    read -r state since < <(LC_ALL=C TZ=UTC ps -o stat=,lstart= -p "$1" 2>/dev/null)
    [[ -n $since && $state != Z* ]] && echo "${since//[[:space:]]/_}"
  }

  # A time, in seconds, as the hour and minute it falls on.
  clock_at() { date -r "$1" +%H:%M; }

  # Whether a folder is in RAM: never here, where /tmp is on disk.
  in_ram() { return 1; }

  # Prints the size of each test cache file in folder $1 that no run wrote for $2 minutes, deleting it.
  stale_dills() { find "$1" -maxdepth 1 -type f -name '*.dill' -mmin +$2 -exec stat -f %z {} \; -delete 2>/dev/null; }

  # Says how the run is held, with no cgroup on macOS.
  contain() {
    cap=()
    echo "GUARD: ${profile} run on macOS, niced to 10, killed past ${max_memory} or under ${min_mb} MB free, expecting ${expect_mb} MB; CPU cap ${cpu_cap} of ${cpus} on ${cores}, noted, not enforced; expecting ${expect_disk_mb} MB of disk; waited ${waited} s" | tee -a "$log" >&2
  }

  # Starts the run in the background, niced, leading a session of its own, as setsid makes Linux's, so its process
  # group is its pid; its INT and QUIT as they'd be with no guard, never ignored as this shell's background makes them
  # (S538), so a script it runs can take a stop's INT.
  launch() {
    TMPDIR="$run_tmp" GIT_CEILING_DIRECTORIES="$tmp_root${GIT_CEILING_DIRECTORIES:+:$GIT_CEILING_DIRECTORIES}" \
      nice -n 10 perl -MPOSIX -e '$SIG{INT} = $SIG{QUIT} = "DEFAULT"; POSIX::setsid(); exec { $ARGV[0] } @ARGV or die "GUARD: $ARGV[0]: $!\n"' -- "$@" >> "$run_out" 2>&1 &
  }

  # Takes the run's measures: its flutter_testers' memory and count, and what its process group holds, in MB.
  sample_run() {
    read -r rss count < <(ps -A -o pgid=,rss=,comm= | awk -v g="$pid" '$1 == g && $3 ~ /flutter_tester$/ {s += $2; n++} END {print int(s / 1024), n + 0}')
    run_mb=$(ps -A -o pgid=,rss= | awk -v g="$pid" '$1 == g {s += $2} END {print int(s / 1024)}')
  }

  # Says why the run is past its cap, for it to be killed: here, where no cgroup holds it to it.
  over_cap() {
    (( run_mb > cap_mb )) || return 1
    echo "the run holds ${run_mb} MB, past its ${max_memory} cap"
  }

  # The kills of the out-of-memory killer in the run: with no cgroup to record them, none; the run is killed at its cap
  # by over_cap instead.
  oom_kills_now() { echo 0; }
  oom_ended() { return 1; }

  # A CPU cap noted, never enforced: none follows the idle CPUs.
  cap_start() { :; }
  cap_follow() { :; }

  # Stops the run's process group: TERM, then KILL once five seconds passed.
  stop_run() {
    [[ -z "${pid:-}" ]] && return 0
    # Its group, and what launches the run too, which has none of its own yet as it starts, and then never starts the
    # run (L762).
    kill -TERM -- "-$pid" 2>/dev/null
    kill -TERM "$pid" 2>/dev/null
    local waited_s=0
    while kill -0 "$pid" 2>/dev/null && (( waited_s < 5 )); do
      sleep 1
      waited_s=$(( waited_s + 1 ))
    done
    kill -KILL -- "-$pid" 2>/dev/null
    wait "$pid" 2>/dev/null || true
  }
else
  available_mb() { awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo; }

  # The idle and total jiffies of the machine's CPUs.
  cpu_ticks() { awk '/^cpu / {print $5 + $6, $2 + $3 + $4 + $5 + $6 + $7 + $8 + $9}' /proc/stat; }

  # The CPUs idle between two cpu_ticks readings, in hundredths.
  idle_between() {
    awk -v a="$1" -v b="$2" -v n="$cores" 'BEGIN {
      split(a, x, " "); split(b, y, " "); d = y[2] - x[2]
      print (d > 0 ? int(100 * n * (y[1] - x[1]) / d) : 100 * n)
    }'
  }

  # What a cgroup holds that the machine cannot reclaim, in MB: its anonymous, shared and kernel memory. Its page
  # cache is left out, as MemAvailable counts it as free.
  held_mb() {
    [[ -r /sys/fs/cgroup$1/memory.stat ]] || { echo 0; return; }
    awk '$1 == "anon" || $1 == "shmem" || $1 == "kernel" {s += $2} END {print int(s / 1048576)}' "/sys/fs/cgroup$1/memory.stat"
  }

  # What a guarded run holds now, in MB; 0 while its scope has not started.
  scope_mb() {
    local cg
    cg=$(systemctl --user show "$1" -p ControlGroup --value 2>/dev/null)
    [[ -n $cg ]] || { echo 0; return; }
    held_mb "$cg"
  }

  # The CPUs idle over the next two seconds, in hundredths.
  idle_now() {
    local before
    before=$(cpu_ticks); sleep 2; idle_between "$before" "$(cpu_ticks)"
  }

  # The one minute load.
  load_now() {
    local load _
    read -r load _ < /proc/loadavg
    echo "$load"
  }

  # Takes the lock on descriptor 8.
  lock_8() { flock 8; }

  # What another guarded run, by its id, holds now, in MB.
  run_held_mb() { scope_mb "guarded-test-$1.scope"; }

  # Whether a scope of the guard whose pid is $1 is going, or systemd can't say: guarded-test-<id>.scope, its id
  # ending in that pid, neither inactive nor failed. A scope outlives a guard killed outright, its run going on.
  scope_going() {
    local units
    units=$(systemctl --user list-units --all --plain --no-legend "guarded-test-*.$1.scope" 2>/dev/null) || return 0
    awk 'NF >= 3 && $3 != "inactive" && $3 != "failed" {found = 1} END {exit !found}' <<< "$units"
  }

  # A file's modification time, in seconds.
  mtime_of() { stat -c %Y -- "$1"; }

  # This boot of the machine; - when the kernel doesn't say.
  boot_now() { cat -- "${GUARD_BOOT:-/proc/sys/kernel/random/boot_id}" 2>/dev/null || echo -; }

  # When process $1 started, by its clock ticks since boot, as the land's steps note it (S510); fails once it ended.
  started_at() {
    local stat
    { read -r stat < "/proc/$1/stat"; } 2>/dev/null || return 1
    # What follows its name, which can hold anything: its state first, its start the 20th.
    read -ra stat <<< "${stat##*) }"
    [[ ${stat[0]} != Z ]] && echo "${stat[19]}"
  }

  # A time, in seconds, as the hour and minute it falls on.
  clock_at() { date -d "@$1" +%H:%M; }

  # Whether a folder is in RAM.
  in_ram() { [[ $(stat -f -c %T -- "$1") == tmpfs ]]; }

  # Prints the size of each test cache file in folder $1 that no run wrote for $2 minutes, deleting it.
  stale_dills() { find "$1" -maxdepth 1 -type f -name '*.dill' -mmin +$2 -printf '%s\n' -delete 2>/dev/null; }

  # Whether systemd-run does what the words given ask, saying nothing of why it doesn't.
  systemd_runs() { systemd-run "$@" 2>/dev/null; }

  # Puts the run in a systemd user scope capping its memory and CPUs, or refuses an uncontained run. The scope takes its
  # run's words as written where systemd takes the switch for it (S583): from 258 on, systemd expands `$` in a scope's
  # words unless told not to, and one before 254 refuses the switch and expands nothing there. `--version` asks whether
  # it takes it, starting nothing, so a trial scope that fails never picks the form that expands.
  contain() {
    cap=()
    local as_written=''
    apart limited systemd_runs --expand-environment=no --version && as_written=--expand-environment=no
    if apart limited systemd_runs --user --scope --quiet ${as_written:+"$as_written"} true; then
      cap=(systemd-run --user --scope --quiet ${as_written:+"$as_written"} --unit="$scope" -p TimeoutStopSec=5s -p KillMode=control-group -p "MemoryMax=${max_memory}" -p MemorySwapMax=0 -p "CPUQuota=$((cpu_cap * 100))%" -p "CPUWeight=${weight}")
      echo "GUARD: ${profile} run, hard memory cap ${max_memory} (cgroup, no swap), expecting ${expect_mb} MB; CPU cap ${cpu_cap} of ${cpus} on ${cores}; expecting ${expect_disk_mb} MB of disk; waited ${waited} s" | tee -a "$log" >&2
    else
      echo "GUARD: systemd user scopes unavailable; refusing to start an uncontained run" | tee -a "$log" >&2
      exit 2
    fi
  }

  # Starts the run in the background, in its scope, leading a session of its own, its INT and QUIT as they'd be with
  # no guard, never ignored as this shell's background makes them (S538), so a script it runs can take a stop's INT.
  launch() {
    TMPDIR="$run_tmp" GIT_CEILING_DIRECTORIES="$tmp_root${GIT_CEILING_DIRECTORIES:+:$GIT_CEILING_DIRECTORIES}" \
      env --default-signal=INT,QUIT ${run_settings:+"XDG_CONFIG_HOME=$run_settings" "GUARD_FLUTTER_SETTINGS=$flutter_settings"} \
      setsid "${cap[@]}" "$@" >> "$run_out" 2>&1 &
  }

  # Takes the run's measures from its cgroup: its flutter_testers' memory and count, and what the cgroup holds, in
  # MB.
  sample_run() {
    [[ -z $cgroup ]] && cgroup=$(systemctl --user show "$scope" -p ControlGroup --value 2>/dev/null)
    rss=0; count=0
    if [[ -n $cgroup && -r /sys/fs/cgroup$cgroup/cgroup.procs ]]; then
      procs=$(paste -sd, "/sys/fs/cgroup$cgroup/cgroup.procs")
      [[ -n $procs ]] && read -r rss count < <(ps -o rss=,comm= -p "$procs" 2>/dev/null | awk '$2 == "flutter_tester" {s+=$1; n++} END {print int(s/1024), n+0}')
    fi
    run_mb=0
    [[ -n $cgroup ]] && run_mb=$(held_mb "$cgroup")
  }

  # The cgroup holds the run to its cap.
  over_cap() { return 1; }

  # The kills of the out-of-memory killer in the run's cgroup so far, from its memory.events; 0 once the cgroup is
  # gone.
  oom_kills_now() {
    local events=/sys/fs/cgroup$cgroup/memory.events
    [[ -n $cgroup && -r $events ]] || { echo 0; return; }
    awk '$1 == "oom_kill" {n = $2} END {print n + 0}' "$events"
  }

  # Whether systemd ended the run's scope on a kill of the out-of-memory killer: its Result, which outlasts the
  # cgroup. A scope systemd is still stopping has its result once it is down, within its TimeoutStopSec.
  oom_ended() {
    local state tries=0
    while state=$(systemctl --user show "$scope" -p ActiveState --value 2>/dev/null) \
      && [[ $state == deactivating ]] && (( tries < 100 )); do
      sleep 0.1
      tries=$(( tries + 1 ))
    done
    [[ $(systemctl --user show "$scope" -p Result --value 2>/dev/null) == oom-kill ]]
  }

  # Starts reading the idle CPUs a cap below the run's own rises by.
  cap_start() { apart cpu_ticks; read -r ticks < "$said"; }

  # A cap below the run's own rises by the CPUs idle since the last renewal.
  cap_follow() {
    now_ticks=$(cpu_ticks)
    if (( cpu_cap < cpus )); then
      spare=$(idle_between "$ticks" "$now_ticks")
      spare=$(( spare / 100 ))
      if (( spare >= 1 )); then
        cpu_cap=$(( cpu_cap + spare > cpus ? cpus : cpu_cap + spare ))
        systemctl --user set-property --runtime "$scope" "CPUQuota=$((cpu_cap * 100))%" 2>/dev/null
      fi
    fi
    ticks=$now_ticks
  }

  stop_run() {
    [[ -z "${pid:-}" ]] && return 0

    local load_state
    while :; do
      load_state=$(systemctl --user show "$scope" -p LoadState --value) || return 1
      [[ $load_state != not-found ]] && break
      # With no scope yet, what launches the run hasn't started it, and ends before it does, with a process group of its
      # own or none (L762). With nothing there to signal, the run has ended. Its group is never signalled here: what it
      # left running outside its scope may go on (L750).
      kill -TERM "$pid" 2>/dev/null || return 0
      sleep 0.1
    done

    # stop waits for every member, including detached children, before returning.
    if ! systemctl --user stop "$scope"; then
      load_state=$(systemctl --user show "$scope" -p LoadState --value) || return 1
      [[ $load_state == not-found ]] || return 1
    fi
    wait "$pid" 2>/dev/null || true
  }
fi

# What this run expects of the history's <field>: the highest of its last five peaks and a quarter more, from <floor>
# to <cap>, or <default> without history. History lines are `profile key memory_mb time disk_mb`, and after them `named`
# for a run of a GUARD_KEY (S537), else where its files were, `memory` or `disk` (S797), and its kind (S801), which
# guards before wrote nothing of; guards that predate the disk rule wrote no disk.
expected() {
  [[ -r $history_file ]] || { echo "$4"; return; }
  awk -v p="$profile" -v k="$key" -v f="$1" -v floor="$2" -v cap="$3" -v none="$4" '
    $1 == p && $2 == k && NF >= f { peaks[++n] = $f }
    END {
      if (!n) { print none; exit }
      m = 0; for (i = (n > 5 ? n - 4 : 1); i <= n; i++) if (peaks[i] > m) m = peaks[i]
      e = int(m * 1.25 + 0.5); if (e < floor) e = floor; if (cap && e > cap) e = cap
      print e
    }' "$history_file"
}

# The memory this run expects while it has no history of its own, with its files where $1 says, memory or disk, from 512
# to its cap: what the middle one of the last runs of its kind and profile took with theirs there, once there are enough
# (S801), else what 98 in 100 of its profile's last runs with no name did (S797); its cap while they are under 20, or
# for a run of a GUARD_KEY. A line that says nothing of where, as guards before wrote, had them where all but a few go:
# in memory, or on a Mac, on disk.
unseen_mb() {
  [[ -z $named && -r $history_file ]] || { echo "$cap_mb"; return; }
  local of_kind
  of_kind=$(awk -v p="$profile" -v where="$1" -v kind="$kind" '
    $1 == p && $6 == where && $7 == kind { print $3 }' "$history_file" \
    | tail -n "$kind_runs" | sort -n | awk -v needs="$kind_needs" -v cap="$cap_mb" '
      { peaks[NR] = $1 }
      END {
        if (NR < needs) exit
        e = peaks[int((NR + 1) / 2)]; if (e < 512) e = 512
        print (e > cap ? cap : e)
      }')
  [[ -n $of_kind ]] && { echo "$of_kind"; return; }
  awk -v p="$profile" -v where="$1" -v unsaid="$usual_files" '
    $1 == p && $6 != "named" && ($6 == "" ? unsaid : $6) == where { print $3 }' "$history_file" \
    | tail -n "$unseen_runs" | sort -n | awk -v cap="$cap_mb" '
      { peaks[NR] = $1 }
      END {
        if (NR < 20) { print cap; exit }
        e = peaks[int((NR * 98 + 99) / 100)]; if (e < 512) e = 512
        print (e > cap ? cap : e)
      }'
}

# The free space of the filesystem of folder $1, in MB; 0 when df cannot read it.
free_mb() {
  local avail
  avail=$(df -Pm -- "$1" 2>/dev/null | awk 'NR == 2 {print $4}')
  [[ $avail =~ ^[0-9]+$ ]] && echo "$avail" || echo 0
}

# Where the run's temporary files go, and the memory and disk it expects (S592), worked out again each time it looks
# for room: a run of its name may have ended as it waited, and the folder in memory may have the room by now.
size_run() {
  files_at=disk
  if [[ -n $given_root ]]; then
    tmp_root=$given_root
    in_ram "$tmp_root" && files_at=memory
  else
    key=$(key_of memory)
    expect_mb=$(expected 3 512 "$cap_mb" "$(unseen_mb memory)")
    if [[ -n $memory_root ]] && in_ram "$memory_root" && (( $(free_mb "$memory_root") >= expect_mb )); then
      tmp_root=$memory_root
      files_at=memory
    else
      # In memory too where the repository is, as a worktree in /dev/shm (S797).
      tmp_root=$scratch_root
      mkdir -p "$tmp_root"
      in_ram "$tmp_root" && files_at=memory
    fi
  fi
  # What it expects, from its runs with their files where its own go.
  key=$(key_of "$files_at")
  expect_mb=$(expected 3 512 "$cap_mb" "$(unseen_mb "$files_at")")
  local none=$disk_mb_on_disk
  [[ $files_at == memory ]] && none=$disk_mb_in_ram
  expect_disk_mb=$(expected 5 256 0 "$none")
}

# The drives as they are now, a line each: `<free bytes> <mount point> <floor> <path>`, the first two - for one that df
# can't read.
drives_now() {
  local i free on
  for (( i = 0; i < ${#drive_paths[@]}; i++ )); do
    read -r free on < <(free_on "${drive_paths[i]}")
    echo "${free:--} ${on:--} ${drive_floors[i]} ${drive_paths[i]}"
  done
}

# The bytes that users can still write on the disk of path $1, without those it keeps for root, and its mount point;
# nothing when df can't read it.
free_on() { df -PB1 -- "$1" 2>/dev/null | awk 'NR == 2 && $4 ~ /^[0-9]+$/ {print $4, $6}'; }

# The disk room of the working directory, in MB: its free space and at most what each drive of $1, by drives_now, has
# over its floor. A disk df cannot read has room.
disk_room_mb() {
  local avail="" used="" free floor
  read -r used avail < <(df -Pm -- "$PWD" 2>/dev/null | awk 'NR == 2 {print $3, $4}')
  [[ $used =~ ^[0-9]+$ && $avail =~ ^[0-9]+$ ]] || { echo 999999999; return; }
  while read -r free _ floor _; do
    [[ $free =~ ^[0-9]+$ ]] && (( (free - floor) / 1048576 < avail )) && avail=$(( (free - floor) / 1048576 ))
  done <<< "$1"
  echo "$avail"
}

# Why no run may start for the disks, or nothing: each drive of $1, by drives_now, under its floor or unread, and
# Linux's own disk under its floor, unless one of those drives is on it.
disks_short() {
  local free on floor path linux=$linux_floor said=""
  while read -r free on floor path; do
    [[ -z $path ]] && continue
    [[ $on == / ]] && linux=""
    if [[ $free == - ]]; then
      said="$said; cannot read the drive of ${path}"
    elif (( free < floor )); then
      said="$said; the drive of ${path} has $(waits_for "$free" "$floor")"
    fi
  done <<< "$1"
  if [[ -n $linux ]] && read -r free on < <(free_on /) && (( free < linux )); then
    said="$said; Linux's disk has $(waits_for "$free" "$linux")"
  fi
  printf '%s' "${said#; }"
}

# What a disk with $1 bytes free and a floor of $2 has a run wait for, in GB: the free ones rounded down, the floor up.
waits_for() { echo "$(( $1 / 1000000000 )) GB free, this run waits for $(( ($2 + 999999999) / 1000000000 ))"; }

# Why a run going is stopped for a drive of $1, by drives_now, or nothing.
drive_over() {
  local free floor path
  while read -r free _ floor path; do
    if [[ $free =~ ^[0-9]+$ ]] && (( free < floor )); then
      echo "the drive of ${path} has ${free} bytes free, under its ${floor} floor"
      return
    fi
  done <<< "$1"
}

# What the build and .dart_tool folders of the working directory hold, in MB.
builds_mb() { du -sm -- "$PWD/build" "$PWD/.dart_tool" 2>/dev/null | awk '{s += $1} END {print s + 0}'; }

# Deletes the working directory's test cache files that no run wrote for cache_days.
prune_test_cache() {
  local cache=$PWD/build/test_cache/build stale
  [[ -d $cache ]] || return 0
  stale=$(stale_dills "$cache" $(( cache_days * 1440 )) \
    | awk '{n++; s += $1} END {if (n) printf "%d files, %d MB", n, s / 1048576}')
  [[ -n $stale ]] && echo "GUARD: deleted the test cache files no run wrote for ${cache_days} days: ${stale}" | tee -a "$log" >&2
  return 0
}

# Whether the run, by its words, is a `flutter test` that builds no app: one that names no device and no integration
# test.
tests_flutter() {
  [[ ${1##*/} == flutter && ${2:-} == test ]] || return 1
  local word
  for word in "${@:3}"; do
    case $word in -d*|--device-id*|*integration_test*) return 1 ;; esac
  done
}

# A number for the words of the `flutter test` given that name its kernel: its defines and its flavor, in their order.
defines_of() {
  local word defines="" taken=0
  for word in "${@:3}"; do
    if (( taken )); then
      defines="$defines$word|"
      taken=0
      continue
    fi
    case $word in
      --dart-define|--dart-define-from-file|--flavor) defines="$defines$word="; taken=1 ;;
      --dart-define=*|--dart-define-from-file=*|--flavor=*) defines="$defines$word|" ;;
    esac
  done
  printf '%s' "$defines" | cksum | cut -d' ' -f1
}

# Gives the run a settings folder of its own, $run_tmp/settings, that has Flutter keep its kernel in memory, in
# $run_tmp/build, and finds the kernel the tree's last run with its defines used, by $kernels_used (S760). It prints, a
# line each, the folder Flutter reads its settings in otherwise, the run's own and its kernel's, the number of its
# defines, and that kernel's name, empty for none.
# Only the kernel moves, whatever Flutter runs (A379): 3.50 writes the tests' assets in the build folder of its settings
# and has the tests read them in the project's build/, where 3.44 does both. So the folder the run's settings name is
# build/ itself, by a link in it of the run's own name. Flutter adds that folder to itself for the kernel alone,
# <build>/test_cache/<build>/<name>, and there the same name links to the folder in memory. Both are there before Flutter
# starts, as the compiler compares a kernel's sources only where it finds it, and would else run its old code.
kernel_to_memory() {
  local own=${XDG_CONFIG_HOME:-$HOME/.config} flutter=${XDG_CONFIG_HOME:-$HOME/.config/flutter} folder defines kernel
  folder=$(cd "$run_tmp" && pwd -P) && mkdir -p -- "$folder/settings" "$folder/build" "$kernels" || return
  prune_links
  ln -s -- . "$PWD/build/${run_tmp##*/}" && ln -s -- "$folder/build" "$kernels/${run_tmp##*/}" || return
  [[ -d $own ]] && find "$own" -mindepth 1 -maxdepth 1 ! -name settings ! -name tool_state \
    -exec ln -s -t "$folder/settings" -- {} +
  [[ -f $flutter/tool_state ]] && cp -- "$flutter/tool_state" "$folder/settings/"
  # Flutter's own settings, a JSON object, with the build folder last, so it holds whatever they say.
  { cat -- "$flutter/settings" 2>/dev/null || echo '{}'; } | awk -v line="\"build-dir\": \"build/${run_tmp##*/}\"" '
    { all = all $0 "\n" }
    END {
      sub(/[[:space:]]*[}][[:space:]]*$/, "", all)
      if (all !~ /^[[:space:]]*[{]/) all = "{"
      print all (all ~ /^[[:space:]]*[{]$/ ? "" : ",") "\n  " line "\n}"
    }' > "$folder/settings/settings"
  defines=$(defines_of "$@")
  kernel=$(awk -v defines="$defines" '$1 == defines {print $2}' "$kernels_used" 2>/dev/null)
  [[ -n $kernel && -f $kernels/$kernel ]] || kernel=""
  printf '%s\n' "$flutter" "$folder/settings" "$folder/build" "$defines" "$kernel"
}

# Takes the links of the run named $1 out of the working directory's build folder ([kernel_to_memory]).
unlink_run() { rm -f -- "$PWD/build/$1" "$kernels/$1"; }

# Takes out those a guard killed outright left there.
prune_links() {
  local link
  for link in "$PWD"/build/guarded-test-run.* "$kernels"/guarded-test-run.*; do
    [[ -L $link ]] && run_over "${link##*/}" && unlink_run "${link##*/}"
  done
  return 0
}

# Puts the kernel the run made in the tree, where the tree has none of its name or one it is more than a tenth bigger
# than, and notes it as the one of the run's defines.
kernel_to_tree() {
  [[ -n $run_build ]] || return 0
  local kernel name had
  kernel=$(find "$run_build" -maxdepth 1 -type f -name '*.dill' -newer "$run_settings/settings" -print -quit)
  [[ -n $kernel ]] || return 0
  name=${kernel##*/}
  had=$(stat -c %s -- "$kernels/$name" 2>/dev/null || echo 0)
  if (( $(stat -c %s -- "$kernel") * 10 > had * 11 )); then
    mkdir -p "$kernels" && cp -- "$kernel" "$kernels/$name.$$" && mv -- "$kernels/$name.$$" "$kernels/$name" \
      || { rm -f -- "$kernels/$name.$$"; return 0; }
  fi
  grep -qxF "$run_defines $name" "$kernels_used" 2>/dev/null && return 0
  { awk -v defines="$run_defines" '$1 != defines' "$kernels_used" 2>/dev/null; echo "$run_defines $name"; } \
    > "$kernels_used.$$" && mv -- "$kernels_used.$$" "$kernels_used"
}

# Whether $1 is the whole name of a run's temporary folder, as mktemp makes it, its guard's pid then in BASH_REMATCH[1].
run_named() { [[ $1 =~ ^guarded-test-run\.([0-9]+)\.[A-Za-z0-9]{6}$ ]]; }

# Prints `<pid> <run's folder>` of each program of this user's whose command names a browser's profile, a
# --user-data-dir, inside a folder in the folder $1 (L750). It reads each command whole, as ps shows it, since Chromium
# joins the words of its own into one.
browsers_in() {
  ps -u "$(id -u)" -ww -o pid=,args= | profile="--user-data-dir=$1/" awk '
    BEGIN { profile = ENVIRON["profile"] }
    (at = index($0, profile)) {
      run = substr($0, at + length(profile))
      if (sub(/\/.*/, "", run)) print $1, run
    }'
}

# Prints the pids of those of the runs whose folders in $1 are named after it.
browsers_of() {
  local root=$1
  shift
  browsers_in "$root" | runs="$*" awk '
    BEGIN { n = split(ENVIRON["runs"], named, " "); for (i = 1; i <= n; i++) wanted[named[i]] = 1 }
    $2 in wanted && NF == 2 { print $1 }'
}

# Ends the browsers of the runs whose folders in $1 are named after it, by their pids (L750): asked first, and killed
# once five seconds passed. It ends nothing unless each is a run's whole name: with no folder made for the run, both
# words are empty, and every browser of yours has its profile under `/`.
end_browsers() {
  local pids found name since=$SECONDS
  (( $# > 1 )) || return 0
  for name in "${@:2}"; do
    run_named "$name" || return 0
  done
  pids=($(browsers_of "$@"))
  found=${#pids[@]}
  (( found )) || return 0
  kill -TERM "${pids[@]}" 2>/dev/null
  while (( ${#pids[@]} && SECONDS <= since + 10 )); do
    (( SECONDS > since + 5 )) && kill -KILL "${pids[@]}" 2>/dev/null
    sleep 0.2
    pids=($(browsers_of "$@"))
  done
  echo "GUARD: ended $(( found - ${#pids[@]} )) programs of browsers that runs left behind as they ended" | tee -a "$log" >&2
}

# Whether the run whose temporary folder is named $1 is no longer going (S592): the name is whole, its guard, by the pid
# in it, has ended, and its scope, its id ending in that pid, is no longer going.
run_over() {
  run_named "$1" || return 1
  local guard=${BASH_REMATCH[1]}
  kill -0 "$guard" 2>/dev/null && return 1
  ! scope_going "$guard"
}

# Deletes the folders in memory that a guard killed outright left (S592), in guarded-test-<uid>, the guards' own folder
# in memory, when it's in RAM, so on Linux, whatever folder this run's GUARD_TMP_ROOT names: each
# guarded-test-run.<pid>.XXXXXX, its name whole as mktemp makes it, a name no other tool's folder takes, this user's,
# whose guard, by that pid, has ended, and whose scope, its id ending in that pid, is no longer going. A folder of
# another name stays, as does all in a folder GUARD_TMP_ROOT names, which others may share. The browsers of such runs
# end first, those whose folder has gone too (L750): one still running writes in its folder, which makes it again.
prune_memory() {
  local folder run over="" n=0
  [[ -n $memory_root && -d $memory_root ]] && in_ram "$memory_root" || return 0
  for run in $(browsers_in "$memory_root" | cut -d' ' -f2 | sort -u); do
    run_over "$run" && over="$over $run"
  done
  [[ -n $over ]] && end_browsers "$memory_root" $over
  for folder in "$memory_root"/guarded-test-run.*; do
    [[ -d $folder && ! -L $folder && -O $folder ]] && run_over "${folder##*/}" || continue
    rm -rf -- "$folder" && n=$(( n + 1 ))
  done
  (( n )) && echo "GUARD: deleted ${n} temporary folders in memory of runs no longer going, left by guards killed outright" | tee -a "$log" >&2
  return 0
}

# Serverpod's test tools give each test process its own SQLite file beside the configured one,
# sp_test_<pid>_<token>.db, and delete it with its -wal, -shm and -journal files when the process shuts its server
# down. A process killed or stopped before that leaves them behind, so after each run the working directory's files of
# test processes no longer running are deleted.
prune_test_databases() {
  local f p n=0
  for f in "$PWD"/sp_test_*.db "$PWD"/sp_test_*.db-wal "$PWD"/sp_test_*.db-shm "$PWD"/sp_test_*.db-journal; do
    [[ -e $f ]] || continue
    p=${f##*/sp_test_}; p=${p%%_*}
    [[ $p =~ ^[0-9]+$ ]] || continue
    kill -0 "$p" 2>/dev/null && continue
    rm -f -- "$f" && n=$(( n + 1 ))
  done
  (( n )) && echo "GUARD: deleted ${n} files of test databases whose test process had ended" | tee -a "$log" >&2
  return 0
}

# Prints each failure in a test log: its test, its message without the stack, and where the expectation failed.
# A widget test's exception block comes before its failing line, so that line is not reported twice. A line is read
# through a leading `[<batch>] `, as tool/ci/app.sh names its batches' lines, whose lines come between each other's
# (S538): each batch is read apart, and each failure is printed whole once its batch's next test line, or the log's
# end, closes it.
digest() {
  awk -v max=8 '
    function header(line) { sub(/^[0-9]+:[0-9]+ [^:]*: /, "", line); sub(/ \[E\]$/, "", line); return line }
    function say(line) { held[b] = held[b] line "\n" }
    function flush(of) { printf "%s", held[of]; held[of] = "" }
    {
      b = ""
      if (match($0, /^\[[^ ]+\] /)) { b = substr($0, 2, RLENGTH - 3); $0 = substr($0, RLENGTH + 1) }
      if (!(b in seen)) { seen[b] = 1; order[++batches] = b }
    }
    caught[b] { caught[b] = 0; sub(/^ +/, ""); if (shown[b]) say("  at " $0); next }
    /EXCEPTION CAUGHT BY/ {
      flush(b); reported[b] = 1; exc[b] = 1; n[b] = 0
      shown[b] = ++failures <= max
      if (shown[b]) say("--- " header(test[b]))
      next
    }
    exc[b] && /^When the exception was thrown/ { exc[b] = 0; next }
    exc[b] { if (shown[b] && n[b]++ < 8) say("  " $0); next }
    /^This was caught by the test expectation/ { caught[b] = 1; next }
    /^[0-9]+:[0-9]+ \+[0-9]+.*\[E\]$/ {
      flush(b); test[b] = $0; err[b] = 0
      if (reported[b]) { reported[b] = 0; next }
      err[b] = 1; n[b] = 0
      shown[b] = ++failures <= max
      if (shown[b]) say("--- " header($0))
      next
    }
    /^[0-9]+:[0-9]+ \+[0-9]+/ { flush(b); test[b] = $0; err[b] = 0; next }
    /^Failing tests:/ { for (i = 1; i <= batches; i++) flush(order[i]); listing = 1; err[b] = 0; print; next }
    listing && /^  / { if (++listed <= 30) print; next }
    listing { listing = 0 }
    err[b] && shown[b] && n[b] < 8 && !/^ *(#[0-9]|package:|dart:|<asynchronous|\(elided)|^ *$/ { n[b]++; say($0) }
    END {
      for (i = 1; i <= batches; i++) flush(order[i])
      if (failures > max) print "... " failures - max " more failures in the log"
    }
  ' "$1"
}

# Whether process group $1, whose leader started at $2 by started_at, is there. A leader that started at another time is
# another program its pid went to since, which the system gives no pid of a group still there.
group_there() {
  local since
  if since=$(started_at "$1"); then
    [[ $since == "$2" ]]
    return
  fi
  ps -A -o pgid=,stat= | awk -v g="$1" '$1 == g && $2 !~ /^Z/ {found = 1} END {exit !found}'
}

# The other runs going at time $1, a line each as the ledger's (S765). A run counts while its process group is there, by
# its own file, $going/<id>, deleted here once it isn't or the machine started again; its lease is only for the guards
# from before S765, renewed here for it, as they count by leases and drop from the ledger a line whose lease ran out.
# So the file, which they don't know, is a run's record, and one of theirs, a line whose fifth field isn't `group`,
# counts until its lease runs out.
runs_going() {
  local file oid oboot opid osince oexpect ocpus ostarted olabel
  for file in "$going"/*; do
    oid=${file##*/}
    [[ -e $file && $oid != "$id" ]] || continue
    read -r oboot opid osince oexpect ocpus ostarted olabel < "$file"
    if [[ $oboot == "$boot" ]] && group_there "$opid" "$osince"; then
      echo "$oid $oexpect $(( $1 + lease_seconds )) $ocpus group $olabel $ostarted"
    else
      rm -f -- "$file"
    fi
  done
  awk -v now="$1" -v id="$id" '$5 != "group" && $3 >= now && $1 != id' "$ledger_file"
}

# Says how many runs, $1, stand before this one, and when it is due, or since when, at time $2.
standing() {
  local who=none
  (( $1 )) && who=$1
  if (( $1 == 1 || $1 == 0 )); then who="$who stands"; else who="$who stand"; fi
  if (( $2 >= due_at )); then
    echo "${who} before it, due since ${due_clock}"
  else
    echo "${who} before it, due at ${due_clock}"
  fi
}

# Reads the line of the runs waiting for room as it stands at time $1, kept in $now: the places of the others that
# still hold, in $waiters, a line each; until when this run's own does, in $place, 0 for none; and how many stand before
# this run, those of a higher weight in $heavier, and those of its own that are due and came before it, by the second
# they came and then by id, in $due. Every run that waits reads it over and over, so it starts no program (S872). The
# file is only ever replaced whole, so it can be read without the lock.
read_line() {
  local oid oweight oexpiry oarrived odue words
  now=$1
  waiters=""; place=0; heavier=0; due=0
  while read -r oid oweight oexpiry oarrived odue words; do
    [[ -n $oexpiry && $oweight$oexpiry != *[!0-9]* ]] || continue
    if [[ $oid == "$id" ]]; then
      place=$oexpiry
      continue
    fi
    (( oexpiry >= now )) || continue
    waiters+="$oid $oweight $oexpiry $oarrived $odue $words"$'\n'
    if (( oweight > weight )); then
      heavier=$(( heavier + 1 ))
    elif (( oweight == weight )) && [[ -n $odue && $oarrived$odue != *[!0-9]* ]] && (( odue <= now )) \
      && { (( oarrived < arrived )) || { (( oarrived == arrived )) && [[ $oid < $id ]]; }; }; then
      due=$(( due + 1 ))
    fi
  done 2>/dev/null < "$waiting_file"
}

# Whether another run stands before this one, in the line as read_line read it.
behind() { (( heavier + due )); }

# Says which run stands before this one.
why_behind() {
  if (( heavier )); then
    echo "a land waits for room first; $(standing $(( heavier + due )) "$now")"
  else
    echo "a run that came before it is due; $(standing "$due" "$now")"
  fi
}

# Rewrites the ledger under its lock, dropping the runs no longer going. Each line is
# `id expected_mb expiry cpu_cap group label started`; guards from before S765 write 0 for `group`, and those that
# predate the machine-resource rule no `started`. Each run also keeps `expected_disk_mb disk_mb` in
# $state/disk/<id>, and `boot pid since expected_mb cpu_cap started label` in $going/<id>, whose process group is pid's:
# its guard's own process until its command starts. `reserve <idle hundredths>` adds this run when the machine has room
# for it and prints its starting CPU cap, the idle CPUs unread with GUARD_CPU_WAIT=0; `renew` refreshes its lease and
# `release` removes it, unless its command is still there.
# The runs waiting for room keep `id weight expiry arrived due label` in $waiting_file, guards that predate the due rule
# `id weight expiry label`: `reserve` refuses a run while one of a higher weight waits, or one of its own weight that
# is due and came before it ([read_line]), and keeps a refused run's own line there for wait_seconds; a run that
# reserves or releases drops it. `place` only keeps this run's line there, for wait_seconds more (S872). `turn` changes
# nothing, and prints how many runs stop before this one when the memory is short, each one going of a lower weight or
# of an older guard, each of its own weight that started later, and one that stopped for it within a turn, and how many
# are going in all (S801).
ledger() {
  (
    # A `reserve` comes with it taken ([reserve]).
    [[ $1 == reserve ]] || lock_8
    : >> "$ledger_file"
    : >> "$waiting_file"
    # Keeps the waiting runs' places, with this run's own when it waits.
    wait_here() {
      {
        printf '%s' "$waiters"
        (( $1 )) && echo "$id $weight $((now + wait_seconds)) $arrived $due_at $label"
      } > "$waiting_file.tmp"
      mv "$waiting_file.tmp" "$waiting_file"
    }
    if [[ $1 == place ]]; then
      read_line "${EPOCHSECONDS:-$(date +%s)}"
      wait_here 1
      exit 0
    fi
    read_line "$(date +%s)"
    others=$(runs_going "$now")
    # Writes the ledger: the other runs going, and this one's line when it's given, as a run that waits has none.
    write_ledger() {
      {
        [[ -n $others ]] && printf '%s\n' "$others"
        [[ -n ${1:-} ]] && printf '%s\n' "$1"
      } > "$ledger_file.tmp"
      mv "$ledger_file.tmp" "$ledger_file"
    }
    if [[ $1 == turn ]]; then
      # Later by the second each started in its line here, this one's too, as every guard reads it, and then by id. One
      # whose label says no weight counts under every weight: its guard is an older one, which stops it at its first
      # short sample whatever else is going, so what it gives back comes first.
      mine=$(awk -v id="$id" '$1 == id {print $7}' "$ledger_file")
      sooner=0
      runs=1
      while read -r oid _ _ _ _ olabel ostarted; do
        [[ -z $oid ]] && continue
        runs=$(( runs + 1 ))
        oweight=0
        [[ $olabel =~ ^([0-9]+): ]] && oweight=${BASH_REMATCH[1]}
        ostarted=${ostarted##* }
        [[ $ostarted =~ ^[0-9]+$ ]] || ostarted=0
        if (( oweight < weight || (oweight == weight && ostarted > ${mine:-$started}) )) \
          || { (( oweight == weight && ostarted == ${mine:-$started} )) && [[ $oid > $id ]]; }; then
          sooner=$(( sooner + 1 ))
        fi
      done <<< "$others"
      # One that stopped for it has left the ledger, and what it gave back has its samples to show too.
      if read -r stopped_at 2>/dev/null < "$short_file" && [[ $stopped_at =~ ^[0-9]+$ ]] \
        && (( now - stopped_at < turn_samples * sample )); then
        sooner=$(( sooner + 1 ))
      fi
      echo "$sooner $runs"
      exit 0
    fi
    if [[ $1 == reserve ]] && (( wait_room )) && behind; then
      why_behind
      write_ledger
      wait_here 1
      exit 1
    fi
    if [[ $1 == reserve ]]; then
      growth=0
      writing=0
      ramping=0
      while read -r oid oexpect _ ocpus _ _ ostarted; do
        [[ -z $oid ]] && continue
        used=$(run_held_mb "$oid")
        (( oexpect > used )) && growth=$(( growth + oexpect - used ))
        # The last word: an older guard's log may have spaces in its name (S801).
        ostarted=${ostarted##* }
        [[ $ostarted =~ ^[0-9]+$ ]] && (( now - ostarted < ramp_seconds )) && ramping=$(( ramping + ocpus ))
        if read -r odisk otaken 2>/dev/null < "$state/disk/$oid"; then
          (( odisk > otaken )) && writing=$(( writing + odisk - otaken ))
        fi
      done <<< "$others"
      for file in "$state"/disk/*; do
        [[ -e $file ]] || continue
        grep -q "^${file##*/} " <<< "$others" || rm -f -- "$file"
      done
      avail=$(available_mb)
      read_drives
      drives=$(drives_now)
      room=$(disk_room_mb "$drives")
      over=$(disks_short "$drives")
      # With GUARD_CPU_WAIT=0 the run waits for no CPU and starts at its own cap.
      cpus_short=0
      cpu_need=""
      if (( cpu_wait )); then
        free=$(( $2 - ramping * 100 ))
        (( free < min_cpus * 100 )) && cpus_short=1
        cpu_need="needs ${min_cpus} of ${cpus} CPUs with $(( $2 / 100 )) idle, ${ramping} starting; "
      fi
      if (( wait_room )) && { (( avail < expect_mb + growth + min_mb || cpus_short \
        || room < expect_disk_mb + writing + min_disk_mb )) || [[ -n $over ]]; }; then
        echo "needs ${expect_mb} MB with ${avail} MB free, the runs going may grow ${growth} MB and ${min_mb} MB stay free; ${cpu_need}needs ${expect_disk_mb} MB of disk with ${room} MB of room, the runs going may write ${writing} MB and ${min_disk_mb} MB stay free${over:+; $over}; $(standing 0 "$now")"
        write_ledger
        wait_here 1
        exit 1
      fi
      start_cpus=$cpus
      if (( cpu_wait )); then
        start_cpus=$(( free / 100 ))
        (( start_cpus > cpus )) && start_cpus=$cpus
        (( start_cpus < 1 )) && start_cpus=1
      fi
      echo "$start_cpus"
      cpu_cap=$start_cpus
      echo "$expect_disk_mb 0" > "$disk_file"
    fi
    # A command its guard couldn't stop still counts, by its group, till a later look finds that gone.
    if [[ $1 == release ]] && { [[ $group == "$$" ]] || ! group_there "$group" "$group_since"; }; then
      write_ledger
      rm -f -- "$disk_file" "$going/$id"
    else
      write_ledger "$id $expect_mb $((now + lease_seconds)) $cpu_cap group $label ${started:-$now}"
      echo "$boot $group $group_since $expect_mb $cpu_cap ${started:-$now} $label" > "$going.tmp"
      mv "$going.tmp" "$going/$id"
    fi
    wait_here 0
  ) 8>"$state/ledger.lock"
}

# The ledger's `reserve`, for the guard's child, which it takes the place of ([apart], [limited]): it looks at the disks and
# the other runs' scopes. Its limit counts from the lock on, as the line for the lock is no look of its own (L762).
reserve() {
  exec 8>"$state/ledger.lock"
  lock_8
  limited ledger reserve "$1"
}

# Records what this run has taken of the disk so far.
took_disk() {
  echo "$expect_disk_mb $1" > "$disk_file.tmp" && mv -- "$disk_file.tmp" "$disk_file"
}

# Appends this run's memory and disk peaks to the history, keeping its last 500 lines and, beyond them, the last five of
# each name's (GUARD_KEY), marked `named` after its disk: a land's step runs too seldom to stay among the members' many
# runs, whose last 500 span about half a day (S537). So do the last of each profile's with no name that size its new
# ones, and the last of each kind's (S801), those with their files in memory and on disk apart (S797).
remember() {
  (( ${1:-0} > 0 )) || return 0
  (
    lock_8
    {
      [[ -r $history_file ]] && cat "$history_file"
      if [[ -n $named ]]; then
        echo "$profile $key $1 $(date +%s) $2 named"
      else
        echo "$profile $key $1 $(date +%s) $2 $files_at $kind"
      fi
    } | awk -v keep=500 -v each=5 -v unseen="$unseen_runs" -v of_kind="$kind_runs" -v unsaid="$usual_files" '
      {
        line[NR] = $0
        named[NR] = $6 == "named"
        of[NR] = $1 " " (named[NR] ? $2 : $6 == "" ? unsaid : $6)
        kind[NR] = named[NR] ? "" : $7
      }
      END {
        for (i = NR; i >= 1; i--) {
          if (i > NR - keep) kept[i] = 1
          if (++seen[named[i], of[i]] <= (named[i] ? each : unseen)) kept[i] = 1
          if (kind[i] != "" && ++kinds[of[i], kind[i]] <= of_kind) kept[i] = 1
        }
        for (i = 1; i <= NR; i++) if (i in kept) print line[i]
      }' > "$history_file.tmp"
    mv "$history_file.tmp" "$history_file"
  ) 8>"$state/ledger.lock"
}

: > "$log"
prune_memory
next_note=0
boot=$(boot_now)
group_since=$(started_at "$group")
# The run comes into the line now, and is due once it has waited due_seconds.
arrived=$(date +%s)
due_at=$(( arrived + due_seconds ))
due_clock=$(clock_at "$due_at")
# A guard that ends while it waits gives up its place at once, once its look at the machine, which may hold the ledger's
# lock, has ended with it.
trap 'end_child; rm -f -- "$said"; ledger release' EXIT
while :; do
  nap=3
  # The time comes from bash itself where it tells it, from 5.0 on: a Mac's 3.2 asks date.
  if (( wait_room )) && { read_line "${EPOCHSECONDS:-$(date +%s)}"; behind; }; then
    # Others stand before it: it looks again, the later the more they are, and keeps its place with ten seconds left of
    # it at the least by then (S872).
    nap=$(( heavier + due ))
    (( nap < 3 )) && nap=3
    (( nap > 10 )) && nap=10
    (( place < now + nap + 10 )) && apart ledger place
    (( SECONDS >= next_note )) && note=$(why_behind)
  else
    size_run
    idle=0
    (( cpu_wait )) && idle=$(idle_now)
    apart reserve "$idle"
    got=$?
    IFS= read -r note < "$said"
    (( got )) || break
    # 1 says why it waits: anything else is a look that didn't come through.
    (( got > 1 )) && note="its look at the machine didn't come through, in ${look_seconds} s at most"
  fi
  if (( SECONDS >= next_note )); then
    echo "GUARD: waiting for room: ${note}" | tee -a "$log" >&2
    next_note=$((SECONDS + 60))
  fi
  # Waited on, so an INT to the guard alone, as a land's stop sends it first, ends it: with no trap of its own yet, bash
  # drops one that comes as it runs a program (L762). A TERM always ends it here.
  sleep "$nap" &
  wait "$!"
done
cpu_cap=$note
read_drives
started=$(date +%s)
waited=$SECONDS

# Named by this guard's pid, so a run that starts after this guard was killed outright knows it is no longer going.
run_tmp=$(mktemp -d "$tmp_root/guarded-test-run.$$.XXXXXX")
tmp_on_disk=1
in_ram "$run_tmp" && tmp_on_disk=0
# Where Flutter keeps the working directory's kernels, and the run's own settings and build folders in memory (S760).
# $kernels_used names, for each set of defines the tree's runs had, the kernel they used, a line each.
kernels=$PWD/build/test_cache/build
kernels_used=$PWD/build/test_cache/kernels_used
run_settings=""
run_build=""
run_defines=""
run_kernel=""
mem_log="${log%.log}.mem.tsv"
peak_rss=0; low_avail=999999; peak_tmp=0; peak_load=0; peak_run=0; first_cap=$cpu_cap
peak_disk=0; low_room=999999999; killed=0; killed_for=""; killed_short=0; oom_kills=0; cut=0

# Waits for the reader of the run's output (GUARD_ECHO) to have written it all: it ends once nothing of the run, stopped
# by now, holds its pipe open. One still there after five seconds, as with a run that never opened it, is ended.
end_echo() {
  [[ -n ${echo_pid:-} ]] || return 0
  local tenths=0
  while kill -0 "$echo_pid" 2>/dev/null && (( tenths < 50 )); do
    sleep 0.1
    tenths=$(( tenths + 1 ))
  done
  kill "$echo_pid" 2>/dev/null
  wait "$echo_pid" 2>/dev/null
  rm -f -- "$run_out"
  echo_pid=""
}

cleanup() {
  local status=$?
  trap - EXIT
  trap '' INT TERM
  set +m
  end_child
  rm -f -- "$said"

  if stop_run; then
    end_browsers "${run_tmp%/*}" "${run_tmp##*/}"
    # A run killed or cut short may have left its kernel half written.
    (( killed || cut || status > 128 )) || kernel_to_tree
    unlink_run "${run_tmp##*/}"
    rm -rf -- "$run_tmp"
  else
    echo "GUARD: could not stop ${scope}; keeping ${run_tmp}" | tee -a "$log" >&2
    status=1
  fi
  end_echo
  (( killed_short )) && date +%s > "$short_file"
  ledger release
  # A run cut short would teach the next ones too little.
  (( killed || cut || status == 130 || status == 143 )) || remember "$peak_run" "$peak_disk"
  prune_test_cache
  prune_test_databases

  echo "GUARD SUMMARY: exit=${status} oom_kills=${oom_kills} profile=${profile} cap_mb=${cap_mb} expected_mb=${expect_mb} peak_run_mb=${peak_run} cpus=${cpus} cpu_cap=${first_cap}-${cpu_cap} waited_s=${waited} peak_tester_rss_mb=${peak_rss} lowest_available_mb=${low_avail} peak_run_tmp_mb=${peak_tmp} peak_load1=${peak_load} expected_disk_mb=${expect_disk_mb} peak_disk_mb=${peak_disk} lowest_disk_room_mb=${low_room}" | tee -a "$log"
  (( status != 0 )) && digest "$log"
  exit "$status"
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
printf 'time\tavailable_mb\ttester_rss_mb\ttesters\trun_tmp_mb\tload1\trun_mb\tcpu_cap\tdisk_mb\tdisk_room_mb\n' > "$mem_log"
contain
# What it prints counts though it fails, as du does where one of the folders isn't there. Nothing while the look said
# nothing: they count from the first that does, so none of them is the run's.
builds_start=""
apart limited builds_mb
read -r builds_start < "$said"
builds_now=$builds_start
# The run's output goes to its log, or with GUARD_ECHO, into a pipe whose reader writes it to the log and to the guard's
# own output as it comes (S537).
run_out=$log
echo_pid=""
if (( echo_output )); then
  run_out=$state/echo.$id
  mkfifo -- "$run_out" || exit 2
  tee -a -- "$log" < "$run_out" &
  echo_pid=$!
fi
# dart test starts as tool/ci's scripts start theirs (S754): tool/ci/server.sh says what of Dart's the switch is for.
if [[ ${1:-} == dart && ${2:-} == test ]]; then
  shift 2
  set -- dart --max-polymorphic-checks=1 test "$@"
fi
# The run copies the kernel itself, in its cgroup and with its lease renewed: a busy disk can take a minute over it.
if (( ! tmp_on_disk )) && tests_flutter "$@"; then
  apart limited kernel_to_memory "$@" && {
    IFS= read -r flutter_settings
    IFS= read -r run_settings
    IFS= read -r run_build
    read -r run_defines
    IFS= read -r run_kernel
  } < "$said"
  [[ -n $run_kernel ]] \
    && set -- /bin/sh -c 'cp -p -- "$1" "$2"; shift 2; exec "$@"' guard-kernel "$kernels/$run_kernel" "$run_build/" "$@"
fi
# What starts from here on carries this shell's coredump_filter (core(5)), and with an empty one a crash dumps none of
# the program's memory (L749). Where there's none to write, as on a Mac, the run starts as it is.
(( dumps )) || { echo 0 > /proc/self/coredump_filter; } 2>/dev/null
# Passes the INT on to the run, cut short, once (S537): a run its land stopped is no whole run to size the next on.
cut_short() {
  (( cut )) && exit 130
  cut=1
  # A run with no process group of its own yet hasn't started, and never does ([stop_run]); one whose group has gone
  # ended.
  kill -INT -- "-$pid" 2>/dev/null || exit 130
  echo "GUARD: an INT, passed on to the run, which is cut short" | tee -a "$log" >&2
}
# Till here a stop ends the guard where it stands, so nothing starts after one (L762). It's held back while the run
# starts alone, so the cleanup knows the run.
interrupted=0
trap 'interrupted=130' INT
trap 'interrupted=143' TERM
(( interrupted != 0 )) && exit "$interrupted"
# Git run in a test's temp folder finds no repository around it, as it would
# under /tmp: the temp root may sit inside this one.
launch "$@"
pid=$!
trap cut_short INT
trap 'exit 143' TERM
(( interrupted != 0 )) && exit "$interrupted"
# The run counts by its own process group from here on, whatever becomes of its guard.
apart started_at "$pid" && read -r group_since < "$said" || group_since=-
group=$pid
apart ledger renew

# Kills the run for the reason given; `room` after it says the reason is this machine's room (GUARD_ROOM).
kill_run() {
  echo "GUARD: $1, killing the run" | tee -a "$log" >&2
  [[ -n ${GUARD_STOPPED:-} ]] && printf '%s\n' "$1" > "$GUARD_STOPPED"
  [[ ${2:-} == room && -n ${GUARD_ROOM:-} ]] && printf '%s\n' "$1" > "$GUARD_ROOM"
  killed=1
  killed_for=$1
  kill -TERM -- "-$pid" 2>/dev/null; sleep 5; kill -KILL -- "-$pid" 2>/dev/null
}

# Whether this run is the one to stop now that the memory is short, and why, in $short_for (S801). Of the runs of the
# lowest weight, the one that started last stops at its first short sample, and each next one once the memory stayed
# short for $turn_samples samples more for each before it, whatever became of their guards: one stopped gives its memory
# back first.
short_samples=0
short_turn=0
short_for=""
my_turn() {
  local sooner runs
  if (( short_samples == 0 )); then
    apart ledger turn
    read -r sooner runs < "$said"
    short_turn=$(( sooner * turn_samples ))
    short_for=""
    (( runs > 1 )) && short_for=", and of the ${runs} runs going, this one started last at the lowest weight"
    (( sooner )) && short_for=" still, after the turn of ${sooner} lighter or started later"
  fi
  short_samples=$(( short_samples + 1 ))
  (( short_samples > short_turn ))
}

# Takes a sample of the machine and the run, and prints it: when and its figures on a line, and then, on a line each,
# empty where there's none, the run's cgroup, why it's past its cap, and why a drive stops it.
look() {
  local avail oom_now tmp_mb load disk_mb drives room quiet=0
  avail=$(available_mb)
  sample_run
  oom_now=$(oom_kills_now)
  tmp_mb=$(du -sm "$run_tmp" 2>/dev/null | cut -f1)
  load=$(load_now)
  disk_mb=$(( tmp_on_disk * ${tmp_mb:-0} + (builds_now > builds_start ? builds_now - builds_start : 0) ))
  drives=$(drives_now)
  room=$(disk_room_mb "$drives")
  awk -v a="$load" -v b="$peak_load" 'BEGIN {exit !(a > b)}' && peak_load=$load
  if (( quiet_limit > 0 )); then
    quiet=$(mtime_of "$log" 2>/dev/null || date +%s)
    quiet=$(( $(date +%s) - quiet ))
  fi
  echo "$(date +%T) ${avail:-0} ${rss:-0} ${count:-0} ${tmp_mb:-0} ${load:-0} ${run_mb:-0} $disk_mb ${room:-0} ${oom_now:-0} $peak_load $quiet"
  echo "$cgroup"
  echo "$(over_cap)"
  echo "$(drive_over "$drives")"
}

# Follows what the run takes of the disk and the CPUs that free up, once a renewal of its lease, and prints what its
# builds hold, its CPU cap, and the CPUs' ticks the next one counts from.
follow() {
  builds_now=$(builds_mb)
  took_disk "$disk_mb"
  cap_follow
  echo "$builds_now $cpu_cap ${ticks:-}"
}

cgroup=""
disk_mb=0
cap_start
next_renewal=$((SECONDS + 15))
# Once the run is cut short, the guard only waits for its end, as it writes its report: nothing more starts here (L762).
while (( ! cut )) && kill -0 "$pid" 2>/dev/null; do
  # A look that didn't come through says nothing of the run: the next one does.
  if apart limited look && (( ! cut )); then
    {
      read -r at avail rss count tmp_mb load run_mb disk_mb room oom_now peak_load quiet
      IFS= read -r cgroup
      IFS= read -r over_run
      IFS= read -r over_drive
    } < "$said"
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$at" "$avail" "$rss" "$count" "$tmp_mb" "$load" "$run_mb" "$cpu_cap" "$disk_mb" "$room" >> "$mem_log"
    (( oom_now > oom_kills )) && oom_kills=$oom_now
    (( rss > peak_rss )) && peak_rss=$rss
    (( avail < low_avail )) && low_avail=$avail
    (( tmp_mb > peak_tmp )) && peak_tmp=$tmp_mb
    (( run_mb > peak_run )) && peak_run=$run_mb
    (( disk_mb > peak_disk )) && peak_disk=$disk_mb
    (( room < low_room )) && low_room=$room
    if [[ -n $over_run ]]; then
      kill_run "$over_run"
      break
    fi
    if (( avail >= min_mb )); then
      short_samples=0
    elif my_turn; then
      killed_short=1
      kill_run "MemAvailable ${avail} MB < ${min_mb} MB${short_for}" room
      break
    fi
    if (( room < min_disk_mb )); then
      kill_run "disk room ${room} MB < ${min_disk_mb} MB" room
      break
    fi
    if [[ -n $over_drive ]]; then
      kill_run "$over_drive" room
      break
    fi
    if (( quiet_limit > 0 && quiet >= quiet_limit )); then
      kill_run "the log got nothing for ${quiet} s, as a test spinning past its timeout does"
      break
    fi
  fi
  if (( ! cut && SECONDS >= next_renewal )); then
    apart ledger renew
    (( ! cut )) && apart limited follow && read -r builds_now cpu_cap ticks < "$said"
    [[ -n $builds_start ]] || builds_start=$builds_now
    next_renewal=$((SECONDS + 15))
  fi
  (( cut )) && break
  # Waited on, so an INT or a TERM is taken as it comes, never a sample later (S537).
  sleep "$sample" &
  napping=$!
  wait "$napping" 2>/dev/null
  kill "$napping" 2>/dev/null
done
wait "$pid"; status=$?
if (( cut )); then
  echo "GUARD: the run was cut short by an INT, so it fails with 130 whatever its command returned (${status})" | tee -a "$log" >&2
  status=130
elif (( killed && status == 0 )); then
  echo "GUARD: the guard killed the run, so it fails with 137 whatever its command returned (${status}): ${killed_for}" | tee -a "$log" >&2
  status=137
elif (( killed )); then
  echo "GUARD: the guard killed the run, so it fails with its command's own exit (${status}): ${killed_for}" | tee -a "$log" >&2
fi
# The scope's own record says whether the kernel killed anything in the run, whatever its command returned.
apart oom_kills_now
read -r oom_now < "$said"
(( oom_now > oom_kills )) && oom_kills=$oom_now
apart oom_ended && (( oom_kills == 0 )) && oom_kills=1
# A run cut short teaches the next ones nothing, so what it took of the disk isn't looked at again.
(( cut )) || { apart limited builds_mb; read -r builds_now < "$said"; }
[[ -n $builds_start ]] || builds_start=$builds_now
disk_mb=$(( tmp_on_disk * ${tmp_mb:-0} + (builds_now > builds_start ? builds_now - builds_start : 0) ))
(( disk_mb > peak_disk )) && peak_disk=$disk_mb
if (( oom_kills > 0 )); then
  echo "GUARD: the out-of-memory killer stopped ${oom_kills} process(es) in the run at its ${max_memory} cap, so it fails with 137 whatever its command returned (${status}); rerun with a larger GUARD_PROFILE or MAX_MEMORY" | tee -a "$log" >&2
  status=137
elif (( status == 137 && !killed && ${#cap[@]} > 0 )); then
  echo "GUARD: exit 137 usually means the run hit its ${max_memory} cap; rerun with a larger GUARD_PROFILE or MAX_MEMORY" | tee -a "$log" >&2
fi
if (( status != 0 )) && awk -v a="$peak_load" -v b="$cores" 'BEGIN {exit !(a > b)}'; then
  echo "GUARD WARNING: the load reached ${peak_load} on ${cores} CPUs; the failure may come from the load, not the code" | tee -a "$log" >&2
fi
exit "$status"
