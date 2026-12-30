part of 'agent_machine.dart';

/// The commands' part of a step (A2, 1): the moves you ask, and the ones
/// the server's rules ask. Each reads where the agent stands and is refused
/// there and then if that doesn't allow it, as the drawing says; otherwise
/// it opens or closes records and asks effects.
abstract final class _Commands {
  static Refused? apply(_Step s) => switch (s.move) {
    final Relaunch move => _relaunch(s, move),
    final MoveTo move => _moveTo(s, move),
    final StartMove move => _startMove(s, move),
    final IdleCompact _ => _compact(
      s,
      const CompactionAsk(CompactionFor.idle),
    ),
    final UnitCompact move => _compact(
      s,
      CompactionAsk(CompactionFor.unit, unit: move.unit),
    ),
    final NextTry _ => _nextTry(s),
    final GiveUp move => _giveUp(s, move),
    final NobodyAsked _ => _nobodyAsked(s),
    final Pause move => _pause(
      s,
      move.why,
      now: move.now,
      sessionLeft: move.sessionLeft,
      by: move.by,
      compactsFirst: move.compactsFirst,
    ),
    final CancelPause _ => _cancel(s),
    final Resume move => _resume(s, move),
    final Archive move => _archive(s, move.at ?? s.now),
    final Rerun _ => _rerun(s),
    final Reopen _ => _reopen(s),
    final YourMessage move => _yourMessage(s, move),
    final YourNote move => _yourNote(s, move),
    final TheirMessage move => _theirMessage(s, move),
    final Held move => _held(s, move),
    final HeldAnew move => _heldAnew(s, move),
    final CompactNow move when move.by != Asker.you => _compact(
      s,
      CompactionAsk(CompactionFor.member, focus: move.focus.trim()),
    ),
    final CompactNow _ => _compact(
      s,
      const CompactionAsk(CompactionFor.you),
    ),
    final StartFresh move => _startFresh(s, move),
    final UndoFresh move => _fresh(s, MoveKind.undo, anew: move.anew),
    final Pick move => _pick(s, move),
    final PickAgent move => _pickAgent(s, move),
    final HeldCancelled _ => _heldCancelled(s),
    final DropPick _ => _dropPick(s),
    final DropRelaunch _ => _dropRelaunch(s),
    final Owes move => _owes(s, move),
    final WorkCame _ => _workCame(s),
    final TakeRole move => _takeRole(s, move),
    final Stop _ => _stop(s),
    final Delete _ => _delete(s),
    final LetGo _ => _letGo(s),
    final NotBack _ => _notBack(s),
    final Detach _ => _detach(s),
    final TakeIn move => _takeIn(s, move),
    final other => throw StateError('${other.name} is no command'),
  };

  static Refused? _relaunch(_Step s, Relaunch move) {
    if (s.stand is Paused || s.stand is Ended) {
      return const Refused(
        'it runs nothing now: its next launch is the latest',
      );
    }
    s.record = s.record.copyWith(
      choices: s.record.choices.copyWith(
        relaunch: move.why,
        relaunchWhy: move.cause.why,
      ),
    );
    return null;
  }

  /// What Ruddr has for it, a launch of its own, kept for its next work
  /// (S782): the latest look's word, whole.
  static Refused? _owes(_Step s, Owes move) {
    if (move.launch != null && s.record.liveTerminal == null) {
      return const Refused(
        'it runs nothing now: its next launch is the latest',
      );
    }
    if (s.record.choices.owes == move.launch) {
      return const Refused(
        'it owes that already',
        words: 'It\'s already changing.',
        kind: Refusal.shares,
      );
    }
    s.record = s.record.copyWith(
      choices: s.record.choices.copyWith(owes: move.launch),
    );
    return null;
  }

  /// Work came for it that waits elsewhere (S782): the launch Ruddr has for
  /// it goes first ([_Rules._pending]).
  static Refused? _workCame(_Step s) => _Rules.launchesFirst(s)
      ? null
      : const Refused('nothing goes ahead of its work', kind: Refusal.shares);

  /// A move onto a newer version (S147): asked of a live agent on an older
  /// one; a newer target takes an asked one's place; Update all now makes
  /// an asked one due at its current rest. One under way keeps its
  /// attempt to its outcome.
  static Refused? _moveTo(_Step s, MoveTo move) {
    final live = s.record.liveTerminal;
    if (s.stand is Paused || s.stand is Ended || live == null) {
      return const Refused(
        'it runs nothing now: its next launch is the version installed',
      );
    }
    final running = live.version;
    if (running == null || !olderVersion(running, move.target)) {
      return Refused('it runs ${running ?? 'a version not known'}');
    }
    switch (s.record.openVersionMove) {
      case VersionRec(phase: VersionPhase.launched):
        return const Refused(
          'a move goes on',
          words: 'It\'s already changing.',
          kind: Refusal.shares,
        );
      case final VersionRec asked when asked.target == move.target:
        if (!move.now || asked.now) {
          return const Refused('it is asked', kind: Refusal.shares);
        }
        s.versionMove(asked.copyWith(now: true));
        return null;
      case final VersionRec asked when !olderVersion(asked.target, move.target):
        return Refused('a move to ${asked.target} is asked');
      case final VersionRec asked:
        s.versionMove(asked.copyWith(phase: VersionPhase.cancelled));
      case null:
        break;
    }
    s.versionMove(
      VersionRec(
        s.id(),
        target: move.target,
        foundAt: move.foundAt,
        now: move.now,
      ),
    );
    return null;
  }

  /// The fleet admits version move [StartMove.id] (S147): at its rest, as
  /// a relaunch at rest is, and due, it starts now, its start kept before
  /// its old terminal stops. One whose terminal runs its target already
  /// is over by then ([_Rules._versionMoves]).
  static Refused? _startMove(_Step s, StartMove move) {
    final record = s.record;
    final it = record.openVersionMove;
    if (it == null || it.id != move.id || it.phase != VersionPhase.asked) {
      return const Refused('no such move asked', kind: Refusal.stale);
    }
    final live = record.liveTerminal;
    if (record.admissible?.id != it.id || live == null) {
      return const Refused('it is not due at its rest');
    }
    if (s.world.projectHeld) return const Refused('its project is held');
    s.pass();
    _open(
      s,
      MoveKind.relaunch,
      from: const Running(),
      step: MoveStep.stopping,
      stops: live.address,
    );
    s.versionMove(
      it.copyWith(
        phase: VersionPhase.launched,
        attempt: s.record.attempt,
        startedAt: move.at,
      ),
    );
    s.cause = Cause(Asker.server, 'new CLI ${it.target}');
    s.effect(EndTerminal(live.address));
    return null;
  }

  /// Every compaction's one way in (compaction.md, One path): [ask] joins
  /// the compaction open, keeping its cause and its focus, so one
  /// `/compact` answers them all; else it opens one, owed until its rest,
  /// at work or at rest alike. One a pause or a relaunch meets is kept
  /// through it, and goes first once the agent is back (compaction-path/p4
  /// A). The switch off refuses the idle rule's and a unit's (p3 A), as no
  /// turn since it last compacted does (S695; [_Rules._compactedAlready]),
  /// and a turn typed since its stretch began the idle rule's: its stretch
  /// ended.
  static Refused? _compact(_Step s, CompactionAsk ask) {
    final record = s.record;
    if (!s.world.compacts &&
        (ask.cause == CompactionFor.idle || ask.cause == CompactionFor.unit)) {
      return const Refused('its compaction switch is off');
    }
    // The idle rule waits within its stretch, until the next turn starts
    // (compaction.md, Each compactor): one that started before its mark
    // ended it.
    if (ask.cause == CompactionFor.idle &&
        record.liveTurns.any((it) => it.typed)) {
      return const Refused('its idle stretch ended: a turn started');
    }
    final open = _openCompaction(record);
    // One at rest with no process starts for yours or its coordinator's, which
    // goes in first (S785): its own session, as `/compact` begins no work. A
    // message that moves its chat to another agent leaves it none to compact.
    final starts =
        record.asleep &&
        !record.handsOver &&
        (ask.cause == CompactionFor.you || ask.cause == CompactionFor.member);
    if (starts && s.world.allPaused) return const Refused(_nothingToCompact);
    if (starts && s.world.projectHeld) {
      return const Refused(AgentMachine.heldByRename);
    }
    if (open != null) {
      s.compaction(open.copyWith(asks: [...open.asks, ask]));
      if (starts) resumeFrom(s, s.stand, asItRan: true);
      return null;
    }
    // What its row last read of its context may still be from before its
    // compaction, or from the session before a fresh one (S695).
    if ((ask.cause == CompactionFor.idle || ask.cause == CompactionFor.unit) &&
        _Rules._compactedAlready(s)) {
      return const Refused('it had no turn since it last compacted');
    }
    final live = record.liveTerminal;
    void owe({String? terminal, bool back = false}) {
      // One a pause or a move meets takes its attempt: it passes none of
      // theirs.
      final attempt = back ? record.attempt : s.pass();
      s.compaction(
        CompactionRec(
          s.id(),
          attempt: attempt,
          asks: [ask],
          terminal: terminal,
          back: back,
        ),
      );
    }

    switch (s.stand) {
      case Running() when live != null:
        owe(terminal: live.address);
        return null;
      // Kept through the pause, as through a relaunch: the pause's own
      // compaction takes it, or it goes first once the agent is back.
      case Pausing() when live != null:
        owe(terminal: live.address, back: true);
        return null;
      case Moving(kind: MoveKind.relaunch):
        owe(back: true);
        return null;
      // On its way up from its rest with no process already (S785), until it
      // first reports on its new terminal, which takes its pause away.
      case Moving(kind: MoveKind.resume) when record.donePause?.rests ?? false:
        owe(back: true);
        return null;
      case Pausing() || Moving():
        return const Refused('it moves: nothing runs to compact');
      case final Paused paused when starts:
        owe(back: true);
        resumeFrom(s, paused, asItRan: true);
        return null;
      default:
        return const Refused(_nothingToCompact);
    }
  }

  static const _nothingToCompact = 'no agent is running to compact';

