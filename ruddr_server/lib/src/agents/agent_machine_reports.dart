part of 'agent_machine.dart';

/// The reports' part of a step (A2, 2): hc's, the lane's, the transcript's
/// and the timers'. [_Reports.report] is the one way in, and its lookup
/// ([_Reports._find]) the one reader of the record. It matches the
/// report's ids to the report's own records (A1's "Matched by": a
/// terminal's address, an ask's id, an attempt's number, the wait a timer
/// ends, a failure's id, a batch's id) and hands its handler ([_Handle])
/// those records and nothing else. A handler changes the records it's
/// given, and through [_Opens] opens new ones and arms their waits; only
/// the records it was given, and the ones it opened, go back. A report for
/// a record that's closed, unknown or past that step finds nothing and
/// changes nothing. None reads or sets the stand.
abstract final class _Reports {
  static bool reports(AgentMove move) => switch (move) {
    TerminalMove() || AttemptMove() || InterruptionKept() || HeldGone() => true,
    _ => false,
  };

  static Refused? apply(_Step s) => report(s, s.move);

  /// [move] as a report: its own records found, its handler given them, and
  /// they alone put back.
  static Refused? report(_Step s, AgentMove move) {
    switch (_find(s.record, move)) {
      case _NotFound(:final why):
        return Refused(why, kind: Refusal.stale);
      case _Untracked(:final terminal):
        s.effect(EndTerminal(terminal));
      case _Own(:final records, :final handle):
        final own = {for (final it in records) _key(it)};
        for (final it in handle(_Opens(s))) {
          if (!own.contains(_key(it))) {
            throw StateError('${move.name} changed a record not its own: $it');
          }
          s.put(it);
        }
    }
    return null;
  }

  static String _key(AgentRec it) => '${it.runtimeType}#${it.id}';

  // The lookup: the one reader of the record.

  /// [move]'s own records in [record], by its ids, each with its handler.
  static _Found _find(AgentRecord record, AgentMove move) {
    if (_over(record, move) case final why?) return _NotFound(why);
    return switch (move) {
      final TerminalMove move => _onTerminal(record, move),
      final Launched move => _launched(record, move),
      LaunchRefused(:final attempt) => _one(
        _waiting(record, attempt),
        'no launch waits',
        (it, _) => _Handle.refused(it),
      ),
      LaunchLost(:final attempt) => _one(
        _sent(record, attempt),
        'no launch waits',
        _Handle.lost,
      ),
      AttemptEnded(:final attempt, :final terminal) => _attemptEnded(
        record,
        attempt,
        terminal,
      ),
      ComingInStep(:final attempt, :final step) => _one(
        _comingIn(record, attempt),
        'nothing comes in',
        (it, _) => _Handle.comingIn(it, step),
      ),
      DidNotComeIn(:final attempt) => _one(
        _comingIn(record, attempt),
        'nothing comes in',
        (it, _) => _Handle.refused(it),
      ),
      PickTaken(:final attempt) || PickRefused(:final attempt) => _pick(
        record,
        attempt,
      ),
      TypeFailed(:final attempt) => _one(
        _typing(record, attempt),
        'nothing is typed',
        (it, _) => _Handle.notTyped(it),
      ),
      NoStatus() => _one(
        _armed(record.launches, (it) => it.deadline, move),
        'it reported',
        _Handle.expired,
      ),
      NoTerminal() => _one(
        _armed(record.launches, (it) => it.deadline, move),
        'its terminal came',
        (it, _) => _Handle.gaveUp(it),
      ),
      NoSession() => _one(
        _armed(record.pauses, (it) => it.deadline, move),
        'it has its session',
        (it, _) => _Handle.noSession(it),
      ),
      PauseCompacts(:final attempt, :final compacts) => _one(
        _asksCompaction(record, attempt),
        'no pause asks it',
        (it, _) => _Handle.pauseCompacts(it, compacts),
      ),
      RoleCompactSkipped() => _one(
        _armed(record.compactions, (it) => it.deadline, move),
        'its compaction went in',
        (it, _) => _Handle.skipped(it),
      ),
      CompactionLate() => _one(
        _armed(record.compactions, (it) => it.deadline, move),
        'its compaction ended',
        (it, _) => _Handle.notSeen(it),
      ),
      InterruptionKept(:final failure, :final interruption, :final lifts) =>
        _one(
          record.interruptions
              .where((it) => it.open && it.id == failure)
              .firstOrNull,
          'no interruption',
          (it, _) => _Handle.kept(it, interruption, lifts: lifts),
        ),
      HeldGone(:final batch) => _maybe(
        record.batches.where((it) => it.open && it.id == batch).firstOrNull,
        (it, _) => _Handle.gone(it),
      ),
      final other => throw StateError('${other.name} is no report'),
    };
  }

