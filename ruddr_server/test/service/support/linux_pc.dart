import 'dart:io';

import 'package:ruddr_client/local_server.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;
import 'package:test/test.dart' show addTearDown;

import '../../support/executables.dart' show writeExecutable;
import '../../support/scratch_files.dart' show newScratch, writeFiles;
import '../../support/server_process.dart'
    show compiledServer, noWindows, serverEnvironment;

/// systemd's user manager on a scratch PC, its commands run by a stand-in
/// `systemctl` that runs the service itself, as the unit it last loaded says
/// (mechanics only): its `ExecStartPre` to its end, then its `ExecStart` in
/// a session of its own, both in its folder and with [environment] and the
/// unit's own, never the caller's. A start fails where the first does. It
/// starts no service again by itself, unless it's told to ([startsAgain]):
/// one that ended reads as failed.
///
/// Nothing reaches the owner's systemd (AGENTS.md). What the service wrote
/// is in [journal], and it ends with the test or the group that made it.
final class StandInSystemd {
  StandInSystemd._(this.folder, this.unit, this.environment);

  /// Makes one in [folder], for the user unit at [unit].
  static Future<StandInSystemd> create(
    String folder, {
    required String unit,
    required Map<String, String> environment,
  }) async {
    final systemd = StandInSystemd._(folder, unit, environment);
    await writeFiles(folder, {
      'environment': [
        for (final MapEntry(:key, :value) in environment.entries)
          "export $key='$value'\n",
      ].join(),
    });
    writeExecutable(systemd.command, _systemctl(folder, unit));
    addTearDown(() => systemd.run(['stop']));
    return systemd;
  }

  final String folder;
  final String unit;

  /// What the service runs with, beside its unit's own.
  final Map<String, String> environment;

  /// The stand-in `systemctl`.
  String get command => '$folder/systemctl';

  /// All that the service wrote, its server and what ran before it.
  String get journal => _read('$folder/journal');

  /// Each command the stand-in was given, but its looks at the service.
  List<String> get calls => [
    for (final line in _read('$folder/calls').split('\n'))
      if (line.isNotEmpty && !line.startsWith('--user show ')) line,
  ];

  /// The process the service runs; null with none.
  int? get pid => switch (int.tryParse(_read('$folder/pid').trim())) {
    final pid? when Directory('/proc/$pid').existsSync() => pid,
    _ => null,
  };

  /// Has the service, once it ended by itself, started once more and run to
  /// its end before anybody hears that it ended, as systemd does on a PC too
  /// busy to look within its `RestartSec`. The shell runs [first] before that
  /// second start.
  void startsAgain({required String first}) =>
      File('$folder/again').writeAsStringSync('$first\n');

  /// Has the shell run [script], in the data folder [data], once, as the
  /// service's next [command] is given, as `restart`: before it does it, which
  /// fails where the script does, or, where [after], once it did.
  void during(
    String command,
    String script, {
    required String data,
    bool after = false,
  }) => File(
    '$folder/${after ? 'after' : 'before'}-$command',
  ).writeAsStringSync("cd '$data'\n$script\n");

  /// Runs `systemctl --user` with [arguments], and gives how it ended.
  Future<int> run(List<String> arguments) async =>
      (await Process.run(command, ['--user', ...arguments])).exitCode;

  /// The PC goes down, whatever ran on it cut, and comes back, which starts
  /// the service from the unit on its disk.
  Future<void> restartPc() async {
    await run(['kill', '--signal=KILL']);
    await run(['daemon-reload']);
    await run(['start']);
  }

  static String _read(String path) =>
      File(path).existsSync() ? File(path).readAsStringSync() : '';
}

