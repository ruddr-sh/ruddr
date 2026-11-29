import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';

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

/// Why hc's core wasn't started, in words.
final class CoreStartException implements Exception {
  const CoreStartException(this.message);

  final String message;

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
/// official one your hc and herdr use, never one of the server's own. It
/// starts nothing where your systemd user manager doesn't answer, as hc
/// would then put the core in the server's own unit, which its next restart
/// ends. A core that answers is left as it is. One start runs at a time: a
/// start asked while one runs ends with it.
final class CoreStart {
  CoreStart({
    required this.script,
    required this.hc,
    required this.shell,
    required this.environment,
    this.limit = const Duration(seconds: 15),
    this.wait = const Duration(seconds: 5),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// The start's script, `start-core.sh` beside the hooks.
  final String script;

  /// The hc the script runs, by its full path; null where the machine has
  /// none.
  final String? hc;

  /// Your login shell, as the machine found it; null for none known, which
  /// the script takes as sh.
  final String? shell;

  /// How long a start runs before it's taken as failed: the foot's wait
  /// for hc's core (startup.md).
  final Duration limit;

  /// How long a core has to answer when the socket is asked.
  final Duration wait;

  /// The server's environment: the script's whole environment, which it
  /// cleans before hc runs, and where the socket and the session are read.
  final Map<String, String> environment;

  final void Function(String message) _log;

  Future<void>? _running;

  /// The session the core is named by: the environment's `HC_SESSION`;
  /// null for hc's default.
  String? get session => switch (environment['HC_SESSION']) {
    final session? when session.isNotEmpty => session,
    _ => null,
  };

  /// The socket asked, the one hc names for [session] in the
  /// environment's runtime folder, where the gateway connects; null where
  /// `HC_SOCKET` names another, which no start of hc's makes, or where no
  /// runtime folder is known.
  String? get socket {
    if (environment['HC_SOCKET']?.isNotEmpty ?? false) return null;
    try {
      return hcSocketPath({
        'XDG_RUNTIME_DIR': ?environment['XDG_RUNTIME_DIR'],
        'HC_SESSION': ?session,
      });
    } on StateError {
      return null;
    }
  }

  /// Starts hc's core when none answers on [socket], and returns once one
  /// does: at once when one answers already.
  ///
  /// Throws [CoreStartException] in words where it can't: a socket
  /// `HC_SOCKET` names or no runtime folder, no hc, no user manager, a
  /// start that fails or runs past [limit], or no core answering after it.
  Future<void> start() =>
      _running ??= _start().whenComplete(() => _running = null);

  Future<void> _start() async {
    final socket = this.socket;
    if (socket == null) {
      throw CoreStartException(
        switch (environment['HC_SOCKET']) {
          final named? when named.isNotEmpty =>
            'HC_SOCKET names its socket, $named, which no start of hc\'s '
                'makes',
          _ => 'XDG_RUNTIME_DIR isn\'t set, so hc\'s socket isn\'t known',
        },
      );
    }
    if (await coreAnswers(socket, wait: wait)) return;
    final hc = this.hc;
    if (hc == null) {
      throw const CoreStartException('hc isn\'t on this machine');
    }
    final which = session == null
        ? 'hc\'s default core'
        : 'hc\'s core for session $session';
    final started = DateTime.now();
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
      '${DateTime.now().difference(started).inMilliseconds} ms',
    );
  }
}