  /// An outcome of an attempt no record has: it's over.
  static String? _over(AgentRecord record, AgentMove move) {
    final attempt = switch (move) {
      LaunchRefused(:final attempt) ||
      LaunchLost(:final attempt) ||
      ComingInStep(:final attempt) ||
      DidNotComeIn(:final attempt) ||
      NoStatus(:final attempt) ||
      NoTerminal(:final attempt) ||
      NoSession(:final attempt) ||
      PauseCompacts(:final attempt) ||
      CompactionLate(:final attempt) ||
      RoleCompactSkipped(:final attempt) => attempt,
      _ => null,
    };
    if (attempt == null) return null;
    final known = [
      for (final it in record.launches) it.attempt,
      for (final it in record.pauses) it.attempt,
      for (final it in record.compactions) it.attempt,
      for (final it in record.moves) it.attempt,
    ].contains(attempt);
    if (known) return null;
    return 'attempt $attempt is over: ${record.attempt} is under way';
  }

  /// [it] alone with its [handle], or [why] it finds nothing.
  static _Found _one<T extends AgentRec>(
    T? it,
    String why,
    AgentRec Function(T it, _Opens o) handle,
  ) => it == null ? _NotFound(why) : _Own([it], (o) => [handle(it, o)]);

  /// [it] alone with its [handle], or nothing to change and nothing
  /// refused.
  static _Found _maybe<T extends AgentRec>(
    T? it,
    AgentRec Function(T it, _Opens o) handle,
  ) => it == null ? _Own.none : _Own([it], (o) => [handle(it, o)]);

  // A terminal's: its live terminal by its address, and what runs on it.

  static _Found _onTerminal(AgentRecord record, TerminalMove move) {
    final t = record.liveTerminal;
    if (t == null || t.address != move.terminal) {
      return const _NotFound('not its terminal now');
    }
    return switch (move) {
      Reported(:final status, :final asks, :final shells) => _reported(
        record,
        t,
        status,
        asks,
        shells: shells,
      ),
      Typed(ask: null, :final at) => _Own(
        const [],
        (o) => _Handle.typedElsewhere(t.address, o, at: at),
      ),
      Typed(:final ask?) => _maybe(_ask(record, t, ask), _Handle.typed),
      LaneAnswered(:final ask?) => _maybe(
        _ask(record, t, ask),
        _Handle.laneAnswered,
      ),
      LaneAnswered() => _Own.none,
      NotTyped(:final ask, :final waits) => _notTyped(record, t, ask, waits),
      TurnsRead() => _Own.none,
      Handed(:final ask, :final at) => _maybe(
        record.compactions
            .where(
              (it) =>
                  it.ask == ask &&
                  it.terminal == t.address &&
                  it.phase == CompactionPhase.asked,
            )
            .firstOrNull,
        (it, _) => it.copyWith(typedAt: at, handed: true, reportsAt: t.reports),
      ),
      Queued(:final queued) => _Own([t], (_) => [_Handle.queued(t, queued)]),
      TurnEnded(:final at, :final read) => _turnsEnded(
        record,
        t,
        at,
        read: read,
      ),
      TurnFailed(:final interruption) => _turnsFailed(record, t, interruption),
      Compacted(:final at) when _older(record.typedCompaction, at) => _Own.none,
      // A drop before its `/compact` reached hc is no evidence of it: hc
      // may not have it yet (S175).
      ContextDropped() when !(record.typedCompaction?.handed ?? false) =>
        _Own.none,
      Compacted() || ContextDropped() => _maybe(
        record.typedCompaction,
        (it, _) => _Handle.compacted(it),
      ),
      BackgroundStarted(:final task) => _Own(
        [t],
        (_) => [_Handle.taskStarted(t, task)],
      ),
      BackgroundEnded(:final task) => _Own(
        [t],
        (_) => [_Handle.taskEnded(t, task)],
      ),
      SessionKnown() => _Own([t], (_) => [_Handle.sessionKnown(t)]),
      ProcessEnded() => _Own(
        [t],
        (o) => [_Handle.closed(t, TerminalPhase.ended, o)],
      ),
      TerminalLost() => _Own(
        [t],
        (o) => [_Handle.closed(t, TerminalPhase.lost, o)],
      ),
    };
  }