String _systemctl(String folder, String unit) =>
    '''
#!/bin/sh
folder='$folder'
unit='$unit'
'''
    r'''
printf '%s\n' "$*" >> "$folder/calls"
runs() {
  [ -s "$folder/pid" ] || return 1
  state=$(sed 's/.*) //' "/proc/$(cat "$folder/pid")/stat" 2> /dev/null) || return 1
  case $state in Z*) return 1 ;; esac
}
end() {
  if runs; then
    kill "-$1" "-$(cat "$folder/pid")" 2> /dev/null || :
    tries=0
    while runs; do
      tries=$((tries + 1))
      case $tries in
        100) kill -KILL "-$(cat "$folder/pid")" || : ;;
        200) echo "the service never ended" >&2; exit 1 ;;
      esac
      sleep 0.05
    done
  fi
  rm -f "$folder/pid"
}
# What a test has the shell run at the command $2, once ([during]).
hook() {
  [ -e "$folder/$1-$2" ] || return 0
  mv "$folder/$1-$2" "$folder/$1-$2.runs"
  /bin/sh "$folder/$1-$2.runs" 9<&-
}
value() { sed -n "s/^$1=//p" "$folder/loaded" | sed 's/%%/%/g'; }
start() {
  if runs; then return 0; fi
  [ -e "$folder/loaded" ] || cp "$unit" "$folder/loaded" || return 5
  : > "$folder/started"
  {
    printf '. "%s"\n' "$folder/environment"
    sed -n 's/^Environment="\(.*\)"$/export "\1"/p' "$folder/loaded" | sed 's/%%/%/g'
    printf 'cd "%s" || exit 1\n' "$(value WorkingDirectory)"
  } > "$folder/before"
  { cat "$folder/before"; value ExecStartPre; } > "$folder/pre"
  { cat "$folder/before"; printf 'exec %s\n' "$(value ExecStart)"; } > "$folder/exec"
  # No open file of the caller's, as systemd starts it.
  env -i /bin/sh "$folder/pre" < /dev/null >> "$folder/journal" 2>&1 9<&- || return 1
  setsid env -i /bin/sh "$folder/exec" < /dev/null >> "$folder/journal" 2>&1 9<&- &
  echo $! > "$folder/pid"
}
hook before "$2" || exit
case $2 in
  daemon-reload) rm -f "$folder/loaded"; if [ -e "$unit" ]; then cp "$unit" "$folder/loaded"; fi ;;
  start) start ;;
  restart) end TERM; start ;;
  stop) end TERM; rm -f "$folder/started" ;;
  disable) if [ "${3:-}" = --now ]; then end TERM; fi ;;
  kill) end KILL ;;
  cat) [ -e "$unit" ] ;;
  show)
    if [ -e "$folder/again" ] && [ -e "$folder/started" ] && ! runs; then
      mv "$folder/again" "$folder/first"
      /bin/sh "$folder/first"
      start || :
      while runs; do sleep 0.05; done
    fi
    if runs; then state=active
    elif [ -e "$folder/started" ]; then state=failed
    else state=inactive; fi
    printf 'ActiveState=%s\nSubState=%s\nNRestarts=0\n' "$state" "$state"
    ;;
esac
hook after "$2"
''';

/// A Linux PC in a scratch folder, whose Ruddr this checkout's install.sh
/// puts in from the bundles made here ([bundle]), under a [StandInSystemd]
/// (S814; mechanics only).
///
/// A bundle's server is this checkout's own, compiled once, or a stand-in
/// one that a [StandInServer] says. Each thing an install puts in names its
/// bundle, which [versions] reads back.
final class LinuxPc {
  LinuxPc._(this.root, this.systemd);

  /// Makes one in a scratch folder named after [name], whose service and
  /// installs run with [environment] too, over their own.
  static Future<LinuxPc> create(
    String name, {
    Map<String, String> environment = const {},
  }) async {
    final root = await newScratch(name);
    final systemd = await StandInSystemd.create(
      '$root/systemd',
      unit: '$root/config home/systemd/user/ruddr-server.service',
      environment: {
        ...serverEnvironment(root, carrying: const {}),
        ..._folders(root),
        'PATH': '$root/bin:$noWindows:/usr/bin:/bin',
        'RUDDR_SHELL': '/bin/sh',
        'SYSTEMCTL': '$root/systemd/systemctl',
        'RUDDR_WIFI_PORT': '0',
        'RUDDR_PROXY_PORT': '0',
        // Ports of 127.0.0.1 that nothing serves, and no Codex to run.
        'RUDDR_CLOUD': 'http://127.0.0.1:9/',
        'RUDDR_CODEX': '$root/no-codex',
        ...environment,
      },
    );
    await Directory('$root/run').create();
    writeExecutable('$root/bin/loginctl', '#!/bin/sh\necho yes\n');
    return LinuxPc._(root, systemd);
  }

