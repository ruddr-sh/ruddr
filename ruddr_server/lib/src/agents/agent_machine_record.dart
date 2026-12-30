part of 'agent_machine.dart';

/// An agent's state (S156; patches.md, `#sm-agent`). "Archived" is the
/// record's mark ([AgentRecord.archivedAt]) over Paused or Ended.
enum AgentPhase {
  starting,
  working,
  blocked,
  resting,
  compacting,
  interrupted,
  stopped,
  moving,
  pausing,
  paused,
  ended,
}

/// Whether its last turn was working or resting when it ended or began,
/// written at each: a lost terminal's try types "Continue where you
/// stopped." only for one that was working.
enum LastTurn { working, resting }

/// What may still run of what an agent started, for whoever asks whether it
/// rests ([AgentRecord.rests]; S896). No agent tells a server it left running
/// from its own tests, so who asks says which it waits for.
enum StillRuns {
  /// Nothing: neither what hc counts as its work, nor a command its
  /// transcript shows running ([TerminalRec.tasks]). A member's stall counts
  /// from there, its coordinator hears that it has nothing to start, and
  /// `ruddr wake rest` goes (S297, S439).
  nothing,

  /// A command whose end its agent never hears of, as Codex's
  /// (AgentProgram.commandsBringItBack), which hc doesn't count as its work
  /// (S368). A member's next unit goes in beside one, and waits for its own
  /// tests, whose end begins its next turn.
  unheard,

  /// Whatever hc doesn't count as its work, as it says that it rests: a launch
  /// Ruddr has for it waits by its own rule ([TerminalRec.holdsLaunch]), and a
  /// turn that ended short goes on beside it.
  untold,

  /// The shells hc itself tells of beside its turn's end, as Claude's "2 shells
  /// still running", with which its prompt takes a `/compact`
  /// (compaction-path/p1 A).
  shells,

  /// Any command it left running, which may never end, as `npm run dev`: those
  /// shells, or one its transcript shows past its turn's end while hc calls it
  /// work still, as it does Codex's.
  aCommand,
}

/// Where an agent stands, with its state's own data (S156). Working,
/// Blocked and Resting are one stand, [Running], told apart by what hc and
/// the transcript say of it ([AgentRecord.phase]).
sealed class AgentStand {
  const AgentStand();

  Map<String, Object?> toJson();

  static AgentStand fromJson(Map<String, Object?> json) =>
      switch (json['state']) {
        'starting' => Starting(
          comingIn: switch (json['comingIn']) {
            final String step => _known(ComingIn.values, step),
            _ => null,
          },
          lost: json['lost'] == true,
        ),
        'running' => const Running(),
        'compacting' => Compacting(
          _known(CompactCause.values, json['cause']),
          typedAt: _time(json['typedAt']),
          worked: json['worked'] == true,
          holds: json['holds'] == true,
        ),
        'interrupted' => const Interrupted(),
        // Why it stopped only tells: one it doesn't know is an error's.
        'stopped' => Stopped(
          _told(StopWhy.values, json['why']) ?? StopWhy.error,
        ),
        'moving' => Moving(
          _known(MoveKind.values, json['kind']),
          from: fromJson((json['from']! as Map).cast()),
          step: _known(MoveStep.values, json['step']),
          lost: json['lost'] == true,
          pick: switch (json['pick']) {
            final Map<Object?, Object?> pick => RunsOn.fromJson(pick.cast()),
            _ => null,
          },
          role: switch (json['role']) {
            final Map<Object?, Object?> role => RoleChoice(
              role['role'] as String?,
            ),
            _ => null,
          },
        ),
        'pausing' => Pausing(
          _known(PauseCause.values, json['cause']),
          goal: _known(PauseGoal.values, json['goal']),
          step: _known(PauseStep.values, json['step']),
          back: fromJson((json['back']! as Map).cast()),
          compactingSince: _time(json['compactingSince']),
          worked: json['worked'] == true,
          compacted: json['compacted'] == true,
        ),
        'paused' => Paused(_known(PauseCause.values, json['cause'])),
        'ended' => Ended(exited: json['exited'] == true),
        final other => throw UnknownName('state', other),
      };

  @override
  bool operator ==(Object other) =>
      other is AgentStand && jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;

  @override
  String toString() => jsonEncode(toJson());
}

/// A launch, a bring-in or a member's first launch, until its agent
/// reports: its terminal up once [AgentRecord.live] is.
final class Starting extends AgentStand {
  const Starting({this.comingIn, this.lost = false});

  /// A bring-in's wait where it runs; null for a launch.
  final ComingIn? comingIn;

  /// Whether hc's answer to its launch was lost.
  final bool lost;

  @override
  Map<String, Object?> toJson() => {
    'state': 'starting',
    'comingIn': ?comingIn?.name,
    if (lost) 'lost': true,
  };
}

/// Working, Blocked or Resting, as its live inputs say.
final class Running extends AgentStand {
  const Running();

  @override
  Map<String, Object?> toJson() => {'state': 'running'};
}

/// Why it compacts: its first ask's cause (compaction.md, One path). Its
/// role's holds what comes meanwhile behind it, and its coordinator's
/// ([member]) what comes once its `/compact` is typed ([Compacting.holds];
/// S296, R2).
enum CompactCause { you, idle, role, member, unit, pick, resume }

/// A `/compact` the server types, or waits to type.
final class Compacting extends AgentStand {
  const Compacting(
    this.cause, {
    this.typedAt,
    this.worked = false,
    this.holds = false,
  });

  /// Its first ask's.
  final CompactCause cause;

  /// When its `/compact` went in; null while it waits: for the turn's end,
  /// Compact now's while it worked, or for nothing but what's held, a
  /// role's.
  final DateTime? typedAt;

  /// Whether the agent worked on it since.
  final bool worked;

  /// Whether what comes for the agent waits behind it until it ends: one
  /// of its asks is its role's, or its coordinator's once its `/compact`
  /// is typed (S296, R2), whichever came first.
  final bool holds;

  Compacting copyWith({DateTime? typedAt, bool? worked}) => Compacting(
    cause,
    typedAt: typedAt ?? this.typedAt,
    worked: worked ?? this.worked,
    holds: holds,
  );

  @override
  Map<String, Object?> toJson() => {
    'state': 'compacting',
    'cause': cause.name,
    'typedAt': ?typedAt?.toIso8601String(),
    if (worked) 'worked': true,
    if (holds) 'holds': true,
  };
}

/// A turn ended short on a cause Ruddr resumes, its interruption on the
/// record: its terminal still lives while [AgentRecord.live] does.
final class Interrupted extends AgentStand {
  const Interrupted();

  @override
  Map<String, Object?> toJson() => {'state': 'interrupted'};
}

/// Why a stopped agent waits for you.
enum StopWhy {
  /// hc says it's in error.
  error,

  /// hc told nothing of its start for as long as one is given
  /// ([AgentWaits.noStatus]; S677).
  noStatus,

  /// It asks something as it starts ([TerminalRec.asksFirst]; S677).
  asks,

  /// Six hours of its interruption without getting through.
  gaveUp,
}

/// It waits for you.
final class Stopped extends AgentStand {
  const Stopped(this.why);

  final StopWhy why;

  @override
  Map<String, Object?> toJson() => {'state': 'stopped', 'why': why.name};
}

/// What a move is.
enum MoveKind {
  /// Yours, your message's, an @'s, Reopen's, Resume all's, the restart's
  /// or the rename's.
  resume,

  /// For a new CLI, the launch behind, a role or what it leaves out.
  relaunch,

  /// Start fresh, yours or its role's.
  fresh,

  /// Start fresh's Undo.
  undo,

  /// An interruption's try: typed into its live session, else relaunched
  /// on it.
  tryAgain,

  /// A pick typed into its live session.
  pick,

  /// Its move to another agent (S650; other-agents.md, *A chat moves to
  /// another agent*): Start fresh's path, the next agent's launch a new
  /// session of its own, or the one it had when the chat goes back to it.
  handover,
}

/// Moving's steps.
enum MoveStep {
  /// Its old terminal ends.
  stopping,

  /// The run is sent to hc.
  launching,

  /// Its attempt's terminal reports.
  joining,

  /// A try's note or a pick goes into its live session.
  typing,
}

/// A move under way, from [from], at [step].
final class Moving extends AgentStand {
  const Moving(
    this.kind, {
    required this.from,
    required this.step,
    this.lost = false,
    this.pick,
    this.role,
  });

  final MoveKind kind;

  /// Where it came from: where hc's refusal sends it back.
  final AgentStand from;
  final MoveStep step;

  /// Whether hc's answer to its launch was lost.
  final bool lost;

  /// A pick's choice, as its Typing step types it; for a launch, the pick
  /// it takes with it.
  final RunsOn? pick;

  /// The role its launch takes with it; null for none given.
  final RoleChoice? role;

  @override
  Map<String, Object?> toJson() => {
    'state': 'moving',
    'kind': kind.name,
    'from': from.toJson(),
    'step': step.name,
    if (lost) 'lost': true,
    'pick': ?pick?.toJson(),
    if (role != null) 'role': {'role': role!.role},
  };
}

/// Where a pause goes at its stop.
enum PauseGoal {
  paused,

  /// Paused, with the archived mark.
  archived,

  /// A resume after the stop: Cancel, Resume or Reopen after its mark.
  resume,
}

/// Pausing's steps.
enum PauseStep {
  /// Its turn's end.
  turnEnd,

  /// Its compaction over the threshold.
  compaction,

  /// Its mark is in: nothing more is typed, its terminal ends.
  stop,
}

/// A pause under way, which [back] is where Cancel returns before its
/// mark: a running stand, as the agent's own moves keep it.
final class Pausing extends AgentStand {
  const Pausing(
    this.cause, {
    required this.goal,
    required this.step,
    required this.back,
    this.compactingSince,
    this.worked = false,
    this.compacted = false,
  });

  final PauseCause cause;
  final PauseGoal goal;
  final PauseStep step;
  final AgentStand back;

  /// When its own `/compact` went in.
  final DateTime? compactingSince;

  /// Whether the agent worked on that compaction since.
  final bool worked;

  /// Whether its compaction ran: at its turn's end, it marks.
  final bool compacted;

  bool get marked => step == PauseStep.stop;

  Pausing copyWith({
    PauseGoal? goal,
    PauseStep? step,
    AgentStand? back,
    Object? compactingSince = _keep,
    bool? worked,
    bool? compacted,
  }) => Pausing(
    cause,
    goal: goal ?? this.goal,
    step: step ?? this.step,
    back: back ?? this.back,
    compactingSince: identical(compactingSince, _keep)
        ? this.compactingSince
        : compactingSince as DateTime?,
    worked: worked ?? this.worked,
    compacted: compacted ?? this.compacted,
  );