  /// hc's word: its terminal's, and whose work hc's working is. A turn a
  /// typing began on it, or a `/compact` that went to hc, has it; else it
  /// begins a turn of its own.
  static _Found _reported(
    AgentRecord record,
    TerminalRec t,
    AgentState status,
    bool asks, {
    bool shells = false,
  }) {
    final belongs =
        record.liveTurns.any((it) => it.typed) ||
        record.compactions.any(
          (it) => it.open && it.wentIn && it.terminal == t.address,
        );
    return _Own(
      [t],
      (o) => [
        _Handle.reported(
          t,
          status,
          asks: asks,
          shells: shells,
          belongs: belongs,
          opens: o,
        ),
      ],
    );
  }

  /// Its turns end, and with an end its transcript marked [at], each turn
  /// typing asked before it that hc hasn't answered yet: the turn it began
  /// ended first.
  static _Found _turnsEnded(
    AgentRecord record,
    TerminalRec t,
    DateTime? at, {
    bool read = false,
  }) {
    // A turn begun after the end its transcript marked is a later one; one
    // read with its history ends only those it knows began before it.
    final turns = [
      for (final it in record.liveTurns)
        if (read
            ? at != null && it.at != null && !it.at!.isAfter(at)
            : at == null || it.at == null || !it.at!.isAfter(at))
          it,
    ];
    final asks = at == null
        ? const <AskRec>[]
        : [
            for (final it in record.liveAsks)
              if (it.terminal == t.address &&
                  it.isTurn &&
                  it.phase == AskPhase.asked &&
                  !it.ended &&
                  (it.at?.isBefore(at) ?? false))
                it,
          ];
    return _Own(
      [...turns, ...asks],
      (_) => [
        ..._Handle.turnsEnded(turns),
        for (final it in asks) it.copyWith(ended: true),
      ],
    );
  }

  /// Its turns fail, and each turn typing asked on it by the time its
  /// transcript marked the failure that hc hasn't answered yet: the turn
  /// it began failed, and its answer opens none, as for an end (S168,
  /// auto_resume_limits_test: an error read before hc's answer).
  static _Found _turnsFailed(
    AgentRecord record,
    TerminalRec t,
    Interruption interruption,
  ) {
    final at = interruption.lastAt;
    final turns = record.liveTurns.toList();
    final asks = [
      for (final it in record.liveAsks)
        if (at != null &&
            it.terminal == t.address &&
            it.isTurn &&
            it.phase == AskPhase.asked &&
            !it.ended &&
            it.at != null &&
            !it.at!.isAfter(at))
          it,
    ];
    return _Own(
      [...turns, ...asks],
      (o) => [
        ..._Handle.turnsFailed(turns, interruption, o),
        for (final it in asks) it.copyWith(ended: true),
      ],
    );
  }

  /// Whether a compaction line written [at] is older than [compaction]'s
  /// `/compact`'s handoff: an earlier compaction's.
  static bool _older(CompactionRec? compaction, DateTime? at) {
    final typed = compaction?.typedAt;
    return at != null && typed != null && at.isBefore(typed);
  }

  /// Its ask [id] on [t] didn't go in, and the compaction it typed, if
  /// still asked, goes back to what waits ([_Handle.compactBack]).
  static _Found _notTyped(
    AgentRecord record,
    TerminalRec t,
    int id,
    bool waits,
  ) {
    final ask = _ask(record, t, id);
    if (ask == null) return _Own.none;
    final compaction = ask.phase != AskPhase.asked
        ? null
        : record.compactions.where((it) => it.open && it.ask == id).firstOrNull;
    return _Own(
      [ask, ?compaction],
      (_) => [
        _Handle.notTyped(ask),
        if (compaction != null)
          _Handle.compactBack(compaction, waits ? t.readies : 0),
      ],
    );
  }

