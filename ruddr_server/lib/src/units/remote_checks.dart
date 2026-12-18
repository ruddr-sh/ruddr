import 'team_settings.dart';

// A checker on another machine (S281; SPEC §19, Checkers, a pool): what
// asks its host whether it takes a land, and what runs a land's check
// there, reached over SSH, in the checker's folder, its log brought back,
// while the commit, the push and the after-steps stay here.

/// What `ssh` is given beside its destination on every call to a host
/// (S281): no prompt, as nobody answers one; a connection given up after
/// 15 seconds; and one that hears nothing for a minute ended, as a host
/// that sleeps or leaves mid-check never says so.
const sshOptions = [
  '-o',
  'BatchMode=yes',
  '-o',
  'ConnectTimeout=15',
  '-o',
  'ServerAliveInterval=15',
  '-o',
  'ServerAliveCountMax=4',
];

/// What a checker's host said when asked whether it takes a land (S281):
/// its answer, that it does or why it doesn't (S438; [HostAnswer]), in its
/// words; and, for one whose checks can never fit its memory by its
/// checker's settings, their figures (S438; [HostMisfit]), else null.
typedef HostSaid = ({HostAnswer answer, String words, HostMisfit? misfit});

/// Whether a checker's host takes a land (S281), as its answer says.
extension HostSaidTakes on HostSaid {
  bool get takes => answer == HostAnswer.idle;
}

/// What a checker's host answered (S438): that it takes a land, or why it
/// takes none. Its words' figures change from one ask to the next, its
/// answer only as what holds there changes, which the log says once.
enum HostAnswer {
  /// It takes a land: it's idle.
  idle,

  /// It couldn't be reached, didn't answer in time, or couldn't be asked.
  away,

  /// Its folder holds what isn't a checker's.
  notOurs,

  /// It said what isn't an answer.
  unread,

  /// Its checker has no guard words to tell what its checks expect.
  unguarded,

  /// Its checks never fit its memory ([HostMisfit]).
  misfit,

  /// Its load is at its rule's or above.
  busy,

  /// Its free memory doesn't cover what its checks expect and what its
  /// guard keeps free.
  short,

  /// A check of its didn't end there: its host went away mid-check, its
  /// prepare failed, or its guard stopped it.
  dropped,
}

/// The figures of a host whose checks never fit it (S438): the MB its
/// checks expect, the MB its guard keeps free, and its memory, the MB it
/// has, no more than the two together, so it never has the room to take a
/// land, however idle it is.
typedef HostMisfit = ({int expects, int keeps, int total});

