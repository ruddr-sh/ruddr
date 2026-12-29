import 'dart:async';

import 'package:hc_client/hc_client.dart';

import '../generated/protocol.dart';
import '../refusals.dart';
import '../transcripts/session_files.dart';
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
  /// [keptTranscriptOf] keeps it, in the file [files] finds it in (S778;
  /// SessionStarts). [log] tells what the gateway says, and [sessionsLog]
  /// what its sessions' writes do.
  factory ServerGateway.follow(
    String socketPath, {
    ({Duration min, Duration max})? backoff,
    Duration? heartbeatTimeout,
    DateTime Function()? now,
    void Function(String message)? log,
    void Function(String message)? sessionsLog,
    String Function(HcTerminal terminal, String path)? keptTranscriptOf,
    SessionFiles? files,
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
      files: files,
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
  /// terminal once the program ended or [within] passed. With [leftovers],
  /// what its programs left running ends before its terminal goes, as
  /// [TerminalLeftovers.end] ends it, given as long (S628), so that a
  /// terminal gone from hc left nothing running: the one end its program's
  /// end started already, if it did (S637).
  ///
  /// It goes on by what hc tells of the terminal, whatever its calls answer
  /// (S753): one whose answer leaves it open whether it did it
  /// ([mayHaveDone]) is asked once more, where the terminal still runs, or
  /// still stands, after it. Throws what else hc throws, [HcException]
  /// `not_found` for a terminal it no longer holds.
  Future<void> endTerminal(
    String address, {
    required Duration within,
    TerminalLeftovers? leftovers,
  }) async {
    if (!await _killed(address, within: within)) {
      await _killed(address, within: within);
    }
    await leftovers?.end(address, grace: within);
    await removeTerminal(address);
  }

  /// Kills the program at [address], and waits for its end, [within] at
  /// most. Returns whether that's all there is to ask: false for one that
  /// runs on after an answer that left it open.
  Future<bool> _killed(String address, {required Duration within}) async {
    var sure = true;
    try {
      if (!(await kill(address)).live) return true;
    } on Object catch (error) {
      if (!mayHaveDone(error)) rethrow;
      sure = false;
    }
    final waited = Stopwatch()..start();
    while (await _runs(address)) {
      if (waited.elapsed >= within) return sure;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return true;
  }

  /// Whether the program at [address] runs, as hc told of it, or, not told
  /// of its end, as it answers.
  Future<bool> _runs(String address) async {
    if (terminals[address] case HcTerminal(live: false)) return false;
    try {
      return (await get(address)).live;
    } on Object catch (error) {
      if (!mayHaveDone(error)) rethrow;
      return terminals[address]?.live ?? false;
    }
  }

  /// Removes the terminal at [address], hc's `terminal.rm`: asked again
  /// where the answer left it open ([mayHaveDone]) and hc hasn't told of its
  /// removal, which it tells before it answers. Throws what else hc throws.
  Future<void> removeTerminal(String address) async {
    try {
      await rm(address);
    } on Object catch (error) {
      if (!mayHaveDone(error)) rethrow;
      if (!terminals.containsKey(address)) return;
      try {
        await rm(address);
      } on HcException catch (error) {
        if (error.kind != 'not_found') rethrow;
      }
    }
  }

  /// Ends the program at [address] as [endTerminal] does, what it left
  /// running too with [leftovers], or removes its terminal once its
  /// program ended: a sign-in's (SignIns) and a terminal of yours (S378;
  /// ChatTerminals). Done too for a terminal hc no longer holds; throws
  /// what else hc throws.
  Future<void> closeTerminal(
    String address, {
    required Duration within,
    TerminalLeftovers? leftovers,
  }) async {
    try {
      final terminal = await get(address);
      if (terminal.live) {
        await endTerminal(
          address,
          within: within,
          leftovers: leftovers,
        );
      } else {
        await removeTerminal(address);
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
      (terminal) => terminal.turn > pressed.turn,
      within: within,
    );
    return switch (after) {
      null || HcTerminal(live: false) => 'exited',
      HcTerminal(:final turn) when turn > pressed.turn => 'stopped',
      _ => 'still_working',
    };
  }
}

/// How the server waits for what an agent's terminal comes to: by hc's mirror
/// of it, and no longer than its program runs. Whatever waits for a terminal
/// ends as that terminal does (S798), so what stood on it is told at once.
extension TerminalWait on HcGateway {
  /// Whether the program at [address] runs, as the mirror holds it now: not
  /// one that ended, nor one whose terminal is gone.
  bool runs(String address) => terminals[address]?.live ?? false;

  /// The terminal at [address] as the mirror holds it once [done] holds of
  /// it, now or as a change comes; once its program ended or its terminal
  /// went, whatever [done] waits for; or once [within] passed. Null for one
  /// that's gone.
  Future<HcTerminal?> mirroredWhen(
    String address,
    bool Function(HcTerminal terminal) done, {
    required Duration within,
  }) async {
    bool over() => switch (terminals[address]) {
      final terminal? when terminal.live => done(terminal),
      _ => true,
    };
    if (over()) return terminals[address];
    final met = Completer<void>();
    final listening = changes.listen((_) {
      if (!met.isCompleted && over()) met.complete();
    });
    try {
      await met.future.timeout(within, onTimeout: () {});
    } finally {
      await listening.cancel();
    }
    return terminals[address];
  }

  /// hc's own word on the terminal at [address], asked now, as its mirror may
  /// hear of a change after hc's answers tell it. Throws what hc throws, and
  /// for one whose program ended `finished`, as hc refuses to type there.
  Future<HcTerminal> running(String address) async {
    final terminal = await get(address);
    if (terminal.live) return terminal;
    throw HcException('finished', '$address has finished');
  }

  /// Waits [within], as between two reads of a screen, or until the program at
  /// [address] ended, when that comes first.
  Future<void> whileRuns(String address, {required Duration within}) =>
      mirroredWhen(address, (_) => false, within: within);
}

/// Whether hc may have done what it was asked, [error] its answer (S750): one
/// that never came, or its own that says so, as hc acts and then writes its
/// registry, which a slow or a full disk fails.
bool mayHaveDone(Object error) => error is HcUnavailableException && error.sent;

/// Whether hc refused what it was asked of a terminal, [error] its answer, as
/// its program ended or it's gone: nothing went in, nor will.
bool terminalEnded(Object error) =>
    error is HcException &&
    (error.kind == 'finished' || error.kind == 'not_found');

const _didNotStart =
    'It didn\'t start. Check that its program runs in a terminal.';
const _didNotAnswer = 'Its agent\'s terminal didn\'t answer. Try again.';

/// hc's [error] as the server's own (SPEC §12.1): its kind by hc's, in the
/// server's words where hc's name a terminal of its own, `t7`, or its own
/// state (S755), else in hc's, as why a program didn't start; null for an
/// error that isn't hc's. An agent's terminal's (AgentService); [whose] for
/// one of yours (ChatTerminals) and a sign-in's (SignIns), which run none.
AgentException? agentErrorOf(
  Object error, {
  String whose = 'the agent\'s',
}) => switch (error) {
  HcUnavailableException() when mayHaveDone(error) => refusal(
    AgentErrorKind.unavailable,
    'its answer was lost, so it may have gone through',
    says:
        'Ruddr can\'t tell whether this went through. Check the chat before '
        'you try again.',
  ),
  HcException(:final kind, :final message) => switch (kind) {
    'blocked' => refusal(
      AgentErrorKind.blocked,
      'the agent waits on you: answer it first',
      says: 'Its agent is asking something. Answer it first.',
    ),
    'finished' => AgentException(
      kind: AgentErrorKind.stopped,
      message: '$whose terminal has ended',
    ),
    'not_found' => AgentException(
      kind: AgentErrorKind.notFound,
      message: '$whose terminal is gone',
    ),
    'unavailable' => AgentException(
      kind: AgentErrorKind.failed,
      message: '$whose terminal isn\'t ready yet',
    ),
    'invalid_params' || 'spawn_failed' => refusal(
      AgentErrorKind.invalid,
      message,
      says: _didNotStart,
    ),
    _ => refusal(AgentErrorKind.failed, message, says: _didNotAnswer),
  },
  HcUnavailableException() => AgentException(
    kind: AgentErrorKind.unavailable,
    message: 'Ruddr can\'t reach the service that runs your agents',
  ),
  HcProtocolException() => refusal(
    AgentErrorKind.failed,
    error.message,
    says: _didNotAnswer,
  ),
  _ => null,
};
