part of 'agent_machine.dart';

/// The rules' part of a step (A2, 3): after every step, from the records
/// alone, never from the move that just came, they carry on what's due,
/// until none has anything left to do. A rule only opens records, or
/// advances an open operation (a launch, a move, a pause, a compaction, a
/// held batch, your pick) by its own sub-records; the records a report
/// closes it reads, and leaves as the report left them. A terminal that
/// closed takes its open asks, turns and compactions with it: no report
/// can name them again.
abstract final class _Rules {
  static void run(_Step s) {
    for (var pass = 0; pass < 64; pass++) {
      final record = s.record;
      final effects = s.effects.length;
      _takes(s);
      _loss(s);
      _interruptions(s);
      _launches(s);
      _moves(s);
      _asks(s);
      _compactions(s);
      _pauses(s);
      _ended(s);
      _terminalClosed(s);
      _turnEnded(s);
      _held(s);
      _pending(s);
      if (identical(record, s.record) && effects == s.effects.length) return;
    }
    throw StateError('the rules never settle after ${s.move.name}');
  }

  /// An operation open as its terminal closed takes its end: a pause, or a
  /// move stopping it or joining on it. A move typing into it doesn't: its
  /// end is the agent's. It runs first, so each operation is read as it
  /// stood at the close.
  static void _takes(_Step s) {
    final t = s.record.latestTerminal;
    if (t == null || t.live) return;
    final closed = t.closedSeq ?? 0;
    if (s.record.openPause case final pause?
        when pause.id < closed && pause.took != t.id) {
      s.pause(pause.copyWith(took: t.id));
    }
    if (s.record.openMove case final move?
        when move.id < closed &&
            move.took != t.id &&
            move.step != MoveStep.typing) {
      s.moveRec(move.copyWith(took: t.id));
    }
  }

  /// A newer failure takes the place of the one before it, which the
  /// step's retention drops: once that one waited for you, the newer waits
  /// too, until you answer.
  static void _interruptions(_Step s) {
    final all = s.record.interruptions;
    if (all.length < 2) return;
    final newer = all.last;
    final waited = all[all.length - 2];
    if (newer.phase != InterruptionPhase.trying ||
        waited.phase != InterruptionPhase.waiting) {
      return;
    }
    s.interruption(
      newer.copyWith(
        phase: InterruptionPhase.waiting,
        interruption: newer.interruption.copyWith(
          waitsForYouSince:
              newer.interruption.waitsForYouSince ??
              waited.interruption.waitsForYouSince,
        ),
      ),
    );
  }

  /// A closed terminal's open asks, turns and compactions close with it.
  /// One ask still unknown is taken as a turn begun (rows 5 to 9).
  static void _loss(_Step s) {
    for (final t in s.record.terminals) {
      if (t.live) continue;
      var unknown = false;
      for (final it in s.record.asks.toList()) {
        if (it.open && it.terminal == t.address) {
          if (it.isTurn && it.phase == AskPhase.asked) unknown = true;
          s.ask(it.copyWith(phase: AskPhase.lost));
        }
      }
      for (final it in s.record.turns.toList()) {
        if (it.open && it.terminal == t.address) {
          s.turn(it.copyWith(phase: TurnPhase.lost));
        }
      }
      if (unknown) {
        s.turn(TurnRec(s.id(), terminal: t.address, phase: TurnPhase.lost));
      }
      for (final it in s.record.compactions.toList()) {
        if (it.open && it.terminal == t.address) {
          s.compaction(
            it.copyWith(phase: CompactionPhase.refused, deadline: null),
          );
        }
      }
    }
  }