/// How a checker's host is asked whether it takes a land (S281), as `sh`
/// reads it there, given its folder and its checker's guard's settings, as
/// [guardSettingsOf] reads them in its guard words, here: its profile, its
/// history's folder, its memory cap and the memory it keeps free, each
/// empty when unset. It runs nothing of the guard's words. It says
/// `not-ours` for a folder that holds what isn't a checker's: one Ruddr
/// didn't make, neither missing nor empty. Else
/// `checker <load> <free MB> <expected MB> <kept free MB> <memory MB>`:
/// its one minute load; its free memory, as Activity Monitor counts it on
/// a Mac, its RAM less what its apps, the kernel and the compressor hold
/// (S271's MacReader), and `MemAvailable` on Linux; the memory its checks
/// expect, the coordinator's rule (SPEC §19): the highest of its guard's
/// profile's last five runs in the guard's history there, and a quarter
/// more, from 512 MB to its cap, as its guard bounds what a run expects
/// (S438), or its cap while it has none; the memory its guard keeps free;
/// and the memory it has (S438), a Mac's RAM, `MemTotal` on Linux. Its
/// settings default as the guard's own: `GUARD_PROFILE`, `suite`;
/// `GUARD_STATE`, the guard's own folder; `MAX_MEMORY`, the profile's cap,
/// as the guard's header gives it; and `MIN_AVAILABLE_MB`, 6144.
const hostAsk = r'''
set -u
folder=$1 profile=${2:-suite} state=${3:-} memory=${4:-} floor=${5:-}
if [ -d "$folder" ] && [ -n "$(ls -A "$folder" 2>/dev/null)" ] \
  && [ "$(git -C "$folder" config --get ruddr.checker 2>/dev/null)" != true ]; then
  echo not-ours
  exit 0
fi
[ -n "$state" ] || state=/tmp/guarded-test-$(id -u)
case $profile in
  small) cap=6144 ;;
  server) cap=16384 ;;
  *) cap=12288 ;;
esac
case $memory in
  *[gG]) cap=$(( ${memory%[gG]} * 1024 )) ;;
  *[mM]) cap=${memory%[mM]} ;;
esac
case $floor in ''|*[!0-9]*) floor=6144 ;; esac
case $(uname -s) in
  Darwin)
    load=$(sysctl -n vm.loadavg | awk '{print $2}')
    total=$(sysctl -n hw.memsize)
    ram=$(( total / 1048576 ))
    free=$(vm_stat | awk -v total="$total" '
      /page size of/ { for (i = 1; i < NF; i++) if ($i == "of") page = $(i + 1) }
      { n = $NF; sub(/\.$/, "", n) }
      /^Anonymous pages:/ { anonymous = n }
      /^Pages purgeable:/ { purgeable = n }
      /^Pages wired down:/ { wired = n }
      /^Pages occupied by compressor:/ { compressor = n }
      END { print int((total - (anonymous - purgeable + wired + compressor) * page) / 1048576) }')
    ;;
  *)
    read -r load _ < /proc/loadavg
    free=$(awk '/^MemAvailable:/ {print int($2 / 1024)}' /proc/meminfo)
    ram=$(awk '/^MemTotal:/ {print int($2 / 1024)}' /proc/meminfo)
    ;;
esac
expected=$(awk -v p="$profile" -v cap="$cap" '
  $1 == p { peaks[++n] = $3 }
  END {
    if (!n) { print cap; exit }
    m = 0; for (i = (n > 5 ? n - 4 : 1); i <= n; i++) if (peaks[i] > m) m = peaks[i]
    e = int(m * 1.25 + 0.5); if (e < 512) e = 512; if (e > cap) e = cap
    print e
  }' "$state/history" 2>/dev/null) || expected=$cap
[ -n "$expected" ] || expected=$cap
echo "checker $load $free $expected $floor $ram"
''';

/// What ends the process groups a checker's folder's checks noted there
/// (S510), as `bash` 3.2 reads it, in the folder: each check's script notes
/// in `.git/ruddr/runs` the groups it runs in, its own and its tests' runs'
/// ([landStepsScript]), one a guard may have put in a session of its own, so
/// a stop ends them there whatever the guard does.
const _remoteStops = r'''
# Whether a process of group $1 still runs: one that ended and waits for
# its parent to read so doesn't.
group_there() {
  ps -A -o pgid=,stat= | awk -v g="$1" '$1 == g && $2 !~ /^Z/ { found = 1 } END { exit !found }'
}
# When process $1 started, as a check's script notes it: its clock ticks
# since boot, else, on a Mac, its date in UTC; nothing once it's gone.
started_at() {
  if [[ -r /proc/$1/stat ]]; then
    sed 's/^.*) //' "/proc/$1/stat" | cut -d ' ' -f 20
  else
    echo $(LC_ALL=C TZ=UTC ps -o lstart= -p "$1") | tr ' ' _
  fi
}
# The groups this folder's checks noted, a line each, that are still
# there: none their script says ended, nor one whose leader started at
# another time than noted, another's now.
runs_left() {
  local group since now
  [[ -f $ruddr/runs ]] || return 0
  awk '
    $1 == "group" { since[$3] = $4 }
    $1 == "ended" { delete since[$3] }
    END { for (group in since) print group, since[group] }
  ' "$ruddr/runs" | while read -r group since; do
    group_there "$group" || continue
    now=$(started_at "$group")
    [[ -z $now || $now == "$since" ]] && echo "$group"
  done
}
# Ends what this folder's checks noted: TERM, then KILL after ten seconds,
# till none is left. The stop is noted first, so a group noted after it
# sees it and ends itself.
stop_runs() {
  local groups group waited=0
  [[ -f $ruddr/runs ]] || return 0
  echo "stopped $(date +%s)-$$" >> "$ruddr/runs"
  groups=$(runs_left)
  for group in $groups; do kill -TERM -- "-$group" 2>/dev/null; done
  while [[ -n $groups ]]; do
    if (( waited >= 10 )); then
      for group in $groups; do kill -KILL -- "-$group" 2>/dev/null; done
    fi
    sleep 1
    waited=$(( waited + 1 ))
    groups=$(runs_left)
  done
  return 0
}
''';

