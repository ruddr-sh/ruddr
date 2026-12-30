import 'dart:convert';
import 'dart:math';

import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// The generated runs (S156 round 7, the agreed model's A6; the owner's
/// note on patches/p1: "Make the state machine testable as a unit, so we
/// can have it very robust"). Each seed plays one run, deterministic:
/// commands from every asker; the reports each effect owes, delivered
/// late, twice or never, for closed records or from another attempt;
/// restarts; hc losing terminals. After every step, the model's rules are
/// checked. A failure prints its seed and its steps, shortened to the
/// fewest that still fail.
///
/// A land plays seeds 1 to 3000, about a minute on GitHub's machines, always
/// the same ones, so none fails on a unit that didn't touch the machine
/// (S751). A unit that touches it plays others too, as a try, its first seed
/// and how many given, and tells the coordinator which:
///
///     dart run test/agents/support/wide_runs.dart 40001 32000
void main() {
  test(
    'Given 3000 seeded runs of 160 steps each, from every asker, with each effect\'s reports delivered late, twice, never, for closed records or from another attempt, and the server restarting and hc losing terminals among them, '
    'when each step is asked, '
    'then after every one the record keeps the model\'s rules.',
    () {
      final broken = brokenRuns(first: 1, count: 3000, atMost: 1);

      expect(broken, isEmpty);
    },
  );
}

/// The runs of the [count] seeds from [first] on that break one of the
/// model's rules, each with its seed and its fewest steps: all of them, or
/// the first [atMost].
List<String> brokenRuns({required int first, required int count, int? atMost}) {
  final broken = <String>[];
  for (var seed = first; seed < first + count; seed++) {
    final generated = _Generator(seed).generate(160);
    if (generated.failure == null) continue;
    broken.add(_shrunk(seed, generated.steps));
    if (broken.length == atMost) break;
  }
  return broken;
}

/// One step of a run, concrete, so a shortened run replays as it ran.
sealed class _Spec {
  const _Spec();
}

final class _First extends _Spec {
  const _First(
    this.kind, {
    this.bringIn = false,
    this.by = Asker.you,
    this.allPaused = false,
  });

  final AgentKind kind;
  final bool bringIn;

  /// Who asked it, and whether Pause all stands as they do (S696).
  final Asker by;
  final bool allPaused;

  @override
  String toString() =>
      '${bringIn ? 'bring in' : 'launch'} ${kind.name}, by ${by.name}'
      '${allPaused ? ', Pause all standing' : ''}';
}

final class _Ask extends _Spec {
  const _Ask(this.move);

  final AgentMove move;

  @override
  String toString() => _describe(move);
}

final class _Pass extends _Spec {
  const _Pass(this.by);

  final Duration by;

  @override
  String toString() => 'pass ${by.inSeconds} s';
}

final class _World extends _Spec {
  const _World({
    required this.projectHeld,
    required this.teamPausing,
    required this.membersPausing,
    required this.allPaused,
    required this.comesBackLarge,
  });

  final bool projectHeld;
  final bool teamPausing;
  final bool membersPausing;
  final bool allPaused;

  /// Whether it's large and more than an hour from its last turn (S708).
  final bool comesBackLarge;

  @override
  String toString() =>
      'world: rename ${projectHeld ? 'holds' : 'off'}, '
      'team ${teamPausing ? 'pausing' : 'not pausing'}, '
      'members ${membersPausing ? 'pausing' : 'not pausing'}, '
      'Pause all ${allPaused ? 'stands' : 'off'}, '
      '${comesBackLarge ? 'large after an hour' : 'small or warm'}';
}

final class _Restart extends _Spec {
  const _Restart(this.terminals, {required this.sessionHeld});

  final List<HcTerminal> terminals;
  final bool sessionHeld;

  @override
  String toString() =>
      'restart with hc running '
      '${[for (final it in terminals) '${it.address}(${it.attempt}, ${it.status.name})']}'
      '${sessionHeld ? ', its session held' : ''}';
}

/// A run's steps, and the first rule one of them broke.
final class _Played {
  const _Played(this.steps, this.failure);

  final List<_Spec> steps;
  final String? failure;
}

/// Plays [steps] as they are: the first rule broken, with its step.
String? _replay(List<_Spec> steps) {
  final player = _Player();
  for (var index = 0; index < steps.length; index++) {
    if (player.apply(steps[index]) case final broken?) {
      return 'step $index, ${steps[index]}: $broken';
    }
    if (player.agent.record.deleted) return null;
  }
  return null;
}

/// [steps], shortened to the fewest that still fail: steps dropped,
/// in halves then one by one, while it still fails.
String _shrunk(int seed, List<_Spec> steps) {
  var fewest = steps;
  var replays = 0;
  var chunk = max(1, fewest.length ~/ 2);
  while (replays < 4000) {
    var dropped = false;
    var index = 1;
    while (index < fewest.length && replays < 4000) {
      final candidate = [
        ...fewest.sublist(0, index),
        ...fewest.sublist(min(index + chunk, fewest.length)),
      ];
      replays++;
      if (_replay(candidate) != null) {
        fewest = candidate;
        dropped = true;
      } else {
        index += chunk;
      }
    }
    if (!dropped) {
      if (chunk == 1) break;
      chunk = max(1, chunk ~/ 2);
    }
  }
  return [
    'seed $seed: ${_replay(fewest)}',
    'in ${fewest.length} steps (of ${steps.length}):',
    for (final (index, step) in fewest.indexed) '  $index. $step',
  ].join('\n');
}

const _statuses = [
  AgentState.idle,
  AgentState.idle,
  AgentState.working,
  AgentState.working,
  AgentState.done,
  AgentState.blocked,
  AgentState.error,
  AgentState.unknown,
];

/// One seeded run, generated as it plays: each step chosen from where the
/// agent is, and from the reports its effects owe.
final class _Generator {
  _Generator(this.seed) : random = Random(seed);

  final int seed;
  final Random random;
  final player = _Player();
  final steps = <_Spec>[];
  final owed = <AgentMove>[];

  /// hc's terminals of the agent's chat, by address.
  final terminals = <String, HcTerminal>{};
  var named = 0;

  T pick<T>(List<T> of) => of[random.nextInt(of.length)];
  bool chance(int percent) => random.nextInt(100) < percent;

  AgentRun get agent => player.agent;

  _Played generate(int count) {
    final first = _First(
      pick(const [AgentKind.claude, AgentKind.codex]),
      bringIn: chance(30),
      by: chance(30) ? Asker.agent : Asker.you,
      allPaused: chance(20),
    );
    if (_take(first) case final broken?) return _Played(steps, broken);
    for (var step = 0; step < count; step++) {
      if (_take(_Pass(Duration(seconds: random.nextInt(90))))
          case final broken?) {
        return _Played(steps, broken);
      }
      if (chance(3)) _take(_Pass(Duration(hours: random.nextInt(7))));
      if (chance(6)) {
        _take(
          _World(
            projectHeld: chance(25) ? !agent.projectHeld : agent.projectHeld,
            teamPausing: chance(25) ? !agent.teamPausing : agent.teamPausing,
            membersPausing: chance(25)
                ? !agent.membersPausing
                : agent.membersPausing,
            allPaused: chance(25) ? !agent.allPaused : agent.allPaused,
            comesBackLarge: chance(50),
          ),
        );
      }
      final _Spec spec;
      if (chance(3)) {
        spec = _restart();
      } else {
        final move = owed.isNotEmpty && chance(55) ? _owedMove() : _anyMove();
        if (move == null) continue;
        spec = _Ask(move);
      }
      if (_take(spec) case final broken?) return _Played(steps, broken);
      if (agent.record.deleted) break;
    }
    return _Played(steps, null);
  }

  String? _take(_Spec spec) {
    steps.add(spec);
    final mark = spec is _First ? 0 : agent.effects.length;
    final broken = player.apply(spec);
    if (broken != null) return 'step ${steps.length - 1}, $spec: $broken';
    if (spec case _Ask(:final move)) _track(move);
    _owe(agent.effects.sublist(mark));
    return null;
  }

  AgentMove? _owedMove() {
    final index = random.nextInt(owed.length);
    final move = owed[index];
    // Some come twice; some never.
    if (!chance(20)) owed.removeAt(index);
    if (chance(5)) return null;
    return move;
  }

  String _terminal() => 'h${++named}';

