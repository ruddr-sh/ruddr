part of 'agent_machine.dart';

/// Who asks a move (S156): you, through the app or `ruddr`; the server, by
/// its own rules and timers; the agent, through hc's reports and its
/// transcripts; or hc, answering what the server asked of it.
enum Asker { you, server, agent, hc }

/// Who asked a move, and why, in a few words, as "Pause all" or "new CLI
/// 2.1.330" (S156): every state the record enters and every row of its log
/// keeps one.
final class Cause {
  const Cause(this.who, this.why);

  final Asker who;
  final String why;

  Map<String, Object?> toJson() => {'who': who.name, 'why': why};

  static Cause fromJson(Map<String, Object?> json) => Cause(
    Asker.values.byName(json['who']! as String),
    json['why']! as String,
  );

  @override
  bool operator ==(Object other) =>
      other is Cause && other.who == who && other.why == why;

  @override
  int get hashCode => Object.hash(who, why);

  @override
  String toString() => '${who.name}: $why';
}

/// Why a pause was asked, and so why a paused agent is paused (S156).
enum PauseCause {
  /// Your Pause or Pause now.
  you,

  /// Pause all, which holds it until Resume all.
  pauseAll,

  /// Your Archive: a running agent pauses first.
  archive,

  /// The server's weekly pause of a resting team, which a turn calls off.
  weekly,

  /// A project's rename, which resumes it once its folder moved.
  rename,

  /// Its coordinator's pause, which takes its members first.
  team,

  /// A move of the server's whose new process ended or was refused: it
  /// waits for you, its line saying why.
  server,
}

/// What a resume is for (S156).
enum ResumeCause {
  /// Your Resume.
  you,

  /// Resume all: only what Pause all holds, and every interrupted agent.
  all,

  /// The server's restart, which found a message waiting to wake it.
  restart,

  /// The rename that paused it, once its folder moved.
  rename,
}

/// Why the server relaunches a running agent at its next rest (S156).
enum RelaunchCause {
  /// A new CLI (§8.6).
  newCli,

  /// Its launch is behind what its role or the server launches now (§8.6).
  behind,

  /// Its role's file leaves out other than it did (S121).
  leftOut,
}

/// A move asked of an agent's record (S156): each is applied whole, or
/// refused there and then with its reason.
sealed class AgentMove {
  const AgentMove();

  /// Who asked it, and why.
  Cause get cause;

  /// One of the agent's own turn's moves, kept in memory only: what hc and
  /// its transcripts say of a running agent, told again after a restart.
  /// The log keeps one only when it moves the record to another state.
  bool get turn => false;

  /// Its name in the log.
  String get name;
}

/// A move of the agent's own turn, about the terminal [terminal] (S156):
/// refused as stale when that's no longer its terminal.
sealed class TerminalMove extends AgentMove {
  const TerminalMove(this.terminal);

  /// The hc address of the terminal it's about.
  final String terminal;

  @override
  bool get turn => true;
}

/// An outcome of what the record's latest passing move asked, or of its
/// timer (S156): refused as stale for any other attempt.
sealed class AttemptMove extends AgentMove {
  const AttemptMove(this.attempt);

  /// The attempt it answers.
  final int attempt;
}

// The agent's.

/// What hc reports of terminal [terminal]: its status word, and whether an
/// Allow? or its own dialog asks something of you.
final class Reported extends TerminalMove {
  const Reported(super.terminal, this.status, {this.asks = false});

  final AgentState status;
  final bool asks;

  @override
  Cause get cause => Cause(Asker.agent, status.name);

  @override
  String get name => 'reported';
}

/// Something went into the agent: the typing the machine asked as [ask]
/// ([TypeIn]: your message, a mail, a watch line, the held ones, the try's
/// note), or, with no [ask], what came another way, as your keys in its
/// terminal. A turn begins; with no [ask], it resolves no ask.
final class Typed extends TerminalMove {
  const Typed(super.terminal, {this.ask});

  /// The ask it resolves, as its [TypeIn] named it.
  final int? ask;

  @override
  Cause get cause => const Cause(Asker.agent, 'typed');

  @override
  String get name => 'typed';
}

/// The typing the machine asked as [ask] ([TypeIn]) didn't go in, as when
/// hc refused the send: its ask's mark goes, and no turn begins for it.
final class NotTyped extends TerminalMove {
  const NotTyped(super.terminal, {required this.ask});