  @override
  Map<String, Object?> toJson() => {
    'state': 'pausing',
    'cause': cause.name,
    'goal': goal.name,
    'step': step.name,
    'back': back.toJson(),
    'compactingSince': ?compactingSince?.toIso8601String(),
    if (worked) 'worked': true,
    if (compacted) 'compacted': true,
  };
}

/// Its terminal gone, its session kept.
final class Paused extends AgentStand {
  const Paused(this.cause);

  final PauseCause cause;

  @override
  Map<String, Object?> toJson() => {'state': 'paused', 'cause': cause.name};
}

/// Its process ended. One that its program ended itself, with a code
/// other than 0 or none ([exited]; S213), stopped there: its phase is
/// Stopped, and it waits for you, while every command takes it as the end
/// it is.
final class Ended extends AgentStand {
  const Ended({this.exited = false});

  /// Whether its program stopped itself ([AgentRecord.exitedItself]).
  final bool exited;

  @override
  Map<String, Object?> toJson() => {
    'state': 'ended',
    if (exited) 'exited': true,
  };
}

/// What hc and the transcript say of the agent's live terminal (S156): a
/// view of its terminal's record ([TerminalRec]).
final class Live {
  const Live(
    this.terminal, {
    this.status = AgentState.unknown,
    this.asks = false,
    this.queued = false,
    this.turnEnded = true,
    this.attempt,
    this.tasks = const {},
  });

  /// Its hc address.
  final String terminal;

  /// Its label, `ruddr.attempt`: the attempt that launched it.
  final int? attempt;

  /// Its background tasks running, by id, as its transcript's latest read
  /// showed them (S239).
  final Set<String> tasks;

  /// How many background tasks of its run.
  int get background => tasks.length;

  /// hc's word for it.
  final AgentState status;

  /// Whether an Allow? or its own dialog asks something of you.
  final bool asks;

  /// Whether Claude's own queue holds something.
  final bool queued;

  /// Whether no turn a typing began is open on it.
  final bool turnEnded;

  Map<String, Object?> toJson() => {
    'terminal': terminal,
    'status': status.name,
    if (asks) 'asks': true,
    if (queued) 'queued': true,
    if (!turnEnded) 'turnEnded': false,
    'attempt': ?attempt,
    if (tasks.isNotEmpty) 'tasks': [...tasks],
  };

  @override
  bool operator ==(Object other) =>
      other is Live && jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;

  @override
  String toString() => jsonEncode(toJson());
}

/// An open ask, as [AgentRecord.openAsks] lists it: a view of its record.
final class OpenAsk {
  const OpenAsk(
    this.id,
    this.what, {
    this.attempt,
    this.typed = false,
    this.pick,
    this.superseded = false,
  });

  final int id;
  final Typing what;
  final int? attempt;
  final bool typed;
  final RunsOn? pick;
  final bool superseded;

  Map<String, Object?> toJson() => {
    'id': id,
    'what': what.name,
    'attempt': ?attempt,
    if (typed) 'typed': true,
    'pick': ?pick?.toJson(),
    if (superseded) 'superseded': true,
  };

  @override
  bool operator ==(Object other) =>
      other is OpenAsk && jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;

  @override
  String toString() => jsonEncode(toJson());
}

/// A wait's timer (S156): [move] at [at], stored with the record that
/// waits, so a restart arms it again for what's left.
final class Deadline {
  const Deadline(this.move, this.at);

  final AttemptMove move;
  final DateTime at;

  Map<String, Object?> toJson() => {
    'move': move.name,
    'attempt': move.attempt,
    'at': at.toIso8601String(),
  };

  static Deadline fromJson(Map<String, Object?> json) {
    final attempt = json['attempt']! as int;
    return Deadline(switch (json['move']) {
      'noStatus' => NoStatus(attempt),
      'noTerminal' => NoTerminal(attempt),
      'noSession' => NoSession(attempt),
      'roleCompactSkipped' => RoleCompactSkipped(attempt),
      'compactionLate' => CompactionLate(attempt),
      final other => throw UnknownName('timer', other),
    }, DateTime.parse(json['at']! as String));
  }

  @override
  bool operator ==(Object other) =>
      other is Deadline && jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;

  @override
  String toString() => jsonEncode(toJson());
}

/// A role given to it, [role] null for none (S133).
final class RoleChoice {
  const RoleChoice(this.role);

  final String? role;

  @override
  bool operator ==(Object other) => other is RoleChoice && other.role == role;

  @override
  int get hashCode => role.hashCode;

  @override
  String toString() => 'RoleChoice($role)';
}

/// Another agent picked to take the chat over with its next message (S650;
/// other-agents.md, *A chat moves to another agent*): [kind], on [model],
/// by its id, at [effort], each null for what it starts on by itself, as a
/// new chat's launch leaves it out (A526), in [role], null for none, on
/// subscription
/// [subscription], its id, null for Main and for an agent that takes none,
/// which you picked or it kept, or the server chose ([chosen]) and chooses
/// again as it moves. [back] when the chat had [kind] before: its launch
/// resumes that one's session. [by] picked it: you, or its coordinator's
/// agent.
final class NextChoice {
  const NextChoice(
    this.kind, {
    this.model,
    this.effort,
    this.role,
    this.subscription,
    this.chosen = false,
    this.back = false,
    this.by = Asker.you,
  });

  final AgentKind kind;
  final String? model;
  final String? effort;
  final String? role;
  final int? subscription;
  final bool chosen;
  final bool back;
  final Asker by;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'model': ?model,
    'effort': ?effort,
    'role': ?role,
    'subscription': ?subscription,
    if (chosen) 'chosen': true,
    if (back) 'back': true,
    if (by != Asker.you) 'by': by.name,
  };

  static NextChoice? fromJson(Object? json) => switch (json) {
    final Map<Object?, Object?> json => NextChoice(
      _known(AgentKind.values, json['kind']),
      // One kept before A526 holds both under `pick`.
      model: json['model'] as String? ?? _runsOn(json['pick'])?.model,
      effort: json['effort'] as String? ?? _runsOn(json['pick'])?.effort,
      role: json['role'] as String?,
      subscription: json['subscription'] as int?,
      chosen: json['chosen'] == true,
      back: json['back'] == true,
      by: _asker(json['by']),
    ),
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is NextChoice && jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;

  @override
  String toString() => 'NextChoice(${jsonEncode(toJson())})';
}

/// What waits for the agent's next rest, or for its next launch (S156), as
/// [AgentRecord.pending] reads it: your choices, and the role's compaction
/// its record holds open.
final class Pending {
  const Pending({
    this.pick,
    this.role,
    this.relaunch,
    this.relaunchWhy,
    this.fresh = false,
    this.compactForRole = false,
    this.pickWaits = false,
  });

  /// Your pick (S85).
  final RunsOn? pick;

  /// Whether [pick], put back after its typing failed, waits for the
  /// agent's next ready (A5).
  final bool pickWaits;

  /// A role given to it (S133).
  final RoleChoice? role;

  /// A relaunch of the server's, and its cause's words.
  final RelaunchCause? relaunch;
  final String? relaunchWhy;

  /// Its role's Start fresh (S125).
  final bool fresh;

  /// Whether a role's compaction is open (S133).
  final bool compactForRole;

  bool get isEmpty =>
      pick == null &&
      role == null &&
      relaunch == null &&
      !fresh &&
      !compactForRole;

  Map<String, Object?> toJson() => {
    'pick': ?pick?.toJson(),
    if (role != null) 'role': {'role': role!.role},
    'relaunch': ?relaunch?.name,
    'relaunchWhy': ?relaunchWhy,
    if (fresh) 'fresh': true,
    if (compactForRole) 'compactForRole': true,
    if (pickWaits) 'pickWaits': true,
  };

  @override
  bool operator ==(Object other) =>
      other is Pending && jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// Your choices that wait (S156): stored with the record.
final class Choices {
  const Choices({
    this.pick,
    this.pickWaitsOn,
    this.pickWaitsAfter = 0,
    this.role,
    this.relaunch,
    this.relaunchWhy,
    this.fresh = false,
    this.pickFrom = 0,
    this.pickCompacted = false,
    this.pickBy = Asker.you,
    this.roleBy = Asker.you,
    this.next,
    this.handover = false,
    this.owes,
  });

  final RunsOn? pick;

  /// Who picked [pick], and who gave [role]: you, or a coordinator's
  /// agent for its member (L213). Their moves' log rows name them.
  final Asker pickBy;
  final Asker roleBy;

  /// Its pick's compaction went first (S85, step 1): its commands go in
  /// at its next rest with no second one.
  final bool pickCompacted;

  /// The latest pick ask whose choice was put back: its refusal puts it
  /// back once.
  final int pickFrom;

  /// A pick put back after its typing failed: the terminal, and its ready
  /// count, it waits after (A5).
  final String? pickWaitsOn;
  final int pickWaitsAfter;
  final RoleChoice? role;
  final RelaunchCause? relaunch;
  final String? relaunchWhy;
  final bool fresh;

  /// The launch Ruddr has for it, which goes with its next work alone
  /// (S782): none of your choices, and nothing at its rest.
  final OwedLaunch? owes;

  /// Another agent picked to take it over with its next message (S650).
  final NextChoice? next;

  /// Whether a message came for [next] to take: it moves at its rest, and
  /// the agent it leaves is typed nothing more.
  final bool handover;

  Choices copyWith({
    Object? pick = _keep,
    Object? pickWaitsOn = _keep,
    int? pickWaitsAfter,
    Object? role = _keep,
    Object? relaunch = _keep,
    Object? relaunchWhy = _keep,
    bool? fresh,
    int? pickFrom,
    bool? pickCompacted,
    Asker? pickBy,
    Asker? roleBy,
    Object? next = _keep,
    bool? handover,
    Object? owes = _keep,
  }) => Choices(
    pick: identical(pick, _keep) ? this.pick : pick as RunsOn?,
    pickWaitsOn: identical(pickWaitsOn, _keep)
        ? this.pickWaitsOn
        : pickWaitsOn as String?,
    pickWaitsAfter: pickWaitsAfter ?? this.pickWaitsAfter,
    role: identical(role, _keep) ? this.role : role as RoleChoice?,
    relaunch: identical(relaunch, _keep)
        ? this.relaunch
        : relaunch as RelaunchCause?,
    relaunchWhy: identical(relaunchWhy, _keep)
        ? this.relaunchWhy
        : relaunchWhy as String?,
    fresh: fresh ?? this.fresh,
    pickFrom: pickFrom ?? this.pickFrom,
    pickCompacted: pickCompacted ?? this.pickCompacted,
    pickBy: pickBy ?? this.pickBy,
    roleBy: roleBy ?? this.roleBy,
    next: identical(next, _keep) ? this.next : next as NextChoice?,
    handover: handover ?? this.handover,
    owes: identical(owes, _keep) ? this.owes : owes as OwedLaunch?,
  );