  static Map<String, String> _folders(String root) => {
    'HOME': '$root/home',
    'XDG_CONFIG_HOME': '$root/config home',
    'XDG_DATA_HOME': '$root/data home',
    'XDG_RUNTIME_DIR': '$root/run',
  };

  final String root;
  final StandInSystemd systemd;

  /// Runs [bundle]'s server on the data folder as the Mac app's LaunchAgent
  /// starts the one it carries, to its end, and gives how it ended.
  Future<int> runAsMacApps(String bundle) async {
    final server = await Process.start(
      '$bundle/bundle/bin/main',
      ['--mode', 'production', '--apply-migrations', '--from-app'],
      environment: systemd.environment,
      includeParentEnvironment: false,
    );
    return (await ranOf(server)).code;
  }

  /// The data folder.
  String get data => '$root/data home/ruddr';

  /// The database.
  String get database => '$data/ruddr.db';

  /// The folder on PATH that the agents' CLI goes to.
  String get programs => '$root/home/.local/bin';

  /// Makes the bundle [name], each of its parts naming it, and returns its
  /// folder. Its server is [server]'s, else this checkout's own, with its
  /// migrations and, after them, one that runs [migration]. Its agents' CLI
  /// takes over [cliSize] bytes. It's the build numbered [build], where one is
  /// given.
  Future<String> bundle(
    String name, {
    StandInServer? server,
    String? migration,
    int cliSize = 0,
    int? build,
  }) async {
    final folder = '$root/bundles/$name';
    await writeFiles(
      folder,
      {
        for (final part in _parts) '$part/version': name,
        'ruddr': '#!/bin/sh\n${'#' * cliSize}\n# $name\n',
        if (build != null)
          'config/changes.json':
              '{"build": "build-$build", "buildNumber": $build, "changes": []}\n',
      },
      runnable: const {'ruddr'},
    );
    for (final script in _scripts) {
      await _copy('tool/$script', '$folder/$script');
      await File(
        '$folder/$script',
      ).writeAsString('# $name\n', mode: FileMode.append);
    }
    await _copy('hooks/start-core.sh', '$folder/hooks/start-core.sh');
    if (server != null) {
      writeExecutable('$folder/bundle/bin/main', server.program);
      return folder;
    }
    final built = File(await compiledServer()).parent.parent.path;
    await _copy('$built/.', '$folder/bundle/');
    await _copy('config/.', '$folder/config/');
    await _copy('migrations/.', '$folder/migrations/');
    if (migration != null) {
      final latest = (await _migrationsOf(folder)).last;
      await _copy(
        '$folder/migrations/$latest',
        '$folder/migrations/$nextMigration',
      );
      await File(
        '$folder/migrations/$nextMigration/migration.sql',
      ).writeAsString('''
BEGIN;

$migration

INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('ruddr', '$nextMigration', 0)
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '$nextMigration', "timestamp" = 0;

COMMIT;
''');
    }
    return folder;
  }

  /// The version of the migration a bundle adds after this checkout's.
  static const nextMigration = '20990101000000000';

  static const _parts = ['bundle', 'config', 'migrations', 'hooks', 'grok'];

  static const _scripts = ['install.sh', 'uninstall.sh', 'restore.sh'];

  static Future<List<String>> _migrationsOf(String folder) async => [
    await for (final entity in Directory('$folder/migrations').list())
      if (entity is Directory) entity.path.split('/').last,
  ]..sort();

  static Future<void> _copy(String from, String to) async {
    final copied = await Process.run('cp', ['-R', from, to]);
    if (copied.exitCode != 0) throw StateError('${copied.stderr}');
  }

