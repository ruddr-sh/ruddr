import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'sign_in_start.dart';
import 'window_place.dart';

// WSL as the Windows app asks it (startup.md, *The app, on Windows*):
// whether it's here, read from its own file, which distros it has and which
// run, which starts nothing, a start, and a command run in it (S282),
// through `wsl.exe` with no window; and what puts an Ubuntu in it (A465).
//
// With no WSL here, Windows has a small `wsl.exe` of its own, which any call
// but its install's opens a window from, "Press any key to install…". So
// nothing here runs `wsl.exe` until WSL is there ([WslExe.installed]).

/// What a command run wrote, and how it ended: in WSL, or as the app sets
/// its server up on Linux (S282).
typedef CommandRun = ({int code, String out, String err});

/// WSL on this machine: whether it's here, its distros, which of them run,
/// a start, a command run in one, and what puts one in. Windows' runs
/// `wsl.exe` ([WslExe]); a test answers one of its own.
abstract interface class Wsl {
  /// Whether WSL is on this machine. It's read, and nothing is asked.
  Future<bool> installed();

  /// The names of the distros running now. It starts nothing.
  Future<Set<String>> running();

  /// The names of the distros here, WSL's default first, one that's busy
  /// among them, as while it's exported, converted or put in; null where WSL
  /// can't say. It starts nothing.
  Future<List<String>?> distros();

  /// Starts [distro], else WSL's default, and returns once it runs, held up
  /// long enough for a slow start to reach the server, which holds it from
  /// there. One that doesn't start throws [WslFailed], in WSL's own words;
  /// one that hasn't [within] is stopped, so that a start after it begins
  /// afresh, and throws [WslFailed.late].
  Future<void> start(String? distro, {required Duration within});

  /// Runs [command] in [distro], else WSL's default, as [user], else the
  /// one it starts as, from their home folder, which starts it if it
  /// doesn't run, and returns what it wrote and how it ended (S282); null
  /// for one still running [within], which is stopped. It reads [input],
  /// when given, as its own input, to its end. A `wsl.exe` that can't run
  /// throws [WslFailed].
  Future<CommandRun?> exec(
    String? distro,
    List<String> command, {
    String? user,
    required Duration within,
    Stream<List<int>>? input,
  });

  /// Tries whether this machine can run WSL, with nothing to download: a
  /// distro of an empty folder goes in, which starts WSL's machine, and out
  /// again. Returns what WSL said of it; null for one that didn't end.
  Future<CommandRun?> tryMachine();

  /// Downloads [distro] from Microsoft and puts it in, never started, and
  /// so asking nothing; [started] is told the process that does, once it
  /// runs. Returns what WSL said, and how it ended.
  Future<CommandRun> install(
    String distro, {
    required void Function(int process) started,
  });

  /// Has WSL open no welcome of its own, a window that comes over whatever is
  /// there as its first distro goes in, by the mark WSL keeps of one seen.
  /// One that's there is left as it is.
  Future<void> skipWelcome();

  /// How [distro] stands by WSL's own marks. It's read, and starts nothing.
  Future<DistroStand> standOf(String distro);

  /// Opens [distro] in a window of its own, as you do from Start: a new one
  /// asks its first questions there.
  Future<void> open(String distro);

  /// Ends [distro] and all that runs in it, so that its next start reads
  /// its settings anew: for one the app put in alone.
  Future<void> terminate(String distro);
}

/// How a distro stands by the marks WSL keeps of it ([WslExe.standOf]).
enum DistroStand {
  /// It's still going in.
  goingIn,

  /// It's in, and nobody has been through its first start, in which one of
  /// today's asks for a user's name and password: until then it starts as
  /// root, unless it was given a user some other way.
  unopened,

  /// It's in, with no first start to come.
  opened,
}

/// Why WSL didn't start, in its own words: the first line it wrote.
final class WslFailed implements Exception {
  const WslFailed(this.words);

  /// It hadn't started [within] its time.
  WslFailed.late(Duration within)
    : words = "didn't start in ${within.inSeconds} s";

  final String words;

  @override
  String toString() => words;
}

/// WSL on this machine, which `main` sets on Windows; none elsewhere, where
/// nothing asks it.
final wslProvider = Provider<Wsl?>((ref) => null);