  /// The ask it resolves, as its [TypeIn] named it.
  final int ask;

  @override
  Cause get cause => const Cause(Asker.agent, 'not typed');

  @override
  String get name => 'notTyped';
}

/// hc answered the lane's typing of [ask]; before its [Typed], the answer
/// tells it went in. With no [ask], one that came another way: it resolves
/// none.
final class LaneAnswered extends TerminalMove {
  const LaneAnswered(super.terminal, {this.ask});

  /// The ask it resolves, as its [TypeIn] named it.
  final int? ask;

  @override
  Cause get cause => const Cause(Asker.agent, 'lane answered');

  @override
  String get name => 'laneAnswered';
}

/// Whether Claude's own queue holds something, as its transcript tells.
final class Queued extends TerminalMove {
  const Queued(super.terminal, {required this.queued});

  final bool queued;

  @override
  Cause get cause => Cause(Asker.agent, queued ? 'queued' : 'queue empty');

  @override
  String get name => 'queued';
}

/// The transcript marked a turn's end, one that didn't fail.
final class TurnEnded extends TerminalMove {
  const TurnEnded(super.terminal);

  @override
  Cause get cause => const Cause(Asker.agent, 'turn ended');

  @override
  String get name => 'turnEnded';
}

/// The transcript marked a turn ended short on a cause Ruddr resumes, with
/// the interruption auto resume keeps for it.
final class TurnFailed extends TerminalMove {
  const TurnFailed(super.terminal, this.interruption);

  final Interruption interruption;

  @override
  Cause get cause =>
      Cause(Asker.agent, interruption.cause?.name ?? 'interrupted');

  @override
  String get name => 'turnFailed';
}

/// Its compaction's line, from the transcript.
final class Compacted extends TerminalMove {
  const Compacted(super.terminal);

  @override
  Cause get cause => const Cause(Asker.agent, 'compacted');

  @override
  String get name => 'compacted';
}

/// A background task the agent started, from the transcript.
final class BackgroundStarted extends TerminalMove {
  const BackgroundStarted(super.terminal, {required this.task});

  /// The task's id: a replay counts it once.
  final String task;

  @override
  Cause get cause => const Cause(Asker.agent, 'background task started');

  @override
  String get name => 'backgroundStarted';
}

/// A background task of the agent's ended.
final class BackgroundEnded extends TerminalMove {
  const BackgroundEnded(super.terminal, {required this.task});

  /// The task's id.
  final String task;

  @override
  Cause get cause => const Cause(Asker.agent, 'background task ended');

  @override
  String get name => 'backgroundEnded';
}

/// Its transcript named its session.
final class SessionKnown extends TerminalMove {
  const SessionKnown(super.terminal);

  @override
  Cause get cause => const Cause(Asker.agent, 'session known');

  @override
  String get name => 'sessionKnown';
}

/// Its process ended: an exit, or the end the server asked.
final class ProcessEnded extends TerminalMove {
  const ProcessEnded(super.terminal);

  @override
  Cause get cause => const Cause(Asker.agent, 'its process ended');

  @override
  String get name => 'processEnded';
}

/// hc lost its terminal, as when hc or WSL restart.
final class TerminalLost extends TerminalMove {
  const TerminalLost(super.terminal);

  @override
  bool get turn => false;

  @override
  Cause get cause => const Cause(Asker.hc, 'its terminal went with hc');

  @override
  String get name => 'terminalLost';
}

// hc's answers.

/// hc's address for the launch of [attempt]: its answer, or its terminal
/// of that attempt found once its answer was lost.
final class Launched extends AttemptMove {
  const Launched(super.attempt, this.terminal);

  final String terminal;

  @override
  Cause get cause => const Cause(Asker.hc, 'launched');

  @override
  String get name => 'launched';
}

/// hc refused the launch of [attempt].
final class LaunchRefused extends AttemptMove {
  const LaunchRefused(super.attempt, this.why);

  final String why;

  @override
  Cause get cause => Cause(Asker.hc, why);

  @override
  String get name => 'launchRefused';
}

/// hc's answer to the launch of [attempt] was lost: its terminal joins
/// once hc reports it.
final class LaunchLost extends AttemptMove {
  const LaunchLost(super.attempt);

  @override
  Cause get cause => const Cause(Asker.hc, 'its answer was lost');

