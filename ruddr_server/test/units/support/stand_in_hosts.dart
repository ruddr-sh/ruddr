import 'dart:io';

import '../../projects/support/folders.dart';

// Other machines a checker checks on (S281), stood in for on this one
// (mechanics only): a stand-in `ssh` that reaches each host as a folder of
// its own, `<hosts>/<destination>/`, running what it's given in that
// host's home, in a session of its own, as sshd does, with a `bin/` first
// on its PATH whose `uname`, `sysctl` and `vm_stat` say it's a Mac with 8
// GiB, the load and the free memory its files say.

/// The stand-in `ssh` (mechanics only): its options skipped, its
/// destination's folder found beside it; each session's command run by the
/// host's login shell, its `shell` file's, in a session of its own, as
/// sshd runs it, through perl's setsid, which Linux and macOS both have;
/// each session's command noted in
/// the host's `sessions`, and a check's session's pid in its `run.pid`;
/// a host whose folder holds `away`, or has none, refused as an
/// unreachable one is, with exit 255. A check's session says
/// [checkWord] on its errors as it starts, as ssh's warnings and a
/// login's greetings do, and keeps what it
/// prints in files there till it ends, as what runs on a host never holds
/// this machine's pipes: one whose stand-in is killed runs on there, and
/// the runner here hears its end.
const _standInSsh =
    '''#!/bin/bash
checkWord="$checkWord"
'''
    r'''
hosts=$(cd "$(dirname "$0")" && pwd)
while (( $# > 0 )); do
  case $1 in
    -[oipFlJ]) shift 2 ;;
    -*) shift ;;
    *) break ;;
  esac
done
destination=$1
shift
host=$hosts/$destination
command="$*"
[[ -d $host ]] && printf '%s\n' "$command" >> "$host/sessions"
if [[ -e $host/away || ! -d $host/home ]]; then
  echo "ssh: connect to host $destination port 22: Connection refused" >&2
  exit 255
fi
cd "$host/home" || exit 255
shell=$(cat "$host/shell")
there() {
  HOME=$host/home SHELL=$shell PATH=$host/bin:$PATH TMPDIR=$host/tmp \
    perl -MPOSIX -e 'POSIX::setsid(); exec { $ARGV[0] } @ARGV or die "$ARGV[0]: $!\n"' \
    -- "$shell" -c "$command"
}
case $command in
  *check.sh*)
    echo $$ > "$host/run.pid"
    echo "$checkWord" >&2
    kept=$host/tmp/session.$$
    there > "$kept.out" 2> "$kept.err"
    status=$?
    cat "$kept.out"
    cat "$kept.err" >&2
    rm -f "$kept.out" "$kept.err"
    exit "$status"
    ;;
esac
there
''';

/// What the stand-in `ssh` says on its errors as a check's session starts
/// ([_standInSsh]).
const checkWord = 'stand-in ssh: a check starts there';

/// A host's `uname`, a Mac's.
const _uname = '#!/bin/sh\necho Darwin\n';

/// A host's `sysctl`, a Mac's with 8 GiB in pages of 16 KiB, its load
/// as its `load` file says.
const _sysctl = r'''#!/bin/sh
host=$(cd "$(dirname "$0")/.." && pwd)
for name in "$@"; do
  case $name in
    vm.loadavg) echo "{ $(cat "$host/load") 1.00 1.00 }" ;;
    hw.memsize) echo 8589934592 ;;
    hw.pagesize) echo 16384 ;;
    hw.ncpu) echo 8 ;;
  esac
done
''';

/// A host's `vm_stat`, a Mac's whose apps hold all but the MB its `free`
/// file says.
const _vmStat = r'''#!/bin/sh
host=$(cd "$(dirname "$0")/.." && pwd)
held=$(( (8192 - $(cat "$host/free")) * 64 ))
cat <<EOF
Mach Virtual Memory Statistics: (page size of 16384 bytes)
Pages free:                                     1000.
Pages wired down:                                  0.
Pages purgeable:                                   0.
Anonymous pages:                               $held.
Pages occupied by compressor:                      0.
EOF
''';