  AgentMove _anyMove() {
    final live = agent.record.live?.terminal;
    final terminal = live != null && chance(85) ? live : pick(['h0', 'old']);
    final interruption = interruptionOf(
      pick(const [
        InterruptionCause.connection,
        InterruptionCause.capacity,
        InterruptionCause.usageLimit,
        InterruptionCause.login,
      ]),
      agent.now,
    );
    // The attempt under way, an earlier one, or one never made.
    final attempt = switch (random.nextInt(10)) {
      < 7 => agent.attempt,
      < 9 => agent.attempt - 1,
      _ => agent.attempt + 1,
    };
    // Any id it gave, open or closed, or one it never gave.
    final id = random.nextInt(agent.record.nextId + 1);
    return pick<AgentMove>([
      Reported(terminal, pick(_statuses), asks: chance(15)),
      Reported(terminal, pick(_statuses)),
      // Blocked on what no Allow? answers, or in error, dated by hc or
      // not (S213).
      Reported(
        terminal,
        AgentState.blocked,
        ownBlock: true,
        since: chance(50) ? agent.now : null,
      ),
      Reported(
        terminal,
        AgentState.error,
        since: chance(50) ? agent.now : null,
      ),
      // Its transcript read up to its error, its screen looked at on its
      // block, its usage limit met under a `/compact`, and its
      // subscription's room changed (S219).
      ErrorRead(terminal),
      BlockLooked(terminal),
      const LimitMet(),
      const RoomChanged(),
      Typed(terminal),
      Typed(terminal, ask: id),
      NotTyped(terminal, ask: id),
      // Its message left in its agent's box (S335), or gone nowhere (S853).
      LeftInBox(terminal, ask: id, stays: chance(50)),
      LeftInBox(terminal, ask: id, again: true),
      // Held again as its pause ends its terminal (S853).
      WaitsAgain(terminal, ask: id),
      // Held as it goes in, by its row (S857).
      HeldAs(terminal, ask: id, held: id),
      // A held one that stands with no line, or was left in its box; and its
      // transcripts read since its terminal ended (S857).
      SentAs(terminal, ask: id, send: 'send $id'),
      ReadToEnd(terminal),
      LaneAnswered(terminal, ask: id, unsure: chance(20)),
      // Taken with no line of it (S752).
      TookUnseen(terminal, ask: id),
      // Its transcript's evidence of any ask, or of a message none asked
      // (S207).
      Sending(terminal, ask: id, form: 'form $id'),
      Took(
        terminal,
        form: 'form ${random.nextInt(agent.record.nextId + 1)}',
        at: agent.now,
        queued: chance(30),
        line: chance(50) ? 'line $id' : null,
      ),
      Pulled(
        terminal,
        form: 'form ${random.nextInt(agent.record.nextId + 1)}',
        at: chance(50) ? agent.now : null,
      ),
      Queued(terminal, queued: chance(30)),
      TurnBegan(terminal, at: agent.now),
      // A message of yours beginning it, typed in its terminal (S685).
      TurnBegan(terminal, at: agent.now, yours: true),
      TurnEnded(terminal),
      TurnEnded(terminal, at: agent.now),
      VersionRead(
        terminal,
        pick(const ['2.1.300', '2.1.330', '2.1.340']),
        launched: chance(50),
      ),
      TurnFailed(terminal, interruption),
      Compacted(terminal),
      ContextDropped(terminal),
      switch (pick(const [
        (<String>{}, <String>{}, <String>{}),
        ({'b1'}, <String>{}, <String>{}),
        ({'b1', 'b2'}, <String>{}, {'c1'}),
        ({'b3'}, {'w1'}, <String>{}),
      ])) {
        (final running, final wakes, final crons) => BackgroundRead(
          terminal,
          running: running,
          wakes: wakes,
          crons: crons,
        ),
      },
      SessionKnown(terminal),
      FoundMute(terminal),
      ProcessEnded(terminal),
      // Its program's exits and someone's end (S213).
      ProcessEnded(terminal, exitCode: pick(const [0, 1, 3])),
      ProcessEnded(terminal, exitCode: 137, killed: true),
      TerminalLost(terminal),
      Pause(
        why: pick(const [
          PauseCause.you,
          PauseCause.pauseAll,
          PauseCause.weekly,
          PauseCause.rename,
          PauseCause.team,
        ]),
        now: chance(25),
        by: chance(60) ? agent.now.add(const Duration(minutes: 1)) : null,
      ),
      // Pause all with Compact large contexts first, and Pause now after it
      // (S708).
      Pause(
        why: PauseCause.pauseAll,
        by: agent.now.add(const Duration(minutes: 1)),
        compactsFirst: true,
      ),
      Pause(
        why: PauseCause.pauseAll,
        now: true,
        by: agent.now.add(const Duration(minutes: 1)),
      ),
      const CancelPause(),
      Resume(why: pick(ResumeCause.values)),
      const Archive(),
      const Reopen(),
      // Each with its answer of whether it moves the chat to the agent
      // picked for it, asked as it came (S650).
      YourMessage(handsOver: chance(30)),
      YourMessage(handsOver: chance(30)),
      YourNote(handsOver: chance(30)),
      const YourNote(goesIn: true),
      TheirMessage(handsOver: chance(30)),
      // A command it runs as it stands, by its attempt (S782).
      Held(
        handsOver: chance(20),
        asItStands: agent.record.attempt.isOdd,
      ),
      Held(yours: false, handsOver: chance(20)),
      HeldAnew(
        gone: [
          for (final it in agent.record.batches)
            if (it.open) it.id,
        ],
        yours: [chance(50), if (chance(50)) chance(50)],
        asItStands: {if (agent.record.attempt.isOdd) 0},
      ),
      const CompactNow(),
      CompactNow(focus: pick(const ['', 'the review']), by: Asker.agent),
      const IdleCompact(),
      StartFresh(byRole: chance(50)),
      const StartFresh(by: Asker.agent),
      const UndoFresh(),
      Pick(
        RunsOn(model: pick(['opus', 'sonnet']), effort: pick(['high', 'low'])),
        runsOnIt: chance(20),
      ),
      const DropPick(),
      // Another agent picked to take the chat over, or the one waiting
      // taken back, by you or its coordinator (S650), and the last message
      // that would move it cancelled.
      PickAgent(
        chance(25)
            ? null
            : NextChoice(
                pick([
                  for (final kind in const [
                    AgentKind.claude,
                    AgentKind.codex,
                    AgentKind.grok,
                  ])
                    if (kind != agent.record.kind) kind,
                ]),
                model: chance(50) ? pick(['terra', 'sol']) : null,
                effort: 'high',
                role: pick(['reviewer', null]),
                back: chance(30),
              ),
        by: pick(const [Asker.you, Asker.agent]),
      ),
      const HeldCancelled(),
      TakeRole(pick(['coordinator', 'reviewer', null]), hasIt: chance(20)),
      const Stop(),
      const Detach(),
      Relaunch(pick(RelaunchCause.values)),
      // What Ruddr has for it, and the work that brings it (S782).
      Owes(pick(const [null, ...OwedLaunch.values])),
      Owes(pick(OwedLaunch.values)),
      const WorkCame(),
      const YourMessage(asItStands: true),
      const DropRelaunch(),
      MoveTo(
        pick(const ['2.1.330', '2.1.340']),
        foundAt: agent.now.subtract(Duration(seconds: random.nextInt(120))),
        now: chance(30),
      ),
      StartMove(
        id.isEven ? agent.record.openVersionMove?.id ?? id : id,
        at: agent.now,
      ),
      const NextTry(),
      const NextTry(),
      const GiveUp(),
      const NobodyAsked(),
      InterruptionKept(
        id.isEven ? agent.record.openInterruption?.id ?? id : id,
        interruption,
      ),
      HeldGone(id),
      // An event for you, now or a moment before: one no newer than the
      // record's is stale (S211).
      ForYouCame(
        pick(ForYouKind.values),
        agent.now.subtract(Duration(seconds: random.nextInt(3))),
      ),
      if (chance(10)) const Delete(),
      Launched(attempt, _terminal()),
      LaunchRefused(attempt, 'refused'),
      LaunchLost(attempt),
      AttemptEnded(attempt, exitCode: pick(const [null, 0, 1])),
      ComingInStep(attempt, pick(ComingIn.values)),
      DidNotComeIn(attempt, 'gone'),
      NoStatus(attempt),
      NoTerminal(attempt),
      NoSession(attempt),
      PauseCompacts(attempt, compacts: chance(50)),
      PauseStepOver(attempt),
      TurnCut(attempt, stopped: chance(70), pressed: chance(80)),
      PauseDue(agent.now),
      const NotBack(),
      RoleCompactSkipped(attempt),
      PickTaken(attempt),
      PickRefused(attempt, 'no such model'),
      TypeFailed(attempt, 'gone'),
    ]);
  }

