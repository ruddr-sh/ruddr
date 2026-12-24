import 'dart:async';

import 'package:hc_client/hc_client.dart';

import '../generated/protocol.dart';
import '../transcripts/session_starts.dart';
import 'terminal_leftovers.dart';

/// What the server's gateway to hc follows and needs (SPEC §7.1, §7.4).
/// The package's defaults are every terminal, from any core with framed
/// mode and the event channel.
abstract final class ServerHc {
  /// The terminals the server launched, labelled `app=ruddr`: the mirror
  /// holds them alone.
  static const filter = {'app': 'ruddr'};

  /// The features the server needs of a core: the package's, and `status`,
  /// its agents' own reports.
  static const requiredFeatures = {
    ...HcConnection.defaultRequiredFeatures,
    'status',
  };

  /// The key hc's `terminal.interrupt` presses for a program that reports
  /// its status, as each of the server's agents does: Esc.
  static const interruptKey = 'esc';

  /// How long hc's `terminal.interrupt` watches for what its key did, its
  /// default: a stop key the server presses itself is watched as long
  /// ([TurnStop.stopTurn]).
  static const interruptWatch = Duration(seconds: 10);
}

/// The server's gateway to hc (SPEC §7.1), and what follows it from before
/// it starts, so its first snapshot counts (§9.1): the sessions each
/// SessionStart hook tells on its terminals, put in the server's form as
/// they come (S268; [SessionStarts]). The server, and each test of what it
/// builds on hc, take hc from here, so what follows it is the same in both
/// (S364).
final class ServerGateway {
  ServerGateway._(this.gateway, this.sessionStarts);

  /// Follows the core at [socketPath]: the terminals [ServerHc.filter]
  /// names, from a core with [ServerHc.requiredFeatures], retrying after
  /// [backoff]'s `min`, doubled up to its `max`, and subscribing again
  /// after [heartbeatTimeout] with nothing from hc, else the package's;
  /// its sessions stamped by [now], each transcript where
  /// [keptTranscriptOf] keeps it (SessionStarts). [log] tells what the
  /// gateway says, and [sessionsLog] what its sessions' writes do.
  factory ServerGateway.follow(
    String socketPath, {
    ({Duration min, Duration max})? backoff,
    Duration? heartbeatTimeout,
    DateTime Function()? now,
    void Function(String message)? log,
    void Function(String message)? sessionsLog,
    String Function(HcTerminal terminal, String path)? keptTranscriptOf,
  }) {
    final gateway = switch ((backoff, heartbeatTimeout)) {
      (null, null) => HcGateway(
        socketPath: socketPath,
        filter: ServerHc.filter,
        requiredFeatures: ServerHc.requiredFeatures,
        log: log,
      ),
      (null, final heartbeat?) => HcGateway(
        socketPath: socketPath,
        filter: ServerHc.filter,
        requiredFeatures: ServerHc.requiredFeatures,
        heartbeatTimeout: heartbeat,
        log: log,
      ),
      ((:final min, :final max), null) => HcGateway(
        socketPath: socketPath,
        filter: ServerHc.filter,
        requiredFeatures: ServerHc.requiredFeatures,
        minBackoff: min,
        maxBackoff: max,
        log: log,
      ),
      ((:final min, :final max), final heartbeat?) => HcGateway(
        socketPath: socketPath,
        filter: ServerHc.filter,
        requiredFeatures: ServerHc.requiredFeatures,
        minBackoff: min,
        maxBackoff: max,
        heartbeatTimeout: heartbeat,
        log: log,
      ),
    };
    final sessionStarts = SessionStarts(
      gateway: gateway,
      now: now,
      log: sessionsLog,
      keptPathOf: keptTranscriptOf,
    )..start();
    return ServerGateway._(gateway, sessionStarts);
  }

  final HcGateway gateway;
  final SessionStarts sessionStarts;

  /// Stops following its sessions; its gateway stops with what started it.
  Future<void> close() => sessionStarts.close();
}