/// What makes a land's check ready in a checker's folder there (S281), as
/// `bash` 3.2 reads it, macOS's own: given the folder, from its home or
/// absolute, and the folder its shipment came to, it makes the checker's
/// folder a repository of Ruddr's, marked `ruddr.checker`, if it's missing
/// or empty, and refuses one that holds what isn't a checker's; stops the
/// check the folder's last left running, as one whose connection dropped
/// may run on, whole, the groups its script noted too (S510), as a guard
/// may have given its run a session of its own; and moves the shipment to
/// `.git/ruddr/ship`. Given `--stop` alone, in the folder, it only stops
/// that check.
const remotePrepare =
    r'''
set -u
ruddr=.git/ruddr
''' +
    _remoteStops +
    r'''
# Stops the check this folder's last left running, whole: the groups its
# script noted ([stop_runs]), then its own by its process group's id, while
# that group's first is still that check: TERM, then KILL after ten seconds,
# as its guard stops its run on TERM.
stop_left() {
  local group
  stop_runs
  group=$(cat "$ruddr/check.pgid" 2>/dev/null) || return 0
  [[ $group =~ ^[0-9]+$ ]] || return 0
  ps -o command= -p "$group" 2>/dev/null | grep -q 'ruddr/ship/check.sh' || return 0
  kill -TERM -- "-$group" 2>/dev/null
  local waited=0
  while kill -0 "$group" 2>/dev/null && (( waited < 10 )); do
    sleep 1
    waited=$(( waited + 1 ))
  done
  kill -KILL -- "-$group" 2>/dev/null
  return 0
}
if [[ ${1:-} == --stop ]]; then
  stop_left
  exit 0
fi
folder=$1 shipped=$2
if [[ -e $folder ]] && [[ -n $(ls -A "$folder" 2>/dev/null) ]] \
  && [[ $(git -C "$folder" config --get ruddr.checker 2>/dev/null) != true ]]; then
  echo "$folder holds what isn't a checker's: Ruddr checks in a folder that's missing, empty or its own" >&2
  rm -rf "$shipped"
  exit 3
fi
mkdir -p "$folder" && cd "$folder" || exit 1
if [[ ! -d .git ]]; then
  git init -q && git config ruddr.checker true || exit 1
fi
mkdir -p "$ruddr" || exit 1
stop_left
rm -rf "$ruddr/ship" "$ruddr/exit" "$ruddr/check.log" "$ruddr/check.pgid" \
  "$ruddr/stopped" "$ruddr/away" "$ruddr/prepare.log" "$ruddr/prepared" \
  "$ruddr/runs"
mv "$shipped" "$ruddr/ship"
''';