  /// The compaction [record] has open that an ask joins: on its live
  /// terminal, or kept through a pause or a relaunch with none yet.
  static CompactionRec? _openCompaction(AgentRecord record) {
    final live = record.liveTerminal;
    return record.compactions
        .where(
          (it) =>
              it.open &&
              (it.terminal == null ||
                  (live != null && it.terminal == live.address)),
        )
        .lastOrNull;
  }

  static Refused? _nextTry(_Step s) => switch (s.stand) {
    Interrupted() => _try(s, restart: (s.move as NextTry).restart),
    // At work again on its own, as hc said, with no turn's end to close
    // its interruption: tried once it rests, as before (S146).
    Running() when s.record.openInterruption != null => _try(
      s,
      restart: (s.move as NextTry).restart,
    ),
    // Paused by a restart with what was under way kept (S233): its try
    // resumes it from that pause, on its session.
    Paused() when _goesOnFromPause(s.record) => _tryFromPause(s),
    Moving(kind: MoveKind.tryAgain) => const Refused(
      'its try goes on',
      kind: Refusal.shares,
    ),
    Stopped(why: StopWhy.gaveUp) => const Refused('it waits for you'),
    _ => const Refused('not interrupted'),
  };

  /// Whether [record], paused, keeps an interruption open: only a
  /// restart's pause does, its agent's turn or its interruption under way
  /// as hc lost its terminal (S233; startup/p2 A). One that waits for you
  /// waits still, and so does one Pause all holds, for Resume all (S696).
  static bool _goesOnFromPause(AgentRecord record) =>
      !record.archived &&
      !record.heldByAll &&
      record.openInterruption?.phase == InterruptionPhase.trying;

  /// The refusal of what isn't your word while Pause all holds it.
  static const heldByAll = 'Pause all holds it: it waits for Resume all';

  /// An interruption's try: "Continue where you stopped." typed into its
  /// live session once its turn has ended and nothing waits; else, its
  /// terminal gone, a relaunch on its session. With [restart] (S204), a
  /// live one's terminal ends first, as a relaunch's does, and its session
  /// comes back on a new process, the note typed once it's in.
  static Refused? _try(_Step s, {bool restart = false}) {
    final record = s.record;
    final from = s.stand;
    if (record.liveTerminal case final live?) {
      // It goes ahead of what a compaction holds (S165, as before).
      final held = record.holdingCompaction != null ? 0 : record.heldNow;
      // A restart ends a process its limit's own question may hold, which
      // goes with it, and so does Claude's queue, which the question holds
      // too: what it held waits on the server with the rest, and all of it
      // goes in once its note did (S204). Its turn's end alone decides: a
      // turn ask hc took waits for its own turn no longer (S207).
      final ready = restart
          ? live.status != AgentState.working &&
                !record.liveAsks.any(
                  (it) => it.isTurn && it.phase == AskPhase.asked,
                ) &&
                !record.liveTurns.any((it) => it.typed)
          : record.settledWith(held: held, failed: true);
      if (!ready) {
        return const Refused('its turn goes on: the try waits for its end');
      }
      if (restart) {
        if (s.world.projectHeld) {
          return const Refused(AgentMachine.heldByRename);
        }
        s.pass();
        _open(
          s,
          MoveKind.tryAgain,
          from: from,
          step: MoveStep.stopping,
          stops: live.address,
        );
        s.effect(EndTerminal(live.address));
        return null;
      }
      final attempt = s.pass();
      _open(s, MoveKind.tryAgain, from: from, step: MoveStep.typing);
      typeIn(s, live.address, Typing.resumeNote, attempt: attempt);
      return null;
    }
    if (s.world.projectHeld) return const Refused(AgentMachine.heldByRename);
    s.pass();
    _open(s, MoveKind.tryAgain, from: from, step: MoveStep.launching);
    launch(s);
    return null;
  }

  /// Its interruption, of a turn nobody asked for, goes (S782): never while
  /// a try of it is under way, whose turn tells what becomes of it.
  static Refused? _nobodyAsked(_Step s) {
    if (s.record.openInterruption == null ||
        s.record.openMove?.kind == MoveKind.tryAgain) {
      return const Refused('not interrupted');
    }
    s.closeInterruption();
    return null;
  }

  static Refused? _giveUp(_Step s, GiveUp move) {
    final open = s.record.openInterruption;
    final stand = s.stand;
    if (open == null ||
        (stand is! Interrupted &&
            stand is! Running &&
            !(stand is Paused && _goesOnFromPause(s.record)))) {
      return const Refused('not interrupted');
    }
    s.interruption(
      open.copyWith(
        phase: InterruptionPhase.waiting,
        interruption: open.interruption.copyWith(
          waitsForYouSince: move.at ?? s.now,
        ),
      ),
    );
    return null;
  }

  // Yours.

  static Refused? _pause(
    _Step s,
    PauseCause why, {
    bool now = false,
    Duration? sessionLeft,
    DateTime? by,
    bool compactsFirst = false,
  }) {
    final record = s.record;
    final stand = s.stand;
    if (stand is Pausing) {
      final met = record.openPause!;
      // Pause now ends the wait of one that compacts first (S708): within a
      // minute of it, however long that pause has gone on.
      final hurries =
          why == PauseCause.pauseAll &&
          now &&
          by != null &&
          met.compactsFirst &&
          met.hurriedAt == null;
      // Pause all's minute is every agent's (S699): one whose pause under
      // way has none, as a rename's or an archive's, or a later one's, stops
      // by it too.
      final sooner =
          why == PauseCause.pauseAll &&
          by != null &&
          (met.by == null || by.isBefore(met.by!));
      if (sooner || hurries) s.pause(met.copyWith(by: by));
      final open = s.record.openPause!;
      if (open.onItsWay && !open.marked) {
        // One reopened on its way, to come back once it stopped, is held.
        final holds =
            why == PauseCause.pauseAll && open.goal == PauseGoal.resume;
        if (holds) {
          s.pause(
            open.copyWith(
              cause: PauseCause.pauseAll,
              goal: PauseGoal.paused,
              letGo: false,
              compactsFirst: compactsFirst,
            ),
          );
        }
        if (hurries) {
          s.pause(s.record.openPause!.copyWith(hurriedAt: 0));
        }
        if (sooner || hurries || holds) return null;
        return const Refused(
          'it stops as it\'s up',
          words: 'It\'s stopping already.',
          kind: Refusal.shares,
        );
      }
      // Pause all takes the hold of a pause under way to Paused, as its row
      // had it (S95): Resume all resumes it. So it does of one that was to
      // resume after its stop, and of a rename's once that's done, which
      // would bring it back (S696). The archive's keeps its own.
      final renames = open.cause == PauseCause.rename;
      final holds =
          why == PauseCause.pauseAll &&
          (open.goal == PauseGoal.resume ||
              (open.goal == PauseGoal.paused &&
                  open.cause != PauseCause.pauseAll &&
                  !open.thenAll));
      if (holds) {
        s.pause(
          renames
              ? open.copyWith(thenAll: true)
              : open.copyWith(
                  cause: PauseCause.pauseAll,
                  goal: PauseGoal.paused,
                  letGo: false,
                  compactsFirst: compactsFirst,
                ),
        );
      }
      if (!now) {
        return holds || sooner
            ? null
            : const Refused('a pause goes on already', kind: Refusal.shares);
      }
      _hurry(s, s.record.openPause!);
      return null;
    }
    if (why == PauseCause.weekly && record.phase != AgentPhase.resting) {
      return const Refused('its turn goes on: the weekly pause leaves it');
    }
    if (why == PauseCause.rename && record.phase == AgentPhase.blocked) {
      return const Refused('it waits on you: answer it before the rename');
    }
    final live = record.liveTerminal;
    // Stopped as Stop stops one, its pause having found no session: it
    // ends, with nothing to pause on.
    if (record.pauses.lastOrNull case PauseRec(
      phase: PausePhase.ended,
      step: PauseStep.stop,
    ) when live != null) {
      return const Refused(
        'it ends: it reported no session to pause on',
        words: 'It ended before it could pause.',
      );
    }
    if (why == PauseCause.pauseAll &&
        _holdsBack(s, by: by, compactsFirst: compactsFirst)) {
      return null;
    }
    switch (stand) {
      case Starting() when live == null:
        return const Refused('no agent running to pause yet');
      case Starting() || Running() || Compacting() || Stopped() || Interrupted()
          when live != null:
        _pausing(
          s,
          why,
          now: now,
          sessionLeft: sessionLeft,
          by: by,
          compactsFirst: compactsFirst,
        );
        return null;
      case Interrupted() || Stopped():
        // Its terminal went: there's nothing to stop.
        s.closeInterruption();
        s.pause(
          PauseRec(
            s.id(),
            attempt: record.attempt,
            cause: why,
            goal: PauseGoal.paused,
            phase: PausePhase.done,
            compactsFirst: compactsFirst,
          ),
        );
        return null;
      case Starting() || Running() || Compacting():
        return const Refused('no agent running to pause');
      case Moving(step: MoveStep.joining || MoveStep.typing):
        // It takes over from the move.
        s.moveRec(record.openMove!.copyWith(phase: MovePhase.over));
        _pausing(
          s,
          why,
          now: now,
          sessionLeft: sessionLeft,
          by: by,
          compactsFirst: compactsFirst,
        );
        return null;
      case Moving():
        return const Refused(
          'on its way: no process of it runs yet',
          words: 'Its agent is starting. Pause it once it\'s ready.',
        );
      // At rest with no process (S783), it's paused as you asked, until you
      // resume it.
      case Paused() when record.asleep && why == PauseCause.you:
        s.record = record.copyWith(pausedAt: s.now);
        s.pause(
          PauseRec(
            s.id(),
            attempt: record.attempt,
            cause: why,
            goal: PauseGoal.paused,
            phase: PausePhase.done,
          ),
        );
        return null;
      case Paused():
        return const Refused('paused already', kind: Refusal.shares);
      case Ended():
        return const Refused('no agent running to pause');
      case Pausing():
        return null;
    }
  }