  /// The open ask [id] on [t].
  static AskRec? _ask(AgentRecord record, TerminalRec t, int id) => record.asks
      .where((it) => it.id == id && it.open && it.terminal == t.address)
      .firstOrNull;

  // A launch's: its record by its attempt.

  /// hc's answer to the launch of its attempt. One for no launch awaited,
  /// or while a terminal is tracked, ends its terminal and changes nothing
  /// (A2's exception); the tracked one's again changes nothing. The first
  /// launch's, once its wait for it ran out, joins it all the same: a
  /// running agent is never ended for being late (S168, the coordinator's
  /// ruling, today's behaviour over the model's row).
  static _Found _launched(AgentRecord record, Launched move) {
    final live = record.liveTerminal;
    // Its terminal joined, or ended before hc's answer came, as its
    // attempt's end kept it.
    if ((live ?? record.latestTerminal)?.address == move.terminal) {
      return const _NotFound('its terminal already');
    }
    final launch = record.launchOf(move.attempt);
    if (live == null && launch != null && _gaveUp(record, launch)) {
      return _Own(
        [launch],
        (o) => [
          _Handle.launched(launch.copyWith(over: false), move.terminal, o),
        ],
      );
    }
    // One of a chat that ended, not archived, and awaits no launch, stays
    // as hc tells it, for a bring-in of its session to take in (§8.5, as
    // before); a late answer for a paused or archived chat ends.
    if (live == null &&
        record.stand is Ended &&
        !record.archived &&
        !record.launches.any((it) => it.waits)) {
      return const _NotFound('it runs nothing: a bring-in may take it in');
    }
    if (launch == null || !launch.waits || live != null) {
      return _Untracked(move.terminal);
    }
    return _Own([launch], (o) => [_Handle.launched(launch, move.terminal, o)]);
  }

  /// Whether [launch] is the first, whose answer was lost and whose wait
  /// for its terminal ran out, the latest attempt still: its chat ended
  /// on it, and you haven't archived it since.
  static bool _gaveUp(AgentRecord record, LaunchRec launch) =>
      !record.archived &&
      launch.first &&
      launch.phase == LaunchPhase.lost &&
      launch.over &&
      launch.attempt == record.attempt;

  /// The launch of [attempt] while it waits for hc's answer.
  static LaunchRec? _waiting(AgentRecord record, int attempt) => switch (record
      .launchOf(attempt)) {
    final LaunchRec it
        when it.waits &&
            (it.phase == LaunchPhase.sent || it.phase == LaunchPhase.lost) =>
      it,
    _ => null,
  };

  /// The launch of [attempt] while its answer hasn't come, nor been lost.
  static LaunchRec? _sent(AgentRecord record, int attempt) =>
      switch (record.launchOf(attempt)) {
        final LaunchRec it when it.waits && it.phase == LaunchPhase.sent => it,
        _ => null,
      };

  /// Its new process ended: the terminal it labels, if one runs, ends as
  /// its own report; else its launch, still waiting for hc, the ended
  /// terminal kept as its, when hc named it, so its row keeps its address
  /// and hc's late answer naming it finds it.
  static _Found _attemptEnded(
    AgentRecord record,
    int attempt,
    String? terminal,
  ) {
    final live = record.liveTerminal;
    if (live != null && live.label == attempt) {
      return _Own([
        live,
      ], (o) => [_Handle.closed(live, TerminalPhase.ended, o)]);
    }
    return _one(
      _waiting(record, attempt),
      'no launch waits',
      (it, o) => _Handle.endedOn(it, terminal, o),
    );
  }

  /// A bring-in's first launch while it waits where it runs.
  static LaunchRec? _comingIn(AgentRecord record, int attempt) =>
      switch (_waiting(record, attempt)) {
        final LaunchRec it when it.first && it.comingIn != null => it,
        _ => null,
      };

  // An ask's, by its attempt.

  /// The pick's answer: its ask closes, taken or refused (a refused pick is
  /// dropped, v2); a pick move typing with no ask open ends with it.
  static _Found _pick(AgentRecord record, int attempt) {
    final ask = record.asks
        .where(
          (it) => it.open && it.what == Typing.pick && it.attempt == attempt,
        )
        .firstOrNull;
    if (ask != null) return _Own([ask], (_) => [_Handle.answered(ask)]);
    if (record.openMove case final move?
        when move.kind == MoveKind.pick &&
            move.step == MoveStep.typing &&
            move.attempt == attempt) {
      return _Own([move], (_) => [_Handle.moveDone(move)]);
    }
    return const _NotFound('no pick goes in');
  }