/// Windows' WSL, through `wsl.exe`, which the app runs with no window and
/// which never takes the focus (A179's probe): its words in UTF-8, as
/// `WSL_UTF8` asks ([wslText]). None of its calls runs `wsl.exe` until
/// WSL is here ([installed]): one made before throws [WslFailed], and a list
/// names none. A test names another [executable], [program], [tar] and
/// [folder].
final class WslExe implements Wsl {
  const WslExe({
    required this.registry,
    this.executable = 'wsl.exe',
    this.program,
    this.tar,
    this.reg,
    this.cmd,
    this.folder,
  });

  /// Windows' registry, which names WSL's service once it's in.
  final Registry registry;

  final String executable;

  /// Where WSL's own `wsl.exe` is once it's here, else `WSL\\wsl.exe` in
  /// Program Files. A WSL without it is Windows' older one, whose distros
  /// have no systemd, which the server runs on.
  final String? program;

  /// Windows' own `tar.exe`, else by its path in System32: another on the
  /// PATH, as Git's, takes `C:` for a computer's name.
  final String? tar;

  /// Windows' own `reg.exe` and `cmd.exe`, else by their paths in System32.
  final String? reg;
  final String? cmd;

  /// The folder [tryMachine] works in, made and removed by it, which WSL
  /// must reach by the same path: never one Windows keeps to a package
  /// alone.
  final Directory? folder;

  /// Its own file's path, where nothing else names one.
  static String _under(String variable, String fallback, String rest) =>
      '${Platform.environment[variable] ?? fallback}$rest';

  /// By its own file and its service, which its installer puts in after it:
  /// between the two, a call still reaches Windows' small `wsl.exe`, which
  /// says there's no WSL (A466).
  @override
  Future<bool> installed() async =>
      registry.has(service, ofMachine: true) &&
      await File(
        program ?? _under('ProgramFiles', r'C:\Program Files', r'\WSL\wsl.exe'),
      ).exists();

  /// The key of WSL's own service, the machine's.
  static const service = r'SYSTEM\CurrentControlSet\Services\WSLService';

  /// Throws where WSL isn't here, so that nothing runs `wsl.exe` then.
  Future<void> _here() async {
    if (!await installed()) throw const WslFailed("WSL isn't installed");
  }

  /// A list that fails, as `--running` may with none running, names none.
  @override
  Future<Set<String>> running() async {
    if (!await installed()) return const {};
    final ran = await _run(['--list', '--running', '--quiet']);
    return ran.code == 0 ? distrosIn(ran.out) : const {};
  }

  /// `--all`, since `--list` leaves out one that's busy, which the app would
  /// take for one that's gone.
  @override
  Future<List<String>?> distros() async {
    if (!await installed()) return const [];
    final ran = await _run(['--list', '--all', '--quiet']);
    return ran.code == 0 ? [...distrosIn(ran.out)] : null;
  }

  /// How long a start's `wsl.exe` stays in the distro: WSL stops one 15 s
  /// after its last `wsl.exe` ended, whatever still starts inside, and a PC
  /// just turned on can take longer than that to reach the server (A481).
  /// The start at sign-in holds it as long (`windows/runner/wsl_start.cpp`).
  static const holds = Duration(minutes: 10);

  /// What a start's command writes first, which says that WSL runs it.
  static const _runs = 'ruddr-wsl-runs';

  /// Runs a command in it that says it runs, which ends the start, then
  /// stays for [holds]; a `wsl.exe` that hasn't run it [within] is stopped,
  /// by its own process.
  @override
  Future<void> start(String? distro, {required Duration within}) async {
    final ran = await _run(
      [
        if (distro != null) ...['-d', distro],
        '--exec',
        '/bin/sh',
        '-c',
        'echo $_runs; exec sleep ${holds.inSeconds}',
      ],
      within: within,
      until: _runs,
    );
    if (ran.code == 0) return;
    throw WslFailed(
      firstLineOf(ran.out) ??
          firstLineOf(ran.err) ??
          'wsl.exe ended with ${ran.code}',
    );
  }

  /// `wsl.exe --cd ~ --exec`, which runs [command] itself, never through a
  /// shell of WSL's, and gives it [input] byte for byte.
  @override
  Future<CommandRun?> exec(
    String? distro,
    List<String> command, {
    String? user,
    required Duration within,
    Stream<List<int>>? input,
  }) async {
    await _here();
    try {
      return await runWithin(
        executable,
        [
          if (distro != null) ...['-d', distro],
          if (user != null) ...['-u', user],
          '--cd',
          '~',
          '--exec',
          ...command,
        ],
        within: within,
        environment: _utf8,
        input: input,
      );
    } on ProcessException catch (failed) {
      throw WslFailed(firstLineOf(failed.message) ?? 'wsl.exe failed');
    }
  }