  /// Pause all's hold on one with no agent at rest or at work to stop
  /// (S696; §21), which it takes all the same, as nobody runs under it:
  ///
  /// - one on its way, its launch out or its terminal not heard of yet,
  ///   stops as it's up ([_Rules._up]), what it was typed or on its way for
  ///   waiting for its resume;
  /// - one whose terminal ends for a move stays down once it has;
  /// - one that comes back by itself, as by a restart's try, is held as it
  ///   is, and so is a session coming in, where it waits to, or for its turn
  ///   to load (S944).
  ///
  /// False for any other, which pauses as ever.
  static bool _holdsBack(
    _Step s, {
    DateTime? by,
    bool compactsFirst = false,
  }) {
    final record = s.record;
    void onItsWay({PauseStep step = PauseStep.turnEnd}) => s.pause(
      PauseRec(
        s.id(),
        attempt: record.attempt,
        cause: PauseCause.pauseAll,
        goal: PauseGoal.paused,
        step: step,
        at: s.now,
        by: by,
        onItsWay: true,
        compactsFirst: compactsFirst,
      ),
    );
    switch (s.stand) {
      case Paused() || Interrupted() || Stopped() when record.comesBack:
        holdForAll(s, compactsFirst: compactsFirst);
      case Starting(comingIn: final wait?)
          when (wait != ComingIn.loading || record.starting!.inLine) &&
              record.liveTerminal == null:
        holdForAll(s, compactsFirst: compactsFirst);
      case Starting():
        onItsWay();
      case Moving(step: MoveStep.stopping):
        moveWaits(s, record.openMove!);
        onItsWay(step: PauseStep.stop);
      case Moving(step: MoveStep.launching || MoveStep.joining):
        onItsWay();
      default:
        return false;
    }
    return true;
  }

  /// Holds one with nothing of it up for Pause all (S696), paused as it is,
  /// an ended one's end its pause, until its resume: its interruption, its
  /// choices and what's held for it stay.
  static void holdForAll(_Step s, {bool compactsFirst = false}) {
    s.pause(
      PauseRec(
        s.id(),
        attempt: s.record.attempt,
        cause: PauseCause.pauseAll,
        goal: PauseGoal.paused,
        step: PauseStep.stop,
        phase: PausePhase.done,
        // The end of its terminal that the pause before it took stays taken
        // (S763): untaken, it would close its interruption.
        took: s.record.donePause?.took,
        // That end isn't this one's: what it holds was to come back, so
        // Resume all starts it, at rest or not (S783).
        onItsWay: true,
        compactsFirst: compactsFirst,
      ),
    );
    s.record = s.record.copyWith(
      endedAt: null,
      pausedAt: s.record.pausedAt ?? s.now,
    );
  }

  /// [move] is over, Pause all holding its agent (S696): a fresh start it
  /// was for waits for its resume. Any other's next launch is what it moved
  /// to: the version installed, its pick, its role, its login, and its next
  /// agent, still picked until that one launches.
  static void moveWaits(_Step s, MoveRec move) {
    s.moveRec(move.copyWith(phase: MovePhase.over));
    if (move.kind != MoveKind.fresh) return;
    s.record = s.record.copyWith(
      choices: s.record.choices.copyWith(fresh: true),
    );
  }

  /// A pause opens, and waits for its turn's end. The pause takes its
  /// interruption, as a rule, and any that opens under it. One of a start
  /// that told nothing, or asks something, has no turn to wait for (S604,
  /// S677): its terminal ends at once, and with no session to come back on,
  /// it is Ended. One bringing a session in has that one (S693).
  static void _pausing(
    _Step s,
    PauseCause why, {
    required bool now,
    Duration? sessionLeft,
    DateTime? by,
    bool compactsFirst = false,
  }) {
    final live = s.record.liveTerminal!;
    final terminal = live.address;
    final silent =
        s.record.silentMove != null || (live.loading && s.stand is Stopped);
    final attempt = s.pass();
    final session = s.record.hasSession;
    final left = sessionLeft ?? s.world.waits.noSession;
    s.pause(
      PauseRec(
        s.id(),
        attempt: attempt,
        cause: why,
        goal: why == PauseCause.archive ? PauseGoal.archived : PauseGoal.paused,
        phase: silent && !session ? PausePhase.ended : PausePhase.open,
        hurriedAt: now ? live.reports : null,
        goalGoing: now && s.world.goalGoing,
        at: s.now,
        pulledIn: s.place(),
        by: by,
        // One at rest compacts as it next starts, if it should (S783).
        compactsFirst: compactsFirst && !s.record.restsNow,
        // Until its agent names its session, a resume's too, as before.
        deadline: s.record.liveTerminal!.named || silent
            ? null
            : s.arm(left.isNegative ? Duration.zero : left, NoSession(attempt)),
      ),
    );
    if (silent) {
      if (session) mark(s, s.record.openPause!);
    } else if (now) {
      // A compaction under way ends with it, its context as it was (S708),
      // and one that waits on you stops as it stands (S751).
      if (s.record.compactsAtRest || standsOnYou(live)) {
        mark(s, s.record.openPause!);
      } else {
        s.effect(Interrupt(terminal));
      }
    }
  }

  /// Pause now on a pause under way. A compaction under way ends with its
  /// terminal, its context as it was (S708): an interrupt would leave it
  /// reading as done. One that waits on you stops as it stands (S751).
  static void _hurry(_Step s, PauseRec pause) {
    final live = s.record.liveTerminal!;
    final hurried = pause.copyWith(
      hurriedAt: live.reports,
      goalGoing: pause.goalGoing || s.world.goalGoing,
    );
    switch (pause.step) {
      case PauseStep.turnEnd
          when !s.record.compactsAtRest && !standsOnYou(live):
        s.pause(hurried);
        s.effect(Interrupt(live.address));
      case PauseStep.turnEnd || PauseStep.compaction:
        mark(s, hurried);
      case PauseStep.stop:
        if (pause.compactsFirst) s.pause(hurried);
    }
  }

  /// Whether [live]'s agent waits on you, as on your Allow?, on a session it
  /// comes back to: its turn has nothing to interrupt, so Pause now stops it
  /// there, and it asks again as it's back (S751; S744).
  static bool standsOnYou(TerminalRec live) => live.blockedOnYou && live.named;

  /// Its mark: nothing more is typed, its terminal ends, cutting the turn
  /// under way, if any: the one it was pulled in, at its step's end or its
  /// minute (S699), or one that began since (S685; [PauseRec.cuts]). One
  /// stopped as it's up began none ([PauseRec.onItsWay]), and one it stopped
  /// before a compaction stays cut (S708; [PauseRec.cut]).
  static void mark(_Step s, PauseRec pause) {
    final record = s.record;
    s.pause(
      pause.copyWith(
        step: PauseStep.stop,
        compacts: null,
        cuts: pause.cut || cutsTurn(record, pause),
      ),
    );
    s.effect(EndTerminal(s.record.liveTerminal!.address));
  }

  /// Whether the end of [record]'s terminal cuts a turn of its agent for
  /// [pause] now ([mark]): Pause now's too, where that turn waits on you.
  static bool cutsTurn(AgentRecord record, PauseRec pause) =>
      (pause.turnOver ||
          (pause.by != null && !pause.onItsWay) ||
          (pause.hurriedAt != null &&
              (record.liveTerminal?.blockedOnYou ?? false))) &&
      !record.turnOver;

  static Refused? _cancel(_Step s) {
    final pause = s.record.openPause;
    if (pause == null) return const Refused('no pause to cancel');
    if (pause.cause == PauseCause.rename) {
      return const Refused(
        'the rename pauses it: it resumes once its folder moved',
      );
    }
    if (pause.goal == PauseGoal.archived) {
      return const Refused('archived: Reopen brings it back');
    }
    _unpause(s, pause);
    return null;
  }

  /// Cancel, Resume or Reopen during a pause: back where it was before its
  /// mark, one on its way going on; after it, a resume after the stop (rule
  /// 4). One whose turn it stopped to compact it (S708) stops at once and
  /// comes back so too, told to go on: that turn doesn't by itself.
  static void _unpause(_Step s, PauseRec pause) {
    if (pause.marked) {
      s.pause(pause.copyWith(goal: PauseGoal.resume));
    } else if (pause.cut) {
      mark(s, pause.copyWith(goal: PauseGoal.resume));
    } else {
      s.pause(pause.copyWith(phase: PausePhase.cancelled, deadline: null));
    }
  }

