import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';

import '../refusals.dart';
import 'programs.dart';

/// Whether an hc core shakes hands at [socket] within [wait]. A core that
/// answers in another protocol still answers: another one would find it
/// there. The installer's check asks so (machine_check.dart), and so does
/// the server's start of hc's core ([CoreStart]).
Future<bool> coreAnswers(
  String socket, {
  Duration wait = const Duration(seconds: 5),
}) async {
  try {
    final connection = await HcConnection.open(socket, timeout: wait);
    connection.close();
    return true;
  } on HcProtocolException {
    return true;
  } on HcUnavailableException {
    return false;
  }
}

/// Why hc's core wasn't started: [message] as the log has it, [says] as the
/// app shows it (S839).
final class CoreStartException implements Exception {
  const CoreStartException(
    this.message, {
    this.says =
        'hc didn\'t start. Try again, or run `hc server start` in a terminal.',
  });

  final String message;
  final String says;

  @override
  String toString() => message;
}

/// The server's start of hc's core (S232; docs/features/startup.md, The
/// server starts hc's default core; SPEC §7.1): at the server's start,
/// before its gateway connects, and on your click at the foot. When no
/// core answers on the socket the gateway connects to, [script],
/// `hooks/start-core.sh`, which the install runs too, runs hc's own
/// `hc server start` in your login shell with a clean environment, for the
/// session the server's environment names: none for hc's default core, the
/// official one your hc and herdr use, never one of the server's own. On
/// Linux, it starts nothing where your systemd user manager doesn't answer,
/// as hc would then put the core in the server's own unit, which its next
/// restart ends; on macOS, hc gives the core a launchd job of its own
/// (S277). A core that answers is left as it is. One start runs at a time:
/// a start asked while one runs ends with it.
final class CoreStart {
  CoreStart({
    required this.script,
    required this.hc,
    this.hcAdded,
    required this.shell,
    required this.environment,
    Map<String, String>? asHcHasIt,
    this.limit = const Duration(seconds: 15),
    this.wait = const Duration(seconds: 5),
    void Function(String message)? log,
  }) : asHcHasIt = asHcHasIt ?? environment,
       _log = log ?? ((_) {});

  /// The start's script, `start-core.sh` beside the hooks.
  final String script;

  /// The hc the script runs, by its full path; null where the machine's
  /// start found none.
  final String? hc;

  /// Where Ruddr added hc since the server started without it (S580;
  /// MachineAdds), which the script runs in [hc]'s place; null while it
  /// hasn't.
  final String? Function()? hcAdded;

  /// Your login shell, as the machine found it; null for none known, which
  /// the script takes as sh.
  final String? shell;

  /// How long a start runs before it's taken as failed: the foot's wait
  /// for hc's core (startup.md).
  final Duration limit;

  /// How long a core has to answer when the socket is asked.
  final Duration wait;

  /// The server's environment: the script's whole environment, which it
  /// cleans before hc runs, and where the session it's given is read.
  final Map<String, String> environment;

  /// [environment] as your login shell leaves it for hc's start
  /// ([environmentFor]), where the socket is read: [environment] itself
  /// when not given. The script gets [environment], never this, so a
  /// profile that derives hc's folders from what it's given derives them
  /// once.
  final Map<String, String> asHcHasIt;

  final void Function(String message) _log;

  Future<void>? _running;

  /// Why the last start failed, in words, whoever asked for it: the
  /// server's start, an add of hc's, or your click; null once one worked,
  /// or a core [answered], and before any failed. What the machine's
  /// readings tell while no core answers, as their `coreFailure`.
  String? get failure => _failure;
  String? _failure;

  /// Told as each start ends, so the machine's readings send its [failure]
  /// at once. Set by the server.
  void Function()? onChange;

  /// hc's core answers, whoever started it: why a start before it failed
  /// is past.
  void answered() => _failure = null;

  /// The line `--where` prints each variable on, after anything your
  /// profile prints.
  static const _whereMark = 'ruddr-hc:';

  /// [environment] with the variables hc reads its socket by as your login
  /// shell, [shell], gives them to hc's start (S277): [script]'s `--where`,
  /// run for the session [environment] names, as [start] runs the script.
  /// Your profile may name hc's folders itself, and hc puts the core's
  /// socket where it says, so the gateway and the installer's check ask
  /// there. An [environment] that names `HC_SOCKET` stands as it is, as no
  /// start of hc's makes that socket. So does one the script can't answer
  /// for within [wait], [log] saying why: hc's start goes through the same
  /// shell, and can't run either.
  static Future<Map<String, String>> environmentFor({
    required String script,
    required String? shell,
    required Map<String, String> environment,
    Duration wait = const Duration(seconds: 10),
    void Function(String message)? log,
  }) async {
    if (environment['HC_SOCKET']?.isNotEmpty ?? false) return environment;
    final session = switch (environment['HC_SESSION']) {
      final named? when named.isNotEmpty => named,
      _ => null,
    };
    Map<String, String> asItIs(String why) {
      log?.call(
        '$why: hc\'s socket is asked as the server\'s environment has it',
      );
      return environment;
    }

    final ProgramRun? ran;
    try {
      ran = await runWithin(
        script,
        ['--where', shell ?? '', ?session],
        timeout: wait,
        environment: environment,
        includeParentEnvironment: false,
      );
    } on ProcessException catch (error) {
      return asItIs('$script didn\'t run: ${error.message}');
    }
    if (ran == null) {
      return asItIs('$script --where didn\'t answer in ${wait.inSeconds} s');
    }
    final read = <String, String>{
      for (final line in ran.out.split('\n'))
        if (line.startsWith(_whereMark))
          if (line.substring(_whereMark.length).split('=') case [
            final name,
            ...final value,
          ] when name.isNotEmpty)
            name: value.join('='),
    };
    if (ran.code != 0 || read.isEmpty) {
      return asItIs(
        '$script --where failed with exit ${ran.code}: ${ran.err.trim()}',
      );
    }
    return {
      for (final MapEntry(:key, :value) in environment.entries)
        if (!read.containsKey(key)) key: value,
      for (final MapEntry(:key, :value) in read.entries)
        if (value.isNotEmpty) key: value,
    };
  }