  Map<String, Object?> toJson() => {
    'pick': ?pick?.toJson(),
    'pickWaitsOn': ?pickWaitsOn,
    if (pickWaitsAfter != 0) 'pickWaitsAfter': pickWaitsAfter,
    if (role != null) 'role': {'role': role!.role},
    'relaunch': ?relaunch?.name,
    'relaunchWhy': ?relaunchWhy,
    if (fresh) 'fresh': true,
    if (pickFrom != 0) 'pickFrom': pickFrom,
    if (pickCompacted) 'pickCompacted': true,
    if (pickBy != Asker.you) 'pickBy': pickBy.name,
    if (roleBy != Asker.you) 'roleBy': roleBy.name,
    'next': ?next?.toJson(),
    if (handover) 'handover': true,
    'owes': ?owes?.name,
  };

  /// Choices as stored: a relaunch of Ruddr's own that a server before S782
  /// kept for its agent's rest goes with its next work.
  static Choices fromJson(Map<String, Object?> json) => Choices(
    pick: _runsOn(json['pick']),
    pickWaitsOn: json['pickWaitsOn'] as String?,
    pickWaitsAfter: json['pickWaitsAfter'] as int? ?? 0,
    role: _role(json['role']),
    relaunch: _relaunches[json['relaunch']],
    relaunchWhy: _relaunches.containsKey(json['relaunch'])
        ? json['relaunchWhy'] as String?
        : null,
    owes: _owed[json['owes']] ?? _owed[json['relaunch']],
    fresh: json['fresh'] == true,
    pickFrom: json['pickFrom'] as int? ?? 0,
    pickCompacted: json['pickCompacted'] == true,
    pickBy: _asker(json['pickBy']),
    roleBy: _asker(json['roleBy']),
    next: NextChoice.fromJson(json['next']),
    handover: json['handover'] == true,
  );

  static final _relaunches = RelaunchCause.values.asNameMap();
  static final _owed = OwedLaunch.values.asNameMap();
}

/// One row of an agent's log (S156): a move that moved its record, with
/// its cause and time, from one state to another.
final class MoveLog {
  const MoveLog({
    required this.move,
    required this.cause,
    required this.at,
    required this.from,
    required this.to,
  });

  final String move;
  final Cause cause;
  final DateTime at;

  /// Null for a record's first move.
  final AgentPhase? from;
  final AgentPhase to;

  @override
  String toString() =>
      '${at.toIso8601String()} $move ($cause): '
      '${from?.name ?? 'new'} → ${to.name}';
}

const _keep = Object();

/// An agent's record (S156 round 7): its records ([AgentRec]), your choices
/// and marks, since when and why it stands where it does, and the attempt
/// its latest operation counts. Its stand is worked out from its records
/// ([stand], A3), never stored. [toJson] is what's stored: all but hc's
/// word, which hc tells again after a restart.
final class AgentRecord {
  const AgentRecord({
    required this.since,
    required this.cause,
    required this.kind,
    this.attempt = 1,
    this.nextId = 1,
    this.pausedAt,
    this.endedAt,
    this.archivedAt,
    this.deleted = false,
    this.choices = const Choices(),
    this.launches = const [],
    this.terminals = const [],
    this.turns = const [],
    this.asks = const [],
    this.batches = const [],
    this.compactions = const [],
    this.moves = const [],
    this.pauses = const [],
    this.interruptions = const [],
    this.versionMoves = const [],
    this.yoursFirst = false,
    this.forYou,
    this.cameAtRest = false,
  });

  /// When it entered its stand.
  final DateTime since;

  /// Who moved it there, and why.
  final Cause cause;
  final AgentKind kind;

  /// The latest operation's (a move's, a pause's, a compaction's), counted
  /// up at each: its records' outcomes and timers name it.
  final int attempt;

  /// The id its next record takes: one counter for all of them.
  final int nextId;

  /// When its latest terminal ended for a pause, a move, or with hc.
  final DateTime? pausedAt;

  /// When its process ended.
  final DateTime? endedAt;

  /// When you archived it.
  final DateTime? archivedAt;

  /// Whether you deleted it: it takes no more moves.
  final bool deleted;
  final Choices choices;

  // Its records, each kind in the order they opened.
  final List<LaunchRec> launches;
  final List<TerminalRec> terminals;
  final List<TurnRec> turns;
  final List<AskRec> asks;
  final List<HeldBatch> batches;
  final List<CompactionRec> compactions;
  final List<MoveRec> moves;
  final List<PauseRec> pauses;
  final List<InterruptionRec> interruptions;

  /// The newest event for you (S211; shell.md, One event for you): what
  /// its row's news and dot read, as the call that made it, if any, came
  /// with. Null for none since it was made.
  final ForYou? forYou;

  /// Its moves onto a newer Claude Code or Codex (S147).
  final List<VersionRec> versionMoves;

  /// Whether what you sent it goes in ahead of what others did (S916): once
  /// one of theirs waited for your answer ([waitsOnYou]), until all that's
  /// held for it went in.
  final bool yoursFirst;

  /// Whether its session came in at rest (S944; agents.md, *Bring in*): it
  /// ran nowhere, so no agent was started for it here. Until its first
  /// terminal it stands [asleep], as a restart leaves one, with that session
  /// to start on.
  final bool cameAtRest;

  // The records the rest is worked out from.

  /// Its live terminal's record.
  TerminalRec? get liveTerminal => terminals.where((it) => it.live).lastOrNull;

  /// Its latest terminal's record, live or closed.
  TerminalRec? get latestTerminal => terminals.lastOrNull;

  /// Whether its latest terminal had a turn since [seq], a place by the
  /// record's counter, [at] when (S695): one Ruddr typed, or one its
  /// transcript began, past [place] among that terminal's lines (S674), or,
  /// with either in none, dated after [at]. hc's word alone is none
  /// ([atWork], rule 1), as a compaction's own work, told once it had ended,
  /// would read as one.
  bool turnedSince(int seq, DateTime? at, {required Place? place}) {
    final terminal = latestTerminal;
    final begun = switch ((terminal?.begunIn, place)) {
      (final begun?, final place?) => begun.isAfter(place),
      _ => at != null && (terminal?.begunAt?.isAfter(at) ?? false),
    };
    return begun || turns.any((it) => it.typed && it.id >= seq);
  }

  /// Whether its session had a turn since its latest compaction, which one
  /// more would take (S695): on its latest terminal, or before it
  /// ([TerminalRec.turnedBefore]); false with none.
  bool get turnedSinceCompaction {
    final last = compactions.lastOrNull;
    if (last == null) return false;
    final seq = last.ask ?? last.id;
    final terminal = latestTerminal;
    return (terminal != null && seq < terminal.id && terminal.turnedBefore) ||
        turnedSince(
          seq,
          last.typedAt,
          // Another terminal's stands nowhere among this one's lines.
          place: last.terminal == terminal?.address ? last.typedIn : null,
        );
  }

  TerminalRec? terminalAt(String? address) => address == null
      ? null
      : terminals.where((it) => it.address == address).lastOrNull;

  PauseRec? get openPause => pauses.where((it) => it.open).lastOrNull;

  /// The latest pause done, its Paused: none once a Resume that succeeded
  /// took its place.
  PauseRec? get donePause => switch (pauses.lastOrNull) {
    final PauseRec pause when pause.phase == PausePhase.done => pause,
    _ => null,
  };

  MoveRec? get openMove => moves.where((it) => it.open).lastOrNull;

  /// Whether a move or a pause of its waits for its terminal's end, which it
  /// asked: asked again while that terminal runs on, its call maybe gone
  /// with hc's connection, or refused (S753).
  bool get waitsForEnd =>
      openMove?.step == MoveStep.stopping ||
      openPause?.step == PauseStep.stop ||
      endsForGood;

  /// Whether its agent is being stopped with no session to come back to, as
  /// its pause found none ([PausePhase.ended]; S168): nothing that waits for
  /// it goes in, held, owed or picked, and nothing of its own starts in its
  /// place, until its terminal ends (S751). A message that comes meanwhile is
  /// typed as ever, or moves the chat to the agent picked for it (S650).
  bool get endsForGood => switch ((liveTerminal, pauses.lastOrNull)) {
    (final live?, PauseRec(phase: PausePhase.ended, :final step)) =>
      step != PauseStep.stop || live.endAsked,
    _ => false,
  };

  /// Whether the agent picked for its chat takes it over once this one is
  /// paused, its message waiting (S650): something to come back to, with no
  /// session of its own (S751). An archive leaves nobody to take it over.
  bool get nextTakesOver => handsOver && !archived;

  /// Whether Pause all holds it paused (S696; §21): its done pause is Pause
  /// all's, and Resume all hasn't let go of it. Nothing but your word
  /// brings it back.
  bool get heldByAll => pausedForAll && !archived;

  /// Whether Pause all paused it and hasn't let go, archived since or not.
  bool get pausedForAll => switch (donePause) {
    PauseRec(cause: PauseCause.pauseAll, letGo: false) => true,
    _ => false,
  };

  /// Whether Resume all, or a restart, let go of it and it isn't back yet
  /// (S699; §21): from then on its row says it resumes, a member's that
  /// waits for its coordinator too, until its launch says so or it can't
  /// come back ([NotBack]).
  bool get comingBack =>
      liveTerminal == null &&
      openMove == null &&
      !archived &&
      (donePause?.letGo ?? false);

  /// Whether it's at rest with no process of its own (S783; startup.md, The
  /// agents after a restart): what ended its terminal, Pause all or a
  /// restart, found nothing under way, and holds it no more. It reads as it
  /// did before, and starts as work comes for it, or as you resume it.
  bool get asleep => openMove == null && restsDown;

  /// Whether it's [asleep], or on its way up from there (S783): no pause
  /// holds it, so it never reads Paused, until its terminal is its own. One
  /// that couldn't come up reads as stopped ([endedComingBack]).
  bool get restsDown =>
      liveTerminal == null &&
      openInterruption == null &&
      !archived &&
      !endedComingBack &&
      switch (donePause) {
        PauseRec(rests: true, cause: PauseCause.server) => true,
        _ => false,
      };

  /// Whether Resume all has nothing to bring back of what Pause all took
  /// (S783): its agent was at rest, and no work came for it since, held
  /// here or, as [workWaits] says, owed it elsewhere
  /// ([AgentWorld.workWaits]).
  bool nothingToResume({required bool workWaits}) =>
      pausedAtRest && held == 0 && !workWaits;