  @override
  String get name => 'launchLost';
}

/// A terminal labelled [attempt] ended before hc's answer to its launch
/// came, or before it joined: hc tells it by its `ruddr.attempt` label.
final class AttemptEnded extends AttemptMove {
  const AttemptEnded(super.attempt);

  @override
  Cause get cause => const Cause(Asker.hc, 'its new process ended');

  @override
  String get name => 'attemptEnded';
}

/// A bring-in's wait moved to [step].
final class ComingInStep extends AttemptMove {
  const ComingInStep(super.attempt, this.step);

  final ComingIn step;

  @override
  Cause get cause => Cause(Asker.hc, step.name);

  @override
  String get name => 'comingIn';
}

/// A bring-in that didn't come in.
final class DidNotComeIn extends AttemptMove {
  const DidNotComeIn(super.attempt, this.why);

  final String why;

  @override
  Cause get cause => Cause(Asker.hc, why);

  @override
  String get name => 'didNotComeIn';
}

/// The pick typed for [attempt] was taken.
final class PickTaken extends AttemptMove {
  const PickTaken(super.attempt);

  @override
  Cause get cause => const Cause(Asker.agent, 'pick taken');

  @override
  String get name => 'pickTaken';
}

/// The pick typed for [attempt] was refused: it's dropped.
final class PickRefused extends AttemptMove {
  const PickRefused(super.attempt, this.why);

  final String why;

  @override
  Cause get cause => Cause(Asker.agent, why);

  @override
  String get name => 'pickRefused';
}

/// What [attempt]'s Typing step typed didn't go in.
final class TypeFailed extends AttemptMove {
  const TypeFailed(super.attempt, this.why);

  final String why;

  @override
  Cause get cause => Cause(Asker.hc, why);

  @override
  String get name => 'typeFailed';
}

// The server's.

/// 20 s after its terminal ran, Starting's agent reported no status.
final class NoStatus extends AttemptMove {
  const NoStatus(super.attempt);

  @override
  Cause get cause => const Cause(Asker.server, 'no status in 20 s');

  @override
  String get name => 'noStatus';
}

/// 20 s after a launch's lost answer, no terminal of it came.
final class NoTerminal extends AttemptMove {
  const NoTerminal(super.attempt);

  @override
  Cause get cause => const Cause(Asker.server, 'no terminal in 20 s');

  @override
  String get name => 'noTerminal';
}

/// A minute after its pause began, its agent still named no session.
final class NoSession extends AttemptMove {
  const NoSession(super.attempt);

  @override
  Cause get cause => const Cause(Asker.server, 'no session in a minute');

  @override
  String get name => 'noSession';
}

/// Whether a pause compacts first, its context over the threshold.
final class PauseCompacts extends AttemptMove {
  const PauseCompacts(super.attempt, {required this.compacts});

  final bool compacts;

  @override
  Cause get cause =>
      Cause(Asker.server, compacts ? 'over the threshold' : 'under it');

  @override
  String get name => 'pauseCompacts';
}

/// Two minutes after a role's compaction was owed, its `/compact` hadn't
/// gone in: the move rests without it.
final class RoleCompactSkipped extends AttemptMove {
  const RoleCompactSkipped(super.attempt);

  @override
  Cause get cause =>
      const Cause(Asker.server, 'its transcripts unread in 2 minutes');

  @override
  String get name => 'roleCompactSkipped';
}

/// The server relaunches the agent at its next rest, for [why].
final class Relaunch extends AgentMove {
  const Relaunch(this.why, {this.detail});

  final RelaunchCause why;

  /// As the new CLI's version.
  final String? detail;

  @override
  Cause get cause => Cause(
    Asker.server,
    [
      switch (why) {
        RelaunchCause.newCli => 'new CLI',
        RelaunchCause.behind => 'its launch is behind',
        RelaunchCause.leftOut => 'its role leaves out other than it did',
      },
      ?detail,
    ].join(' '),
  );

  @override
  String get name => 'relaunch';
}

/// The idle rule's compaction.
final class IdleCompact extends AgentMove {
  const IdleCompact();

  @override
  Cause get cause => const Cause(Asker.server, 'the idle rule');

  @override
  String get name => 'idleCompact';
}

/// Auto resume's next try of an interrupted agent.
final class NextTry extends AgentMove {
  const NextTry();

  @override
  Cause get cause => const Cause(Asker.server, 'its next try');