  static Refused? _resume(_Step s, Resume move) {
    final record = s.record;
    final stand = s.stand;
    final why = move.why;
    // A unit's wakes a paused member as another agent's message does, and
    // nothing else: one pausing waits for its pause, an ended one for you
    // (S344, §21).
    if (why == ResumeCause.unit) {
      if (stand case final Paused paused when _theirsWake(s, paused)) {
        resumeFrom(s, paused);
        return null;
      }
      // One at rest with no process waits for its Resume all (S783).
      if (record.asleep && s.world.allPaused) {
        holdForAll(s);
        return null;
      }
      return const Refused(
        'a unit wakes only what another agent\'s message would',
      );
    }
    // Work that came for one at rest with no process starts it (S783); while
    // Pause all stands it's held, for its Resume all.
    if (why == ResumeCause.work) {
      if (!record.asleep) return const Refused('it isn\'t at rest, asleep');
      if (s.world.projectHeld) return const Refused(AgentMachine.heldByRename);
      s.world.allPaused ? holdForAll(s) : resumeFrom(s, stand);
      return null;
    }
    // A routine's run ends Ruddr's own pause alone (S682): yours holds it,
    // your coordinator's and Pause all's among it, and so does what brings
    // the chat back by itself, a rename and an interruption's try.
    if (why == ResumeCause.routine) {
      if (stand case final Paused paused when _routineWakes(s, paused)) {
        resumeFrom(s, paused);
        return null;
      }
      return const Refused('its pause isn\'t Ruddr\'s: its routine waits');
    }
    switch (stand) {
      case Paused(:final cause):
        if (record.archived) {
          return const Refused('archived: Reopen brings it back');
        }
        if (why == ResumeCause.all && cause != PauseCause.pauseAll) {
          return const Refused('not paused by Pause all: Resume all leaves it');
        }
        // Ruddr's own, a rename's, a restart's or a failed move's, brings
        // none back while Pause all stands: Resume all does (S696).
        if (!why.isYours) {
          if (record.heldByAll) return const Refused(heldByAll);
          if (s.world.allPaused) {
            holdForAll(s);
            return null;
          }
        }
        if (s.world.projectHeld && why != ResumeCause.rename) {
          return const Refused(AgentMachine.heldByRename);
        }
        // Yours, of one a restart paused with what was under way kept, is
        // its try now, as for an interrupted one, or one that waits for you
        // (S233); and so is Resume all's, of one it held with its try to
        // come (S696).
        if (why.isYours && record.openInterruption != null) {
          return _tryFromPause(s);
        }
        // Resume all lets go of Pause all's hold as it's pulled (S161, as
        // before): refused, it stays paused as yours, held no longer.
        resumeFrom(
          s,
          why == ResumeCause.all ? const Paused(PauseCause.you) : stand,
        );
        return null;
      case Interrupted() || Stopped(why: StopWhy.gaveUp):
        return _try(s);
      case Stopped() when record.liveTerminal?.mute ?? false:
        if (s.world.projectHeld) {
          return const Refused(AgentMachine.heldByRename);
        }
        startMuteAgain(s, mutes: 1);
        return null;
      case Stopped():
        return switch (record.silentMove) {
          final move? => _startAgain(s, move),
          null => _resumeStopped(s),
        };
      case final Moving moving:
        if (moving.lost && moving.step == MoveStep.launching) {
          // A second resume shares the first, as its replay.
          s.effect(Replay(record.attempt));
          return null;
        }
        return const Refused(
          'it moves already',
          words: 'It\'s already changing.',
          kind: Refusal.shares,
        );
      case Pausing():
        final pause = record.openPause!;
        if (pause.cause == PauseCause.rename) {
          // Resume all lets go of it: the rename brings it back (S696).
          if (why == ResumeCause.all && pause.thenAll) {
            s.pause(pause.copyWith(thenAll: false));
            return null;
          }
          return const Refused(AgentMachine.heldByRename);
        }
        if (pause.goal == PauseGoal.archived) {
          return const Refused('archived: Reopen brings it back');
        }
        // Ruddr's own calls no Pause all off (S696).
        if (!why.isYours && pause.cause == PauseCause.pauseAll) {
          return const Refused(heldByAll);
        }
        // Past its mark with nothing under way, it stays down (S783); and so
        // may one whose turn its mark cut, which its transcript tells once its
        // terminal has gone (S852; [_Rules._pauseEnds]).
        if (why == ResumeCause.all &&
            pause.marked &&
            (s.nothingToResume || pause.cutByItsEnd)) {
          s.pause(pause.copyWith(goal: PauseGoal.resume, letGo: true));
          return null;
        }
        _unpause(s, pause);
        return null;
      case Ended():
        // An exit's stop resumes on its session (unbuilt/p1 (4)).
        if (record.archived) {
          return const Refused('archived: Reopen brings it back');
        }
        if (!record.hasSession) {
          return const Refused(
            'ended with no session to resume',
            words: 'There is nothing to resume. Start fresh.',
          );
        }
        // Ruddr's own waits for Resume all here too (S696).
        if (!why.isYours && s.world.allPaused) {
          holdForAll(s);
          return null;
        }
        if (s.world.projectHeld) {
          return const Refused(AgentMachine.heldByRename);
        }
        resumeFrom(s, stand);
        return null;
      case Starting() || Running() || Compacting():
        return const Refused('it runs', kind: Refusal.shares);
    }
  }

  /// The try of one paused with its interruption open: from the restart's
  /// pause it had, Pause all's hold on it let go (S696).
  static Refused? _tryFromPause(_Step s) {
    if (s.record.donePause case final held?
        when held.cause == PauseCause.pauseAll) {
      s.pause(held.copyWith(cause: PauseCause.server));
    }
    return _try(s);
  }

  /// Brings back one whose pause ended to resume (rule 4), from [from]: its
  /// try where Pause all held one to come (S696).
  static void resumeAfterPause(_Step s, AgentStand from) {
    if (s.record.openInterruption != null) {
      _tryFromPause(s);
    } else {
      resumeFrom(s, from);
    }
  }

  /// Resume of an error's stop, or of no status's (unbuilt/p1 (4)): on its
  /// session, as a paused agent resumes, its terminal ended first.
  static Refused? _resumeStopped(_Step s) {
    final record = s.record;
    if (!record.hasSession) {
      return const Refused(
        'stopped with no session to resume',
        words: 'There is nothing to resume. Start fresh.',
      );
    }
    if (s.world.projectHeld) return const Refused(AgentMachine.heldByRename);
    if (record.liveTerminal case final live?) {
      final from = s.stand;
      s.pass();
      _open(
        s,
        MoveKind.resume,
        from: from,
        step: MoveStep.stopping,
        stops: live.address,
      );
      s.effect(EndTerminal(live.address));
    } else {
      resumeFrom(s, s.stand);
    }
    return null;
  }

  /// Resume of [move], whose agent reported nothing (S604): the same move
  /// again, with what it took, its terminal ended first.
  static Refused? _startAgain(_Step s, MoveRec move) {
    if (s.world.projectHeld) return const Refused(AgentMachine.heldByRename);
    final terminal = s.record.liveTerminal!.address;
    s.pass();
    _open(
      s,
      move.kind,
      from: move.from,
      step: MoveStep.stopping,
      stops: terminal,
      anew: move.anew,
    );
    s.effect(EndTerminal(terminal));
    return null;
  }

  /// Runs the start of its live agent, found mute, again (S763;
  /// [TerminalRec.mute]), its terminal ended first: its move's on the same
  /// attempt, with what it took, or a first launch's, as a relaunch; on the
  /// session it had, or a new one where it took nothing
  /// ([AgentRecord.beganNothing]). What waits for it goes in once its next
  /// agent is ready. [mutes] counts the start's mute agents, this one too.
  static void startMuteAgain(_Step s, {required int mutes}) {
    final live = s.record.liveTerminal!;
    final anew = s.record.beganNothing;
    for (final it in s.record.launches.toList()) {
      if (it.terminal == live.address) {
        s.launch(it.copyWith(phase: LaunchPhase.ended, deadline: null));
      }
    }
    if (s.record.openMove case final move?) {
      s.moveRec(
        move.copyWith(
          step: MoveStep.stopping,
          stops: live.address,
          anew: anew,
          mutes: mutes,
        ),
      );
    } else {
      s.pass();
      _open(
        s,
        MoveKind.relaunch,
        from: const Running(),
        step: MoveStep.stopping,
        stops: live.address,
        anew: anew,
        mutes: mutes,
      );
    }
    s.effect(EndTerminal(live.address));
  }

  /// A resume: it launches on its session, its pending pick and role with
  /// it. A fresh start it owes goes with it too, and its tab's latest model,
  /// but not where it comes back for a `/compact` ([asItRan]; S785), which
  /// begins no work: they wait for some.
  static void resumeFrom(
    _Step s,
    AgentStand from, {
    Cause? cause,
    bool asItRan = false,
  }) {
    // A session coming in, held where it waited, waits there again, its
    // first launch to come (S696).
    if (s.record.starting case final first?) {
      s.dropPauses();
      s.record = s.record.copyWith(pausedAt: null);
      s.effect(Launch(first.attempt, LaunchKind.first));
      return;
    }
    // A role's fresh start owed for its skills goes with this launch where
    // work brings it back, a message, a unit or a routine's run: a Resume of
    // yours alone, or your `/compact`, goes on in its session, and owes it on
    // (SPEC §21). Nor does it ever go over what its session goes on with: a
    // turn cut short, or commands its terminal's end stopped (S782).
    final fresh =
        s.record.choices.fresh ||
        (s.record.choices.owes == OwedLaunch.fresh &&
            (s.record.workHeld || s.move.bringsWork) &&
            s.record.openInterruption == null &&
            _Reports.endedBefore(s.record) == null);
    // What a restart's pause kept and waits for you is yours now, as you
    // came (S233).
    if (s.record.openInterruption?.phase == InterruptionPhase.waiting) {
      s.closeInterruption();
    }
    // A message came for another agent while it slept: that one comes
    // instead (S650).
    if (s.record.choices.handover && s.record.choices.next != null) {
      handOver(s);
      return;
    }
    s.pass();
    // Its role's fresh start still owed, as one hc refused: it comes back
    // fresh (S125).
    _open(
      s,
      fresh && !asItRan ? MoveKind.fresh : MoveKind.resume,
      from: from,
      step: MoveStep.launching,
      asItRan: asItRan,
    );
    if (cause != null) s.cause = cause;
    launch(s);
  }

  /// Opens a move at [step], from [from]: a handover [after] one it calls
  /// off (S746) leaves the agent that one left.
  static void _open(
    _Step s,
    MoveKind kind, {
    required AgentStand from,
    required MoveStep step,
    String? stops,
    RunsOn? pick,
    NextChoice? next,
    InterruptionRec? heldBy,
    bool anew = false,
    int mutes = 0,
    MoveRec? after,
    bool asItRan = false,
  }) => s.moveRec(
    MoveRec(
      s.id(),
      attempt: s.record.attempt,
      letGo: s.record.donePause?.letGo ?? false,
      kind: kind,
      from: from,
      step: step,
      stops: stops,
      pick: pick,
      next: next,
      left: after != null
          ? after.left
          : next == null
          ? null
          : s.record.kind,
      leftOn: after != null
          ? after.leftOn
          : next == null
          ? null
          : s.record.latestTerminal?.id,
      heldBy: heldBy,
      awaitsFirst: next != null,
      anew: anew,
      mutes: mutes,
      asItRan: asItRan,
    ),
  );