  /// The server's restart, hc sometimes losing every terminal first.
  _Spec _restart() {
    if (chance(40)) terminals.clear();
    return _Restart(
      [
        for (final terminal in terminals.values)
          HcTerminal(
            terminal.address,
            attempt: terminal.attempt,
            createdAt: terminal.createdAt,
            status: pick(_statuses),
            asks: chance(10),
          ),
      ],
      sessionHeld: chance(20),
    );
  }

  /// What hc runs after [move]: its new terminals, its ended ones.
  void _track(AgentMove move) {
    switch (move) {
      case Launched(:final attempt, :final terminal):
        terminals.putIfAbsent(
          terminal,
          () => HcTerminal(terminal, attempt: attempt, createdAt: agent.now),
        );
      case ProcessEnded(:final terminal) || TerminalLost(:final terminal):
        terminals.remove(terminal);
      case AttemptEnded(:final attempt):
        terminals.removeWhere((_, it) => it.attempt == attempt);
      default:
        break;
    }
  }

  /// The reports [effects] owe, delivered later in any order.
  void _owe(List<AgentEffect> effects) {
    for (final effect in effects) {
      switch (effect) {
        case Launch(:final attempt):
          owed.add(
            pick<AgentMove>([
              Launched(attempt, _terminal()),
              Launched(attempt, _terminal()),
              Launched(attempt, _terminal()),
              LaunchRefused(attempt, 'refused'),
              LaunchLost(attempt),
              AttemptEnded(attempt),
            ]),
          );
        case WentInUnseen():
          // The service draws it.
          break;
        case Wake(:final why):
          // The service asks its resume once its pause at its end is in.
          owed.add(Resume(why: why));
        case Replay(:final attempt):
          final found = terminals.values
              .where((it) => it.attempt == attempt)
              .firstOrNull;
          owed.add(Launched(attempt, found?.address ?? _terminal()));
        case EndTerminal(:final terminal):
          owed.add(
            chance(80) ? ProcessEnded(terminal) : TerminalLost(terminal),
          );
        case Interrupt(:final terminal):
          owed.addAll([
            Reported(terminal, AgentState.idle),
            TurnEnded(terminal),
          ]);
        case TypeIn(
          :final terminal,
          :final what,
          :final attempt,
          :final ask,
          :final batch,
        ):
          switch (what) {
            case Typing.message ||
                Typing.held ||
                Typing.resumeNote ||
                Typing.loop ||
                Typing.goal:
              // The lane tells each ask: typed, or now and then not; its
              // transcript, its line, now and then queued first, and its
              // turn's end after it (S207).
              final form = 'form $ask';
              final over = agent.now.add(const Duration(seconds: 1));
              owed.addAll([
                Sending(terminal, ask: ask!, form: form, held: ask),
                if (chance(90))
                  Typed(terminal, ask: ask)
                else
                  NotTyped(terminal, ask: ask),
                LaneAnswered(terminal, ask: ask),
                if (batch != null) HeldGone(batch),
                if (chance(25))
                  Took(terminal, form: form, at: agent.now, queued: true),
                // Now and then pulled back by Up, untaken.
                if (chance(5))
                  // Now and then one the server holds still (S857).
                  Pulled(
                    terminal,
                    form: form,
                    at: agent.now,
                    stillHeld: {if (ask % 4 == 0) ask},
                  )
                else
                  Took(terminal, form: form, at: agent.now),
                Reported(terminal, AgentState.working),
                Reported(terminal, AgentState.idle),
                if (chance(15))
                  TurnFailed(
                    terminal,
                    interruptionOf(InterruptionCause.capacity, over),
                  )
                else
                  TurnEnded(terminal, at: over),
              ]);
              if (attempt != null && chance(20)) {
                owed.add(TypeFailed(attempt, 'gone'));
              }
            case Typing.compact:
              owed.addAll([
                // Its second look hands it to hc, now and then not.
                if (chance(90)) Handed(terminal, ask: ask!, at: agent.now),
                if (chance(90))
                  Typed(terminal, ask: ask)
                else
                  NotTyped(terminal, ask: ask!),
                LaneAnswered(terminal, ask: ask),
                Reported(terminal, AgentState.working),
                Reported(terminal, AgentState.idle),
                if (chance(50))
                  Compacted(terminal)
                else
                  ContextDropped(terminal),
              ]);
            case Typing.pick:
              owed.addAll([
                if (chance(85))
                  Typed(terminal, ask: ask)
                else
                  NotTyped(terminal, ask: ask!),
                LaneAnswered(terminal, ask: ask),
                switch (random.nextInt(10)) {
                  < 7 => PickTaken(attempt ?? 0),
                  < 9 => PickRefused(attempt ?? 0, 'no such model'),
                  _ => TypeFailed(attempt ?? 0, 'gone'),
                },
              ]);
            case Typing.window:
              // The lane tells it typed, now and then not, and its output
              // reads its window, now and then never (S596).
              owed.addAll([
                if (chance(85))
                  Typed(terminal, ask: ask)
                else
                  NotTyped(terminal, ask: ask!),
                LaneAnswered(terminal, ask: ask),
                if (chance(70)) WindowRead(terminal, 100000),
              ]);
          }
        case CheckPauseCompaction(:final attempt):
          owed.add(PauseCompacts(attempt, compacts: chance(30)));
        case CheckPauseStep(:final attempt):
          // Its step's end, now and then never told: its minute's then.
          final by = agent.record.openPause?.by;
          owed.addAll([
            if (chance(80)) PauseStepOver(attempt),
            if (by != null) PauseDue(by),
          ]);
        case CutTurn(:final attempt, :final terminal):
          // Its turn stopped, or not, hc's word of it before or after.
          final stopped = chance(80);
          owed.addAll([
            if (stopped) Reported(terminal, AgentState.idle),
            if (stopped) TurnEnded(terminal, at: agent.now),
            TurnCut(attempt, stopped: stopped, calls: const {'b9'}),
            if (agent.record.openPause?.by case final by?) PauseDue(by),
          ]);
        case After(:final after, :final move):
          if (chance(70)) _take(_Pass(after));
          owed.add(move);
        // A move's failure to another agent owes none: the service puts
        // its row back, and its Wake, if any, comes beside it (S650).
        case Hold() ||
            Forget() ||
            SendTyped() ||
            WentIn() ||
            Lineless() ||
            HandoverFailed() ||
            HandoverCalledOff():
          break;
      }
    }
  }
}

/// Plays steps on one agent's run, checking the model's rules after each.
final class _Player {
  late AgentRun agent;

  String? apply(_Spec spec) {
    switch (spec) {
      case _First(:final kind, :final bringIn, :final by, :final allPaused):
        agent = bringIn
            ? AgentRun.broughtIn(
                ComingIn.loading,
                kind: kind,
                by: by,
                allPaused: allPaused,
              )
            : AgentRun.launched(kind: kind, by: by, allPaused: allPaused);
        return _Rules.check(
          before: null,
          move: null,
          world: agent.world,
          moved: null,
          after: agent.record,
        );
      case _Pass(:final by):
        agent.pass(by);
        return null;
      case _World(
        :final projectHeld,
        :final teamPausing,
        :final membersPausing,
        :final allPaused,
        :final comesBackLarge,
      ):
        agent
          ..comesBackLarge = comesBackLarge
          ..projectHeld = projectHeld
          ..teamPausing = teamPausing
          ..membersPausing = membersPausing
          ..allPaused = allPaused;
        return null;
      case _Restart(:final terminals, :final sessionHeld):
        return _restart(terminals, sessionHeld: sessionHeld);
      case _Ask(:final move):
        return _ask(agent.record, move);
    }
  }

  String? _restart(List<HcTerminal> terminals, {required bool sessionHeld}) {
    final before = agent.record;
    final restored = AgentRecord.fromJson(
      (jsonDecode(jsonEncode(before.toJson())) as Map).cast(),
    );
    // The restore: the records and their deadlines as stored.
    if (jsonEncode(restored.toJson()) != jsonEncode(before.toJson())) {
      return 'the restore reads back otherwise';
    }
    final move = Recovered(terminals, sessionHeld: sessionHeld);
    final asked = AgentMachine.ask(restored, move, agent.world);
    if (asked case Moved(:final effects)) {
      // Each stored wait armed again, for what's left of it.
      final armed = [
        for (final it in restored.deadlines)
          After(
            it.at.isBefore(agent.now)
                ? Duration.zero
                : it.at.difference(agent.now),
            it.move,
          ),
      ];
      if (effects.length < armed.length ||
          jsonEncode([for (final it in effects.take(armed.length)) '$it']) !=
              jsonEncode([for (final it in armed) '$it'])) {
        return 'the restore armed ${effects.take(armed.length)}, '
            'not its stored waits $armed';
      }
    }
    agent.record = restored;
    return _ask(restored, move);
  }