  /// A launch goes on by its terminal: joined once it reports, over once
  /// it closed first; a move's launch carries its move.
  static void _launches(_Step s) {
    for (final launch in s.record.launches.toList()) {
      // A move's launch is its attempt's latest: one a restart sent again
      // takes the place of the one before.
      final current = s.record.launchOf(launch.attempt)?.id == launch.id;
      final move = switch (s.record.openMove) {
        final MoveRec it when it.attempt == launch.attempt && current => it,
        _ => null,
      };
      switch (launch.phase) {
        case LaunchPhase.launched:
          final t = s.record.terminalAt(launch.terminal);
          if (t == null) continue;
          if (t.live && t.firstStatus) {
            s.launch(
              launch.copyWith(phase: LaunchPhase.joined, deadline: null),
            );
            if (move != null &&
                (move.step == MoveStep.launching ||
                    move.step == MoveStep.joining)) {
              _join(s, move, t);
            }
          } else if (!t.live) {
            if (move != null &&
                move.step == MoveStep.joining &&
                t.phase == TerminalPhase.lost) {
              // Its terminal went with hc: it waits for a resume's replay.
              s.launch(
                launch.copyWith(
                  phase: LaunchPhase.lost,
                  terminal: null,
                  deadline: null,
                ),
              );
              s.moveRec(move.copyWith(step: MoveStep.launching, lost: true));
            } else {
              s.launch(
                launch.copyWith(phase: LaunchPhase.ended, deadline: null),
              );
              if (move != null && move.step == MoveStep.joining) {
                moveFailed(s, move, refused: false);
              }
            }
          } else if (move != null && move.step == MoveStep.launching) {
            s.moveRec(move.copyWith(step: MoveStep.joining, lost: false));
          }
        case LaunchPhase.refused || LaunchPhase.ended
            when move != null && move.step == MoveStep.launching:
          moveFailed(s, move, refused: launch.phase == LaunchPhase.refused);
        default:
          break;
      }
    }
  }

  /// Its attempt's terminal reported: the move's last steps.
  static void _join(_Step s, MoveRec move, TerminalRec t) {
    // A Resume that succeeds supersedes its pause.
    if (s.record.pauses.any((it) => it.phase == PausePhase.done)) {
      s.record = s.record.copyWith(
        pauses: [
          for (final it in s.record.pauses)
            if (it.phase != PausePhase.done) it,
        ],
      );
    }
    final record = s.record;
    final done = move.copyWith(phase: MovePhase.done);
    final role = record.compactions
        .where(
          (it) =>
              it.open && it.cause == CompactionFor.role && it.terminal == null,
        )
        .firstOrNull;
    final failed = (record.openInterruption?.id ?? 0) > move.id;
    if (t.errorSeq != null || failed) {
      // Stopped on its error, or Interrupted by a turn that failed while it
      // joined: its records say which.
      s.moveRec(done);
    } else if (move.kind == MoveKind.tryAgain &&
        record.turn == LastTurn.working) {
      s.moveRec(move.copyWith(step: MoveStep.typing));
      _Commands.typeIn(
        s,
        t.address,
        Typing.resumeNote,
        attempt: move.attempt,
      );
    } else if (role != null && record.turn != null) {
      s.moveRec(done);
      final attempt = s.pass();
      s.compaction(
        role.copyWith(
          attempt: attempt,
          terminal: t.address,
          deadline: s.arm(
            AgentMachine.roleCompactWithin,
            RoleCompactSkipped(attempt),
          ),
        ),
      );
    } else {
      s.moveRec(done);
      // A resting one is back: nothing to continue, nothing to compact.
      if (move.kind == MoveKind.tryAgain) s.closeInterruption();
      if (role != null) {
        s.compaction(role.copyWith(phase: CompactionPhase.skipped));
      }
    }
  }

  /// A move's process ended before it was ready, or hc refused its launch
  /// ([refused]): a try goes back to Interrupted (ruling 2), a move from
  /// Ended back there, your move's process that ended to Ended
  /// (`pause_row_stop_test.dart:138`), and everything else to Paused, its
  /// line saying why (Q2, S147 r3).
  static void moveFailed(_Step s, MoveRec move, {required bool refused}) {
    s.moveRec(move.copyWith(phase: MovePhase.failed));
    s.moveFailed = true;
    // What its launch took waits for the next, unless newer came meanwhile.
    final choices = s.record.choices;
    s.record = s.record.copyWith(
      choices: choices.copyWith(
        pick: choices.pick ?? move.pick,
        role: choices.role ?? move.role,
      ),
    );
    if (move.kind == MoveKind.tryAgain) return;
    s.closeInterruption();
    if (move.from is Ended ||
        !s.record.hasSession ||
        (!refused && s.record.cause.who == Asker.you)) {
      s.record = s.record.copyWith(
        pauses: [
          for (final it in s.record.pauses)
            if (it.phase != PausePhase.done) it,
        ],
      );
      return;
    }
    final cause = switch (move.from) {
      Paused(:final cause) => cause,
      _ => PauseCause.server,
    };
    if (s.record.donePause?.pausedFor != cause) {
      s.pause(
        PauseRec(
          s.id(),
          attempt: s.record.attempt,
          cause: cause,
          goal: PauseGoal.paused,
          phase: PausePhase.done,
        ),
      );
    }
  }

