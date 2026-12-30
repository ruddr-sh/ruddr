part of 'agent_machine.dart';

/// A line as the records judge it (S674): its place, which tells what comes
/// first, and its date, which tells it beside what a server before S674 kept,
/// with no place ([_Reports._past]). What Ruddr did is one too, its place
/// past each line read by then.
typedef _Line = ({Place? place, DateTime? at});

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
    // Where its line stands, or it does with none (S674), before its own
    // records are read.
    final place = _placed(move)
        ? switch (move as TerminalMove) {
            Took(:final place, :final terminal) => s.placeOfTook(
              place,
              terminal,
            ),
            TerminalMove(:final place) => s.place(place),
          }
        : Place.start;
    switch (_find(s.record, move, place)) {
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

  /// Whether [move] is told by a line of its transcript, or stands among
  /// them, its live terminal's.
  static bool _placed(AgentMove move) => switch (move) {
    Typed(ask: null, at: _?) ||
    Took() ||
    Pulled() ||
    TurnBegan() ||
    TurnEnded(at: _?) ||
    TurnFailed() ||
    RestedUnread() ||
    Compacted() ||
    AsksRead() ||
    Handed() => true,
    _ => false,
  };

  // The lookup: the one reader of the record.

  /// [move]'s own records in [record], by its ids, each with its handler.
  static _Found _find(AgentRecord record, AgentMove move, Place place) {
    if (_attemptOver(record, move) case final why?) return _NotFound(why);
    return switch (move) {
      // Paused where it waits to come in, by Pause all: whatever fails
      // meanwhile, it tries again as it's resumed (S696).
      DidNotComeIn() || LaunchRefused() when record.comingPaused =>
        const _NotFound('its session waits paused to come in'),
      final TerminalMove move => _onTerminal(record, move, place),
      final Launched move => _launched(record, move),
      LaunchRefused(:final attempt) => _one(
        _waiting(record, attempt),
        'no launch waits',
        (it, _) => _Handle.refused(it),
      ),
      LaunchNotRun(:final attempt) => _one(
        _waiting(record, attempt),
        'no launch waits',
        (it, _) => _Handle.notRun(it),
      ),
      LaunchLost(:final attempt) => _one(
        _sent(record, attempt),
        'no launch waits',
        _Handle.lost,
      ),
      final AttemptEnded ended => _attemptEnded(record, ended),
      ComingInStep(:final attempt, :final step, :final inLine) => _one(
        _comingIn(record, attempt),
        'nothing comes in',
        (it, _) => _Handle.comingIn(it, step, inLine: inLine),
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
      PauseStepOver(:final attempt) => _one(
        _asksStep(record, attempt),
        'no pause asks it',
        (it, _) => _Handle.pauseStepOver(it),
      ),
      final TurnCut cut => _one(
        switch (record.openPause) {
          final it? when it.attempt == cut.attempt && it.cutting => it,
          _ => null,
        },
        'no pause cuts its turn',
        (it, _) => _Handle.turnCut(
          it,
          cut,
          reports: record.liveTerminal?.reports ?? 0,
        ),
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
  static String? _attemptOver(AgentRecord record, AgentMove move) {
    final attempt = switch (move) {
      LaunchRefused(:final attempt) ||
      LaunchNotRun(:final attempt) ||
      LaunchLost(:final attempt) ||
      ComingInStep(:final attempt) ||
      DidNotComeIn(:final attempt) ||
      NoStatus(:final attempt) ||
      NoTerminal(:final attempt) ||
      NoSession(:final attempt) ||
      PauseCompacts(:final attempt) ||
      PauseStepOver(:final attempt) ||
      TurnCut(:final attempt) ||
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

  /// [move]'s, its line, or it with none, at [place].
  static _Found _onTerminal(
    AgentRecord record,
    TerminalMove move,
    Place place,
  ) {
    final t = record.liveTerminal;
    if (t == null || t.address != move.terminal) {
      return switch (record.terminalAt(move.terminal)) {
        final ended? => _sinceItsEnd(record, ended, move, place),
        null => const _NotFound('not its terminal now'),
      };
    }
    return switch (move) {
      ReadToEnd() => _Own.none,
      Reported(
        :final status,
        :final asks,
        :final shells,
        :final ownBlock,
        :final since,
        :final waitsFor,
      ) =>
        _reported(
          record,
          t,
          status,
          asks,
          shells: shells,
          ownBlock: ownBlock,
          since: since,
          waitsFor: waitsFor,
        ),
      Typed(ask: null, :final at) => _Own(
        const [],
        (o) => _Handle.typedElsewhere(
          t.address,
          o,
          begunIn: at == null ? null : place,
        ),
      ),
      Typed(:final ask?) => _maybe(_ask(record, t, ask), _Handle.typed),
      LaneAnswered(:final ask?, :final unsure) => _maybe(
        _ask(record, t, ask),
        (it, o) => _Handle.laneAnswered(
          // Typed again after an answer that was lost, it goes by this one.
          it.isTurn ? it.copyWith(unsure: unsure) : it,
          o,
        ),
      ),
      LaneAnswered() => _Own.none,
      Sending(moveNote: true, :final ask, :final form, :final held)
          when record.stillMoving != null =>
        _noteSent(record, t, ask, form, held: held),
      Sending() => _sending(record, t, move),
      Took(
        :final form,
        :final formBefore,
        :final at,
        :final queued,
        :final line,
        :final whole,
        :final draws,
      ) =>
        _took(
          record,
          t,
          {form, ?formBefore},
          at,
          place,
          queued: queued,
          line: line,
          whole: whole,
          draws: draws,
        ),
      Pulled(
        :final form,
        :final formBefore,
        :final at,
        :final line,
        :final stillHeld,
      ) =>
        _pulled(
          record,
          t,
          {form, ?formBefore},
          at == null ? null : (place: place, at: at),
          line: line,
          stillHeld: stillHeld,
        ),
      NotTyped(:final ask, :final waits, :final blocked) => _notTyped(
        record,
        t,
        ask,
        waits,
        blocked: blocked,
      ),
      LeftInBox(:final ask, :final stays, :final again) => _leftInBox(
        record,
        t,
        ask,
        stays: stays,
        again: again,
      ),
      SentAs(:final ask, :final send) => _maybe(
        _unreadOn(record, t).where((it) => it.id == ask).firstOrNull,
        (it, _) => it.copyWith(send: send),
      ),
      HeldAs(:final ask, :final held) => _maybe(
        _ask(record, t, ask),
        (it, _) => it.copyWith(held: held),
      ),
      WaitsAgain(:final ask) => _maybe(
        _ask(record, t, ask),
        (it, _) => _Handle.pulled(it),
      ),
      TookUnseen(:final ask) => _tookUnseen(record, t, ask, place),
      TurnsRead() => _Own.none,
      AsksRead(:final endedAt) => _asksRead(record, t, (
        place: place,
        at: endedAt,
      )),
      Handed(:final ask, :final at) => _maybe(
        record.compactions
            .where(
              (it) =>
                  it.ask == ask &&
                  it.terminal == t.address &&
                  it.phase == CompactionPhase.asked,
            )
            .firstOrNull,
        (it, _) => it.copyWith(
          typedAt: at,
          typedIn: place,
          handed: true,
          reportsAt: t.reports,
        ),
      ),
      Queued(:final queued) => _queued(record, t, queued),
      // Its transcript read up to hc's error, no resumed failure in it
      // (S219): the error stands as a stop.
      ErrorRead() => _Own([
        t,
      ], (_) => [t.errorSeq == null ? t : t.copyWith(errorRead: true)]),
      // Its screen showed no limit question on its block (S219).
      BlockLooked() => _Own([
        t,
      ], (_) => [t.blockedAt == null ? t : t.copyWith(blockLooked: true)]),
      TurnBegan(:final at, :final yours) => _Own(
        [t],
        (_) => [_Handle.turnBegan(t, at, place, yours: yours)],
      ),
      TurnEnded(:final at, :final read, :final byItself) => _turnsEnded(
        record,
        t,
        at,
        place,
        read: read,
        byItself: byItself,
      ),
      RestedUnread(:final at) => _restedUnread(record, t, at, place),
      TranscriptMoved(:final from, :final to) => _Own(
        [t],
        (_) => [_Handle.transcriptMoved(t, from: from, to: to)],
      ),
      TurnFailed(:final interruption, place: final line) => _turnsFailed(
        record,
        t,
        interruption,
        place,
        line: line != null,
      ),
      Compacted(:final at)
          when _older(record.typedCompaction, (place: place, at: at)) =>
        _Own.none,
      // A drop before its `/compact` reached hc is no evidence of it: hc
      // may not have it yet (S175).
      ContextDropped() when !(record.typedCompaction?.handed ?? false) =>
        _Own.none,
      // One no `/compact` of Ruddr's waits for, at its rest: yours, typed in
      // it, or one proven late. One its agent made in a turn goes on with
      // that turn, which it holds (S695; [TerminalRec.holdsFrom]).
      Compacted(:final at?) when record.typedCompaction == null => _Own(
        [t],
        (o) => [
          t.turnOpen
              ? t
              : t.copyWith(holdsFrom: (seq: o.id(), at: at, place: place)),
        ],
      ),
      Compacted() || ContextDropped() => _maybe(
        record.typedCompaction,
        (it, _) => _Handle.compacted(it),
      ),
      BackgroundRead(
        :final running,
        :final wakes,
        :final crons,
        :final createdAt,
      ) =>
        _Own(
          [t],
          (_) => [_Handle.tasksRead(t, running, wakes, crons, createdAt)],
        ),
      SessionKnown(:final transcripts) => _Own(
        [t],
        (_) => [_Handle.sessionKnown(t, transcripts)],
      ),
      // One hc told a word of meanwhile isn't mute.
      FoundMute() => _Own(
        [t],
        (_) => [
          t.firstStatus || t.status != AgentState.unknown
              ? t
              : t.copyWith(mute: true),
        ],
      ),
      // The version its terminal runs (S147).
      VersionRead(:final version, :final launched)
          when version != t.version && (!launched || t.version == null) =>
        _Own(
          [t],
          (_) => [t.copyWith(version: version)],
        ),
      VersionRead() => _Own.none,
      // The window its session runs with now, for the model it runs on
      // (S596): its own command's, which sets it there, or names it.
      WindowRead(:final tokens) => _Own(
        [t],
        (o) => [_Handle.windowRead(t, tokens, model: o.model)],
      ),
      ProcessEnded(:final exitCode, :final killed) => _Own(
        [t],
        (o) => [
          _Handle.closed(
            t,
            TerminalPhase.ended,
            o,
            exitCode: exitCode,
            own: _ownEnd(record, t, killed: killed),
          ),
        ],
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
    bool ownBlock = false,
    DateTime? since,
    WaitedFor? waitsFor,
  }) {
    final belongs =
        record.liveTurns.any((it) => it.typed) ||
        record.compactions.any(
          (it) => it.open && it.wentIn && it.terminal == t.address,
        );
    // What a start's read kept for its rest (S296, R4; [_asksRead]).
    final readTo =
        _restsEmpty(status, shells: shells, asks: asks, queued: t.queued)
        ? t.readTo
        : null;
    final stuck = readTo == null
        ? const <AskRec>[]
        : _unprovenBy(record, t, (place: readTo, at: t.readToAt));
    final over = [for (final it in stuck) ..._turnsOf(record, it)];
    // The turn its rest ends goes as one its transcript ends does (S732),
    // past each that began by now.
    final begun = [
      for (final it in record.liveTurns) ?it.begunIn,
    ].fold(t.newest, (last, it) => it.isAfter(last) ? it : last);
    final ended = [
      if (_Handle.restEndsTurn(
        record.kind,
        t.copyWith(status: status, asks: asks),
      ))
        for (final it in _endedBy(record, t, (place: begun, at: t.begunAt)))
          if (!stuck.contains(it.was) && !over.contains(it.was)) it,
    ];
    return _Own(
      [t, ...stuck, ...over, for (final it in ended) it.was],
      (o) => [
        _Handle.restEnds(
          record.kind,
          _Handle.reported(
            _Handle.waits(
              readTo == null ? t : t.copyWith(readTo: null),
              waitsFor,
              status,
              o.now,
            ),
            status,
            asks: asks,
            shells: shells,
            ownBlock: ownBlock,
            since: since,
            belongs: belongs,
            opens: o,
          ),
          o.now,
        ),
        for (final it in stuck) _Handle.unproven(it),
        ..._Handle.turnsEnded(over),
        for (final it in ended) it.now,
      ],
    );
  }

  /// Its turns end. Hc's word or the lane's, with no time, ends each that
  /// runs. An end its transcript marked [at], its line at [end], ends each
  /// turn that's over by it: one a turn ask's typing began, as that ask's
  /// message tells ([_endsTurnOf]); one a line of its transcript began, once
  /// the end comes after that line; and one begun at a place unknown, unless
  /// the end is [read] with its history: that one waits for an end that
  /// comes. Each turn typing hc hasn't answered yet whose turn is over so
  /// opens none as it does. Each ask taken before the end closes, its turn
  /// over, and so does each still waiting in Claude's queue that a turn begun
  /// since went without ([_leftUnread]); [t] keeps the end as its newest
  /// ([_took]). One that ended [byItself] wasn't cut by the mark of the pause
  /// under way (S852; [PauseRec.cutByItsEnd]): should another have begun
  /// since, that one is ([_Rules]).
  ///
  /// One [read] so, of a turn begun and ended while the server was away, was
  /// never this record's: it got past the stop before it all the same, and
  /// closes that interruption ([_wentPast]; S984).
  static _Found _turnsEnded(
    AgentRecord record,
    TerminalRec t,
    DateTime? at,
    Place end, {
    bool read = false,
    bool byItself = false,
  }) {
    if (at == null) {
      final turns = record.liveTurns.toList();
      return _Own(turns, (_) => _Handle.turnsEnded(turns));
    }
    final ended = _endedBy(record, t, (place: end, at: at), read: read);
    final over = _Handle.turnOver(t, at, end);
    final uncut = switch (record.openPause) {
      final it? when byItself && it.cutByItsEnd && !identical(over, t) => it,
      _ => null,
    };
    final past = read && byItself && !identical(over, t)
        ? _wentPast(record, at)
        : null;
    return _Own(
      [for (final it in ended) it.was, t, ?uncut, ?past],
      (_) => [
        for (final it in ended) it.now,
        over,
        ?uncut?.copyWith(cuts: false),
        ?past?.copyWith(phase: InterruptionPhase.closed),
      ],
    );
  }

  /// The open interruption that a turn its agent ended by itself [at], read
  /// back at a start, got past: one that stopped before that end. A login's
  /// stands, as its check waits with it until that login works (AutoResume).
  static InterruptionRec? _wentPast(AgentRecord record, DateTime at) {
    final open = record.openInterruption;
    final stop = open?.interruption.lastAt ?? open?.interruption.since;
    return open != null &&
            open.interruption.cause != InterruptionCause.login &&
            stop != null &&
            _past((place: null, at: at), (place: null, at: stop), same: false)
        ? open
        : null;
  }

  /// What a turn's end on [t] at [line] ends with it ([_turnsEnded]): its
  /// turns, and the asks they were of, each as it was and as it is now.
  static List<({AgentRec was, AgentRec now})> _endedBy(
    AgentRecord record,
    TerminalRec t,
    _Line line, {
    bool read = false,
  }) {
    final gone = _leftUnread(record, t, line);
    final turns = [
      for (final it in record.liveTurns)
        if (it.ask == null && it.begunIn == null && it.at == null
            ? !read
            : _over(record, t, it, line))
          it,
    ];
    final asks = [
      for (final it in record.liveAsks)
        if (it.terminal == t.address &&
            it.isTurn &&
            it.phase == AskPhase.asked &&
            it.takenAt == null &&
            !it.ended &&
            _endsTurnOf(it, t, line) &&
            !gone.contains(it))
          it,
    ];
    final over = _takenBefore(record, t, line);
    return [
      for (final it in turns)
        (was: it, now: it.copyWith(phase: TurnPhase.ended)),
      for (final it in asks) (was: it, now: it.copyWith(ended: true)),
      for (final it in over) (was: it, now: _Handle.answered(it)),
      for (final it in gone)
        (
          was: it,
          now: _Handle.taken(it, line.at!, line.place!, over: true),
        ),
    ];
  }

  /// Hc's word that [t] rests since [at], none of its lines there to read
  /// (S778; [RestedUnread]), stands at [end], past each line read before: it
  /// ends each turn that runs, and answers each turn ask that went in, but
  /// for one asked since, whose turn is still to come. By their dates, which
  /// hc and Ruddr take from one clock, as no line places either. Nothing
  /// once [t] works again: its next rest tells.
  static _Found _restedUnread(
    AgentRecord record,
    TerminalRec t,
    DateTime at,
    Place end,
  ) {
    if (t.status != AgentState.idle && t.status != AgentState.done) {
      return _Own.none;
    }
    bool by(AskRec? ask) => !(ask?.at?.isAfter(at) ?? false);
    final asks = [
      for (final it in record.liveAsks)
        if (it.isTurn && by(it)) it,
    ];
    final turns = [
      for (final it in record.liveTurns)
        if (by(record.asks.where((ask) => ask.id == it.ask).firstOrNull)) it,
    ];
    return _Own(
      [...turns, ...asks, t],
      (_) => [
        ..._Handle.turnsEnded(turns),
        for (final it in asks)
          it.phase == AskPhase.asked
              ? it.copyWith(ended: true)
              : _Handle.answered(it),
        _Handle.turnOver(t.copyWith(queued: false), at, end),
      ],
    );
  }

  /// Whether turn [it] on [t] is over by the end at [end]: its ask's
  /// message tells ([_endsTurnOf]), an ask closed since no longer holds it;
  /// else the line that began it, which the end comes after.
  static bool _over(AgentRecord record, TerminalRec t, TurnRec it, _Line end) {
    if (it.begunIn != null || it.at != null) {
      return !_past((place: it.begunIn, at: it.at), end, same: false);
    }
    final ask = record.liveAsks.where((ask) => ask.id == it.ask).firstOrNull;
    return ask == null || _endsTurnOf(ask, t, end);
  }

  /// Whether the end at [end] ends the turn [ask]'s typing began on [t]
  /// (S674): its message was taken before it; or, no line of it read, a turn
  /// begun past where it was asked ended by it (S220). An end alone tells
  /// nothing: the turn before it may write its own once it was asked.
  static bool _endsTurnOf(AskRec ask, TerminalRec t, _Line end) {
    if (ask.takenAt != null) return _takenBy(ask, end);
    final (from, begun) = (ask.from, t.begunIn);
    if (from == null) return _askedBefore(ask, end);
    return begun != null &&
        !_past((place: begun, at: t.begunAt), end, same: false) &&
        begun.isAfter(from);
  }

  /// Whether [ask], taken, was so by the end at [end].
  static bool _takenBy(AskRec ask, _Line end) =>
      !_past((place: ask.takenIn, at: ask.takenAt), end, same: false);

  /// Whether [line] comes past [other], by their places (S674). Where one of
  /// them has none, as all a server before S674 kept, their dates tell, as
  /// they did that server, to the millisecond, as transcripts date their
  /// lines: two of the [same] one, as told; one with neither, not.
  static bool _past(_Line line, _Line other, {required bool same}) {
    if ((line.place, other.place) case (final place?, final than?)) {
      return place.isAfter(than);
    }
    final (at, than) = (line.at, other.at);
    if (at == null || than == null) return false;
    final by = at.millisecondsSinceEpoch - than.millisecondsSinceEpoch;
    return same ? by >= 0 : by > 0;
  }

  /// The open turn asks on [t] its transcript shows waiting in Claude's
  /// own queue that left it with no line of theirs, as its turn's end at
  /// [end] proves (S220): Claude takes its whole queue by a turn's end, so
  /// the turn [t] began after one was queued, and that ends by [end], began
  /// with it gone. Its line would have come by then, and none did: it ran
  /// as a command, as Claude's `/rate-limit-options` does. One whose
  /// enqueue has no place stands where it was asked.
  static List<AskRec> _leftUnread(
    AgentRecord record,
    TerminalRec t,
    _Line end,
  ) {
    final begun = (place: t.begunIn, at: t.begunAt);
    if (begun.at == null || _past(begun, end, same: false)) return const [];
    return [
      for (final it in record.liveAsks)
        if (it.terminal == t.address &&
            it.isTurn &&
            it.waiting &&
            it.takenAt == null)
          if (_past(
            begun,
            (place: it.queuedIn ?? it.from, at: it.queuedAt ?? it.at),
            same: false,
          ))
            it,
    ];
  }

  /// Its turns fail, and so does each turn typing hc hasn't answered yet
  /// whose turn the failure at [end] ends: its answer opens none, as for an
  /// end (S168, auto_resume_limits_test: an error read before hc's answer).
  /// One its transcript's [line] tells ends an ask's turn as an end does
  /// ([_endsTurnOf]); one hc told ends that of each asked by then. Each ask
  /// taken before the failure closes, as for an end.
  static _Found _turnsFailed(
    AgentRecord record,
    TerminalRec t,
    Interruption interruption,
    Place end, {
    required bool line,
  }) {
    final at = interruption.lastAt;
    final turns = record.liveTurns.toList();
    final asks = [
      for (final it in record.liveAsks)
        if (at != null &&
            it.terminal == t.address &&
            it.isTurn &&
            it.phase == AskPhase.asked &&
            it.takenAt == null &&
            !it.ended &&
            (!line || _endsTurnOf(it, t, (place: end, at: at))))
          it,
    ];
    final over = at == null
        ? const <AskRec>[]
        : _takenBefore(record, t, (place: end, at: at));
    return _Own(
      [...turns, ...asks, ...over, if (at != null) t],
      (o) => [
        ..._Handle.turnsFailed(turns, interruption, o),
        for (final it in asks) it.copyWith(ended: true),
        for (final it in over) _Handle.answered(it),
        if (at != null) _Handle.turnOver(t, at, end),
      ],
    );
  }

  // An ask's proof (S207): the rule, as the coordinator ruled it on
  // server-reviewer's wording, applied here, at the take and at the
  // turn's end, and nowhere else.
  //
  // An ask closes as answered when the transcript proves the agent took
  // that ask into a particular turn, and that turn ended or failed. It can
  // be taken at a prompt's start, or absorbed into the turn already under
  // way. Start time can bound the match. A later start or an empty queue
  // alone doesn't identify the ask. One still in Claude's queue isn't
  // taken. The lane's outcome and each change to the ask's transcript
  // evidence are stored with the record. A late or duplicate lane outcome
  // never reopens an answered ask. On startup, the same proof is applied
  // to the same session's transcript. A vanished lane, or hc at rest,
  // supplies no proof. Uncertain asks stay open and are never resent.
  //
  // An earlier ask of the same lane closes, as superseded, once a later
  // ask of that lane is proven taken: Ruddr's lane and Claude's own queue
  // both keep their order. A take supersedes only the asks before it in
  // its lane, by their order, and never one the transcript shows waiting
  // in Claude's queue; the take and the supersession are one move, stored
  // together, and neither depends on a lane's answer.
  //
  // An ask closes as pulled when the transcript proves its message was
  // pulled back out of Claude's queue before the agent took it: no turn of
  // it will come. That line is its proof. The message stays the service's:
  // back in your composer, or typed again with a proof of its own.
  //
  // An ask from before S207 carries no form. Its own line can't be known,
  // so it is taken by the first message line at or after its time that no
  // ask with a form claims: the brief's "the transcript shows a turn
  // started after it". It then closes on its turn's end, as any ask does,
  // live and at a start's read back. Supersession still closes it too.
  // (The coordinator's ruling, S207 round 1.) A pull proves nothing of it:
  // only an ask with a form is known by what Up pulled back.
  //
  // An ask its transcript shows waiting in Claude's queue that leaves it
  // with no line of its own, as a command Claude runs, closes as taken at
  // the end of a turn begun after it was queued (S220): Claude takes its
  // whole queue by a turn's end, so that turn began with it gone, and its
  // line, had there been one, came by then. It is known by its own
  // enqueue, never by an empty queue alone.

  /// A message [t]'s transcript holds, whose line reads as one of [forms],
  /// as it reads now and as it read before S340 ([Took.formBefore]), written
  /// [at] ([Took]), at [place], its item [line]: the oldest open turn ask on
  /// [t] known by one of them, asked before it and not taken yet, is its
  /// own, else the oldest such ask from before S207, which carries no form
  /// ([_lineOwn]).
  /// Queued, it waits in Claude's queue: each enqueue is a typing of its
  /// own, so one waiting already is another's (S220), as a command typed
  /// again while the first still waits. Taken, it closes at once, with the
  /// turn its typing opened, when a turn on [t] ended after it: the turn it
  /// was taken into is over; and so does one whose line is [whole], all it
  /// asked for (S531). Each ask before it in its lane,
  /// neither taken nor waiting, closes as superseded. A line that took or
  /// queued one already, read again, takes nothing ([TerminalRec.proven]).
  ///
  /// One that's no open ask's may be that of one which closed with none told
  /// ([_tookLate]).
  static _Found _took(
    AgentRecord record,
    TerminalRec t,
    Set<String> forms,
    DateTime at,
    Place place, {
    required bool queued,
    String? line,
    bool whole = false,
    bool draws = true,
  }) {
    if (line != null && t.proven.containsKey(line)) return _Own.none;
    final lane = _untaken(record, t, null, null);
    final own = (place: place, at: at);
    final ask = _lineOwn(record, t, forms, own, queued: queued);
    final unread = _unreadOn(record, t);
    if (ask == null) {
      return _tookLate(
        t,
        unread,
        forms,
        own,
        queued: queued,
        line: line,
        draws: draws,
        open: lane,
      );
    }
    final passed = queued || !draws
        ? const <AskRec>[]
        : _passed(unread, forms, own, by: ask);
    final ended = (place: t.endedIn, at: t.endedAt);
    final over =
        !queued &&
        (whole || (ended.at != null && !_past(own, ended, same: false)));
    final before = [
      if (!queued)
        for (final it in lane)
          if (it.id < ask.id && !it.waiting) it,
    ];
    final superseded = [for (final it in before) _Handle.superseded(it)];
    // Still untaken once this line is told, or their line still to come: a
    // read back reaches lines as old as the oldest of them, and no older.
    final left = [
      for (final it in lane)
        if (it.id != ask.id || queued)
          if (!before.contains(it)) it,
      for (final it in unread)
        if (!passed.contains(it)) it,
      for (final it in superseded)
        if (it.awaits) it,
    ];
    // Over as it's taken, so is the turn its typing opened: one that ended
    // since, or none, for a command whose line is all it asked (S531).
    final typedTurn = over ? _turnsOf(record, ask) : const <TurnRec>[];
    return _Own(
      [ask, ...before, ...passed, ...typedTurn, t],
      (_) => [
        if (queued)
          ask.copyWith(waiting: true, queuedAt: at, queuedIn: place)
        else
          _Handle.taken(ask, at, place, over: over, line: draws ? line : null),
        ...superseded,
        for (final it in passed) _Handle.lineless(it),
        ..._Handle.turnsEnded(typedTurn),
        if (line == null)
          t
        else
          _Handle.proven(t, line, place, keepFrom: _readFrom(left, place)),
      ],
    );
  }

  /// [move]'s of [t], which ended: what its transcripts, read back, show of what
  /// it was typed (S857; [AskRec.unread]), and nothing else.
  static _Found _sinceItsEnd(
    AgentRecord record,
    TerminalRec t,
    TerminalMove move,
    Place place,
  ) {
    final unread = _unreadOn(record, t);
    return switch (move) {
      Took(
        :final form,
        :final formBefore,
        :final at,
        :final queued,
        :final line,
        :final draws,
      )
          when line == null || !t.proven.containsKey(line) =>
        _tookLate(
          t,
          unread,
          {form, ?formBefore},
          (place: place, at: at),
          queued: queued,
          line: line,
          draws: draws,
        ),
      ReadToEnd() => _Own(
        unread,
        (_) => [
          for (final it in unread)
            it.awaits ? _Handle.lineless(it) : _Handle.unproven(it),
        ],
      ),
      SentAs(:final ask, :final send) => _maybe(
        unread.where((it) => it.id == ask).firstOrNull,
        (it, _) => it.copyWith(send: send),
      ),
      HeldAs(:final ask, :final held) => _maybe(
        unread.where((it) => it.id == ask).firstOrNull,
        (it, _) => it.copyWith(held: held),
      ),
      _ => const _NotFound('not its terminal now'),
    };
  }

  /// The asks of [t] that closed with no line of them told ([AskRec.unread];
  /// S857), oldest first.
  static List<AskRec> _unreadOn(AgentRecord record, TerminalRec t) => [
    for (final it in record.asks)
      if (it.unread && it.terminal == t.address) it,
  ]..sort((a, b) => a.id.compareTo(b.id));

  /// A line of [t]'s that's none of its [open] asks', reading as one of [forms]
  /// ([Took]): the oldest of [unread] it can be went in, as [_took] has it of an
  /// open one, but that its turn, if any, is no more its own to tell. One that
  /// awaits its line is known by one that draws it alone. The wait of those that
  /// came before it, whose own line it isn't, ends by it ([_passed]).
  static _Found _tookLate(
    TerminalRec t,
    List<AskRec> unread,
    Set<String> forms,
    _Line own, {
    required bool queued,
    required bool draws,
    required String? line,
    List<AskRec> open = const [],
  }) {
    final drawn = draws && !queued;
    final ask = unread
        .where((it) => drawn || !it.awaits)
        .where((it) => forms.contains(it.form) && _askedBefore(it, own))
        .firstOrNull;
    final passed = drawn
        ? _passed(unread, forms, own, by: ask)
        : const <AskRec>[];
    if (ask == null && passed.isEmpty) return _Own.none;
    return _Own(
      [?ask, ...passed, if (ask != null) t],
      (_) => [
        if (ask != null)
          if (queued)
            ask.copyWith(queuedAt: own.at, queuedIn: own.place)
          else
            // One no line draws stands as your message from here (S752).
            _Handle.taken(
              ask,
              own.at!,
              own.place!,
              over: ask.awaits || !draws,
              line: draws ? line : null,
            ),
        for (final it in passed) _Handle.lineless(it),
        if (ask != null && line != null)
          _Handle.proven(
            t,
            line,
            own.place!,
            keepFrom: _readFrom([
              ...open,
              for (final it in unread)
                if (it.id != ask.id && !passed.contains(it)) it,
            ], own.place!),
          ),
      ],
    );
  }

  /// Those of [unread] whose wait a [line] reading as one of [forms] ends, ask
  /// [by]'s own, or nobody's (S752): an agent's lines come in the order it took
  /// what it was typed, so each that went in before that one gets none any more,
  /// but one that reads the same, whose line it may be as well. One left in its
  /// box may go in yet.
  static List<AskRec> _passed(
    List<AskRec> unread,
    Set<String> forms,
    _Line line, {
    required AskRec? by,
  }) => [
    for (final it in unread)
      if (it.awaits &&
          it.phase != AskPhase.refused &&
          (by == null || it.id < by.id) &&
          !forms.contains(it.form) &&
          _askedBefore(it, line))
        it,
  ];

  /// The turns still running that [ask]'s typing began.
  static List<TurnRec> _turnsOf(AgentRecord record, AskRec ask) => [
    for (final it in record.liveTurns)
      if (it.ask == ask.id) it,
  ];

  /// The open turn ask on [t] not taken yet that a message line reading as
  /// one of [forms], [line], is: the oldest known by one of [forms]
  /// and asked before it, else the oldest from before S207, which carries no
  /// form, asked by then (the coordinator's ruling, S207 round 1). A
  /// [queued] line is one not waiting yet (S220). One that waits in the queue of
  /// a transcript [t] left, as by a `/clear`, comes after the rest: that queue
  /// went with it, but where its session goes on in another file.
  static AskRec? _lineOwn(
    AgentRecord record,
    TerminalRec t,
    Set<String> forms,
    _Line line, {
    bool queued = false,
  }) {
    bool free(AskRec it) => !queued || !it.waiting;
    bool leftBehind(AskRec it) => switch ((it.queuedIn, line.place)) {
      (final queue?, final place?) => it.waiting && queue.nth < place.nth,
      _ => false,
    };
    final own = _untaken(record, t, forms, line).where(free).toList();
    return own.where((it) => !leftBehind(it)).firstOrNull ??
        own.firstOrNull ??
        [
          for (final it in _untaken(record, t, null, line))
            if (it.form == null && free(it)) it,
        ].firstOrNull;
  }

  /// A message whose line reads as one of [forms] pulled back out of [t]'s
  /// queue ([Pulled]), queued by [enqueue] when dated, by its transcript's [line]:
  /// the oldest open turn ask known by one of them, asked by then and not taken
  /// yet, one waiting there first, closes as pulled; but one of those [stillHeld],
  /// which only leaves that queue. An ask from before S207, with no form, is never
  /// its own. A line that pulled one already, read again, pulls nothing
  /// ([TerminalRec.proven]).
  static _Found _pulled(
    AgentRecord record,
    TerminalRec t,
    Set<String> forms,
    _Line? enqueue, {
    required Set<int> stillHeld,
    String? line,
  }) {
    if (line != null && t.proven.containsKey(line)) return _Own.none;
    final place = enqueue?.place;
    final own = _untaken(record, t, forms, enqueue);
    final ask = own.where((it) => it.waiting).firstOrNull ?? own.firstOrNull;
    if (ask == null) return _Own.none;
    final held = stillHeld.contains(ask.held);
    final left = [
      for (final it in _untaken(record, t, null, null))
        if (held || it.id != ask.id) it,
      ..._unreadOn(record, t),
    ];
    return _Own(
      [ask, t],
      (_) => [
        held ? _Handle.unqueued(ask) : _Handle.pulled(ask),
        if (line == null || place == null)
          t
        else
          _Handle.proven(t, line, place, keepFrom: _readFrom(left, place)),
      ],
    );
  }

  /// From where a read back can still find a line of [asks], those a line at
  /// [place] left untaken: where the oldest was asked; null for one with no
  /// place. With none left, past [place]: what's asked from here on comes after
  /// it.
  static Place? _readFrom(List<AskRec> asks, Place place) {
    if (asks.isEmpty) return place;
    Place? oldest;
    for (final it in asks) {
      final from = it.from;
      if (from == null) return null;
      if (oldest == null || oldest.isAfter(from)) oldest = from;
    }
    return oldest;
  }

  /// The open turn asks on [t] not taken yet, in their lane's order: those
  /// known by one of [forms] alone when given, asked before [line] when
  /// given.
  static List<AskRec> _untaken(
    AgentRecord record,
    TerminalRec t,
    Set<String>? forms,
    _Line? line,
  ) => [
    for (final it in record.liveAsks)
      if (it.terminal == t.address &&
          it.isTurn &&
          it.takenAt == null &&
          (forms == null || forms.contains(it.form)) &&
          (line == null || _askedBefore(it, line)))
        it,
  ]..sort((a, b) => a.id.compareTo(b.id));

  /// Whether [ask] was asked before [line].
  static bool _askedBefore(AskRec ask, _Line line) =>
      _past(line, (place: ask.from, at: ask.at), same: true);

  /// The open turn asks on [t] taken by the end at [end] ([_takenBy]): that
  /// end ends the turn each was taken into, or a later one.
  static List<AskRec> _takenBefore(
    AgentRecord record,
    TerminalRec t,
    _Line end,
  ) => [
    for (final it in record.liveAsks)
      if (it.terminal == t.address &&
          it.isTurn &&
          it.takenAt != null &&
          _takenBy(it, end))
        it,
  ];

  /// Whether a compaction's [line] is from before [compaction]'s
  /// `/compact`'s handoff: an earlier compaction's.
  static bool _older(CompactionRec? compaction, _Line line) {
    final typed = (place: compaction?.typedIn, at: compaction?.typedAt);
    return typed.at != null &&
        (line.at != null || typed.place != null) &&
        !_past(line, typed, same: true);
  }

  /// Its transcript, read at a start, ended a turn at [end], its newest end
  /// (S296, R4; [AsksRead]): each open turn ask on [t] asked by then that
  /// no line took, and that waits in no queue, closes unproven, at once
  /// while hc says [t] rests and Claude's queue is empty, else once it
  /// does ([TerminalRec.readTo], [_reported]). One asked after that end
  /// may still come, and stays open.
  static _Found _asksRead(AgentRecord record, TerminalRec t, _Line end) {
    if (_restsEmpty(
      t.status,
      shells: t.shells,
      asks: t.asks,
      queued: t.queued,
    )) {
      final stuck = _unprovenBy(record, t, end);
      final turns = [for (final it in stuck) ..._turnsOf(record, it)];
      return _Own(
        [...stuck, ...turns],
        (_) => [
          for (final it in stuck) _Handle.unproven(it),
          ..._Handle.turnsEnded(turns),
        ],
      );
    }
    if (t.readTo != null &&
        _past((place: t.readTo, at: t.readToAt), end, same: true)) {
      return _Own.none;
    }
    return _Own(
      [t],
      (_) => [t.copyWith(readTo: end.place, readToAt: end.at)],
    );
  }

  /// Whether what a start's read of its asks waits for has come (S296, R4),
  /// whichever report brings it last, hc's word ([_reported]) or its queue's
  /// ([_queued]): its box may be read ([TerminalRec.boxStandsAt]) as hc says
  /// [status], with no Allow? waiting ([asks]) and at work beside its turn's
  /// background [shells] at most, and Claude's queue is empty ([queued]).
  static bool _restsEmpty(
    AgentState status, {
    required bool shells,
    required bool asks,
    required bool queued,
  }) => TerminalRec.boxStandsAt(status, asks: asks, shells: shells) && !queued;

  /// Claude's queue on [t] is [queued] or empty, as its transcript reads
  /// it (S220): with it empty and hc's word at rest, a start's read kept
  /// for that rest closes what it proved never went in (S296, R4;
  /// [TerminalRec.readTo]).
  static _Found _queued(AgentRecord record, TerminalRec t, bool queued) {
    final readTo =
        _restsEmpty(t.status, shells: t.shells, asks: t.asks, queued: queued)
        ? t.readTo
        : null;
    final stuck = readTo == null
        ? const <AskRec>[]
        : _unprovenBy(record, t, (place: readTo, at: t.readToAt));
    final over = [for (final it in stuck) ..._turnsOf(record, it)];
    return _Own(
      [t, ...stuck, ...over],
      (_) => [
        _Handle.queued(readTo == null ? t : t.copyWith(readTo: null), queued),
        for (final it in stuck) _Handle.unproven(it),
        ..._Handle.turnsEnded(over),
      ],
    );
  }

  /// The open turn asks on [t] that a start's read, its newest turn's end
  /// at [end], proves never went in (S296, R4): each asked by then that no
  /// line took, and that waits in no queue. The turn its typing opened goes
  /// with it. What you sent, and what was or is held for it, isn't told so
  /// (S752): a command may write no line, so its agent's box tells, once the
  /// server looks ([TookUnseen], [LeftInBox]). So does it of a message that a row
  /// keeps ([HeldAs]), as one ↑ took out of Claude's queue, which waits by that
  /// look alone to go in again (S1005).
  static List<AskRec> _unprovenBy(
    AgentRecord record,
    TerminalRec t,
    _Line end,
  ) => [
    for (final it in record.liveAsks)
      if (it.terminal == t.address &&
          it.isTurn &&
          it.takenAt == null &&
          !it.waiting &&
          it.send == null &&
          // Its look tells of it, as its words are kept (S853), by a row too.
          !(it.what == Typing.message &&
              (it.held != null || it.said != null && !it.said!.yours)) &&
          !(it.what == Typing.held && it.phase == AskPhase.typed) &&
          _askedBefore(it, end))
        it,
  ];

  /// Its ask [id] on [t] didn't go in, and the compaction it typed, if
  /// still asked, goes back to what waits ([_Handle.compactBack]). One a
  /// later take superseded before hc's refusal came is refused all the
  /// same (S207): what it typed waits again.
  static _Found _notTyped(
    AgentRecord record,
    TerminalRec t,
    int id,
    bool waits, {
    required bool blocked,
  }) {
    final ask =
        _ask(record, t, id) ??
        record.asks
            .where(
              (it) =>
                  it.id == id &&
                  it.phase == AskPhase.superseded &&
                  it.terminal == t.address,
            )
            .firstOrNull;
    if (ask == null) return _Own.none;
    final compaction = ask.phase != AskPhase.asked
        ? null
        : record.compactions.where((it) => it.open && it.ask == id).firstOrNull;
    final batch = blocked
        ? record.batches
              .where((it) => it.phase == BatchPhase.asked && it.ask == id)
              .firstOrNull
        : null;
    // A goal's resume its session had no goal for owes none any more (S534).
    final owed = ask.what == Typing.goal && !waits && t.owesGoal ? t : null;
    return _Own(
      [ask, ?compaction, ?batch, ?owed],
      (_) => [
        _Handle.notTyped(ask),
        if (batch != null)
          batch.refusedOn(t.address, readies: t.readies, blocked: true),
        ?owed?.copyWith(owesGoal: false),
        if (compaction != null)
          _Handle.compactBack(compaction, waits ? t.readies : 0),
      ],
    );
  }

  /// Its ask is about to go in ([Sending]): what its line is known by, and who
  /// keeps its words. A send again of one left in its box is that one from here
  /// (S335), which waits for a line of its own no more.
  static _Found _sending(AgentRecord record, TerminalRec t, Sending move) {
    final ask = _ask(record, t, move.ask);
    if (ask == null) return _Own.none;
    final left = [
      for (final it in _unreadOn(record, t))
        if (it.awaits && it.send != null && it.send == move.send) it,
    ];
    return _Own(
      [ask, ...left],
      (_) => [
        ask.copyWith(
          form: move.form,
          send: move.send,
          said: move.said,
          held: move.held,
        ),
        for (final it in left) _Handle.lineless(it),
      ],
    );
  }

  /// Its ask [id] on [t], typed or not, stayed in its agent's box (S335):
  /// it closes refused, or, its words to go in [again], as pulled back, and the
  /// turn its typing began, open on [t] since it was asked, ends with it. While
  /// its box holds it still, as it [stays] there, its line may come yet (S857),
  /// and no more that of one left before it.
  static _Found _leftInBox(
    AgentRecord record,
    TerminalRec t,
    int id, {
    required bool stays,
    required bool again,
  }) {
    final ask = _ask(record, t, id);
    if (ask == null) return _Own.none;
    final turns = _turnsOf(record, ask);
    final left = [
      if (stays)
        for (final it in _unreadOn(record, t))
          if (it.awaits && it.phase == AskPhase.refused) it,
    ];
    return _Own(
      [ask, ...left, ...turns],
      (_) => [
        if (again)
          _Handle.pulled(ask)
        else
          ask.copyWith(
            phase: AskPhase.refused,
            awaits: stays && ask.isMessage && ask.form != null,
          ),
        for (final it in left) _Handle.lineless(it),
        ..._Handle.turnsEnded(turns),
      ],
    );
  }

  /// Turn ask [id] on [t], typed, whose message its agent took with no line of
  /// it by [place] ([TookUnseen]; S752): it closes as taken then, and the
  /// turn its typing began ends with it. Its line may come late. Not one hc
  /// never said it typed, one its transcript shows taken or in Claude's queue,
  /// nor while [t]'s box may not be read ([TerminalRec.boxStands]), as its line
  /// may be on its way.
  static _Found _tookUnseen(
    AgentRecord record,
    TerminalRec t,
    int id,
    Place place,
  ) {
    final ask = _ask(record, t, id);
    if (ask == null ||
        !ask.isTurn ||
        ask.phase != AskPhase.typed ||
        ask.unsure ||
        ask.takenAt != null ||
        ask.waiting ||
        !t.boxStands) {
      return _Own.none;
    }
    final turns = _turnsOf(record, ask);
    return _Own(
      [ask, ...turns],
      (o) => [
        _Handle.taken(
          ask,
          o.now,
          place,
          over: true,
        ).copyWith(awaits: _Handle.mayBeLate(ask)),
        ..._Handle.turnsEnded(turns),
      ],
    );
  }

  /// The open ask [id] on [t].
  static AskRec? _ask(AgentRecord record, TerminalRec t, int id) => record.asks
      .where((it) => it.id == id && it.open && it.terminal == t.address)
      .firstOrNull;

  /// The note of a move by itself about to go in (S791), typed by turn ask
  /// [id], whose line reads as [form]: the move keeps which one it was
  /// ([MoveRec.noteAsk]).
  static _Found _noteSent(
    AgentRecord record,
    TerminalRec t,
    int id,
    String form, {
    int? held,
  }) {
    final ask = _ask(record, t, id);
    if (ask == null) return _Own.none;
    final move = record.stillMoving!;
    return _Own(
      [ask, move],
      (_) => [
        ask.copyWith(form: form, held: held),
        move.copyWith(noteAsk: id),
      ],
    );
  }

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
    // attempt's end kept it: where its launch found its session's
    // transcript ending is its own all the same (L274), as hc's word of
    // its terminal may come before the launch's answer.
    if (live ?? record.latestTerminal case final t?
        when t.address == move.terminal) {
      return switch (move.resumedAt) {
        final resumedAt? when t.resumedAt == null => _Own(
          [t],
          (_) => [t.copyWith(resumedAt: resumedAt, cameInAt: move.cameInAt)],
        ),
        _ => const _NotFound('its terminal already'),
      };
    }
    final launch = record.launchOf(move.attempt);
    if (live == null && launch != null && _gaveUp(record, launch)) {
      return _Own(
        [launch],
        (o) => [
          _Handle.launched(
            launch.copyWith(over: false),
            move.terminal,
            o,
            resumedAt: move.resumedAt,
            cameInAt: _cameInAt(record, move),
            awayFrom: record.latestTerminal?.awayFromNext,
            owesLoop: _owesLoop(record, launch),
            owesGoal: _owesGoal(record, launch, o),
            goalStopped: _goalStopped(record, launch),
            owesLine: _owesLine(record, launch),
            holdsFrom: _holdsFrom(record, launch, o.now),
            turnedBefore: _turnedBefore(record, launch),
            loads: record.bringsIn(launch),
            blank: _blank(record, launch),
          ),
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
    return _Own(
      [launch],
      (o) => [
        _Handle.launched(
          launch,
          move.terminal,
          o,
          resumedAt: move.resumedAt,
          cameInAt: _cameInAt(record, move),
          awayFrom: record.latestTerminal?.awayFromNext,
          owesLoop: _owesLoop(record, launch),
          owesGoal: _owesGoal(record, launch, o),
          goalStopped: _goalStopped(record, launch),
          owesLine: _owesLine(record, launch),
          holdsFrom: _holdsFrom(record, launch, o.now),
          turnedBefore: _turnedBefore(record, launch),
          loads: record.bringsIn(launch),
          blank: _blank(record, launch),
        ),
      ],
    );
  }

  /// From where [launch]'s session holds what a compaction would take, its
  /// terminal in at [now] (S695; [TerminalRec.holdsFrom]): from here, for
  /// one that begins it in a chat that had another; as [record]'s latest
  /// terminal had it, for one that resumes that session with no turn since;
  /// and unknown for any other, as Undo's, which goes back to the session
  /// before it.
  static HoldsFrom? _holdsFrom(
    AgentRecord record,
    LaunchRec launch,
    DateTime now,
  ) => switch (launch.kind) {
    LaunchKind.fresh ||
    LaunchKind.undo ||
    LaunchKind.handover when !launch.session => (
      seq: launch.id,
      at: now,
      place: Place.start,
    ),
    LaunchKind.resume => switch (record.latestTerminal?.holdsFrom) {
      (:final seq, :final at, :final place)
          when !record.turnedSince(seq, at, place: place) =>
        // Its place was among the lines of the terminal before.
        (seq: seq, at: at, place: null),
      _ => null,
    },
    _ => null,
  };

  /// Where the session of the terminal [move] brings in ended as [record]'s
  /// chat brought it in ([TerminalRec.cameInAt]; S737): what its launch
  /// noted, else what the terminal before it keeps.
  static ({String path, int offset})? _cameInAt(
    AgentRecord record,
    Launched move,
  ) => move.cameInAt ?? record.latestTerminal?.cameInAt;

  /// Whether [launch]'s session has nothing in it as it comes in (S770;
  /// [TerminalRec.blank]): one it begins, or, resumed, one its latest
  /// terminal's agent left so ([AgentRecord.holdsNothing]).
  static bool _blank(AgentRecord record, LaunchRec launch) =>
      switch (launch.kind) {
        LaunchKind.first ||
        LaunchKind.fresh ||
        LaunchKind.undo ||
        LaunchKind.handover => !launch.session,
        LaunchKind.resume => record.holdsNothing,
      };

  /// Whether [launch]'s session comes in with a turn since [record]'s
  /// latest compaction, or may (S695; [TerminalRec.turnedBefore]).
  static bool _turnedBefore(AgentRecord record, LaunchRec launch) =>
      switch (launch.kind) {
        LaunchKind.first => false,
        // One of its own, which begins here.
        LaunchKind.fresh ||
        LaunchKind.undo ||
        LaunchKind.handover when !launch.session => false,
        // Its latest terminal's.
        LaunchKind.resume => record.turnedSinceCompaction,
        _ => true,
      };

  /// What [launch]'s terminal owes its agent the line of (S683;
  /// [TerminalRec.owesLine]): a launch that resumes its session is owed what
  /// the terminal before it left ([endedBefore]).
  static EndedWork? _owesLine(AgentRecord record, LaunchRec launch) =>
      launch.kind == LaunchKind.resume && launch.session
      ? endedBefore(record)
      : null;

  /// What the end of [record]'s latest terminal left its agent to go on with,
  /// as its session's resume tells it: it ended with commands its agent
  /// had left running, or lost its turn to a restart while a pause waited
  /// for that turn's end, or had one a pause's mark cut (S685, S699;
  /// [PauseRec.cuts]), or cut short before it by what its pause took
  /// ([PauseRec.tookTry]), or owed such a line still, both told in one. One
  /// a pause took as it waited on you is told that too, and what it waited
  /// for, but one you denied (S744); one a restart alone did comes back as
  /// it did, with nothing told.
  static EndedWork? endedBefore(AgentRecord record) {
    final before = record.latestTerminal;
    if (before == null) return null;
    final kept = before.owesLine;
    final pause = record.pauses.where((it) => it.took == before.id).lastOrNull;
    final turn =
        pause != null &&
        (pause.tookTry ||
            (before.inTurn &&
                (before.phase == TerminalPhase.lost || pause.cuts)));
    if ((before.waitedOnYou && pause == null) ||
        (before.tasks.isEmpty && !turn)) {
      return kept;
    }
    return EndedWork(
      commands: {...?kept?.commands, ...before.tasks},
      turn: turn || (kept?.turn ?? false),
      crons: before.crons.isNotEmpty,
      paused: pause != null && before.phase == TerminalPhase.ended,
      waited: switch (before.waitsFor) {
        final it? when turn && !it.denied => it,
        _ => turn ? null : kept?.waited,
      },
      at: before.closedAt ?? record.pausedAt,
    );
  }

  /// Whether [launch]'s terminal owes its session's loop at its own pace
  /// (S532; [TerminalRec.owesLoop]): a launch that resumes its session,
  /// whose terminal before it, [record]'s latest, had a wake pending as it
  /// ended, which Claude drops on a resume, as Grok drops its loop's
  /// command, its wake (S541; GrokCommands), or owed that loop still.
  static bool _owesLoop(AgentRecord record, LaunchRec launch) =>
      launch.kind == LaunchKind.resume &&
      launch.session &&
      switch (record.latestTerminal) {
        final TerminalRec before => before.wakes.isNotEmpty || before.owesLoop,
        null => false,
      };

  /// Whether [launch]'s terminal owes its session's goal its `/goal
  /// resume` (S541; [TerminalRec.owesGoal]): a launch that resumes the
  /// session of an agent whose process's end pauses its active goal
  /// (AgentProgram.endPausesGoal), Grok's. Whether its goal stood active as
  /// a process of it ended, and wasn't put back going since, is its
  /// transcript's to tell, as it's typed (AgentService), which the record
  /// doesn't hold. So for any agent after a pause that stopped its turn with
  /// its goal under way ([PauseRec.goalGoing]; S534), until it's back going, and
  /// where its account's limit stopped its goal ([_Opens.goalOutOfUsage]).
  static bool _owesGoal(AgentRecord record, LaunchRec launch, _Opens opens) =>
      launch.kind == LaunchKind.resume &&
      launch.session &&
      (opens.goalOutOfUsage ||
          (programOf(record.kind)?.endPausesGoal ?? false) ||
          (record.latestTerminal?.owesGoal ?? false) ||
          _goalStopped(record, launch));

  /// Whether a pause of Ruddr's, or a restart, stopped the goal of [launch]'s
  /// session while it was under way, in its turn or between two
  /// ([TerminalRec.goalGoing]), and it waits still
  /// ([TerminalRec.goalStopped]; S787).
  static bool _goalStopped(AgentRecord record, LaunchRec launch) =>
      launch.kind == LaunchKind.resume &&
      launch.session &&
      switch (record.latestTerminal) {
        final before? =>
          (before.owesGoal && before.goalStopped) ||
              (before.goalGoing && before.phase == TerminalPhase.lost) ||
              record.pauses.any(
                (it) =>
                    (it.goalGoing || before.goalGoing) && it.took == before.id,
              ),
        null => false,
      };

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
  /// and hc's late answer naming it finds it. One labelled with the launch
  /// that ran it, [launch], ends that launch alone (S147): a later launch
  /// of the same attempt waits on.
  static _Found _attemptEnded(
    AgentRecord record,
    AttemptEnded move,
  ) {
    final AttemptEnded(:attempt, :terminal, :launch, :exitCode, :killed) = move;
    final live = record.liveTerminal;
    if (live != null && live.label == attempt) {
      return _Own(
        [live],
        (o) => [
          _Handle.closed(
            live,
            TerminalPhase.ended,
            o,
            exitCode: exitCode,
            own: _ownEnd(record, live, killed: killed),
          ),
        ],
      );
    }
    final waiting = _waiting(record, attempt);
    return _one(
      launch == null || waiting?.id == launch ? waiting : null,
      'no launch waits',
      (it, o) => _Handle.endedOn(
        it,
        terminal,
        o,
        exitCode: exitCode,
        // A launch's own process: no one asked its end.
        own: !killed,
        owesLoop: _owesLoop(record, it),
        owesGoal: _owesGoal(record, it, o),
        goalStopped: _goalStopped(record, it),
        owesLine: _owesLine(record, it),
        loads: record.bringsIn(it),
        cameInAt: record.latestTerminal?.cameInAt,
        awayFrom: record.latestTerminal?.awayFromNext,
        blank: _blank(record, it),
      ),
    );
  }

  /// Whether [t]'s process, which hc says ended, [killed] when someone
  /// ended it, ended by its program's own doing (S213;
  /// [TerminalRec.ownEnd]): not an end the machine asked of it, which is
  /// theirs, as a pause's or a relaunch's end was never a stop (§21,
  /// §8.6). One that comes before they ask it, as a pause waits for its
  /// turn's end or a resume's new process starts, is its own.
  static bool _ownEnd(
    AgentRecord record,
    TerminalRec t, {
    required bool killed,
  }) => !killed && !_endAsked(record, t);

  /// Whether the machine asked [t]'s end (S213): Stop's or a pause's that
  /// found no session ([TerminalRec.endAsked]), a pause's mark, or a
  /// move's stopping step, which ends it.
  static bool _endAsked(AgentRecord record, TerminalRec t) =>
      t.endAsked ||
      (record.openPause?.marked ?? false) ||
      switch (record.openMove) {
        MoveRec(step: MoveStep.stopping, :final stops) =>
          stops == null || stops == t.address,
        _ => false,
      };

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

  static PauseRec? _asksStep(AgentRecord record, int attempt) =>
      switch (record.openPause) {
        final PauseRec it
            when it.attempt == attempt && it.asksStep && !it.marked =>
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

  /// The auto-compact windows its agent's settings save now (S596).
  CompactWindows? get windows => _step.world.windows;

  /// The model its session runs on now, by its id (S596).
  String? get model => _step.world.model;

  /// Whether its session's goal stands stopped by its account's limit
  /// ([AgentWorld.goalOutOfUsage]).
  bool get goalOutOfUsage => _step.world.goalOutOfUsage;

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

  /// [t] with what it waits on you to allow, [waited], as hc's word at [now]
  /// has it, since it was first told of it, and what you denied it (S744),
  /// until it rests, its [status] idle or done: its turn is over there.
  static TerminalRec waits(
    TerminalRec t,
    WaitedFor? waited,
    AgentState status,
    DateTime now,
  ) {
    final waits = waited?.since(
      t.waitsFor?.id == waited.id ? t.waitsFor?.at ?? now : now,
    );
    final rests = status == AgentState.idle || status == AgentState.done;
    return t.copyWith(
      waitsFor: waits,
      denied: rests
          ? const []
          : [
              ...t.denied,
              if (waits != null &&
                  waits.denied &&
                  !t.denied.any((it) => it.id == waits.id))
                waits,
            ],
    );
  }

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
    bool ownBlock = false,
    DateTime? since,
  }) {
    if (status == AgentState.unknown) {
      // A start's question answered: it starts again, till it's in (S677).
      return t.asksFirst
          ? t.copyWith(
              asks: asks,
              shells: shells,
              status: status,
              blockedAt: null,
            )
          : t.copyWith(asks: asks, shells: shells);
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
      // Blocked on its own, dated as it begins (S213).
      blockedAt: status == AgentState.blocked && ownBlock
          ? (t.blockedAt ?? since ?? opens.now)
          : null,
      reports: reports,
      readies: ready ? t.readies + 1 : null,
      lastReady: ready || rests ? reports : null,
      lastWorking: working ? reports : null,
      errorSeq: status == AgentState.error ? (t.errorSeq ?? opens.id()) : null,
      errorAt: status == AgentState.error
          ? (t.errorAt ?? since ?? opens.now)
          : null,
      // Read again for each error, looked again for each block (S219).
      errorRead:
          status == AgentState.error && t.errorSeq != null && t.errorRead,
      blockLooked:
          status == AgentState.blocked &&
          ownBlock &&
          t.blockedAt != null &&
          t.blockLooked,
      firstStatus: t.firstStatus || status != AgentState.blocked,
      mute: false,
      // Back to work from a wait on you, by hc's date for the word that
      // left it (S404): a turn's count starts over there.
      backAt: t.returnsAt(status, asks: asks, since: since, now: opens.now),
    );
    final wasWorking = t.status == AgentState.working && !t.shells;
    if (working && !wasWorking && !belongs) {
      opens.open(TurnRec(opens.id(), terminal: t.address, typed: false));
    }
    return reported;
  }

  /// A typing that came another way: a turn begins on [terminal], by the
  /// line at [begunIn] when its transcript tells it.
  static List<AgentRec> typedElsewhere(
    String terminal,
    _Opens opens, {
    Place? begunIn,
  }) {
    opens.open(TurnRec(opens.id(), terminal: terminal, begunIn: begunIn));
    return const [];
  }

  /// Its ask went in: a turn ask's turn begins.
  static AskRec typed(AskRec ask, _Opens opens) {
    if (ask.phase != AskPhase.asked) return ask;
    if (ask.isTurn) {
      opens.open(TurnRec(opens.id(), terminal: ask.terminal, ask: ask.id));
    }
    return ask.copyWith(phase: AskPhase.typed);
  }

  /// The lane answered its ask: a pick's waits for the agent's own answer;
  /// a turn ask's, once its own turn is proven over (S207, [_took]), and
  /// one answered before it was told typed began its turn.
  static AskRec laneAnswered(AskRec ask, _Opens opens) {
    if (ask.what == Typing.pick) {
      return ask.phase == AskPhase.asked
          ? ask.copyWith(phase: AskPhase.typed)
          : ask;
    }
    if (!ask.isTurn) return ask.copyWith(phase: AskPhase.answered);
    if (ask.phase != AskPhase.asked) return ask;
    if (!ask.ended) {
      opens.open(TurnRec(opens.id(), terminal: ask.terminal, ask: ask.id));
    }
    return ask.copyWith(phase: AskPhase.typed);
  }

  /// Its ask didn't go in, if still asked, or superseded before hc's
  /// refusal came ([_Reports._notTyped]).
  static AskRec notTyped(AskRec ask) =>
      ask.phase == AskPhase.asked || ask.phase == AskPhase.superseded
      ? ask.copyWith(phase: AskPhase.refused)
      : ask;

  /// Its transcript shows it taken [at] (S207), at [place], by its own
  /// [line] when it has one: out of Claude's queue, and closed when the turn it was taken
  /// into is [over] already.
  static AskRec taken(
    AskRec ask,
    DateTime at,
    Place place, {
    required bool over,
    String? line,
  }) => ask.copyWith(
    takenAt: at,
    takenIn: place,
    waiting: false,
    phase: over ? AskPhase.answered : null,
    line: line,
    awaits: false,
  );

  /// Whether the line of [ask], gone in with none, may come late (S752): a
  /// message's known by its form, that you sent, or that a held row has.
  static bool mayBeLate(AskRec ask) =>
      ask.isMessage &&
      ask.form != null &&
      (ask.send != null || ask.held != null);

  /// No line of [ask]'s comes any more ([AskRec.awaits]).
  static AskRec lineless(AskRec ask) => ask.copyWith(awaits: false);

  /// A later ask of its lane was proven taken (S207): typed for sure, it went
  /// in before that one, and its own line may come late.
  static AskRec superseded(AskRec ask) => ask.copyWith(
    phase: AskPhase.superseded,
    awaits: ask.phase == AskPhase.typed && !ask.unsure && mayBeLate(ask),
  );

  /// Its message was pulled back out of Claude's queue untaken (S207), or
  /// waits again for its agent's resume ([WaitsAgain]).
  static AskRec pulled(AskRec ask) => ask.copyWith(phase: AskPhase.pulled);

  /// Its message was pulled back out of Claude's queue untaken, and the server
  /// holds it still ([Pulled.stillHeld]): typed, and in that queue no more. Only
  /// its own line proves it went in, as you may have cleared the box it's in.
  static AskRec unqueued(AskRec ask) =>
      ask.copyWith(unqueued: true, unsure: true);

  /// A start read its transcript at rest after it, with no line of it
  /// (S296, R4).
  static AskRec unproven(AskRec ask) => ask.copyWith(phase: AskPhase.unproven);

  /// [line], at [place], its enqueue's for a pull, took, queued or pulled
  /// an ask on [t] (S207): kept as proven, with those a read back can still
  /// reach, from [keepFrom] on; all of them for null, when an ask has no
  /// place ([_Reports._readFrom]).
  static TerminalRec proven(
    TerminalRec t,
    String line,
    Place place, {
    required Place? keepFrom,
  }) => t.copyWith(
    proven: {
      for (final MapEntry(:key, :value) in t.proven.entries)
        if (keepFrom == null || (value?.isAfter(keepFrom) ?? false)) key: value,
      line: place,
    },
  );

  /// Its transcript marked a turn's end or failure on [t], dated [at], at
  /// [place]: its newest, kept.
  static TerminalRec turnOver(TerminalRec t, DateTime at, Place place) =>
      _newer((place: place, at: at), (place: t.endedIn, at: t.endedAt))
      ? t.copyWith(endedAt: at, endedIn: place)
      : t;

  /// [t]'s transcript [from] is in the file [to] now (S778): its places,
  /// each in the nth of them, stay as they are.
  static TerminalRec transcriptMoved(
    TerminalRec t, {
    required String from,
    required String to,
  }) => t.copyWith(
    transcripts: [
      for (final path in t.transcripts) path == from ? to : path,
    ],
    resumedAt: switch (t.resumedAt) {
      (:final path, :final offset) when path == from => (
        path: to,
        offset: offset,
      ),
      _ => null,
    },
  );

  /// Whether [line] takes the place of [kept], none or the newest so far:
  /// one past it, or the same line read again, which gives one a server
  /// before S674 kept its place.
  static bool _newer(_Line line, _Line kept) =>
      kept.at == null || _Reports._past(line, kept, same: true);

  static TerminalRec queued(TerminalRec t, bool queued) =>
      t.copyWith(queued: queued);

  /// Its transcript read a line that starts a turn on [t], dated [at], at
  /// [place] (S211): its newest, kept, with whether that line, or one since
  /// the newest end, is [yours] (S685): what waited in its agent's queue
  /// starts its turn together, a line each.
  static TerminalRec turnBegan(
    TerminalRec t,
    DateTime at,
    Place place, {
    required bool yours,
  }) {
    final begun = (place: t.begunIn, at: t.begunAt);
    final ended = (place: t.endedIn, at: t.endedAt);
    if (!_newer((place: place, at: at), begun)) return t;
    final goesOn =
        begun.at != null &&
        (ended.at == null || _Reports._past(begun, ended, same: false));
    return t.copyWith(
      begunAt: at,
      begunIn: place,
      begunByYou: yours || (goesOn && t.begunByYou),
    );
  }

  /// [t], an agent of [kind]'s, its turn over once hc says it rests where
  /// its transcript may leave that turn with no end, as Antigravity's leaves
  /// one your Esc stopped (S732; AgentProgram.transcriptEndsEveryCall): so
  /// one with no end that hc last told at work is one its terminal's end
  /// cut, which that transcript writes the same.
  static TerminalRec restEnds(AgentKind kind, TerminalRec t, DateTime now) =>
      restEndsTurn(kind, t) ? t.copyWith(endedAt: now, endedIn: t.newest) : t;

  /// Whether [t]'s rest ends its turn ([restEnds]).
  static bool restEndsTurn(AgentKind kind, TerminalRec t) =>
      (t.status == AgentState.idle || t.status == AgentState.done) &&
      t.turnOpen &&
      !(programOf(kind)?.transcriptEndsEveryCall ?? true);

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
    // One that waits for you as it comes, as a model its plan doesn't
    // include (S506), opens waiting, as its columns read it back.
    opens.open(
      InterruptionRec(
        opens.id(),
        interruption: interruption,
        phase: interruption.waitsForYouSince != null
            ? InterruptionPhase.waiting
            : InterruptionPhase.trying,
      ),
    );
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
      tells: it.tells,
    );
  }

  static CompactionRec compacted(CompactionRec it) =>
      it.copyWith(phase: CompactionPhase.compacted, deadline: null);

  /// No proof within its limit: it wasn't seen (compaction-path/p2 A).
  static CompactionRec notSeen(CompactionRec it) =>
      it.copyWith(phase: CompactionPhase.notSeen, deadline: null);

  /// Its tasks are those a read shows running now, and no other, and they
  /// are read (S239); so are its wakes and its crons, and it keeps when hc
  /// made it, as the read took it ([createdAt]; S452).
  static TerminalRec tasksRead(
    TerminalRec t,
    Set<String> running,
    Set<String> wakes,
    Set<String> crons, [
    DateTime? createdAt,
  ]) {
    bool same(Set<String> held, Set<String> read) =>
        held.length == read.length && held.containsAll(read);
    return t.tasksRead &&
            same(t.tasks, running) &&
            same(t.wakes, wakes) &&
            same(t.crons, crons) &&
            (createdAt == null || createdAt == t.createdAt)
        ? t
        : t.copyWith(
            tasks: {...running},
            wakes: {...wakes},
            crons: {...crons},
            createdAt: createdAt,
            tasksRead: true,
          );
  }

  static TerminalRec sessionKnown(TerminalRec t, List<String> transcripts) =>
      t.copyWith(
        session: true,
        named: true,
        transcripts: t.listing(transcripts),
      );

  /// It closed, [phase] as hc says, dated by the counter, with its exit
  /// code, when hc tells it, and whether its program ended it itself
  /// ([own]; S213).
  static TerminalRec closed(
    TerminalRec t,
    TerminalPhase phase,
    _Opens opens, {
    int? exitCode,
    bool own = false,
  }) => t.copyWith(
    phase: phase,
    closedSeq: opens.id(),
    closedAt: opens.now,
    exitCode: exitCode,
    ownEnd: own,
    blockedAt: null,
  );

  // A launch's.

  /// hc's answer: its terminal [address] opens, on the session it had as
  /// its move sent it, and waits for its agent's first report: a first
  /// launch, a resume and a fresh start alike (S604).
  static LaunchRec launched(
    LaunchRec launch,
    String address,
    _Opens opens, {
    ({String path, int offset})? resumedAt,
    ({String path, int offset})? cameInAt,
    DateTime? awayFrom,
    bool owesLoop = false,
    bool owesGoal = false,
    bool goalStopped = false,
    EndedWork? owesLine,
    HoldsFrom? holdsFrom,
    bool turnedBefore = false,
    bool loads = false,
    bool blank = false,
  }) {
    opens.open(
      TerminalRec(
        opens.id(),
        address: address,
        label: launch.attempt,
        session: launch.session,
        resumedAt: resumedAt,
        cameInAt: cameInAt,
        awayFrom: awayFrom,
        owesLoop: owesLoop,
        owesGoal: owesGoal,
        goalStopped: goalStopped,
        // Its session takes them from its settings as it starts (S596).
        windows: opens.windows,
        owesLine: owesLine,
        holdsFrom: holdsFrom,
        turnedBefore: turnedBefore,
        loads: loads,
        blank: blank,
      ),
    );
    return launch.copyWith(
      phase: LaunchPhase.launched,
      terminal: address,
      comingIn: null,
      inLine: false,
      at: launch.at ?? opens.now,
      deadline: opens.arm(opens.waits.noStatus, NoStatus(launch.attempt)),
    );
  }

  static LaunchRec refused(LaunchRec it) =>
      it.copyWith(phase: LaunchPhase.refused, deadline: null);

  /// [t]'s session runs with [tokens] for [model] now, as its command's
  /// output told it (S596): its other models' stay as its start took them.
  static TerminalRec windowRead(TerminalRec t, int tokens, {String? model}) =>
      t.copyWith(
        windows: (t.windows ?? const CompactWindows({})).withWindow(
          model,
          tokens,
        ),
      );

  /// Ruddr couldn't run it itself (S385).
  static LaunchRec notRun(LaunchRec it) =>
      it.copyWith(phase: LaunchPhase.notRun, deadline: null);

  /// hc's answer went: it waits for a terminal of its attempt, as long as
  /// any start is given, a move's launch as the first (S763).
  static LaunchRec lost(LaunchRec it, _Opens opens) => it.copyWith(
    phase: LaunchPhase.lost,
    deadline: opens.arm(opens.waits.noTerminal, NoTerminal(it.attempt)),
  );

  static LaunchRec ended(LaunchRec it) =>
      it.copyWith(phase: LaunchPhase.ended, deadline: null);

  /// Its process ended before hc's answer: it ends, its terminal
  /// [address], when known, recorded ended, with its [exitCode] and
  /// whether its program ended it itself ([own]; S213), and the loop it
  /// owed still owed ([owesLoop]; S532), its goal's resume ([owesGoal];
  /// S541), and its line ([owesLine]; S683); one that was to bring a
  /// session in ([loads]; S693) never loaded it.
  static LaunchRec endedOn(
    LaunchRec it,
    String? address,
    _Opens opens, {
    int? exitCode,
    bool own = false,
    bool owesLoop = false,
    bool owesGoal = false,
    bool goalStopped = false,
    EndedWork? owesLine,
    bool loads = false,
    ({String path, int offset})? cameInAt,
    DateTime? awayFrom,
    bool blank = false,
  }) {
    if (address != null) {
      opens.open(
        TerminalRec(
          opens.id(),
          address: address,
          label: it.attempt,
          session: it.session,
          phase: TerminalPhase.ended,
          closedSeq: opens.id(),
          closedAt: opens.now,
          exitCode: exitCode,
          ownEnd: own,
          owesLoop: owesLoop,
          owesGoal: owesGoal,
          goalStopped: goalStopped,
          owesLine: owesLine,
          loads: loads,
          cameInAt: cameInAt,
          awayFrom: awayFrom,
          blank: blank,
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

  static LaunchRec comingIn(
    LaunchRec it,
    ComingIn step, {
    required bool inLine,
  }) => it.copyWith(comingIn: step, inLine: inLine);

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

  static PauseRec pauseStepOver(PauseRec it) => it.copyWith(stepOver: true);

  /// Its turn stopped to compact it, or not, and then it stops with no
  /// compaction (S708); one that had ended by itself wasn't cut.
  static PauseRec turnCut(
    PauseRec it,
    TurnCut cut, {
    required int reports,
  }) => it.copyWith(
    cutting: false,
    cutAt: reports,
    cut: cut.pressed || it.cutAt != null,
    cutCalls: {...it.cutCalls, ...cut.calls},
    compacts: it.step == PauseStep.compaction && !cut.stopped
        ? false
        : it.compacts,
  );

  static CompactionRec skipped(CompactionRec it) =>
      it.goesFirst && !it.asked(CompactionFor.role)
      ? letsGo(it)
      : it.copyWith(phase: CompactionPhase.skipped, deadline: null);

  /// [it], which couldn't go in as its agent came back, lets go of what it
  /// held (S708): its asks but the resume's wait on for their rest, as each
  /// does with no pause or relaunch met, and with none it's over.
  static CompactionRec letsGo(CompactionRec it) {
    final asks = [
      for (final ask in it.asks)
        if (ask.cause != CompactionFor.resume) ask,
    ];
    return asks.isEmpty
        ? it.copyWith(phase: CompactionPhase.skipped, deadline: null)
        : it.copyWith(asks: asks, back: false, deadline: null);
  }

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
