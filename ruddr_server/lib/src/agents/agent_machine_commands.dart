part of 'agent_machine.dart';

/// The commands' part of a step (A2, 1): the moves you ask, and the ones
/// the server's rules ask. Each reads where the agent stands and is refused
/// there and then if that doesn't allow it, as the drawing says; otherwise
/// it opens or closes records and asks effects.
abstract final class _Commands {
  static Refused? apply(_Step s) => switch (s.move) {
    final Relaunch move => _relaunch(s, move),
    final IdleCompact _ => _compact(s, CompactCause.idle),
    final NextTry _ => _nextTry(s),
    final GiveUp _ => _giveUp(s),
    final Pause move => _pause(s, move.why, now: move.now),
    final CancelPause _ => _cancel(s),
    final Resume move => _resume(s, move),
    final Archive _ => _archive(s),
    final Reopen _ => _reopen(s),
    final YourMessage _ => _yourMessage(s),
    final TheirMessage _ => _theirMessage(s),
    final CompactNow _ => _compact(s, CompactCause.you),
    final StartFresh move => _startFresh(s, move),
    final UndoFresh _ => _fresh(s, MoveKind.undo),
    final Pick move => _pick(s, move),
    final DropPick _ => _dropPick(s),
    final TakeRole move => _takeRole(s, move),
    final Stop _ => _stop(s),
    final Delete _ => _delete(s),
    final Detach _ => _detach(s),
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

  static Refused? _compact(_Step s, CompactCause cause) {
    final record = s.record;
    switch (s.stand) {
      case Compacting():
        return const Refused('a compaction goes on', kind: Refusal.shares);
      case Running()
          when record.phase == AgentPhase.resting || cause == CompactCause.you:
        // Compact now while it works: its /compact goes in at the turn's
        // end (rule 4).
        final attempt = s.pass();
        s.compaction(
          CompactionRec(
            s.id(),
            attempt: attempt,
            cause: cause == CompactCause.you
                ? CompactionFor.you
                : CompactionFor.idle,
            terminal: record.liveTerminal!.address,
          ),
        );
        return null;
      case Pausing():
        return const Refused('it pauses: its pause compacts it as it needs');
      default:
        return Refused(
          cause == CompactCause.idle
              ? 'not at rest'
              : 'no agent running at rest or at work to compact',
        );
    }
  }

  static Refused? _nextTry(_Step s) => switch (s.stand) {
    Interrupted() => _try(s),
    Moving(kind: MoveKind.tryAgain) => const Refused(
      'its try goes on',
      kind: Refusal.shares,
    ),
    Stopped(why: StopWhy.gaveUp) => const Refused('it waits for you'),
    _ => const Refused('not interrupted'),
  };

  /// An interruption's try: "Continue where you stopped." typed into its
  /// live session once its turn has ended and nothing waits; else, its
  /// terminal gone, a relaunch on its session.
  static Refused? _try(_Step s) {
    final record = s.record;
    final from = s.stand;
    if (record.liveTerminal case final live?) {
      if (!record.settledWith(held: record.held, failed: true)) {
        return const Refused('its turn goes on: the try waits for its end');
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

  static Refused? _giveUp(_Step s) {
    if (s.stand is! Interrupted) return const Refused('not interrupted');
    final open = s.record.openInterruption!;
    s.interruption(
      open.copyWith(
        phase: InterruptionPhase.waiting,
        interruption: open.interruption.copyWith(waitsForYouSince: s.now),
      ),
    );
    return null;
  }

  // Yours.

  static Refused? _pause(_Step s, PauseCause why, {bool now = false}) {
    final record = s.record;
    final stand = s.stand;
    if (stand is Pausing) {
      if (!now) {
        return const Refused('a pause goes on already', kind: Refusal.shares);
      }
      _hurry(s, record.openPause!);
      return null;
    }
    if (why == PauseCause.weekly && record.phase != AgentPhase.resting) {
      return const Refused('its turn goes on: the weekly pause leaves it');
    }
    if (why == PauseCause.rename && record.phase == AgentPhase.blocked) {
      return const Refused('it waits on you: answer it before the rename');
    }
    final live = record.liveTerminal;
    switch (stand) {
      case Starting() when live == null:
        return const Refused('no agent running to pause yet');
      case Starting() || Running() || Compacting() || Stopped() || Interrupted()
          when live != null:
        _pausing(s, why, now: now);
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
          ),
        );
        return null;
      case Starting() || Running() || Compacting():
        return const Refused('no agent running to pause');
      case Moving(step: MoveStep.joining || MoveStep.typing):
        // It takes over from the move.
        s.moveRec(record.openMove!.copyWith(phase: MovePhase.over));
        _pausing(s, why, now: now);
        return null;
      case Moving():
        return const Refused('on its way: no process of it runs yet');
      case Paused():
        return const Refused('paused already', kind: Refusal.shares);
      case Ended():
        return const Refused('no agent running to pause');
      case Pausing():
        return null;
    }
  }

  /// A pause opens, and waits for its turn's end. The pause takes its
  /// interruption, as a rule, and any that opens under it.
  static void _pausing(_Step s, PauseCause why, {required bool now}) {
    final terminal = s.record.liveTerminal!.address;
    final attempt = s.pass();
    s.pause(
      PauseRec(
        s.id(),
        attempt: attempt,
        cause: why,
        goal: why == PauseCause.archive ? PauseGoal.archived : PauseGoal.paused,
        deadline: s.record.hasSession
            ? null
            : s.arm(AgentMachine.noSessionAfter, NoSession(attempt)),
      ),
    );
    if (now) s.effect(Interrupt(terminal));
  }

  /// Pause now on a pause under way.
  static void _hurry(_Step s, PauseRec pause) {
    switch (pause.step) {
      case PauseStep.turnEnd:
        s.effect(Interrupt(s.record.liveTerminal!.address));
      case PauseStep.compaction:
        mark(s, pause);
      case PauseStep.stop:
        break;
    }
  }

  /// Its mark: nothing more is typed, its terminal ends.
  static void mark(_Step s, PauseRec pause) {
    s.pause(pause.copyWith(step: PauseStep.stop, compacts: null));
    s.effect(EndTerminal(s.record.liveTerminal!.address));
  }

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
  /// mark; after it, a resume after the stop (rule 4).
  static void _unpause(_Step s, PauseRec pause) {
    if (pause.marked) {
      s.pause(pause.copyWith(goal: PauseGoal.resume));
    } else {
      s.pause(pause.copyWith(phase: PausePhase.cancelled, deadline: null));
    }
  }

  static Refused? _resume(_Step s, Resume move) {
    final record = s.record;
    final stand = s.stand;
    final why = move.why;
    switch (stand) {
      case Paused(:final cause):
        if (record.archived) {
          return const Refused('archived: Reopen brings it back');
        }
        if (why == ResumeCause.all && cause != PauseCause.pauseAll) {
          return const Refused('not paused by Pause all: Resume all leaves it');
        }
        if (s.world.projectHeld && why != ResumeCause.rename) {
          return const Refused(AgentMachine.heldByRename);
        }
        resumeFrom(s, stand);
        return null;
      case Interrupted() || Stopped(why: StopWhy.gaveUp):
        return _try(s);
      case Stopped():
        return _resumeStopped(s);
      case final Moving moving:
        if (moving.lost && moving.step == MoveStep.launching) {
          // A second resume shares the first, as its replay.
          s.effect(Replay(record.attempt));
          return null;
        }
        return const Refused('it moves already', kind: Refusal.shares);
      case Pausing():
        final pause = record.openPause!;
        if (pause.cause == PauseCause.rename) {
          return const Refused(AgentMachine.heldByRename);
        }
        if (pause.goal == PauseGoal.archived) {
          return const Refused('archived: Reopen brings it back');
        }
        _unpause(s, pause);
        return null;
      case Ended():
        // An exit's stop resumes on its session (unbuilt/p1 (4)).
        if (record.archived) {
          return const Refused('archived: Reopen brings it back');
        }
        if (!record.hasSession) {
          return const Refused('ended with no session to resume');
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

  /// Resume of an error's stop, or of no status's (unbuilt/p1 (4)): on its
  /// session, as a paused agent resumes, its terminal ended first.
  static Refused? _resumeStopped(_Step s) {
    final record = s.record;
    if (!record.hasSession) {
      return const Refused('stopped with no session to resume');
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

  /// A resume: it launches on its session, its pending pick and role with
  /// it.
  static void resumeFrom(_Step s, AgentStand from, {Cause? cause}) {
    s.pass();
    _open(s, MoveKind.resume, from: from, step: MoveStep.launching);
    if (cause != null) s.cause = cause;
    launch(s);
  }

  /// Opens a move at [step], from [from].
  static void _open(
    _Step s,
    MoveKind kind, {
    required AgentStand from,
    required MoveStep step,
    String? stops,
    RunsOn? pick,
  }) => s.moveRec(
    MoveRec(
      s.id(),
      attempt: s.record.attempt,
      kind: kind,
      from: from,
      step: step,
      stops: stops,
      pick: pick,
    ),
  );

  /// The launch of the move under way: it takes the pending pick and role
  /// out of what waits, into the move, or launches again with what it took
  /// before. A choice made while it moves waits for after the move. A
  /// Codex agent given a role owes its compaction for it.
  static void launch(_Step s) {
    final move = s.record.openMove!;
    final choices = s.record.choices;
    final pick = move.pick ?? s.record.pending.pick;
    final role = move.role ?? choices.role;
    final kind = switch (move.kind) {
      MoveKind.fresh => LaunchKind.fresh,
      MoveKind.undo => LaunchKind.undo,
      _ => LaunchKind.resume,
    };
    s.effect(Launch(move.attempt, kind, pick: pick, role: role));
    s.moveRec(move.copyWith(pick: pick, role: role, step: MoveStep.launching));
    s.launch(
      LaunchRec(
        s.id(),
        attempt: move.attempt,
        kind: kind,
        session: kind != LaunchKind.fresh && s.record.hasSession,
      ),
    );
    s.record = s.record.copyWith(
      choices: choices.copyWith(
        pick: move.pick == null ? null : choices.pick,
        pickWaitsOn: move.pick == null ? null : choices.pickWaitsOn,
        role: move.role == null ? null : choices.role,
        relaunch: null,
        relaunchWhy: null,
      ),
    );
    if (role != null &&
        s.record.kind == AgentKind.codex &&
        !s.record.pending.compactForRole) {
      s.compaction(
        CompactionRec(
          s.id(),
          attempt: move.attempt,
          cause: CompactionFor.role,
        ),
      );
    }
  }

  static Refused? _archive(_Step s) {
    final record = s.record;
    if (record.archived) {
      return const Refused('archived already', kind: Refusal.shares);
    }
    switch (s.stand) {
      case Starting() || Moving():
        return const Refused('on its way: archive it once it stands');
      case Pausing():
        s.record = record.copyWith(archivedAt: s.now);
        s.pause(record.openPause!.copyWith(goal: PauseGoal.archived));
        return null;
      case Paused() || Ended():
        s.record = record.copyWith(archivedAt: s.now);
        return null;
      default:
        s.record = record.copyWith(archivedAt: s.now);
        return _pause(s, PauseCause.archive);
    }
  }

  static Refused? _reopen(_Step s) {
    final record = s.record;
    if (!record.archived) return const Refused('not archived');
    switch (s.stand) {
      case final Paused paused:
        if (s.world.projectHeld) {
          return const Refused(AgentMachine.heldByRename);
        }
        s.record = record.copyWith(archivedAt: null);
        resumeFrom(s, paused);
      case Pausing():
        s.record = record.copyWith(archivedAt: null);
        _unpause(s, record.openPause!.copyWith(goal: PauseGoal.paused));
      default:
        s.record = record.copyWith(archivedAt: null);
    }
    return null;
  }

  static Refused? _yourMessage(_Step s) {
    final record = s.record;
    final live = record.liveTerminal;
    switch (s.stand) {
      case Compacting(cause: CompactCause.role):
        // The role's compaction is its move's last step: it waits, as
        // during the move (v3 §8).
        hold(s);
      case Running() || Compacting() || Interrupted() || Stopped()
          when live != null:
        typeIn(s, live.address, Typing.message);
      case Interrupted() || Stopped():
        hold(s);
        if (!s.world.projectHeld) _try(s);
      case Starting() || Moving() || Running() || Compacting():
        hold(s);
      case Pausing() when !record.openPause!.marked:
        final pause = record.openPause!;
        typeIn(s, live!.address, Typing.message);
        if (pause.cause == PauseCause.weekly &&
            pause.goal != PauseGoal.archived) {
          s.pause(pause.copyWith(phase: PausePhase.cancelled, deadline: null));
          s.cause = const Cause(
            Asker.you,
            'a turn called off the weekly pause',
          );
        } else if (pause.compaction == null) {
          // It waits for that turn again.
          s.pause(pause.copyWith(step: PauseStep.turnEnd, compacts: null));
        }
      case Pausing():
        final pause = record.openPause!;
        hold(s);
        if (pause.cause != PauseCause.rename &&
            pause.goal != PauseGoal.archived) {
          s.pause(pause.copyWith(goal: PauseGoal.resume));
        }
      case final Paused paused:
        if (record.archived) {
          return const Refused('archived: Reopen brings it back');
        }
        hold(s);
        if (!s.world.projectHeld) resumeFrom(s, paused);
      case Ended():
        if (record.archived) {
          return const Refused('archived: your message wakes nothing');
        }
        if (!record.hasSession) {
          return const Refused('ended with no session to resume');
        }
        if (s.world.projectHeld) {
          return const Refused(AgentMachine.heldByRename);
        }
        hold(s);
        resumeFrom(s, const Ended());
    }
    return null;
  }

  static Refused? _theirMessage(_Step s) {
    final record = s.record;
    final live = record.liveTerminal;
    switch (s.stand) {
      case Compacting(cause: CompactCause.role):
        hold(s);
      case Running() || Compacting() || Interrupted() || Stopped()
          when live != null:
        typeIn(s, live.address, Typing.message);
      case Starting() ||
          Moving() ||
          Pausing() ||
          Interrupted() ||
          Stopped() ||
          Running() ||
          Compacting():
        hold(s);
      case final Paused paused:
        hold(s);
        if (!record.archived &&
            paused.cause != PauseCause.pauseAll &&
            !s.world.teamPausing &&
            !s.world.projectHeld) {
          resumeFrom(s, paused);
        }
      case Ended():
        return const Refused('ended: another agent\'s message wakes nothing');
    }
    return null;
  }

  /// Types [what] into [terminal] as an ask: it takes the next id and stays
  /// open until its final report.
  static int typeIn(
    _Step s,
    String terminal,
    Typing what, {
    int? attempt,
    RunsOn? pick,
    int? batch,
  }) {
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
      ),
    );
    return ask;
  }

  /// Holds the message just asked: it joins the batch still collecting, or
  /// opens one.
  static void hold(_Step s) {
    final collecting = s.record.batches
        .where((it) => it.phase == BatchPhase.collecting)
        .lastOrNull;
    if (collecting != null) {
      s.batch(collecting.copyWith(messages: collecting.messages + 1));
    } else {
      s.batch(HeldBatch(s.id()));
    }
    s.effect(const Hold());
  }

  static Refused? _startFresh(_Step s, StartFresh move) {
    if (!move.byRole) return _fresh(s, MoveKind.fresh);
    if (s.stand is Ended) {
      return const Refused('a role is for a chat that runs or is paused');
    }
    s.record = s.record.copyWith(
      choices: s.record.choices.copyWith(fresh: true),
    );
    return null;
  }

  static Refused? _fresh(_Step s, MoveKind kind) {
    final record = s.record;
    if (record.archived) {
      return const Refused('archived: Reopen brings it back');
    }
    if (s.world.projectHeld) return const Refused(AgentMachine.heldByRename);
    final stand = s.stand;
    switch (stand) {
      case Starting() || Moving() || Pausing():
        return const Refused('on its way: start it fresh once it stands');
      case Ended() || Paused():
        s.pass();
        _open(s, kind, from: stand, step: MoveStep.launching);
        launch(s);
      case _ when !record.hasSession:
        return const Refused('its agent has named no session yet');
      case _ when record.liveTerminal != null:
        final terminal = record.liveTerminal!.address;
        s.pass();
        _open(
          s,
          kind,
          from: const Running(),
          step: MoveStep.stopping,
          stops: terminal,
        );
        s.effect(EndTerminal(terminal));
      default:
        s.pass();
        _open(s, kind, from: stand, step: MoveStep.launching);
        launch(s);
    }
    s.record = s.record.copyWith(
      choices: s.record.choices.copyWith(fresh: false),
    );
    return null;
  }

  static Refused? _pick(_Step s, Pick move) {
    if (s.stand is Ended) return const Refused('it runs on nothing now');
    s.record = s.record.copyWith(
      choices: s.record.choices.copyWith(
        pick: move.runsOnIt ? null : move.choice,
        pickWaitsOn: null,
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

  static Refused? _takeRole(_Step s, TakeRole move) {
    switch (s.stand) {
      case Starting() || Moving() || Pausing():
        return const Refused('on its way: give it a role once it stands');
      case Ended():
        return const Refused('a role is for a chat that runs or is paused');
      default:
        s.record = s.record.copyWith(
          choices: s.record.choices.copyWith(
            role: move.hasIt ? null : RoleChoice(move.role),
          ),
        );
        return null;
    }
  }

  static Refused? _stop(_Step s) {
    if (s.stand is Moving) {
      return const Refused('on its way: stop it once it stands');
    }
    final live = s.record.liveTerminal;
    if (live == null) return const Refused('no agent running to stop');
    s.effect(EndTerminal(live.address));
    return null;
  }

  static Refused? _delete(_Step s) {
    final record = s.record;
    if (s.stand is Moving || s.stand is Starting) {
      return const Refused('on its way: delete it once it stands');
    }
    if (record.liveTerminal case final live?) {
      s.effect(EndTerminal(live.address));
      s.terminal(
        live.copyWith(phase: TerminalPhase.dropped, closedSeq: s.id()),
      );
    }
    s.effect(const Forget());
    s.closeInterruption();
    // Its pause, under way or done, goes with it: it's Ended.
    if (s.record.pauses.lastOrNull case final pause?
        when pause.open || pause.phase == PausePhase.done) {
      s.pause(pause.copyWith(phase: PausePhase.cancelled, deadline: null));
    }
    s.record = s.record.copyWith(deleted: true);
    return null;
  }

  static Refused? _detach(_Step s) {
    if (s.stand is! Ended) {
      return const Refused('it isn\'t ended: it stays as it is');
    }
    if (!s.record.hasSession) {
      return const Refused('ended with no session to pause on');
    }
    s.record = s.record.copyWith(endedAt: null, pausedAt: s.now);
    s.pause(
      PauseRec(
        s.id(),
        attempt: s.record.attempt,
        cause: PauseCause.you,
        goal: PauseGoal.paused,
        phase: PausePhase.done,
      ),
    );
    return null;
  }
}
