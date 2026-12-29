part of 'agent_machine.dart';

/// The columns a chat's row held its agent's state in (S167), as its
/// writers wrote them before its record: [AgentMachine.rowOf] gives them
/// from the record, its projection, which readers read since the columns
/// went (S170), and [AgentMachine.recordOf] the record they make. Its
/// session's id and its deletion stay the row's own.
final class AgentColumns {
  const AgentColumns({
    this.hcAddress,
    this.endedAt,
    this.launchUnanswered = false,
    this.pausing = false,
    this.pausedAt,
    this.resuming = false,
    this.relaunching = false,
    this.inPauseAll = false,
    this.comingIn,
    this.freshing = false,
    this.archivedAt,
    this.interruption,
    this.pick,
    this.takesRole,
    this.compactsForRole,
    this.asleep = false,
  });

  final String? hcAddress;
  final DateTime? endedAt;
  final bool launchUnanswered;
  final bool pausing;
  final DateTime? pausedAt;
  final bool resuming;
  final bool relaunching;
  final bool inPauseAll;
  final ComingIn? comingIn;
  final bool freshing;
  final DateTime? archivedAt;
  final Interruption? interruption;

  /// `pickModel` and `pickEffort`.
  final RunsOn? pick;
  final RoleChoice? takesRole;
  final DateTime? compactsForRole;

  /// Whether it's at rest with no process ([AgentRecord.restsDown]; S783), its
  /// [pausedAt] beside it.
  final bool asleep;

  Map<String, Object?> toJson() => {
    'hcAddress': ?hcAddress,
    'endedAt': ?endedAt?.toUtc().toIso8601String(),
    if (launchUnanswered) 'launchUnanswered': true,
    if (pausing) 'pausing': true,
    'pausedAt': ?pausedAt?.toUtc().toIso8601String(),
    if (resuming) 'resuming': true,
    if (relaunching) 'relaunching': true,
    if (inPauseAll) 'inPauseAll': true,
    'comingIn': ?comingIn?.name,
    if (freshing) 'freshing': true,
    'archivedAt': ?archivedAt?.toUtc().toIso8601String(),
    'interruption': ?interruption?.toJson(),
    'pick': ?pick?.toJson(),
    if (takesRole != null) 'takesRole': {'role': takesRole!.role},
    'compactsForRole': ?compactsForRole?.toUtc().toIso8601String(),
    if (asleep) 'asleep': true,
  };

  /// Equal when every column holds the same: a time by its moment.
  @override
  bool operator ==(Object other) =>
      other is AgentColumns &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;

  @override
  String toString() => jsonEncode(toJson());
}