  /// The try's note or the pick, by its attempt, while still asked: one
  /// already typed waits for hc's answer.
  static AskRec? _typing(AgentRecord record, int attempt) => record.asks
      .where(
        (it) =>
            it.phase == AskPhase.asked &&
            it.attempt == attempt &&
            (it.what == Typing.resumeNote || it.what == Typing.pick),
      )
      .firstOrNull;

  // A pause's, by its attempt.

  static PauseRec? _asksCompaction(AgentRecord record, int attempt) =>
      switch (record.openPause) {
        final PauseRec it
            when it.attempt == attempt &&
                it.step == PauseStep.compaction &&
                it.compacts == null &&
                it.compaction == null =>
          it,
        _ => null,
      };

  // A timer's: the record whose stored wait it ends.

  static T? _armed<T extends AgentRec>(
    Iterable<T> records,
    Deadline? Function(T it) deadlineOf,
    AttemptMove timer,
  ) => records.where((it) {
    final deadline = deadlineOf(it);
    return deadline != null &&
        deadline.move.name == timer.name &&
        deadline.move.attempt == timer.attempt;
  }).lastOrNull;
}

/// What a report's lookup found.
sealed class _Found {
  const _Found();
}

/// Nothing of its own: it changes nothing, refused as stale for [why].
final class _NotFound extends _Found {
  const _NotFound(this.why);

  final String why;
}

/// A launch report for no open attempt, on a terminal not tracked: that
/// terminal ends, and nothing else changes (A2's one exception).
final class _Untracked extends _Found {
  const _Untracked(this.terminal);

  final String terminal;
}

/// Its own [records], and its handler, which is given them alone and
/// returns them as it changed them.
final class _Own extends _Found {
  const _Own(this.records, this.handle);

  /// Nothing of its own to change, and nothing refused.
  static const none = _Own([], _nothing);

  final List<AgentRec> records;
  final List<AgentRec> Function(_Opens opens) handle;

  static List<AgentRec> _nothing(_Opens opens) => const [];
}

/// What a report's handler may do past its own records: take ids, open new
/// records of them, and arm their waits. It reads no record.
final class _Opens {
  _Opens(this._step) : _from = _step.record.nextId;

  final _Step _step;

  /// The first id the report may take: only a record from it on is new.
  final int _from;

  int id() => _step.id();

  Deadline arm(Duration after, AttemptMove move) => _step.arm(after, move);

  /// How long the waits it arms are.
  AgentWaits get waits => _step.world.waits;

  /// The step's time.
  DateTime get now => _step.now;

  /// Opens [it], a record of an id this report took.
  void open(AgentRec it) {
    if (it.id < _from) throw StateError('$it is no new record');
    _step.put(it);
  }
}

/// The reports' handlers. Each is given only the records its report's
/// lookup found, and returns them as the report changes them; what it
/// opens goes through [_Opens]. None is given the record.
abstract final class _Handle {
  // A terminal's.

  /// hc's word on [t]: its status counted in order, its ready count, its
  /// error dated while it lasts. hc going to work begins a turn, unless its
  /// work [belongs] to one a typing began, or to a `/compact`.
  static TerminalRec reported(
    TerminalRec t,
    AgentState status, {
    required bool asks,
    required bool belongs,
    required _Opens opens,
    bool shells = false,
  }) {
    if (status == AgentState.unknown) {
      return t.copyWith(asks: asks, shells: shells);
    }
    final reports = t.reports + 1;
    final ready = status == AgentState.idle || status == AgentState.done;
    // At rest, its turn's background shells running (compaction-path/p1
    // A): no work of its own, and a rest after a `/compact`'s work proves
    // it, as a ready does.
    final rests = status == AgentState.working && shells;
    final working = status == AgentState.working && !shells;
    final reported = t.copyWith(
      status: status,
      asks: asks,
      shells: shells,
      reports: reports,
      readies: ready ? t.readies + 1 : null,
      lastReady: ready || rests ? reports : null,
      lastWorking: working ? reports : null,
      errorSeq: status == AgentState.error ? (t.errorSeq ?? opens.id()) : null,
      firstStatus: true,
    );
    final wasWorking = t.status == AgentState.working && !t.shells;
    if (working && !wasWorking && !belongs) {
      opens.open(TurnRec(opens.id(), terminal: t.address, typed: false));
    }
    return reported;
  }