/// A land's check in a checker's folder there (S281), as `bash` 3.2 reads
/// it, from the folder, through its login shell: it notes its process
/// group, which is its own as SSH starts it; puts the folder at the
/// shipment's tip, clean as a new worktree, with its patch applied, its
/// index too, as here; takes the shipment's environment; runs its
/// checker's prepare there, when it has one (S438; `prepare:`), its output
/// kept in `prepare.log`, what it exported then holding for the check,
/// which still runs at the tree's top whatever folder the prepare went to;
/// then runs its command under the shipment's guard words, as a check here
/// runs under its project's, the guard keeping its log and writing why to
/// `stopped` beside it should it stop the run itself (S438; the guard's
/// `GUARD_STOPPED`), else with its output kept as the log; and writes its
/// exit beside the log once it ended, which a check that never ended
/// leaves unwritten. A prepare that failed, or a run its guard stopped,
/// writes why to `away` beside the exit, so its land checks again here,
/// never failing its unit: the prepare's last line, or the guard's words.
/// Its runner here beats on the session's input every [heartbeat]
/// ([remoteRun]): once it hears no beat for four of them, or the input
/// ends, it stops its own process group, as a check whose runner lost the
/// host, or whose host slept, would run on with no one to hear it. Its
/// command's script notes its groups in `runs` beside its log, under the
/// word of this check's start (S510; [landStepsScript]), for the next
/// check's prepare to stop them whole ([remotePrepare]).
const remoteCheck = r'''
set -u
root=$PWD
ruddr=.git/ruddr
ship=$ruddr/ship
echo $$ > "$ruddr/check.pgid"
start=$(date +%s)-$$
echo "start $start" >> "$ruddr/runs"
exec 3<&0
(
  while read -r -t "$(( $(cat "$ship/heartbeat") * 4 ))" _ <&3; do :; done
  kill -TERM -- "-$$" 2>/dev/null
) &
watchdog=$!
exec 3<&- 0</dev/null
command=$(cat "$ship/command")
{
  git checkout -q --detach -f "$(cat "$ship/tip")" && git clean -q -ffdx \
    && { [[ ! -s $ship/patch ]] || git apply --index "$ship/patch"; }
} > "$ruddr/check.log" 2>&1
status=$?
if (( status == 0 )); then
  while IFS= read -r setting; do
    [[ -n $setting ]] && export "$setting"
  done < "$ship/env"
  # The prepare runs in a shell of its own, so its exit can't end this one,
  # and what it exported comes back through `export -p`, taken at the
  # tree's top, as the check runs there whatever folder it went to.
  if [[ -s $ship/prepare ]]; then
    (
      set +u
      . "$ship/prepare" && cd "$root" && export -p > "$ruddr/prepared"
    ) > "$ruddr/prepare.log" 2>&1
    status=$?
    if (( status == 0 )); then
      . "$ruddr/prepared" 2> /dev/null
    else
      last=$(grep -v '^[[:space:]]*$' "$ruddr/prepare.log" | tail -n 1)
      printf 'its prepare failed there (exit %s): %s\n' "$status" "${last:-it said nothing}" > "$ruddr/away"
    fi
  fi
fi
if (( status == 0 )); then
  export RUDDR_LAND_RUNS=$root/$ruddr/runs RUDDR_LAND_START=$start
  if [[ -s $ship/guard ]]; then
    GUARD_STOPPED=$root/$ruddr/stopped \
      /bin/bash -c "$(cat "$ship/guard") \"\$@\"" ruddr-land "$root/$ruddr/check.log" /bin/bash -c "$command"
  else
    /bin/bash -c "$command" ruddr-land >> "$ruddr/check.log" 2>&1
  fi
  status=$?
  if [[ -s $ruddr/stopped ]]; then
    printf 'its guard there stopped it: %s\n' "$(head -n 1 "$ruddr/stopped")" > "$ruddr/away"
  fi
fi
kill "$watchdog" 2>/dev/null
echo "$status" > "$ruddr/exit"
exit "$status"
''';