/// The record a row's columns made, and the columns a record gives (S167).
abstract final class _Columns {
  /// The record [c] makes, as the migration reads each combination of them
  /// that today's writers reach (`s156-stages-ask2.md`, "The migration, by
  /// combination"), read in this order, `freshing` first. Every fact of
  /// them is kept, so [rowOf] gives them back.
  static AgentRecord recordOf(
    AgentColumns c, {
    required AgentKind kind,
    required bool session,
    required DateTime at,
    required Cause cause,
  }) {
    var id = 0;
    int next() => ++id;
    var attempt = 1;
    final ended = c.endedAt != null;
    final live = c.hcAddress != null && !ended;
    final archived = c.archivedAt != null;
    final moving = c.freshing || c.relaunching || c.resuming;
    // Start fresh on a running agent before its mark: Moving at its stop,
    // which waits for its mark.
    final unmarked = c.freshing && live && !c.pausing && !c.relaunching;
    final pausedFor = c.inPauseAll
        ? PauseCause.pauseAll
        : archived
        ? PauseCause.archive
        : PauseCause.you;
    final goal = archived ? PauseGoal.archived : PauseGoal.paused;
    final AgentStand? from = !moving
        ? null
        : c.relaunching
        // A relaunch's, or a fresh start's from running: its own pause.
        ? const Running()
        : ended
        ? const Ended()
        : c.pausedAt != null
        ? Paused(archived ? PauseCause.archive : pausedFor)
        : const Running();
    final starting =
        c.comingIn != null ||
        (c.launchUnanswered && !ended) ||
        (!moving && c.hcAddress == null && !ended && c.pausedAt == null);

    final terminals = <TerminalRec>[];
    if (c.hcAddress case final address?) {
      final terminal = next();
      terminals.add(
        TerminalRec(
          terminal,
          address: address,
          phase: ended ? TerminalPhase.ended : TerminalPhase.live,
          session: session,
          // A bring-in's terminal comes in once its agent reports.
          firstStatus: !(starting && live),
          closedSeq: ended ? next() : null,
        ),
      );
    } else if (c.pausedAt != null) {
      // Its terminal ended for the pause: the row keeps no address of it.
      final terminal = next();
      terminals.add(
        TerminalRec(
          terminal,
          address: '',
          phase: TerminalPhase.ended,
          session: session,
          firstStatus: true,
          closedSeq: next(),
        ),
      );
    }

    final launches = <LaunchRec>[
      if (starting)
        LaunchRec(
          next(),
          attempt: attempt,
          first: true,
          comingIn: c.comingIn,
          // Unanswered, hc's answer is lost to the record: a terminal it
          // runs later still joins.
          phase: live
              ? LaunchPhase.launched
              : c.launchUnanswered
              ? LaunchPhase.lost
              : LaunchPhase.sent,
          terminal: live ? c.hcAddress : null,
          session: session,
        )
      else if (c.launchUnanswered)
        // An end after its lost answer: Ended, its answer still lost to
        // the record, its wait over.
        LaunchRec(
          next(),
          attempt: attempt,
          first: true,
          phase: LaunchPhase.lost,
          over: true,
          session: session,
        ),
    ];

    final pauses = <PauseRec>[];
    if (c.pausedAt != null && !c.pausing && (from == null || from is Paused)) {
      pauses.add(
        PauseRec(
          next(),
          attempt: attempt,
          cause: pausedFor,
          goal: goal,
          step: PauseStep.stop,
          phase: PausePhase.done,
        ),
      );
    } else if (!moving && (c.pausing || c.inPauseAll || (archived && live))) {
      // Marked, or asked and not yet marked: Pause all's, or the
      // archive's of an agent that runs.
      pauses.add(
        PauseRec(
          next(),
          attempt: ++attempt,
          cause: pausedFor,
          goal: goal,
          step: c.pausing ? PauseStep.stop : PauseStep.turnEnd,
        ),
      );
    } else if (moving && c.inPauseAll) {
      // Pause all's hold, taken while it moves from running: it stands
      // beside the move.
      pauses.add(
        PauseRec(
          next(),
          attempt: attempt,
          cause: PauseCause.pauseAll,
          goal: PauseGoal.paused,
          step: PauseStep.stop,
          phase: PausePhase.done,
        ),
      );
    }

    final moves = <MoveRec>[];
    if (moving) {
      final moveKind = c.freshing
          ? MoveKind.fresh
          : c.relaunching
          ? MoveKind.relaunch
          : MoveKind.resume;
      final step = c.pausing || unmarked
          ? MoveStep.stopping
          : MoveStep.launching;
      moves.add(
        MoveRec(
          next(),
          attempt: ++attempt,
          kind: moveKind,
          from: from!,
          step: step,
          stops: step == MoveStep.stopping ? c.hcAddress : null,
          unmarked: unmarked,
        ),
      );
      if (c.resuming) {
        final fresh = moveKind == MoveKind.fresh;
        launches.add(
          LaunchRec(
            next(),
            attempt: attempt,
            kind: fresh ? LaunchKind.fresh : LaunchKind.resume,
            session: !fresh && session,
          ),
        );
      }
    }

    final interruptions = <InterruptionRec>[
      if (c.interruption case final it?)
        InterruptionRec(
          next(),
          interruption: it,
          phase: it.waitsForYouSince != null
              ? InterruptionPhase.waiting
              : InterruptionPhase.trying,
        ),
    ];

    final compactions = <CompactionRec>[
      if (c.compactsForRole case final owed?)
        CompactionRec(
          next(),
          attempt: attempt,
          asks: const [CompactionAsk(CompactionFor.role)],
          terminal: live ? c.hcAddress : null,
          owedAt: owed,
        ),
    ];

    return AgentRecord(
      since: at,
      cause: cause,
      kind: kind,
      attempt: attempt,
      nextId: id + 1,
      pausedAt: c.pausedAt,
      endedAt: c.endedAt,
      archivedAt: c.archivedAt,
      choices: Choices(pick: c.pick, role: c.takesRole),
      launches: launches,
      terminals: terminals,
      compactions: compactions,
      moves: moves,
      pauses: pauses,
      interruptions: interruptions,
    );
  }