  /// The distro [tryMachine] puts in, a moment long.
  static const tried = 'ruddr-check';

  /// How long WSL's machine has to start, the first time.
  static const _tryWithin = Duration(minutes: 2);

  /// The distro is an archive of an empty `etc`, all WSL asks of one
  /// (S636's report). One left by a try cut short goes first.
  @override
  Future<CommandRun?> tryMachine() async {
    await _here();
    final work = folder ?? await Directory.systemTemp.createTemp('ruddr-wsl-');
    final slash = Platform.pathSeparator;
    final archive = '${work.path}${slash}empty.tar';
    try {
      await Directory('${work.path}${slash}etc').create(recursive: true);
      final packed = await runWithin(
        tar ?? _under('SystemRoot', r'C:\Windows', r'\System32\tar.exe'),
        ['-cf', archive, '-C', work.path, 'etc'],
        within: _tryWithin,
      );
      if (packed == null || packed.code != 0) return packed;
      await _run(['--unregister', tried]);
      return await runWithin(
        executable,
        [
          '--import',
          tried,
          '${work.path}${slash}disk',
          archive,
          '--version',
          '2',
        ],
        within: _tryWithin,
        environment: _utf8,
      );
    } finally {
      await _run(['--unregister', tried]);
      try {
        await work.delete(recursive: true);
      } on FileSystemException {
        // One held for a moment, as by a scanner, stays: it says nothing of
        // the machine.
      }
    }
  }

  @override
  Future<CommandRun> install(
    String distro, {
    required void Function(int process) started,
  }) => _run(['--install', distro, '--no-launch'], started: started);

  /// WSL keeps the mark itself, `OOBEComplete`, and opens its welcome where
  /// it has none (`LxssUserSession.cpp`, `_LaunchOOBEIfNeeded`). It's no
  /// documented setting: a WSL that stops reading it shows its welcome
  /// again, and nothing else changes. `reg.exe` writes it, since what a
  /// package writes there itself is private to it, while a program it starts
  /// runs outside of it. One that can't leaves the welcome to show.
  @override
  Future<void> skipWelcome() async {
    final had = await _reg(['query', _entries, '/v', _welcomed]);
    if (had?.code != 1) return;
    await _reg([
      ...['add', _entries, '/v', _welcomed],
      ...['/t', 'REG_DWORD', '/d', '1', '/f'],
    ]);
  }

  static const _welcomed = 'OOBEComplete';

  /// By [distro]'s entry in the registry, where WSL's service writes
  /// `State`, 3 while it goes in, and `RunOOBE`, 1 until its first questions
  /// are answered, in whichever window, as it writes `DefaultUid`, whom it
  /// starts as (`DistributionRegistration.cpp`, `WslCoreInstance.cpp`; A486).
  /// One that starts as anyone but root has its person, though its questions
  /// were never asked (A506). One that can't be read is taken as it is.
  @override
  Future<DistroStand> standOf(String distro) async {
    final ran = await _reg(['query', _entries, '/s']);
    return distroStandIn(ran?.out ?? '', distro);
  }

  /// Runs Windows' `reg.exe` with [arguments]; null where it can't.
  Future<CommandRun?> _reg(List<String> arguments) async {
    try {
      return await runWithin(
        reg ?? _under('SystemRoot', r'C:\Windows', r'\System32\reg.exe'),
        arguments,
        within: _readWithin,
      );
    } on ProcessException {
      return null;
    }
  }

  /// Where WSL keeps an entry for each distro.
  static const _entries =
      r'HKCU\Software\Microsoft\Windows\CurrentVersion\Lxss';

  static const _readWithin = Duration(seconds: 30);

  /// By `start`, which gives it a window: one the app runs itself has none.
  /// The app goes on beside it, with none of cmd.exe's words, which would end
  /// only as the window closed (A466).
  @override
  Future<void> open(String distro) async {
    await _here();
    try {
      await runWithin(
        cmd ?? _under('SystemRoot', r'C:\Windows', r'\System32\cmd.exe'),
        ['/c', 'start', '', executable, '-d', distro],
        within: _readWithin,
        words: false,
      );
    } on ProcessException catch (failed) {
      throw WslFailed(firstLineOf(failed.message) ?? 'cmd.exe failed');
    }
  }

  @override
  Future<void> terminate(String distro) => _run(['--terminate', distro]);

