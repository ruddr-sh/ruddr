part of 'agent_machine.dart';

/// A restart (A4), in two parts. The restore: the records come back as
/// stored ([AgentRecord.fromJson]), and each stored wait is armed again for
/// what's left of it. Then squaring them with hc, in ordinary steps: its
/// live terminal found, by address, and told hc's word, or lost under the
/// loss clause; a launch still waiting found by its label and adopted as
/// hc's answer, its wait armed then. No open ask is typed again, but one hc
/// was never asked to type ([AskRec.unhanded]; S938).
abstract final class _Recovery {
  static void apply(_Step s, Recovered move) {
    // The restore: each wait's timer, armed again for what's left of it;
    // hc back while the server ran, its timers run still.
    if (move.restart) {
      for (final deadline in s.record.deadlines) {
        final left = deadline.at.difference(s.now);
        s.effect(After(left.isNegative ? Duration.zero : left, deadline.move));
      }
      // What a server before S168 held for it, on disk alone, is held as
      // its own holds are, kept already (S168).
      if (s.stand is! Ended) {
        for (var i = 0; i < move.held; i++) {
          _Commands.hold(s, yours: true, kept: true);
        }
      }
      _windowUnproven(s);
    }
    _heldGoesIn(s, restart: move.restart);
    // hc back: a `/compact` it refused goes in at its next chance, as
    // before (S168), and waits no more for a ready that may never come (S708):
    // a role's alone keeps its own wait.
    for (final it in s.record.compactions.toList()) {
      if (it.phase == CompactionPhase.owed && it.waitsAfter != 0) {
        s.compaction(
          it.copyWith(
            waitsAfter: 0,
            deadline: it.asked(CompactionFor.role) ? it.deadline : null,
          ),
        );
      }
    }
    final live = s.record.liveTerminal;
    if (live != null) {
      final found = move.terminals
          .where((it) => it.address == live.address)
          .firstOrNull;
      if (found == null) {
        _lost(s, live, move);
      } else {
        _found(s, live, found, restart: move.restart);
      }
      return;
    }
    _settleEnd(s, move);
    _waiting(s, move);
  }

  /// What's held for it, whose typing hc refused, or the server before as it
  /// stopped, goes in at its next chance, as a `/compact` does, and waits no
  /// more for a ready that one at rest may never give (S938). So does, at a
  /// [restart], what that server was about to type and never asked hc to
  /// ([AskRec.unhanded]).
  static void _heldGoesIn(_Step s, {required bool restart}) {
    final unhanded = {
      if (restart)
        for (final ask in s.record.asks)
          if (ask.unhanded) ask.id: ask,
    };
    for (final ask in unhanded.values) {
      s.ask(_Handle.notTyped(ask));
    }
    for (final batch in s.record.batches.toList()) {
      if (batch.phase == BatchPhase.asked) {
        if (unhanded[batch.ask] case final ask?) {
          s.batch(
            batch.refusedOn(ask.terminal, readies: 0, blocked: false),
          );
        }
      } else if (batch.phase == BatchPhase.waiting && batch.waitsAfter != 0) {
        s.batch(batch.copyWith(waitsAfter: 0));
      }
    }
  }

  /// Its live terminal's last window typed, whose output no server heard,
  /// is typed again after its next ready, as one hc refused (S596, round
  /// 1): its lane and hc's answer went with the server that stopped, or its
  /// output came while none ran, which a tail that starts at the
  /// transcript's end never reads. Typed again, its output tells it.
  static void _windowUnproven(_Step s) {
    final live = s.record.liveTerminal;
    if (live == null) return;
    final last = s.record.asks
        .where((it) => it.what == Typing.window && it.terminal == live.address)
        .lastOrNull;
    final window = last?.window;
    if (last == null ||
        window == null ||
        last.phase == AskPhase.refused ||
        live.windows?.of(window.model) == window.tokens) {
      return;
    }
    s.ask(last.copyWith(phase: AskPhase.refused));
  }

  /// Its latest terminal's end, recorded before S213 with no word of whose
  /// it was ([TerminalRec.ownEnd]): hc's, on that terminal finished, while
  /// hc lists it, says, its exit code with it, so a stop its program made
  /// itself stands as it stood (S213).
  static void _settleEnd(_Step s, Recovered move) {
    final t = s.record.latestTerminal;
    if (t == null || t.phase != TerminalPhase.ended || t.ownEnd != null) {
      return;
    }
    final found = move.finished
        .where((it) => it.address == t.address)
        .firstOrNull;
    if (found == null) return;
    s.terminal(t.copyWith(ownEnd: !found.killed, exitCode: found.exitCode));
  }