  /// Starts installing [bundle] with its own install.sh, which waits
  /// [answerWithin] for its server, or its own time with none, as no terminal
  /// does; [unasked], as the app does by itself.
  Future<Process> startInstall(
    String bundle, {
    Duration? answerWithin = const Duration(seconds: 100),
    bool unasked = false,
  }) => _start(
    '$bundle/install.sh',
    [if (unasked) '--unasked', bundle],
    environment: {
      if (answerWithin != null) 'ANSWER_WITHIN': '${answerWithin.inSeconds}',
    },
  );

  /// Installs [bundle], as [startInstall] starts it, to its end.
  Future<Ran> install(
    String bundle, {
    Duration? answerWithin = const Duration(seconds: 100),
    bool unasked = false,
  }) async => ranOf(
    await startInstall(bundle, answerWithin: answerWithin, unasked: unasked),
  );

  /// Runs [script], one that the install left in the data folder.
  Future<Ran> runInstalled(
    String script, [
    List<String> arguments = const [],
  ]) async => ranOf(await _start('$data/$script', arguments));

  Future<Process> _start(
    String script,
    List<String> arguments, {
    Map<String, String> environment = const {},
  }) => Process.start(
    '/bin/sh',
    [script, ...arguments],
    environment: {
      ..._folders(root),
      'PATH': '$root/bin:$noWindows:/usr/bin:/bin',
      'RUDDR_SHELL': '/bin/sh',
      'HC_SOCKET': systemd.environment['HC_SOCKET']!,
      'RUDDR_CODEX': '$root/no-codex',
      'SYSTEMCTL': systemd.command,
      'LOGINCTL': '$root/bin/loginctl',
      'INSTALL_ROOT': '$root/system',
      if (arguments.isNotEmpty)
        'RUDDR_DART': '/opt/${arguments.last.split('/').last}/dart',
      ...environment,
    },
    includeParentEnvironment: false,
  );

  /// What [process] wrote and how it ended, once it has.
  static Future<Ran> ranOf(Process process) async {
    final out = process.stdout.transform(systemEncoding.decoder).join();
    final err = process.stderr.transform(systemEncoding.decoder).join();
    return (code: await process.exitCode, out: await out, err: await err);
  }

  /// Puts [program], a shell script, first on the PATH of the installs and
  /// the service, as [name]; none any more with no [program].
  void onPath(String name, [String? program]) {
    if (program == null) {
      File('$root/bin/$name').deleteSync();
    } else {
      writeExecutable('$root/bin/$name', '#!/bin/sh\n$program');
    }
  }

  /// Gives the PC a disk of [kilobytes], which the data folder and
  /// [programs] fill with what they hold whenever it's asked.
  void onDiskOf(int kilobytes) => onPath('df', '''
used=\$(du -sk '$data' '$programs' 2> /dev/null | awk '{ all += \$1 } END { print all }')
free=\$(($kilobytes - used))
if [ "\$free" -lt 0 ]; then free=0; fi
echo 'Filesystem 1024-blocks Used Available Capacity Mounted on'
echo "/dev/sda1 $kilobytes \$used \$free 50% /"
''');

  /// The room that [path] takes on its disk, in kilobytes.
  int takes(String path) => int.parse(
    (Process.runSync('du', ['-sk', path]).stdout as String).split('\t').first,
  );

  /// Installs [bundle] and has it killed, as a machine going down would cut
  /// it, once it has moved a path ending in [moved] to one ending in [to].
  Future<void> installKilledAfterMove(
    String bundle, {
    required String moved,
    required String to,
  }) => killedAfterMove(() => install(bundle), moved: moved, to: to);

  /// Has [run], an install or a way back, killed as
  /// [installKilledAfterMove] does.
  Future<void> killedAfterMove(
    Future<Ran> Function() run, {
    required String moved,
    required String to,
  }) async {
    onPath(
      'mv',
      '/usr/bin/mv "\$@" || exit \$?\n'
          'case "\$*" in *"$moved "*"$to") kill -KILL "\$PPID" ;; esac\n',
    );
    final ran = await run();
    onPath('mv');
    if (ran.code != -9) {
      throw StateError('the install ran to its end: ${ran.out}${ran.err}');
    }
  }