/// What runs a land's check on a checker of another machine (S281), here,
/// by the land's runner, so it outlives the server as a check here does,
/// as `bash` 3.2 reads it, as a server on a Mac runs it: given `ssh`, the
/// host's destination, its folder there, the shipment's folder here, the
/// land's worktree, its log and its away file. It ships the shipment,
/// which [remotePrepare] makes ready there; pushes the shipment's tip, the
/// land's base, to the folder's repository as `refs/ruddr/check`; runs
/// [remoteCheck] there, beating on its input every [heartbeat]; and
/// brings its exit and its log back, its prepare's output first, exiting
/// with that exit. A check that didn't run to its end there, its host away
/// or gone mid-check, its prepare failing there, or its guard there
/// stopping it (S438), for memory or the disk, writes why to its away
/// file, its run stopped there if the host answers, its log brought back
/// if it ran, and exits 75, `EX_TEMPFAIL`, which reads as no pass. A
/// stop's TERM ends it, what it made here gone with it (S456;
/// `Landing.stop`), once it has stopped its check there whole, as one that
/// went away mid-check does (S510; [remotePrepare]'s `--stop`): the host
/// runs on what its guard started apart, and its land may be checked next
/// on another checker, whose prepare never reaches this one. What it has the host
/// run goes through `/bin/sh` there, as any login shell, `fish` too, runs
/// a `sh -c` whose words are in single quotes, the folder's too, which
/// holds none ([LandHost]).
const remoteRun = r'''
set -u
ssh_program=$1 address=$2 folder=$3 ship=$4 worktree=$5 log=$6 away=$7
# As sshOptions.
options=(-o BatchMode=yes -o ConnectTimeout=15 -o ServerAliveInterval=15 -o ServerAliveCountMax=4)
on_host() { "$ssh_program" "${options[@]}" "$address" "$@"; }
there="'$folder'"
# What it makes here goes as it ends, by a stop's TERM too (S456;
# Landing.stop), as bash runs its exit trap then, 3.2 too; no subshell
# takes it.
beats= said= run= beat=
trap '[[ -z $beats ]] || rm -rf "$beats"; [[ -z $said ]] || rm -f "$said"' EXIT
gone() {
  printf '%s\n' "$*" > "$away"
  echo "ruddr: $address: $*" >&2
  exit 75
}
# Stops the check this folder ran there, whole (remotePrepare's --stop).
stop_there() {
  on_host "/bin/sh -c 'cd \"\$1\" && exec /bin/bash .git/ruddr/ship/prepare.sh --stop' sh $there" > /dev/null 2>&1
}
# A stop's TERM (S510): its check there ends whole before this does.
stopped() {
  trap - TERM
  [[ -z $beat ]] || kill "$beat" 2> /dev/null
  [[ -z $run ]] || kill "$run" 2> /dev/null
  stop_there
  exit 143
}
trap stopped TERM
tar -C "$ship" -cf - . | on_host "/bin/sh -c 'd=\$(mktemp -d \"\${TMPDIR:-/tmp}/ruddr-ship.XXXXXX\") && tar -C \"\$d\" -xf - && exec /bin/bash \"\$d/prepare.sh\" \"\$1\" \"\$d\"' sh $there"
made=$?
(( made == 0 )) || gone "its folder $folder wasn't made ready there (exit $made)"
GIT_SSH_COMMAND="$(printf '%q ' "$ssh_program" "${options[@]}")" \
  git -C "$worktree" push -q --force "$address:$folder" "$(cat "$ship/tip"):refs/ruddr/check"
pushed=$?
(( pushed == 0 )) || gone "its base wasn't pushed there (exit $pushed)"
beats=$(mktemp -d) || exit 70
mkfifo "$beats/beats" || exit 70
on_host "/bin/sh -c 'cd \"\$1\" && exec \"\$SHELL\" -l -c \"exec /bin/bash .git/ruddr/ship/check.sh\"' sh $there" < "$beats/beats" &
run=$!
(
  while echo; do sleep "$(cat "$ship/heartbeat")" > /dev/null; done
) > "$beats/beats" 2> /dev/null &
beat=$!
wait "$run"
ran=$?
kill "$beat" 2> /dev/null
rm -rf "$beats"
said=$(mktemp) || exit 70
if on_host "/bin/sh -c 'cd \"\$1/.git/ruddr\" && cat exit && { if [ -s away ]; then head -n 1 away; else echo; fi; } && { [ ! -f prepare.log ] || cat prepare.log; } && cat check.log' sh $there" > "$said"; then
  status=$(head -n 1 "$said")
  why=$(sed -n 2p "$said")
  tail -n +3 "$said" > "$log"
  rm -f "$said"
  [[ -z $why ]] || gone "$why"
  [[ $status =~ ^[0-9]+$ ]] || gone "its check there wrote no exit"
  exit "$status"
fi
rm -f "$said"
stop_there
gone "it went away mid-check (exit $ran)"
''';