  /// A move goes on by its records: its old terminal's end, its note's or
  /// its pick's ask, a turn's failure.
  static void _moves(_Step s) {
    final move = s.record.openMove;
    if (move == null) return;
    final live = s.record.liveTerminal;
    switch (move.step) {
      case MoveStep.stopping:
        if (live == null || live.address != move.stops) {
          _Commands.launch(s);
        }
      case MoveStep.launching || MoveStep.joining:
        break;
      case MoveStep.typing:
        final what = move.kind == MoveKind.pick
            ? Typing.pick
            : Typing.resumeNote;
        final ask = s.record.asks
            .where((it) => it.what == what && it.attempt == move.attempt)
            .lastOrNull;
        if (live == null) {
          s.moveRec(move.copyWith(phase: MovePhase.failed));
        } else if ((s.record.openInterruption?.id ?? 0) > move.id) {
          // A turn failed while it typed: Interrupted again.
          s.moveRec(move.copyWith(phase: MovePhase.over));
        } else if (move.kind == MoveKind.tryAgain) {
          if (s.record.turns.any((it) => it.typed && it.id > move.id)) {
            // A turn a typing began, its note's or another's: the try
            // got through.
            s.moveRec(move.copyWith(phase: MovePhase.done));
            s.cause = const Cause(Asker.agent, 'a turn began');
          } else if (ask == null || !ask.open) {
            s.moveRec(move.copyWith(phase: MovePhase.failed));
          }
        } else if (ask == null || !ask.open) {
          s.moveRec(move.copyWith(phase: MovePhase.done));
        }
    }
  }

  /// An ask's outcome carries its operation: a held batch, a compaction,
  /// your pick.
  static void _asks(_Step s) {
    for (final batch in s.record.batches.toList()) {
      if (batch.phase != BatchPhase.asked) continue;
      final ask = s.record.asks.where((it) => it.id == batch.ask).firstOrNull;
      if (ask != null &&
          (ask.phase == AskPhase.refused || ask.phase == AskPhase.lost)) {
        // Refused, it waits for the next ready on that terminal (A5).
        s.batch(
          batch.copyWith(
            phase: BatchPhase.waiting,
            ask: null,
            waitsOn: ask.terminal,
            waitsAfter: s.record.terminalAt(ask.terminal)?.readies ?? 0,
          ),
        );
      }
    }
    for (final compaction in s.record.compactions.toList()) {
      if (compaction.ask == null || !compaction.open) continue;
      final ask = s.record.asks
          .where((it) => it.id == compaction.ask)
          .firstOrNull;
      switch (ask?.phase) {
        case AskPhase.typed || AskPhase.answered
            when compaction.phase == CompactionPhase.asked:
          s.compaction(compaction.copyWith(phase: CompactionPhase.typed));
        case AskPhase.refused || AskPhase.lost:
          s.compaction(
            compaction.copyWith(phase: CompactionPhase.refused, deadline: null),
          );
        default:
          break;
      }
    }
    // A pick whose typing didn't go in goes back to what waits, for the
    // next ready, unless a newer choice came meanwhile.
    final pick = s.record.asks.where((it) => it.what == Typing.pick).lastOrNull;
    final choices = s.record.choices;
    if (pick != null &&
        pick.phase == AskPhase.refused &&
        !pick.superseded &&
        pick.pick != null &&
        pick.id > choices.pickFrom) {
      s.record = s.record.copyWith(
        choices: choices.copyWith(
          pick: pick.pick,
          pickWaitsOn: pick.terminal,
          pickWaitsAfter: s.record.terminalAt(pick.terminal)?.readies ?? 0,
          pickFrom: pick.id,
        ),
      );
    }
  }

  /// A compaction goes in at its moment, and ends once the agent rested
  /// after working on it.
  static void _compactions(_Step s) {
    final live = s.record.liveTerminal;
    for (final it in s.record.compactions.toList()) {
      if (!it.open || live == null || it.terminal != live.address) continue;
      switch (it.phase) {
        case CompactionPhase.owed:
          final marked = s.record.openPause?.marked ?? false;
          final ready = it.cause == CompactionFor.role
              ? s.record.settledWith(held: 0)
              : s.record.settled;
          if (!marked && ready) {
            final ask = _Commands.typeIn(s, live.address, Typing.compact);
            s.compaction(
              it.copyWith(
                phase: CompactionPhase.asked,
                ask: ask,
                typedAt: s.now,
                reportsAt: s.record.liveTerminal!.reports,
                // Its /compact went in: no skip waits for it.
                deadline: null,
              ),
            );
          }
        case CompactionPhase.asked || CompactionPhase.typed:
          if (s.record.restedAfter(it)) {
            s.compaction(
              it.copyWith(phase: CompactionPhase.compacted, deadline: null),
            );
          }
        default:
          break;
      }
    }
  }