  String? _ask(AgentRecord before, AgentMove move) {
    final original = jsonEncode(before.toFullJson());
    final world = agent.world;
    final asked = AgentMachine.ask(before, move, world);
    final again = AgentMachine.ask(before, move, world);
    if (jsonEncode(before.toFullJson()) != original) {
      return 'the step changed its input record';
    }
    if (asked.toString() != again.toString()) {
      return 'not deterministic: $asked / $again';
    }
    if (before.deleted && asked is! Refused) return 'a deleted record moved';
    switch (asked) {
      case Refused():
        return _Rules.passedBy(before, move);
      case final Moved moved:
        agent.ask(move);
        return _Rules.passedBy(moved.record, move) ??
            _Rules.pastItsMinute(moved.record, move) ??
            _Rules.check(
              before: before,
              move: move,
              world: world,
              moved: moved,
              after: moved.record,
            );
    }
  }
}

/// The model's rules, checked after every step (A6).
abstract final class _Rules {
  static String? check({
    required AgentRecord? before,
    required AgentMove? move,
    required AgentWorld world,
    required Moved? moved,
    required AgentRecord after,
  }) =>
      _settled(after, world) ??
      _waits(after) ??
      _stored(after) ??
      _shape(after) ??
      _wire(after) ??
      _stops(after) ??
      (before == null || move == null
          ? null
          : _theirEnd(before, move, after)) ??
      (before == null ? null : _forYou(before, after)) ??
      (before == null || move == null || moved == null
          ? null
          : _pulled(before, move, moved) ??
                _launchesForWork(before, move, world, moved) ??
                _compactsBefore(before, move, moved) ??
                _beforeItsWord(moved) ??
                _allPaused(before, move, world, moved) ??
                _reportOwn(before, move, moved) ??
                _logged(before, move, moved) ??
                _effects(before, move, world, moved));

  /// From a pull on (S685): nothing goes into its agent but yours and the
  /// pause's own `/compact`, and its turn, once over, never opens again.
  static String? _pulled(AgentRecord before, AgentMove move, Moved moved) {
    final after = moved.record;
    final (was, now) = (before.openPause, after.openPause);
    if (was == null || now == null || was.id != now.id) return null;
    if (was.turnOver && !now.turnOver) return 'its pulled turn opened again';
    if (!was.holdsTheirs || !now.holdsTheirs) return null;
    for (final effect in moved.effects) {
      if (effect is! TypeIn || effect.what == Typing.compact) continue;
      final yours = switch (effect.what) {
        Typing.message => move is YourMessage || move is YourNote,
        Typing.held => after.batches.any(
          (it) => it.id == effect.batch && it.yours,
        ),
        _ => false,
      };
      if (!yours) return '$effect went into a pausing agent';
    }
    return null;
  }

  /// What Ruddr has for its agent goes with work alone, and ahead of it
  /// (S782): it leaves a rest only for what you or another agent asked, or
  /// for work, and at rest that work is never typed before it.
  static String? _launchesForWork(
    AgentRecord before,
    AgentMove move,
    AgentWorld world,
    Moved moved,
  ) {
    final after = moved.record;
    final open = after.openMove;
    bool asked(AgentRecord record) =>
        record.choices.fresh ||
        record.choices.role != null ||
        record.choices.relaunch != null ||
        record.handsOver;
    if (before.openMove == null &&
        open != null &&
        open.from is Running &&
        (open.kind == MoveKind.relaunch || open.kind == MoveKind.fresh) &&
        !asked(before) &&
        !before.workHeld &&
        !after.workHeld &&
        move is! WorkCame &&
        move is! StartFresh &&
        // One found mute never rested: it's started again.
        !(after.terminalAt(open.stops ?? '')?.mute ?? false) &&
        move is! TakeRole &&
        move is! Relaunch &&
        move is! StartMove) {
      return 'it left its rest with no work for it';
    }
    if (before.launchesFirst &&
        !world.projectHeld &&
        !(move is YourMessage && move.asItStands)) {
      for (final effect in moved.effects) {
        if (effect is TypeIn &&
            (effect.what == Typing.message || effect.what == Typing.held)) {
          return '$effect went in ahead of the launch it owes';
        }
      }
    }
    return null;
  }

  /// Nothing goes into an agent that has yet to give its first word (S899),
  /// however it starts, and whoever wrote it.
  static String? _beforeItsWord(Moved moved) {
    for (final effect in moved.effects) {
      if (effect is TypeIn &&
          !(moved.record.terminalAt(effect.terminal)?.firstStatus ?? true)) {
        return '$effect went in before its agent\'s first word';
      }
    }
    return null;
  }

  /// A pause compacts nobody it wasn't asked to, but the weekly one, and
  /// nobody after Pause now; and nothing goes into one that compacts before
  /// its first turn until that's over (S708).
  static String? _compactsBefore(
    AgentRecord before,
    AgentMove move,
    Moved moved,
  ) {
    final after = moved.record;
    bool pauses(AgentRecord record) => record.compactions.any(
      (it) => it.open && it.asked(CompactionFor.pause),
    );
    final pause = after.openPause;
    if (pauses(after) &&
        !pauses(before) &&
        !(pause?.compactsFirst ?? false) &&
        pause?.cause != PauseCause.weekly) {
      return 'compacted to pause, unasked: ${pause?.cause.name}';
    }
    if ((pause?.hurriedAt != null) && !(pause!.marked) && pauses(after)) {
      return 'compacts on past Pause now';
    }
    final resumes = before.compactions.where(
      (it) => it.open && it.asked(CompactionFor.resume) && it.terminal != null,
    );
    if (resumes.isEmpty || before.stand is! Compacting) return null;
    final id = resumes.last.id;
    // One that couldn't go in in time let go of what it held, any other's ask
    // of it waiting on (S708).
    if (!after.compactions.any(
      (it) => it.open && it.id == id && it.asked(CompactionFor.resume),
    )) {
      return null;
    }
    for (final effect in moved.effects) {
      if (effect is TypeIn && effect.what != Typing.compact) {
        return '$effect went ahead of its compaction to resume';
      }
    }
    return null;
  }

  /// A pull's minute, over, leaves none of its agents up but one that has
  /// named no session yet, which has its own wait (S699), and one that
  /// compacts first, on its way to its compaction or in it (S708).
  static String? pastItsMinute(AgentRecord after, AgentMove move) {
    if (move is! PauseDue) return null;
    final pause = after.openPause;
    final by = pause?.by;
    if (by == null ||
        by.isAfter(move.by) ||
        pause!.marked ||
        !(after.liveTerminal?.named ?? false)) {
      return null;
    }
    if (pause.compactsFirst &&
        pause.hurriedAt == null &&
        (pause.step == PauseStep.compaction ||
            after.typedCompaction != null ||
            after.endsCompaction)) {
      return null;
    }
    return 'up past its pause\'s minute, ${after.phase.name}: ${after.stand}';
  }

  /// Pause all, as it's pulled, passes nobody by (S696): whatever of
  /// [after] runs, is on its way or comes back by itself is held or pauses
  /// for it, but one your archive stops, or that ends with no session.
  static String? passedBy(AgentRecord after, AgentMove move) {
    if (move is! Pause || move.why != PauseCause.pauseAll) return null;
    final pause = after.pauses.lastOrNull;
    if (!after.goesOn ||
        AgentMachine.rowOf(after).inPauseAll ||
        pause?.goal == PauseGoal.archived ||
        (pause?.phase == PausePhase.ended && pause!.marked)) {
      return null;
    }
    return 'Pause all passed it by, ${after.phase.name}: ${after.stand}';
  }