  /// Whether Pause all took its agent at rest (S783): its turn was over as
  /// its terminal ended, and it had left nothing running, its goal among it
  /// ([TerminalRec.leftRunning]), nor waited on you, nor did its pause stop
  /// that goal, which its resume puts back going (S787).
  /// Nothing of its own is left to come back to; what came for it since
  /// [nothingToResume] tells.
  bool get pausedAtRest => switch ((openPause ?? donePause, latestTerminal)) {
    (PauseRec(cause: PauseCause.pauseAll, rests: true), _) => true,
    (
      PauseRec(cause: PauseCause.pauseAll, goal: != PauseGoal.archived) &&
          final pause,
      final t?,
    ) =>
      (pause.open ? t.live : pause.took == t.id) &&
          !pause.onItsWay &&
          !pause.tookTry &&
          !pause.cuts &&
          !pause.cut &&
          !pause.goalGoing &&
          t.session &&
          !t.lossUnread &&
          !t.inTurn &&
          !t.leftRunning &&
          !t.waitedOnYou &&
          t.waitsFor == null &&
          openInterruption == null &&
          !choices.fresh &&
          !handsOver,
    _ => false,
  };

  /// Whether its agent stands at rest on its terminal with nothing under way
  /// (S783; shell.md, A handbrake, not a button): its turn over, no command,
  /// wake or goal of its left running, nothing held for it, waiting on nothing.
  bool get restsNow =>
      settled &&
      openInterruption == null &&
      !liveTerminal!.leftRunning &&
      !liveTerminal!.blockedOnYou;

  /// Whether its pause has its line in its chat (S783): none for one at rest
  /// that Pause all or a restart took, nor yet for one a restart took, while
  /// what its terminal ended is still to be read.
  bool get tellsPause =>
      !pausedAtRest && !(donePause?.rests ?? false) && !lossToRead;

  /// Whether what its latest terminal ended is still to be read
  /// ([TerminalRec.lossUnread]), which alone tells whether its agent had
  /// anything under way: one hc lost, or one whose end cut a turn, as far as
  /// its pause knew ([PauseRec.cutByItsEnd]; S852).
  bool get lossToRead => switch (latestTerminal) {
    final t? =>
      t.lossUnread &&
          (t.phase == TerminalPhase.lost || (donePause?.cutByItsEnd ?? false)),
    null => false,
  };

  /// Whether Resume all, or a restart, let go of it and its new terminal has
  /// yet to report (S700): one that went with hc while no server ran
  /// launches again as the server starts ([_Recovery._lost]).
  bool get joinsLetGo =>
      openMove?.step == MoveStep.joining &&
      !archived &&
      (donePause?.letGo ?? false);

  /// Whether Resume all, or a restart, let go of it and it's on its way back
  /// (S700, S761): its launch out, its new terminal yet to report, or its
  /// line being typed there. What a server's start sent again may be at any
  /// of them by the time anyone looks. Its pause goes as it reports
  /// ([MoveRec.letGo]); a move opened before that was kept has the pause's.
  bool get movesLetGo =>
      stand is Moving &&
      !archived &&
      (openMove!.letGo || (donePause?.letGo ?? false));

  /// Whether Resume all, or a restart, let go of it and it's back, by a
  /// launch sent since [at], none having paused it since (S761).
  bool backLetGoSince(DateTime at) {
    final move = moves.lastOrNull;
    if (move == null || !move.letGo || move.phase != MovePhase.done) {
      return false;
    }
    final sentAt = launchOf(move.attempt)?.at;
    return stand is! Paused && sentAt != null && !sentAt.isBefore(at);
  }

  /// Whether its session, coming in, is paused where it waits to (S696):
  /// whatever becomes of that wait, it's taken up again as it's resumed.
  bool get comingPaused =>
      starting?.comingIn != null && liveTerminal == null && donePause != null;

  /// Whether the session it brings in has yet to run here (S944): it waits to
  /// come in, or came in at rest and nothing has started it.
  bool get yetToRunHere =>
      !hadTerminal && (cameAtRest || starting?.comingIn != null);

  /// Whether its latest agent has begun nothing yet (S696): no turn, and no
  /// session named, which Codex names only as its first turn begins. Paused
  /// so, it starts anew as it's resumed.
  bool get yetToBegin => switch (latestTerminal) {
    final t? => !t.session && !turns.any((it) => it.terminal == t.address),
    null => !cameAtRest,
  };

  /// Whether its live agent began a session of its own that took nothing
  /// yet (S763): its transcript tells of no turn, and none that may be in is
  /// open still, as one hc refused or that stayed in its box isn't. Its agent
  /// keeps nothing of it, so there's none to resume, as Claude's `--resume`
  /// finds no conversation.
  bool get beganNothing => switch (liveTerminal) {
    final live? =>
      launches.any((it) => it.terminal == live.address && !it.session) &&
          live.begunAt == null &&
          live.endedAt == null &&
          liveTurns.isEmpty &&
          !liveAsks.any((it) => it.isTurn),
    null => false,
  };

  /// Its live terminal while its agent, its session in, has told no status
  /// there (S763): what the server listens for, till hc tells one or shows
  /// that none will come ([FoundMute]).
  TerminalRec? get unheard => switch (liveTerminal) {
    final live?
        when live.named &&
            !live.firstStatus &&
            !live.mute &&
            live.status == AgentState.unknown =>
      live,
    _ => null,
  };

  /// Whether the first message of an agent that's up, another's, waits to go
  /// in, and nothing else did (S696): a pause, which it waits through, stops
  /// it as it is, as a session to wait for comes only with that message.
  bool get waitsToBegin =>
      yetToBegin &&
      held > 0 &&
      heldYours == 0 &&
      !liveAsks.any((it) => it.isTurn);

  /// Whether a launch of its waits for hc's answer, nothing of it up yet
  /// (S696).
  bool get launchOut =>
      liveTerminal == null &&
      launches.any((it) => it.waits && it.phase != LaunchPhase.launched);

  /// Whether, with nothing of it up nor on its way, it comes back by itself
  /// (S696): Resume all let go of it and is about to bring it back; a
  /// rename paused it, and brings it back once its folder moved; its
  /// interruption's try is to come, as a restart's that cut its turn short
  /// (S233); or a terminal hc lost is still to be read, which may open that
  /// interruption (S452). A pause that ended that terminal brings none
  /// back.
  bool get comesBack {
    if (liveTerminal != null || archived || heldByAll) return false;
    if (donePause case PauseRec(
      :final letGo,
      :final cause,
    ) when letGo || cause == PauseCause.rename) {
      return true;
    }
    if (openInterruption?.phase == InterruptionPhase.trying) return true;
    final lost = latestTerminal;
    return lost != null &&
        lost.lossUnread &&
        donePause != null &&
        !pauses.any((it) => it.took == lost.id);
  }

  /// Whether its agent runs, is on its way, or comes back by itself: what
  /// Pause all holds as it's pulled (S696).
  bool get goesOn =>
      liveTerminal != null ||
      openMove != null ||
      (starting != null && !comingPaused) ||
      comesBack;

  /// Its open interruption: the latest, while open.
  InterruptionRec? get openInterruption => switch (interruptions.lastOrNull) {
    final InterruptionRec it when it.open => it,
    _ => null,
  };

  LaunchRec? launchOf(int attempt) =>
      launches.where((it) => it.attempt == attempt).lastOrNull;

  /// Whether its live terminal's launch began a session of its own, as a
  /// chat's first and a fresh start's do ([LaunchRec.session]): no process
  /// before it wrote a line of the transcripts its agent writes there
  /// (S701).
  bool get beganItsSession => switch (liveTerminal?.label) {
    final attempt? => launchOf(attempt)?.session == false,
    null => false,
  };

  /// Its move onto a newer version under way or asked (S147).
  VersionRec? get openVersionMove =>
      versionMoves.where((it) => it.open).lastOrNull;

  /// The version of its program its live terminal runs (S147); null with
  /// none live, or none known.
  String? get runningVersion => liveTerminal?.version;

  /// Its version move the fleet may admit now (S147; [StartMove]): asked by
  /// Update all now, or with a relaunch that goes at its rest, your pick of
  /// a subscription, which it goes with; at its rest as a relaunch at rest
  /// is ([restsForLaunch]). Null otherwise: any other goes with its next
  /// work ([launchesFirst]; S782).
  VersionRec? get admissible {
    final it = openVersionMove;
    if (it == null || it.phase != VersionPhase.asked) return null;
    if (!restsForLaunch ||
        !(it.now || (choices.relaunch != null && choices.role == null))) {
      return null;
    }
    return it;
  }

  /// Whether Ruddr has a launch for it, which its next work brings (S782):
  /// its launch behind, its role's, its tab's latest ([Choices.owes]), or a
  /// newer version of its program.
  bool get owesLaunch =>
      choices.owes != null || openVersionMove?.phase == VersionPhase.asked;

  /// Whether work that comes now waits for that launch to go first (S782;
  /// startup.md, *The agents after a restart*): it rests, but for what's held
  /// for it, as [restsForLaunch] reads rest. One with a command it left
  /// running, or a wake it set, takes its work as it stands, and owes its
  /// launch on. Nor does it go ahead of what goes at its rest anyway: your
  /// role, your pick of a subscription or a Start fresh.
  bool get launchesFirst => _owesAhead && _restsForLaunch(held: 0);

  /// Whether work that comes now waits for that launch as its agent compacts
  /// (S785): it rests once its `/compact` is done, which begins no work, and
  /// the launch goes then ([launchesFirst]), the work after it. Its
  /// transcript tells that end before hc's word does ([_restsFromCompact]).
  bool get launchesOnceCompacted {
    final live = liveTerminal;
    return _owesAhead &&
        (stand is Compacting || _restsFromCompact) &&
        openMove == null &&
        openPause == null &&
        hasSession &&
        live != null &&
        live.tasksRead &&
        !live.holdsLaunch;
  }

  /// Whether its `/compact` is done with no turn since, hc's word still at
  /// work on it.
  bool get _restsFromCompact {
    final live = liveTerminal;
    final last = compactions.lastOrNull;
    return stand is Running &&
        live?.status == AgentState.working &&
        last?.phase == CompactionPhase.compacted &&
        last?.terminal == live?.address &&
        !turnedSinceCompaction;
  }

  bool get _owesAhead =>
      owesLaunch &&
      choices.role == null &&
      choices.relaunch == null &&
      !choices.fresh;

  /// Whether work waits for it here, held for its agent: a message of yours
  /// or of another agent's, but for a command its agent runs as it stands
  /// ([HeldBatch.asItStands]).
  bool get workHeld => batches.any(
    (it) =>
        (it.phase == BatchPhase.collecting || it.phase == BatchPhase.waiting) &&
        it.messages > it.asItStands,
  );

  /// Whether it rests for a launch of its own to go in now (compaction.md,
  /// *At rest*), a relaunch or a fresh start for its routine's run (S705):
  /// its turn ended, nothing waiting or held for it, with a session, and
  /// nothing it started still running, as this server read its tasks
  /// (S239), its wakes pending included (S452; [TerminalRec.holdsLaunch]).
  bool get restsForLaunch => _restsForLaunch(held: held);