  /// The launch of the move under way: it takes the pending pick and role
  /// out of what waits, into the move, or launches again with what it took
  /// before. A choice made while it moves waits for after the move. A
  /// Codex agent given a role owes its compaction for it.
  static void launch(_Step s) {
    final move = s.record.openMove!;
    final kind = move.launchKind;
    if (move.next case final next? when kind == LaunchKind.handover) {
      // The agent it goes to was picked in place of another, or is the one
      // it was leaving, picked again (S746): the chat is that one's first.
      final back = next.kind == move.left;
      if (back || s.record.endsNext) _Rules.calledOff(s, move, next);
      if (!back) _launchNext(s, move, next);
      return;
    }
    final choices = s.record.choices;
    final pick = move.pick ?? s.record.pending.pick;
    final role = move.role ?? choices.role;
    s.effect(
      Launch(
        move.attempt,
        kind,
        pick: pick,
        role: role,
        begins: move.anew,
        asItRan: move.asItRan,
      ),
    );
    s.moveRec(move.copyWith(pick: pick, role: role, step: MoveStep.launching));
    s.launch(
      LaunchRec(
        s.id(),
        attempt: move.attempt,
        kind: kind,
        at: s.now,
        session: switch (kind) {
          LaunchKind.fresh => false,
          // Undo resumes the session Start fresh kept, which had one,
          // whatever its fresh agent named (S314), or begins its own where
          // that one kept none ([MoveRec.anew]).
          LaunchKind.undo => !move.anew,
          LaunchKind.first ||
          LaunchKind.resume => s.record.hasSession && !move.anew,
          // A handover's is its own ([_launchNext]).
          LaunchKind.handover => false,
        },
      ),
    );
    s.record = s.record.copyWith(
      choices: choices.copyWith(
        pick: move.pick == null ? null : choices.pick,
        pickWaitsOn: move.pick == null ? null : choices.pickWaitsOn,
        role: move.role == null ? null : choices.role,
        relaunch: null,
        relaunchWhy: null,
        // Its role's fresh start is owed until its new agent is in, as
        // yours is (S125): any other launch leaves it its session. One that
        // brings it back as it ran takes nothing it's owed (S785).
        owes: choices.owes == OwedLaunch.fresh || move.asItRan
            ? choices.owes
            : null,
      ),
    );
    if (role != null &&
        (programOf(s.record.kind)?.compactsForNewRole ?? false) &&
        !s.record.pending.compactForRole) {
      // One kept through the relaunch takes its ask: one `/compact`
      // answers both, once its new agent is in.
      final kept = s.record.compactions
          .where((it) => it.open && it.terminal == null)
          .lastOrNull;
      s.compaction(
        kept == null
            ? CompactionRec(
                s.id(),
                attempt: move.attempt,
                asks: const [CompactionAsk(CompactionFor.role)],
                // Its row says it owes it from its launch on (S133).
                owedAt: s.now,
              )
            : kept.copyWith(
                asks: [...kept.asks, const CompactionAsk(CompactionFor.role)],
              ),
      );
    }
  }

  static Refused? _archive(_Step s, DateTime at) {
    final record = s.record;
    if (record.archived) {
      return const Refused('archived already', kind: Refusal.shares);
    }
    switch (s.stand) {
      case Starting() || Moving():
        return const Refused(
          'on its way: archive it once it stands',
          words: 'Its agent is starting. Archive it once it\'s ready.',
        );
      case Pausing():
        s.record = record.copyWith(archivedAt: at);
        s.pause(record.openPause!.copyWith(goal: PauseGoal.archived));
        return null;
      case Paused() || Ended():
        s.record = record.copyWith(archivedAt: at);
        // What a restart's pause kept goes with the archive (S233), and
        // what its terminal ended (S683).
        s.closeInterruption();
        _Rules.dropLeft(s);
        return null;
      default:
        s.record = record.copyWith(archivedAt: at);
        return _pause(s, PauseCause.archive);
    }
  }

  /// A stuck first launch, brought in again, or sent again (S629): one
  /// whose answer was lost, that a restart found hc never took, that hc
  /// refused, or that Ruddr couldn't run, runs again, Starting, its
  /// terminal awaited as before its wait ran out.
  static Refused? _rerun(_Step s) {
    final record = s.record;
    final first = record.launches.where((it) => it.first).lastOrNull;
    final neverRan = switch (first?.phase) {
      LaunchPhase.lost || LaunchPhase.sent => first!.over,
      LaunchPhase.refused || LaunchPhase.notRun => true,
      _ => false,
    };
    if (s.stand is! Ended || !neverRan || first!.attempt != record.attempt) {
      return const Refused(
        'its launch isn\'t stuck',
        words: 'Its agent is starting. Give it a moment.',
      );
    }
    if (s.world.projectHeld) return const Refused(AgentMachine.heldByRename);
    s.launch(first.copyWith(phase: LaunchPhase.sent, over: false));
    s.record = s.record.copyWith(endedAt: null);
    return null;
  }

  static Refused? _reopen(_Step s) {
    final record = s.record;
    if (!record.archived) return const Refused('not archived');
    final held = s.overtaken && s.world.allPaused;
    switch (s.stand) {
      case final Paused paused:
        if (s.world.projectHeld) {
          return const Refused(AgentMachine.heldByRename);
        }
        s.record = record.copyWith(archivedAt: null);
        // One archived by a server from before S683 kept what its terminal
        // ended: Reopen tells it of nothing, as ever (S685).
        _Rules.dropLeft(s);
        // Pulled since, it's Pause all's as it's reopened, for its Resume
        // all (S776).
        held ? holdForAll(s) : resumeFrom(s, paused);
      // Its archive's pause goes on, and it resumes once paused, as
      // before (S168, archive_test).
      case Pausing():
        s.record = record.copyWith(archivedAt: null);
        s.pause(
          held
              ? record.openPause!.copyWith(
                  cause: PauseCause.pauseAll,
                  goal: PauseGoal.paused,
                )
              : record.openPause!.copyWith(goal: PauseGoal.resume),
        );
      default:
        s.record = record.copyWith(archivedAt: null);
    }
    return null;
  }

  static Refused? _yourMessage(_Step s, YourMessage move) {
    if (_handsOver(s, move.handsOver)) return _handOverFor(s, move);
    final record = s.record;
    final live = record.liveTerminal;
    switch (s.stand) {
      case Compacting(holds: true):
        // The role's compaction is its move's last step: it waits, as
        // during the move (v3 §8); and behind its coordinator's (S165),
        // whichever ask came first.
        hold(s, yours: true);
      case Interrupted() || Stopped() when record.onModelNotInPlan:
        // Its agent's own screen of a model its plan doesn't include is
        // up, and a try on that model stops again (S506): it waits for the
        // model you pick, whose resume brings it, after its note, as a
        // held message goes in once its chat is ready.
        hold(s, yours: true);
      case Stopped() when live?.mute ?? false:
        // Its agent will tell nothing of what it's typed there: it starts
        // again, and takes it once it's ready (S763).
        hold(s, yours: true);
        if (!s.world.projectHeld) startMuteAgain(s, mutes: 1);
      case Stopped() when record.silentMove != null:
        // Never into the question its start may stand at (S604): it goes in
        // once its agent is ready, as while it was on its way.
        hold(s, yours: true);
      case Starting() || Running() || Compacting() || Interrupted() || Stopped()
          when live?.awaitsWord ?? false:
        // Nor into any agent that has yet to give its first word (S899), at a
        // first launch's own question (S677) or loading the session it brings
        // in (S693) too: it goes in at its first ready.
        hold(s, yours: true);
      case Running() || Compacting()
          when !move.asItStands && _Rules.messageWaits(s):
        // What Ruddr has for it goes first, and yours goes in once it's
        // back, as after a resume (S782).
        hold(s, yours: true);
      case Running() || Compacting() || Interrupted() || Stopped()
          when live != null &&
              (record.heldNow > 0 || live.blockedOnYou || move.behindYours):
        // Behind what's held for it, in its line (§22), or what you wrote
        // before it (S967); or behind what it asks you, an Allow? or a
        // question, which hc types nothing over: it goes in once you answered
        // (S755).
        hold(s, yours: true);
      case Running() || Compacting() || Interrupted() || Stopped()
          when live != null:
        typeIn(s, live.address, Typing.message);
      case Interrupted() || Stopped():
        hold(s, yours: true);
        if (!s.world.projectHeld) _try(s);
      case Starting() || Moving() || Running() || Compacting():
        hold(s, yours: true);
      case Pausing()
          when !record.openPause!.marked && !record.openPause!.onItsWay:
        _intoPause(s, waits: record.heldYours > 0 || move.behindYours);
      case Pausing() || Paused() || Ended():
        return _wakeAsleep(s, move, sessionKept: move.sessionKept);
    }
    return null;
  }

  /// Types yours, your message or your note, into an agent pausing short of
  /// its mark, which its pause waits for again (§21): the weekly pause's it
  /// calls off. While it waits on you, or this one [waits] behind yours from
  /// before, it's held for it, which its pause waits for alike (S755), and so it
  /// is before its agent's first word (S899).
  static void _intoPause(_Step s, {required bool waits}) {
    final pause = s.record.openPause!;
    final live = s.record.liveTerminal!;
    if (live.blockedOnYou || live.awaitsWord || waits) {
      hold(s, yours: true);
    } else {
      typeIn(s, live.address, Typing.message);
    }
    if (pause.cause == PauseCause.weekly && pause.goal != PauseGoal.archived) {
      s.pause(pause.copyWith(phase: PausePhase.cancelled, deadline: null));
      s.cause = const Cause(Asker.you, 'a turn called off the weekly pause');
    } else if (pause.compaction == null) {
      // It waits for that turn again.
      s.pause(pause.copyWith(step: PauseStep.turnEnd, compacts: null));
    }
  }

  /// Your note or answer on its decision, page or review, owed to it as it
  /// goes (S462; §21): it wakes what your message wakes, as your message
  /// does ([_wakeAsleep]), holding nothing. One awake takes it once it's
  /// ready, as it comes to be, or its resume brings it: the note shares
  /// that, changing nothing. One that [YourNote.goesIn] goes in now
  /// ([_noteGoesIn]), and wakes none; one that [YourNote.handsOver] moves the
  /// chat to the agent picked for it ([_handOverFor]; S650).
  static Refused? _yourNote(_Step s, YourNote move) {
    if (_handsOver(s, move.handsOver)) return _handOverFor(s, move);
    if (move.goesIn) return _noteGoesIn(s, move);
    return switch (s.stand) {
      Pausing()
          when s.record.openPause!.marked || s.record.openPause!.onItsWay =>
        _wakeAsleep(
          s,
          move,
          sessionKept: move.sessionKept,
        ),
      Paused() || Ended() => _wakeAsleep(
        s,
        move,
        sessionKept: move.sessionKept,
      ),
      Stopped()
          when (s.record.liveTerminal?.mute ?? false) && !s.world.projectHeld =>
        _startForNote(s),
      _ => const Refused(
        'awake: it takes your note once it\'s ready',
        kind: Refusal.shares,
      ),
    };
  }