  /// Has [run], an install or a way back, killed as [killedAfterMove] does,
  /// at the first move after which the file at [path] isn't what it was, or
  /// isn't there.
  Future<void> killedOnceChanged(
    Future<Ran> Function() run,
    String path,
  ) async {
    await File(path).copy('$root/was');
    onPath(
      'mv',
      '/usr/bin/mv "\$@" || exit \$?\n'
          'cmp -s "$path" "$root/was" || kill -KILL "\$PPID"\n',
    );
    final ran = await run();
    onPath('mv');
    if (ran.code != -9) {
      throw StateError('it ran to its end: ${ran.out}${ran.err}');
    }
  }

  /// The bundle each thing an install puts in is of, by its name: the five
  /// parts, the agents' CLI and the unit; none for one that isn't there.
  Map<String, String> versions() => {
    for (final part in _parts)
      if (File('$data/$part/version') case final file when file.existsSync())
        part: file.readAsStringSync(),
    if (File('$programs/ruddr') case final cli when cli.existsSync())
      'cli': cli.readAsLinesSync().last.substring(2),
    if (File(systemd.unit) case final unit when unit.existsSync())
      'unit': _unitOf(unit),
  };

  /// The bundle each script in [folder] is of, by its name; none for one that
  /// isn't there.
  static Map<String, String> scriptsIn(String folder) => {
    for (final script in _scripts)
      if (File('$folder/$script') case final file when file.existsSync())
        script: file.readAsLinesSync().last.substring(2),
  };

  /// Each thing of [versions] that a way back set aside, in the folder it
  /// made for it, and that folder's path.
  ({String folder, Map<String, String> versions}) setAside() {
    final folder = Directory(data).listSync().singleWhere(
      (each) => each is Directory && each.path.contains('/went-back-'),
    );
    final path = folder.path;
    return (
      folder: path,
      versions: {
        for (final part in _parts)
          part: File('$path/$part/version').readAsStringSync(),
        'cli': File('$path/ruddr').readAsLinesSync().last.substring(2),
        'unit': _unitOf(File('$path/ruddr-server.service')),
      },
    );
  }

  static String _unitOf(File unit) => RegExp(
    'RUDDR_DART=/opt/(.*)/dart',
  ).firstMatch(unit.readAsStringSync())![1]!;

  /// Every thing an install puts in, of the bundle [name].
  static Map<String, String> wholeOf(String name) => {
    for (final part in _parts) part: name,
    'cli': name,
    'unit': name,
  };

  /// The names of the files that tell of an update: in the data folder,
  /// what's set aside and the copies of the database; elsewhere, the agents'
  /// CLI and the unit it staged.
  List<String> updateFiles() => [
    for (final entity in Directory(data).listSync())
      if (entity.path.substring(data.length + 1) case final name
          when name.startsWith('build.') ||
              name.startsWith('ruddr.db.') &&
                  !name.endsWith('-wal') &&
                  !name.endsWith('-shm'))
        name,
    for (final staged in ['$programs/.ruddr.new', '${systemd.unit}.new'])
      if (File(staged).existsSync()) staged.split('/').last,
  ]..sort();

  /// Whether this checkout's server serves on the data folder and answers as
  /// Ruddr's.
  Future<bool> answers() async => switch (portIn(data)) {
    final port? => await answersAsRuddr(
      Uri.parse('http://localhost:$port/'),
      within: const Duration(seconds: 30),
    ),
    null => false,
  };

  /// The rows [query] gives of the SQLite database [path], the PC's unless
  /// given.
  List<Map<String, Object?>> rows(String query, {String? path}) {
    final db = sqlite3.open(path ?? database);
    try {
      db.execute('PRAGMA busy_timeout = 10000');
      return [
        for (final row in db.select(query)) {...row},
      ];
    } finally {
      db.close();
    }
  }
}