  bool _restsForLaunch({required int held}) {
    final live = liveTerminal;
    return live != null &&
        stand is Running &&
        settledWith(held: held) &&
        openMove == null &&
        openPause == null &&
        hasSession &&
        live.tasksRead &&
        !live.holdsLaunch;
  }

  /// The newer version it moves to (S147): its open move's target; or, kept
  /// failed and paused for it since, the one it couldn't move to.
  String? get movingTo => switch (versionMoves.lastOrNull) {
    final VersionRec it when it.open => it.target,
    final VersionRec it when _keptFailed(it) => it.target,
    _ => null,
  };

  /// Why its move onto a newer version couldn't come back (S147), while it
  /// stays paused for it; null otherwise.
  String? get moveFailure => switch (versionMoves.lastOrNull) {
    final VersionRec it when _keptFailed(it) => it.why,
    _ => null,
  };

  /// [moveFailure] as the app says it (S839): each way a move onto a newer
  /// version fails is its agent not starting, and which it was is in the log.
  String? get moveFailureSays => moveFailure == null ? null : didNotStart;

  /// What a person is told of an agent that didn't start.
  static const didNotStart = 'Its agent didn\'t start.';

  /// Whether [it] failed and its agent stays paused as it left it, with no
  /// launch since: a resume, and a pause after it, are its own.
  bool _keptFailed(VersionRec it) =>
      it.phase == VersionPhase.failed &&
      stand is Paused &&
      launches.every((launch) => launch.attempt <= (it.attempt ?? 0));

  /// Its first launch or bring-in while it hasn't joined: Starting. One
  /// waiting for hc that's over, as an end after its lost answer, is no
  /// longer.
  LaunchRec? get starting {
    final first = launches.where((it) => it.first).lastOrNull;
    if (first == null) return null;
    return switch (first.phase) {
      LaunchPhase.sent || LaunchPhase.lost when !first.over => first,
      // Expired, or at a question of its own, it's no longer starting: its
      // expiry is, or its question.
      LaunchPhase.launched
          when switch (terminalAt(first.terminal)) {
            final t? => !t.firstStatus && !t.asksFirst,
            null => true,
          } =>
        first,
      _ => null,
    };
  }

  /// Its move to another agent whose first message hasn't gone in yet
  /// (S738; other-agents.md, *A move that fails*): under way, or its next
  /// agent up, as one that stands at its sign-in. Should that agent end
  /// before then, the chat is the one's it left again.
  MoveRec? get stillMoving => moves.where((it) => it.awaitsFirst).lastOrNull;

  /// The agent picked while its move to another isn't in yet (S746;
  /// other-agents.md, *It moves with your next message*), which calls that
  /// move off: null for none, and once its open move goes to that agent.
  NextChoice? get pickedMeanwhile {
    final next = choices.next;
    final coming = stillMoving;
    if (next == null || coming == null) return null;
    // One that Pause all met as it called another off goes on calling it
    // off: that other's record is still the chat's.
    final over = !coming.open && kind != coming.left;
    return next != coming.next || over ? next : null;
  }

  /// Whether its open move ends an agent another was picked in place of,
  /// before that one's first message (S746): not one it ends to start it
  /// again, found mute (S763; [MoveRec.mutes]).
  bool get endsNext => switch (openMove) {
    MoveRec(
      kind: MoveKind.handover,
      step: MoveStep.stopping,
      mutes: 0,
      :final left,
    ) =>
      kind != left,
    _ => false,
  };

  /// Its open move whose agent asks something as it starts, or whose start
  /// hc told nothing of for as long as one is given, until it reports or
  /// another operation takes over (S604, S677): it's on its way no more, and
  /// stands Stopped by its launch, as a first launch does. One that ends its
  /// terminal is on its way, whatever that one still says: a mute agent's
  /// start runs again on the same attempt (S763, S813).
  MoveRec? get silentMove => switch (openMove) {
    final move?
        when move.step != MoveStep.stopping &&
            switch ((launchOf(move.attempt), liveTerminal)) {
              (LaunchRec(phase: LaunchPhase.expired), _?) => true,
              (LaunchRec(:final terminal), final live?) =>
                live.address == terminal && live.asksFirst,
              _ => false,
            } =>
      move,
    _ => null,
  };

  /// Its open asks on its live terminal.
  Iterable<AskRec> get liveAsks {
    final live = liveTerminal;
    if (live == null) return const [];
    return asks.where((it) => it.open && it.terminal == live.address);
  }

  /// Its open turns on its live terminal.
  Iterable<TurnRec> get liveTurns {
    final live = liveTerminal;
    if (live == null) return const [];
    return turns.where((it) => it.open && it.terminal == live.address);
  }

  /// With a turn of its agent's under way, the place of the newest line of
  /// its transcript this record holds (S750; [TerminalRec.newest]), which
  /// that turn's end comes past. Null for none: hc says it rests, or its
  /// transcript has ended the turn, as it does before hc says so.
  Place? get midTurnAt => switch (liveTerminal) {
    TerminalRec(:final status, :final shells, :final newest)
        when (status == AgentState.working && !shells ||
                status == AgentState.blocked) &&
            liveTurns.isNotEmpty =>
      newest,
    _ => null,
  };

  /// The compaction its pause runs, while open: its own, or the one open it
  /// took, its first ask's cause kept (compaction-path/p4 A).
  CompactionRec? get pauseCompaction {
    final id = openPause?.compaction;
    if (id == null) return null;
    return compactions.where((it) => it.open && it.id == id).firstOrNull;
  }

  /// Whether [it] is the compaction its pause runs.
  bool _pauses(CompactionRec it) =>
      it.id == openPause?.compaction && openPause?.compaction != null;

  /// Its compaction under way on its live terminal, or a role's owed by its
  /// launch: the one its pause runs is the pause's.
  CompactionRec? get compaction =>
      compactions.where((it) => it.open && !_pauses(it)).lastOrNull;

  /// The open compaction its coordinator or its role asked, first or
  /// joining, which holds what comes for it until it ends (S165), whatever
  /// came after it, as a turn that failed under it: the try goes ahead of
  /// it and of what it holds, as before.
  CompactionRec? get holdingCompaction {
    final live = liveTerminal;
    return compactions
        .where(
          (it) =>
              it.open &&
              it.holds &&
              (it.terminal == null || it.terminal == live?.address),
        )
        .lastOrNull;
  }

  /// The open compaction on its live terminal, of any cause.
  CompactionRec? get typedCompaction {
    final live = liveTerminal;
    if (live == null) return null;
    return compactions
        .where(
          (it) =>
              it.terminal == live.address &&
              (it.phase == CompactionPhase.asked ||
                  it.phase == CompactionPhase.typed),
        )
        .lastOrNull;
  }

  /// Whether the agent worked on [compaction] since its `/compact` went in.
  bool workedOn(CompactionRec compaction) {
    final terminal = terminalAt(compaction.terminal);
    return compaction.typedAt != null &&
        terminal != null &&
        terminal.workedSince(compaction.reportsAt);
  }

  /// Whether a ready came after it worked on [compaction]: it's done.
  bool restedAfter(CompactionRec compaction) {
    final terminal = terminalAt(compaction.terminal);
    return workedOn(compaction) &&
        terminal != null &&
        terminal.lastReady > terminal.lastWorking;
  }

  // What's read of them.

  /// Where it stands, worked out from its records (A3).
  AgentStand get stand {
    if (openPause case final pause?) {
      final compaction = pauseCompaction;
      return Pausing(
        pause.cause,
        goal: pause.goal,
        step: pause.step,
        back: ownStand,
        compactingSince: compaction?.typedAt,
        worked: compaction != null && workedOn(compaction),
        compacted: pause.compacted,
      );
    }
    if (openMove case final move? when silentMove == null) {
      return Moving(
        move.kind,
        from: move.from,
        step: move.step,
        lost: move.lost || launchOf(move.attempt)?.phase == LaunchPhase.lost,
        pick: move.pick,
        role: move.role,
      );
    }
    return ownStand;
  }

  /// Where its own records put it, your moves aside (A3, 1's Starting, then
  /// 2 to 4).
  AgentStand get ownStand {
    // A session coming in that Pause all holds where it waits is Paused
    // (S696), as is any other with nothing of it up.
    final held = liveTerminal == null && donePause != null;
    if (starting case final first? when !held) {
      final waits =
          first.phase == LaunchPhase.sent || first.phase == LaunchPhase.lost;
      return Starting(
        comingIn: waits ? first.comingIn : null,
        lost: first.phase == LaunchPhase.lost,
      );
    }
    final live = liveTerminal;
    final interruption = openInterruption;
    final interrupted = switch (interruption?.phase) {
      InterruptionPhase.waiting => const Stopped(StopWhy.gaveUp),
      _ => const Interrupted(),
    };
    if (live == null) {
      // Archived after its pause, it reads Archive as its columns do: an
      // archive's mark holds it whatever paused it.
      if (donePause case final pause?) {
        return Paused(archived ? PauseCause.archive : pause.pausedFor);
      }
      if (interruption != null) return interrupted;
      return Ended(exited: exitedItself);
    }
    // The newest of its own open records decides.
    var at = -1;
    AgentStand newest = const Running();
    void consider(int seq, AgentStand stand) {
      if (seq > at) {
        at = seq;
        newest = stand;
      }
    }

    for (final it in compactions) {
      if (it.open && !_pauses(it) && it.terminal == live.address) {
        consider(
          it.id,
          Compacting(
            switch (it.cause) {
              CompactionFor.you => CompactCause.you,
              CompactionFor.idle => CompactCause.idle,
              CompactionFor.member => CompactCause.member,
              CompactionFor.unit => CompactCause.unit,
              CompactionFor.pick => CompactCause.pick,
              CompactionFor.resume => CompactCause.resume,
              CompactionFor.role || CompactionFor.pause => CompactCause.role,
            },
            typedAt: it.typedAt,
            worked: workedOn(it),
            holds: it.holds,
          ),
        );
      }
    }
    for (final it in liveTurns) {
      consider(it.id, const Running());
    }
    // Its question as it starts comes before any work of its own: what was
    // typed there meanwhile, as by hand, waits behind it (S677).
    if (live.asksFirst) {
      at = live.id;
      newest = const Stopped(StopWhy.asks);
    }
    if (interruption != null) consider(interruption.id, interrupted);
    if (live.errorSeq case final seq?) {
      // hc's error on the terminal an open interruption came on tells that
      // same failure, whichever report came first: the interruption, which
      // knows its cause and its next try, stands for it (L219). An error
      // with none open, or on a terminal after it, stops it, once its
      // transcript was read up to it and told no failure Ruddr resumes
      // (S219, ruling a): a usage limit never reads as an error first.
      final same = interruption != null && interruption.id > live.id;
      if (same) {
        consider(seq, interrupted);
      } else if (live.errorRead) {
        consider(seq, const Stopped(StopWhy.error));
      }
    }
    for (final it in launches) {
      if (it.terminal == live.address &&
          it.phase == LaunchPhase.expired &&
          it.expiredSeq != null &&
          !live.firstStatus) {
        consider(it.expiredSeq!, const Stopped(StopWhy.noStatus));
      }
    }
    return newest;
  }

