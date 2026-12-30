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
      _up(s);
      _interruptions(s);
      _launches(s);
      _firstMessage(s);
      _pickedMeanwhile(s);
      _moves(s);
      _asks(s);
      _compactions(s);
      _pauses(s);
      _ended(s);
      _inTurn(s);
      _terminalClosed(s);
      _turnEnded(s);
      _limitPast(s);
      _limitLetGo(s);
      _yoursFirst(s);
      if (!s.record.endsForGood) {
        _held(s);
        _pending(s);
      }
      _told(s);
      if (!s.record.endsForGood) {
        _loop(s);
        _goal(s);
        _window(s);
      }
      _versionMoves(s);
      if (identical(record, s.record) && effects == s.effects.length) return;
    }
    throw StateError('the rules never settle after ${s.move.name}');
  }

  /// The line its live terminal owes its agent, of what the terminal before
  /// it ended (S683; [TerminalRec.owesLine]), owed no more once that line's
  /// own line proves it typed: told once, whatever ends this terminal after.
  static void _told(_Step s) {
    final live = s.record.liveTerminal;
    if (live?.owesLine == null) return;
    if (s.record.asks.any(
      (it) =>
          it.what == Typing.resumeNote &&
          it.terminal == live!.address &&
          it.line != null,
    )) {
      s.terminal(live!.copyWith(owesLine: null));
    }
  }

  /// Its session's loop at its own pace, which Claude drops on a resume,
  /// set again with its words once its resumed agent first rests (S532;
  /// goals.md, A resume brings each back as it ran; the coordinator's
  /// answer 1): Running, its move, pause, interruption and compaction over
  /// ([AgentRecord.stand]), and settled, what's held for it and the try's
  /// note in and their turns over, its `/loop` goes in as a turn ask of its
  /// own ([Typing.loop]), once on that terminal, once this server read the
  /// wakes its agent set there, and while its subscription has room, as
  /// any typing of Ruddr's own. Owed no more once its line proves it typed,
  /// or its agent set a wake of its own there, its loop back without it
  /// ([TerminalRec.owesLoop]).
  static void _loop(_Step s) {
    final record = s.record;
    final live = record.liveTerminal;
    if (live == null || !live.owesLoop) return;
    final asked = record.asks
        .where((it) => it.what == Typing.loop && it.terminal == live.address)
        .toList();
    if (live.wakes.isNotEmpty || asked.any((it) => it.line != null)) {
      s.terminal(live.copyWith(owesLoop: false));
      return;
    }
    if (asked.isNotEmpty ||
        s.stand is! Running ||
        !record.settled ||
        !live.tasksRead ||
        s.world.subscriptionOut ||
        record.handsOver) {
      return;
    }
    _Commands.typeIn(s, live.address, Typing.loop);
  }

  /// Its session's goal, active as its process ended, which Grok pauses as
  /// it ends, put back going with `/goal resume` once its resumed agent
  /// first rests (S541; goals.md, A resume brings each back as it ran; the
  /// coordinator's answer 3), as its loop is set again ([_loop]): Running,
  /// its move, pause, interruption and compaction over, settled, what's
  /// held for it and the try's note in and their turns over, once on that
  /// terminal, and while its subscription has room. Its transcript tells,
  /// as it's typed, whether that goal stood active then; one that didn't
  /// types nothing. Owed no more once its line proves it typed
  /// ([TerminalRec.owesGoal]).
  static void _goal(_Step s) {
    final record = s.record;
    final live = record.liveTerminal;
    if (live == null || !live.owesGoal) return;
    final asked = record.asks
        .where((it) => it.what == Typing.goal && it.terminal == live.address)
        .toList();
    if (asked.any((it) => it.line != null)) {
      s.terminal(live.copyWith(owesGoal: false));
      return;
    }
    if (asked.isNotEmpty ||
        s.stand is! Running ||
        !record.settled ||
        s.world.subscriptionOut ||
        record.handsOver) {
      return;
    }
    _Commands.typeIn(s, live.address, Typing.goal);
  }

  /// The auto-compact window its settings save for the model it runs on
  /// itself, typed into its running session once that window is another
  /// than the one the session runs with (S596; docs/probes/s596-probe.md).
  /// One saved for every model is never typed: Claude would save it back
  /// as that model's own, which no later change of the one for every model
  /// would reach (S596, round 1, 1 A). A running
  /// Claude takes its settings' windows as it starts, and keeps them, but
  /// by its own `/autocompact`. One that resumes starts with it already
  /// ([TerminalRec.windows]). It goes as a pick's commands go, at rest:
  /// Running, its move, pause, interruption and compaction over, no pick
  /// waiting, whose switch comes first, settled, and while its
  /// subscription has room, as any typing of Ruddr's own; never mid-turn,
  /// nor while it waits on you. Once for each window saved: none while one
  /// asked is open, and none again for the same window, unless it didn't
  /// go in, as hc refused it or its agent was no longer at rest, and then
  /// only after its next ready. Its output proves it ([WindowRead]); one
  /// never proven leaves the session's window as it was.
  static void _window(_Step s) {
    final record = s.record;
    final live = record.liveTerminal;
    if (live == null ||
        s.stand is! Running ||
        record.choices.pick != null ||
        !record.settled) {
      return;
    }
    final saved = s.world.windows;
    if (saved == null) return;
    final model = s.world.model;
    final tokens = model == null ? null : saved.models[model];
    if (tokens == null || live.windows?.of(model) == tokens) return;
    final last = record.asks
        .where((it) => it.what == Typing.window && it.terminal == live.address)
        .lastOrNull;
    if (last != null &&
        (last.open ||
            (last.window == (model: model, tokens: tokens) &&
                (last.phase != AskPhase.refused ||
                    live.readies <= (last.readies ?? 0))))) {
      return;
    }
    if (s.world.subscriptionOut) return;
    _Commands.typeIn(
      s,
      live.address,
      Typing.window,
      window: (model: model, tokens: tokens),
      readies: live.readies,
    );
  }

  /// A version move asked is over once its agent's terminal is (a pause,
  /// an archive, a fresh start or a try on a new process ended it, and its
  /// next launch runs the version installed) or runs its target already
  /// (S147). One admitted goes as the move that launches on it goes, a
  /// relaunch, or its role's fresh start that its work brought too (S782):
  /// settled once that's done, kept failed once it failed, with why, and
  /// cancelled once another move took it over.
  static void _versionMoves(_Step s) {
    final it = s.record.openVersionMove;
    if (it == null) return;
    if (it.phase == VersionPhase.asked) {
      final live = s.record.liveTerminal;
      final running = live?.version;
      // One whose version is unknown for now, as a restart's terminal
      // before its label is read again, stays asked.
      if (live == null ||
          (running != null && !olderVersion(running, it.target))) {
        s.versionMove(it.copyWith(phase: VersionPhase.cancelled));
      }
      return;
    }
    final attempt = it.attempt;
    if (attempt == null) return;
    final move = s.record.moves
        .where(
          (each) =>
              each.kind == MoveKind.relaunch || each.kind == MoveKind.fresh,
        )
        .where((each) => each.attempt == attempt)
        .lastOrNull;
    switch (move?.phase) {
      case MovePhase.done:
        s.versionMove(it.copyWith(phase: VersionPhase.settled));
      case MovePhase.failed:
        s.versionMove(
          it.copyWith(
            phase: VersionPhase.failed,
            why: switch (s.record.launchOf(attempt)?.phase) {
              LaunchPhase.refused => 'hc refused its launch',
              LaunchPhase.notRun =>
                'its rules or its token could not be written',
              LaunchPhase.expired => 'it reported nothing once it launched',
              // Its exit, as hc told it (S147 r3).
              _ => switch (s.record.terminals
                  .where((t) => t.label == attempt && !t.live)
                  .lastOrNull
                  ?.exitCode) {
                final code? =>
                  'it ended before it was ready, with exit code $code',
                null => 'it ended before it was ready',
              },
            },
          ),
        );
      case MovePhase.over:
        s.versionMove(it.copyWith(phase: VersionPhase.cancelled));
      case MovePhase.open || null:
        break;
    }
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

  /// Nothing of an agent stays up under Pause all's hold (S696; §21): one
  /// it met on its way ends as its terminal's up, before anything is typed
  /// into it, its move over; and one held already, whose terminal comes
  /// late, as of a launch whose answer hc lost, is ended as it stands.
  static void _up(_Step s) {
    final record = s.record;
    final live = record.liveTerminal;
    if (live == null) return;
    final pause = record.openPause;
    if (pause == null) {
      if (!record.pausedForAll || record.openMove != null) return;
      s.effect(EndTerminal(live.address));
      s.terminal(
        live.copyWith(phase: TerminalPhase.dropped, closedSeq: s.id()),
      );
      return;
    }
    if (!pause.onItsWay || pause.marked) return;
    if (record.openMove case final move?) _Commands.moveWaits(s, move);
    for (final it in record.launches) {
      if (it.waits) s.launch(it.copyWith(over: true, deadline: null));
    }
    _Commands.mark(s, pause);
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
  /// One ask still unknown is taken as a turn begun (rows 5 to 9). A
  /// compaction owed still, which a pause or a move met, waits for the
  /// terminal that comes back, and goes in first there (compaction-path/p4
  /// A); an agent's end for good closes it (compaction.md, One path).
  static void _loss(_Step s) {
    // An agent called off before its first message comes back no more
    // (S746), and what it owed goes with it.
    final comesBack =
        s.record.openPause != null ||
        (s.record.openMove != null && !s.record.endsNext);
    for (final t in s.record.terminals) {
      if (t.live) continue;
      var unknown = false;
      for (final it in s.record.asks.toList()) {
        if (it.open && it.terminal == t.address) {
          if (it.isTurn && it.phase == AskPhase.asked) unknown = true;
          s.ask(
            it.copyWith(
              phase: AskPhase.lost,
              // What it gives is owed still, until hc's answer tells who typed
              // it that it went in: one refused goes in again (S853).
              owed:
                  it.phase == AskPhase.asked &&
                  s.world.answering.contains(it.terminal),
            ),
          );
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
        if (!it.open || it.terminal != t.address) continue;
        if (comesBack &&
            it.phase == CompactionPhase.owed &&
            it.cause != CompactionFor.pause) {
          s.compaction(
            it.copyWith(
              terminal: null,
              back: true,
              deadline: null,
              tells: null,
              // What refused it went with that terminal: it goes in at the
              // next one's first rest.
              waitsAfter: 0,
            ),
          );
        } else {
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
        // One called for telling nothing still joins once it does (S604).
        case LaunchPhase.launched:
        case LaunchPhase.expired:
          final t = s.record.terminalAt(launch.terminal);
          if (t == null) continue;
          if (t.live && t.mute && _mute(s, move)) {
            continue;
          } else if (t.live && t.firstStatus) {
            s.launch(
              launch.copyWith(phase: LaunchPhase.joined, deadline: null),
            );
            if (move != null &&
                (move.step == MoveStep.launching ||
                    move.step == MoveStep.joining)) {
              _join(s, move, t);
            }
          } else if (!t.live) {
            // Gone before its first report, its process's end or hc's loss
            // of it alike: its move failed, as before (S168, the
            // coordinator's ruling: a terminal gone before its first
            // report ends, today's behaviour over the model's replay). One
            // let go of, which went with hc while no server ran, launched
            // again before this ([_Recovery._lost]; S700).
            s.launch(launch.copyWith(phase: LaunchPhase.ended, deadline: null));
            if (move != null && move.step == MoveStep.joining) {
              moveFailed(s, move, refused: false);
            }
          } else {
            if (move != null && move.step == MoveStep.launching) {
              s.moveRec(move.copyWith(step: MoveStep.joining, lost: false));
            }
            _startWait(s, launch, t, moves: move != null);
          }
        // A relaunch hc refused waits for hc's return, its row paused and
        // marked relaunching, and launches again then (§8.6, as before).
        // One Ruddr couldn't run itself fails at once, as hc's refusal of
        // another move does: nothing of hc's return mends it (S385).
        case LaunchPhase.refused
            when move != null &&
                move.step == MoveStep.launching &&
                move.kind == MoveKind.relaunch:
          break;
        case LaunchPhase.refused || LaunchPhase.notRun || LaunchPhase.ended
            when move != null && move.step == MoveStep.launching:
          moveFailed(s, move, refused: launch.phase != LaunchPhase.ended);
        // Its answer lost, and no terminal of it in all the time a start is
        // given: hc ran nothing (S763). Under Pause all's hold it waits for
        // its resume instead ([_pauses]).
        case LaunchPhase.lost
            when launch.over &&
                s.record.openPause == null &&
                move != null &&
                move.step == MoveStep.launching:
          moveFailed(s, move, refused: true);
        default:
          break;
      }
    }
  }

  /// The start of an agent found mute runs again by itself (S763;
  /// [TerminalRec.mute]): the one of [move], its launch's, or a first one's,
  /// at most [AgentMachine.startsAgainAtMost] times. Whether it does: not
  /// once you stopped or archived it, nor under a pause or another
  /// operation, which ends it itself, while a rename holds its project, nor
  /// while words that went in all the same have their turn, or left work
  /// running, which its transcript tells.
  static bool _mute(_Step s, MoveRec? move) {
    final record = s.record;
    final live = record.liveTerminal!;
    final mutes = (move?.mutes ?? 0) + 1;
    if (mutes > AgentMachine.startsAgainAtMost ||
        record.openPause != null ||
        (move == null && record.openMove != null) ||
        s.world.projectHeld ||
        record.archived ||
        live.endAsked ||
        live.turnOpen ||
        live.holdsLaunch ||
        record.liveTurns.isNotEmpty ||
        record.liveAsks.any((it) => it.isTurn)) {
      return false;
    }
    _Commands.startMuteAgain(s, mutes: mutes);
    return true;
  }

  /// How long [launch], whose move is open as [moves] says, is given on [t],
  /// its terminal, not in yet (S677): no time while its agent asks something,
  /// which waits on you; and once it's answered, as long again as any start.
  static void _startWait(
    _Step s,
    LaunchRec launch,
    TerminalRec t, {
    required bool moves,
  }) {
    if (t.asksFirst) {
      if (launch.deadline == null && launch.phase == LaunchPhase.launched) {
        return;
      }
      s.launch(
        launch.copyWith(
          phase: LaunchPhase.launched,
          deadline: null,
          // One you stopped, its move over, waits for nothing.
          over: launch.over || !(launch.first || moves),
        ),
      );
    } else if (launch.waits && launch.deadline == null) {
      s.launch(
        launch.copyWith(
          deadline: s.arm(s.world.waits.noStatus, NoStatus(launch.attempt)),
        ),
      );
    }
  }

  /// Its attempt's terminal reported: the move's last steps.
  static void _join(_Step s, MoveRec move, TerminalRec t) {
    // Its role's fresh start is in: owed no longer (S125).
    final choices = s.record.choices;
    if (move.kind == MoveKind.fresh &&
        (choices.fresh || choices.owes == OwedLaunch.fresh)) {
      s.record = s.record.copyWith(
        choices: choices.copyWith(
          fresh: false,
          owes: choices.owes == OwedLaunch.fresh ? null : choices.owes,
        ),
      );
    }
    // A Resume that succeeds supersedes its pause.
    s.dropPauses();
    // What a pause or a relaunch met is on the new terminal now: it goes
    // in first (compaction-path/p4 A). A fresh session has nothing to
    // compact: it answers them.
    for (final it in s.record.compactions.toList()) {
      if (!it.open || it.terminal != null || !it.back) continue;
      // A handover's were the agent's it left (S650).
      if (move.kind == MoveKind.fresh || move.kind == MoveKind.handover) {
        s.compaction(
          it.copyWith(phase: CompactionPhase.skipped, deadline: null),
        );
      } else if (!it.asked(CompactionFor.role)) {
        s.compaction(it.copyWith(terminal: t.address));
      }
    }
    final record = s.record;
    final done = move.copyWith(phase: MovePhase.done);
    final role = record.compactions
        .where(
          (it) =>
              it.open && it.asked(CompactionFor.role) && it.terminal == null,
        )
        .firstOrNull;
    final failed = (record.openInterruption?.id ?? 0) > move.id;
    // What the terminal before it ended, it's told first (S683), whatever
    // brought it back.
    final tells =
        t.owesLine != null ||
        (move.kind == MoveKind.tryAgain &&
            // A restart's that ended its agent's wakes or its goal alone asks
            // nothing of it: its loop is set again once it rests (S532;
            // [_loop]), and its goal goes on (S787; [_goal]).
            !(record.openInterruption?.asksNothing ?? false) &&
            // A try on another subscription (S204) goes on with the turn its
            // limit stopped, whose terminal went with its turns, on its restart
            // or on a launch after hc refused that one's; one from a restart's
            // pause, with the turn the restart or its interruption cut short
            // (S233). One its login stopped before any turn of its own goes on
            // as any login's stop does, as Antigravity's start logged out
            // (S384; the coordinator's answer 2: no exception for a start).
            (record.turn == LastTurn.working ||
                record.interruption?.switchingTo != null ||
                move.from is Paused ||
                (record.turn == null &&
                    record.interruption?.cause == InterruptionCause.login)));
    if (t.errorSeq != null || failed) {
      // Stopped on its error, or Interrupted by a turn that failed while it
      // joined: its records say which.
      s.moveRec(done);
    } else if (_compactsBack(s, move) case final resumes?) {
      // It compacts before its first turn (S708), its role's compaction with
      // it: it's back, and what it's to be told goes in after ([_tellsAfter]).
      s.moveRec(done);
      s.compaction(
        resumes.copyWith(
          terminal: t.address,
          tells: tells ? move.kind : null,
        ),
      );
      if (!tells && move.kind == MoveKind.tryAgain) s.closeInterruption();
    } else if (tells) {
      _tells(s, move, t, role);
    } else if (role != null &&
        (record.turn != null || s.world.hadTurn || !s.world.turnsRead)) {
      // A session that has had a turn, as its transcripts tell too,
      // compacts for its role (S133, as before); one whose transcripts
      // aren't read yet waits for them to tell.
      s.moveRec(done);
      final attempt = s.pass();
      s.compaction(
        role.copyWith(
          attempt: attempt,
          terminal: t.address,
          deadline: s.arm(
            s.world.waits.roleCompact,
            RoleCompactSkipped(attempt),
          ),
        ),
      );
    } else {
      s.moveRec(done);
      // A resting one is back: nothing to continue, nothing to compact.
      if (move.kind == MoveKind.tryAgain) s.closeInterruption();
      // A role's alone has nothing to compact; one a pause or a relaunch
      // kept with it goes in for its other asks.
      if (role != null) {
        s.compaction(
          role.asks.every((it) => it.cause == CompactionFor.role)
              ? role.copyWith(phase: CompactionPhase.skipped)
              : role.copyWith(terminal: t.address),
        );
      }
    }
  }

  /// Types [move]'s note into [t], its agent's new terminal; the compaction
  /// [role] of a role given meanwhile goes in after the turn it begins.
  static void _tells(
    _Step s,
    MoveRec move,
    TerminalRec t,
    CompactionRec? role,
  ) {
    s.moveRec(move.copyWith(step: MoveStep.typing));
    _Commands.typeIn(s, t.address, Typing.resumeNote, attempt: move.attempt);
    if (role != null) s.compaction(role.copyWith(terminal: t.address));
  }

  /// The compaction its agent, back on its session by [move], goes through
  /// before its first turn (S708; compaction.md, Each compactor), however it
  /// was paused and whatever brought it back: its context is over the
  /// threshold and its last turn more than an hour ago
  /// ([AgentWorld.comesBackLarge]), and that turn would read all of it again.
  /// What brought it back waits behind it. One kept through its pause takes
  /// its ask; one a pause met before it went in goes in still. A relaunch of
  /// Ruddr's, of an agent that ran, has none, nor has one whose switch you
  /// turned off or that had no turn since it last compacted.
  static CompactionRec? _compactsBack(_Step s, MoveRec move) {
    final kept = s.record.compactions.where((it) => it.open).lastOrNull;
    if (kept != null && kept.asked(CompactionFor.resume)) return kept;
    final back =
        move.kind == MoveKind.resume ||
        (move.kind == MoveKind.tryAgain && move.from is Paused);
    if (!back ||
        !s.world.comesBackLarge ||
        s.world.compactionOff ||
        _compactedAlready(s)) {
      return null;
    }
    const ask = CompactionAsk(CompactionFor.resume);
    return kept?.copyWith(asks: [...kept.asks, ask]) ??
        CompactionRec(
          s.id(),
          attempt: move.attempt,
          asks: const [ask],
          back: true,
        );
  }

  /// Whether its open interruption came on [live], whose try is to come: the
  /// one its launch there tries for is older.
  static bool _failedHere(_Step s, TerminalRec live) =>
      (s.record.openInterruption?.id ?? 0) > live.id;

  /// What the launch that brought its agent back is to tell it goes in once
  /// the compaction it resumed with is over, done or not seen, or let go of
  /// it (S708; [CompactionRec.tells]), ahead of what's held for it. One a
  /// pause or another move took meanwhile leaves it to its next launch.
  static void _tellsAfter(_Step s) {
    final live = s.record.liveTerminal;
    if (live == null ||
        s.record.openMove != null ||
        s.record.openPause != null) {
      return;
    }
    for (final it in s.record.compactions.toList()) {
      final tells = it.tells;
      if ((it.open && it.asked(CompactionFor.resume)) ||
          tells == null ||
          it.terminal != live.address) {
        continue;
      }
      s.compaction(it.copyWith(tells: null));
      // It failed under it, as at its limit: that failure's try tells it.
      if (_failedHere(s, live)) return;
      final attempt = s.pass();
      _Commands._open(
        s,
        tells,
        from: const Paused(PauseCause.server),
        step: MoveStep.typing,
      );
      _Commands.typeIn(s, live.address, Typing.resumeNote, attempt: attempt);
      return;
    }
  }

  /// A move's process ended before it was ready, or hc refused its launch
  /// ([refused]): a try goes back to Interrupted (ruling 2), a move from
  /// Ended back there, your move's process that something else ended to
  /// Ended, and everything else to Paused, its line saying why (Q2, S147
  /// r3), a start that waited for Resume all and that hc refused among it
  /// (S696). One whose program ended itself, whoever asked for it and from
  /// wherever it came, Ended too, is Paused, and reads as stopped by that
  /// exit ([AgentRecord.endedComingBack]; S770).
  /// Whatever moves it before its next agent has its first message fails its
  /// move to that agent (S738).
  static void moveFailed(_Step s, MoveRec move, {required bool refused}) {
    s.moveRec(move.copyWith(phase: MovePhase.failed));
    s.moveFailed = true;
    if (s.record.stillMoving case final handover?) {
      _handoverFailed(s, handover);
      return;
    }
    s.giveBack(move);
    if (move.kind == MoveKind.tryAgain) {
      // One tried from its pause that named no session: with none to go on
      // from, it's ended.
      if (s.record.donePause != null &&
          !s.record.hasSession &&
          !s.record.yetToBegin) {
        s
          ..closeInterruption()
          ..dropPauses();
      }
      return;
    }
    s.closeInterruption();
    final ownEnd = !refused && (s.record.latestTerminal?.ownEnd ?? false);
    final yetToStart =
        (ownEnd || (refused && move.from is Paused)) && s.record.yetToBegin;
    if ((move.from is Ended && !ownEnd) ||
        (!s.record.hasSession && !yetToStart) ||
        (!refused && !ownEnd && s.record.cause.who == Asker.you)) {
      s.dropPauses();
      return;
    }
    final cause = switch (move.from) {
      Paused(:final cause) => cause,
      _ => PauseCause.server,
    };
    // Under a pause, as Pause all's hold on it on its way, that pause ends
    // it (S696).
    if (s.record.openPause == null && s.record.donePause?.pausedFor != cause) {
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

  /// A move to another agent is over once that one has its first message
  /// (S738; other-agents.md, *A move that fails*): typed, or typed another
  /// way, as by hand in its terminal. Its process ending before then, as at
  /// a sign-in no one did, fails the move, its agent in or not, and so does
  /// one that ends as that message is typed, hc's answer never in. A pause's
  /// end of it, or a restart it resumes after, brings that agent back, and
  /// the message still waits for it; but a pause that found no session of it
  /// to come back on fails the move too, and holds the agent it left. The
  /// move's note by itself is Ruddr's, not that message ([MoveRec.noteAsk]).
  static void _firstMessage(_Step s) {
    final record = s.record;
    final move = record.stillMoving;
    final t = record.latestTerminal;
    if (move == null || t == null || t.id <= (move.leftOn ?? 0)) return;
    // Called off, it's past its first message ([_pickedMeanwhile]).
    if (record.endsNext) return;
    final note = move.noteAsk;
    bool pastNote(int? ask) => note == null || ask == null || ask > note;
    final went =
        record.asks.any(
          (it) =>
              it.isTurn &&
              pastNote(it.id) &&
              it.terminal == t.address &&
              it.phase != AskPhase.asked &&
              it.phase != AskPhase.refused &&
              it.phase != AskPhase.lost &&
              // One that waits to go in again never went in (S853).
              (it.phase != AskPhase.pulled || it.queuedAt != null),
        ) ||
        record.turns.any(
          (it) =>
              it.typed &&
              pastNote(it.ask) &&
              it.terminal == t.address &&
              it.phase != TurnPhase.lost,
        );
    if (went) {
      s.moveRec(move.copyWith(awaitsFirst: false));
      return;
    }
    final comesBack =
        record.openMove != null ||
        record.openPause != null ||
        record.donePause != null ||
        (t.phase == TerminalPhase.lost && t.session && t.firstStatus);
    if (t.live || comesBack) return;
    s.moveFailed = true;
    _handoverFailed(
      s,
      move,
      // The pause it ended under, whether that one stopped it or its process
      // ended first; else Stop, yours.
      stopped: switch (record.pauses.lastOrNull) {
        final PauseRec it
            when it.id > t.id &&
                it.goal != PauseGoal.resume &&
                (it.phase == PausePhase.ended || it.took == t.id) =>
          it.thenAll ? PauseCause.pauseAll : it.cause,
        _ => t.endAsked ? PauseCause.you : null,
      },
    );
  }

  /// A handover's next agent didn't come in, or ended before its first
  /// message went in (S650; the coordinator's answer on item 8; S738): the
  /// chat is the agent's it left again, as that one's record was, its
  /// terminal's work and its interruption with it, and the pick goes, with
  /// what was picked for the next agent since. One it stopped resumes at
  /// once, on its session, or anew where it had begun nothing, once its
  /// pause is stored. One that was paused or ended stays so, for what
  /// waited to wake where it would with none picked (the coordinator's
  /// ruling, point 5), and one whose next agent was [stopped], by Stop or a
  /// pause, is paused for the same, as Pause all's, waking for nothing that
  /// waited. One an interruption held, as a usage limit,
  /// is paused with it, as after a restart (S233): its try at the reset
  /// resumes it, unless it named no session to go on from: that one ended.
  /// Your message goes back to its box, and another agent's
  /// waits for the agent it left ([HandoverFailed]).
  static void _handoverFailed(_Step s, MoveRec move, {PauseCause? stopped}) {
    // Another agent was picked meanwhile: the move goes to that one (S746).
    if (s.record.pickedMeanwhile case final next?) {
      if (stopped == null) {
        _callOff(s, move, next);
      } else {
        _calledOffAtRest(s, move, next, stopped: stopped);
      }
      return;
    }
    s.moveRec(move.copyWith(phase: MovePhase.failed, awaitsFirst: false));
    final gone = _leftAgain(s, move);
    final from = move.from;
    s.effect(
      HandoverFailed(
        move.attempt,
        s.record.kind,
        move.next?.kind ?? s.record.kind,
        s.move.cause.why,
        terminal: gone,
        asleep:
            stopped == null &&
            (from is Paused || from is Ended || move.heldBy != null),
      ),
    );
    _asItWas(s, move, stopped: stopped);
  }

  /// The chat's record is again the agent's [move] left, as it was (S738):
  /// its kind and its terminal, whose work is its own; what the agent it
  /// went to had goes, with what was picked for that one since. Returns the
  /// terminal that one had come up in, null for none.
  static String? _leftAgain(_Step s, MoveRec move) {
    // What stopped its next agent goes with it, as with any move that fails
    // (S685): the agent it left had its own closed as the move opened.
    s.closeInterruption();
    final leftOn = move.leftOn ?? 0;
    final gone = {
      for (final it in s.record.terminals)
        if (it.id > leftOn) it.address,
    };
    final asks = {
      for (final it in s.record.asks)
        if (gone.contains(it.terminal)) it.id,
    };
    s.record = s.record.copyWith(
      kind: move.left ?? s.record.kind,
      terminals: [
        for (final it in s.record.terminals)
          if (it.id <= leftOn) it,
      ],
      turns: [
        for (final it in s.record.turns)
          if (!gone.contains(it.terminal)) it,
      ],
      asks: [
        for (final it in s.record.asks)
          if (!asks.contains(it.id)) it,
      ],
      // What was going into it as it ended waits on.
      batches: [
        for (final it in s.record.batches)
          if (asks.contains(it.ask))
            it.copyWith(phase: BatchPhase.collecting, ask: null)
          else
            it,
      ],
      choices: s.record.choices.copyWith(
        pick: null,
        pickWaitsOn: null,
        pickCompacted: false,
        role: null,
        relaunch: null,
        relaunchWhy: null,
        fresh: false,
        next: null,
        handover: false,
      ),
    );
    return gone.lastOrNull;
  }

  /// The agent [move] left stands as it did when the move began (S738), its
  /// record its own again ([_leftAgain]): paused or ended as it was, held by
  /// the interruption that held it, or, running then, resumed at once;
  /// [stopped], paused for that instead. With [waits], what's held waits on
  /// (S746): for the agent [move] left, which it wakes where it would have
  /// with no other agent picked, or for [another], as the chat's woken.
  static void _asItWas(
    _Step s,
    MoveRec move, {
    PauseCause? stopped,
    bool waits = false,
    bool another = false,
  }) {
    final from = move.from;
    final yours = waits && s.record.heldYours > 0;
    void pauses(PauseCause cause) => s.pause(
      PauseRec(
        s.id(),
        attempt: s.record.attempt,
        cause: cause,
        goal: PauseGoal.paused,
        phase: PausePhase.done,
      ),
    );
    // One that had ended, or that named no session to go on from, is ended,
    // whatever paused its next agent since, but for what still waits: for
    // another agent, or for its own session to come back on (S111).
    if (from is Ended || (!s.record.hasSession && !s.record.yetToBegin)) {
      final keeps = another ? s.record.held > 0 : yours && s.record.hasSession;
      if (!keeps) {
        s.dropPauses();
      } else if (s.record.donePause == null) {
        if (stopped != null) {
          pauses(stopped);
        } else {
          _Commands._pausedAtEnd(s, at: s.now);
          s.effect(const Wake(ResumeCause.message));
        }
      }
      return;
    }
    if (s.record.openPause == null && s.record.donePause == null) {
      pauses(switch (from) {
        _ when stopped != null => stopped,
        Paused(:final cause) => cause,
        _ => PauseCause.server,
      });
      final wakes = switch (from) {
        _ when stopped != null => null,
        _ when yours => ResumeCause.message,
        final Paused paused
            when waits &&
                s.record.held > 0 &&
                _Commands._theirsWake(s, paused) =>
          ResumeCause.handback,
        Paused() => null,
        _ => move.heldBy == null ? ResumeCause.handback : null,
      };
      if (wakes != null) s.effect(Wake(wakes));
    }
    // Put back anew, as its terminal's end, which came before, isn't its
    // ([_terminalClosed]). A pause of yours, or an archive, takes it, as it
    // takes any.
    if (move.heldBy case final held?
        when !s.record.archived &&
            (s.record.heldByAll ||
                s.record.donePause?.cause == PauseCause.server)) {
      s.interruption(
        InterruptionRec(
          s.id(),
          interruption: held.interruption,
          phase: held.phase,
          ended: held.ended,
        ),
      );
    }
  }

  /// Another agent picked while the chat is on its way to one (S746;
  /// other-agents.md, *It moves with your next message*): the move goes to
  /// the newest pick, wherever it stands. While an agent stops for it, that
  /// one is simply where it goes next. Later, the one on its way ends first,
  /// so two never have the chat at once (SPEC §8.5): once hc answered its
  /// launch, once a pause or a stop of it is done, and once what goes in is
  /// known not to have. Its first message in, the move is done, and the pick
  /// waits for your next message, as any does.
  static void _pickedMeanwhile(_Step s) {
    final record = s.record;
    final next = record.pickedMeanwhile;
    if (next == null) return;
    final coming = record.stillMoving!;
    if (coming.open && coming.step == MoveStep.stopping) {
      // One found mute, stopping to start again (S763), stops for good.
      s.moveRec(coming.copyWith(next: next, mutes: 0, anew: false));
      return;
    }
    final live = record.liveTerminal;
    if (record.openPause != null ||
        record.launchOut ||
        _stopping(record) ||
        record.liveAsks.any(
          (it) => it.isTurn && it.phase == AskPhase.asked,
        )) {
      return;
    }
    if (live == null && record.openMove == null && record.donePause != null) {
      _calledOffAtRest(s, coming, next);
    } else {
      _callOff(s, coming, next);
    }
  }

  /// Whether the end of [record]'s live terminal is asked already, by Stop
  /// or by a pause that found no session of it.
  static bool _stopping(AgentRecord record) {
    final live = record.liveTerminal;
    if (live == null) return false;
    return live.endAsked ||
        switch (record.pauses.lastOrNull) {
          PauseRec(:final id, phase: PausePhase.ended) => id > live.id,
          _ => false,
        };
  }

  /// [coming], not in yet, is called off for [next], picked since (S746): a
  /// move of its own from the agent [coming] left, which ends the one on its
  /// way, if it's up, as any move ends the agent before it.
  static void _callOff(_Step s, MoveRec coming, NextChoice next) {
    final live = s.record.liveTerminal;
    s.pass();
    for (final it in s.record.moves.toList()) {
      if (!it.open && !it.awaitsFirst) continue;
      s.moveRec(
        it.copyWith(
          phase: it.open ? MovePhase.over : null,
          awaitsFirst: false,
        ),
      );
    }
    s
      ..closeInterruption()
      ..dropPauses();
    s.record = s.record.copyWith(
      choices: s.record.choices.copyWith(next: next, handover: true),
    );
    _Commands._open(
      s,
      MoveKind.handover,
      from: coming.from,
      step: MoveStep.stopping,
      stops: live?.address,
      next: next,
      heldBy: coming.heldBy,
      after: coming,
    );
    if (live != null) s.effect(EndTerminal(live.address));
    s.cause = Cause(next.by, switch (next.kind) {
      final kind when kind == coming.left => 'its own agent again',
      final kind => '${kind.name} takes it over',
    });
  }

  /// [coming] is called off for [next] while the chat is paused, since its
  /// agent came up or, [stopped], as that one ends (S746): nothing of it
  /// runs, and the chat stays paused, the first agent's again. Another
  /// picked takes it over as it's woken, where a message waits for that,
  /// else with your next one.
  static void _calledOffAtRest(
    _Step s,
    MoveRec coming,
    NextChoice next, {
    PauseCause? stopped,
  }) {
    final moves = next.kind != coming.left;
    final held = s.record.held > 0;
    calledOff(s, coming, next, stopped: stopped, atRest: true);
    if (!moves) return;
    s.record = s.record.copyWith(
      choices: s.record.choices.copyWith(next: next, handover: held),
    );
  }

  /// Nothing runs any more of the agent [move] was on its way to, or it
  /// never came up, as [next] was picked in its place (S746): the record is
  /// the first agent's again, for [next]'s launch to leave it. That one
  /// picked again itself, or the chat paused, [atRest], it stands as it was
  /// before the move ([_asItWas]).
  static void calledOff(
    _Step s,
    MoveRec move,
    NextChoice next, {
    PauseCause? stopped,
    bool atRest = false,
  }) {
    final back = next.kind == move.left;
    final came = s.record.kind == move.left ? null : s.record.kind;
    final gone = came == null ? null : _leftAgain(s, move);
    final from = move.from;
    if (came != null || back) {
      s.effect(
        HandoverCalledOff(
          came,
          terminal: gone,
          back: back,
          asleep:
              back &&
              !atRest &&
              (from is Paused || from is Ended || move.heldBy != null),
        ),
      );
    }
    if (!back && !atRest) return;
    s.moveRec(
      move.copyWith(
        phase: move.open ? MovePhase.over : null,
        awaitsFirst: false,
      ),
    );
    s.record = s.record.copyWith(
      choices: s.record.choices.copyWith(next: null, handover: false),
    );
    _asItWas(s, move, stopped: stopped, waits: true, another: !back);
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
            if (s.record.openInterruption case final it?) {
              s.interruption(it.copyWith(wentOn: true));
            }
            s.cause = const Cause(Asker.agent, 'a turn began');
          } else if (ask == null || !ask.open) {
            s.moveRec(move.copyWith(phase: MovePhase.failed));
          }
        } else if (move.kind == MoveKind.pick) {
          if (ask == null || !ask.open) {
            s.moveRec(move.copyWith(phase: MovePhase.done));
          }
        } else {
          // A resume's own line (S683): in once hc says so. One hc refused
          // is tried again as an interrupted agent's is.
          switch (ask?.phase) {
            case AskPhase.asked:
              break;
            case AskPhase.refused || AskPhase.lost || null:
              s.moveRec(move.copyWith(phase: MovePhase.failed));
              if (s.record.openInterruption == null) {
                restartOpens(s, restartEnded(live, turn: false));
              }
            default:
              s.moveRec(move.copyWith(phase: MovePhase.done));
          }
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
          batch.refusedOn(
            ask.terminal,
            readies: s.record.terminalAt(ask.terminal)?.readies ?? 0,
            blocked: false,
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
    // next ready, unless a newer choice came meanwhile; one hc lost its
    // terminal under, its agent's answer never heard, for its resume (S989).
    final pick = s.record.asks.where((it) => it.what == Typing.pick).lastOrNull;
    final choices = s.record.choices;
    final cut =
        pick?.phase == AskPhase.lost &&
        s.record.latestTerminal?.address == pick!.terminal &&
        s.record.latestTerminal!.phase == TerminalPhase.lost;
    if (pick != null &&
        (pick.phase == AskPhase.refused || cut) &&
        !pick.superseded &&
        pick.pick != null &&
        pick.id > choices.pickFrom) {
      s.record = s.record.copyWith(
        choices: choices.copyWith(
          pick: pick.pick,
          pickWaitsOn: cut ? null : pick.terminal,
          pickWaitsAfter: s.record.terminalAt(pick.terminal)?.readies ?? 0,
          pickFrom: pick.id,
        ),
      );
    }
  }

  /// A compaction goes in at its rest (compaction.md, At rest), and ends
  /// on its proof, or its limit once handed to hc: whoever asked it, and
  /// every caller goes on at that one end.
  static void _compactions(_Step s) {
    // Its end for good closes what it owed, and their holds let go; a
    // pause or a relaunch is no end (compaction.md, One path).
    if (s.stand is Ended) {
      for (final it in s.record.compactions.toList()) {
        if (it.open) {
          s.compaction(
            it.copyWith(phase: CompactionPhase.refused, deadline: null),
          );
        }
      }
      return;
    }
    final live = s.record.liveTerminal;
    for (final it in s.record.compactions.toList()) {
      if (!it.open || live == null || it.terminal != live.address) continue;
      switch (it.phase) {
        // A role's that hc refused waits again to go in, as its launch
        // first armed it (S133), whatever joined it.
        case CompactionPhase.owed
            when it.asked(CompactionFor.role) && it.deadline == null:
          s.compaction(
            it.copyWith(
              deadline: s.arm(
                s.world.waits.roleCompact,
                RoleCompactSkipped(it.attempt),
              ),
            ),
          );
        // The idle rule's waits for rest within its stretch, and no longer
        // once the next turn starts (compaction.md, Each compactor).
        case CompactionPhase.owed
            when it.asks.every((ask) => ask.cause == CompactionFor.idle) &&
                s.record.turns.any((turn) => turn.id > it.id):
          s.compaction(
            it.copyWith(phase: CompactionPhase.skipped, deadline: null),
          );
        // The switch turned off stops what only Ruddr started on its own,
        // before it goes in (compaction-path/p3 A): its callers go on.
        case CompactionPhase.owed
            when it.asks.every((ask) => _switchedOff(s, ask)):
          s.compaction(
            it.copyWith(phase: CompactionPhase.skipped, deadline: null),
          );
        case CompactionPhase.owed:
          // A pause meets it: the pause's own compaction takes it, or it
          // waits through it (compaction-path/p4 A).
          if (s.record.openPause != null) continue;
          // One that goes in first as its agent is back, a resume's or one
          // a pause or a relaunch met, holds what comes for it only while
          // it can go in: with no room on its subscription, it lets go, and
          // what it held meets that limit as any turn does, whose
          // interruption moves the chat or says until when it waits (S708).
          // One whose own `/compact` met it has that interruption already,
          // and goes in where its try goes on.
          if (s.world.subscriptionOut &&
              it.goesFirst &&
              !_failedHere(s, live) &&
              s.record.restsFor(it) &&
              live.readies > it.waitsAfter) {
            s.compaction(_Handle.letsGo(it));
            continue;
          }
          // Its subscription out of room takes no `/compact`, yours, its
          // coordinator's or the idle rule's, until it has room (S219):
          // it would only meet the limit.
          if (s.world.subscriptionOut) continue;
          // One hc refused goes in at a later ready (S168, as before).
          final waited = live.readies > it.waitsAfter;
          // A role's, for a session with no turn, has nothing to compact
          // once its transcripts tell so, and waits until they do (S133).
          if (it.asks.every((ask) => ask.cause == CompactionFor.role) &&
              s.record.turn == null &&
              !s.world.hadTurn) {
            if (s.world.turnsRead) {
              s.compaction(
                it.copyWith(phase: CompactionPhase.skipped, deadline: null),
              );
            }
            continue;
          }
          // Such a one that hc refused waits for a ready its agent, at rest
          // with all behind it, may never give: no longer than a role's.
          if (it.goesFirst &&
              it.waitsAfter > 0 &&
              !waited &&
              it.deadline == null) {
            s.compaction(
              it.copyWith(
                deadline: s.arm(
                  s.world.waits.roleCompact,
                  RoleCompactSkipped(it.attempt),
                ),
              ),
            );
            continue;
          }
          // The agent a message moves the chat from takes nothing more
          // (S650).
          if (s.record.restsFor(it) &&
              waited &&
              !s.record.handsOver &&
              !s.record.endsForGood) {
            final ask = _Commands.typeIn(s, live.address, Typing.compact);
            s.compaction(
              it.copyWith(
                phase: CompactionPhase.asked,
                ask: ask,
                typedAt: s.now,
                typedIn: s.place(),
                reportsAt: s.record.liveTerminal!.reports,
                // Its /compact went in: no role's skip waits for it. One a
                // pause or a relaunch met stays so: what was held behind it
                // waits for its end (S296, R2; [CompactionRec.holds]).
                deadline: null,
              ),
            );
          }
        // Handed to hc, it waits for its proof within its limit: with none,
        // it isn't seen (compaction-path/p2 A).
        case CompactionPhase.asked || CompactionPhase.typed
            when it.handed && it.deadline == null:
          s.compaction(
            it.copyWith(
              deadline: s.arm(
                s.world.waits.notSeen,
                CompactionLate(it.attempt),
              ),
            ),
          );
          // Its proof may be in already: the agent at rest after its work.
          if (s.record.restedAfter(it)) {
            s.compaction(
              s.record.compactions
                  .firstWhere((each) => each.id == it.id)
                  .copyWith(phase: CompactionPhase.compacted, deadline: null),
            );
          }
        // Its proof: the agent at rest after any work seen since it was
        // it went to hc, whoever asked it; its line and its context's drop
        // are its reports' (compaction.md, One path).
        case CompactionPhase.asked || CompactionPhase.typed
            when it.wentIn && s.record.restedAfter(it):
          s.compaction(
            it.copyWith(phase: CompactionPhase.compacted, deadline: null),
          );
        default:
          break;
      }
    }
    _tellsAfter(s);
  }

  /// A pause goes on: its turn's end, its check, its compaction, its mark,
  /// its stop.
  static void _pauses(_Step s) {
    final pause = s.record.openPause;
    if (pause == null) return;
    final record = s.record;
    // Its session came: no NoSession waits for it any more.
    if (pause.deadline?.move is NoSession &&
        (record.liveTerminal?.named ?? false)) {
      s.pause(pause.copyWith(deadline: null));
      return;
    }
    final live = record.liveTerminal;
    if (live == null) {
      // On its way still: it stops as it's up ([_up]). One that never comes
      // up is paused as it is, what its launch took waiting again (S696).
      if (pause.onItsWay && !pause.marked) {
        if (record.launchOut) return;
        if (record.openMove case final move?) {
          _Commands.moveWaits(s, move);
          s.giveBack(move);
        }
        s.record = s.record.copyWith(pausedAt: s.now);
        _pauseEnds(s, pause);
        return;
      }
      // Words typed in its terminal as it closed began a turn there, and no
      // session of it was named: nothing is left to resume, and it ends
      // (S708), hc losing that terminal too (S751). Under Pause all it's
      // held all the same (S696).
      final startsAnew =
          record.yetToBegin ||
          record.nextTakesOver ||
          pause.cause == PauseCause.pauseAll;
      final ends = switch (record.latestTerminal?.phase) {
        TerminalPhase.ended =>
          pause.marked && (record.hasSession || startsAnew),
        // One met on its way had no turn yet: its first message waits for
        // its resume (S696). One with none to lose begins anew (S770).
        TerminalPhase.lost =>
          record.hasSession ||
              record.nextTakesOver ||
              (pause.onItsWay && startsAnew) ||
              _beginsAnew(record),
        _ => false,
      };
      if (ends) {
        _pauseEnds(s, pause);
      } else {
        end(s);
      }
      return;
    }
    // A pause takes the interruption of a turn that failed under it, or
    // before it, but the one it was on its way back from ([_pauseEnds]):
    // that turn goes on as it's back (S699).
    if (record.openInterruption case final it?
        when !pause.onItsWay || it.id > pause.id) {
      s.closeInterruption();
      s.pause(pause.copyWith(tookTry: true));
      return;
    }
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
    // Its minute is over: whatever it's still at ends here, a command, a
    // message, a subagent's run, a compaction or a turn of yours (S699). One
    // that hasn't named its session yet has [NoSession]'s wait, no longer.
    // With Compact large contexts first, its step or its turn ends there too,
    // and its compaction goes on to its own end (S708).
    final due = switch (pause.by) {
      final by? =>
        !pause.marked &&
            (!s.now.isBefore(by) ||
                switch (s.move) {
                  PauseDue(by: final due) => !due.isBefore(by),
                  _ => false,
                }) &&
            (live.named || pause.onItsWay),
      null => false,
    };
    if (due &&
        (pause.onItsWay || !pause.compactsFirst || !_compactsOut(pause))) {
      if (pause.onItsWay) {
        _up(s);
      } else {
        _Commands.mark(s, pause);
      }
      return;
    }
    // The turn it was pulled in is over: no other keeps its agent up from
    // here on, but one of yours (S685).
    if (!pause.turnOver && (record.turnOver || record.endedSince(pause))) {
      s.pause(pause.copyWith(turnOver: true));
      return;
    }
    // It's in its turn: its step alone is let go on (S699), once it named
    // its session, for its resume to go on from there. Pause now's was
    // interrupted instead, and ends there.
    if (pause.by != null &&
        pause.hurriedAt == null &&
        !pause.asksStep &&
        !pause.turnOver &&
        !pause.marked &&
        live.named) {
      s.pause(pause.copyWith(asksStep: true));
      s.effect(CheckPauseStep(pause.attempt));
      return;
    }
    switch (pause.step) {
      // Its first message waits through the pause, and it began nothing: it
      // stops as one on its way does ([_up]), and starts as it's resumed, a
      // fresh one fresh again (S696).
      case PauseStep.turnEnd
          when !pause.onItsWay && pause.holdsTheirs && record.waitsToBegin:
        final attempt = live.label;
        if (attempt != null &&
            record.launchOf(attempt)?.kind == LaunchKind.fresh) {
          s.record = s.record.copyWith(
            choices: record.choices.copyWith(fresh: true),
          );
        }
        s.pause(pause.copyWith(onItsWay: true, deadline: null));
      // Pause now's, come to wait on you before its interruption got there:
      // it stops as it stands (S751).
      case PauseStep.turnEnd
          when pause.hurriedAt != null && _Commands.standsOnYou(live):
        _Commands.mark(s, pause);
      // Pause now's: a turn that started after its interruption is
      // interrupted too, once its agent named its session, as its mark
      // would go on but for that turn, as before (§21).
      case PauseStep.turnEnd
          when pause.hurriedAt != null &&
              live.lastWorking > pause.hurriedAt! &&
              live.named:
        s.pause(
          pause.copyWith(
            hurriedAt: live.reports,
            goalGoing: pause.goalGoing || s.world.goalGoing,
          ),
        );
        s.effect(Interrupt(live.address));
      case PauseStep.turnEnd:
        // A compaction under way's end, and a start's first report, come
        // first; one owed waits through the pause, or its compaction takes
        // it (compaction-path/p4 A).
        final own = record.ownStand;
        final compacting = own is Compacting && own.typedAt != null;
        // A coordinator's own pause that waits for its turn's end marks once
        // its members paused; one with its minute stops with them, each at
        // its own step (S699).
        final team = s.world.membersPausing && pause.by == null;
        // Its agent named its session, as before: a resume's too. A turn
        // that began since is cut where it is, with no compaction first,
        // and goes on as its agent is back (S685).
        if (!compacting &&
            own is! Starting &&
            !team &&
            live.named &&
            // Past its minute, what its compaction still writes alone.
            (due ? !record.endsCompaction : !_keepsUp(record, pause))) {
          if (pause.compacted ||
              !_compactsOut(pause) ||
              (!pause.compactsFirst && !record.turnOver)) {
            _Commands.mark(s, pause);
          } else {
            s.pause(
              pause.copyWith(
                step: PauseStep.compaction,
                compacts: null,
                // Its minute stays over as its context is read, a clock a
                // little behind the timer that said so too.
                by: due && s.now.isBefore(pause.by!) ? s.now : pause.by,
              ),
            );
            s.effect(CheckPauseCompaction(pause.attempt));
          }
        }
      case PauseStep.compaction:
        if (pause.compaction case final id?) {
          final compaction = record.compactions
              .where((it) => it.id == id)
              .firstOrNull;
          if (compaction == null ||
              !compaction.open ||
              compaction.phase == CompactionPhase.owed) {
            // Its compaction ran, or didn't go in: it marks at its turn's
            // end, once what came meanwhile has had its turn. One owed
            // again for the asks that joined it waits through the pause.
            s.pause(
              pause.copyWith(
                step: PauseStep.turnEnd,
                compaction: null,
                compacts: null,
                compacted: true,
              ),
            );
          }
        } else if (pause.compacts != null &&
            !due &&
            !pause.cut &&
            // Its turn couldn't be stopped in time: it stops with it.
            (pause.given == null || pause.compacts!) &&
            _keepsUp(record, pause)) {
          // A message of yours came as it was checked: its turn first.
          s.pause(pause.copyWith(step: PauseStep.turnEnd, compacts: null));
        } else if (pause.cutting && _compactsNow(s, pause)) {
          // Its server stops its turn, or waits for its first step there to
          // be over: no longer than that, and then it stops it in that step.
          // One not stopped in as long again ends with its terminal.
          if (due && pause.cutLate) {
            _Commands.mark(s, pause);
          } else if (due) {
            s.pause(
              pause.copyWith(cutLate: true, by: s.now.add(pause.given!)),
            );
          }
        } else if (pause.compactsFirst &&
            !record.turnOver &&
            _compactsNow(s, pause)) {
          // Its step is over, or its minute, in a turn that would go on: it
          // stops there, for its `/compact` to go in at its rest, and goes on
          // from there as it's back (S708); so does a turn that began since,
          // as of what its queue held. One not over in as long again stops
          // with its terminal, uncompacted.
          if (pause.cutAt case final cutAt?
              when live.lastWorking <= cutAt && !_begunSinceCut(live, pause)) {
            if (due) _Commands.mark(s, pause);
            return;
          }
          // From its pull to its minute, again.
          final given =
              pause.given ??
              switch ((pause.at, pause.by)) {
                (final at?, final by?) => by.difference(at),
                _ => s.world.waits.noSession,
              };
          s.pause(
            pause.copyWith(
              cut: true,
              cutting: true,
              cutLate: false,
              cutIn: s.place(),
              given: given,
              by: s.now.add(given),
              goalGoing: pause.goalGoing || s.world.goalGoing,
            ),
          );
          s.effect(CutTurn(pause.attempt, live.address));
        } else if (record.turnOver && _compactsNow(s, pause)) {
          // Its compaction, over the threshold with the switch on (§21,
          // step 2; compaction-path/p3 A), a turn to compact since its last
          // one (S695), takes each ask the pause met,
          // with its focus (p4 A): one `/compact` answers them all, the
          // first met's, whose first ask's cause its line keeps; the
          // pause's ask joins it last, as any ask joins one open.
          final met = [
            for (final it in record.compactions)
              if (it.open &&
                  it.phase == CompactionPhase.owed &&
                  it.terminal == live.address)
                it,
          ];
          for (final it in met.skip(1)) {
            s.compaction(
              it.copyWith(phase: CompactionPhase.skipped, deadline: null),
            );
          }
          final asks = [
            for (final it in met) ...it.asks,
            const CompactionAsk(CompactionFor.pause),
          ];
          final ask = _Commands.typeIn(s, live.address, Typing.compact);
          final id = met.isEmpty ? s.id() : met.first.id;
          final compaction = CompactionRec(
            id,
            attempt: pause.attempt,
            asks: asks,
            phase: CompactionPhase.asked,
            terminal: live.address,
            ask: ask,
            typedAt: s.now,
            typedIn: s.place(),
            reportsAt: live.reports,
            owedAt: met.firstOrNull?.owedAt,
          );
          s.compaction(compaction);
          s.pause(pause.copyWith(compaction: id));
        } else if (pause.compacts != null) {
          _Commands.mark(s, pause);
        }
      // What its queue held began a turn as its terminal ended (S708): that
      // one is cut too, for its resume to tell.
      case PauseStep.stop when !pause.cuts && _Commands.cutsTurn(record, pause):
        s.pause(pause.copyWith(cuts: true));
      case PauseStep.stop:
        break;
    }
  }

  /// Whether the chat's compaction switch stops [ask] now
  /// (compaction-path/p3 A): one Ruddr starts on its own, the idle rule's,
  /// a pause's, a unit's or a pick's, by the switch or its agent's default;
  /// and a resume's by the switch alone (S708).
  static bool _switchedOff(_Step s, CompactionAsk ask) => switch (ask.cause) {
    CompactionFor.idle ||
    CompactionFor.pause ||
    CompactionFor.unit ||
    CompactionFor.pick => !s.world.compacts,
    CompactionFor.resume => s.world.compactionOff,
    CompactionFor.you || CompactionFor.member || CompactionFor.role => false,
  };

  /// Whether [pause] compacts its agent, over the threshold, before it stops
  /// (§21; handbrake/p2 C): Pause all's asked to ([PauseRec.compactsFirst]),
  /// and the weekly one, until Pause now. No other does: its agent compacts
  /// as it's back, after more than an hour.
  static bool _compactsOut(PauseRec pause) =>
      pause.goal == PauseGoal.paused &&
      pause.hurriedAt == null &&
      (pause.compactsFirst || pause.cause == PauseCause.weekly);

  /// Whether a turn began on [live] since [pause] asked the one before it
  /// stopped (S708): what its agent's queue held begins it at once, hc saying
  /// it works all along.
  static bool _begunSinceCut(TerminalRec live, PauseRec pause) =>
      live.turnOpen &&
      switch ((live.endedIn, pause.cutIn)) {
        (final ended?, final cut?) => ended.isAfter(cut),
        _ => false,
      };

  /// Whether [pause]'s check found its agent to compact, as [record] and its
  /// chat's switch let it now: a turn to compact since its last one (S695),
  /// no message moving its chat to another agent (S650), and, for a Pause
  /// all's, nothing of its waiting on you.
  static bool _compactsNow(_Step s, PauseRec pause) =>
      pause.compacts == true &&
      _compactsOut(pause) &&
      (pause.compactsFirst
          ? !s.world.compactionOff && !s.record.liveTerminal!.blockedOnYou
          : s.world.compacts) &&
      !s.record.handsOver &&
      !_compactedAlready(s);

  /// Whether [record]'s agent stays up for [pause] yet, its step at its
  /// turn's end or its check (S685), and no longer than its minute (S699):
  ///
  /// - the turn it was pulled in goes on, or, with a minute, the step of it
  ///   its agent was on ([PauseRec.stepOver]), but Pause now's, whose turn
  ///   its interrupt ends;
  /// - that turn's last message isn't in its transcript yet
  ///   ([AgentRecord.landing]);
  /// - a message of yours waits to go in, goes in, or has its turn, until
  ///   its agent rests, its transcript's end of that turn written or not;
  /// - it waits on you;
  /// - a compaction whose line came isn't written whole yet;
  /// - its agent has what was typed before the pull in its own queue, or on
  ///   its way there: its end would take that with it, so it waits until
  ///   its agent took it into a turn, never for that turn. With a minute,
  ///   its queue goes along, held for its resume (S699), so what's on its
  ///   way alone keeps it up, until its transcript shows it.
  static bool _keepsUp(AgentRecord record, PauseRec pause) {
    final live = record.liveTerminal!;
    final stepOver = pause.stepOver && pause.hurriedAt == null;
    return (!pause.turnOver && !stepOver) ||
        (pause.by != null && record.landing) ||
        _heldThrough(record, pause) > 0 ||
        (record.yoursSince(pause) && !record.turnOver) ||
        live.blockedOnYou ||
        record.endsCompaction ||
        (live.queued && pause.by == null) ||
        record.liveAsks.any(
          (it) =>
              it.isTurn &&
              it.takenAt == null &&
              (pause.by == null || !it.waiting),
        );
  }

  /// What's held for [record]'s agent that [pause] waits to go in first:
  /// yours, as what others send waits until it's back (S685;
  /// [PauseRec.holdsTheirs]); and none of what an owed compaction holds,
  /// which waits through the pause behind it (compaction-path/p4 A): a
  /// role's, as its coordinator's holds nothing while owed (S296, R2); and
  /// none once a message moves it to another agent, which takes what's
  /// held ([AgentRecord.handsOver]; S650).
  static int _heldThrough(AgentRecord record, PauseRec pause) =>
      record.handsOver ||
          record.holdingCompaction?.phase == CompactionPhase.owed
      ? 0
      : pause.holdsTheirs
      ? record.heldYours
      : record.heldNow;

  /// Its pause's stop: it goes to its goal. What its terminal ended of its
  /// agent's work is read from its transcript once more (S683;
  /// [TerminalRec.lossUnread]), for its resume to tell: a command may have
  /// reported back as that terminal ended, and a restart that lost it may
  /// have cut the turn the pause waited for, or the pause's mark one that
  /// began since (S685). An archive's is told nothing. One Pause all met on
  /// its way back from an interruption keeps it, for its try (S696).
  static void _pauseEnds(_Step s, PauseRec pause) {
    if (!pause.onItsWay || pause.goal == PauseGoal.archived) {
      s.closeInterruption();
    }
    s.pause(
      pause.copyWith(
        phase: PausePhase.done,
        deadline: null,
        cause: pause.thenAll ? PauseCause.pauseAll : null,
        thenAll: false,
      ),
    );
    if (pause.goal == PauseGoal.archived) {
      dropLeft(s);
      return;
    }
    // Let go of past its mark with nothing under way (S783).
    if (pause.letGo && pause.goal == PauseGoal.resume && s.nothingToResume) {
      _Commands.letRest(s);
      return;
    }
    // Or with its turn cut there, unless that had ended by itself: it's let go
    // of as one paused is, and its transcript tells first (S852).
    if (s.record.latestTerminal case final t?
        when pause.letGo &&
            pause.goal == PauseGoal.resume &&
            pause.cutByItsEnd &&
            !_tookWait(t, pause)) {
      s.pause(s.record.donePause!.copyWith(goal: PauseGoal.paused));
      s.terminal(t.copyWith(lossUnread: true));
      return;
    }
    if (pause.goal == PauseGoal.resume &&
        !(s.world.projectHeld && pause.cause != PauseCause.rename)) {
      // One it stopped in its turn to compact it goes on with that turn, its
      // transcript at rest by then (S708).
      if (s.record.latestTerminal case final t? when pause.cut) {
        s.terminal(
          t.copyWith(inTurn: true, tasks: {...t.tasks, ...pause.cutCalls}),
        );
      }
      if (s.record.latestTerminal case final t? when _tookWait(t, pause)) {
        s.terminal(t.copyWith(inTurn: true));
      }
      _Commands.resumeAfterPause(s, Paused(pause.cause));
      return;
    }
    var t = s.record.latestTerminal;
    if (t == null) return;
    // Its turn waited on you, as on your Allow?: it goes on from there as
    // it's back, and asks again (S744).
    if (_tookWait(t, pause)) s.terminal(t = t.copyWith(inTurn: true));
    if (t.tasks.isNotEmpty || t.phase == TerminalPhase.lost || pause.cuts) {
      s.terminal(t.copyWith(lossUnread: true));
    }
  }

  /// Whether [pause] took [t]'s turn as it waited on you (S744): its mark
  /// cut it, or a restart lost it meanwhile.
  static bool _tookWait(TerminalRec t, PauseRec pause) =>
      (t.waitedOnYou || t.waitsFor != null) &&
      (pause.cuts || t.phase == TerminalPhase.lost);

  /// What its closed terminal ended of its agent's work goes with its
  /// archive (S683, as S233 has a restart's): Reopen brings it back at rest,
  /// told nothing.
  static void dropLeft(_Step s) {
    final t = s.record.latestTerminal;
    if (t == null || t.live) return;
    s.terminal(
      t.copyWith(
        tasks: const {},
        inTurn: false,
        lossUnread: false,
        waitsFor: null,
        denied: const [],
        owesLine: null,
      ),
    );
  }

  /// Its process ended under a pause, or with no session: Ended.
  static void end(_Step s) {
    if (s.record.openPause case final pause?) {
      s.pause(pause.copyWith(phase: PausePhase.cancelled, deadline: null));
    }
    s.closeInterruption();
  }

  /// A pause found no session: its agent's terminal ends, as Stop ends
  /// one, and it is Ended once its process ends, as before (S168, today's
  /// behaviour: the stop done before the chat reads ended). One that brings
  /// a session in, and hasn't loaded it by then, comes back on that one: it
  /// is Paused, what it holds waiting (S693). So is one that begins anew as
  /// it's resumed ([_beginsAnew]; S770), and one whose chat a message moves
  /// to another agent: that one comes in as it's resumed (S751). It ends
  /// once nobody is to take it over: the pick taken back, its message
  /// cancelled, or the chat archived.
  static void _ended(_Step s) {
    final record = s.record;
    final pause = record.pauses.lastOrNull;
    final live = record.liveTerminal;
    if (pause != null &&
        pause.phase == PausePhase.done &&
        pause.cause != PauseCause.pauseAll &&
        live == null &&
        record.openMove == null &&
        !record.hasSession &&
        !record.yetToBegin &&
        !record.nextTakesOver) {
      s.pause(pause.copyWith(phase: PausePhase.ended));
      return;
    }
    if (pause != null &&
        pause.phase == PausePhase.ended &&
        pause.step != PauseStep.stop &&
        live != null) {
      final anew = _beginsAnew(s.record);
      if (live.loading || anew || record.nextTakesOver) {
        _Commands.mark(
          s,
          pause.copyWith(
            phase: PausePhase.open,
            // It waits for no session any more, as one met on its way.
            onItsWay: anew ? true : null,
          ),
        );
        return;
      }
      s.pause(pause.copyWith(step: PauseStep.stop));
      // Its end is the stop's, never its own (S213).
      s.terminal(live.copyWith(endAsked: true));
      s.effect(EndTerminal(live.address));
    }
  }

  /// Whether [record]'s agent, whose terminal goes with no session named,
  /// begins anew as it's resumed, so nothing of it is lost (S770): it was in
  /// and has begun nothing, as its record knows
  /// ([AgentRecord.holdsNothing]), nothing typed into it still out, and its
  /// agent names its session only as its first turn begins, as Codex
  /// ([AgentProgram.namesAtFirstTurn]).
  static bool _beginsAnew(AgentRecord record) {
    final t = record.latestTerminal;
    return t != null &&
        t.firstStatus &&
        !t.session &&
        record.holdsNothing &&
        (programOf(record.kind)?.namesAtFirstTurn ?? false) &&
        !record.asks.any(
          (it) => it.open && it.isTurn && it.terminal == t.address,
        );
  }

  /// Its latest terminal closed with no move or pause to take it: its end,
  /// or a loss with its session kept, Interrupted with auto resume, or with
  /// none to lose, paused to begin anew ([_beginsAnew]; S770). One
  /// gone before its first report never ran: its launch failed, and it
  /// ends (S168, the coordinator's ruling: today's behaviour).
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
    final anew = _beginsAnew(record);
    if (t.phase != TerminalPhase.lost ||
        !(record.hasSession || anew) ||
        !t.firstStatus) {
      // One put back since on the agent a failed move left, paused, isn't
      // this end's ([_handoverFailed]).
      final putBack =
          record.donePause != null &&
          (record.openInterruption?.id ?? 0) > (t.closedSeq ?? 0);
      if (!putBack) s.closeInterruption();
      return;
    }
    // Lost after its first report, as after WSL restarts: it pauses on its
    // session (S99; the coordinator's ruling 2026-11-24, row 16 corrected).
    // What was under way goes on from that pause by itself (S233;
    // startup/p2 A): an interruption open then stays as it is, its cause
    // and its time; else a read of its transcript since decides whether
    // the restart's opens, for a turn open then or its own work it left
    // running past its turn (S452; AgentMachine._readAfterLoss): what its
    // record last heard may be overtaken, a command's end or a turn's as
    // hc went down. Its loss waits on that read
    // ([TerminalRec.lossUnread]), which auto resume makes before it times
    // any try; an archived chat's goes, and one that waited on you, as on
    // your Allow?, waits for you. An interruption a turn took up since,
    // its try's or yours, is that turn's, which the loss cut short: it
    // goes, and that turn decides as any turn does.
    final closed = t.closedSeq ?? 0;
    final since = [
      ...record.moves,
      ...record.pauses,
    ].any((it) => it.id > closed);
    if (since) return;
    if (s.record.donePause == null) {
      s.pause(
        PauseRec(
          s.id(),
          attempt: s.record.attempt,
          cause: PauseCause.server,
          goal: PauseGoal.paused,
          phase: PausePhase.done,
        ),
      );
    }
    final open = s.record.openInterruption;
    final takenUp =
        open != null &&
        s.record.turns.any((it) => it.id > open.id && it.id < closed);
    if (s.record.archived || takenUp) s.closeInterruption();
    if (!s.record.archived &&
        s.record.openInterruption == null &&
        !t.waitedOnYou &&
        // One with no session has no transcript to read.
        !anew) {
      s.terminal(t.copyWith(lossUnread: true));
    }
  }

  /// What the restart that lost [t] ended of its agent's work (S452): its
  /// turn, when [turn] tells it was open, and what it left running past its
  /// turn ([TerminalRec.leftRunning]): its commands, those the terminal
  /// before it ended and its line hadn't told yet too (S683), its wakes,
  /// its crons and its goal (S787).
  static Set<RestartEnded> restartEnded(
    TerminalRec t, {
    required bool turn,
  }) => {
    if (turn) RestartEnded.turn,
    if (t.leftRunning) ...{
      if (t.tasks.isNotEmpty || t.owesLine != null) RestartEnded.commands,
      if (t.wakes.isNotEmpty) RestartEnded.wakes,
      if (t.crons.isNotEmpty) RestartEnded.crons,
      if (t.goalGoing) RestartEnded.goal,
    },
  };

  /// The restart's interruption opens, untried, for what its lost
  /// terminal's restart [ended] (S233, S452), as its transcript, read once
  /// it was lost, tells its turn open then or its own work running, or as
  /// its record last heard them, the read giving no answer
  /// ([AgentMachine._readAfterLoss]).
  static void restartOpens(_Step s, Set<RestartEnded> ended) {
    final at = s.now.toUtc();
    s.interruption(
      InterruptionRec(
        s.id(),
        interruption: Interruption(
          cause: InterruptionCause.restart,
          since: at,
          lastAt: at,
          attempt: 0,
        ),
        ended: ended,
      ),
    );
  }

  /// Its live terminal keeps whether its turn is open as hc's word and its
  /// transcript tell it, whether it waits on you (S233), and whether its
  /// goal is under way (S787): a restart reads what it kept, as hc's word
  /// went with the terminal. Kept only once hc has told a word of it: a
  /// record restored at a start keeps what it stored until hc tells again.
  static void _inTurn(_Step s) {
    final live = s.record.liveTerminal;
    if (live == null ||
        live.status == AgentState.unknown ||
        (live.inTurn == live.turnOpen &&
            live.waitedOnYou == live.blockedOnYou &&
            live.goalGoing == s.world.goalGoing)) {
      return;
    }
    s.terminal(
      live.copyWith(
        inTurn: live.turnOpen,
        waitedOnYou: live.blockedOnYou,
        goalGoing: s.world.goalGoing,
      ),
    );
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

  /// A usage limit its switch got past closes once its agent worked on the
  /// other subscription, in the process the switch started, and came to rest
  /// there, by hc's word (S778): its card said the limit stopped it while
  /// its transcript, read in another file, told no turn's end. Where that
  /// transcript has its turn open still ([AgentRecord.landing]), its end or
  /// its failure is about to tell, and this waits for it, no longer than
  /// till it goes to work again.
  static void _limitPast(_Step s) {
    final open = s.record.openInterruption;
    final live = s.record.liveTerminal;
    if (open == null ||
        live == null ||
        open.phase != InterruptionPhase.trying ||
        open.interruption.cause != InterruptionCause.usageLimit ||
        open.interruption.switchingTo == null ||
        live.id < open.id) {
      return;
    }
    bool rested(TerminalRec t) =>
        t.lastWorking > 0 && t.lastReady > t.lastWorking;
    final before = s.before.liveTerminal;
    final worksAgain =
        before != null &&
        before.id == live.id &&
        rested(before) &&
        live.lastWorking > before.lastWorking;
    if (worksAgain || (rested(live) && !s.record.landing)) {
      s.closeInterruption();
    }
  }

  /// Its usage limit holds what others send it no more once a turn of it
  /// begins with the limit let go, whoever began that turn: you, or Claude
  /// itself, whose answered question goes on at the reset with no typing of
  /// Ruddr's (S818; S182). Let go is its reset past or room read again
  /// ([limitLetGo]), or its agent on the terminal it moved to. A turn begun
  /// before that may meet the limit again, and holds on.
  static void _limitLetGo(_Step s) {
    final record = s.record;
    if (!record.limitHolds) return;
    final open = record.openInterruption!;
    final began = record.turns.any(
      (it) => it.open && it.id >= s.before.nextId,
    );
    if (!began) return;
    final moved =
        open.interruption.switchingTo != null &&
        (record.liveTerminal?.id ?? 0) > open.id;
    if (moved || limitLetGo(open.interruption, s.now)) {
      s.interruption(open.copyWith(wentOn: true));
    }
  }

  /// What you sent an agent that waits on you goes in ahead of what others
  /// did (S916; [AgentRecord.yoursFirst]): from the first of theirs held for
  /// your answer until nothing is held for it. One that asks as it starts
  /// keeps its line as it came, its first task ahead.
  static void _yoursFirst(_Step s) {
    final record = s.record;
    final asks =
        record.waitsOnYou &&
        record.liveTerminal!.readies > 0 &&
        record.held > record.heldYours;
    final first = record.held > 0 && (record.yoursFirst || asks);
    if (first != record.yoursFirst) {
      s.record = record.copyWith(yoursFirst: first);
    }
  }

  /// Held batches go in, one held typing at a time, as it comes to a
  /// typing stand; one refused at its next ready (A5); none while it waits
  /// on you, on an Allow? or a question, but once you answered it (S755).
  static void _held(_Step s) {
    final record = s.record;
    final live = record.liveTerminal;
    final stand = s.stand;
    // What's held is the next agent's once a message moves it (S650), and
    // work waits for the launch Ruddr has for its agent ([_pending]; S782).
    if (record.handsOver || (messageWaits(s) && record.workHeld)) return;
    // A pick due goes in first ([_pending]).
    if (record.choices.pick != null && !record.pickWaits) return;
    // A compaction waits for what's held to go in first, as your message
    // does, but one its role asked, or its coordinator once its `/compact`
    // went to hc (S296, R2), which holds it, and one a pause or a relaunch
    // met, which goes in first once the agent is back (compaction-path/p4
    // A).
    if (record.compactions.any(
      (it) =>
          it.open &&
          it.back &&
          it.phase == CompactionPhase.owed &&
          it.terminal == live?.address,
    )) {
      return;
    }
    final types = switch (stand) {
      // Never into its agent's own screen of a model its plan doesn't
      // include (S506): the try your pick brings ends it.
      Interrupted() || Stopped() when record.onModelNotInPlan => false,
      Running() || Interrupted() || Stopped() => true,
      Compacting(holds: false) => true,
      // A pause before its mark takes yours in, and waits for its turn:
      // any other's waits until its agent is back (S685; §21), as it does
      // while a usage limit holds it (S818; [AgentRecord.holdsTheirs]).
      Pausing() => record.openPause?.step == PauseStep.turnEnd,
      _ => false,
    };
    // Not before its terminal was first ready (SPEC §8.3): a new Codex's
    // startup turn, working before any input, takes nothing.
    // A role's and its coordinator's hold it under a failed turn too.
    if (live == null ||
        live.readies == 0 ||
        live.blockedOnYou ||
        !types ||
        record.holdingCompaction != null ||
        // One held typing at a time: until hc answered the last (S207: a
        // typed one stays open until its own turn is over).
        record.liveAsks.any(
          (it) => it.what == Typing.held && it.phase == AskPhase.asked,
        )) {
      return;
    }
    final yoursAlone = record.holdsTheirs;
    for (final batch in record.batches) {
      if (yoursAlone && !batch.yours) continue;
      if (!batch.goesInto(live)) continue;
      final ask = _Commands.typeIn(
        s,
        live.address,
        Typing.held,
        batch: batch.id,
      );
      s.batch(
        batch.copyWith(
          phase: BatchPhase.asked,
          ask: ask,
          askedAt: live.reports,
          blocked: false,
        ),
      );
      return;
    }
  }

  /// Whether [s]'s session holds nothing to compact again (S695;
  /// compaction.md, Each compactor): it had no turn since it last
  /// compacted, whoever asked for it, or since it began, as Start fresh
  /// begins one ([TerminalRec.holdsFrom]). It goes by the turns alone, and
  /// never by a clock: with [unseen], a `/compact` that went in counts
  /// though its limit passed with no proof of it.
  static bool _compactedAlready(_Step s, {bool unseen = false}) {
    final record = s.record;
    if (record.compactions.lastOrNull case final it?
        when it.phase == CompactionPhase.compacted ||
            (unseen && it.phase == CompactionPhase.notSeen)) {
      if (!record.turnedSinceCompaction) return true;
    }
    final from = record.latestTerminal?.holdsFrom;
    return from != null &&
        !record.turnedSince(from.seq, from.at, place: from.place);
  }

  /// Whether [live]'s agent's own work holds a fresh start of it, yours
  /// or its role's, for its end (compaction.md, *At rest*: background
  /// shells must end; L445): a subagent of its at work, whichever agent it is
  /// (S977); and a background task of its runs, or a wake it
  /// set is pending ([TerminalRec.holdsLaunch]), or this server hasn't read
  /// its tasks yet (S239), for an agent they bring back as they end,
  /// Claude's. Any other's commands end with the session it leaves (S368;
  /// AgentProgram.commandsBringItBack).
  static bool _workHoldsFresh(AgentRecord record, TerminalRec live) =>
      live.tasks.any(isSubagentTask) ||
      ((programOf(record.kind)?.commandsBringItBack ?? true) &&
          (!live.tasksRead || live.holdsLaunch));

  /// Whether what comes for its agent, at rest, waits for the launch Ruddr
  /// has for it ([AgentRecord.launchesFirst]; S782): never while a rename
  /// holds its project, as nothing launches there.
  static bool launchesFirst(_Step s) =>
      s.record.launchesFirst && !s.world.projectHeld;

  /// Whether a message to its agent waits for that launch: at rest, or as it
  /// compacts ([AgentRecord.launchesOnceCompacted]; S785).
  static bool messageWaits(_Step s) =>
      launchesFirst(s) ||
      (s.record.launchesOnceCompacted && !s.world.projectHeld);

  /// Work waits for its agent at rest, held for it or elsewhere
  /// ([WorkCame]): the launch Ruddr has for it goes now, once, its version's
  /// move and its pick with it, and the work goes in once it's back (S782).
  static void _launchForWork(_Step s) {
    final live = s.record.liveTerminal!;
    final owes = s.record.choices.owes;
    final version = s.record.openVersionMove;
    s.pass();
    _Commands._open(
      s,
      owes == OwedLaunch.fresh ? MoveKind.fresh : MoveKind.relaunch,
      from: const Running(),
      step: MoveStep.stopping,
      stops: live.address,
    );
    if (version != null) {
      s.versionMove(
        version.copyWith(
          phase: VersionPhase.launched,
          attempt: s.record.attempt,
          startedAt: s.now,
        ),
      );
    }
    s.cause = Cause(
      Asker.server,
      version == null ? owes!.why : 'new CLI ${version.target}',
    );
    s.effect(EndTerminal(live.address));
  }

  /// At rest, what waits for it: the launch Ruddr has for it, once work
  /// waits (S782); then its Start fresh, a role, a relaunch, then a pick; a
  /// launch never while a background task runs or a wake it set is pending
  /// (S452; [TerminalRec.holdsLaunch]), before this server read its tasks
  /// (S239), or while a rename holds its project. A Start fresh owed, its
  /// role's or yours, waits on its agent's own work as [_workHoldsFresh]
  /// reads it (S368, L445).
  static void _pending(_Step s) {
    final record = s.record;
    // A message came for another agent (S650): at its rest, what came
    // meanwhile held for that one, and once the work it left running
    // ends, as for a Start fresh (L445), it moves; nothing else waits for
    // the agent it leaves.
    if (record.handsOver) {
      final live = record.liveTerminal;
      if (s.stand is Running &&
          live != null &&
          record.settledWith(held: 0) &&
          record.openMove == null &&
          record.openPause == null &&
          !s.world.projectHeld &&
          !_workHoldsFresh(record, live)) {
        _Commands.handOver(s);
      }
      return;
    }
    if (launchesFirst(s) && (record.workHeld || s.move is WorkCame)) {
      _launchForWork(s);
      return;
    }
    // A pick goes ahead of what's held: what you sent meanwhile goes in on
    // the whole newest pick (S85, as before).
    final picks = record.choices.pick != null && !record.pickWaits;
    if (s.stand is! Running ||
        !(record.settled || (picks && record.settledWith(held: 0))) ||
        record.openMove != null ||
        record.openPause != null) {
      return;
    }
    final choices = record.choices;
    final live = record.liveTerminal!;
    final free = record.hasSession && !s.world.projectHeld && record.held == 0;
    final launches = free && live.tasksRead && !live.holdsLaunch;
    final freshes = free && !_workHoldsFresh(record, live);
    if (choices.fresh && freshes) {
      s.pass();
      _Commands._open(
        s,
        MoveKind.fresh,
        from: const Running(),
        step: MoveStep.stopping,
        stops: live.address,
      );
      // Owed until its new agent is in: a launch hc refuses leaves it
      // paused, and its resume starts it fresh then (S125). One that goes
      // as it's asked keeps its own words, its routine's (S705) among them.
      if (s.move is! StartFresh) {
        s.cause = const Cause(Asker.server, 'its role starts fresh');
      }
      s.effect(EndTerminal(live.address));
    } else if (choices.role == null &&
        choices.relaunch != null &&
        record.openVersionMove?.phase == VersionPhase.asked) {
      // Behind the launch and its program alike: its relaunch is its
      // version move's, which the fleet admits a minute from the start
      // before it, as it does every version move (S147, agents/p12 A).
      return;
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
          ? Cause(choices.roleBy, 'role ${choices.role!.role ?? 'none'}')
          : Cause(Asker.server, choices.relaunchWhy ?? 'relaunch');
      s.effect(EndTerminal(live.address));
    } else if (record.pending.pick case final pick?
        when !record.pickWaits &&
            !s.world.subscriptionOut &&
            (programOf(record.kind)?.picksByRelaunch ?? false)) {
      // An agent whose launch names what it runs on, as Antigravity's, takes
      // its pick as a relaunch at its rest (S259;
      // AgentProgram.picksByRelaunch):
      // its session resumed on the pick, which its launch takes out of what
      // waits ([_Commands.launch]). It waits, shown waiting, until it
      // launches: what's held for it goes in first; and, as any pick, while
      // its subscription has no room (S219).
      if (!launches) return;
      s.pass();
      _Commands._open(
        s,
        MoveKind.relaunch,
        from: const Running(),
        step: MoveStep.stopping,
        stops: live.address,
      );
      s.cause = Cause(
        choices.pickBy,
        runsOnWords(pick.model, pick.effort, between: ' '),
      );
      s.effect(EndTerminal(live.address));
    } else if (record.pending.pick case final pick?
        when !record.pickWaits && !s.world.subscriptionOut) {
      // It compacts first, once, so the switch re-reads no long history,
      // unless its session has had no turn (S85, step 1), or none since it
      // last compacted, that one seen or not, as this pick's own would go
      // on either way (S695), or its compaction switch is off
      // (compaction-path/p3 A). Its commands wait for that compaction's
      // one end, done or not seen (compaction.md, One path).
      if (!choices.pickCompacted &&
          s.world.compacts &&
          (record.turn != null || s.world.hadTurn) &&
          !_compactedAlready(s, unseen: true)) {
        final attempt = s.pass();
        s.compaction(
          CompactionRec(
            s.id(),
            attempt: attempt,
            asks: const [CompactionAsk(CompactionFor.pick)],
            terminal: live.address,
          ),
        );
        // The pick's own step keeps its words; a later rest names why.
        if (s.move is! Pick) {
          s.cause = Cause(choices.pickBy, 'its pick compacts it first');
        }
        s.record = s.record.copyWith(
          choices: choices.copyWith(pickCompacted: true),
        );
        return;
      }
      final attempt = s.pass();
      _Commands._open(
        s,
        MoveKind.pick,
        from: const Running(),
        step: MoveStep.typing,
        pick: pick,
      );
      s.cause = Cause(
        choices.pickBy,
        runsOnWords(pick.model, pick.effort, between: ' '),
      );
      s.record = s.record.copyWith(
        choices: s.record.choices.copyWith(
          pick: null,
          pickWaitsOn: null,
          pickCompacted: false,
        ),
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