  /// Under Pause all (S696): what it holds runs nothing and is held until
  /// your word, what it pulls ends held or ended, and while it stands
  /// nothing of Ruddr's own brings a paused one back.
  static String? _allPaused(
    AgentRecord before,
    AgentMove move,
    AgentWorld world,
    Moved moved,
  ) {
    final after = moved.record;
    final launches = moved.effects.any((it) => it is Launch);
    if (after.heldByAll && after.openMove == null && after.live != null) {
      return 'held by Pause all with a terminal';
    }
    final yours = switch (move) {
      StartFresh(:final by, :final byRole) => !byRole && by == Asker.you,
      Resume(:final why) => why.isYours,
      UndoFresh() ||
      YourMessage() ||
      YourNote() ||
      Held(yours: true) ||
      LetGo() ||
      CancelPause() ||
      Archive() ||
      Reopen() ||
      Detach() ||
      Stop() ||
      Delete() => true,
      _ => false,
    };
    if (yours) return null;
    // A restart's try of one you let go by name goes on: only one held
    // waits.
    if (world.allPaused &&
        launches &&
        move is! NextTry &&
        (before.stand is Paused || before.stand is Ended)) {
      return 'launched by ${move.name} while Pause all stands';
    }
    if (before.heldByAll && before.openMove == null) {
      if (launches) return 'launched by ${move.name} under Pause all\'s hold';
      // Picked back as its move was held (S746), the agent it left stands
      // as it did: one that had ended has nothing Pause all holds.
      final backEnded =
          before.stillMoving != null &&
          after.stillMoving == null &&
          after.stand is Ended;
      if (!after.heldByAll && !backEnded) return 'let go by ${move.name}';
    }
    final pull = before.openPause;
    if (pull == null ||
        pull.cause != PauseCause.pauseAll ||
        pull.goal != PauseGoal.paused) {
      return null;
    }
    if (launches) return 'launched by ${move.name} as Pause all pulls it';
    // With no session in time, its terminal ends as Stop ends one (S168).
    final stops =
        after.pauses.lastOrNull?.phase == PausePhase.ended &&
        after.pauses.last.marked;
    return after.stand is Pausing ||
            after.heldByAll ||
            after.stand is Ended ||
            stops
        ? null
        : 'pulled by Pause all, and ${after.phase.name} by ${move.name}';
  }

  /// Each rule above: none is left due once a step ends. A report that
  /// changes nothing finds nothing for the rules to carry on.
  static String? _settled(AgentRecord after, AgentWorld world) {
    final idle = AgentMachine.ask(after, const HeldGone(-1), world);
    if (idle case Moved(:final record, :final effects)) {
      if (effects.isNotEmpty ||
          jsonEncode(record.toFullJson()) != jsonEncode(after.toFullJson())) {
        return 'a rule was left due: $effects, ${record.stand}';
      }
    }
    return null;
  }

  /// Every open wait has its deadline, its attempt's; a closed one none.
  static String? _waits(AgentRecord after) {
    String? wrong(Deadline? deadline, AttemptMove? due, String what) {
      if (due == null) {
        return deadline == null ? null : '$what has a deadline $deadline';
      }
      if (deadline == null ||
          deadline.move.name != due.name ||
          deadline.move.attempt != due.attempt) {
        return '$what waits for ${due.name} with $deadline';
      }
      return null;
    }

    for (final it in after.launches) {
      final terminal = after.terminalAt(it.terminal);
      final due = switch (it.phase) {
        LaunchPhase.lost when it.waits => NoTerminal(it.attempt),
        LaunchPhase.launched
            when it.waits &&
                terminal != null &&
                terminal.live &&
                !terminal.firstStatus &&
                // One that asks something waits on you, with no limit (S677).
                terminal.status != AgentState.blocked =>
          NoStatus(it.attempt),
        _ => null,
      };
      if (wrong(it.deadline, due, 'launch ${it.id}') case final broken?) {
        return broken;
      }
    }
    for (final it in after.compactions) {
      final terminal = after.terminalAt(it.terminal);
      final due = switch (it.phase) {
        // A role's, owed on its terminal, waits to go in (S133).
        CompactionPhase.owed
            when it.asked(CompactionFor.role) && it.terminal != null =>
          RoleCompactSkipped(it.attempt),
        // One that goes first as its agent is back, which hc refused there,
        // waits no longer for its next ready (S708), and a pause that meets
        // it leaves it as it is.
        CompactionPhase.owed
            when it.goesFirst &&
                it.waitsAfter > 0 &&
                terminal != null &&
                terminal.live &&
                (it.deadline != null ||
                    (after.openPause == null &&
                        terminal.readies <= it.waitsAfter)) =>
          RoleCompactSkipped(it.attempt),
        // Every compaction handed to hc waits for its proof within its one
        // limit, whoever asked it (compaction-path/p2 A).
        CompactionPhase.asked ||
        CompactionPhase.typed when it.handed => CompactionLate(it.attempt),
        _ => null,
      };
      if (wrong(it.deadline, due, 'compaction ${it.id}') case final broken?) {
        return broken;
      }
    }
    for (final it in after.pauses) {
      // One Pause all met on its way waits for no session: it stops as it's
      // up (S696). Nor does one stopping its agent already, as the next one
      // takes its chat over (S751): it waits for that terminal's end.
      final stopsAlready = it.marked && it.deadline == null;
      if (it.open && !after.hasSession && !it.onItsWay && !stopsAlready) {
        if (wrong(it.deadline, NoSession(it.attempt), 'pause ${it.id}')
            case final broken?) {
          return broken;
        }
      } else if (!it.open && it.deadline != null) {
        return 'pause ${it.id}, closed, has a deadline';
      }
    }
    return null;
  }

  /// Stored whole, and read back as stored; each record once, each held
  /// message once, no task both running and ended.
  static String? _stored(AgentRecord after) {
    final stored = AgentRecord.fromJson(
      (jsonDecode(jsonEncode(after.toJson())) as Map).cast(),
    );
    if (jsonEncode(stored.toJson()) != jsonEncode(after.toJson())) {
      return 'reads back otherwise';
    }
    final ids = [for (final it in after.records) it.id];
    if (ids.toSet().length != ids.length ||
        ids.any((id) => id < 1 || id >= after.nextId)) {
      return 'its records\' ids are $ids, next ${after.nextId}';
    }
    // A1: a newer interruption replaces the old failure, including its
    // open bookkeeping. Old failures must not accumulate as open records.
    if (after.interruptions.length > 1) {
      return 'older interruptions survive their replacement: '
          '${after.interruptions}';
    }
    if (after.batches.any((it) => it.messages < 1) ||
        after.held !=
            after.batches
                .where((it) => it.open)
                .fold(0, (sum, it) => sum + it.messages)) {
      return 'its held batches are ${after.batches}';
    }
    // One held typing hc hasn't answered at a time; one it took stays open
    // until its own turn is over (S207).
    final heldAsks = after.liveAsks.where(
      (it) => it.what == Typing.held && it.phase == AskPhase.asked,
    );
    if (heldAsks.length > 1) return 'two held typings at once: $heldAsks';
    for (final batch in after.batches) {
      if (batch.phase == BatchPhase.asked &&
          after.asks.any((it) => it.id == batch.ask && it.batch != batch.id)) {
        return 'batch ${batch.id} typed by another\'s ask';
      }
    }
    if (after.asks.any(
      (it) => it.open && after.terminalAt(it.terminal)?.live != true,
    )) {
      return 'an ask open on a terminal gone: ${after.asks}';
    }
    // A move's launch waits only while its move is open.
    for (final it in after.launches) {
      if (!it.first &&
          it.waits &&
          !after.moves.any((move) => move.open && move.attempt == it.attempt)) {
        return 'launch ${it.id} waits with its move closed';
      }
    }
    if (after.terminals.where((it) => it.live).length > 1) {
      return 'two live terminals: ${after.terminals}';
    }
    return null;
  }