/// The hosts a stand-in `ssh` reaches (mechanics only), in a scratch
/// folder of their own.
final class StandInHosts {
  StandInHosts._(this.folder);

  final String folder;

  /// Makes the stand-in `ssh` and its scratch folder.
  static Future<StandInHosts> make() async {
    final folder = await scratchFolder('hosts');
    final ssh = File('$folder/ssh');
    await ssh.writeAsString(_standInSsh);
    await _executable(ssh.path);
    return StandInHosts._(folder);
  }

  /// The stand-in `ssh`'s path, a land's `ssh`.
  String get ssh => '$folder/ssh';

  /// Makes host [name], a Mac with its one minute [load] and [free] MB
  /// of its 8 GiB, its login shell [shell], bash unless given; returns its
  /// home.
  Future<String> host(
    String name, {
    required String load,
    required int free,
    String shell = '/bin/bash',
  }) async {
    final host = '$folder/$name';
    for (final made in ['home', 'bin', 'tmp']) {
      await Directory('$host/$made').create(recursive: true);
    }
    for (final (tool, text) in [
      ('uname', _uname),
      ('sysctl', _sysctl),
      ('vm_stat', _vmStat),
    ]) {
      await File('$host/bin/$tool').writeAsString(text);
      await _executable('$host/bin/$tool');
    }
    await File('$host/shell').writeAsString('$shell\n');
    await File('$host/load').writeAsString('$load\n');
    await File('$host/free').writeAsString('$free\n');
    return Directory('$host/home').resolveSymbolicLinks();
  }

  /// Makes host [name] away: the stand-in refuses it as an unreachable one.
  Future<void> away(String name) => File('$folder/$name/away').create();

  /// Brings host [name], away, back: the stand-in reaches it again.
  Future<void> back(String name) => File('$folder/$name/away').delete();

  /// Sets host [name]'s one minute load to [load].
  Future<void> loadOf(String name, String load) =>
      File('$folder/$name/load').writeAsString('$load\n');

  /// The commands of each session the stand-in opened to host [name], in
  /// their order.
  List<String> sessions(String name) {
    try {
      return File('$folder/$name/sessions').readAsLinesSync();
    } on FileSystemException {
      return const [];
    }
  }

  /// Drops the connection of the check host [name] runs now, as a network
  /// that drops does: its stand-in `ssh` killed, by its pid, while what it
  /// ran there runs on.
  Future<void> dropCheck(String name) async {
    final pid = (await File('$folder/$name/run.pid').readAsString()).trim();
    await Process.run('kill', ['-KILL', pid]);
  }

  static Future<void> _executable(String path) async {
    final made = await Process.run('chmod', ['+x', path]);
    if (made.exitCode != 0) throw StateError('${made.stderr}');
  }
}

/// A stand-in guard, `guard.sh` in [scripts] (mechanics only): it notes
/// its profile, `GUARD_PROFILE`, and the folder it runs in as a line of
/// [scripts]' `guarded`, then runs its command, as a guard does, its
/// output to its log, its first argument.
Future<void> writeStandInGuard(String scripts) async {
  final guard = File('$scripts/guard.sh');
  await guard.writeAsString(r'''#!/bin/bash
log=$1
shift
echo "${GUARD_PROFILE:--} $(pwd -P)" >> "$(dirname "$0")/guarded"
"$@" > "$log" 2>&1
''');
  await StandInHosts._executable(guard.path);
}

/// The lines the stand-in guard in [scripts] noted, one a run, in their
/// order ([writeStandInGuard]; mechanics only).
List<String> guardedIn(String scripts) {
  try {
    return File('$scripts/guarded').readAsLinesSync();
  } on FileSystemException {
    return const [];
  }
}