  @override
  String get name => 'nextTry';
}

/// Auto resume kept the interruption, as its next try moved.
final class InterruptionKept extends AgentMove {
  const InterruptionKept(this.failure, this.interruption);

  /// The failure it keeps, by its interruption record's id.
  final int failure;
  final Interruption interruption;

  @override
  Cause get cause => const Cause(Asker.server, 'auto resume');

  @override
  String get name => 'interruptionKept';
}

/// Six hours without getting through: it waits for you.
final class GiveUp extends AgentMove {
  const GiveUp();

  @override
  Cause get cause => const Cause(Asker.server, '6 hours');

  @override
  String get name => 'giveUp';
}

/// The messages of held batch [batch] went: it closes, whatever became of
/// the ask that typed it. A replay, or an unknown batch's, takes none.
final class HeldGone extends AgentMove {
  const HeldGone(this.batch);

  /// The held batch, as its held typing's [TypeIn] named it.
  final int batch;

  @override
  bool get turn => true;

  @override
  Cause get cause => const Cause(Asker.server, 'held messages went');

  @override
  String get name => 'heldGone';
}

/// The server's restart, or hc's coming back: the record as stored, read
/// with hc's snapshot of the agent's terminals.
final class Recovered extends AgentMove {
  const Recovered(this.terminals, {this.sessionHeld = false});

  /// The terminals hc runs for the agent's chat, by their `ruddr.chat`
  /// label.
  final List<HcTerminal> terminals;

  /// Whether a process holds Claude's session.
  final bool sessionHeld;

  @override
  Cause get cause => const Cause(Asker.server, 'restart');

  @override
  String get name => 'recovered';
}

/// A terminal as hc's snapshot has it (S156).
final class HcTerminal {
  const HcTerminal(
    this.address, {
    required this.createdAt,
    this.attempt,
    this.status = AgentState.unknown,
    this.asks = false,
  });

  final String address;

  /// Its `ruddr.attempt` label; null for one launched before S156.
  final int? attempt;
  final DateTime createdAt;
  final AgentState status;
  final bool asks;
}

// Yours.

/// Pause, Pause now, Pause all, the archive's, the weekly pause, a
/// rename's or a coordinator's: [cause] says which, [now] hurries it.
final class Pause extends AgentMove {
  const Pause({this.why = PauseCause.you, this.now = false});

  final PauseCause why;
  final bool now;

  @override
  Cause get cause => Cause(
    switch (why) {
      PauseCause.weekly || PauseCause.server => Asker.server,
      _ => Asker.you,
    },
    now ? 'Pause now' : _pauseWhy(why),
  );

  @override
  String get name => 'pause';
}

String _pauseWhy(PauseCause why) => switch (why) {
  PauseCause.you => 'Pause',
  PauseCause.pauseAll => 'Pause all',
  PauseCause.archive => 'Archive',
  PauseCause.weekly => 'the weekly pause',
  PauseCause.rename => 'the rename',
  PauseCause.team => 'its coordinator\'s pause',
  PauseCause.server => 'its move failed',
};

/// Cancel of a pause.
final class CancelPause extends AgentMove {
  const CancelPause();

  @override
  Cause get cause => const Cause(Asker.you, 'Cancel');

  @override
  String get name => 'cancel';
}

/// Resume, Resume all, the restart's or the rename's.
final class Resume extends AgentMove {
  const Resume({this.why = ResumeCause.you});

  final ResumeCause why;

  @override
  Cause get cause => switch (why) {
    ResumeCause.you => const Cause(Asker.you, 'Resume'),
    ResumeCause.all => const Cause(Asker.you, 'Resume all'),
    ResumeCause.restart => const Cause(Asker.server, 'a message waits'),
    ResumeCause.rename => const Cause(Asker.server, 'the rename'),
  };

  @override
  String get name => 'resume';
}

/// Archive.
final class Archive extends AgentMove {
  const Archive();

  @override
  Cause get cause => const Cause(Asker.you, 'Archive');

  @override
  String get name => 'archive';
}

/// Reopen.
final class Reopen extends AgentMove {
  const Reopen();

  @override
  Cause get cause => const Cause(Asker.you, 'Reopen');

  @override
  String get name => 'reopen';
}

/// Your message to it, or an @ naming it.
final class YourMessage extends AgentMove {
  const YourMessage();