  /// One state, with its own data.
  static String? _shape(AgentRecord after) {
    final stand = after.stand;
    // A start whose agents tell no status runs again so often, and no more
    // (S763).
    for (final it in after.moves) {
      if (it.mutes > AgentMachine.startsAgainAtMost) {
        return 'move ${it.id} started again ${it.mutes} times';
      }
    }
    // Pulled by Pause all before hc answered its launch, it pauses with no
    // terminal, its try kept for Resume all; and one it holds may never
    // have come up (S696).
    final onItsWay = after.openPause?.onItsWay ?? false;
    final live = after.live;
    final shape = switch (stand) {
      Starting(:final comingIn) when comingIn != null && live != null =>
        'coming in with a terminal',
      Running() || Compacting() when live == null => 'running with no terminal',
      Interrupted() when after.interruption == null =>
        'interrupted with no interruption',
      Stopped(why: StopWhy.gaveUp)
          when after.interruption?.waitsForYouSince == null =>
        'stopped for 6 hours, waiting for nobody',
      Moving(:final from) when from is Moving || from is Pausing =>
        'moving from $from',
      Moving(step: MoveStep.launching) when live != null =>
        'launching with a terminal',
      Moving(step: MoveStep.stopping || MoveStep.joining || MoveStep.typing)
          when live == null =>
        'moving with no terminal',
      Pausing() when live == null && !onItsWay => 'pausing with no terminal',
      Pausing(:final back) when back is Moving || back is Pausing =>
        'pausing back to $back',
      Paused()
          when live != null ||
              (!after.hasSession &&
                  !after.yetToBegin &&
                  !after.nextTakesOver &&
                  after.donePause?.cause != PauseCause.pauseAll) =>
        'paused with a terminal or no session',
      Ended() when live != null => 'ended with a terminal',
      // A restart's pause keeps what was under way, which goes on from it
      // (S233; startup/p2 A): the server's pause alone, of a chat not
      // archived.
      Paused(cause: PauseCause.server)
          when after.interruption != null && !after.archived =>
        null,
      Pausing() when onItsWay => null,
      Paused() when after.heldByAll => null,
      Pausing() ||
      Paused() ||
      Ended() when after.interruption != null => 'its interruption kept',
      _ => null,
    };
    if (shape != null) return shape;
    // A pause that found no session stops its agent as Stop does: it
    // ends once its process ends (S168, today's behaviour).
    final stopping = switch (after.pauses.lastOrNull) {
      PauseRec(phase: PausePhase.ended, step: PauseStep.stop) => true,
      _ => false,
    };
    if (after.archived &&
        stand is! Paused &&
        stand is! Ended &&
        !stopping &&
        !(stand is Pausing && stand.goal == PauseGoal.archived)) {
      return 'archived while ${after.phase.name}';
    }
    if (after.records.where((it) => it is MoveRec && it.open).length > 1 ||
        after.pauses.where((it) => it.open).length > 1) {
      return 'two moves or pauses open at once';
    }
    // One version move open at a time; one admitted has its start and its
    // relaunch's attempt, and is under way only while that relaunch is
    // (S147).
    if (after.versionMoves.where((it) => it.open).length > 1) {
      return 'two version moves open at once';
    }
    if (after.openVersionMove case final it?
        when it.phase == VersionPhase.launched) {
      final move = after.openMove;
      if (it.startedAt == null ||
          move == null ||
          move.kind != MoveKind.relaunch ||
          move.attempt != it.attempt) {
        return 'version move ${it.id} launched with no relaunch of its own';
      }
    }
    return null;
  }

  /// The stand worked out never disagrees with the wire.
  static String? _wire(AgentRecord after) {
    final stand = after.stand;
    final wire = AgentMachine.wireOf(after);
    // One that starts again, its agent mute, is on its way as that ends
    // (S763).
    final again = (after.openMove?.mutes ?? 0) > 0;
    final stopping = stand is Moving && stand.step == MoveStep.stopping;
    final launching =
        stand is Moving &&
        (stand.step == MoveStep.launching ||
            stand.step == MoveStep.joining ||
            (stopping && again));
    final wired = [
      if (wire.pausing != (stand is Pausing || (stopping && !again))) 'pausing',
      if (wire.resuming != launching) 'resuming',
      if (stand is Paused && wire.pausedAt == null) 'pausedAt missing',
      if (wire.pausedAt != null && stand is! Paused && !launching)
        'pausedAt while ${after.phase.name}',
      if (wire.comingIn != null && stand is! Starting) 'comingIn',
      if (wire.compactingSince != null &&
          stand is! Compacting &&
          stand is! Pausing)
        'compactingSince',
      if (wire.inPauseAll &&
          !(stand is Pausing &&
              (stand.cause == PauseCause.pauseAll ||
                  after.openPause!.thenAll)) &&
          !(stand is Paused && stand.cause == PauseCause.pauseAll) &&
          !(stand is Moving &&
              stand.from is Paused &&
              (stand.from as Paused).cause == PauseCause.pauseAll))
        'inPauseAll',
      if (wire.archivedAt != after.archivedAt) 'archivedAt',
      if (wire.hadTerminal != after.hadTerminal) 'hadTerminal',
      if (after.live != null && !after.hadTerminal) 'a terminal never had',
      // A launch stopped with no status, or at a question of its own as it
      // starts, is told alone, its interruption kept in the record for the
      // next try (S604, S677), as one Pause all holds is (S696).
      if (jsonEncode(wire.interruption?.toJson()) !=
          jsonEncode(
            stand == const Stopped(StopWhy.noStatus) ||
                    (stand == const Stopped(StopWhy.asks) &&
                        AgentMachine.stopOf(after) == AgentStop.ownDialog) ||
                    after.heldByAll ||
                    (after.openPause?.onItsWay ?? false)
                ? null
                : after.interruption?.toJson(),
          ))
        'interruption',
      // What waits, else its open move's, until its agent runs on it
      // (S237), as its row names it.
      if (jsonEncode(wire.pick?.toJson()) !=
          jsonEncode(
            (after.pending.pick ?? after.openMove?.pick)?.toJson(),
          ))
        'pick',
      if (wire.pickStep != null &&
          wire.pick == null &&
          AgentMachine.rowOf(after).takesRole == null)
        'pickStep with nothing to come',
      if (wire.pickStep == PickPhase.compacting && stand is! Compacting)
        'pickStep compacting while ${after.phase.name}',
      if (wire.pickStep == PickPhase.switching && stand is! Moving)
        'pickStep switching while ${after.phase.name}',
    ];
    return wired.isEmpty ? null : 'the wire\'s ${wired.join(', ')}';
  }

  /// Its stop is its stand's (S213): an exit its program made itself is
  /// an end with no terminal, its latest terminal's own end; an end the
  /// machine asked is never its program's own; hc's own block is a
  /// blocked terminal's; and its row's stop needs it: its own dialog a
  /// live terminal blocked on its own, an exit none live.
  /// An end the machine asked, its pause's mark or its move's stopping
  /// step, is theirs, never its program's own (S213), whatever code it
  /// ends with.
  static String? _theirEnd(
    AgentRecord before,
    AgentMove move,
    AgentRecord after,
  ) {
    if (move is! ProcessEnded) return null;
    final t = before.liveTerminal;
    if (t == null || t.address != move.terminal) return null;
    final asked =
        (before.openPause?.marked ?? false) ||
        (before.openMove?.step == MoveStep.stopping &&
            (before.openMove?.stops ?? t.address) == t.address);
    return asked && after.terminalAt(t.address)?.ownEnd == true
        ? 'its asked end its own: ${after.terminalAt(t.address)}'
        : null;
  }

  static String? _stops(AgentRecord after) {
    final stand = after.stand;
    final live = after.liveTerminal;
    final stop = AgentMachine.stopOf(after);
    for (final it in after.terminals) {
      if (it.endAsked && it.ownEnd == true) return 'an asked end its own: $it';
      if (it.blockedAt != null &&
          it.status != AgentState.blocked &&
          it.status != AgentState.unknown) {
        return 'its own block while ${it.status.name}: $it';
      }
      if ((it.errorAt == null) != (it.errorSeq == null)) {
        return 'an error dated apart from its error: $it';
      }
    }
    if (stand case Ended(
      exited: true,
    ) when live != null || !after.exitedItself) {
      return 'stopped by an exit it never made';
    }
    if (stop == AgentStop.ownDialog && live?.blockedAt == null) {
      return 'its own dialog with no block of its own';
    }
    if (stop == AgentStop.exited && live != null) {
      return 'exited with a live terminal';
    }
    if (stop == AgentStop.error && stand != const Stopped(StopWhy.error)) {
      return 'an error while ${after.phase.name}';
    }
    if (_silent(after) && stand is Moving) {
      return 'on its way, its agent silent';
    }
    if (live != null &&
        !live.firstStatus &&
        live.status == AgentState.blocked &&
        (stand is Starting || stand is Running)) {
      return '${after.phase.name} while its agent asks as it starts';
    }
    if (stand == const Stopped(StopWhy.noStatus) &&
        stop != AgentStop.noStatus) {
      return 'stopped with no status, told as $stop';
    }
    return null;
  }

  /// Whether its open move's agent said nothing for as long as a start is
  /// given, or asks something as it starts, its terminal live still (S604,
  /// S677). One that ends that terminal is on its way, whatever it still
  /// says: a mute agent's start runs again on the same attempt (S763).
  static bool _silent(AgentRecord after) =>
      switch ((after.openMove, after.liveTerminal)) {
        (MoveRec(step: MoveStep.stopping), _) => false,
        (final move?, final live?) => switch (after.launchOf(move.attempt)) {
          LaunchRec(phase: LaunchPhase.expired) => true,
          LaunchRec(:final terminal) =>
            terminal == live.address &&
                !live.firstStatus &&
                live.status == AgentState.blocked,
          null => false,
        },
        _ => false,
      };