  /// The columns [record] gives, as today's writers write them: its
  /// projection.
  static AgentColumns rowOf(AgentRecord record) {
    final live = record.liveTerminal;
    final latest = record.latestTerminal;
    final move = record.openMove;
    final launch = move == null ? null : record.launchOf(move.attempt);
    final first = record.launches.where((it) => it.first).lastOrNull;
    final pause = record.pauses.lastOrNull;
    final role = record.compactions
        .where((it) => it.open && it.cause == CompactionFor.role)
        .lastOrNull;
    // A move's stop marks its row pausing once it's asked.
    final marked = move != null && !move.unmarked;
    // Its launch is in: its row says so as hc's answer came, as before
    // (no pause, resume, relaunch, Pause all or fresh mark, no role
    // waiting), while its record waits for its first report to join.
    final joining = move?.step == MoveStep.joining;
    // Resume all's resume takes it out of Pause all at once, before it's
    // back, as before (S161): it resumes from a pause of its own. Your
    // resume of one Pause all holds keeps it held till it's back.
    final resumes =
        move != null &&
        move.from is Paused &&
        (move.from as Paused).cause != PauseCause.pauseAll;
    return AgentColumns(
      // An ended agent's row keeps its terminal's address, and so does one
      // whose agent couldn't come back (S770), its last screen to look at.
      hcAddress:
          live?.address ??
          ((record.endedAt != null || record.endedComingBack) &&
                  latest != null &&
                  latest.address.isNotEmpty
              ? latest.address
              : null),
      endedAt: record.endedAt,
      launchUnanswered: first?.phase == LaunchPhase.lost,
      pausing:
          (record.openPause?.marked ?? false) ||
          (marked && move.step == MoveStep.stopping),
      // Paused while it runs nothing and has not ended: none once its
      // launch is in, as before, nor while Pause all waits for one on its
      // way to be up (S696).
      pausedAt:
          live == null && record.endedAt == null && record.openPause == null
          ? record.pausedAt
          : null,
      // From the moment Resume all lets go of it (S699), which its pausedAt
      // beside it tells: it's paused still.
      resuming:
          record.comingBack ||
          (launch != null &&
              (launch.phase == LaunchPhase.sent ||
                  launch.phase == LaunchPhase.lost)),
      // A try on a new process (S204) relaunches it, as a relaunch does.
      relaunching:
          marked &&
          !joining &&
          (move.kind == MoveKind.relaunch ||
              move.kind == MoveKind.undo ||
              ((move.kind == MoveKind.fresh ||
                      move.kind == MoveKind.handover) &&
                  move.from is Running) ||
              (move.kind == MoveKind.tryAgain && move.stops != null)),
      inPauseAll:
          pause != null &&
          (pause.cause == PauseCause.pauseAll || pause.thenAll) &&
          !pause.letGo &&
          // Archived, it's your archive's: Reopen brings it back.
          !record.archived &&
          // Resume all's resume goes on past its mark: held no longer.
          pause.goal != PauseGoal.resume &&
          (pause.open ||
              (pause.phase == PausePhase.done && !joining && !resumes)),
      comingIn: first != null && first.waits && !record.heldByAll
          ? first.comingIn
          : null,
      freshing:
          record.choices.fresh ||
          ((move?.kind == MoveKind.fresh || move?.kind == MoveKind.handover) &&
              !joining),
      archivedAt: record.archivedAt,
      interruption: record.shownInterruption,
      pick: record.choices.pick ?? move?.pick,
      // A move's role waits till its launch is in: its agent runs in it
      // from there, as its row's role says (S133, as before).
      takesRole: record.choices.role ?? (joining ? null : move?.role),
      compactsForRole: role?.owedAt,
      asleep: record.restsDown,
    );
  }
}