  /// Runs `wsl.exe` with [arguments], stopped once it ran [within], when
  /// given, which throws [WslFailed.late] once it ended; left to run on once
  /// it wrote [until], when given. One that can't run throws [WslFailed].
  Future<CommandRun> _run(
    List<String> arguments, {
    Duration? within,
    String? until,
    void Function(int process)? started,
  }) async {
    await _here();
    final CommandRun? ran;
    try {
      ran = await runWithin(
        executable,
        arguments,
        within: within,
        until: until,
        environment: _utf8,
        started: started,
      );
    } on ProcessException catch (failed) {
      throw WslFailed(firstLineOf(failed.message) ?? 'wsl.exe failed');
    }
    return ran ?? (throw WslFailed.late(within!));
  }

  /// What `wsl.exe` is run with: its words in UTF-8.
  static const _utf8 = {'WSL_UTF8': '1'};
}

/// Runs [executable] with [arguments], and [environment] beside the app's:
/// what it wrote, read by [text], and how it ended. It reads [input], when
/// given, to its end. One still running [within], when given, is stopped,
/// by its own process, and gives null once it ended. One that writes [until],
/// plain ASCII, when given, is left to run on from there, by itself, and
/// reads as ended well, having written nothing. With [words] false, one that
/// ended reads as having written nothing: a program it leaves running, as
/// `start` does, can hold open what it wrote to for as long as that one runs.
/// [started] is told its process as it starts. Throws [ProcessException] when
/// it can't run.
Future<CommandRun?> runWithin(
  String executable,
  List<String> arguments, {
  Duration? within,
  String? until,
  bool words = true,
  Map<String, String>? environment,
  Stream<List<int>>? input,
  String Function(List<int> bytes) text = wslText,
  void Function(int process)? started,
}) async {
  final process = await Process.start(
    executable,
    arguments,
    environment: environment,
  );
  started?.call(process.pid);
  final wrote = Completer<int>();
  final out = process.stdout.fold(<int>[], (all, bytes) {
    all.addAll(bytes);
    if (until != null &&
        !wrote.isCompleted &&
        latin1.decode(all).contains(until)) {
      wrote.complete(0);
    }
    return all;
  });
  final err = process.stderr.fold(<int>[], (all, bytes) => all..addAll(bytes));
  if (input != null) unawaited(_give(input, process.stdin));
  final ends = Future.any([process.exitCode, wrote.future]);
  final int code;
  try {
    code = await (within == null ? ends : ends.timeout(within));
  } on TimeoutException {
    process.kill();
    await process.exitCode;
    out.ignore();
    err.ignore();
    return null;
  }
  if (wrote.isCompleted) return (code: 0, out: '', err: '');
  if (!words) return (code: code, out: '', err: '');
  return (code: code, out: text(await out), err: text(await err));
}

/// Gives [input] to a command, [stdin] its own, and ends it there. A command
/// that ends before it read it all leaves the rest: how it ended says why.
Future<void> _give(Stream<List<int>> input, IOSink stdin) async {
  stdin.done.ignore();
  try {
    await stdin.addStream(input);
  } on Object {
    // It ended, or was stopped, or [input] did: it reads no more.
  } finally {
    await stdin.close().then<void>((_) {}, onError: (Object _) {});
  }
}

/// What `wsl.exe` wrote, [bytes]: UTF-8, as `WSL_UTF8` asks, or UTF-16, as
/// a WSL that doesn't read it writes, its first character's high byte 0.
String wslText(List<int> bytes) {
  final bom = bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE;
  if (!bom && (bytes.length < 2 || bytes[1] != 0)) {
    return utf8.decode(bytes, allowMalformed: true);
  }
  final units = [
    for (var at = bom ? 2 : 0; at + 1 < bytes.length; at += 2)
      bytes[at] | bytes[at + 1] << 8,
  ];
  return String.fromCharCodes(units);
}

/// The distros `wsl.exe --list`, `--quiet`, names in [text], one a line: a
/// line with a space in it, as words saying none runs, names none.
Set<String> distrosIn(String text) => {
  for (final line in const LineSplitter().convert(text))
    if (line.trim() case final name when name.isNotEmpty)
      if (!name.contains(RegExp(r'\s'))) name,
};