  /// Its state.
  AgentPhase get phase => switch (stand) {
    Starting() => AgentPhase.starting,
    Running() => _turnOf(live),
    Compacting() => AgentPhase.compacting,
    Interrupted() => AgentPhase.interrupted,
    Stopped(why: StopWhy.asks) => AgentPhase.blocked,
    Stopped() => AgentPhase.stopped,
    Moving() => AgentPhase.moving,
    Pausing() => AgentPhase.pausing,
    // An exit its program made itself is a stop (S213, S770).
    Paused() => endedComingBack ? AgentPhase.stopped : AgentPhase.paused,
    Ended(exited: true) => AgentPhase.stopped,
    Ended() => AgentPhase.ended,
  };

  AgentPhase _turnOf(Live? live) {
    if (live == null) return AgentPhase.working;
    if (live.status == AgentState.blocked || live.asks) {
      return AgentPhase.blocked;
    }
    return settled ? AgentPhase.resting : AgentPhase.working;
  }

  /// Its live terminal, and what hc and the transcript say of it.
  Live? get live {
    final terminal = liveTerminal;
    if (terminal == null) return null;
    return Live(
      terminal.address,
      status: terminal.status,
      asks: terminal.asks,
      queued: terminal.queued,
      turnEnded: !liveTurns.any((it) => it.typed),
      attempt: terminal.label,
      tasks: terminal.tasks,
    );
  }

  /// Whether [launch] brings in a session no agent has had in here yet
  /// (S693; [TerminalRec.loads]): its first launch on one, the first of one
  /// that came in at rest (S944), or a resume after a terminal that never
  /// loaded it.
  bool bringsIn(LaunchRec launch) =>
      launch.session &&
      switch (launch.kind) {
        LaunchKind.first => true,
        LaunchKind.resume => switch (latestTerminal) {
          final t? => t.loads && !t.firstStatus,
          null => cameAtRest,
        },
        LaunchKind.fresh || LaunchKind.undo || LaunchKind.handover => false,
      };

  /// Whether it has a session to resume: its latest terminal named one, or
  /// runs on the one it had; or it came in at rest, with none yet (S944).
  bool get hasSession => latestTerminal?.session ?? cameAtRest;

  /// Whether its session has nothing in it, as this record knows it (S770):
  /// it had none as its latest terminal took it ([TerminalRec.blank]), and
  /// no turn since. One its agent never named, as Codex names it only as
  /// its first turn begins, is one of these. False where the record doesn't
  /// know, as for a terminal from before S770.
  bool get holdsNothing => switch (latestTerminal) {
    final t? =>
      t.blank &&
          t.begunAt == null &&
          t.endedAt == null &&
          !turns.any((it) => it.terminal == t.address),
    null => false,
  };

  /// Whether its agent couldn't come back (S770): the program of the launch
  /// that was to bring it back, whoever asked for it, ended itself before
  /// it was in. It's paused, so the next word to it tries again, and it
  /// reads as stopped by that exit; what waited for it is left Not sent, as
  /// an ended one's is (S766), as nothing but that word brings it back. A
  /// move onto a newer version says so in its own words ([moveFailure]).
  bool get endedComingBack {
    if (donePause == null ||
        archived ||
        openMove != null ||
        moveFailure != null) {
      return false;
    }
    return switch ((latestTerminal, moves.lastOrNull)) {
      (
        TerminalRec(phase: TerminalPhase.ended, ownEnd: true, :final label),
        MoveRec(phase: MovePhase.failed, :final attempt),
      ) =>
        label == attempt,
      _ => false,
    };
  }

  /// Whether a message moves it to another agent (S650; [Choices.next]):
  /// the agent it leaves is typed nothing more, and what's held waits for
  /// the next one.
  bool get handsOver => choices.handover && choices.next != null;

  /// The agent what's held for it goes to (S804): the next one, once a
  /// message moves it there ([handsOver]), else its own, which is that next
  /// one's from its launch on.
  AgentKind get heldFor => handsOver ? choices.next!.kind : kind;

  /// Whether it has had a terminal (S32).
  bool get hadTerminal => terminals.isNotEmpty;

  /// Whether its latest terminal's program stopped itself (S213;
  /// [Ended.exited]): it ended its process itself ([TerminalRec.ownEnd]),
  /// with a code other than 0, or with none hc told, or with any as its
  /// agent was to come back ([endedComingBack]). A terminal hc lost isn't
  /// one: its loss is hc's.
  bool get exitedItself => switch (latestTerminal) {
    TerminalRec(phase: TerminalPhase.ended, ownEnd: true, :final exitCode) =>
      exitCode != 0 || endedComingBack,
    _ => false,
  };

  /// Its interruption (S146), while its record is open.
  Interruption? get interruption => openInterruption?.interruption;

  /// Its interruption as its chat's row holds it: none while its launch
  /// stands stopped with no status, or at a question of its own as it
  /// starts, a stop its row holds alone, so that no reader of the row
  /// chooses between the two (S604, S677), and none while Pause all holds
  /// it, whose Resume all gives it its try (S696). The record keeps it, for
  /// the next try, whose row holds it again.
  Interruption? get shownInterruption => switch (stand) {
    _ when heldByAll || (openPause?.onItsWay ?? false) => null,
    Stopped(why: StopWhy.noStatus) => null,
    Stopped(why: StopWhy.asks)
        when liveTerminal?.blockedAt != null && blockIsLooked =>
      null,
    _ => interruption,
  };

  /// Whether its live terminal's block may be read as a stop: its screen was
  /// looked at for its agent's limit question, or its agent has none (S219;
  /// [TerminalRec.blockLooked]).
  bool get blockIsLooked => switch (liveTerminal) {
    final live? => live.blockLooked || programOf(kind)?.limitQuestion == null,
    null => false,
  };

  /// Since when its agent starts, whichever launch it's on, a first one, a
  /// resume or a fresh start (S677): from the launch until its agent is in,
  /// asks something, ends, or is called for telling nothing. Null otherwise,
  /// as while a session waits to come in where it runs.
  DateTime? get startingSince => switch (stand) {
    Starting(comingIn: null) => starting?.at,
    Moving(step: MoveStep.launching || MoveStep.joining) => switch (openMove) {
      final move? => launchOf(move.attempt)?.at,
      null => null,
    },
    _ => null,
  };

  /// Whether its open interruption is a model its plan doesn't include
  /// (S506): interrupted or stopped on it, its live terminal shows its
  /// agent's own screen of it, which nothing goes into, your message
  /// held for the try your pick brings, on a new process.
  bool get onModelNotInPlan =>
      interruption?.cause == InterruptionCause.notInPlan;

  /// Its last turn as its latest turn's record says: working while it
  /// runs, or once it failed or went with its terminal.
  LastTurn? get lastTurn => switch (turns.lastOrNull?.phase) {
    null => null,
    TurnPhase.ended => LastTurn.resting,
    _ => LastTurn.working,
  };

  /// Its last turn as the rules read it: working while a turn ask is still
  /// unknown on its live terminal, else [lastTurn].
  LastTurn? get turn =>
      liveAsks.any((it) => it.isTurn && it.phase == AskPhase.asked)
      ? LastTurn.working
      : lastTurn;

  /// What waits for its rest or its next launch.
  Pending get pending => Pending(
    pick: choices.pick,
    pickWaits: pickWaits,
    role: choices.role,
    relaunch: choices.relaunch,
    relaunchWhy: choices.relaunchWhy,
    fresh: choices.fresh,
    compactForRole: compactions.any(
      (it) => it.open && it.asked(CompactionFor.role),
    ),
  );

  /// Whether a pick put back waits for a ready still: its terminal live,
  /// with no ready after the one it waits after (A5).
  bool get pickWaits {
    final on = choices.pickWaitsOn;
    if (on == null || choices.pick == null) return false;
    final live = liveTerminal;
    return live == null ||
        (live.address == on && live.readies <= choices.pickWaitsAfter);
  }

  /// How many messages wait for it, held.
  int get held =>
      batches.where((it) => it.open).fold(0, (sum, it) => sum + it.messages);

  /// How many of them are yours, which its pause (S685) and its limit
  /// (S818) still let in.
  int get heldYours => batches
      .where((it) => it.open && it.yours)
      .fold(0, (sum, it) => sum + it.messages);

  /// Whether a usage limit holds it (S818): from the turn that met the limit
  /// until its agent goes on, as its try's turn begins, or any other once the
  /// limit has let go ([InterruptionRec.wentOn]), or a turn of it gets
  /// through. A turn begun before that may still meet the limit.
  bool get limitHolds => switch (openInterruption) {
    final it? =>
      it.interruption.cause == InterruptionCause.usageLimit && !it.wentOn,
    null => false,
  };

  /// Whether what comes for it from any other than you waits: until it's back
  /// from its pause (S685; [PauseRec.holdsTheirs]), or goes on after its
  /// usage limit ([limitHolds]; S818).
  bool get holdsTheirs => (openPause?.holdsTheirs ?? false) || limitHolds;

  /// How many of the held go in as it stands: yours alone while it
  /// [holdsTheirs].
  int get heldNow => holdsTheirs ? heldYours : held;

  /// Its waits' timers.
  List<Deadline> get deadlines => [
    for (final it in launches) ?it.deadline,
    for (final it in compactions) ?it.deadline,
    for (final it in pauses) ?it.deadline,
  ];

  /// The id the next record takes: an ask it never took is one at or
  /// after it.
  int get nextAsk => nextId;

  /// The id of the latest ask it took.
  int? get lastAsk => asks.lastOrNull?.id;

  /// The id of the latest held batch.
  int? get lastBatch => batches.lastOrNull?.id;

  /// Its open asks on its live terminal, in order.
  List<OpenAsk> get openAsks => [
    for (final it in liveAsks)
      OpenAsk(
        it.id,
        it.what,
        attempt: it.attempt,
        typed: it.phase == AskPhase.typed,
        pick: it.pick,
        superseded: it.superseded,
      ),
  ];

  /// Whether its live agent's box may be read for what was typed into it, which
  /// every look at it asks (S853; [TerminalRec.boxStands]).
  bool get boxMayBeRead => liveTerminal?.boxStands ?? false;

  /// Whether its turn has ended and nothing waits for it, as Resting needs
  /// (ruling 8): hc says idle or done, no turn ask is open, Claude's queue
  /// is empty, nothing is held, and no turn a typing began is open.
  bool get settled => settledWith(held: held);