/// How often a land's runner beats on its check's input on another machine
/// (S281; [remoteRun]), as `ssh` asks its host every 15 seconds whether
/// it's there: a check that hears no beat for four of them stops itself
/// there ([remoteCheck]).
const heartbeat = Duration(seconds: 15);

/// What [host] said, as [hostAsk] printed it in [output], when its ssh
/// ended with [exit] after printing [errors] (S281): it takes a land when
/// it's there, its folder is one Ruddr checks in, its load is under its
/// rule's, and its free memory above what its checks expect and what
/// their guard keeps free, as its guard would start the check at once.
/// One whose memory is no more than those two together takes none however
/// idle it is (S438): it says so, with their figures ([HostMisfit]),
/// whatever its load.
HostSaid hostSaidIn(LandHost host, int exit, String output, String errors) {
  final said = output.trim().split(RegExp(r'\s+'));
  if (exit != 0 || said.isEmpty || said.first.isEmpty) {
    final why = errors.trim().split('\n').where((line) => line.isNotEmpty);
    return (
      answer: HostAnswer.away,
      words:
          'it\'s away: ${why.isEmpty ? 'ssh ended with exit $exit' : why.last}',
      misfit: null,
    );
  }
  if (said.first == 'not-ours') {
    return (
      answer: HostAnswer.notOurs,
      words:
          'its folder ${host.folder} holds what isn\'t a checker\'s: Ruddr '
          'checks in a folder that\'s missing, empty or its own',
      misfit: null,
    );
  }
  if (said case [
    'checker',
    final load,
    final free,
    final expected,
    final kept,
    final memory,
  ]) {
    final (loadNow, freeNow) = (double.tryParse(load), int.tryParse(free));
    if (loadNow == null || freeNow == null) {
      return (
        answer: HostAnswer.unread,
        words: 'it said what isn\'t a load and memory',
        misfit: null,
      );
    }
    final (needs, floor, total) = (
      int.tryParse(expected),
      int.tryParse(kept),
      int.tryParse(memory),
    );
    if (needs == null || floor == null || total == null) {
      return (
        answer: HostAnswer.unread,
        words: 'it said what isn\'t what checks expect',
        misfit: null,
      );
    }
    if (total <= needs + floor) {
      return (
        answer: HostAnswer.misfit,
        words:
            'its checks never fit it: the $needs MB they expect and the '
            '$floor MB its guard keeps free come to ${needs + floor} MB, '
            'not under its $total MB',
        misfit: (expects: needs, keeps: floor, total: total),
      );
    }
    final most = host.load;
    if (loadNow >= most) {
      final rule = most == most.roundToDouble() ? '${most.round()}' : '$most';
      return (
        answer: HostAnswer.busy,
        words: 'it\'s busy: its load is $load, not under its $rule',
        misfit: null,
      );
    }
    if (freeNow <= needs + floor) {
      return (
        answer: HostAnswer.short,
        words:
            'it\'s short of memory: $freeNow MB free, not above the '
            '$needs MB its checks expect and the $floor MB its guard keeps '
            'free',
        misfit: null,
      );
    }
    return (answer: HostAnswer.idle, words: 'it\'s idle', misfit: null);
  }
  return (
    answer: HostAnswer.unread,
    words: 'it said ${output.trim()}',
    misfit: null,
  );
}