  /// A pause goes on: its turn's end, its check, its compaction, its mark,
  /// its stop.
  static void _pauses(_Step s) {
    final pause = s.record.openPause;
    if (pause == null) return;
    final record = s.record;
    // Its session came: no NoSession waits for it any more.
    if (pause.deadline?.move is NoSession && record.hasSession) {
      s.pause(pause.copyWith(deadline: null));
      return;
    }
    final live = record.liveTerminal;
    if (live == null) {
      final closed = record.latestTerminal;
      final ends = switch (closed?.phase) {
        TerminalPhase.ended => pause.marked,
        TerminalPhase.lost => record.hasSession,
        _ => false,
      };
      if (ends) {
        _pauseEnds(s, pause);
      } else {
        end(s);
      }
      return;
    }
    // A pause takes the interruption of a turn that failed under it.
    if (record.openInterruption != null) s.closeInterruption();
    // A turn called it off: the weekly pause leaves a working agent.
    if (pause.cause == PauseCause.weekly &&
        pause.goal != PauseGoal.archived &&
        !pause.marked &&
        pause.compaction == null &&
        record.turns.any((it) => it.id > pause.id)) {
      s.pause(pause.copyWith(phase: PausePhase.cancelled, deadline: null));
      s.cause = const Cause(Asker.agent, 'a turn called off the weekly pause');
      return;
    }
    switch (pause.step) {
      case PauseStep.turnEnd:
        // A compaction's end, and a start's first report, come first.
        final own = record.ownStand;
        if (own is! Compacting &&
            own is! Starting &&
            record.hasSession &&
            record.settledWith(held: 0, failed: true)) {
          if (pause.compacted) {
            _Commands.mark(s, pause);
          } else {
            s.pause(pause.copyWith(step: PauseStep.compaction));
            s.effect(CheckPauseCompaction(pause.attempt));
          }
        }
      case PauseStep.compaction:
        if (pause.compaction case final id?) {
          final compaction = record.compactions
              .where((it) => it.id == id)
              .firstOrNull;
          if (compaction == null || !compaction.open) {
            // Its compaction ran, or didn't go in: it marks at its turn's
            // end, once what came meanwhile has had its turn.
            s.pause(
              pause.copyWith(
                step: PauseStep.turnEnd,
                compaction: null,
                compacts: null,
                compacted: true,
              ),
            );
          }
        } else if (pause.compacts == true) {
          final ask = _Commands.typeIn(s, live.address, Typing.compact);
          final id = s.id();
          s.compaction(
            CompactionRec(
              id,
              attempt: pause.attempt,
              cause: CompactionFor.pause,
              phase: CompactionPhase.asked,
              terminal: live.address,
              ask: ask,
              typedAt: s.now,
              reportsAt: live.reports,
            ),
          );
          s.pause(pause.copyWith(compaction: id));
        } else if (pause.compacts == false) {
          _Commands.mark(s, pause);
        }
      case PauseStep.stop:
        break;
    }
  }

  /// Its pause's stop: it goes to its goal.
  static void _pauseEnds(_Step s, PauseRec pause) {
    s.closeInterruption();
    s.pause(pause.copyWith(phase: PausePhase.done, deadline: null));
    if (pause.goal == PauseGoal.resume &&
        !(s.world.projectHeld && pause.cause != PauseCause.rename)) {
      _Commands.resumeFrom(s, Paused(pause.cause));
    }
  }

  /// Its process ended under a pause, or with no session: Ended.
  static void end(_Step s) {
    if (s.record.openPause case final pause?) {
      s.pause(pause.copyWith(phase: PausePhase.cancelled, deadline: null));
    }
    s.closeInterruption();
  }

  /// A pause found no session: its agent's terminal ends.
  static void _ended(_Step s) {
    final pause = s.record.pauses.lastOrNull;
    final live = s.record.liveTerminal;
    if (pause?.phase == PausePhase.ended && live != null) {
      s.effect(EndTerminal(live.address));
      s.terminal(
        live.copyWith(phase: TerminalPhase.dropped, closedSeq: s.id()),
      );
    }
  }