  /// hc's word on [terminal], as hc tells it again: its status and asks, its
  /// first status its launch's join, its error dated while it lasts. Back
  /// after a lost connection, with [heard], it counts as a report; so does
  /// its work found by a start, which tells it worked since what the server
  /// before typed into it (S750).
  static void _word(
    _Step s,
    TerminalRec terminal,
    HcTerminal found, {
    bool heard = false,
  }) {
    final status = found.status;
    final known = status != AgentState.unknown;
    // Found at rest, it has been ready, as a report says (SPEC §8.3): what
    // waits for its first ready goes in.
    final first =
        terminal.readies == 0 &&
        (status == AgentState.idle || status == AgentState.done);
    // At rest or at work since it was last heard, as a report says: a
    // rest after a `/compact`'s work while hc was away proves it
    // (compaction.md, One path), its shells running or not.
    bool resting(AgentState? it, bool shells) =>
        it == AgentState.idle ||
        it == AgentState.done ||
        (it == AgentState.working && shells);
    final rests = resting(status, found.shells);
    final works = status == AgentState.working && !found.shells;
    // A record as stored keeps no word of hc's, only what it last counted.
    final was = heard
        ? resting(terminal.status, terminal.shells)
        : terminal.lastReady > terminal.lastWorking;
    final moved = heard && known && rests && !was || works && was;
    final reports = moved ? terminal.reports + 1 : null;
    s.terminal(
      _Handle.waits(terminal, found.waitsFor, status, s.now).copyWith(
        status: status,
        reports: reports,
        lastReady: rests && moved ? reports : null,
        lastWorking: works && moved ? reports : null,
        asks: found.asks,
        shells: found.shells,
        // Back to work from a wait on you while hc was away, or while no
        // server ran, by hc's date (S404).
        backAt: terminal.returnsAt(
          status,
          asks: found.asks,
          since: found.since,
          now: s.now,
        ),
        // Blocked on its own still, its block's date kept, or, one the
        // server before S213 kept no date of, dated by hc's word, as that
        // server called it (S213).
        blockedAt: switch (status) {
          AgentState.blocked when found.ownBlock =>
            terminal.blockedAt ?? found.since ?? s.now,
          // One it started with, and was answered (S677).
          AgentState.unknown when !terminal.firstStatus => null,
          AgentState.unknown => terminal.blockedAt,
          _ => null,
        },
        // Its agent named its session, maybe while hc was away: a pause
        // waiting for it goes on (§21).
        session: found.named ? true : null,
        named: found.named ? true : null,
        readies: first ? 1 : null,
        firstStatus:
            terminal.firstStatus || (known && status != AgentState.blocked),
        mute: known ? false : null,
        errorSeq: switch (status) {
          AgentState.error => terminal.errorSeq ?? s.id(),
          AgentState.unknown => terminal.errorSeq,
          _ => null,
        },
        // Its error's date kept, or, one the server before S213 kept no
        // date of, dated by hc's word, as that server called it (S213).
        errorAt: switch (status) {
          AgentState.error => terminal.errorAt ?? found.since ?? s.now,
          AgentState.unknown => terminal.errorAt,
          _ => null,
        },
        // Read and looked at again for an error or a block it didn't keep
        // (S219).
        errorRead:
            terminal.errorRead &&
            terminal.errorSeq != null &&
            (status == AgentState.error || status == AgentState.unknown),
        blockLooked:
            terminal.blockLooked &&
            terminal.blockedAt != null &&
            ((status == AgentState.blocked && found.ownBlock) ||
                status == AgentState.unknown),
      ),
    );
  }

  /// A launch a server before stored with less: since when it starts, its
  /// terminal's own start, [createdAt] (S677), and its wait, as a server
  /// before S604 armed a first launch's alone, what's left of it from then.
  static void _armSilent(_Step s, String address, DateTime createdAt) {
    if (s.record.terminalAt(address)?.firstStatus ?? true) return;
    for (final it in s.record.launches.toList()) {
      if (it.terminal != address ||
          it.phase != LaunchPhase.launched ||
          !it.waits) {
        continue;
      }
      final since = it.copyWith(at: it.at ?? createdAt);
      if (it.deadline != null) {
        if (it.at == null) s.launch(since);
        continue;
      }
      final due = createdAt.add(s.world.waits.noStatus).difference(s.now);
      s.launch(
        since.copyWith(
          deadline: s.arm(
            due.isNegative ? Duration.zero : due,
            NoStatus(it.attempt),
          ),
        ),
      );
    }
  }