/// How a script ended and what it wrote.
typedef Ran = ({int code, String out, String err});

/// A stand-in for a bundle's server, a shell script (mechanics only): it
/// answers install.sh's asks of it as the server does, and once started
/// serves until it's stopped, unless it [then] does otherwise. With
/// [migratesTo], a start on a database that isn't that text yet keeps a copy
/// of it, as the server does before it migrates, then writes the text there.
final class StandInServer {
  const StandInServer({
    this.migratesTo,
    this.writes,
    this.then = serves,
    this.answers = atOnce,
    this.notBackOnData = '',
  });

  final String? migratesTo;

  /// What it writes in your data as it starts, with no migration.
  final String? writes;

  /// Why the version before can't go back on the data as it is; none where it
  /// can.
  final String notBackOnData;
  final String then;

  /// How it answers an install's ask, once it said that it does.
  final String answers;

  /// Its start is through: it answers from here on, and says that the update is
  /// done.
  static const serves = r'''
if [ -d build.old ]; then
  : > build.old/.answered
fi
echo $$ > serves
exec sleep 600
''';

  /// It ends as it starts, with status 3.
  static const ends = 'exit 3\n';

  /// It runs on and never answers.
  static const hangs = r'''
echo $$ > hangs
exec sleep 600
''';

  static const atOnce = '';

  /// It refuses its first ask, and would answer the next, whatever it said.
  static const atItsSecond = r'''
    if [ -e "$folder/refused" ]; then exit 0; fi
    : > "$folder/refused"
    exit 1
''';

  /// It's busy, and its answer takes 30 s: an ask that waits for less has none.
  static const after30s = '    [ "\${ANSWER_WITHIN:-2}" -ge 30 ] || exit 1\n';

  /// The install that put it in waits for the ask itself, as on a PC so busy
  /// that a program is slow to start: it says in `asked` that it was asked.
  static const neverItsInstall = r'''
    if [ -d "$folder/build.old" ]; then : > "$folder/asked"; exec sleep 600; fi
''';

  String get program =>
      r'''
#!/bin/sh
case $1 in
  --mode) ;;
  --answers)
    # Asked while the service's server still starts, its answer waits until
    # that one serves, hangs or ended: no install's time, 1 s here, runs out
    # on a server that a busy machine is only slow to start.
    folder=$2
    says() { kill -0 "$(cat "$folder/$1")" 2> /dev/null; }
    while ! says serves && ! says hangs &&
      "$SYSTEMCTL" --user show ruddr-server.service | grep -qx ActiveState=active; do
      sleep 0.05
    done
'''
      '$answers'
      r'''
    if [ -d "$2/build.old" ]; then [ -e "$2/build.old/.answered" ]; exit; fi
    kill -0 "$(cat "$2/serves")" 2> /dev/null
    exit
    ;;
'''
      "  --back-on-data) printf '%s' '$notBackOnData'; exit 0 ;;\n"
      r'''
  *) exit 0 ;;
esac
rm -f serves hangs
'''
      r'''
copies() { [ -e ruddr.db.way-back ] || cp ruddr.db ruddr.db.way-back; }
kept() { [ ! -d build.old ] || echo "$1" > build.old/.data; }
copied() { [ -e build.old/.data ] && { [ -e ruddr.db.way-back ] || [ -e build.old/.answered ]; }; }
'''
      // Data it migrated, and what you did in it since, it leaves.
      '${migratesTo == null ? '' : 'case "\$(cat ruddr.db)" in\n'
                "  '$migratesTo'*) ;;\n"
                '  *) copies; kept migrated\n'
                "    printf '%s' '$migratesTo' > ruddr.db ;;\n"
                'esac\n'}'
      // One that replaces a version copies your data whatever it migrates.
      'if [ -d build.old/bundle ] && [ -e ruddr.db ] && ! copied; then\n'
      "  copies; kept 'as it was'\n"
      'fi\n'
      '${writes == null ? '' : "printf '%s' '$writes' > ruddr.db\n"}'
      '$then';
}