  /// The session the script is given, which names the core: [environment]'s
  /// `HC_SESSION`; null for hc's default.
  String? get session => switch (environment['HC_SESSION']) {
    final session? when session.isNotEmpty => session,
    _ => null,
  };

  /// The socket asked, the one hc names for the session in [asHcHasIt]'s
  /// folders, where the gateway connects: its runtime folder, else, as on
  /// macOS, which sets none, its state folder, `XDG_STATE_HOME` or the
  /// home's `.local/state` ([hcSocketPath]); null where `HC_SOCKET` names
  /// another, which no start of hc's makes.
  String? get socket {
    if (asHcHasIt['HC_SOCKET']?.isNotEmpty ?? false) return null;
    return hcSocketPath({
      'XDG_RUNTIME_DIR': ?asHcHasIt['XDG_RUNTIME_DIR'],
      'XDG_STATE_HOME': ?asHcHasIt['XDG_STATE_HOME'],
      'HOME': ?asHcHasIt['HOME'],
      'HC_SESSION': ?asHcHasIt['HC_SESSION'],
    });
  }

  /// Starts hc's core when none answers on [socket], and returns once one
  /// does: at once when one answers already.
  ///
  /// Throws [CoreStartException] in words where it can't: a socket
  /// `HC_SOCKET` names, no hc, no user manager, a start that fails or runs
  /// past [limit], or no core answering after it.
  Future<void> start() =>
      _running ??= _kept().whenComplete(() => _running = null);

  /// A start, its [failure] kept as it ends.
  Future<void> _kept() async {
    try {
      await _start();
      _failure = null;
    } on CoreStartException catch (error) {
      _failure = error.says;
      rethrow;
    } finally {
      onChange?.call();
    }
  }

  Future<void> _start() async {
    final socket = this.socket;
    if (socket == null) {
      throw CoreStartException(
        'HC_SOCKET names its socket, ${asHcHasIt['HC_SOCKET']}, which no '
        'start of hc\'s makes',
        says:
            'HC_SOCKET sets where hc runs, so Ruddr can\'t start it. Start it '
            'there yourself.',
      );
    }
    if (await coreAnswers(socket, wait: wait)) return;
    final hc = this.hc ?? hcAdded?.call();
    if (hc == null) {
      throw CoreStartException(
        'hc isn\'t on this machine',
        says: 'hc isn\'t on $yourPc. Install it, then try again.',
      );
    }
    final which = session == null
        ? 'hc\'s default core'
        : 'hc\'s core for session $session';
    final starting = Stopwatch()..start();
    final Process process;
    try {
      process = await Process.start(
        script,
        [hc, shell ?? '', ?session],
        environment: environment,
        includeParentEnvironment: false,
      );
    } on ProcessException catch (error) {
      throw CoreStartException('$script didn\'t run: ${error.message}');
    }
    // Its end, and its output's, within [limit]: a process it left behind
    // may hold its output open past its own end, and no start waits on
    // that one. hc's status of the core it started is not needed.
    final errors = StringBuffer();
    final output = process.stdout.listen(null);
    final words = process.stderr.transform(utf8.decoder).listen(errors.write);
    final int code;
    try {
      (code, _, _) = await (
        process.exitCode,
        output.asFuture<void>(),
        words.asFuture<void>(),
      ).wait.timeout(limit);
    } on TimeoutException {
      process.kill(ProcessSignal.sigkill);
      unawaited(output.cancel());
      unawaited(words.cancel());
      throw CoreStartException(
        'starting $which didn\'t end in ${limit.inSeconds} s',
      );
    }
    final said = errors.toString().trim();
    if (code != 0) {
      throw CoreStartException(
        said.isEmpty ? 'starting $which failed with exit $code' : said,
      );
    }
    if (!await coreAnswers(socket, wait: wait)) {
      throw CoreStartException(
        '$hc server start ended, and no core answers on $socket',
      );
    }
    _log(
      'no core answered on $socket: started $which in '
      '${starting.elapsedMilliseconds} ms',
    );
  }
}
