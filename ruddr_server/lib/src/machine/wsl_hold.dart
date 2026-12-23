import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../process_end.dart';
import 'machine_service.dart';
import 'wsl_distro.dart';

/// Keeps the WSL distro the server runs in up for as long as the server
/// runs (S644).
///
/// WSL stops a distro 15 seconds after the last `wsl.exe` on Windows that
/// runs something in it ended, whatever still runs inside: "systemd
/// services will NOT keep your WSL instance alive" (Microsoft's *Use
/// systemd to manage Linux services with WSL*), nor does a user who
/// lingers. The app starts WSL with a `wsl.exe` that ends at once, so with
/// no terminal open on Windows, the server and the agents would stop with
/// it.
///
/// So the server runs a `wsl.exe` of its own, Windows' own by its path
/// ([WslDistro.wslOn]), with a shell in the distro that only waits. It
/// shows no window on Windows, as nothing the server runs there does. One
/// that ends, or can't run, is run again, at steps that double from
/// [shortest] to [longest], and said once in the log until one held for
/// [heldFor].
///
/// It ends with the server, however that ends, as the machine's PowerShell
/// loop does: at its stdin's end, or once it heard no beat ([beatOn]) for
/// [missed] of them. So a server that starts again leaves none behind.
final class WslHold {
  WslHold({
    required this.distro,
    this.windowsDrive = WslDistro.drive,
    this.beat = MachineService.loopBeat,
    this.missed = MachineService.loopBeatsMissed,
    this.shortest = const Duration(seconds: 1),
    this.longest = const Duration(minutes: 1),
    this.heldFor = const Duration(minutes: 1),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// The distro the server runs in, by its name ([WslDistro.find]).
  final String distro;

  /// Windows' drive C: as WSL mounts it.
  final Future<String?> Function() windowsDrive;

  /// How often the server beats on the shell's stdin.
  final Duration beat;

  /// How many beats in a row the shell waits for one before it ends.
  final int missed;

  /// How long after one ended the next runs, at first.
  final Duration shortest;

  /// The longest that wait grows to.
  final Duration longest;

  /// How long one runs to count as having held the distro: its end is said
  /// again, and the next runs after [shortest].
  final Duration heldFor;

  final void Function(String message) _log;

  var _closed = false;
  Process? _process;
  Timer? _pause;
  Completer<void>? _paused;
  Future<void> _keeping = Future.value();

  /// Holds the distro up from here on, until [close].
  void start() => _keeping = _keep();

  /// Lets go of the distro: its `wsl.exe` ends, and none runs again.
  Future<void> close() async {
    _closed = true;
    _pause?.cancel();
    if (_paused case final paused? when !paused.isCompleted) paused.complete();
    if (_process case final process?) {
      await endProcess(process, ask: process.stdin.close);
    }
    await _keeping;
  }

  Future<void> _keep() async {
    var wait = shortest;
    var said = false;
    while (!_closed) {
      final held = Stopwatch()..start();
      final why = await _hold();
      if (_closed) return;
      if (held.elapsed >= heldFor) {
        wait = shortest;
        said = false;
      }
      if (!said) {
        _log(
          'nothing keeps $distro up but the terminals open on Windows: $why; '
          'tried again until it holds',
        );
        said = true;
      }
      final paused = _paused = Completer<void>();
      _pause = Timer(wait, paused.complete);
      await paused.future;
      final next = wait * 2;
      wait = next < longest ? next : longest;
    }
  }

  /// Runs one `wsl.exe` that holds the distro, until it ends, and returns
  /// why it doesn't hold it any more.
  Future<String> _hold() async {
    final drive = await windowsDrive();
    if (drive == null) return 'WSL names no folder for Windows\' drive C:';
    if (_closed) return 'closed';
    final wsl = WslDistro.wslOn(drive);
    final Process process;
    try {
      process = await Process.start(
        wsl,
        [
          '-d',
          distro,
          // A folder of its own: it would look for the one it runs from.
          '--cd',
          '/',
          '--exec',
          'bash',
          '-c',
          'while read -r -t ${(beat * missed).inMilliseconds / 1000}; '
              'do :; done',
          // Its name, for who finds it among their processes.
          'ruddr-keeps-wsl-up',
        ],
        // Windows' own folder: a WSL one is a UNC path Windows warns of.
        workingDirectory: drive,
        // Its own words in UTF-8, which reach Windows as WSLENV names them.
        environment: {
          'WSL_UTF8': '1',
          'WSLENV': [
            'WSL_UTF8',
            ?Platform.environment['WSLENV'],
          ].join(':'),
        },
      );
    } on ProcessException catch (error) {
      return '$wsl didn\'t run: ${error.message}';
    }
    _process = process;
    final beats = beatOn(process, every: beat);
    // Its first words, and all of them read, so it never waits to write.
    String? words;
    Future<void> read(Stream<List<int>> from) => from
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen((line) {
          if (line.trim().isNotEmpty) words ??= line.trim();
        })
        .asFuture<void>()
        .catchError((Object _) {});
    final wrote = (read(process.stdout), read(process.stderr)).wait;
    // Closed as it started: [close] found none to end.
    if (_closed) await endProcess(process, ask: process.stdin.close);
    final code = await process.exitCode;
    beats.cancel();
    _process = null;
    await wrote;
    return switch (words) {
      final words? => 'its wsl.exe ended with $code, "$words"',
      null => 'its wsl.exe ended with $code',
    };
  }
}