  /// A note that [YourNote.goesIn] goes in now: as your message does into an
  /// agent pausing short of its mark (S685), where it's yours, or the pause is
  /// the weekly one, which any turn calls off; else typed as its agent stands,
  /// where a message would be. One typed [YourNote.back] was in it before, and
  /// goes in as it stands. None goes past what's held for that agent, but one you
  /// wrote before that, [YourNote.ahead] of it (S967).
  static Refused? _noteGoesIn(_Step s, YourNote move) {
    final live = s.record.liveTerminal;
    // Nor before its agent's first word (S899).
    if (live?.awaitsWord ?? false) {
      return const Refused('it takes no note before its first word');
    }
    final asks = live?.blockedOnYou ?? false;
    if (move.back) {
      if (live == null) return const Refused('it has no terminal');
      typeIn(s, live.address, Typing.message);
    } else if (s.record.openPause case final pause?) {
      if (pause.holdsTheirs && !move.yours ||
          pause.marked ||
          pause.onItsWay ||
          asks ||
          s.record.heldYours > 0 && !move.ahead) {
        return const Refused(
          'it takes nothing more before it pauses',
          words: 'It\'s pausing. Send this once it has.',
        );
      }
      _intoPause(s, waits: false);
    } else {
      final takes = switch (s.stand) {
        Compacting(:final holds) => !holds,
        Running() || Interrupted() || Stopped() => true,
        _ => false,
      };
      if (!takes ||
          live == null ||
          asks ||
          s.record.heldNow > 0 && !move.ahead) {
        return const Refused('it takes no note as it stands');
      }
      typeIn(s, live.address, Typing.message);
    }
    s.ask(
      s.record.asks.last
          .copyWith(form: move.form, said: move.said, held: move.held)
          .giving(move.gives),
    );
    return null;
  }

  /// A mute agent starts again for your note, as for your message (S763).
  static Refused? _startForNote(_Step s) {
    startMuteAgain(s, mutes: 1);
    return null;
  }

  /// [move], a message or a note, while another agent waits to take the
  /// chat over (S650; [Choices.next]): it moves the chat to that agent, and
  /// the agent it leaves is typed nothing more. A message is held for the
  /// next agent, as one is while an agent is on its way; a note holds
  /// nothing, as it waits on its decision, page or review, and goes into
  /// the next agent once it's ready. One paused, ended, held by a limit or
  /// stopped moves now; one at work ends its turn first, and the work it
  /// left running, as Start fresh waits for it (L445), and moves at its
  /// rest ([_Rules._pending]); one pausing moves as its pause ends; one being
  /// ended for want of a session, at that end; one on its way, once it
  /// stands. Refused for an archived chat, and for one a
  /// rename holds asleep, as a message to it is; another agent's message
  /// moves no ended chat, and none whose pause it wouldn't wake, which
  /// moves at its resume.
  static Refused? _handOverFor(_Step s, AgentMove move) {
    final record = s.record;
    final stand = s.stand;
    if (record.archived) {
      return const Refused('archived: Reopen brings it back');
    }
    final theirs = move is TheirMessage || (move is Held && !move.yours);
    if (stand is Ended && theirs) {
      return const Refused('ended: another agent\'s message wakes nothing');
    }
    // Its agent is being ended with no session: the next one takes over at
    // that end, for whoever would wake it paused (S751).
    final ending = record.endsForGood && record.openMove == null;
    if (ending && theirs && !_theirsWake(s, Paused(record.pauses.last.cause))) {
      return const Refused('it ends: another agent\'s message wakes nothing');
    }
    final asleep = stand is Paused || stand is Ended || ending;
    if (asleep && s.world.projectHeld) {
      return const Refused(AgentMachine.heldByRename);
    }
    switch (move) {
      case YourNote():
        break;
      case final Held move:
        hold(s, yours: move.yours, kept: true);
      default:
        hold(s, yours: !theirs);
    }
    s.record = s.record.copyWith(
      choices: s.record.choices.copyWith(handover: true),
    );
    if (ending) {
      handOver(s);
      return null;
    }
    switch (stand) {
      case final Paused paused when theirs && !_theirsWake(s, paused):
        break;
      case Paused() || Ended() || Interrupted() || Stopped():
        handOver(s);
      case Pausing():
        final pause = record.openPause!;
        if (pause.cause != PauseCause.rename &&
            pause.goal != PauseGoal.archived &&
            !theirs) {
          s.pause(pause.copyWith(goal: PauseGoal.resume));
        }
      default:
        break;
    }
    return null;
  }

  /// Opens the move to the agent [Choices.next] names (S650), Start fresh's
  /// path to another agent: a live agent's terminal ends first, then the
  /// next agent launches ([launch]); one with none launches now. A limit's
  /// or a stop's hold ends with the agent it held, and is put back should
  /// the move fail (S738; [MoveRec.heldBy]). An earlier move whose agent had
  /// no message yet is over: that agent had the chat.
  static void handOver(_Step s) {
    final record = s.record;
    final next = record.choices.next!;
    final stand = s.stand;
    final live = record.liveTerminal;
    final held = record.openInterruption;
    if (held != null) s.closeInterruption();
    if (record.stillMoving case final before?) {
      s.moveRec(before.copyWith(awaitsFirst: false));
    }
    s.pass();
    if (live != null) {
      _open(
        s,
        MoveKind.handover,
        from: const Running(),
        step: MoveStep.stopping,
        stops: live.address,
        next: next,
        heldBy: held,
      );
      s.effect(EndTerminal(live.address));
    } else {
      _open(
        s,
        MoveKind.handover,
        from: stand,
        step: MoveStep.launching,
        next: next,
        heldBy: held,
      );
      launch(s);
    }
    s.cause = Cause(next.by, '${next.kind.name} takes it over');
  }

  /// Wakes one asleep for yours, [move], your message or your note (§21):
  /// one pausing past its mark resumes after its pause, unless a rename or
  /// an archive pauses it, and one Pause all met on its way goes on (S696);
  /// a paused one resumes now, unless a rename holds its project, whose
  /// resume brings it back; an ended one, on the session it ran last or
  /// one [sessionKept] found, pauses at its end and resumes once that's
  /// stored (S111). An archived one is refused, and so
  /// is an ended one with no session, or under a rename. Your message is
  /// held first, whatever it wakes; your note holds nothing, as it waits on
  /// its decision, page or review (S462), and is refused where it would
  /// change nothing.
  static Refused? _wakeAsleep(
    _Step s,
    AgentMove move, {
    required bool sessionKept,
  }) {
    final record = s.record;
    final holds = move is YourMessage;
    switch (s.stand) {
      case Pausing():
        final pause = record.openPause!;
        final wakes =
            pause.cause != PauseCause.rename &&
            pause.goal != PauseGoal.archived;
        if (!holds) {
          if (!wakes) return const Refused('its pause holds: it stays paused');
          if (pause.goal == PauseGoal.resume) {
            return const Refused(
              'it resumes after its pause already',
              kind: Refusal.shares,
            );
          }
        }
        if (holds) hold(s, yours: true);
        if (wakes) _unpause(s, pause);
      case final Paused paused:
        if (record.archived) {
          return const Refused('archived: Reopen brings it back');
        }
        if (!holds && s.world.projectHeld) {
          return const Refused(AgentMachine.heldByRename);
        }
        if (holds) hold(s, yours: true);
        if (!s.world.projectHeld) resumeFrom(s, paused);
      case Ended():
        if (record.archived) {
          return Refused('archived: ${move.cause.why} wakes nothing');
        }
        if (!record.hasSession && !sessionKept) {
          return const Refused(
            'ended with no session to resume',
            words: 'There is nothing to resume. Start fresh.',
          );
        }
        if (s.world.projectHeld) {
          return const Refused(AgentMachine.heldByRename);
        }
        if (holds) hold(s, yours: true);
        // Paused at its end on the session it ran last, it resumes as a
        // paused chat does (S111), once that pause is stored: its row reads
        // paused, then resuming, as before.
        _pausedAtEnd(s, at: s.record.endedAt ?? s.now);
        s.effect(Wake(holds ? ResumeCause.message : ResumeCause.note));
      default:
        return const Refused('awake: nothing to wake');
    }
    return null;
  }

  /// An ended record, paused [at] on the session it ran last (S111): its
  /// end becomes its pause.
  static void _pausedAtEnd(_Step s, {required DateTime at}) {
    s.record = s.record.copyWith(endedAt: null, pausedAt: at);
    s.pause(
      PauseRec(
        s.id(),
        attempt: s.record.attempt,
        cause: PauseCause.you,
        goal: PauseGoal.paused,
        phase: PausePhase.done,
      ),
    );
  }