  /// A typing that came another way: a turn begins on [terminal], at [at]
  /// when its transcript tells it.
  static List<AgentRec> typedElsewhere(
    String terminal,
    _Opens opens, {
    DateTime? at,
  }) {
    opens.open(TurnRec(opens.id(), terminal: terminal, at: at));
    return const [];
  }

  /// Its ask went in: a turn ask's turn begins.
  static AskRec typed(AskRec ask, _Opens opens) {
    if (ask.phase != AskPhase.asked) return ask;
    if (ask.isTurn) {
      opens.open(TurnRec(opens.id(), terminal: ask.terminal, at: ask.at));
    }
    return ask.copyWith(phase: AskPhase.typed);
  }

  /// The lane answered its ask: a pick's waits for the agent's own answer;
  /// one answered before it was told typed began its turn.
  static AskRec laneAnswered(AskRec ask, _Opens opens) {
    if (ask.what == Typing.pick) {
      return ask.phase == AskPhase.asked
          ? ask.copyWith(phase: AskPhase.typed)
          : ask;
    }
    if (ask.isTurn && ask.phase == AskPhase.asked && !ask.ended) {
      opens.open(TurnRec(opens.id(), terminal: ask.terminal, at: ask.at));
    }
    return ask.copyWith(phase: AskPhase.answered);
  }

  /// Its ask didn't go in, if still asked.
  static AskRec notTyped(AskRec ask) =>
      ask.phase == AskPhase.asked ? ask.copyWith(phase: AskPhase.refused) : ask;

  static TerminalRec queued(TerminalRec t, bool queued) =>
      t.copyWith(queued: queued);

  static List<TurnRec> turnsEnded(List<TurnRec> turns) => [
    for (final it in turns) it.copyWith(phase: TurnPhase.ended),
  ];

  /// Its turns failed: an interruption opens, the newest; the rules carry
  /// what the one before it waited for.
  static List<TurnRec> turnsFailed(
    List<TurnRec> turns,
    Interruption interruption,
    _Opens opens,
  ) {
    final failed = [
      for (final it in turns) it.copyWith(phase: TurnPhase.failed),
    ];
    opens.open(InterruptionRec(opens.id(), interruption: interruption));
    return failed;
  }

  /// Its `/compact` didn't go in: owed again, to go in past [waitsAfter]
  /// readies, as before (S165), its limit counted again once it's handed
  /// again, the idle rule's within its stretch. A pause's own ask goes, its
  /// pause going on without it; one with no other ask ends.
  static CompactionRec compactBack(CompactionRec it, int waitsAfter) {
    final asks = [
      for (final ask in it.asks)
        if (ask.cause != CompactionFor.pause) ask,
    ];
    if (asks.isEmpty) {
      return it.copyWith(phase: CompactionPhase.refused, deadline: null);
    }
    return CompactionRec(
      it.id,
      attempt: it.attempt,
      asks: asks,
      terminal: it.terminal,
      // A role's skip waits as it did; a limit counts again from its next
      // handoff.
      deadline: it.handed ? null : it.deadline,
      owedAt: it.owedAt,
      waitsAfter: waitsAfter,
      back: it.back,
    );
  }

  static CompactionRec compacted(CompactionRec it) =>
      it.copyWith(phase: CompactionPhase.compacted, deadline: null);

  /// No proof within its limit: it wasn't seen (compaction-path/p2 A).
  static CompactionRec notSeen(CompactionRec it) =>
      it.copyWith(phase: CompactionPhase.notSeen, deadline: null);

  /// Tasks by id: a replayed start or end counts nothing.
  static TerminalRec taskStarted(TerminalRec t, String task) =>
      t.tasks.contains(task) || t.closedTasks.contains(task)
      ? t
      : t.copyWith(tasks: {...t.tasks, task});