  /// Whether its agent's last turn has ended and nothing waits for it (§22),
  /// whether it goes on, was cut short or stopped, with [besides] what may
  /// still run of what it started: the one question of its rest (ruling 8;
  /// S896), so none sees rest while a compaction is going (compaction.md, At
  /// rest). With [held], whatever waits for it held; with [failed], hc's error
  /// counts too, as a turn that failed leaves it.
  bool rests(StillRuns besides, {bool held = false, bool failed = false}) =>
      switch (stand) {
        Running() || Interrupted() || Stopped() => settledWith(
          held: held ? 0 : this.held,
          failed: failed,
          besides: besides,
        ),
        _ => false,
      };

  /// Whether what Ruddr has for its agent by itself goes in now, as a routine's
  /// run or the words you saved in its page (S682, S408): it rests, a command it
  /// left running aside, which may never end. Never one paused, at its limit, or
  /// whose turn was cut short or stopped, until it goes on.
  bool get takesRuddrsOwn =>
      stand is Running && !holdsTheirs && rests(StillRuns.aCommand);

  /// Whether its live terminal rests, as [settled] reads it, with [held]
  /// messages held for it, and with [besides] what may still run
  /// ([StillRuns]): with [failed], hc's error too, as a turn that failed leaves
  /// it; with [typing], the typing of its next held message under way too, for
  /// what that message itself waits on (S791).
  bool settledWith({
    required int held,
    bool failed = false,
    StillRuns besides = StillRuns.untold,
    bool typing = false,
  }) {
    final live = liveTerminal;
    if (live == null) return false;
    final rested =
        live.status == AgentState.idle ||
        live.status == AgentState.done ||
        (failed && live.status == AgentState.error);
    final works = live.status == AgentState.working;
    return switch (besides) {
          StillRuns.nothing => rested && live.tasks.isEmpty,
          StillRuns.unheard =>
            rested &&
                (live.tasks.isEmpty ||
                    !(programOf(kind)?.commandsBringItBack ?? true)),
          StillRuns.untold => rested,
          StillRuns.shells => rested || (works && live.shells),
          StillRuns.aCommand =>
            rested || (works && live.shells) || _besideItsCommand,
        } &&
        !live.asks &&
        !liveAsks.any(
          (it) =>
              it.isTurn &&
              !(typing && it.what == Typing.held && it.phase == AskPhase.asked),
        ) &&
        !live.queued &&
        held == 0 &&
        !liveTurns.any((it) => it.typed);
  }

  /// Whether its turn is over, as its pause reads it (S685): hc's word
  /// rests, as [settledWith] reads it, its commands running or not; or hc
  /// calls it work still, but its transcript ended its newest turn
  /// (compaction.md, At rest), nothing typed since and no turn begun that
  /// hc told first: beside a command it left running, as hc has Codex's, or
  /// since its pause was pulled ([endedSince]), hc's word a moment behind.
  /// With neither, hc's work is a turn whose line isn't read yet.
  bool get turnOver =>
      settledWith(held: 0, failed: true, besides: StillRuns.aCommand) ||
      _overBesideWork;

  /// Whether its transcript ended its newest turn while hc calls it work
  /// still ([turnOver]).
  bool get _overBesideWork =>
      _besideItsCommand ||
      (_endedAtWork && openPause != null && endedSince(openPause!));

  /// Whether its transcript ended its newest turn with a command of its left
  /// running, which hc calls its work still.
  bool get _besideItsCommand => _endedAtWork && liveTerminal!.tasks.isNotEmpty;

  /// Whether hc calls it at work past its newest turn's end, as its transcript
  /// tells that, nothing typed since and no turn begun that hc told first.
  bool get _endedAtWork {
    final live = liveTerminal;
    return live != null &&
        live.status == AgentState.working &&
        live.endedAt != null &&
        !live.turnOpen &&
        !live.asks &&
        !live.queued &&
        !liveAsks.any((it) => it.isTurn) &&
        liveTurns.isEmpty;
  }

  /// Whether hc's work is still the end of a compaction whose line came
  /// (S685): Claude writes its summary after that line, and Codex ends the
  /// compaction's turn, so ending its terminal between the two would lose
  /// it. Until hc says it rests, its transcript ends a turn since that
  /// `/compact` went in, or a turn begins.
  bool get endsCompaction {
    final live = liveTerminal;
    if (live == null ||
        live.status != AgentState.working ||
        live.shells ||
        live.turnOpen ||
        liveTurns.isNotEmpty) {
      return false;
    }
    final done = compactions
        .where(
          (it) =>
              it.terminal == live.address &&
              it.phase == CompactionPhase.compacted,
        )
        .lastOrNull;
    if ((done?.typedIn, live.endedIn) case (final typed?, final ended?)) {
      return typed.isAfter(ended);
    }
    final (typed, ended) = (done?.typedAt, live.endedAt);
    return typed != null && (ended == null || ended.isBefore(typed));
  }

  /// Whether a `/compact` typed at its rest is under way (S708), with no
  /// turn open beside it: Pause now ends its terminal there, its context as
  /// it was.
  bool get compactsAtRest {
    final live = liveTerminal;
    return live != null &&
        !live.turnOpen &&
        compactions.any(
          (it) => it.open && it.wentIn && it.terminal == live.address,
        );
  }

  /// Whether hc says it rests while its transcript has its turn open still
  /// (S699's probe): Claude writes a turn's last message only once its Stop
  /// hooks ran, up to 1.5 s after hc says it's done, so ending its terminal
  /// between the two would lose that message. Never of an agent whose
  /// transcript may leave a turn with no end
  /// (AgentProgram.transcriptEndsEveryCall).
  bool get landing {
    final live = liveTerminal;
    return live != null &&
        (live.status == AgentState.idle || live.status == AgentState.done) &&
        live.turnOpen &&
        (programOf(kind)?.transcriptEndsEveryCall ?? false);
  }

  /// Whether its transcript ended a turn since [pause] was pulled (S685):
  /// the one it was pulled in, whatever began right after it. Its line
  /// tells, past where that was pulled (S674), or, with either in no place,
  /// its date.
  bool endedSince(PauseRec pause) {
    final live = liveTerminal;
    if ((live?.endedIn, pause.pulledIn) case (final ended?, final pulled?)) {
      return ended.isAfter(pulled);
    }
    final (ended, pulled) = (live?.endedAt, pause.at);
    return ended != null && pulled != null && !ended.isBefore(pulled);
  }

  /// Whether a message of yours keeps its agent up through [pause] (S685):
  /// one typed since it was pulled, until the turn that took it is over,
  /// or the one that began the turn under way, once the turn it was pulled
  /// in is over: of that one, whoever began it, its step alone goes on
  /// (S699).
  bool yoursSince(PauseRec pause) =>
      liveAsks.any((it) => it.isTurn && it.id > pause.id) ||
      (pause.turnOver &&
          (liveTerminal?.turnOpen ?? false) &&
          liveTerminal!.begunByYou);

  /// Whether its agent rests for [compaction]'s `/compact` (compaction.md,
  /// At rest): its turn ended, by its transcript or an interrupt, nothing
  /// typed since, no Allow? waiting, nothing queued or held for it but what
  /// waits behind it ([CompactionRec.ahead]), a turn's background shells
  /// running or not. A pause's reads its turn's end as the pause does
  /// ([turnOver]), and waits for none of what the pause holds back (S685).
  bool restsFor(CompactionRec compaction) {
    final pausing =
        compaction.asked(CompactionFor.pause) &&
        (openPause?.holdsTheirs ?? false);
    final waits = compaction.ahead
        ? 0
        : pausing || limitHolds
        ? heldYours
        : held;
    return settledWith(held: waits, besides: StillRuns.shells) ||
        (pausing && waits == 0 && _overBesideWork);
  }

  /// Whether it's archived.
  bool get archived => archivedAt != null;

  /// Whether it's at work (S211; chat-list/p2 A; the ruling on round 3),
  /// one rule, live and on a restart alike:
  ///
  /// 1. Its turn is read from its transcript alone. A turn starts at a
  ///    line that starts one: a message that goes in (yours, a mail, the
  ///    server's watch line or note) or a background job's completion
  ///    notice. It stays open until its own end is read: the turn's end
  ///    line, an interrupt, or a failure's line (`turnStartOf` and
  ///    `endsTurn`; [TerminalRec.begunAt] after [TerminalRec.endedAt]).
  /// 2. A launch or a move contributes no work of its own (L237): Starting,
  ///    Running, Compacting or Moving, at work requires an open turn on its
  ///    live terminal, as its transcript reads it. A launch is at work once
  ///    its transcript opens its first turn; a move that started at rest, a
  ///    version move, a restart or a switch, is never at work until its new
  ///    terminal's transcript opens one, and one that started mid-turn is
  ///    until that turn ends, with its old terminal at the latest. Blocked
  ///    reads as waiting on you.
  /// 3. Shells, running or not, never decide at work or rest. The row
  ///    shows them, with their command and time, and that's all.
  /// 4. A restart reads the transcript's last turn by rule 1: one that
  ///    started after its newest end is open, whatever shells still run
  ///    (the tail's read back, TailTurnBegan).
  bool get atWork => switch (stand) {
    Starting() || Running() || Compacting() || Moving() => _turnOpen,
    _ => false,
  };

  /// Whether its turn is open, as its machine alone tells it (S379, the
  /// coordinator's ruling): at work ([atWork]), and pausing while its pause
  /// waits for its turn's end ([PauseStep.turnEnd]) as long as that turn
  /// is open, as its transcript reads it, whatever hc says: a pause counts
  /// at rest, but the turn it waits on runs till its end is read, or till
  /// its terminal ends, once its pause's mark cuts it (S699). Not while that
  /// step waits on its team, its own turn ended, nor at its compaction or
  /// its mark; nor a turn that began since, of a command that reported
  /// back, which its pause doesn't wait on: only one of yours opens it
  /// again (S685; [PauseRec.turnOver]).
  bool get turnOpen => switch (stand) {
    Pausing(step: PauseStep.turnEnd) =>
      _turnOpen && (!openPause!.turnOver || yoursSince(openPause!)),
    Pausing(step: PauseStep.stop) =>
      _turnOpen && openPause!.cuts && !openPause!.turnOver,
    _ => atWork,
  };

  /// Whether its turn waits on you, on an Allow?, a question or a sign-in
  /// (L603; [TerminalRec.blockedOnYou]): it's neither at work ([atWork]) nor
  /// at rest. So after your answer it waits until hc says it works again.
  bool get waitsOnYou => liveTerminal?.blockedOnYou ?? false;

  /// Whether its live terminal's turn is open, as its transcript reads it
  /// ([atWork], rule 1), and not blocked on you.
  bool get _turnOpen => liveTerminal?.turnOpen ?? false;