  static Refused? _theirMessage(_Step s, TheirMessage move) {
    if (_handsOver(s, move.handsOver)) return _handOverFor(s, move);
    final record = s.record;
    final live = record.liveTerminal;
    switch (s.stand) {
      case Compacting(holds: true):
        hold(s, yours: false);
      // Never into its agent's own screen of a model its plan doesn't
      // include (S506): it waits, as yours does, for the try your pick
      // brings, and goes in once its chat is ready.
      case Interrupted() || Stopped() when record.onModelNotInPlan:
        hold(s, yours: false);
      // Nor into one its usage limit holds, whose turn on it that limit would
      // refuse: it goes in once its agent goes on (S818).
      case Running() || Compacting() || Interrupted() || Stopped()
          when record.limitHolds:
        hold(s, yours: false);
      // Nor into a mute one, which starts again for it, as for yours (S763).
      case Stopped() when live?.mute ?? false:
        hold(s, yours: false);
        if (!s.world.projectHeld) startMuteAgain(s, mutes: 1);
      // Nor into the question its start may stand at (S604), as yours.
      case Stopped() when record.silentMove != null:
        hold(s, yours: false);
      // Nor into one that has yet to give its first word (S899), as yours.
      case Starting() || Running() || Compacting() || Interrupted() || Stopped()
          when live?.awaitsWord ?? false:
        hold(s, yours: false);
      // What Ruddr has for it goes first, as ahead of yours (S782).
      case Running() || Compacting() when _Rules.messageWaits(s):
        hold(s, yours: false);
      // Nor into one that waits on you, on an Allow? or a question, which hc
      // types nothing over: it goes in once you answered, after what you sent
      // it meanwhile (S916; [AgentRecord.yoursFirst]).
      case Running() || Compacting() || Interrupted() || Stopped()
          when live != null && record.held == 0 && !live.blockedOnYou:
        typeIn(s, live.address, Typing.message);
      case Starting() ||
          Moving() ||
          Pausing() ||
          Interrupted() ||
          Stopped() ||
          Running() ||
          Compacting():
        hold(s, yours: false);
      case final Paused paused:
        hold(s, yours: false);
        if (_theirsWake(s, paused)) {
          resumeFrom(s, paused);
        } else if (record.asleep && s.world.allPaused) {
          // At rest with no process, it's Pause all's too (S783): its Resume
          // all brings it back for what it holds.
          holdForAll(s);
        }
      case Ended():
        return const Refused('ended: another agent\'s message wakes nothing');
    }
    return null;
  }

  /// Whether another agent's write wakes [paused], its message or a unit
  /// for it (S344): none archived, none while Pause all stands, one you had
  /// paused before it included (S685, S696), none while
  /// its coordinator's pause takes its team, none while a rename holds its
  /// project (§21), and none a restart paused while its usage limit holds it,
  /// whose try brings it back (S818).
  static bool _theirsWake(_Step s, Paused paused) =>
      !s.record.archived &&
      !s.record.limitHolds &&
      paused.cause != PauseCause.pauseAll &&
      !s.world.allPaused &&
      !s.world.teamPausing &&
      !s.world.projectHeld;

  /// Whether a run of its routine wakes [paused] (S682; routines.md, *A
  /// run*): one the weekly pause or a restart paused, in no archive, team's
  /// pause or rename, nor while Pause all stands, whose Resume all its run
  /// waits for (S696), with no turn cut short to go on with first, as a read
  /// of its transcript tells of a restart's ([TerminalRec.lossUnread]).
  static bool _routineWakes(_Step s, Paused paused) =>
      (paused.cause == PauseCause.weekly ||
          paused.cause == PauseCause.server) &&
      !(s.record.latestTerminal?.lossUnread ?? false) &&
      s.record.openInterruption == null &&
      !s.world.allPaused &&
      !s.world.teamPausing &&
      !s.world.projectHeld;

  /// Types [what] into [terminal] as an ask: it takes the next id and stays
  /// open until its final report.
  static int typeIn(
    _Step s,
    String terminal,
    Typing what, {
    int? attempt,
    RunsOn? pick,
    int? batch,
    ({String? model, int tokens})? window,
    int? readies,
  }) {
    final from = s.place();
    final ask = s.id();
    s.effect(TypeIn(terminal, what, attempt: attempt, ask: ask, batch: batch));
    s.ask(
      AskRec(
        ask,
        what: what,
        terminal: terminal,
        attempt: attempt,
        pick: pick,
        batch: batch,
        at: s.now,
        window: window,
        readies: readies,
        reportsAt: s.record.terminalAt(terminal)?.reports,
        midTurnAt: s.record.midTurnAt,
        from: from,
      ),
    );
    return ask;
  }

  /// Holds the message just asked, [yours] or another's: it joins the
  /// batch still collecting of the same, or opens one, as a pause lets
  /// yours in and not theirs (S685). With [kept], it's kept already, and no
  /// [Hold] is asked. One its agent runs as it stands counts as no work
  /// ([HeldBatch.asItStands]): [asItStands], else as the move says.
  static void hold(
    _Step s, {
    required bool yours,
    bool kept = false,
    bool? asItStands,
  }) {
    final noWork =
        asItStands ??
        switch (s.move) {
          YourMessage(:final asItStands) ||
          Held(:final asItStands) => asItStands,
          _ => false,
        };
    final collecting = s.record.batches
        .where((it) => it.phase == BatchPhase.collecting && it.yours == yours)
        .lastOrNull;
    if (collecting != null) {
      s.batch(
        collecting.copyWith(
          messages: collecting.messages + 1,
          asItStands: collecting.asItStands + (noWork ? 1 : 0),
        ),
      );
    } else {
      s.batch(HeldBatch(s.id(), yours: yours, asItStands: noWork ? 1 : 0));
    }
    if (!kept) s.effect(const Hold());
  }

  /// A message held another way: Ended takes none, as it types nothing.
  /// Yours that [Held.handsOver] moves the chat to the agent picked for
  /// it, as your message does ([_handOverFor]; S650).
  static Refused? _held(_Step s, Held move) {
    if (_handsOver(s, move.handsOver)) return _handOverFor(s, move);
    if (s.stand is Ended) {
      return const Refused(
        'ended: nothing goes in',
        words: 'It has ended, so nothing goes in.',
      );
    }
    hold(s, yours: move.yours, kept: true);
    return null;
  }

  /// What's held for it, counted anew ([HeldAnew]): Ended keeps none.
  static Refused? _heldAnew(_Step s, HeldAnew move) {
    for (final batch in s.record.batches.toList()) {
      if (batch.open && move.gone.contains(batch.id)) {
        s.batch(batch.copyWith(phase: BatchPhase.gone));
      }
    }
    if (s.stand is Ended) return null;
    for (final (index, yours) in move.yours.indexed) {
      hold(
        s,
        yours: yours,
        kept: true,
        asItStands: move.asItStands.contains(index),
      );
    }
    return null;
  }

  static Refused? _startFresh(_Step s, StartFresh move) {
    if (move.forRoutine) {
      if (!s.record.restsForLaunch ||
          s.record.handsOver ||
          s.world.projectHeld) {
        return const Refused(
          'at work, or what it left running goes on: none starts it fresh',
        );
      }
    } else if (move.by != Asker.you &&
        (s.world.allPaused || s.record.heldByAll) &&
        (s.stand is Paused || s.stand is Ended) &&
        !s.record.archived) {
      // Its coordinator's, of one with nothing of it up, waits while Pause
      // all stands, and until Resume all lets go of it: that, or your own
      // resume, starts it fresh (S696).
      if (!s.record.heldByAll) holdForAll(s);
      s.record = s.record.copyWith(
        choices: s.record.choices.copyWith(fresh: true),
      );
      return null;
    } else if (!move.byRole) {
      return _fresh(s, MoveKind.fresh);
    }
    if (s.stand is Ended) {
      return const Refused('a role is for a chat that runs or is paused');
    }
    s.record = s.record.copyWith(
      choices: s.record.choices.copyWith(fresh: true),
    );
    return null;
  }

  static Refused? _fresh(_Step s, MoveKind kind, {bool anew = false}) {
    final record = s.record;
    if (record.archived) {
      return const Refused('archived: Reopen brings it back');
    }
    if (s.world.projectHeld) return const Refused(AgentMachine.heldByRename);
    final stand = s.stand;
    switch (stand) {
      case Starting() || Moving():
        return const Refused(
          'on its way: start it fresh once it stands',
          words: 'Its agent is starting. Start it fresh once it\'s ready.',
        );
      case Pausing():
        return const Refused(
          'on its way: start it fresh once it stands',
          words: 'It\'s pausing. Start it fresh once it\'s paused.',
        );
      case Ended() || Paused():
        s.pass();
        _open(s, kind, from: stand, step: MoveStep.launching, anew: anew);
        launch(s);
      // Start fresh keeps the session it leaves for Undo; Undo resumes
      // that one, whether or not its fresh agent named its own (S314).
      case _ when kind == MoveKind.fresh && !record.hasSession:
        return const Refused(
          'its agent has named no session yet',
          words:
              'Its agent is still starting. Start it fresh once it\'s ready.',
        );
      // Yours while its agent's own work runs on, which its terminal's end
      // would end for good: owed as its role's is, it goes at its next rest
      // once that work ends (L445; compaction.md, *At rest*).
      case _
          when kind == MoveKind.fresh &&
              record.liveTerminal != null &&
              _Rules._workHoldsFresh(record, record.liveTerminal!):
        s.record = record.copyWith(
          choices: record.choices.copyWith(fresh: true),
        );
        return null;
      case _ when record.liveTerminal != null:
        final terminal = record.liveTerminal!.address;
        s.pass();
        _open(
          s,
          kind,
          from: const Running(),
          step: MoveStep.stopping,
          stops: terminal,
          anew: anew,
        );
        s.effect(EndTerminal(terminal));
      default:
        s.pass();
        _open(s, kind, from: stand, step: MoveStep.launching, anew: anew);
        launch(s);
    }
    s.record = s.record.copyWith(
      choices: s.record.choices.copyWith(fresh: false),
    );
    return null;
  }

  /// The launch of a handover's next agent (S650): on what it was picked
  /// to run on, in its role, a new session of its own, or the one it had
  /// when the chat goes back to it ([NextChoice.back]). The record is that
  /// agent's from here, and nothing waits to take it over; what waited for
  /// the one it leaves, a pick, a role, a relaunch or its role's Start
  /// fresh, goes with it. A role's own is its launch's, so none compacts
  /// for it.
  static void _launchNext(_Step s, MoveRec move, NextChoice next) {
    final role = RoleChoice(next.role);
    s.effect(
      Launch(
        move.attempt,
        LaunchKind.handover,
        role: role,
        next: next,
        begins: move.anew,
      ),
    );
    // Its pick and role are its next agent's, never the one's it leaves,
    // which a failure gives no pick back ([_Rules.moveFailed]).
    s.moveRec(move.copyWith(step: MoveStep.launching));
    s.launch(
      LaunchRec(
        s.id(),
        attempt: move.attempt,
        kind: LaunchKind.handover,
        session: next.back,
      ),
    );
    // Nothing waits to take it over from here: its move carries the pick
    // to its end, a replay's and a failure's ([MoveRec.next]).
    s.record = s.record.copyWith(
      kind: next.kind,
      choices: s.record.choices.copyWith(
        pick: null,
        pickWaitsOn: null,
        pickCompacted: false,
        role: null,
        relaunch: null,
        relaunchWhy: null,
        fresh: false,
        owes: null,
        next: null,
        handover: false,
      ),
    );
  }