  static TerminalRec taskEnded(TerminalRec t, String task) =>
      t.closedTasks.contains(task)
      ? t
      : t.copyWith(
          tasks: {...t.tasks}..remove(task),
          closedTasks: {...t.closedTasks, task},
        );

  static TerminalRec sessionKnown(TerminalRec t) =>
      t.copyWith(session: true, named: true);

  /// It closed, [phase] as hc says, dated by the counter.
  static TerminalRec closed(
    TerminalRec t,
    TerminalPhase phase,
    _Opens opens,
  ) => t.copyWith(phase: phase, closedSeq: opens.id());

  // A launch's.

  /// hc's answer: its terminal [address] opens, on the session it had as
  /// its move sent it; the first launch waits for its agent's first report.
  static LaunchRec launched(LaunchRec launch, String address, _Opens opens) {
    opens.open(
      TerminalRec(
        opens.id(),
        address: address,
        label: launch.attempt,
        session: launch.session,
      ),
    );
    return launch.copyWith(
      phase: LaunchPhase.launched,
      terminal: address,
      comingIn: null,
      deadline: launch.first
          ? opens.arm(opens.waits.noStatus, NoStatus(launch.attempt))
          : null,
    );
  }

  static LaunchRec refused(LaunchRec it) =>
      it.copyWith(phase: LaunchPhase.refused, deadline: null);

  /// hc's answer went: the first launch waits for a terminal of its
  /// attempt.
  static LaunchRec lost(LaunchRec it, _Opens opens) => it.copyWith(
    phase: LaunchPhase.lost,
    deadline: it.first
        ? opens.arm(opens.waits.noTerminal, NoTerminal(it.attempt))
        : it.deadline,
  );

  static LaunchRec ended(LaunchRec it) =>
      it.copyWith(phase: LaunchPhase.ended, deadline: null);

  /// Its process ended before hc's answer: it ends, its terminal
  /// [address], when known, recorded ended.
  static LaunchRec endedOn(LaunchRec it, String? address, _Opens opens) {
    if (address != null) {
      opens.open(
        TerminalRec(
          opens.id(),
          address: address,
          label: it.attempt,
          session: it.session,
          phase: TerminalPhase.ended,
          closedSeq: opens.id(),
        ),
      );
    }
    return ended(it);
  }

  /// Its wait for a terminal ran out: it ends, its answer still lost to
  /// the record, as its row's `launchUnanswered` keeps it across restarts
  /// (S168): hc may still run it, and a bring-in again runs it again
  /// ([Rerun]).
  static LaunchRec gaveUp(LaunchRec it) =>
      it.copyWith(over: true, deadline: null);

  static LaunchRec comingIn(LaunchRec it, ComingIn step) =>
      it.copyWith(comingIn: step);

  /// Its agent never reported: its expiry, dated by the counter.
  static LaunchRec expired(LaunchRec it, _Opens opens) => it.copyWith(
    phase: LaunchPhase.expired,
    expiredSeq: opens.id(),
    deadline: null,
  );

  // An ask's, a move's, a pause's, a compaction's.

  static AskRec answered(AskRec it) => it.copyWith(phase: AskPhase.answered);

  static MoveRec moveDone(MoveRec it) => it.copyWith(phase: MovePhase.done);

  static PauseRec noSession(PauseRec it) =>
      it.copyWith(phase: PausePhase.ended, deadline: null);

  static PauseRec pauseCompacts(PauseRec it, bool compacts) =>
      it.copyWith(compacts: compacts);

  static CompactionRec skipped(CompactionRec it) =>
      it.copyWith(phase: CompactionPhase.skipped, deadline: null);

  // An interruption's and a held batch's.

  /// Auto resume's bookkeeping on its own failure: once it waits for you,
  /// it waits until you answer, as your resume does ([lifts]).
  static InterruptionRec kept(
    InterruptionRec it,
    Interruption interruption, {
    bool lifts = false,
  }) => lifts
      ? it.copyWith(phase: InterruptionPhase.trying, interruption: interruption)
      : it.copyWith(
          interruption: interruption.copyWith(
            waitsForYouSince:
                interruption.waitsForYouSince ??
                it.interruption.waitsForYouSince,
          ),
        );

  /// The batch's messages went: it closes, whatever became of the ask that
  /// typed it.
  static HeldBatch gone(HeldBatch it) => it.copyWith(phase: BatchPhase.gone);
}