  static void _found(
    _Step s,
    TerminalRec live,
    HcTerminal found, {
    required bool restart,
  }) {
    _word(s, live, found, heard: !restart);
    if (restart) _armSilent(s, live.address, found.createdAt);
    // Its stored tasks are what a server before last read: no launch at its
    // rest goes by them until this server reads its transcript (S239).
    if (restart) {
      s.terminal(s.record.terminalAt(live.address)!.copyWith(tasksRead: false));
    }
    final record = s.record;
    final rests =
        found.status == AgentState.idle || found.status == AgentState.done;
    // hc back while the server ran: nothing of its went, its records
    // stand (S168); but a stop under way is asked again, its call maybe
    // gone with hc's connection, as before (choice_reconnect_test).
    if (!restart) {
      if (record.waitsForEnd) s.effect(EndTerminal(live.address));
      return;
    }
    // A `/compact` asked but never handed to hc went with the server's
    // lane: it goes in again at its moment, whoever asked it, but a
    // pause's, whose pause goes on without it. One handed stays as it was,
    // open until its proof or its limit (compaction.md, A restart reads
    // every record as it was).
    for (final it in record.compactions.toList()) {
      if (it.terminal == live.address &&
          it.phase == CompactionPhase.asked &&
          !it.handed) {
        s.compaction(_Handle.compactBack(it, 0));
      }
    }
    if (rests) {
      // Its turns ended while the server was down: hc says it rests, as
      // before, when what the server typed was its memory's alone.
      for (final it in record.liveTurns.toList()) {
        if (it.terminal == live.address) {
          s.turn(it.copyWith(phase: TurnPhase.ended));
        }
      }
    }
    if (record.endsForGood) {
      s.effect(EndTerminal(live.address));
      return;
    }
    if (record.openMove case final move?) {
      switch (move.step) {
        case MoveStep.stopping:
          s.effect(EndTerminal(live.address));
        case MoveStep.typing:
          final what = move.kind == MoveKind.pick
              ? Typing.pick
              : Typing.resumeNote;
          // Its ask still open waits for a report: never typed again.
          if (!record.liveAsks.any(
            (it) => it.what == what && it.attempt == move.attempt,
          )) {
            _Commands.typeIn(
              s,
              live.address,
              what,
              attempt: move.attempt,
              pick: move.pick,
            );
          }
        case MoveStep.launching || MoveStep.joining:
          break;
      }
    }
    if (record.openPause case final pause?) {
      if (pause.marked) {
        s.effect(EndTerminal(live.address));
        return;
      }
      // Whoever pulled it, it goes on (S685): what you asked to stop stops,
      // whatever restarts in between. Its compaction handed to hc stays
      // open till its proof or its limit, its deadline as it was, as every
      // record a restart reads (compaction.md, One path): the pause goes on
      // from it. Else it asks its turn's end again: what the server typed
      // went with it, its compaction's asks back to what waits above.
      final handed = s.record.pauseCompaction?.handed ?? false;
      if (!handed) {
        s.pause(
          pause.copyWith(
            step: PauseStep.turnEnd,
            compacts: null,
            compaction: null,
            // Who watched its step went with the server too: asked again
            // (S699).
            asksStep: false,
            stepOver: false,
            cutting: false,
          ),
        );
      }
    }
  }

  /// Its live terminal went with the server, or while hc was away: lost,
  /// as hc's report says. One a move was joining on went before its first
  /// report, which ends the move, nothing launched again, at a restart too
  /// (S168, today's behaviour: the coordinator's ruling, a terminal gone
  /// before its first report is Ended). But one that Resume all, or the
  /// machine's restart, let go of, whose terminal went with hc while no
  /// server ran, launches again, as one whose launch hc hadn't answered
  /// does: this machine restarted before it was back (S700, the
  /// coordinator's ruling). One whose session a process holds still isn't
  /// run twice.
  static void _lost(_Step s, TerminalRec live, Recovered move) {
    final again = move.restart && !move.sessionHeld && s.record.joinsLetGo;
    _Reports.report(s, TerminalLost(live.address));
    if (again) _Commands.launch(s);
  }

