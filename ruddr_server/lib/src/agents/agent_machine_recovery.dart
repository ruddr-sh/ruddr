part of 'agent_machine.dart';

/// A restart (A4), in two parts. The restore: the records come back as
/// stored ([AgentRecord.fromJson]), and each stored wait is armed again for
/// what's left of it. Then squaring them with hc, in ordinary steps: its
/// live terminal found, by address, and told hc's word, or lost under the
/// loss clause; a launch still waiting found by its label and adopted as
/// hc's answer, its wait armed then. No open ask is typed again.
abstract final class _Recovery {
  static void apply(_Step s, Recovered move) {
    // The restore: each wait's timer, armed again for what's left of it.
    for (final deadline in s.record.deadlines) {
      final left = deadline.at.difference(s.now);
      s.effect(After(left.isNegative ? Duration.zero : left, deadline.move));
    }
    final live = s.record.liveTerminal;
    if (live != null) {
      final found = move.terminals
          .where((it) => it.address == live.address)
          .firstOrNull;
      if (found == null) {
        _lost(s, live, move);
      } else {
        _found(s, live, found);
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
    s.terminal(
      terminal.copyWith(
        status: status,
        asks: found.asks,
        firstStatus: terminal.firstStatus || known,
        errorSeq: switch (status) {
          AgentState.error => terminal.errorSeq ?? s.id(),
          AgentState.unknown => terminal.errorSeq,
          _ => null,
        },
      ),
    );
  }

  static void _found(_Step s, TerminalRec live, HcTerminal found) {
    _word(s, live, found);
    final record = s.record;
    final rests =
        found.status == AgentState.idle || found.status == AgentState.done;
    if (rests) {
      // Its compaction ended while the server was down.
      for (final it in record.compactions.toList()) {
        if (it.cause != CompactionFor.pause &&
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

  /// Its live terminal went with the server: lost, as hc's report says. A
  /// move joining on it launches again, unless a process holds its
  /// session.
  static void _lost(_Step s, TerminalRec live, Recovered move) {
    final joining = switch (s.record.openMove) {
      final MoveRec it when it.step == MoveStep.joining => it,
      _ => null,
    };
    _Reports.report(s, TerminalLost(live.address));
    if (joining == null) return;
    final launch = s.record.launchOf(joining.attempt);
    if (launch == null) return;
    if (move.sessionHeld) {
      s.launch(
        launch.copyWith(
          phase: LaunchPhase.lost,
          terminal: null,
          deadline: null,
        ),
      );
      s.moveRec(joining.copyWith(step: MoveStep.launching, lost: true));
    } else {
      s.launch(launch.copyWith(over: true, deadline: null));
      _Commands.launch(s);
    }
  }

  /// No terminal: a launch still waiting for hc's answer finds its
  /// terminal by its label, or one made after it began.
  static void _waiting(_Step s, Recovered move) {
    final record = s.record;
    HcTerminal? ofAttempt(int attempt, DateTime? boundary) => move.terminals
        .where(
          (it) =>
              it.attempt == attempt ||
              (it.attempt == null &&
                  boundary != null &&
                  it.createdAt.isAfter(boundary)),
        )
        .firstOrNull;
    if (record.starting case final first?) {
      // A bring-in's wait is taken up.
      if (first.comingIn != null) return;
      final found = ofAttempt(first.attempt, record.since);
      if (found != null) {
        _adopt(s, first.attempt, found);
      } else {
        // Its answer, if it was still due, went with the server: it waits
        // for its terminal. One lost already keeps its stored wait.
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