  /// While its turn is open ([turnOpen]), when its agent went to work on
  /// it, as its machine knows it (S404; chat.md, *Its next step*, 4): the
  /// turn's start its transcript read ([TerminalRec.begunAt]), or its
  /// return from its latest wait on you ([TerminalRec.backAt]), the later.
  /// hc's word on its own never moves it, so a turn that hc reports idle
  /// before its transcript ends it, as a pause waits on, keeps its count.
  /// Null while no turn is open.
  DateTime? get turnSince {
    final live = liveTerminal;
    if (!turnOpen || live == null) return null;
    return switch ((live.begunAt, live.backAt)) {
      (final begun?, final back?) when back.isAfter(begun) => back,
      (final begun, _) => begun,
    };
  }

  /// When the newest turn on its latest terminal was over, as its
  /// transcript reads it (A480; [TerminalRec.endedAt]): at its end, at an
  /// interrupt of yours, or at a failure. Null while none was read there,
  /// as on a terminal it just came back on.
  DateTime? get turnOverAt => latestTerminal?.endedAt;

  /// Whether a turn of its ended since it stood as [before], as the chats' list
  /// tells it (S896; [turnOverAt]): a newer end on its live terminal, whatever
  /// still runs, and whatever hc calls it. hc's rest ends one by itself only
  /// where no transcript told a turn there: it may come before that turn's line,
  /// or be the word of the turn before it.
  bool endedTurnSince(AgentRecord before) {
    final now = liveTerminal;
    if (now == null) return false;
    final last = before.liveTerminal;
    final was = last?.id == now.id ? last : null;
    if (now.endedAt != null) {
      return now.endedAt != was?.endedAt || now.endedIn != was?.endedIn;
    }
    return now.begunAt == null && now.saysRest && !(was?.saysRest ?? false);
  }

  AgentRecord copyWith({
    DateTime? since,
    Cause? cause,
    AgentKind? kind,
    int? attempt,
    int? nextId,
    Object? pausedAt = _keep,
    Object? endedAt = _keep,
    Object? archivedAt = _keep,
    bool? deleted,
    Choices? choices,
    List<LaunchRec>? launches,
    List<TerminalRec>? terminals,
    List<TurnRec>? turns,
    List<AskRec>? asks,
    List<HeldBatch>? batches,
    List<CompactionRec>? compactions,
    List<MoveRec>? moves,
    List<PauseRec>? pauses,
    List<InterruptionRec>? interruptions,
    List<VersionRec>? versionMoves,
    bool? yoursFirst,
    Object? forYou = _keep,
  }) => AgentRecord(
    since: since ?? this.since,
    cause: cause ?? this.cause,
    kind: kind ?? this.kind,
    attempt: attempt ?? this.attempt,
    nextId: nextId ?? this.nextId,
    pausedAt: identical(pausedAt, _keep)
        ? this.pausedAt
        : pausedAt as DateTime?,
    endedAt: identical(endedAt, _keep) ? this.endedAt : endedAt as DateTime?,
    archivedAt: identical(archivedAt, _keep)
        ? this.archivedAt
        : archivedAt as DateTime?,
    deleted: deleted ?? this.deleted,
    choices: choices ?? this.choices,
    launches: launches ?? this.launches,
    terminals: terminals ?? this.terminals,
    turns: turns ?? this.turns,
    asks: asks ?? this.asks,
    batches: batches ?? this.batches,
    compactions: compactions ?? this.compactions,
    moves: moves ?? this.moves,
    pauses: pauses ?? this.pauses,
    interruptions: interruptions ?? this.interruptions,
    versionMoves: versionMoves ?? this.versionMoves,
    yoursFirst: yoursFirst ?? this.yoursFirst,
    forYou: identical(forYou, _keep) ? this.forYou : forYou as ForYou?,
    cameAtRest: cameAtRest,
  );

  /// Every record it holds, of every kind.
  List<AgentRec> get records => [
    ...launches,
    ...terminals,
    ...turns,
    ...asks,
    ...batches,
    ...compactions,
    ...moves,
    ...pauses,
    ...interruptions,
    ...versionMoves,
  ];

  /// What's stored of it: all but hc's word.
  Map<String, Object?> toJson() => {
    'since': since.toIso8601String(),
    'cause': cause.toJson(),
    'kind': kind.name,
    'attempt': attempt,
    'nextId': nextId,
    'pausedAt': ?pausedAt?.toIso8601String(),
    'endedAt': ?endedAt?.toIso8601String(),
    'archivedAt': ?archivedAt?.toIso8601String(),
    if (deleted) 'deleted': true,
    if (choices.toJson().isNotEmpty) 'choices': choices.toJson(),
    if (launches.isNotEmpty)
      'launches': [for (final it in launches) it.toJson()],
    if (terminals.isNotEmpty)
      'terminals': [for (final it in terminals) it.toJson()],
    if (turns.isNotEmpty) 'turns': [for (final it in turns) it.toJson()],
    if (asks.isNotEmpty) 'asks': [for (final it in asks) it.toJson()],
    if (batches.isNotEmpty) 'batches': [for (final it in batches) it.toJson()],
    if (compactions.isNotEmpty)
      'compactions': [for (final it in compactions) it.toJson()],
    if (moves.isNotEmpty) 'moves': [for (final it in moves) it.toJson()],
    if (pauses.isNotEmpty) 'pauses': [for (final it in pauses) it.toJson()],
    if (interruptions.isNotEmpty)
      'interruptions': [for (final it in interruptions) it.toJson()],
    if (versionMoves.isNotEmpty)
      'versionMoves': [for (final it in versionMoves) it.toJson()],
    if (yoursFirst) 'yoursFirst': true,
    'forYou': ?forYou?.toJson(),
    if (cameAtRest) 'cameAtRest': true,
  };

  /// The record [json] stored, as a restart restores it: its records and
  /// their deadlines as stored, hc's word unknown until hc tells it.
  ///
  /// Throws [UnknownName] for one that names a state, a phase, a step or the
  /// like that this version doesn't know, as a newer one may have written it
  /// (S888). A name that only tells something is passed over ([_told]).
  static AgentRecord fromJson(Map<String, Object?> json) {
    List<T> list<T>(String key, T Function(Map<String, Object?>) read) => [
      for (final it in (json[key] as List?) ?? const [])
        read((it! as Map).cast()),
    ];
    final asks = list('asks', AskRec.fromJson);
    return AgentRecord(
      since: DateTime.parse(json['since']! as String),
      cause: Cause.fromJson((json['cause']! as Map).cast()),
      kind: _known(AgentKind.values, json['kind']),
      attempt: json['attempt']! as int,
      nextId: json['nextId']! as int,
      pausedAt: _time(json['pausedAt']),
      endedAt: _time(json['endedAt']),
      archivedAt: _time(json['archivedAt']),
      deleted: json['deleted'] == true,
      choices: switch (json['choices']) {
        final Map<Object?, Object?> choices => Choices.fromJson(
          choices.cast(),
        ),
        _ => const Choices(),
      },
      launches: list('launches', LaunchRec.fromJson),
      terminals: list('terminals', TerminalRec.fromJson),
      turns: list('turns', (it) => TurnRec.fromJson(it, asks: asks)),
      asks: asks,
      batches: list('batches', HeldBatch.fromJson),
      compactions: list('compactions', CompactionRec.fromJson),
      moves: list('moves', MoveRec.fromJson),
      pauses: list('pauses', PauseRec.fromJson),
      interruptions: list('interruptions', InterruptionRec.fromJson),
      versionMoves: list('versionMoves', VersionRec.fromJson),
      yoursFirst: json['yoursFirst'] == true,
      forYou: switch (json['forYou']) {
        final Map<Object?, Object?> forYou => ForYou.fromJson(forYou.cast()),
        _ => null,
      },
      cameAtRest: json['cameAtRest'] == true,
    );
  }

  /// Everything it holds, hc's word too.
  Map<String, Object?> toFullJson() => {
    ...toJson(),
    if (terminals.isNotEmpty)
      'terminals': [for (final it in terminals) it.toFullJson()],
  };

  @override
  bool operator ==(Object other) =>
      other is AgentRecord &&
      jsonEncode(other.toFullJson()) == jsonEncode(toFullJson());

  @override
  int get hashCode => jsonEncode(toFullJson()).hashCode;

  @override
  String toString() => jsonEncode(toFullJson());
}

/// An event for you (S211): its kind, and its time, written once.
final class ForYou {
  const ForYou(this.kind, this.at);

  final ForYouKind kind;
  final DateTime at;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'at': at.toUtc().toIso8601String(),
  };

  static ForYou fromJson(Map<String, Object?> json) => ForYou(
    // Its time is what's read of it.
    _told(ForYouKind.values, json['kind']) ?? ForYouKind.answer,
    DateTime.parse(json['at']! as String),
  );

  @override
  bool operator ==(Object other) =>
      other is ForYou && other.kind == kind && other.at.isAtSameMomentAs(at);

  @override
  int get hashCode => Object.hash(kind, at.microsecondsSinceEpoch);

  @override
  String toString() => jsonEncode(toJson());
}

DateTime? _time(Object? value) => switch (value) {
  final String at => DateTime.parse(at),
  _ => null,
};

/// The state's fields on the wire (S156), as `ChatListRow` carries them:
/// each derived from the record in one place, [AgentMachine.wireOf].
/// hc's status, stop and Allow?s stay hc's, as they are; a chat's row
/// says its machine's stop ([AgentMachine.stopOf]; S213).
final class AgentWire {
  const AgentWire({
    required this.hadTerminal,
    this.pausedAt,
    this.pausing = false,
    this.compactingSince,
    this.resuming = false,
    this.inPauseAll = false,
    this.comingIn,
    this.archivedAt,
    this.interruption,
    this.pick,
    this.pickStep,
    this.startingSince,
  });

  final bool hadTerminal;
  final DateTime? pausedAt;
  final bool pausing;
  final DateTime? compactingSince;
  final bool resuming;
  final bool inPauseAll;
  final ComingIn? comingIn;
  final DateTime? archivedAt;
  final Interruption? interruption;
  final RunsOn? pick;
  final PickPhase? pickStep;
  final DateTime? startingSince;

  Map<String, Object?> toJson() => {
    'hadTerminal': hadTerminal,
    'pausedAt': pausedAt?.toIso8601String(),
    'pausing': pausing,
    'compactingSince': compactingSince?.toIso8601String(),
    'resuming': resuming,
    'inPauseAll': inPauseAll,
    'comingIn': comingIn?.name,
    'archivedAt': archivedAt?.toIso8601String(),
    'interruption': interruption?.toJson(),
    'pick': pick?.toJson(),
    'pickStep': pickStep?.name,
    'startingSince': startingSince?.toIso8601String(),
  };

  @override
  bool operator ==(Object other) =>
      other is AgentWire && jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;

  @override
  String toString() => jsonEncode(toJson());
}