  /// Its latest terminal closed with no move or pause to take it: its end,
  /// or a loss with its session kept, Interrupted with auto resume.
  static void _terminalClosed(_Step s) {
    final record = s.record;
    final t = record.latestTerminal;
    if (t == null ||
        t.live ||
        record.openMove != null ||
        record.openPause != null ||
        record.moves.any((it) => it.took == t.id) ||
        record.pauses.any((it) => it.took == t.id)) {
      return;
    }
    if (t.phase != TerminalPhase.lost || !record.hasSession) {
      s.closeInterruption();
      return;
    }
    final closed = t.closedSeq ?? 0;
    final since = [
      ...record.interruptions,
      ...record.moves,
      ...record.pauses,
    ].any((it) => it.id > closed);
    if (record.openInterruption == null && !since) {
      s.interruption(
        InterruptionRec(
          s.id(),
          interruption: Interruption(
            cause: InterruptionCause.unknown,
            since: s.now,
            lastAt: s.now,
            attempt: 0,
            nextTryAt: s.now,
          ),
        ),
      );
    }
  }

  /// A later turn got through: the interruption before it closes.
  static void _turnEnded(_Step s) {
    final open = s.record.openInterruption;
    if (open == null) return;
    if (s.record.turns.any(
      (it) => it.id > open.id && it.phase == TurnPhase.ended,
    )) {
      s.closeInterruption();
    }
  }

  /// Held batches go in, one held typing at a time, as it comes to a
  /// typing stand; one refused at its next ready (A5).
  static void _held(_Step s) {
    final record = s.record;
    final live = record.liveTerminal;
    final stand = s.stand;
    if (live == null ||
        (stand is! Running && stand is! Interrupted && stand is! Stopped) ||
        record.liveAsks.any((it) => it.what == Typing.held)) {
      return;
    }
    for (final batch in record.batches) {
      final ready = switch (batch.phase) {
        BatchPhase.collecting => true,
        BatchPhase.waiting =>
          live.address != batch.waitsOn || live.readies > batch.waitsAfter,
        _ => false,
      };
      if (!ready) continue;
      final ask = _Commands.typeIn(
        s,
        live.address,
        Typing.held,
        batch: batch.id,
      );
      s.batch(batch.copyWith(phase: BatchPhase.asked, ask: ask));
      return;
    }
  }

  /// At rest, what waits for it: its role's Start fresh, a role, a
  /// relaunch, then a pick; a launch never while a background task runs or
  /// a rename holds its project.
  static void _pending(_Step s) {
    final record = s.record;
    if (s.stand is! Running ||
        !record.settled ||
        record.openMove != null ||
        record.openPause != null) {
      return;
    }
    final choices = record.choices;
    final live = record.liveTerminal!;
    final launches =
        record.hasSession && !s.world.projectHeld && live.tasks.isEmpty;
    if (choices.fresh && launches) {
      s.pass();
      _Commands._open(
        s,
        MoveKind.fresh,
        from: const Running(),
        step: MoveStep.stopping,
        stops: live.address,
      );
      s.cause = const Cause(Asker.server, 'its role starts fresh');
      s.record = s.record.copyWith(choices: choices.copyWith(fresh: false));
      s.effect(EndTerminal(live.address));
    } else if ((choices.role != null || choices.relaunch != null) && launches) {
      s.pass();
      _Commands._open(
        s,
        MoveKind.relaunch,
        from: const Running(),
        step: MoveStep.stopping,
        stops: live.address,
      );
      s.cause = choices.role != null
          ? Cause(Asker.you, 'role ${choices.role!.role ?? 'none'}')
          : Cause(Asker.server, choices.relaunchWhy ?? 'relaunch');
      s.effect(EndTerminal(live.address));
    } else if (record.pending.pick case final pick? when !record.pickWaits) {
      final attempt = s.pass();
      _Commands._open(
        s,
        MoveKind.pick,
        from: const Running(),
        step: MoveStep.typing,
        pick: pick,
      );
      s.cause = Cause(Asker.you, '${pick.model} ${pick.effort}');
      s.record = s.record.copyWith(
        choices: s.record.choices.copyWith(pick: null, pickWaitsOn: null),
      );
      _Commands.typeIn(
        s,
        live.address,
        Typing.pick,
        attempt: attempt,
        pick: pick,
      );
    }
  }
}