/// Those of [distros] that are yours, in their order: a tool's own, which it
/// puts beside yours for itself, is none (the coordinator, 2026-12-23), nor
/// is the one the app tries WSL's machine with ([WslExe.tried]). It's asked
/// wherever the app picks a distro, since a tool's can be WSL's default.
List<String> yoursOf(Iterable<String> distros) => [
  for (final distro in distros)
    if (!_tools.contains(distro) && !distro.startsWith(_podman)) distro,
];

/// The distros of Docker Desktop and Rancher Desktop, and the app's own.
const _tools = {
  'docker-desktop',
  'docker-desktop-data',
  'rancher-desktop',
  'rancher-desktop-data',
  WslExe.tried,
};

/// What each of Podman's machines starts with, as `podman-machine-default`.
const _podman = 'podman-machine-';

/// How [distro] stands by [text], WSL's entries as `reg.exe query` writes
/// them: a key on a line of its own, then a line for each of its values, its
/// name, its kind and what it holds.
DistroStand distroStandIn(String text, String distro) {
  final entries = <Map<String, String>>[];
  for (final line in const LineSplitter().convert(text)) {
    if (line.startsWith('HKEY_')) entries.add({});
    if (_value.firstMatch(line) case final value? when entries.isNotEmpty) {
      entries.last[value[1]!] = value[2]!.trim();
    }
  }
  final entry = entries
      .where((entry) => entry['DistributionName'] == distro)
      .firstOrNull;
  return switch (entry) {
    {'State': '0x3'} => DistroStand.goingIn,
    {'DefaultUid': final uid} when uid != '0x0' => DistroStand.opened,
    {'RunOOBE': '0x1'} => DistroStand.unopened,
    _ => DistroStand.opened,
  };
}

final _value = RegExp(r'^ {4}(\S+) {4}REG_\w+ {4}(.*)$');

/// The first line of [text] with words on it, trimmed; null for none.
String? firstLineOf(String text) => const LineSplitter()
    .convert(text)
    .map((line) => line.trim())
    .where((line) => line.isNotEmpty)
    .firstOrNull;

/// The last line of [text] with words on it, trimmed; null for none.
String? lastLineOf(String text) => const LineSplitter()
    .convert(text)
    .map((line) => line.trim())
    .where((line) => line.isNotEmpty)
    .lastOrNull;

/// The file this machine keeps the distro its server last named in, beside
/// the window's other files ([keptFileHere]).
class WslFile {
  WslFile(this.file);

  final File file;

  /// `wsl.json` where the app keeps its files on this device. None without
  /// a folder for it.
  static WslFile? here() => switch (keptFileHere('wsl.json')) {
    final file? => WslFile(file),
    null => null,
  };

  /// The distro kept; null while none is, or what's kept names none.
  Future<String?> read() async {
    try {
      return decode(await file.readAsString());
    } on FileSystemException {
      // None kept yet.
      return null;
    }
  }

  /// Keeps [distro], whole or not at all ([writeWhole]).
  Future<void> write(String distro) => writeWhole(file, encode(distro));

  /// [kept] as the distro it names; null for none.
  static String? decode(String kept) {
    try {
      if (jsonDecode(kept) case {
        'distro': final String distro,
      } when distro.isNotEmpty) {
        return distro;
      }
    } on FormatException {
      // Not a distro.
    }
    return null;
  }

  static String encode(String distro) => jsonEncode({'distro': distro});
}

/// Where this machine keeps the distro its server last named, which `main`
/// sets on Windows; none in tests, unless one gives it.
final wslFileProvider = Provider<WslFile?>((ref) => null);

/// The distro kept as the window starts ([WslFile]), which `main` sets.
final wslDistroAtStartProvider = Provider<String?>((ref) => null);

/// The distro the server last named, kept for the next window: the one
/// whose running says WSL runs, and that Start the WSL and the app's entry
/// in Startup apps start; none until the server names one, when WSL's
/// default stands for it.
final wslDistroProvider = NotifierProvider<WslDistro, String?>(WslDistro.new);

class WslDistro extends Notifier<String?> {
  /// The keeping of each change so far, in turn.
  Future<void> _kept = Future.value();

  @override
  String? build() => ref.read(wslDistroAtStartProvider);

  /// The server named [distro]: kept, for the next window too, and for
  /// the app's entry in Startup apps, which starts it when you sign in.
  void named(String distro) {
    if (distro == state) return;
    state = distro;
    ref.read(signInStartProvider)?.keep(distro);
    final file = ref.read(wslFileProvider);
    if (file == null) return;
    _kept = _kept.then((_) => file.write(distro)).catchError((Object _) {});
  }
}
