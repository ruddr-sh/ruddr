import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'sign_in_start.dart';
import 'window_place.dart';

// WSL as the Windows app asks it (startup.md, *The app, on Windows*): which
// distros run, which starts nothing, its default, a start, and a command
// run in it (S282), through `wsl.exe` with no window.

/// What a command run wrote, and how it ended: in WSL, or as the app sets
/// its server up on Linux (S282).
typedef CommandRun = ({int code, String out, String err});

/// WSL on this machine: which distros run, its default, a start, and a
/// command run in it. Windows' runs `wsl.exe` ([WslExe]); a test answers
/// one of its own.
abstract interface class Wsl {
  /// The names of the distros running now. It starts nothing.
  Future<Set<String>> running();

  /// WSL's default distro, by its name; null for none.
  Future<String?> defaultDistro();

  /// Starts [distro], else WSL's default, and returns once it runs, held up
  /// long enough for a slow start to reach the server, which holds it from
  /// there. One that doesn't start throws [WslFailed], in WSL's own words;
  /// one that hasn't [within] is stopped, so that a start after it begins
  /// afresh, and throws [WslFailed.late].
  Future<void> start(String? distro, {required Duration within});

  /// Runs [command] in [distro], else WSL's default, from your home folder,
  /// which starts it if it doesn't run, and returns what it wrote and how
  /// it ended (S282); null for one still running [within], which is
  /// stopped. It reads [input], when given, as its own input, to its end. A
  /// `wsl.exe` that can't run throws [WslFailed].
  Future<CommandRun?> exec(
    String? distro,
    List<String> command, {
    required Duration within,
    Stream<List<int>>? input,
  });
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
/// `WSL_UTF8` asks ([wslText]). A test names another [executable].
final class WslExe implements Wsl {
  const WslExe({this.executable = 'wsl.exe'});

  final String executable;

  /// A list that fails, as `--running` may with none running, names none.
  @override
  Future<Set<String>> running() async {
    final ran = await _run(['--list', '--running', '--quiet']);
    return ran.code == 0 ? distrosIn(ran.out) : const {};
  }

  @override
  Future<String?> defaultDistro() async {
    final ran = await _run(['--list', '--verbose']);
    return ran.code == 0 ? defaultDistroIn(ran.out) : null;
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
    final CommandRun ran;
    try {
      ran = await _run(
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
    } on ProcessException catch (failed) {
      throw WslFailed(firstLineOf(failed.message) ?? 'wsl.exe failed');
    }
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
    required Duration within,
    Stream<List<int>>? input,
  }) async {
    try {
      return await runWithin(
        executable,
        [
          if (distro != null) ...['-d', distro],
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

  /// Runs `wsl.exe` with [arguments], stopped once it ran [within], when
  /// given, which throws [WslFailed.late] once it ended; left to run on once
  /// it wrote [until], when given.
  Future<CommandRun> _run(
    List<String> arguments, {
    Duration? within,
    String? until,
  }) async =>
      await runWithin(
        executable,
        arguments,
        within: within,
        until: until,
        environment: _utf8,
      ) ??
      (throw WslFailed.late(within!));

  /// What `wsl.exe` is run with: its words in UTF-8.
  static const _utf8 = {'WSL_UTF8': '1'};
}

/// Runs [executable] with [arguments], and [environment] beside the app's:
/// what it wrote, read by [text], and how it ended. It reads [input], when
/// given, to its end. One still running [within], when given, is stopped,
/// by its own process, and gives null once it ended. One that writes [until],
/// plain ASCII, when given, is left to run on from there, by itself, and
/// reads as ended well, having written nothing. Throws [ProcessException]
/// when it can't run.
Future<CommandRun?> runWithin(
  String executable,
  List<String> arguments, {
  Duration? within,
  String? until,
  Map<String, String>? environment,
  Stream<List<int>>? input,
  String Function(List<int> bytes) text = wslText,
}) async {
  final process = await Process.start(
    executable,
    arguments,
    environment: environment,
  );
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

/// The distros `wsl.exe --list --quiet` names in [text], one a line: a
/// line with a space in it, as words saying none runs, names none.
Set<String> distrosIn(String text) => {
  for (final line in const LineSplitter().convert(text))
    if (line.trim() case final name when name.isNotEmpty)
      if (!name.contains(RegExp(r'\s'))) name,
};

/// The distro `wsl.exe --list --verbose` marks with `*` in [text], its
/// default; null for none.
String? defaultDistroIn(String text) {
  for (final line in const LineSplitter().convert(text)) {
    final words = line.trim().split(RegExp(r'\s+'));
    if (words.length >= 2 && words.first == '*') return words[1];
  }
  return null;
}

/// The first line of [text] with words on it, trimmed; null for none.
String? firstLineOf(String text) => const LineSplitter()
    .convert(text)
    .map((line) => line.trim())
    .where((line) => line.isNotEmpty)
    .firstOrNull;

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