  /// Its event for you never goes back, nor goes, across every move and
  /// restart; and it's at work only in its turn's stands, never blocked
  /// on you, and only with a turn its transcript read begun after its
  /// newest end, whatever hc says (S211; L237: a launch or a move adds no
  /// work of its own).
  static String? _forYou(AgentRecord before, AgentRecord after) {
    final stand = after.stand;
    if (after.atWork &&
        stand is! Starting &&
        stand is! Moving &&
        stand is! Running &&
        stand is! Compacting) {
      return 'at work while ${after.phase.name}';
    }
    if (after.atWork && after.phase == AgentPhase.blocked) {
      return 'at work while blocked';
    }
    final live = after.liveTerminal;
    final begun = live?.begunIn;
    final ended = live?.endedIn;
    final open = begun != null && (ended == null || begun.isAfter(ended));
    if (after.atWork && !open) {
      return 'at work in ${after.phase.name} with no turn open';
    }
    final was = before.forYou;
    if (was == null) return null;
    final now = after.forYou;
    if (now == null) return 'its event for you went';
    return now.at.isBefore(was.at) ? 'its event for you went back' : null;
  }

  /// A report's part of the step changed no record but its own: the ones
  /// it may open aside, every other record, and the agent's own facts, as
  /// they were.
  static String? _reportOwn(AgentRecord before, AgentMove move, Moved moved) {
    final reported = moved.reported;
    if (reported == null) return null;
    String key(AgentRec it) => '${it.runtimeType}#${it.id}';
    final own = _own(before, move);
    final now = {for (final it in reported.records) key(it): it};
    for (final it in before.records) {
      if (own.contains(key(it))) continue;
      if (now[key(it)] != it) {
        return 'the report changed ${key(it)}: $it → ${now[key(it)]}';
      }
    }
    Map<String, Object?> facts(AgentRecord record) => {
      for (final MapEntry(:key, :value) in record.toJson().entries)
        if (key != 'nextId' &&
            !const {
              'launches',
              'terminals',
              'turns',
              'asks',
              'batches',
              'compactions',
              'moves',
              'pauses',
              'interruptions',
              'versionMoves',
            }.contains(key))
          key: value,
    };
    if (jsonEncode(facts(before)) != jsonEncode(facts(reported))) {
      return 'the report changed the agent\'s facts';
    }
    return null;
  }

  /// Only the kind of record this report owns, and only while its step is
  /// still open. Sharing a terminal or attempt does not make another
  /// operation's records belong to this report (A2).
  static Set<String> _own(AgentRecord before, AgentMove move) {
    String key(AgentRec it) => '${it.runtimeType}#${it.id}';
    return switch (move) {
      TerminalMove(:final terminal) => {
        if (move is Reported ||
            move is Queued ||
            move is BackgroundRead ||
            move is SessionKnown ||
            move is FoundMute ||
            move is ProcessEnded ||
            move is TerminalLost ||
            // Its version, and its latest turn's end by its line's place
            // (S147, S674).
            move is VersionRead ||
            move is TurnEnded ||
            // Its latest turn's start by its line's place (S211, S674).
            move is TurnBegan ||
            // Its transcript, when this line is the first of it (S674).
            move is Took ||
            move is Pulled ||
            move is Compacted ||
            move is Handed ||
            // Its error read up to, its block looked at (S219).
            move is ErrorRead ||
            move is BlockLooked ||
            // The window its session runs with (S596).
            move is WindowRead)
          for (final it in before.terminals)
            if (it.live && it.address == terminal) key(it),
        if (move is TurnEnded || move is TurnFailed)
          for (final it in before.turns)
            if (it.open && it.terminal == terminal) key(it),
        // The turn typings asked on it that hc hasn't answered: the turn
        // each began ended or failed with it (S168); and each it took: its
        // turn is over (S207), as the terminal's newest end says. One left
        // waiting in its agent's queue with no line of its own is gone by a
        // dated end (S220).
        if (move is TurnEnded || move is TurnFailed) ...[
          for (final it in before.asks)
            if (it.open &&
                it.terminal == terminal &&
                it.isTurn &&
                (it.phase == AskPhase.asked ||
                    it.takenAt != null ||
                    (it.waiting &&
                        switch (move) {
                          TurnEnded(at: _?) => true,
                          _ => false,
                        })))
              key(it),
          for (final it in before.terminals)
            if (it.live && it.address == terminal) key(it),
        ],
        if (move
            case Typed(:final ask?) ||
                LaneAnswered(:final ask?) ||
                NotTyped(:final ask) ||
                LeftInBox(:final ask) ||
                WaitsAgain(:final ask) ||
                HeldAs(:final ask) ||
                TookUnseen(:final ask) ||
                Sending(:final ask))
          for (final it in before.asks)
            if (it.open && it.id == ask && it.terminal == terminal) key(it),
        // Left in its box, the turn its typing began ends with it (S335).
        // so does that of one taken with no line of it (S752).
        if (move case LeftInBox(:final ask) || TookUnseen(:final ask))
          for (final asked in before.asks)
            if (asked.open && asked.id == ask && asked.terminal == terminal)
              for (final it in before.turns)
                if (it.open &&
                    it.typed &&
                    it.terminal == terminal &&
                    it.ask == asked.id)
                  key(it),
        // Taken once its turn is over, that turn ends with it (S674).
        if (move is Took)
          for (final it in before.turns)
            if (it.open && it.ask != null && it.terminal == terminal) key(it),
        // One a later take superseded is refused all the same (S207).
        if (move case NotTyped(:final ask))
          for (final it in before.asks)
            if (it.phase == AskPhase.superseded &&
                it.id == ask &&
                it.terminal == terminal)
              key(it),
        // Its message's line: the ask it is, and those it supersedes, in
        // its lane before it; or the ask pulled back (S207).
        if (move is Took || move is Pulled)
          for (final it in before.asks)
            if (it.open &&
                it.terminal == terminal &&
                it.isTurn &&
                it.takenAt == null)
              key(it),
        // One that closed with no line told goes by its own, come late, or as
        // none comes any more (S857); its terminal, ended, keeps that line.
        if (move is Took ||
            move is Sending ||
            move is LeftInBox ||
            move is HeldAs ||
            move is SentAs ||
            move is ReadToEnd)
          for (final it in before.asks)
            if (it.unread && it.terminal == terminal) key(it),
        if (move is Took)
          for (final it in before.terminals)
            if (!it.live && it.address == terminal) key(it),
        if (move is Compacted || move is ContextDropped)
          if (before.typedCompaction case final it?)
            if (it.terminal == terminal) key(it),
        // Handed to hc, its compaction is dated and handed so.
        if (move case Handed(:final ask))
          for (final it in before.compactions)
            if (it.open && it.ask == ask && it.terminal == terminal) key(it),
        // A /compact that didn't go in goes back to what waits, as today
        // (S168, the coordinator's ruling).
        if (move case NotTyped(:final ask))
          if (before.asks.any(
            (it) =>
                it.open &&
                it.id == ask &&
                it.terminal == terminal &&
                it.phase == AskPhase.asked,
          ))
            for (final it in before.compactions)
              if (it.open && it.ask == ask) key(it),
      },
      AttemptMove(:final attempt) => {
        if (move is Launched ||
            move is LaunchRefused ||
            move is LaunchLost ||
            move is ComingInStep ||
            move is DidNotComeIn ||
            move is NoStatus ||
            move is NoTerminal ||
            (move is AttemptEnded && before.liveTerminal?.label != attempt))
          for (final it in before.launches)
            if (it.open &&
                it.attempt == attempt &&
                (move is! LaunchLost || it.phase == LaunchPhase.sent))
              key(it),
        // A late terminal of the first launch whose wait for it ran out
        // takes it back (S168, the coordinator's ruling).
        if (move is Launched && before.liveTerminal == null && !before.archived)
          for (final it in before.launches)
            if (it.first &&
                it.phase == LaunchPhase.lost &&
                it.over &&
                it.attempt == attempt &&
                attempt == before.attempt)
              key(it),
        if (move is AttemptEnded)
          for (final it in before.terminals)
            if (it.live && it.label == attempt) key(it),
        if (move is NoSession ||
            move is PauseCompacts ||
            move is PauseStepOver ||
            move is TurnCut)
          for (final it in before.pauses)
            if (it.open && it.attempt == attempt) key(it),
        if (move is RoleCompactSkipped)
          for (final it in before.compactions)
            // One that goes first as its agent is back too (S708).
            if (it.phase == CompactionPhase.owed &&
                // One that goes first as its agent is back waits as long
                // (S708).
                (it.asked(CompactionFor.role) || it.goesFirst) &&
                it.attempt == attempt)
              key(it),
        if (move is CompactionLate)
          for (final it in before.compactions)
            if (it.open && it.attempt == attempt && it.deadline != null)
              key(it),
        if (move is PickTaken || move is PickRefused || move is TypeFailed)
          for (final it in before.asks)
            if (it.open &&
                it.attempt == attempt &&
                (it.what == Typing.pick ||
                    (move is TypeFailed && it.what == Typing.resumeNote)))
              key(it),
        if (move is PickTaken || move is PickRefused)
          for (final it in before.moves)
            if (it.open &&
                it.attempt == attempt &&
                it.kind == MoveKind.pick &&
                it.step == MoveStep.typing)
              key(it),
      },
      InterruptionKept(:final failure) => {
        // Bookkeeping cannot turn one failure into a different failure.
        // A report for an unknown or old failure owns no current record.
        for (final it in before.interruptions)
          if (it.open && it.id == failure) key(it),
      },
      HeldGone(:final batch) => {
        for (final it in before.batches)
          if (it.open && it.id == batch) key(it),
      },
      _ => const {},
    };
  }