  /// Another agent picked, or the one waiting taken back (S650): it waits
  /// with its choices, starting nothing, until a message moves the chat
  /// ([_handOverFor]); taken back, what's held goes into its own agent as
  /// ever. Picked while the chat is on its way to another agent, whose first
  /// message isn't in, it calls that move off ([_Rules._pickedMeanwhile];
  /// S746); and that other one picked again takes back a pick made since.
  static Refused? _pickAgent(_Step s, PickAgent move) {
    final record = s.record;
    final waiting = record.choices.next;
    final coming = record.stillMoving;
    final picked = switch (move.next) {
      // The agent it was leaving as this was asked.
      null when coming != null => NextChoice(
        coming.left ?? record.kind,
        by: move.by,
      ),
      // The move to it came in as this was asked: it's the chat's own.
      final next? when coming == null && next.kind == record.kind => null,
      final next => next,
    };
    final next = picked != waiting && picked == coming?.next ? null : picked;
    // hc's answer to the launch of the one on its way was lost: asked again
    // what became of it, as a second resume asks (S156).
    final lost =
        coming != null &&
        coming.open &&
        record.launchOf(coming.attempt)?.phase == LaunchPhase.lost;
    if (lost) s.effect(Replay(coming.attempt));
    if (next == waiting) {
      if (lost) return null;
      return Refused(
        next != null
            ? 'it waits already'
            : coming != null
            ? 'it\'s on its way already'
            : 'no other agent waits',
        kind: Refusal.shares,
      );
    }
    s.record = record.copyWith(
      choices: record.choices.copyWith(
        next: next,
        handover: next == null ? false : null,
      ),
    );
    return null;
  }

  /// Whether what came, its answer [handsOver] asked as it came, moves the
  /// chat to the agent picked for it (S650; the coordinator's ruling): by
  /// that answer alone, while one is picked, as a pick taken back since
  /// leaves none to move to.
  static bool _handsOver(_Step s, bool handsOver) =>
      handsOver && s.record.choices.next != null;

  /// The last message held for the next agent cancelled (S650;
  /// [HeldCancelled]): the move it asked waits again for a message. One
  /// under way goes on, its agent's launch begun.
  static Refused? _heldCancelled(_Step s) {
    if (!s.record.handsOver) {
      return const Refused('no move waits for it', kind: Refusal.shares);
    }
    s.record = s.record.copyWith(
      choices: s.record.choices.copyWith(handover: false),
    );
    return null;
  }

  static Refused? _pick(_Step s, Pick move) {
    if (s.stand is Ended) {
      return const Refused(
        'it runs on nothing now',
        words: 'It has no agent running now.',
      );
    }
    final choices = s.record.choices;
    // One open answers the pick's compaction too, as any ask joins it
    // (compaction.md, One path): its commands go at that one's end, done
    // or not seen, and no `/compact` of its own goes first.
    final stands = s.stand is Running || s.stand is Compacting;
    final open =
        !stands || move.runsOnIt || choices.pickCompacted || !s.world.compacts
        ? null
        : _openCompaction(s.record);
    if (open != null && !open.asked(CompactionFor.pick)) {
      s.compaction(
        open.copyWith(
          asks: [...open.asks, const CompactionAsk(CompactionFor.pick)],
        ),
      );
    }
    s.record = s.record.copyWith(
      choices: s.record.choices.copyWith(
        pick: move.runsOnIt ? null : move.choice,
        pickWaitsOn: null,
        pickBy: move.by,
        pickCompacted: open != null ? true : null,
      ),
    );
    _picksSuperseded(s);
    return null;
  }

  /// A newer choice came: an open pick's failure puts nothing back.
  static void _picksSuperseded(_Step s) {
    for (final it in s.record.asks.toList()) {
      if (it.what == Typing.pick && !it.superseded) {
        s.ask(it.copyWith(superseded: true));
      }
    }
  }

  static Refused? _dropPick(_Step s) {
    if (s.record.pending.pick == null) {
      return const Refused('no pick waits', kind: Refusal.shares);
    }
    s.record = s.record.copyWith(
      choices: s.record.choices.copyWith(pick: null, pickWaitsOn: null),
    );
    _picksSuperseded(s);
    return null;
  }

  static Refused? _dropRelaunch(_Step s) {
    if (s.record.choices.relaunch != RelaunchCause.subscription) {
      return const Refused(
        'no subscription\'s relaunch waits',
        kind: Refusal.shares,
      );
    }
    s.record = s.record.copyWith(
      choices: s.record.choices.copyWith(relaunch: null, relaunchWhy: null),
    );
    return null;
  }

  static Refused? _takeRole(_Step s, TakeRole move) {
    switch (s.stand) {
      case Starting() || Moving():
        return const Refused(
          'on its way: give it a role once it stands',
          words: 'Its agent is starting. Give it a role once it\'s ready.',
        );
      case Pausing():
        return const Refused(
          'on its way: give it a role once it stands',
          words: 'It\'s pausing. Give it a role once it\'s paused.',
        );
      case Ended():
        return const Refused('a role is for a chat that runs or is paused');
      default:
        s.record = s.record.copyWith(
          choices: s.record.choices.copyWith(
            role: move.hasIt ? null : RoleChoice(move.role),
            roleBy: move.by,
          ),
        );
        return null;
    }
  }

  static Refused? _stop(_Step s) {
    if (s.stand is Moving) {
      return const Refused(
        'on its way: stop it once it stands',
        words: 'Its agent is starting. Stop it once it\'s ready.',
      );
    }
    final live = s.record.liveTerminal;
    if (live == null) return const Refused('no agent running to stop');
    s.leaveSilent();
    // Its end is Stop's, never its own (S213).
    s.terminal(live.copyWith(endAsked: true));
    s.effect(EndTerminal(live.address));
    return null;
  }

  static Refused? _letGo(_Step s) {
    final pause = s.record.donePause;
    if (s.stand case Paused(
      cause: PauseCause.pauseAll,
    ) when pause != null && !pause.letGo) {
      if (s.nothingToResume) {
        letRest(s);
      } else {
        s.pause(pause.copyWith(letGo: true));
      }
      return null;
    }
    return const Refused(
      'Pause all holds it not',
      words: 'Pause all didn\'t pause it.',
      kind: Refusal.shares,
    );
  }

  /// Resume all lets go of one it has nothing to bring back of (S783): it's
  /// at rest as before the pull, with no process ([AgentRecord.asleep]).
  static void letRest(_Step s) => s.pause(
    s.record.donePause!.copyWith(
      cause: PauseCause.server,
      goal: PauseGoal.paused,
      letGo: false,
      rests: true,
      compactsFirst: false,
    ),
  );

  /// One Resume all let go of didn't come back (S699): paused as yours.
  static Refused? _notBack(_Step s) {
    final pause = s.record.donePause;
    if (!s.record.comingBack || pause == null) {
      return const Refused('it wasn\'t on its way back');
    }
    s.pause(pause.copyWith(letGo: false, cause: PauseCause.you));
    return null;
  }

  static Refused? _delete(_Step s) {
    final record = s.record;
    // On its way till hc answered its launch, as before: one whose
    // terminal is in, waiting for its first report, goes (S168).
    final first = record.starting;
    final waits = switch (s.stand) {
      Starting() =>
        first == null ||
            first.phase == LaunchPhase.sent ||
            first.phase == LaunchPhase.lost,
      Moving() => record.openMove?.step != MoveStep.joining,
      Pausing() => record.launchOut,
      _ => false,
    };
    if (waits) {
      return Refused(
        'on its way: delete it once it stands',
        words: s.stand is Pausing
            ? 'It\'s pausing. Delete it once it\'s paused.'
            : 'Its agent is starting. Delete it once it\'s ready.',
      );
    }
    if (record.liveTerminal case final live?) {
      s.effect(EndTerminal(live.address));
      s.terminal(
        live.copyWith(phase: TerminalPhase.dropped, closedSeq: s.id()),
      );
    }
    s.effect(const Forget());
    s.closeInterruption();
    // Its launch waits for nothing more, a session still coming in as it
    // was paused among them, and its pause, under way or done, goes with
    // it: it's Ended.
    for (final it in s.record.launches.toList()) {
      if (it.waits) s.launch(it.copyWith(over: true, deadline: null));
    }
    if (s.record.pauses.lastOrNull case final pause?
        when pause.open || pause.phase == PausePhase.done) {
      s.pause(pause.copyWith(phase: PausePhase.cancelled, deadline: null));
    }
    // So does its start, which a session coming in, held paused where it
    // waited, would read again (S751).
    if (s.record.starting case final first?) {
      s.launch(first.copyWith(over: true, deadline: null));
    }
    s.record = s.record.copyWith(deleted: true);
    return null;
  }

  /// An ended chat's late terminal, a bring-in of its session found live:
  /// its own, at hc's word, its end gone (§8.5, as before).
  static Refused? _takeIn(_Step s, TakeIn move) {
    if (s.stand is! Ended) {
      return const Refused('it isn\'t ended: it runs as it is');
    }
    final known = move.status != AgentState.unknown;
    final ready =
        move.status == AgentState.idle || move.status == AgentState.done;
    s.terminal(
      TerminalRec(
        s.id(),
        address: move.terminal,
        session: true,
        status: move.status,
        firstStatus: known,
        readies: ready ? 1 : 0,
        // It ran outside Ruddr, which read no turn of it there (S695).
        turnedBefore: true,
        cameInAt: s.record.latestTerminal?.cameInAt,
      ),
    );
    s.record = s.record.copyWith(endedAt: null);
    return null;
  }

  static Refused? _detach(_Step s) {
    if (s.stand is! Ended) {
      return const Refused('it isn\'t ended: it stays as it is');
    }
    if (!s.record.hasSession) {
      return const Refused(
        'ended with no session to pause on',
        words: 'It ended before it could pause.',
      );
    }
    _pausedAtEnd(s, at: s.now);
    return null;
  }
}