  @override
  Cause get cause => const Cause(Asker.you, 'your message');

  @override
  String get name => 'yourMessage';
}

/// Another agent's message to it, or the server's line: a mail, a watch
/// line, a unit's line. While it moves, as through a fresh start, it's
/// held, and goes in once its new terminal is ready (C11, chat 27).
final class TheirMessage extends AgentMove {
  const TheirMessage();

  @override
  Cause get cause => const Cause(Asker.agent, 'another agent\'s message');

  @override
  String get name => 'theirMessage';
}

/// Compact now.
final class CompactNow extends AgentMove {
  const CompactNow();

  @override
  Cause get cause => const Cause(Asker.you, 'Compact now');

  @override
  String get name => 'compactNow';
}

/// Start fresh, yours or, at its next rest, its role's (S125).
final class StartFresh extends AgentMove {
  const StartFresh({this.byRole = false});

  final bool byRole;

  @override
  Cause get cause => byRole
      ? const Cause(Asker.server, 'its role starts fresh')
      : const Cause(Asker.you, 'Start fresh');

  @override
  String get name => 'startFresh';
}

/// Undo of a Start fresh: back on the earlier session.
final class UndoFresh extends AgentMove {
  const UndoFresh();

  @override
  Cause get cause => const Cause(Asker.you, 'Undo');

  @override
  String get name => 'undoFresh';
}

/// Your pick of what it runs on; [runsOnIt] when it runs on that already.
final class Pick extends AgentMove {
  const Pick(this.choice, {this.runsOnIt = false});

  final RunsOn choice;
  final bool runsOnIt;

  @override
  Cause get cause => Cause(Asker.you, '${choice.model} ${choice.effort}');

  @override
  String get name => 'pick';
}

/// Your pick's cancel.
final class DropPick extends AgentMove {
  const DropPick();

  @override
  Cause get cause => const Cause(Asker.you, 'pick dropped');

  @override
  String get name => 'dropPick';
}

/// A role given to it, [role] null for none; [hasIt] when it has it
/// already.
final class TakeRole extends AgentMove {
  const TakeRole(this.role, {this.hasIt = false});

  final String? role;
  final bool hasIt;

  @override
  Cause get cause => Cause(Asker.you, 'role ${role ?? 'none'}');

  @override
  String get name => 'takeRole';
}

/// Stop: its process ends.
final class Stop extends AgentMove {
  const Stop();

  @override
  Cause get cause => const Cause(Asker.you, 'Stop');

  @override
  String get name => 'stop';
}

/// Delete.
final class Delete extends AgentMove {
  const Delete();

  @override
  Cause get cause => const Cause(Asker.you, 'Delete');

  @override
  String get name => 'delete';
}

/// A member detached from its team: an ended one is paused on its last
/// session.
final class Detach extends AgentMove {
  const Detach();

  @override
  Cause get cause => const Cause(Asker.you, 'Detach');

  @override
  String get name => 'detach';
}

/// How a record begins (S156).
sealed class FirstMove {
  const FirstMove(this.kind);

  final AgentKind kind;

  Cause get cause;
}

/// A launch: a new chat, a member, a coordinator.
final class FirstLaunch extends FirstMove {
  const FirstLaunch(super.kind, {this.why = 'a new chat'});

  final String why;

  @override
  Cause get cause => Cause(Asker.you, why);
}

/// A bring-in of a session that runs elsewhere, its wait at [step].
final class BringIn extends FirstMove {
  const BringIn(super.kind, {this.step = ComingIn.loading});

  final ComingIn step;

  @override
  Cause get cause => const Cause(Asker.you, 'Bring in');
}

/// What a move asks the service to do once its record is stored (S156).
/// Each effect's outcome comes back as a move; none writes the record.
sealed class AgentEffect {
  const AgentEffect();
}

/// What a launch is.
enum LaunchKind { first, resume, fresh, undo }

/// Runs the agent in hc for [attempt], its terminal labelled
/// `ruddr.attempt=<attempt>`: on its session for a resume, the pick and
/// the role it takes with it.
final class Launch extends AgentEffect {
  const Launch(this.attempt, this.kind, {this.pick, this.role});

  final int attempt;
  final LaunchKind kind;
  final RunsOn? pick;
  final RoleChoice? role;

  @override
  bool operator ==(Object other) =>
      other is Launch &&
      other.attempt == attempt &&
      other.kind == kind &&
      _sameJson(other.pick?.toJson(), pick?.toJson()) &&
      other.role == role;