  /// No terminal: a launch still waiting for hc's answer finds its
  /// terminal by its label, or one made after it began.
  static void _waiting(_Step s, Recovered move) {
    final record = s.record;
    HcTerminal? ofAttempt(
      int attempt,
      DateTime? boundary, {
      bool unlabelled = false,
    }) => move.terminals
        .where(
          (it) =>
              it.attempt == attempt ||
              (it.attempt == null &&
                  (unlabelled ||
                      (boundary != null && it.createdAt.isAfter(boundary)))),
        )
        .firstOrNull;
    // A terminal of [launch] that finished while its answer was away, by
    // its `ruddr.try` label: that launch's end, as hc's word of it would
    // have been, never a later launch's of the same attempt (S147).
    bool endedOf(LaunchRec? launch) {
      if (launch == null ||
          !launch.waits ||
          (launch.phase != LaunchPhase.sent &&
              launch.phase != LaunchPhase.lost)) {
        return false;
      }
      final found = move.finished
          .where((it) => it.launch == launch.id)
          .firstOrNull;
      if (found == null) return false;
      _Reports.report(
        s,
        AttemptEnded(
          launch.attempt,
          terminal: found.address,
          launch: launch.id,
          exitCode: found.exitCode,
          killed: found.killed,
        ),
      );
      return true;
    }

    if (record.starting case final first?) {
      // A bring-in's wait is taken up.
      if (first.comingIn != null) return;
      // Its first launch's: one with no label, as a server before the
      // label launched it, is its own, as nothing older is its chat's
      // (S168: its record may be younger than it, made from its row).
      final found = ofAttempt(first.attempt, null, unlabelled: true);
      if (found != null) {
        _adopt(s, first.attempt, found);
      } else if (endedOf(first)) {
        // It ended as hc was away: its failure stands.
      } else if (move.restart && first.phase == LaunchPhase.sent) {
        // Its answer was still due as the server stopped, and hc shows
        // nothing of it: it never reached hc. It ends at once, its session
        // free (S168, the coordinator's ruling: today's behaviour).
        s.launch(first.copyWith(over: true, deadline: null));
      } else {
        // Its answer lost while the server ran: it waits for its terminal.
        // One lost already keeps its stored wait.
        _Reports.report(s, LaunchLost(first.attempt));
      }
      return;
    }
    final moving = record.openMove;
    if (moving == null || moving.step != MoveStep.launching) return;
    final boundary = moving.from is Ended ? record.endedAt : record.pausedAt;
    final found = ofAttempt(moving.attempt, boundary);
    final launch = record.launchOf(moving.attempt);
    if (found != null) {
      _adopt(s, moving.attempt, found);
    } else if (endedOf(launch)) {
      // It ended as hc was away: its move fails, never launched again.
    } else if (move.sessionHeld) {
      // Its session runs elsewhere: it may be this launch's agent, which
      // hc hasn't told of yet, so its terminal is awaited as one whose
      // answer was lost (S763).
      if (launch != null &&
          !launch.over &&
          launch.deadline == null &&
          (launch.phase == LaunchPhase.sent ||
              launch.phase == LaunchPhase.lost)) {
        s.launch(
          launch.copyWith(
            phase: LaunchPhase.lost,
            deadline: s.arm(
              s.world.waits.noTerminal,
              NoTerminal(launch.attempt),
            ),
          ),
        );
      }
    } else {
      if (launch != null) s.launch(launch.copyWith(over: true, deadline: null));
      // One Pause all met on its way isn't launched to be stopped: it's
      // paused as it is (S696). Nor is one another agent was picked in place
      // of: its move goes to that one (S746).
      if (!(record.openPause?.onItsWay ?? false) &&
          record.pickedMeanwhile == null) {
        _Commands.launch(s);
      }
    }
  }

  /// A terminal of the attempt, found: hc's answer to its launch, the
  /// version it launched on by its label (S147), then its word.
  static void _adopt(_Step s, int attempt, HcTerminal found) {
    _Reports.report(s, Launched(attempt, found.address));
    if (s.record.liveTerminal?.address != found.address) return;
    if (found.version case final version?) {
      _Reports.report(s, VersionRead(found.address, version, launched: true));
    }
    _word(s, s.record.liveTerminal!, found);
  }
}