/// How the server ends a terminal of its own (S104): Stop's, a chat's
/// record's end, a second agent's, a subscription's read with no message
/// (S223; TokenReads), a sign-in's (S351) and a terminal of yours (S378).
extension TerminalEnd on HcGateway {
  /// Ends the program at [address], hc's `terminal.kill`, then removes its
  /// terminal once the program ended or [within] passed, by [now]. With
  /// [leftovers], what its programs left running ends before its terminal
  /// goes, as [TerminalLeftovers.end] ends it, given as long (S628), so
  /// that a terminal gone from hc left nothing running: the one end its
  /// program's end started already, if it did (S637). Throws what hc
  /// throws, [HcException] `not_found` for a terminal it no longer holds.
  Future<void> endTerminal(
    String address, {
    required Duration within,
    DateTime Function() now = DateTime.now,
    TerminalLeftovers? leftovers,
  }) async {
    var terminal = await kill(address);
    final deadline = now().add(within);
    while (terminal.live && now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      terminal = await get(address);
    }
    await leftovers?.end(address, grace: within);
    await rm(address);
  }

  /// Ends the program at [address] as [endTerminal] does, what it left
  /// running too with [leftovers], or removes its terminal once its
  /// program ended: a sign-in's (SignIns) and a terminal of yours (S378;
  /// ChatTerminals). Done too for a terminal hc no longer holds; throws
  /// what else hc throws.
  Future<void> closeTerminal(
    String address, {
    required Duration within,
    DateTime Function() now = DateTime.now,
    TerminalLeftovers? leftovers,
  }) async {
    try {
      final terminal = await get(address);
      if (terminal.live) {
        await endTerminal(
          address,
          within: within,
          now: now,
          leftovers: leftovers,
        );
      } else {
        await rm(address);
      }
    } on HcException catch (error) {
      if (error.kind != 'not_found') rethrow;
    }
  }
}

/// How the server stops an agent's turn with the key its agent takes
/// (S535; AgentProgram.stopKey): Pause's, Pause all's, a limit's wait's
/// and a restart's, the box's Stop, and a message sent to stop the turn
/// first.
extension TurnStop on HcGateway {
  /// Presses [key], by hc's names, to stop the turn at [address], and says
  /// what followed as hc's `terminal.interrupt` says it: `stopped`, its
  /// program left working; `exited`, it ended; `still_working`, neither
  /// within [within]. hc's interrupt presses [ServerHc.interruptKey] for a
  /// program that reports its status, so that key goes through it; any
  /// other goes through `terminal.keys`, and the mirror tells what
  /// followed, hc's count of the terminal's turns moving as its status
  /// leaves `working`. Throws what hc throws.
  Future<String> stopTurn(
    String address, {
    required String key,
    Duration within = ServerHc.interruptWatch,
  }) async {
    if (key == ServerHc.interruptKey) {
      return (await interrupt(address)).outcome;
    }
    final pressed = await keys(address, [key]);
    final after = await mirroredWhen(
      address,
      (terminal) =>
          terminal == null || !terminal.live || terminal.turn > pressed.turn,
      within: within,
    );
    return switch (after) {
      null || HcTerminal(live: false) => 'exited',
      HcTerminal(:final turn) when turn > pressed.turn => 'stopped',
      _ => 'still_working',
    };
  }

  /// The terminal at [address] as the mirror holds it once [done] holds of
  /// it, now or as a change comes, or once [within] passed: null for none.
  Future<HcTerminal?> mirroredWhen(
    String address,
    bool Function(HcTerminal? terminal) done, {
    required Duration within,
  }) async {
    if (done(terminals[address])) return terminals[address];
    final met = Completer<void>();
    final listening = changes.listen((_) {
      if (!met.isCompleted && done(terminals[address])) met.complete();
    });
    try {
      await met.future.timeout(within, onTimeout: () {});
    } finally {
      await listening.cancel();
    }
    return terminals[address];
  }
}

/// hc's [error] as the server's own (SPEC §12.1): its kind by hc's, in
/// hc's words; null for an error that isn't hc's. A chat's terminal's
/// (AgentService) and a sign-in's (SignIns).
AgentException? agentErrorOf(Object error) => switch (error) {
  HcException() => AgentException(
    kind: switch (error.kind) {
      'blocked' => AgentErrorKind.blocked,
      'finished' => AgentErrorKind.stopped,
      'not_found' => AgentErrorKind.notFound,
      'invalid_params' || 'spawn_failed' => AgentErrorKind.invalid,
      _ => AgentErrorKind.failed,
    },
    message: error.message,
  ),
  HcUnavailableException() => AgentException(
    kind: AgentErrorKind.unavailable,
    message: error.message,
  ),
  HcProtocolException() => AgentException(
    kind: AgentErrorKind.failed,
    message: error.message,
  ),
  _ => null,
};