  @override
  int get hashCode => Object.hash(attempt, kind, role);

  @override
  String toString() =>
      'Launch($attempt, ${kind.name}${pick == null ? '' : ', pick'}'
      '${role == null ? '' : ', role ${role!.role}'})';
}

/// Finds hc's terminal of [attempt], asking [Launched] for it, else runs
/// [attempt]'s launch again.
final class Replay extends AgentEffect {
  const Replay(this.attempt);

  final int attempt;

  @override
  bool operator ==(Object other) => other is Replay && other.attempt == attempt;

  @override
  int get hashCode => attempt.hashCode;

  @override
  String toString() => 'Replay($attempt)';
}

/// Ends terminal [terminal].
final class EndTerminal extends AgentEffect {
  const EndTerminal(this.terminal);

  final String terminal;

  @override
  bool operator ==(Object other) =>
      other is EndTerminal && other.terminal == terminal;

  @override
  int get hashCode => terminal.hashCode;

  @override
  String toString() => 'EndTerminal($terminal)';
}

/// Interrupts terminal [terminal]'s turn, as Pause now does.
final class Interrupt extends AgentEffect {
  const Interrupt(this.terminal);

  final String terminal;

  @override
  bool operator ==(Object other) =>
      other is Interrupt && other.terminal == terminal;

  @override
  int get hashCode => terminal.hashCode;

  @override
  String toString() => 'Interrupt($terminal)';
}

/// What [TypeIn] types.
enum Typing {
  /// The message just asked.
  message,

  /// Every held message, in order.
  held,

  /// "Continue where you stopped."
  resumeNote,

  /// `/compact`.
  compact,

  /// The pending pick.
  pick,
}

/// Types [what] into terminal [terminal], for [attempt] when its outcome
/// answers a Typing step. A message, the held ones and the try's note are
/// asks: [ask] names it, and the lane's reports on it name it too.
final class TypeIn extends AgentEffect {
  const TypeIn(this.terminal, this.what, {this.attempt, this.ask, this.batch});

  final String terminal;
  final Typing what;
  final int? attempt;
  final int? ask;

  /// The held batch a held typing types, as its [HeldGone] names it.
  final int? batch;

  @override
  bool operator ==(Object other) =>
      other is TypeIn &&
      other.terminal == terminal &&
      other.what == what &&
      other.attempt == attempt &&
      other.ask == ask &&
      other.batch == batch;

  @override
  int get hashCode => Object.hash(terminal, what, attempt, ask, batch);

  @override
  String toString() =>
      'TypeIn($terminal, ${what.name}'
      '${attempt == null ? '' : ', attempt $attempt'}'
      '${ask == null ? '' : ', ask $ask'}'
      '${batch == null ? '' : ', batch $batch'})';
}

/// Keeps the message just asked for later, in order: it goes in with
/// [Typing.held].
final class Hold extends AgentEffect {
  const Hold();

  @override
  bool operator ==(Object other) => other is Hold;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'Hold';
}

/// Asks whether a pause compacts first, answered by [PauseCompacts].
final class CheckPauseCompaction extends AgentEffect {
  const CheckPauseCompaction(this.attempt);

  final int attempt;

  @override
  bool operator ==(Object other) =>
      other is CheckPauseCompaction && other.attempt == attempt;

  @override
  int get hashCode => attempt.hashCode;

  @override
  String toString() => 'CheckPauseCompaction($attempt)';
}

/// Asks [move] once [after] has passed.
final class After extends AgentEffect {
  const After(this.after, this.move);

  final Duration after;
  final AttemptMove move;

  @override
  bool operator ==(Object other) =>
      other is After &&
      other.after == after &&
      other.move.runtimeType == move.runtimeType &&
      other.move.attempt == move.attempt;

  @override
  int get hashCode => Object.hash(after, move.runtimeType, move.attempt);

  @override
  String toString() => 'After($after, ${move.name} ${move.attempt})';
}

/// Forgets the chat: Delete.
final class Forget extends AgentEffect {
  const Forget();

  @override
  bool operator ==(Object other) => other is Forget;

  @override
  int get hashCode => 1;

  @override
  String toString() => 'Forget';
}

bool _sameJson(Object? a, Object? b) => jsonEncode(a) == jsonEncode(b);