  /// Every step recorded with its cause and time; stored as it moved.
  static String? _logged(AgentRecord before, AgentMove move, Moved moved) {
    final after = moved.record;
    final logs = moved.logs;
    if (!move.turn && logs.isEmpty) return 'no log row';
    if (before.stand != after.stand && logs.isEmpty) {
      return 'moved ${before.stand} → ${after.stand} with no log row';
    }
    for (final log in logs) {
      if (log.cause.why.isEmpty) return 'log row $log';
    }
    if (logs.isNotEmpty && logs.last.to != after.phase) {
      return 'its last log row ends at ${logs.last.to}, not ${after.phase}';
    }
    if (moved.stores !=
        (jsonEncode(before.toJson()) != jsonEncode(after.toJson()))) {
      return 'stores is ${moved.stores}';
    }
    if (after.attempt < before.attempt) return 'its attempt went back';
    return null;
  }

  /// Effects on what it has, for the attempt under way; nothing new under
  /// a rename's hold; a lost terminal never pauses.
  static String? _effects(
    AgentRecord before,
    AgentMove move,
    AgentWorld world,
    Moved moved,
  ) {
    final after = moved.record;
    for (final effect in moved.effects) {
      final terminal = switch (effect) {
        EndTerminal(:final terminal) ||
        Interrupt(:final terminal) ||
        TypeIn(:final terminal) => terminal,
        _ => null,
      };
      if (terminal != null &&
          terminal != before.live?.terminal &&
          terminal != after.live?.terminal &&
          // A launch no longer awaited: its terminal is ended.
          !(move is Launched &&
              effect is EndTerminal &&
              terminal == move.terminal) &&
          !(move is Recovered &&
              move.terminals.any((it) => it.address == terminal))) {
        return '$effect on a terminal it hasn\'t';
      }
      if (effect is Launch && effect.attempt != after.attempt) {
        return '$effect for another attempt than ${after.attempt}';
      }
    }
    final stand = after.stand;
    if (stand is Paused &&
        before.stand is! Paused &&
        before.stand is! Pausing &&
        move is! Pause &&
        move is! Archive &&
        move is! Detach &&
        // hc losing its terminal after its first report pauses it on its
        // session (S99; row 16 corrected, the coordinator's ruling
        // 2026-11-24), as a restart finding none does.
        move is! TerminalLost &&
        move is! Recovered &&
        // Your message, or your note, pauses an ended one at its end, its
        // resume asked once that's stored (S111, S168: as before; S462).
        !((move is YourMessage || move is YourNote) && before.stand is Ended) &&
        // Its coordinator's fresh start of an ended one waits for Resume
        // all (S696).
        !(move is StartFresh && world.allPaused) &&
        // Ruddr's own resume waits for Resume all, which its hold brings
        // (S696).
        !(move is Resume && !move.why.isYours && world.allPaused) &&
        before.stand is! Moving &&
        // A move's next agent that ends before its first message leaves the
        // chat to the agent it had, paused as it was, or till its resume
        // (S738).
        !(before.stillMoving != null &&
            after.stillMoving == null &&
            after.kind == before.stillMoving?.left) &&
        // A move's agent that ends before it said a word leaves it paused on
        // its session, silent or not (S604).
        !_silent(before)) {
      return 'paused by ${move.name} from ${before.phase.name}';
    }
    final started =
        moved.effects.any((it) => it is Launch) &&
        before.stand is! Moving &&
        before.stand is! Pausing;
    if (world.projectHeld &&
        started &&
        !(move is Resume && move.why == ResumeCause.rename)) {
      return 'a launch under the rename\'s hold';
    }
    return null;
  }
}

/// A move as a failure prints it.
String _describe(AgentMove move) => switch (move) {
  Reported(:final terminal, :final status, :final asks) =>
    'reported($terminal, ${status.name}${asks ? ', asks' : ''})',
  Typed(:final terminal, :final ask) => 'typed($terminal, ask $ask)',
  NotTyped(:final terminal, :final ask) => 'notTyped($terminal, ask $ask)',
  LeftInBox(:final terminal, :final ask, :final stays, :final again) =>
    'leftInBox($terminal, ask $ask${stays ? ', stays' : ''}${again ? ', again' : ''})',
  WaitsAgain(:final terminal, :final ask) => 'waitsAgain($terminal, ask $ask)',
  HeldAs(:final terminal, :final ask, :final held) =>
    'heldAs($terminal, ask $ask, held $held)',
  SentAs(:final terminal, :final ask, :final send) =>
    'sentAs($terminal, ask $ask, $send)',
  ReadToEnd(:final terminal) => 'readToEnd($terminal)',
  TookUnseen(:final terminal, :final ask) => 'tookUnseen($terminal, ask $ask)',
  LaneAnswered(:final terminal, :final ask, :final unsure) =>
    'laneAnswered($terminal, ask $ask${unsure ? ', unsure' : ''})',
  Sending(:final terminal, :final ask, :final form) =>
    'sending($terminal, ask $ask, $form)',
  Took(:final terminal, :final form, :final queued, :final line) =>
    'took($terminal, $form${line == null ? '' : ', $line'}${queued ? ', queued' : ''})',
  Pulled(:final terminal, :final form) => 'pulled($terminal, $form)',
  TurnEnded(:final terminal, at: _?) => 'turnEnded($terminal, dated)',
  Queued(:final terminal, :final queued) => 'queued($terminal, $queued)',
  TurnBegan(:final terminal, :final yours) =>
    'turnBegan($terminal${yours ? ', yours' : ''})',
  Held(:final yours) => 'held(${yours ? 'yours' : 'theirs'})',
  YourNote(goesIn: true) => 'yourNote(goes in)',
  TurnFailed(:final terminal, :final interruption) =>
    'turnFailed($terminal, ${interruption.cause?.name})',
  BackgroundRead(:final terminal, :final running, :final wakes, :final crons) =>
    'backgroundRead($terminal, ${[...running, ...wakes, ...crons].join(', ')})',
  VersionRead(:final terminal, :final version, :final launched) =>
    'versionRead($terminal, $version${launched ? ', launched' : ''})',
  TerminalMove(:final terminal) => '${move.name}($terminal)',
  Launched(:final attempt, :final terminal) => 'launched($attempt, $terminal)',
  PauseCompacts(:final attempt, :final compacts) =>
    'pauseCompacts($attempt, $compacts)',
  ComingInStep(:final attempt, :final step) => 'comingIn($attempt, $step)',
  AttemptMove(:final attempt) => '${move.name}($attempt)',
  PauseDue(:final by) => 'pauseDue(${by.toIso8601String()})',
  Pause(:final why, :final now, :final by, :final compactsFirst) =>
    'pause(${why.name}${now ? ', now' : ''}'
        '${compactsFirst ? ', compacting first' : ''}'
        '${by == null ? '' : ', by ${by.toIso8601String()}'})',
  Resume(:final why) => 'resume(${why.name})',
  StartFresh(:final byRole, :final by) =>
    'startFresh(${byRole ? 'by role' : by.name})',
  Pick(:final choice, :final runsOnIt) =>
    'pick(${choice.model} ${choice.effort}${runsOnIt ? ', runs on it' : ''})',
  TakeRole(:final role, :final hasIt) =>
    'takeRole($role${hasIt ? ', has it' : ''})',
  Relaunch(:final why) => 'relaunch(${why.name})',
  MoveTo(:final target, :final now) => 'moveTo($target${now ? ', now' : ''})',
  StartMove(:final id) => 'startMove($id)',
  HeldGone(:final batch) => 'heldGone($batch)',
  HeldAnew(:final gone, :final yours) =>
    'heldAnew(${gone.join(', ')}: '
        '${[for (final it in yours) it ? 'yours' : 'theirs'].join(', ')})',
  _ => move.name,
};
