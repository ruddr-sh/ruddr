part of 'agent_machine.dart';

/// A restart (A4), in two parts. The restore: the records come back as
/// stored ([AgentRecord.fromJson]), and each stored wait is armed again for
/// what's left of it. Then squaring them with hc, in ordinary steps: its
/// live terminal found, by address, and told hc's word, or lost under the
/// loss clause; a launch still waiting found by its label and adopted as
/// hc's answer, its wait armed then. No open ask is typed again.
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
          _Commands.hold(s, kept: true);
        }
      }
    }
    // hc back: a `/compact` it refused goes in at its next chance, as
    // before (S168).
    for (final it in s.record.compactions.toList()) {
      if (it.phase == CompactionPhase.owed && it.waitsAfter != 0) {
        s.compaction(it.copyWith(waitsAfter: 0));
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
        _found(s, live, found, restart: move.restart, kept: move.kept);
      }
      return;
    }
    _waiting(s, move);
  }

  /// hc's word on [terminal], as hc tells it again: its status and asks, its
  /// first status its launch's join, its error dated while it lasts.
  static void _word(_Step s, TerminalRec terminal, HcTerminal found) {
    final status = found.status;
    final known = status != AgentState.unknown;
    // Found at rest, it has been ready, as a report says (SPEC §8.3): what
    // waits for its first ready goes in.
    final first =
        terminal.readies == 0 &&
        (status == AgentState.idle || status == AgentState.done);
    s.terminal(
      terminal.copyWith(
        status: status,
        asks: found.asks,
        // Its agent named its session, maybe while hc was away: a pause
        // waiting for it goes on (§21).
        session: found.named ? true : null,
        named: found.named ? true : null,
        readies: first ? 1 : null,
        firstStatus: terminal.firstStatus || known,
        errorSeq: switch (status) {
          AgentState.error => terminal.errorSeq ?? s.id(),
          AgentState.unknown => terminal.errorSeq,
          _ => null,
        },
      ),
    );
  }

  /// The compactions S165 kept open as the server stopped, taken up on
  /// [live] as they stood (S168): asked or frozen, owed, its frozen
  /// command's foci kept; handed, its `/compact` asked, whether it went in
  /// told by its evidence, else the lane's settling, as an answer hc lost.
  /// One compaction answers them all, each focus in order, as asks join one
  /// open; what comes for its agent waits behind its coordinator's. A
  /// record takes them up once.
  static void _takeUp(_Step s, TerminalRec live, List<KeptCompaction> kept) {
    final running = switch (s.stand) {
      Running() || Compacting() => true,
      _ => false,
    };
    if (!running || s.record.compactions.any((it) => it.kept != null)) {
      return;
    }
    for (final it in kept) {
      final open = s.record.compactions
          .where(
            (each) =>
                each.open &&
                each.cause != CompactionFor.pause &&
                each.terminal == live.address,
          )
          .lastOrNull;
      if (open != null) {
        s.compaction(
          open.copyWith(
            cause: it.cause == CompactionFor.member
                ? CompactionFor.member
                : null,
            foci: [...open.foci, ...it.foci],
          ),
        );
        continue;
      }
      final attempt = s.pass();
      int? ask;
      if (it.handed) {
        ask = s.id();
        s.ask(
          AskRec(
            ask,
            what: Typing.compact,
            terminal: live.address,
            at: it.handedAt ?? s.now,
          ),
        );
      }
      s.compaction(
        CompactionRec(
          s.id(),
          attempt: attempt,
          cause: it.cause,
          phase: it.handed ? CompactionPhase.asked : CompactionPhase.owed,
          terminal: live.address,
          ask: ask,
          typedAt: it.handed ? it.handedAt ?? s.now : null,
          reportsAt: live.reports,
          foci: it.foci,
          typedFoci: it.typedFoci,
          handed: it.handed,
          kept: it.key,
        ),
      );
    }
  }

  static void _found(
    _Step s,
    TerminalRec live,
    HcTerminal found, {
    required bool restart,
    List<KeptCompaction> kept = const [],
  }) {
    _word(s, live, found);
    if (restart) _takeUp(s, s.record.liveTerminal!, kept);
    final record = s.record;
    final rests =
        found.status == AgentState.idle || found.status == AgentState.done;
    // hc back while the server ran: nothing of its went, its records
    // stand (S168); but a stop under way is asked again, its call maybe
    // gone with hc's connection, as before (choice_reconnect_test).
    if (!restart) {
      if (record.openMove?.step == MoveStep.stopping ||
          record.openPause?.step == PauseStep.stop) {
        s.effect(EndTerminal(live.address));
      }
      return;
    }
    // Its coordinator's `/compact`, asked but never handed to hc, went with
    // the server's lane: it goes in again at its moment.
    for (final it in record.compactions.toList()) {
      if (it.cause == CompactionFor.member &&
          it.terminal == live.address &&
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
      // Its compaction ended while the server was down; its coordinator's
      // ends on its evidence alone, after a restart too (S175).
      for (final it in record.compactions.toList()) {
        if (it.cause != CompactionFor.pause &&
            it.cause != CompactionFor.member &&
            it.terminal == live.address &&
            (it.phase == CompactionPhase.asked ||
                it.phase == CompactionPhase.typed)) {
          s.compaction(
            it.copyWith(phase: CompactionPhase.compacted, deadline: null),
          );
        }
      }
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
      final again =
          pause.goal == PauseGoal.archived ||
          switch (pause.cause) {
            PauseCause.pauseAll ||
            PauseCause.archive ||
            PauseCause.weekly ||
            PauseCause.rename => true,
            _ => false,
          };
      if (again) {
        // It asks its turn's end again; its compaction's line went with
        // the server.
        if (record.pauseCompaction case final compaction?) {
          s.compaction(
            compaction.copyWith(phase: CompactionPhase.refused, deadline: null),
          );
        }
        s.pause(
          pause.copyWith(
            step: PauseStep.turnEnd,
            compacts: null,
            compaction: null,
          ),
        );
      } else {
        s.pause(pause.copyWith(phase: PausePhase.cancelled, deadline: null));
      }
    }
  }

  /// Its live terminal went with the server, or while hc was away: lost,
  /// as hc's report says. One a move was joining on went before its first
  /// report, which ends the move, nothing launched again, at a restart too
  /// (S168, today's behaviour: the coordinator's ruling, a terminal gone
  /// before its first report is Ended).
  static void _lost(_Step s, TerminalRec live, Recovered move) {
    _Reports.report(s, TerminalLost(live.address));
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
    if (record.starting case final first?) {
      // A bring-in's wait is taken up.
      if (first.comingIn != null) return;
      // Its first launch's: one with no label, as a server before the
      // label launched it, is its own, as nothing older is its chat's
      // (S168: its record may be younger than it, made from its row).
      final found = ofAttempt(first.attempt, null, unlabelled: true);
      if (found != null) {
        _adopt(s, first.attempt, found);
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
    } else if (move.sessionHeld) {
      if (launch != null && launch.phase == LaunchPhase.sent) {
        s.launch(launch.copyWith(phase: LaunchPhase.lost));
      }
    } else {
      if (launch != null) s.launch(launch.copyWith(over: true, deadline: null));
      _Commands.launch(s);
    }
  }

  /// A terminal of the attempt, found: hc's answer to its launch, then its
  /// word.
  static void _adopt(_Step s, int attempt, HcTerminal found) {
    _Reports.report(s, Launched(attempt, found.address));
    if (s.record.liveTerminal case final live?
        when live.address == found.address) {
      _word(s, live, found);
    }
  }
}
