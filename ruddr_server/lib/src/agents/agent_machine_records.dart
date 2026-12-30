part of 'agent_machine.dart';

/// The records an agent's record is made of (S156 round 7, the agreed model
/// in `.fidelity/s156-wt/.fidelity/s156-model.md`, A1). Each has an id from
/// the agent's one counter, a phase, and a deadline where it waits. A report
/// finds its own record by its id and changes only that one; the rules
/// carry on from the records; the stand is worked out from them
/// ([AgentRecord.stand]). A closed record stays, with its facts, until a
/// newer one of its kind takes its place.
sealed class AgentRec {
  const AgentRec(this.id);

  final int id;

  /// Whether it's still open by its own phase.
  bool get open;

  Map<String, Object?> toJson();

  @override
  bool operator ==(Object other) =>
      other is AgentRec &&
      other.runtimeType == runtimeType &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;

  @override
  String toString() => '$runtimeType${jsonEncode(toJson())}';
}

// Launches.

/// A launch's phases: [notRun] for one Ruddr couldn't run itself, its
/// rules or its token's file not written, whose hc was asked nothing
/// (S385), apart from one hc [refused].
enum LaunchPhase {
  sent,
  lost,
  launched,
  joined,
  refused,
  notRun,
  ended,
  expired,
}

/// A launch: the record's first, a bring-in's, or a move's (A1).
final class LaunchRec extends AgentRec {
  const LaunchRec(
    super.id, {
    required this.attempt,
    this.kind = LaunchKind.first,
    this.first = false,
    this.comingIn,
    this.inLine = false,
    this.phase = LaunchPhase.sent,
    this.terminal,
    this.deadline,
    this.expiredSeq,
    this.over = false,
    this.session = false,
    this.at,
  });

  /// The attempt it launches, as `ruddr.attempt` labels its terminal.
  final int attempt;

  /// What it launches: a fresh start's terminal runs a new session.
  final LaunchKind kind;

  /// Whether it's the record's own first launch or bring-in: Starting.
  final bool first;

  /// A bring-in's wait where it runs, until its terminal comes.
  final ComingIn? comingIn;

  /// Whether that wait is for its turn to load (S944; LoadLine): its session
  /// is held back by nothing else, and nothing of it was launched yet.
  final bool inLine;
  final LaunchPhase phase;

  /// Its terminal, once hc answered.
  final String? terminal;

  /// Its wait: `NoTerminal` once lost, `NoStatus` from launched to joined,
  /// while hc tells nothing of it: none while its agent asks something.
  final Deadline? deadline;

  /// When `NoStatus` expired it, dated by the counter.
  final int? expiredSeq;

  /// Whether a newer attempt took over while it waited: its reports
  /// find nothing, its wait went.
  final bool over;

  /// Whether its terminal runs on the session the agent had, as the move
  /// that sent it knew: a fresh start's, and a first launch's, runs on its
  /// own once its agent names it.
  final bool session;

  /// Since when it starts (S677): from its launch, or, for a session that
  /// waited where it ran, from its terminal. Null before that, and for one a
  /// server before S677 launched, until a restart finds its terminal.
  final DateTime? at;

  /// Whether it waits for hc, or for its terminal's first report.
  bool get waits =>
      !over &&
      (phase == LaunchPhase.sent ||
          phase == LaunchPhase.lost ||
          phase == LaunchPhase.launched);

  @override
  bool get open => waits;

  LaunchRec copyWith({
    LaunchPhase? phase,
    Object? terminal = _keep,
    Object? comingIn = _keep,
    bool? inLine,
    Object? deadline = _keep,
    int? expiredSeq,
    bool? over,
    DateTime? at,
  }) => LaunchRec(
    id,
    attempt: attempt,
    kind: kind,
    first: first,
    comingIn: identical(comingIn, _keep)
        ? this.comingIn
        : comingIn as ComingIn?,
    inLine: inLine ?? this.inLine,
    phase: phase ?? this.phase,
    terminal: identical(terminal, _keep) ? this.terminal : terminal as String?,
    deadline: identical(deadline, _keep)
        ? this.deadline
        : deadline as Deadline?,
    expiredSeq: expiredSeq ?? this.expiredSeq,
    over: over ?? this.over,
    session: session,
    at: at ?? this.at,
  );

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'attempt': attempt,
    'kind': kind.name,
    if (first) 'first': true,
    'comingIn': ?comingIn?.name,
    if (inLine) 'inLine': true,
    'phase': phase.name,
    'terminal': ?terminal,
    'deadline': ?deadline?.toJson(),
    'expiredSeq': ?expiredSeq,
    if (over) 'over': true,
    if (session) 'session': true,
    'at': ?at?.toUtc().toIso8601String(),
  };

  static LaunchRec fromJson(Map<String, Object?> json) => LaunchRec(
    json['id']! as int,
    attempt: json['attempt']! as int,
    kind: _known(LaunchKind.values, json['kind']),
    first: json['first'] == true,
    comingIn: switch (json['comingIn']) {
      final String step => _known(ComingIn.values, step),
      _ => null,
    },
    inLine: json['inLine'] == true,
    phase: _known(LaunchPhase.values, json['phase']),
    terminal: json['terminal'] as String?,
    deadline: _deadline(json['deadline']),
    expiredSeq: json['expiredSeq'] as int?,
    over: json['over'] == true,
    session: json['session'] == true,
    at: _time(json['at']),
  );
}

// Terminals.

/// A terminal's phases: dropped once the agent ended it itself, its
/// reports no longer taken.
enum TerminalPhase { live, ended, lost, dropped }

/// What an agent waits on you to allow, an Allow?'s card or its own dialog
/// (S744), kept with its terminal ([TerminalRec.waitsFor]) for what a pause
/// that ends it tells: the [tool] and its [summary], as the card shows them,
/// both empty where nothing names them; the call's own [description], where
/// its hook gives one, which its transcript's line may show in place of its
/// command; its [id], its approval's; since when its record knows it, [at];
/// and whether you [denied] it.
final class WaitedFor {
  const WaitedFor(
    this.id, {
    this.tool = '',
    this.summary = '',
    this.description = '',
    this.denied = false,
    this.at,
  });

  final String id;
  final String tool;
  final String summary;
  final String description;
  final bool denied;
  final DateTime? at;

  WaitedFor since(DateTime at) => WaitedFor(
    id,
    tool: tool,
    summary: summary,
    description: description,
    denied: denied,
    at: at,
  );

  /// This one, denied by you.
  WaitedFor get asDenied => WaitedFor(
    id,
    tool: tool,
    summary: summary,
    description: description,
    denied: true,
    at: at,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    if (tool.isNotEmpty) 'tool': tool,
    if (summary.isNotEmpty) 'summary': summary,
    if (description.isNotEmpty) 'description': description,
    if (denied) 'denied': true,
    'at': ?at?.toUtc().toIso8601String(),
  };

  static WaitedFor? fromJson(Object? json) => switch (json) {
    {'id': final String id} => WaitedFor(
      id,
      tool: json['tool'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      description: json['description'] as String? ?? '',
      denied: json['denied'] == true,
      at: _time(json['at']),
    ),
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is WaitedFor &&
      other.id == id &&
      other.tool == tool &&
      other.summary == summary &&
      other.description == description &&
      other.denied == denied &&
      other.at == at;

  @override
  int get hashCode => Object.hash(id, tool, summary, description, denied, at);
}

/// What the end of an agent's terminal took of its work, which the agent is
/// told as it comes back (S683; startup.md, The agents after a restart):
/// [commands], those it left running past its turn, as
/// [TerminalRec.tasks] keeps each; its [turn], where a restart cut it while
/// a pause waited for its end; and whether its session held [crons], which
/// its resume brings back. [at] is when that terminal ended.
final class EndedWork {
  const EndedWork({
    this.commands = const {},
    this.turn = false,
    this.crons = false,
    this.paused = false,
    this.waited,
    this.at,
  });

  final Set<String> commands;
  final bool turn;
  final bool crons;

  /// Whether a pause ended it (S699), which its line says: yours, Pause
  /// all's or its coordinator's.
  final bool paused;

  /// What its turn waited on you to allow as a pause took it (S744), which
  /// its line names, so that it asks again.
  final WaitedFor? waited;
  final DateTime? at;

  Map<String, Object?> toJson() => {
    if (commands.isNotEmpty) 'commands': [...commands],
    if (turn) 'turn': true,
    if (crons) 'crons': true,
    if (paused) 'paused': true,
    'waited': ?waited?.toJson(),
    'at': ?at?.toUtc().toIso8601String(),
  };

  static EndedWork? fromJson(Object? json) => switch (json) {
    final Map<Object?, Object?> it => EndedWork(
      commands: {...?(it['commands'] as List?)?.cast<String>()},
      turn: it['turn'] == true,
      crons: it['crons'] == true,
      paused: it['paused'] == true,
      waited: WaitedFor.fromJson(it['waited']),
      at: _time(it['at']),
    ),
    _ => null,
  };
}

/// From where a session holds what a compaction would take
/// ([TerminalRec.holdsFrom]): its place by the record's counter, when, and
/// where among its terminal's lines, null for none known there.
typedef HoldsFrom = ({int seq, DateTime at, Place? place});

/// Where something stands among the lines of the transcripts a terminal's
/// agent was on (S674; [TranscriptPlace]): the [nth] of them, and the offset
/// there. A line stands where it starts; what Ruddr does, at the last byte
/// read by then. What comes first is told by it, never by a time: a clock
/// steps back, and a line may be dated before the one above it.
final class Place {
  const Place(this.nth, this.offset);

  /// Before every line.
  static const start = Place(0, -1);

  /// A line's at [offset] in a transcript from before its terminal, which
  /// stands before [start].
  const Place.before(int offset) : this(-1, offset);

  final int nth;
  final int offset;

  bool isAfter(Place other) =>
      nth > other.nth || (nth == other.nth && offset > other.offset);

  List<int> toJson() => [nth, offset];

  /// [json]'s; null for none, as in a record kept before S674, which holds
  /// times alone.
  static Place? fromJson(Object? json) => switch (json) {
    [final int nth, final int offset] => Place(nth, offset),
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is Place && other.nth == nth && other.offset == offset;

  @override
  int get hashCode => Object.hash(nth, offset);

  @override
  String toString() => '$nth:$offset';
}

/// A terminal the agent runs in (A1): what its reports tell of it. hc's word,
/// [status], [asks] and [shells], isn't stored: hc tells it again after a
/// restart.
final class TerminalRec extends AgentRec {
  const TerminalRec(
    super.id, {
    required this.address,
    this.label,
    this.phase = TerminalPhase.live,
    this.session = false,
    this.queued = false,
    this.tasks = const {},
    this.wakes = const {},
    this.crons = const {},
    this.createdAt,
    this.tasksRead = true,
    this.lossUnread = false,
    this.reports = 0,
    this.readies = 0,
    this.lastWorking = 0,
    this.lastReady = 0,
    this.errorSeq,
    this.errorAt,
    this.firstStatus = false,
    this.closedSeq,
    this.closedAt,
    this.status = AgentState.unknown,
    this.asks = false,
    this.shells = false,
    this.named = false,
    this.transcripts = const [],
    this.endedAt,
    this.endedIn,
    this.proven = const {},
    this.version,
    this.exitCode,
    this.ownEnd,
    this.endAsked = false,
    this.blockedAt,
    this.begunAt,
    this.begunIn,
    this.begunByYou = false,
    this.backAt,
    this.errorRead = false,
    this.blockLooked = false,
    this.inTurn = false,
    this.waitedOnYou = false,
    this.goalGoing = false,
    this.waitsFor,
    this.denied = const [],
    this.readTo,
    this.readToAt,
    this.resumedAt,
    this.cameInAt,
    this.awayFrom,
    this.owesLoop = false,
    this.owesGoal = false,
    this.goalStopped = false,
    this.windows,
    this.owesLine,
    this.holdsFrom,
    this.turnedBefore = false,
    this.loads = false,
    this.mute = false,
    this.blank = false,
  });

  final String address;

  /// From where its session holds what a compaction would take (S695;
  /// compaction.md, Each compactor), where no compaction of Ruddr's says it:
  /// a session Start fresh or a handover began holds nothing before its
  /// launch, and one its transcript shows compacted at rest, by your own
  /// `/compact` in it, nothing before that line. Its place by the record's
  /// counter, when, and its place among its transcripts' lines (S674), none
  /// in one kept from a terminal before or before S674. A resume keeps it
  /// while no turn came after it; null for none known.
  final HoldsFrom? holdsFrom;

  /// Whether its session had a turn between the record's latest compaction
  /// and this terminal, as its launch found it (S695;
  /// [AgentRecord.turnedSinceCompaction]): what began it stays with the
  /// terminal before. Or may have had one: a session that wasn't that
  /// terminal's, as the one Undo or a chat's first agent goes back to, or
  /// one that ran outside Ruddr till it was brought in.
  final bool turnedBefore;

  /// Whether its launch brings in a session no agent has had in here yet
  /// (S693; SPEC §8.5; [AgentRecord.bringsIn]): its agent is in once it has
  /// loaded that session, which hc's idle alone doesn't tell. False for any
  /// other, and for one a server before S693 launched.
  final bool loads;

  /// Whether its session had nothing in it as its launch found it (S770):
  /// a new one, or one no agent of it had a turn in since it began. False
  /// for any other, and for one a server before S770 launched, which knows
  /// nothing of it.
  final bool blank;

  /// The auto-compact windows its session compacts at (S596;
  /// docs/probes/s596-probe.md), for an agent whose session takes them
  /// from its settings as it starts and keeps them, but by its own command
  /// (AgentProgram.windowCommand): those its settings saved as its launch
  /// was told ([AgentWorld.windows]), and each its command set since, as
  /// its transcript told it ([WindowRead]). Null while none is known, as
  /// for a terminal whose launch a server before S596 saw.
  final CompactWindows? windows;

  /// What the terminals before it ended of its agent's work, which Ruddr's
  /// line tells it once it's ready here, ahead of what's held for it (S683;
  /// startup.md, The agents after a restart; [Typing.resumeNote]): a launch
  /// that resumes a session owes what the terminal before it had left
  /// running as it ended ([tasks]), whatever ended it, and what that one
  /// owed still. Owed until the line's own line proves it typed, so it's
  /// told once, through a pause or a restart before it too. Null for none.
  final EndedWork? owesLine;

  /// The transcripts its agent was on, by path, in the order it was, one it
  /// went back to again after the others: what orders a place in one with a
  /// place in another ([Place.nth]; S674).
  final List<String> transcripts;

  /// Whether it owes its session's loop at its own pace, set again with its
  /// words once its agent first rests here (S532; goals.md, A resume brings
  /// each back as it ran): Claude drops that loop on a resume, so a launch
  /// that resumes a session owes it when the terminal before it had a wake
  /// pending as it ended ([wakes]), or owed it still. Owed until its
  /// `/loop`'s own line proves it typed, or its agent set a wake of its own
  /// here, its loop back without it ([Typing.loop]); asked once here, and a
  /// `/loop` that didn't go in is owed by the next resume.
  final bool owesLoop;

  /// Whether it owes its session's goal its `/goal resume`, once its agent
  /// first rests here, if its goal stood active as the process before it
  /// ended (S541; goals.md, A resume brings each back as it ran): Grok
  /// pauses its active goal as its process ends, so a launch that resumes
  /// its session owes it (AgentProgram.endPausesGoal), its transcript
  /// telling whether that goal stood so as it's typed ([Typing.goal]). So
  /// does one after a pause of Ruddr's that stopped the turn of an agent whose
  /// goal was under way, which paused it (S534; [PauseRec.goalGoing]), as
  /// Codex's.
  /// Owed until its line proves it typed; asked once here, and one that
  /// didn't go in is owed by the next resume.
  final bool owesGoal;

  /// Whether a pause of Ruddr's, or a restart, stopped its session's goal while
  /// it was under way ([PauseRec.goalGoing], or between two turns,
  /// [goalGoing]), in the terminal before it, or in one before
  /// that whose goal still waits ([owesGoal]): nobody paused that goal, though
  /// its agent wrote the pause as yours, as Grok does (S787).
  final bool goalStopped;

  /// Where its launch found its session's transcript ending, before its
  /// agent wrote a line there (L274; TranscriptService.endOf): what a chat
  /// runs on is read from there on, its earlier lines naming what it ran on
  /// before this launch, and a stop before it is an earlier process's (S701;
  /// ChatList.ofEarlierRun). Null for a launch that began a session of its
  /// own ([AgentRecord.beganItsSession]), whose transcript is all its own.
  final ({String path, int offset})? resumedAt;

  /// Where its session's transcript ended as its chat brought it in (S737;
  /// SPEC §8.5): what an agent said up to there, it said before it was in,
  /// and is read. Kept from terminal to terminal, as a resume's own launch
  /// starts further on ([resumedAt]). Null for a chat that began here, and
  /// for one brought in by a server from before it.
  final ({String path, int offset})? cameInAt;

  /// Since when no agent of its chat's here had said a word as its launch
  /// resumed the session at [resumedAt] (S737): from the end of the terminal
  /// before it, or, one that said nothing either, of the one before that.
  /// What the session said from then to there, it said elsewhere, as in a
  /// terminal of yours that took it up. Null for its chat's first, and for
  /// one a server from before it launched.
  final DateTime? awayFrom;

  /// Whether [line] stands in the transcript its launch resumed, before it did
  /// ([resumedAt]): one of an earlier terminal's.
  bool isBeforeLaunch(TranscriptPlace line) => _isBefore(resumedAt, line);

  /// Its [transcripts], and those of [named], as its session's labels name
  /// them, that its agent moved to since, one it went back to again.
  List<String> listing(List<String> named) => transcripts.isEmpty
      ? named
      : [
          ...transcripts,
          ...named.sublist(named.lastIndexOf(transcripts.last) + 1),
        ];

  /// Whether a turn that ended at [end], its line at [place], ended outside
  /// Ruddr before this terminal: before its session came in ([cameInAt]), or
  /// while no agent of its chat's ran here ([awayFrom]).
  bool endedElsewhere(DateTime end, TranscriptPlace? place) =>
      _isBefore(cameInAt, place) ||
      _isBefore(resumedAt, place) && (awayFrom?.isBefore(end) ?? false);

  /// Whether [place] stands before [at], where its transcript ended once.
  static bool _isBefore(
    ({String path, int offset})? at,
    TranscriptPlace? place,
  ) =>
      at != null &&
      place != null &&
      place.path == at.path &&
      place.offset < at.offset;

  /// The [awayFrom] of the terminal that comes after it: its own end, or,
  /// with nothing said here on it, its own [awayFrom].
  DateTime? get awayFromNext {
    final silent = switch (endedAt) {
      final end? => endedElsewhere(end, placeAt(endedIn)),
      null => lastWorking == 0,
    };
    return silent ? awayFrom ?? closedAt : closedAt;
  }

  /// A turn's end its transcript, read at a start, marked after an open
  /// turn ask on it that none of the lines read proved (S296, R4;
  /// [AsksRead]), while it didn't rest: each such ask asked by then
  /// closes unproven once it rests as `/compact` takes it, hc saying idle
  /// or working beside its turn's shells, no Allow? waiting and its queue
  /// empty, by whichever word comes last. Null once it did, or for none.
  final Place? readTo;

  /// Its date, which tells an ask kept before S674, with no place.
  final DateTime? readToAt;

  /// Whether its turn was open ([turnOpen]) as hc's word and its transcript
  /// last told it, kept with its record (S233): a restart that finds it
  /// lost reads hc's word no more, and goes on with an agent whose turn it
  /// stopped.
  final bool inTurn;

  /// Whether it waited on you ([blockedOnYou]) as hc's word last told it,
  /// kept with its record as [inTurn] is (S233): a turn its transcript, read
  /// once a restart lost it, tells open stays yours to answer, never goes
  /// on by itself.
  final bool waitedOnYou;

  /// Whether its session's goal was under way ([AgentWorld.goalGoing]) as this
  /// server last read it, kept with its record as [inTurn] is (S787): between
  /// two of its turns too, its agent has work of its own ([leftRunning]). None
  /// that was met or given up, nor one you paused.
  final bool goalGoing;

  /// What it waits on you to allow, as hc last told it, kept with its record
  /// as [waitedOnYou] is (S744): a pause that takes it there has its resume
  /// say so ([EndedWork.waited]). Null for none, and once you allowed it.
  final WaitedFor? waitsFor;

  /// What you denied it since it last rested, oldest first (S744): a call its
  /// transcript may show running until its turn ends, as Antigravity writes no
  /// result of one denied, though it never ran.
  final List<WaitedFor> denied;

  /// Whether its transcript was read up to hc's error on it, and told no
  /// failure Ruddr resumes (S219; the coordinator's ruling a): only then is
  /// the error a stop, so a usage limit never reads as an error first.
  final bool errorRead;

  /// Whether its screen was looked at for its agent's limit question
  /// since hc said it's blocked on its own, and showed none (S219): only
  /// then is the block a stop, for an agent whose limit asks one; a limit's
  /// menu is the limit's, never a block.
  final bool blockLooked;

  /// The newest line of its transcript that starts a turn on it (S211;
  /// AgentRecord.atWork, rule 1), as it's dated and where it stands: its
  /// turn is open while that's after [endedIn], the newest end.
  final DateTime? begunAt;
  final Place? begunIn;

  /// Whether a message of yours started that turn, its line one of those
  /// since [endedAt] (S685; [TurnBegan.yours]): it keeps a pausing agent
  /// up, as you wrote it.
  final bool begunByYou;

  /// When its agent went back to work from its latest wait on you, as hc's
  /// word dated it (S404; chat.md, *Its next step*, 4; [returnsAt]), live
  /// or as hc told it again after a lost connection or a restart. Null for
  /// none since its launch. Its open turn counts from it or from [begunAt],
  /// the later ([AgentRecord.turnSince]); kept with its record, as no
  /// transcript tells a wait.
  final DateTime? backAt;

  /// The newest end or failure of a turn on it its transcript marked
  /// (S207), as it's dated and where it stands: an ask taken before it was
  /// taken into a turn that is over; a move onto a newer version found
  /// before it is due (S147).
  final DateTime? endedAt;
  final Place? endedIn;

  /// The lines of its transcript that took, queued or pulled an ask on it,
  /// by their ids, each with its place, a pull's its enqueue's (S207): a
  /// line proves once, so a start's read back, which reads them again,
  /// takes or pulls nothing with them. Only those a read back can reach
  /// are kept: none from before its oldest ask not taken yet. One a record
  /// kept before S674 has no place, and stands before every ask since.
  final Map<String, Place?> proven;

  /// Its process's exit code, once it ended, when hc told it (S147): what a
  /// move it ended before it was ready says of it.
  final int? exitCode;

  /// Whether its program ended it itself (S213): its process ended, as hc
  /// tells it, with no one ending it: not hc's kill or its removal, not an
  /// end the machine asked ([endAsked]), and not one while a pause or a
  /// move had it, which is theirs (§21, §8.6). Its exit with a code other
  /// than 0, or none, is then its stop ([AgentRecord.exitedItself]). Null
  /// for an end recorded before S213, which never said: hc's word on its
  /// finished terminal settles it at the next start, while hc lists it
  /// ([Recovered]).
  final bool? ownEnd;

  /// Whether the machine asked its end, as Stop does, or a pause that
  /// found no session (S213): the end that follows is theirs.
  final bool endAsked;

  /// While hc says it's blocked on what no Allow? answers, its own
  /// question, a sign-in or Codex's permission (S213): when that block
  /// began, as hc's word dated it when the record first heard it, else by
  /// the step's time. Each block its own stop, called by this date, kept
  /// through a restart while hc still says it: one the server before S213
  /// called from hc's own date keeps its call.
  final DateTime? blockedAt;

  /// The version of its program it runs (S147; [VersionRead]): the one
  /// installed as it launched, by its label, until its transcript names
  /// its own. Null while neither is known.
  final String? version;

  /// Its label, `ruddr.attempt`.
  final int? label;
  final TerminalPhase phase;

  /// Whether it has a session: its agent named one, or it runs on the one
  /// its agent had.
  final bool session;

  /// Whether its agent named its session (`ruddr.session`): what a pause
  /// waits for before its mark, as before (§21, Pause needs the session),
  /// a resume's too.
  final bool named;
  final bool queued;

  /// Its process's background tasks running, by id: those its transcript's
  /// latest read showed running, every one (S239; BackgroundRead). A
  /// record from before S239 kept those it ended apart, read and dropped.
  final Set<String> tasks;

  /// The ScheduleWakeup wakes its process holds that haven't come, by when
  /// each is due: those its transcript's latest read showed set, every one,
  /// as [tasks] are (S452; BackgroundRead). A resume doesn't bring them
  /// back.
  final Set<String> wakes;

  /// The crons its agent's session holds, by id, as its transcript's latest
  /// read showed them (S452; BackgroundRead): Claude's resume brings them
  /// back on its own.
  final Set<String> crons;

  /// When hc made it, as its reads of [tasks] and [wakes] took it (S452;
  /// BackgroundRead): what its process started is from then on. A read of
  /// its transcript once it was lost takes it from here, hc listing it no
  /// more after a restart. Null before its first read.
  final DateTime? createdAt;

  /// Whether this server has read its tasks (S239): a terminal it launched
  /// has, its process new; one a restart found has not until its first
  /// read, its stored [tasks] what a server before it last read, and no
  /// launch at its rest goes by them meanwhile.
  final bool tasksRead;

  /// Whether its end waits on a read of its transcript: the restart that
  /// lost it, to decide what goes on (S452; startup.md, The agents after a
  /// restart), from its loss, as the server pauses it, until that read
  /// tells whether its turn was open and what it left running, or, giving
  /// no answer, what its record last heard decides; and a pause that ended
  /// it, for what its resume tells its agent (S683; [owesLine]), as a
  /// command may report back as it ends. Stored, so one a server stopped
  /// before deciding is read at the next start.
  final bool lossUnread;

  /// How many status reports it gave, in order: [lastWorking] and
  /// [lastReady] are the latest working and ready ones among them.
  final int reports;

  /// Its ready count: each idle or done report adds one (A5).
  final int readies;
  final int lastWorking;
  final int lastReady;

  /// While hc says error: when that word came, dated by the counter.
  final int? errorSeq;

  /// While hc says error, when that error began, as [blockedAt] dates a
  /// block (S213): its stop's name and moment, kept through a restart.
  final DateTime? errorAt;

  /// Whether its agent is in: it reported a rest, work or an error, and its
  /// launch joined. A question before any of them is its start's
  /// ([asksFirst]), which isn't in yet (S677).
  final bool firstStatus;

  /// When it closed, dated by the counter, and by the clock, which its
  /// agent is told (S683; [EndedWork.at]).
  final int? closedSeq;
  final DateTime? closedAt;
  final AgentState status;
  final bool asks;

  /// Whether hc says its turn's background shells still run, as Claude's
  /// "2 shells still running" beside working (compaction-path/p1 A): its
  /// turn may have ended with them.
  final bool shells;

  /// Whether its agent will never tell its status there (S763;
  /// [AgentProgram.asksToTellStatus]): it asked its terminal, as it started,
  /// whether it takes one, and hc answered too late, as on a slow disk. Its
  /// session is in and its box stands, but nothing of its work, its rest or
  /// its asks ever comes, so it starts again ([_Rules._mute]).
  final bool mute;

  bool get live => phase == TerminalPhase.live;

  /// Whether its agent told it worked once it had given [reports] status
  /// reports, as many as it had as something was typed into it.
  bool workedSince(int reports) => lastWorking > reports;

  /// Whether its agent asks something as it starts, as its own question about
  /// its folder, or a sign-in (SPEC §8.3; S677): hc says it's blocked, and it
  /// hasn't been in yet.
  bool get asksFirst => live && !firstStatus && status == AgentState.blocked;

  /// Whether its agent's box may be read for what was typed into it (S853): its
  /// agent, as hc says, has no turn under way and asks you nothing. It's at
  /// rest; stopped on an error, its box there for what's typed next (S750); or
  /// at work beside its turn's background shells alone, as a server it left
  /// running (S752).
  bool get boxStands => live && boxStandsAt(status, asks: asks, shells: shells);

  /// [boxStands] of a live one whose word is [status], asking you something
  /// ([asks]) or with its turn's background [shells] still running.
  static bool boxStandsAt(
    AgentState status, {
    required bool asks,
    required bool shells,
  }) =>
      !asks &&
      switch (status) {
        AgentState.idle || AgentState.done || AgentState.error => true,
        AgentState.working => shells,
        _ => false,
      };

  /// Whether its agent has yet to give its first word ([firstStatus]; S899):
  /// nothing of yours, another agent's or the server's is typed into it before,
  /// as its words may stay in its box, their Enter lost, and hc doesn't always
  /// refuse them as still starting. It waits for its first ready (SPEC §8.3),
  /// whatever it asks as it starts ([asksFirst]) or loads ([loading]).
  bool get awaitsWord => live && !firstStatus;

  /// Whether its agent still loads the session it brings in ([loads]; S693):
  /// one that can't take the session shows an empty box of its own.
  bool get loading => live && loads && !firstStatus;

  /// Whether its program ended with the session it brings in never loaded
  /// (S693): the session is as it was, for a resume to bring in again.
  bool get endedLoading => loads && !firstStatus && (ownEnd ?? false);

  /// Whether it waits on you, as hc last told it (AgentRecord.atWork, rule
  /// 1): blocked, or with an ask of its open, as your Allow?.
  bool get blockedOnYou => status == AgentState.blocked || asks;

  /// Whether its turn is open, as its transcript reads it, and not blocked
  /// on you (AgentRecord.atWork, rule 1): one that started after its
  /// newest end, by their places, or, where a server before S674 kept
  /// either, with none, by their dates, as that server told it.
  bool get turnOpen {
    if (blockedOnYou) return false;
    final (begun, ended) = (begunAt, endedAt);
    return switch ((begunIn, endedIn)) {
      (final begun?, final ended?) => begun.isAfter(ended),
      _ => begun != null && (ended == null || begun.isAfter(ended)),
    };
  }

  /// Whether hc says its agent rests, waiting on nothing of yours.
  bool get saysRest =>
      !blockedOnYou && (status == AgentState.idle || status == AgentState.done);

  /// Whether hc's rest ended its newest turn (S732; [_Handle.restEnds]),
  /// where it began: its transcript's own end of one comes after that.
  bool get restEnded => switch ((begunIn, endedIn)) {
    (final begun?, final ended?) =>
      !begun.isAfter(ended) && !ended.isAfter(begun),
    _ => false,
  };

  /// The place of the newest of its transcript's lines it holds one of
  /// ([begunIn], [endedIn]); before every line for none.
  Place get newest => switch ((begunIn, endedIn)) {
    (final begun?, final ended?) => begun.isAfter(ended) ? begun : ended,
    (final one, final other) => one ?? other ?? Place.start,
  };

  /// [place] as a line of its transcripts is placed: for one before every
  /// line, where the transcript its launch resumed ended ([resumedAt]). Null
  /// for none, as in what a server before S674 kept.
  TranscriptPlace? placeAt(Place? place) {
    if (place == null) return null;
    if (!place.isAfter(Place.start)) {
      return switch (resumedAt) {
        (:final path, :final offset) => TranscriptPlace.readTo(path, offset),
        null => TranscriptPlace.start,
      };
    }
    return TranscriptPlace(transcripts[place.nth], place.offset);
  }

  /// Whether [line], one of its transcripts', stands past [place]; so does
  /// every line of one it moved to since, and every one for no place, as in
  /// what a server before S674 kept.
  bool isPast(Place? place, TranscriptPlace? line) {
    if (place == null || line == null) return true;
    final nth = transcripts.lastIndexOf(line.path);
    return nth < 0 || Place(nth, line.offset).isAfter(place);
  }

  /// Whether [end], where its transcript has a turn's end, is a newer one of
  /// its own (S852): past the newest its record heard ([endedIn]), and none
  /// from before its launch resumed its session ([resumedAt]).
  bool endsAnew(TranscriptPlace end) =>
      isPast(endedIn, end) && !_isBefore(resumedAt, end);

  /// Whether its agent left its own work running past its turn, as its
  /// record kept it once hc lost it (S452; startup.md, The agents after a
  /// restart): background tasks its transcript's latest read showed
  /// running ([tasks]), or wakes it set for itself that hadn't come
  /// ([wakes], [crons]), or work the terminal before it ended, which its
  /// line hadn't told it yet ([owesLine]; S683), or its goal under way
  /// ([goalGoing]; S787), with no wait on you ([waitedOnYou]). A restart that
  /// ends them resumes it, as it resumes a turn it cut short ([inTurn]), and
  /// one that has any isn't at rest, whoever asks.
  bool get leftRunning =>
      (tasks.isNotEmpty ||
          wakes.isNotEmpty ||
          crons.isNotEmpty ||
          owesLine != null ||
          goalGoing) &&
      !waitedOnYou;

  /// Whether a launch now would end its agent's own work for good (S239,
  /// S452): a background task its transcript's latest read showed running
  /// ([tasks]), or a wake it set with ScheduleWakeup that hadn't come
  /// ([wakes]), neither of which a resume brings back. Its crons come back
  /// with its session ([crons]). A launch at its rest waits for none.
  bool get holdsLaunch => tasks.isNotEmpty || wakes.isNotEmpty;

  /// When its agent goes back to work from a wait on you by hc's word
  /// [status], an ask of its open as [asks], dated [since] or else [now]
  /// (S404; chat.md, *Its next step*, 4): hc's word before it said it
  /// waited on you, as hc told it ([blockedOnYou]) or as its record kept
  /// it through a restart ([waitedOnYou]), and this one says it works, with
  /// no ask open. Null for any other word: idle after a wait, as a dialog
  /// dismissed, puts it to no work.
  DateTime? returnsAt(
    AgentState status, {
    required bool asks,
    required DateTime? since,
    required DateTime now,
  }) => (blockedOnYou || waitedOnYou) && status == AgentState.working && !asks
      ? (since ?? now)
      : null;

  @override
  bool get open => live;

  TerminalRec copyWith({
    TerminalPhase? phase,
    bool? session,
    bool? queued,
    Set<String>? tasks,
    Set<String>? wakes,
    Set<String>? crons,
    DateTime? createdAt,
    bool? tasksRead,
    bool? lossUnread,
    int? reports,
    int? readies,
    int? lastWorking,
    int? lastReady,
    Object? errorSeq = _keep,
    Object? errorAt = _keep,
    bool? firstStatus,
    int? closedSeq,
    DateTime? closedAt,
    AgentState? status,
    bool? asks,
    bool? shells,
    bool? named,
    List<String>? transcripts,
    DateTime? endedAt,
    Place? endedIn,
    Map<String, Place?>? proven,
    String? version,
    int? exitCode,
    bool? ownEnd,
    bool? endAsked,
    Object? blockedAt = _keep,
    DateTime? begunAt,
    Place? begunIn,
    bool? begunByYou,
    DateTime? backAt,
    bool? errorRead,
    bool? blockLooked,
    bool? inTurn,
    bool? waitedOnYou,
    bool? goalGoing,
    Object? waitsFor = _keep,
    List<WaitedFor>? denied,
    Object? readTo = _keep,
    DateTime? readToAt,
    ({String path, int offset})? resumedAt,
    ({String path, int offset})? cameInAt,
    bool? owesLoop,
    bool? owesGoal,
    CompactWindows? windows,
    Object? owesLine = _keep,
    HoldsFrom? holdsFrom,
    bool? mute,
  }) => TerminalRec(
    id,
    holdsFrom: holdsFrom ?? this.holdsFrom,
    turnedBefore: turnedBefore,
    loads: loads,
    mute: mute ?? this.mute,
    blank: blank,
    resumedAt: resumedAt ?? this.resumedAt,
    cameInAt: cameInAt ?? this.cameInAt,
    awayFrom: awayFrom,
    owesLoop: owesLoop ?? this.owesLoop,
    owesGoal: owesGoal ?? this.owesGoal,
    goalStopped: goalStopped,
    windows: windows ?? this.windows,
    owesLine: identical(owesLine, _keep)
        ? this.owesLine
        : owesLine as EndedWork?,
    inTurn: inTurn ?? this.inTurn,
    waitedOnYou: waitedOnYou ?? this.waitedOnYou,
    goalGoing: goalGoing ?? this.goalGoing,
    waitsFor: identical(waitsFor, _keep)
        ? this.waitsFor
        : waitsFor as WaitedFor?,
    denied: denied ?? this.denied,
    readTo: identical(readTo, _keep) ? this.readTo : readTo as Place?,
    readToAt: identical(readTo, _keep) ? this.readToAt : readToAt,
    errorRead: errorRead ?? this.errorRead,
    blockLooked: blockLooked ?? this.blockLooked,
    address: address,
    label: label,
    transcripts: transcripts ?? this.transcripts,
    begunAt: begunAt ?? this.begunAt,
    begunIn: begunIn ?? this.begunIn,
    backAt: backAt ?? this.backAt,
    endedAt: endedAt ?? this.endedAt,
    endedIn: endedIn ?? this.endedIn,
    proven: proven ?? this.proven,
    version: version ?? this.version,
    exitCode: exitCode ?? this.exitCode,
    ownEnd: ownEnd ?? this.ownEnd,
    endAsked: endAsked ?? this.endAsked,
    blockedAt: identical(blockedAt, _keep)
        ? this.blockedAt
        : blockedAt as DateTime?,
    session: session ?? this.session,
    named: named ?? this.named,
    queued: queued ?? this.queued,
    tasks: tasks ?? this.tasks,
    wakes: wakes ?? this.wakes,
    crons: crons ?? this.crons,
    createdAt: createdAt ?? this.createdAt,
    tasksRead: tasksRead ?? this.tasksRead,
    lossUnread: lossUnread ?? this.lossUnread,
    reports: reports ?? this.reports,
    readies: readies ?? this.readies,
    lastWorking: lastWorking ?? this.lastWorking,
    lastReady: lastReady ?? this.lastReady,
    errorSeq: identical(errorSeq, _keep) ? this.errorSeq : errorSeq as int?,
    errorAt: identical(errorAt, _keep) ? this.errorAt : errorAt as DateTime?,
    firstStatus: firstStatus ?? this.firstStatus,
    closedSeq: closedSeq ?? this.closedSeq,
    closedAt: closedAt ?? this.closedAt,
    status: status ?? this.status,
    asks: asks ?? this.asks,
    shells: shells ?? this.shells,
    begunByYou: begunByYou ?? this.begunByYou,
    phase: phase ?? this.phase,
  );

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'address': address,
    'label': ?label,
    'phase': phase.name,
    if (session) 'session': true,
    if (named) 'named': true,
    if (queued) 'queued': true,
    if (tasks.isNotEmpty) 'tasks': [...tasks],
    if (wakes.isNotEmpty) 'wakes': [...wakes],
    if (crons.isNotEmpty) 'crons': [...crons],
    'createdAt': ?createdAt?.toUtc().toIso8601String(),
    if (!tasksRead) 'tasksRead': false,
    if (lossUnread) 'lossUnread': true,
    if (reports != 0) 'reports': reports,
    if (readies != 0) 'readies': readies,
    if (lastWorking != 0) 'lastWorking': lastWorking,
    if (lastReady != 0) 'lastReady': lastReady,
    'errorSeq': ?errorSeq,
    'errorAt': ?errorAt?.toUtc().toIso8601String(),
    'blockedAt': ?blockedAt?.toUtc().toIso8601String(),
    if (errorRead) 'errorRead': true,
    if (blockLooked) 'blockLooked': true,
    if (firstStatus) 'firstStatus': true,
    'closedSeq': ?closedSeq,
    'closedAt': ?closedAt?.toUtc().toIso8601String(),
    if (transcripts.isNotEmpty) 'transcripts': transcripts,
    'begunAt': ?begunAt?.toUtc().toIso8601String(),
    'begunIn': ?begunIn?.toJson(),
    if (begunByYou) 'begunByYou': true,
    'backAt': ?backAt?.toUtc().toIso8601String(),
    'endedAt': ?endedAt?.toUtc().toIso8601String(),
    'endedIn': ?endedIn?.toJson(),
    if (proven.isNotEmpty)
      'proven': {
        for (final MapEntry(:key, :value) in proven.entries)
          key: value?.toJson(),
      },
    'version': ?version,
    'exitCode': ?exitCode,
    'ownEnd': ?ownEnd,
    if (endAsked) 'endAsked': true,
    if (inTurn) 'inTurn': true,
    if (waitedOnYou) 'waitedOnYou': true,
    if (goalGoing) 'goalGoing': true,
    'waitsFor': ?waitsFor?.toJson(),
    if (denied.isNotEmpty) 'denied': [for (final it in denied) it.toJson()],
    'readTo': ?readTo?.toJson(),
    'readToAt': ?readToAt?.toUtc().toIso8601String(),
    if (resumedAt case (:final path, :final offset))
      'resumedAt': {'path': path, 'offset': offset},
    if (cameInAt case (:final path, :final offset))
      'cameInAt': {'path': path, 'offset': offset},
    'awayFrom': ?awayFrom?.toUtc().toIso8601String(),
    if (owesLoop) 'owesLoop': true,
    if (owesGoal) 'owesGoal': true,
    if (goalStopped) 'goalStopped': true,
    'windows': ?windows?.toJson(),
    'owesLine': ?owesLine?.toJson(),
    if (holdsFrom case (:final seq, :final at, :final place))
      'holdsFrom': {
        'seq': seq,
        'at': at.toUtc().toIso8601String(),
        'place': ?place?.toJson(),
      },
    if (turnedBefore) 'turnedBefore': true,
    if (blank) 'blank': true,
    if (loads) 'loads': true,
    if (mute) 'mute': true,
  };

  /// With hc's word too.
  Map<String, Object?> toFullJson() => {
    ...toJson(),
    'status': status.name,
    if (asks) 'asks': true,
    if (shells) 'shells': true,
  };

  static TerminalRec fromJson(Map<String, Object?> json) => TerminalRec(
    json['id']! as int,
    address: json['address']! as String,
    label: json['label'] as int?,
    phase: _known(TerminalPhase.values, json['phase']),
    session: json['session'] == true,
    named: json['named'] == true,
    queued: json['queued'] == true,
    tasks: {...?(json['tasks'] as List?)?.cast<String>()},
    wakes: {...?(json['wakes'] as List?)?.cast<String>()},
    crons: {...?(json['crons'] as List?)?.cast<String>()},
    createdAt: _time(json['createdAt']),
    tasksRead: json['tasksRead'] != false,
    lossUnread: json['lossUnread'] == true,
    reports: json['reports'] as int? ?? 0,
    readies: json['readies'] as int? ?? 0,
    lastWorking: json['lastWorking'] as int? ?? 0,
    lastReady: json['lastReady'] as int? ?? 0,
    errorSeq: json['errorSeq'] as int?,
    errorAt: _time(json['errorAt']),
    blockedAt: _time(json['blockedAt']),
    errorRead: json['errorRead'] == true,
    blockLooked: json['blockLooked'] == true,
    inTurn: json['inTurn'] == true,
    waitedOnYou: json['waitedOnYou'] == true,
    goalGoing: json['goalGoing'] == true,
    waitsFor: WaitedFor.fromJson(json['waitsFor']),
    denied: [
      for (final it in json['denied'] as List? ?? const [])
        ?WaitedFor.fromJson(it),
    ],
    firstStatus: json['firstStatus'] == true,
    closedSeq: json['closedSeq'] as int?,
    closedAt: _time(json['closedAt']),
    transcripts: [...?(json['transcripts'] as List?)?.cast<String>()],
    begunAt: _time(json['begunAt']),
    begunIn: Place.fromJson(json['begunIn']),
    begunByYou: json['begunByYou'] == true,
    backAt: _time(json['backAt']),
    endedAt: _time(json['endedAt']),
    endedIn: Place.fromJson(json['endedIn']),
    proven: {
      for (final MapEntry(:key, :value)
          in ((json['proven'] as Map?) ?? const {}).entries)
        key as String: Place.fromJson(value),
    },
    version: json['version'] as String?,
    exitCode: json['exitCode'] as int?,
    ownEnd: json['ownEnd'] as bool?,
    endAsked: json['endAsked'] == true,
    // One kept before S674 is a time alone, which tells of the asks kept
    // with it: those asked since have their place past it.
    readTo:
        Place.fromJson(json['readTo']) ??
        (json['readTo'] == null ? null : Place.start),
    readToAt: _time(
      json['readToAt'] ??
          switch (json['readTo']) {
            final String at => at,
            _ => null,
          },
    ),
    resumedAt: switch (json['resumedAt']) {
      {'path': final String path, 'offset': final int offset} => (
        path: path,
        offset: offset,
      ),
      _ => null,
    },
    cameInAt: switch (json['cameInAt']) {
      {'path': final String path, 'offset': final int offset} => (
        path: path,
        offset: offset,
      ),
      _ => null,
    },
    awayFrom: _time(json['awayFrom']),
    owesLoop: json['owesLoop'] == true,
    owesGoal: json['owesGoal'] == true,
    goalStopped: json['goalStopped'] == true,
    windows: CompactWindows.fromJson(json['windows']),
    owesLine: EndedWork.fromJson(json['owesLine']),
    holdsFrom: switch (json['holdsFrom']) {
      {'seq': final int seq, 'at': final String at} => (
        seq: seq,
        at: DateTime.parse(at),
        place: Place.fromJson((json['holdsFrom'] as Map)['place']),
      ),
      _ => null,
    },
    turnedBefore: json['turnedBefore'] == true,
    blank: json['blank'] == true,
    loads: json['loads'] == true,
    mute: json['mute'] == true,
  );
}

// Auto-compact windows.

/// The auto-compact windows, in tokens, an agent's session compacts at, by
/// the model it runs on (S596): each model's own by its id, its `auto` as
/// the tokens it stands for there, and [other] for any other, as Claude's
/// settings save them. A running session takes them as its settings save
/// them as it starts, a model it switches to included, and keeps them, but
/// by its own command (docs/probes/s596-probe.md).
final class CompactWindows {
  const CompactWindows(this.models, {this.other});

  /// Each model's own, by its id.
  final Map<String, int> models;

  /// Any other model's, as the settings save one for every model; null
  /// for the agent's own default, whose tokens hang on the model, or where
  /// it isn't known, as for a session whose launch no server since S596
  /// saw, whose command told one model's alone.
  final int? other;

  /// [model]'s, by its id: its own, else [other]; null for the agent's own
  /// default, or where neither is known.
  int? of(String? model) => models[model] ?? other;

  /// These with [model]'s set to [tokens], as its command set it; with no
  /// model, [other].
  CompactWindows withWindow(String? model, int tokens) => model == null
      ? CompactWindows(models, other: tokens)
      : CompactWindows({...models, model: tokens}, other: other);

  Map<String, Object?> toJson() => {
    'models': {...models},
    'other': ?other,
  };

  static CompactWindows? fromJson(Object? json) => switch (json) {
    {'models': final Map<Object?, Object?> models} &&
        final Map<Object?, Object?> windows =>
      CompactWindows(
        {
          for (final MapEntry(:key, :value) in models.entries)
            if (key is String && value is int) key: value,
        },
        other: windows['other'] as int?,
      ),
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is CompactWindows &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;

  @override
  String toString() => 'CompactWindows${jsonEncode(toJson())}';
}

// Turns.

enum TurnPhase { working, ended, failed, lost }

/// A turn on a terminal (A1): begun by a turn ask's typing, a typing that
/// came another way, or hc going to work; closed by its end or failure, or
/// with its terminal.
final class TurnRec extends AgentRec {
  const TurnRec(
    super.id, {
    required this.terminal,
    this.phase = TurnPhase.working,
    this.typed = true,
    this.ask,
    this.begunIn,
    this.at,
  });

  final String terminal;
  final TurnPhase phase;

  /// Whether a typing began it: it holds Resting off until it ends. One hc
  /// began doesn't.
  final bool typed;

  /// The turn ask whose typing began it; null for one another typing, hc
  /// or its transcript began. An end is its own once it's that ask's
  /// ([_Reports._endsTurnOf]; S674).
  final int? ask;

  /// Where its transcript's line that began it stands, as a background
  /// task's notice's: an end before it is an earlier turn's (S168). Null
  /// for one no line told.
  final Place? begunIn;

  /// The date a server before S674 gave one its transcript's line began, in
  /// that line's place, which it didn't keep; null for any other.
  final DateTime? at;

  @override
  bool get open => phase == TurnPhase.working;

  TurnRec copyWith({TurnPhase? phase}) => TurnRec(
    id,
    terminal: terminal,
    phase: phase ?? this.phase,
    typed: typed,
    ask: ask,
    begunIn: begunIn,
    at: at,
  );

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'terminal': terminal,
    'phase': phase.name,
    if (!typed) 'typed': false,
    'ask': ?ask,
    'begunIn': ?begunIn?.toJson(),
    'at': ?at?.toUtc().toIso8601String(),
  };

  /// A turn as stored: one kept before S674 names its ask by the time both
  /// were asked at alone, one of [asks], or keeps its line's date.
  static TurnRec fromJson(
    Map<String, Object?> json, {
    List<AskRec> asks = const [],
  }) {
    final at = _time(json['at']);
    final ask =
        json['ask'] as int? ??
        (at == null ? null : asks.where((it) => it.at == at).firstOrNull?.id);
    return TurnRec(
      json['id']! as int,
      terminal: json['terminal']! as String,
      phase: _known(TurnPhase.values, json['phase']),
      typed: json['typed'] != false,
      ask: ask,
      begunIn: Place.fromJson(json['begunIn']),
      at: ask == null ? at : null,
    );
  }
}

// Asks.

/// An ask's phases: open while asked or typed; closed once answered,
/// refused, lost with its terminal, or, a turn ask, superseded by a later
/// one of its lane proven taken, pulled back out of Claude's queue before
/// the agent took it (S207), or unproven: a start read its transcript at
/// rest after it, with no line of it (S296, R4).
enum AskPhase {
  asked,
  typed,
  answered,
  refused,
  lost,
  superseded,
  pulled,
  unproven,
}

/// The words of an ask that's another agent's or Ruddr's own, kept with it from
/// before hc types them until its line shows (S853), as nothing else keeps
/// them: yours stand with their send, a held one's in its row. A restart finds
/// them here, so its look at the agent tells whether they went in, and types
/// again what didn't. So are yours sent with no id, as no send of theirs keeps
/// them.
final class Said {
  const Said(
    this.text, {
    this.caller,
    this.yours = false,
    this.chips = const [],
  });

  final String text;

  /// The terminal or the chat that sent it; null for Ruddr's own, and yours.
  final String? caller;

  /// Whether they're yours, and your picks where they stand in them (S757).
  final bool yours;
  final List<MessageChip> chips;

  Map<String, Object?> toJson() => {
    'text': text,
    'caller': ?caller,
    if (yours) 'yours': true,
    if (chips.isNotEmpty) 'chips': [for (final chip in chips) chip.toJson()],
  };

  static Said? fromJson(Object? json) => switch (json) {
    {'text': final String text} && final Map<Object?, Object?> said => Said(
      text,
      caller: said['caller'] as String?,
      yours: said['yours'] == true,
      chips: [
        for (final chip in (said['chips'] as List?) ?? const <Object?>[])
          MessageChip.fromJson((chip! as Map).cast<String, dynamic>()),
      ],
    ),
    _ => null,
  };
}

/// A typing asked of the lane (A1), by its id: asked, typed once the lane
/// told it went in, closed by its final report or with its terminal. A turn
/// ask closes once its own turn is proven over (S207, [AgentMachine]'s
/// rule): its transcript's evidence, [form], [waiting], [queuedAt] and
/// [takenAt], is kept with it.
final class AskRec extends AgentRec {
  const AskRec(
    super.id, {
    required this.what,
    required this.terminal,
    this.attempt,
    this.pick,
    this.superseded = false,
    this.batch,
    this.phase = AskPhase.asked,
    this.at,
    this.from,
    this.ended = false,
    this.form,
    this.waiting = false,
    this.queuedAt,
    this.queuedIn,
    this.takenAt,
    this.takenIn,
    this.send,
    this.line,
    this.window,
    this.readies,
    this.reportsAt,
    this.midTurnAt,
    this.unsure = false,
    this.said,
    this.gives,
    this.held,
    this.awaits = false,
  });

  final Typing what;
  final String terminal;

  /// The auto-compact window a window typing asked for (S596;
  /// [Typing.window]): the model it's for, by its id, and its tokens, as
  /// the settings saved them then. Typed once for each: a later rest types
  /// none for the same, unless hc refused it.
  final ({String? model, int tokens})? window;

  /// Its terminal's ready count as a window typing was asked (S596): one
  /// hc refused, or that found its agent no longer at rest as it went in,
  /// goes again only after a later ready.
  final int? readies;

  /// How many status reports its terminal had given as it was asked: a
  /// working one since tells its agent worked after it was typed (S750;
  /// [TerminalRec.workedSince]). Null for one kept before S750.
  final int? reportsAt;

  /// The [AgentRecord.midTurnAt] as it was asked (S750): its own line comes
  /// before the end of the turn under way then. Null for one asked at rest.
  final Place? midTurnAt;

  /// Whether hc's answer to it was lost, or can't tell (S752; [LaneAnswered]):
  /// only its own line proves it went in.
  final bool unsure;

  /// Its words, where no send of yours keeps them, while no line shows it took
  /// them (S853).
  final Said? said;

  /// What counts as given once it went in, as who typed it wrote it: the notes
  /// and lines a chat's agent was owed (S853; AgentService.typeFor). Kept before
  /// hc types them, so where a server was killed before it marked them given, the
  /// next one does as it starts, and types none twice. It stays as the ask closes,
  /// until they're marked ([AgentWorld.marked]).
  final String? gives;

  /// The held message it types, by its row's id (S857), as its [Sending] named
  /// it: that row goes as its line shows it went in ([WentIn]).
  final int? held;

  /// The id the app sent its message with (S307), as its [Sending] named
  /// it: its own line proves that send typed ([SendTyped]).
  final String? send;

  /// The item of the line that took it (S207), its own ([Took]).
  final String? line;

  /// A turn ask's text as its transcript's line reads, digested, as the
  /// lane was given it (S207): what its line is known by. None for one
  /// asked before S207, which only a later ask's take closes.
  final String? form;

  /// Whether its transcript shows it waiting in Claude's own queue (S207):
  /// not taken, and never superseded while it waits.
  final bool waiting;

  /// When its enqueue put it in Claude's own queue, as its transcript dates
  /// it (S220), and where that line stands: a turn begun after it began
  /// with it gone.
  final DateTime? queuedAt;
  final Place? queuedIn;

  /// When its transcript shows the agent took it into a turn (S207), at a
  /// prompt's start or into the turn under way, and where that line stands.
  final DateTime? takenAt;
  final Place? takenIn;

  /// When it was asked, as the lane takes it.
  final DateTime? at;

  /// Where it was asked: past each line read by then, none of which can be
  /// its own (S674). Null for one kept before S674, which any line no other
  /// ask spent may prove.
  final Place? from;

  /// Whether its transcript marked a turn's end after it was asked, before
  /// hc's answer came: the turn it began ended first, and its answer opens
  /// none (S168; today's "a turn's end after anything the server typed").
  final bool ended;

  /// The attempt a try's note or a pick answers, as `TypeFailed` names it.
  final int? attempt;

  /// A pick's choice, as its failure puts it back.
  final RunsOn? pick;

  /// Whether a newer choice came while a pick's ask was open.
  final bool superseded;

  /// The held batch a held typing types.
  final int? batch;
  final AskPhase phase;

  /// Whether it begins a turn: a message, the held ones, the try's note,
  /// a loop set again (S532), a goal resumed (S541).
  bool get isTurn =>
      what == Typing.message ||
      what == Typing.held ||
      what == Typing.resumeNote ||
      what == Typing.loop ||
      what == Typing.goal;

  @override
  bool get open => phase == AskPhase.asked || phase == AskPhase.typed;

  /// Whether it's a held typing hc hasn't been asked for yet (S938): its [form]
  /// is stored before hc is ([Sending]). One a server left so as it stopped
  /// never went in.
  bool get unhanded =>
      what == Typing.held && phase == AskPhase.asked && form == null;

  /// Whether it's a held typing hc refused (S938): its words went nowhere. One
  /// left in its agent's box reads as refused too, but [awaits] its line, as you
  /// may press Enter there.
  bool get refusedHeld =>
      what == Typing.held && phase == AskPhase.refused && !awaits;

  /// Whether it closed with no line of it, which may still come (S857): it went
  /// in, its line late, as on a slow disk (S752), or was left in its box, where
  /// you may press Enter in its terminal (S335; [AskPhase.refused]).
  final bool awaits;

  /// Whether it closed with no line of it told yet (S857): it [awaits] it, or its
  /// terminal ended, and one written as it did still shows that it went in.
  bool get unread =>
      awaits ||
      phase == AskPhase.lost &&
          isMessage &&
          form != null &&
          queuedAt == null &&
          takenAt == null;

  /// Whether it types a message, sent straight or held.
  bool get isMessage => what == Typing.message || what == Typing.held;

  /// It, giving [what] once it went in ([gives]); as it is with none.
  AskRec giving(String? what) => what == null
      ? this
      : AskRec(
          id,
          what: this.what,
          terminal: terminal,
          phase: phase,
          at: at,
          from: from,
          form: form,
          reportsAt: reportsAt,
          midTurnAt: midTurnAt,
          said: said,
          gives: what,
          held: held,
        );

  AskRec copyWith({
    AskPhase? phase,
    bool? superseded,
    bool? ended,
    String? form,
    bool? waiting,
    DateTime? queuedAt,
    Place? queuedIn,
    DateTime? takenAt,
    Place? takenIn,
    String? send,
    String? line,
    bool? unsure,
    Said? said,
    int? held,
    bool? awaits,
    bool unqueued = false,
    bool marked = false,
    bool owed = false,
  }) => AskRec(
    id,
    what: what,
    terminal: terminal,
    attempt: attempt,
    pick: pick,
    superseded: superseded ?? this.superseded,
    batch: batch,
    phase: phase ?? this.phase,
    at: at,
    from: from,
    ended: ended ?? this.ended,
    form: form ?? this.form,
    waiting: !unqueued && (waiting ?? this.waiting),
    queuedAt: unqueued ? null : queuedAt ?? this.queuedAt,
    queuedIn: unqueued ? null : queuedIn ?? this.queuedIn,
    takenAt: takenAt ?? this.takenAt,
    takenIn: takenIn ?? this.takenIn,
    send: send ?? this.send,
    line: line ?? this.line,
    window: window,
    readies: readies,
    reportsAt: reportsAt,
    midTurnAt: midTurnAt,
    unsure: unsure ?? this.unsure,
    // Its line shows them from there, or nothing waits for it any more.
    said:
        (takenAt ?? this.takenAt) == null &&
            switch (phase ?? this.phase) {
              AskPhase.asked || AskPhase.typed => true,
              _ => false,
            }
        ? said ?? this.said
        : null,
    // hc refused it: nothing of it went in, and it's owed still.
    gives: marked || owed || phase == AskPhase.refused ? null : gives,
    held: held ?? this.held,
    awaits: awaits ?? this.awaits,
  );

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'what': what.name,
    'terminal': terminal,
    'attempt': ?attempt,
    'pick': ?pick?.toJson(),
    if (superseded) 'superseded': true,
    'batch': ?batch,
    'phase': phase.name,
    'at': ?at?.toUtc().toIso8601String(),
    'from': ?from?.toJson(),
    if (ended) 'ended': true,
    'form': ?form,
    if (waiting) 'waiting': true,
    'queuedAt': ?queuedAt?.toUtc().toIso8601String(),
    'queuedIn': ?queuedIn?.toJson(),
    'takenAt': ?takenAt?.toUtc().toIso8601String(),
    'takenIn': ?takenIn?.toJson(),
    'send': ?send,
    'line': ?line,
    if (window case (:final model, :final tokens))
      'window': {'model': ?model, 'tokens': tokens},
    'readies': ?readies,
    'reportsAt': ?reportsAt,
    'midTurnAt': ?midTurnAt?.toJson(),
    if (unsure) 'unsure': true,
    'said': ?said?.toJson(),
    'held': ?held,
    if (awaits) 'awaits': true,
    'gives': ?gives,
  };

  static AskRec fromJson(Map<String, Object?> json) => AskRec(
    json['id']! as int,
    what: _known(Typing.values, json['what']),
    terminal: json['terminal']! as String,
    attempt: json['attempt'] as int?,
    pick: _runsOn(json['pick']),
    superseded: json['superseded'] == true,
    batch: json['batch'] as int?,
    phase: _known(AskPhase.values, json['phase']),
    at: _time(json['at']),
    from: Place.fromJson(json['from']),
    ended: json['ended'] == true,
    form: json['form'] as String?,
    waiting: json['waiting'] == true,
    queuedAt: _time(json['queuedAt']),
    queuedIn: Place.fromJson(json['queuedIn']),
    takenAt: _time(json['takenAt']),
    takenIn: Place.fromJson(json['takenIn']),
    send: json['send'] as String?,
    line: json['line'] as String?,
    window: switch (json['window']) {
      {'tokens': final int tokens} && final Map<Object?, Object?> window => (
        model: window['model'] as String?,
        tokens: tokens,
      ),
      _ => null,
    },
    readies: json['readies'] as int?,
    reportsAt: json['reportsAt'] as int?,
    midTurnAt: Place.fromJson(json['midTurnAt']),
    unsure: json['unsure'] == true,
    said: Said.fromJson(json['said']),
    held: json['held'] as int?,
    awaits: json['awaits'] == true,
    gives: json['gives'] as String?,
  );
}

// Held batches.

enum BatchPhase { collecting, asked, waiting, gone }

/// Messages held for the agent (A1, A5): the first held while none collects
/// opens it, later ones join it until it's typed. Refused, it waits for the
/// ready count after the one it was refused at, or, refused as its agent
/// waited on you, for your answer ([blocked]); `HeldGone(batch)` closes it.
final class HeldBatch extends AgentRec {
  const HeldBatch(
    super.id, {
    this.messages = 1,
    this.asItStands = 0,
    this.yours = true,
    this.phase = BatchPhase.collecting,
    this.ask,
    this.waitsOn,
    this.waitsAfter = 0,
    this.askedAt = 0,
    this.blocked = false,
  });

  final int messages;

  /// How many of its messages begin no work ([YourMessage.asItStands]; S782):
  /// the rest are work, which waits for what Ruddr has for its agent.
  final int asItStands;

  /// Whether its messages are yours, which a pausing agent still takes
  /// (S685): any other's wait until it's back, and so does one of yours
  /// that waits for a member its @ named as it's pulled to pause. One
  /// stored before S685 doesn't say, and reads as yours.
  final bool yours;
  final BatchPhase phase;

  /// The held typing that types it, while one does.
  final int? ask;

  /// Refused: the terminal, and its ready count, it was refused at.
  final String? waitsOn;
  final int waitsAfter;

  /// How many of its terminal's status reports had come as its last typing
  /// was asked ([TerminalRec.reports]).
  final int askedAt;

  /// Refused as its agent waited on you (S755), by hc's word, which may
  /// reach its record after the refusal does.
  final bool blocked;

  /// Whether, collecting or refused before, it goes in on [live] now, which
  /// doesn't wait on you: at its next ready, or, once it was refused as its
  /// agent waited on you, from the first report since its typing was asked.
  bool goesInto(TerminalRec live) => switch (phase) {
    BatchPhase.collecting => true,
    BatchPhase.waiting =>
      live.address != waitsOn ||
          live.readies > waitsAfter ||
          (blocked && live.reports > askedAt),
    _ => false,
  };

  /// It, its typing on [terminal], ready [readies] times by now, refused:
  /// it waits ([goesInto]).
  HeldBatch refusedOn(
    String terminal, {
    required int readies,
    required bool blocked,
  }) => copyWith(
    phase: BatchPhase.waiting,
    ask: null,
    waitsOn: terminal,
    waitsAfter: readies,
    blocked: blocked,
  );

  @override
  bool get open => phase != BatchPhase.gone;

  HeldBatch copyWith({
    int? messages,
    int? asItStands,
    BatchPhase? phase,
    Object? ask = _keep,
    Object? waitsOn = _keep,
    int? waitsAfter,
    int? askedAt,
    bool? blocked,
  }) => HeldBatch(
    id,
    messages: messages ?? this.messages,
    asItStands: asItStands ?? this.asItStands,
    yours: yours,
    phase: phase ?? this.phase,
    ask: identical(ask, _keep) ? this.ask : ask as int?,
    waitsOn: identical(waitsOn, _keep) ? this.waitsOn : waitsOn as String?,
    waitsAfter: waitsAfter ?? this.waitsAfter,
    askedAt: askedAt ?? this.askedAt,
    blocked: blocked ?? this.blocked,
  );

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'messages': messages,
    if (asItStands != 0) 'asItStands': asItStands,
    if (!yours) 'yours': false,
    'phase': phase.name,
    'ask': ?ask,
    'waitsOn': ?waitsOn,
    if (waitsAfter != 0) 'waitsAfter': waitsAfter,
    if (askedAt != 0) 'askedAt': askedAt,
    if (blocked) 'blocked': true,
  };

  static HeldBatch fromJson(Map<String, Object?> json) => HeldBatch(
    json['id']! as int,
    messages: json['messages']! as int,
    asItStands: json['asItStands'] as int? ?? 0,
    yours: json['yours'] != false,
    phase: _known(BatchPhase.values, json['phase']),
    ask: json['ask'] as int?,
    waitsOn: json['waitsOn'] as String?,
    waitsAfter: json['waitsAfter'] as int? ?? 0,
    askedAt: json['askedAt'] as int? ?? 0,
    blocked: json['blocked'] == true,
  );
}

// Compactions.

/// Where a compaction stands (A1): [owed] until its moment, [asked] with
/// its `/compact`, [typed] once the lane told it went in; closed by its
/// proof ([compacted]), its refusal or its agent's end ([refused]), a
/// role's or the idle rule's that had no moment ([skipped]), or no proof
/// within its limit ([notSeen]: compaction-path/p2 A).
enum CompactionPhase {
  owed,
  asked,
  typed,
  compacted,
  refused,
  skipped,
  notSeen,
}

/// Who asked a compaction (compaction.md, Each compactor): you (Compact
/// now), the idle rule, a Codex role, a pause, its coordinator ([member],
/// by its name, with its focus, what comes for it once its `/compact` is
/// typed held behind it: S165, rollback/p1 A, S296), a unit before it's
/// handed, or a pick before its commands.
enum CompactionFor { you, idle, role, pause, member, unit, pick, resume }

/// One ask a compaction answers, as asked: its [cause], its [focus], and,
/// for a unit's, the [unit] it's for. Nothing renames it.
final class CompactionAsk {
  const CompactionAsk(this.cause, {this.focus = '', this.unit});

  final CompactionFor cause;

  /// What its coordinator asked it to carry on from; empty for none.
  final String focus;

  /// The unit it compacts for, as `S163`; null for any other ask.
  final String? unit;

  Map<String, Object?> toJson() => {
    'cause': cause.name,
    if (focus.isNotEmpty) 'focus': focus,
    'unit': ?unit,
  };

  static CompactionAsk fromJson(Map<String, Object?> json) => CompactionAsk(
    _known(CompactionFor.values, json['cause']),
    focus: json['focus'] as String? ?? '',
    unit: json['unit'] as String?,
  );

  @override
  bool operator ==(Object other) =>
      other is CompactionAsk &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// A compaction (A1, compaction.md): every ask that came while it was open
/// joined it, its first's cause its line's, and one `/compact` answers
/// them all. Owed until its moment, asked with its `/compact`, typed once
/// the lane told it went in; closed by its proof, its refusal, a skip, or
/// no proof within its limit.
final class CompactionRec extends AgentRec {
  const CompactionRec(
    super.id, {
    required this.attempt,
    required this.asks,
    this.phase = CompactionPhase.owed,
    this.terminal,
    this.ask,
    this.typedAt,
    this.typedIn,
    this.reportsAt = 0,
    this.deadline,
    this.owedAt,
    this.typedFoci = 0,
    this.waitsAfter = 0,
    this.handed = false,
    this.back = false,
    this.tells,
  });

  final int attempt;

  /// A resume's (S708): the move that brought its agent back, whose line,
  /// "Continue where you stopped." or what its pause ended, goes in once this
  /// one is over, ahead of what's held behind it. Null for one that owes
  /// none.
  final MoveKind? tells;

  /// Each ask it answers, the first first: never empty.
  final List<CompactionAsk> asks;

  final CompactionPhase phase;

  /// Whether its `/compact` was handed to hc, past its second look
  /// ([Handed]): only from there can its context's drop be its proof, and
  /// its limit count.
  final bool handed;

  /// Whether a pause or a relaunch met it before its `/compact` went in
  /// (compaction-path/p4 A): it waits through them, its [terminal] the
  /// next one to join, and goes in first once the agent is back, what was
  /// held behind it waiting for its end ([holds]).
  final bool back;

  /// Owed again once hc refused its `/compact`: it goes in after this many
  /// readies of its terminal, or once hc is back (S168, as before).
  final int waitsAfter;

  /// How many of [foci] its `/compact` took as its instructions: Claude's
  /// takes them, Codex's none. The rest go in as a note once it compacted.
  final int typedFoci;

  /// The terminal it compacts: null for a role's owed by its launch, or
  /// one kept through a pause or a relaunch ([back]).
  final String? terminal;

  /// Its `/compact`'s ask.
  final int? ask;

  /// When its `/compact` went in, and where: a compaction's line from before
  /// it is an earlier one's (S674).
  final DateTime? typedAt;
  final Place? typedIn;

  /// Its terminal's report count when its `/compact` went in: the agent
  /// worked on it once a working report came after.
  final int reportsAt;

  /// A role's `RoleCompactSkipped` while it's owed, and a resume's once hc
  /// refused it; once handed, its limit
  /// (`CompactionLate`).
  final Deadline? deadline;

  /// A role's: since when its launch owes it (S133's `compactsForRole`).
  final DateTime? owedAt;

  /// Its first ask's cause: its line's.
  CompactionFor get cause => asks.first.cause;

  /// The unit its first ask compacts for, its line's; null for another.
  String? get unit => asks.first.unit;

  /// Its first ask's focus, its line's; empty for none.
  String get focus => asks.first.focus;

  /// What its asks asked it to carry on from, each's, in order (S165).
  List<String> get foci => [
    for (final it in asks)
      if (it.focus.isNotEmpty) it.focus,
  ];

  /// Whether an ask of [cause] joined it, the first's or a later one's.
  bool asked(CompactionFor cause) => asks.any((it) => it.cause == cause);

  /// Whether what comes for its agent waits behind it until it ends: its
  /// resume did (S708), as what brought it back goes in after, let go once
  /// it can't go in, its subscription out of room or hc refusing it; its
  /// role asked it (S133), which its skip ends within
  /// [AgentMachine.roleCompactWithin] while it's owed, or its coordinator
  /// did (S165) and its `/compact` went to hc ([wentIn]; S296, R2), which
  /// its proof or its limit ends within [AgentMachine.notSeenWithin] of
  /// that handoff, or went ahead of what was held behind it, a pause or a
  /// relaunch having met it ([back]; compaction-path/p4 A). Its
  /// coordinator's holds nothing before: owed, waiting for its agent's
  /// rest, or asked and still in the lane, as behind a pull of its queue,
  /// what comes meanwhile goes in, and it goes in after.
  bool get holds =>
      asked(CompactionFor.role) ||
      asked(CompactionFor.resume) ||
      (asked(CompactionFor.member) &&
          (wentIn || back) &&
          (phase == CompactionPhase.asked || phase == CompactionPhase.typed));

  /// Whether it's to go in first as its agent is back, what comes for it
  /// waiting: a resume's (S708), or one a pause or a relaunch met ([back]).
  bool get goesFirst => back || asked(CompactionFor.resume);

  /// Whether it goes in ahead of what's held for its agent: it holds it, a
  /// pause or a relaunch met it ([back]), or a pick asked it, whose
  /// commands go in before what you sent meanwhile (S85).
  bool get ahead => holds || back || asked(CompactionFor.pick);

  /// Whether its `/compact` went to hc: handed to it, or answered by it. One
  /// the lane holds yet, as behind a pull of its queue, has not: no work is
  /// its own, and nothing proves it.
  bool get wentIn => handed || phase == CompactionPhase.typed;

  @override
  bool get open =>
      phase == CompactionPhase.owed ||
      phase == CompactionPhase.asked ||
      phase == CompactionPhase.typed;

  CompactionRec copyWith({
    int? attempt,
    List<CompactionAsk>? asks,
    CompactionPhase? phase,
    Object? terminal = _keep,
    int? ask,
    DateTime? typedAt,
    Place? typedIn,
    int? reportsAt,
    Object? deadline = _keep,
    int? typedFoci,
    int? waitsAfter,
    bool? handed,
    bool? back,
    Object? tells = _keep,
  }) => CompactionRec(
    id,
    attempt: attempt ?? this.attempt,
    asks: asks ?? this.asks,
    typedFoci: typedFoci ?? this.typedFoci,
    waitsAfter: waitsAfter ?? this.waitsAfter,
    handed: handed ?? this.handed,
    back: back ?? this.back,
    tells: identical(tells, _keep) ? this.tells : tells as MoveKind?,
    phase: phase ?? this.phase,
    terminal: identical(terminal, _keep) ? this.terminal : terminal as String?,
    ask: ask ?? this.ask,
    typedAt: typedAt ?? this.typedAt,
    typedIn: typedIn ?? this.typedIn,
    reportsAt: reportsAt ?? this.reportsAt,
    deadline: identical(deadline, _keep)
        ? this.deadline
        : deadline as Deadline?,
    owedAt: owedAt,
  );

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'attempt': attempt,
    'asks': [for (final it in asks) it.toJson()],
    'phase': phase.name,
    'terminal': ?terminal,
    'ask': ?ask,
    'typedAt': ?typedAt?.toIso8601String(),
    'typedIn': ?typedIn?.toJson(),
    if (reportsAt != 0) 'reportsAt': reportsAt,
    'deadline': ?deadline?.toJson(),
    'owedAt': ?owedAt?.toUtc().toIso8601String(),
    if (typedFoci != 0) 'typedFoci': typedFoci,
    if (waitsAfter != 0) 'waitsAfter': waitsAfter,
    if (handed) 'handed': true,
    if (back) 'back': true,
    'tells': ?tells?.name,
  };

  /// A compaction as stored: one before S190 named one cause and its
  /// coordinator's foci, each focus an ask of its coordinator's after its
  /// first, as it reads the same.
  static CompactionRec fromJson(Map<String, Object?> json) {
    final asks = switch (json['asks']) {
      final List<Object?> asks => [
        for (final it in asks)
          CompactionAsk.fromJson((it! as Map<Object?, Object?>).cast()),
      ],
      _ => _asksBefore(json),
    };
    return CompactionRec(
      json['id']! as int,
      attempt: json['attempt']! as int,
      asks: asks,
      phase: _known(CompactionPhase.values, json['phase']),
      terminal: json['terminal'] as String?,
      ask: json['ask'] as int?,
      typedAt: _time(json['typedAt']),
      typedIn: Place.fromJson(json['typedIn']),
      reportsAt: json['reportsAt'] as int? ?? 0,
      deadline: _deadline(json['deadline']),
      owedAt: _time(json['owedAt']),
      typedFoci: json['typedFoci'] as int? ?? 0,
      waitsAfter: json['waitsAfter'] as int? ?? 0,
      handed: json['handed'] == true,
      back: json['back'] == true,
      tells: switch (json['tells']) {
        final String kind => _known(MoveKind.values, kind),
        _ => null,
      },
    );
  }

  /// The asks of a compaction stored before S190: its one cause, which
  /// took its first focus when it was its coordinator's, then each other
  /// focus as its coordinator's.
  static List<CompactionAsk> _asksBefore(Map<String, Object?> json) {
    final cause = _known(CompactionFor.values, json['cause']);
    final foci = [...?(json['foci'] as List<Object?>?)?.cast<String>()];
    if (cause == CompactionFor.member && foci.isNotEmpty) {
      return [for (final focus in foci) CompactionAsk(cause, focus: focus)];
    }
    return [
      CompactionAsk(cause),
      for (final focus in foci)
        CompactionAsk(CompactionFor.member, focus: focus),
    ];
  }
}

// Moves.

enum MovePhase { open, done, failed, over }

/// A move (A1): its steps carried on by its launch's and its asks'
/// records; [from] where its refusal sends it back.
final class MoveRec extends AgentRec {
  const MoveRec(
    super.id, {
    required this.attempt,
    required this.kind,
    required this.from,
    required this.step,
    this.lost = false,
    this.letGo = false,
    this.pick,
    this.role,
    this.phase = MovePhase.open,
    this.stops,
    this.took,
    this.unmarked = false,
    this.next,
    this.left,
    this.leftOn,
    this.heldBy,
    this.awaitsFirst = false,
    this.noteAsk,
    this.anew = false,
    this.asItRan = false,
    this.mutes = 0,
  });

  final int attempt;
  final MoveKind kind;
  final AgentStand from;
  final MoveStep step;

  /// A handover's (S650): the agent it moves to, as it was picked, and the
  /// one it leaves, which a failure takes it back to.
  final NextChoice? next;
  final AgentKind? left;

  /// What the agent it leaves had, for a failure to put back (S738): the
  /// record of the terminal it ran in last, by its id, kept while
  /// [awaitsFirst]; and the interruption that held it, as a usage limit's.
  /// Null for none.
  final int? leftOn;
  final InterruptionRec? heldBy;

  /// Whether a handover's next agent waits for its first message (S738;
  /// [AgentRecord.stillMoving]): from the move's opening, its agent in or
  /// not, until that message is typed or the move fails.
  final bool awaitsFirst;

  /// The ask that typed the move's note by itself, ahead of a command of yours
  /// (S791), by its id; null for none. Ruddr's own, it's no first message, and
  /// neither is what went in before it.
  final int? noteAsk;

  /// Whether its launch begins a session of its own, though its chat has one
  /// to go back to: the one a mute agent it starts again named and took
  /// nothing in, which that agent keeps nothing of (S763;
  /// [AgentRecord.beganNothing]); or an Undo's, whose Start fresh left none
  /// with anything in it (S770; [UndoFresh.anew]).
  final bool anew;

  /// Whether its launch brings the agent back as it ran, on the model its
  /// session has though its tab's latest moved, for a `/compact`, which
  /// begins no work (S785).
  final bool asItRan;

  /// How many of its agent's starts were mute ([TerminalRec.mute]), each run
  /// again (S763).
  final int mutes;

  /// What its launch is: a Start fresh's a new session, and a handover's its
  /// next agent's, or a resume of the one its mute agent was on where there
  /// is one to resume: it took a turn all the same, or the chat had it
  /// (S763).
  LaunchKind get launchKind => switch (kind) {
    MoveKind.fresh ||
    MoveKind.handover when mutes > 0 && !anew => LaunchKind.resume,
    MoveKind.fresh => LaunchKind.fresh,
    MoveKind.undo => LaunchKind.undo,
    MoveKind.handover => LaunchKind.handover,
    _ => LaunchKind.resume,
  };

  /// Whether its stop waits for its mark, nothing ended yet: a Start fresh
  /// on a running agent, as the old path writes it before its idle moment
  /// (S167; the migration's `freshing`, `hcAddress`).
  final bool unmarked;

  /// Whether its terminal went with hc while it joined: it waits for a
  /// resume's replay.
  final bool lost;

  /// Whether Resume all, or a restart, had let go of the pause it leaves
  /// ([PauseRec.letGo]; S761), which goes as its new terminal reports.
  final bool letGo;
  final RunsOn? pick;
  final RoleChoice? role;
  final MovePhase phase;

  /// The terminal it ends at its stopping step.
  final String? stops;

  /// The latest terminal whose end it took, by its record's id: it was
  /// open, stopping that terminal or joining on it, as the terminal closed.
  final int? took;

  @override
  bool get open => phase == MovePhase.open;

  MoveRec copyWith({
    MoveStep? step,
    bool? lost,
    Object? pick = _keep,
    Object? role = _keep,
    MovePhase? phase,
    int? took,
    NextChoice? next,
    bool? awaitsFirst,
    int? noteAsk,
    String? stops,
    bool? anew,
    int? mutes,
  }) => MoveRec(
    id,
    attempt: attempt,
    kind: kind,
    from: from,
    step: step ?? this.step,
    lost: lost ?? this.lost,
    letGo: letGo,
    pick: identical(pick, _keep) ? this.pick : pick as RunsOn?,
    role: identical(role, _keep) ? this.role : role as RoleChoice?,
    phase: phase ?? this.phase,
    stops: stops ?? this.stops,
    took: took ?? this.took,
    unmarked: unmarked,
    next: next ?? this.next,
    left: left,
    leftOn: leftOn,
    heldBy: heldBy,
    awaitsFirst: awaitsFirst ?? this.awaitsFirst,
    noteAsk: noteAsk ?? this.noteAsk,
    anew: anew ?? this.anew,
    asItRan: asItRan,
    mutes: mutes ?? this.mutes,
  );

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'attempt': attempt,
    'kind': kind.name,
    'from': from.toJson(),
    'step': step.name,
    'next': ?next?.toJson(),
    'left': ?left?.name,
    'leftOn': ?leftOn,
    'heldBy': ?heldBy?.toJson(),
    if (kind == MoveKind.handover) 'awaitsFirst': awaitsFirst,
    'noteAsk': ?noteAsk,
    if (anew) 'anew': true,
    if (asItRan) 'asItRan': true,
    if (mutes > 0) 'mutes': mutes,
    if (lost) 'lost': true,
    'pick': ?pick?.toJson(),
    if (role != null) 'role': {'role': role!.role},
    'phase': phase.name,
    'stops': ?stops,
    'took': ?took,
    if (unmarked) 'unmarked': true,
    if (letGo) 'letGo': true,
  };

  static MoveRec fromJson(Map<String, Object?> json) => MoveRec(
    json['id']! as int,
    attempt: json['attempt']! as int,
    kind: _known(MoveKind.values, json['kind']),
    from: AgentStand.fromJson((json['from']! as Map).cast()),
    step: _known(MoveStep.values, json['step']),
    lost: json['lost'] == true,
    letGo: json['letGo'] == true,
    pick: _runsOn(json['pick']),
    role: _role(json['role']),
    phase: _known(MovePhase.values, json['phase']),
    stops: json['stops'] as String?,
    took: json['took'] as int?,
    unmarked: json['unmarked'] == true,
    next: NextChoice.fromJson(json['next']),
    left: switch (json['left']) {
      final String left => _known(AgentKind.values, left),
      _ => null,
    },
    leftOn: json['leftOn'] as int?,
    heldBy: switch (json['heldBy']) {
      final Map<Object?, Object?> held => InterruptionRec.fromJson(held.cast()),
      _ => null,
    },
    // One under way as a server before S738 stored it waits for it too.
    awaitsFirst: switch (json['awaitsFirst']) {
      final bool awaits => awaits,
      _ =>
        json['kind'] == MoveKind.handover.name &&
            json['phase'] == MovePhase.open.name,
    },
    noteAsk: json['noteAsk'] as int?,
    anew: json['anew'] == true,
    asItRan: json['asItRan'] == true,
    mutes: json['mutes'] as int? ?? 0,
  );
}

// Pauses.

/// A pause's phases: done is Paused; ended, it ended its agent for want
/// of a session.
enum PausePhase { open, done, cancelled, ended }

/// A pause (A1): its turn's end, its check, its compaction, its stop; once
/// done, Paused for its cause until a Resume that succeeds takes its place.
final class PauseRec extends AgentRec {
  const PauseRec(
    super.id, {
    required this.attempt,
    required this.cause,
    required this.goal,
    this.step = PauseStep.turnEnd,
    this.compacts,
    this.compaction,
    this.compacted = false,
    this.phase = PausePhase.open,
    this.deadline,
    this.took,
    this.letGo = false,
    this.rests = false,
    this.hurriedAt,
    this.at,
    this.pulledIn,
    this.turnOver = false,
    this.cuts = false,
    this.onItsWay = false,
    this.thenAll = false,
    this.by,
    this.asksStep = false,
    this.stepOver = false,
    this.tookTry = false,
    this.compactsFirst = false,
    this.cut = false,
    this.cutting = false,
    this.cutLate = false,
    this.given,
    this.cutAt,
    this.cutIn,
    this.cutCalls = const {},
    this.goalGoing = false,
  });

  final int attempt;
  final PauseCause cause;
  final PauseGoal goal;
  final PauseStep step;

  /// Pause now's: its terminal's report count at its latest interruption.
  /// A turn that starts after it is interrupted too before its mark, as
  /// before (§21). Null for a pause that waits for its turn's end.
  final int? hurriedAt;

  /// When it was pulled (S685), and where among the lines of its terminal's
  /// transcripts (S674): a turn's end past there is its turn's
  /// ([turnOver]). Null for one from before S685, or before S674.
  final DateTime? at;
  final Place? pulledIn;

  /// Whether the turn it was pulled in is over (S685), at once with none
  /// open: from then on no turn keeps its agent up but one of yours
  /// ([AgentRecord.yoursSince]), so its step only goes forward.
  final bool turnOver;

  /// Whether its mark cut its agent's turn, at its step's end or its minute
  /// (S699), or one that began since, of a command that reported back or a
  /// message that was in its agent already (S685): its resume tells its
  /// agent so, and it goes on there. Taken back as that turn turns out to have
  /// ended by itself ([cutByItsEnd]).
  final bool cuts;

  /// Whether Pause all was pulled with its agent on its way (S696), its
  /// launch not answered yet, its terminal not heard of, or the one before
  /// it still ending: it stops as it's up, nothing typed into it, and what
  /// it was on its way for waits for its resume. Any pause's so, which met
  /// its agent before its first message went in
  /// ([AgentRecord.waitsToBegin]).
  final bool onItsWay;

  /// Whether Pause all was pulled while a rename's pause was under way
  /// (S696): it's Pause all's as it's done, so the rename brings none back.
  final bool thenAll;

  /// When its agent stops at the latest (S699; handbrake/p1 A), a minute
  /// after its pull: until then the step it's on goes on to its end, and
  /// whatever it's still at is cut there. One deadline for the pull, every
  /// agent it stops given the same. Null for one that waits for its turn's
  /// end however long, as a rename's or an archive's.
  final DateTime? by;

  /// Whether its server was asked when the step its agent was on as it was
  /// pulled is over ([CheckPauseStep]; S699), and answered it is
  /// ([PauseStepOver]): it stops there, before the next one.
  final bool asksStep;
  final bool stepOver;

  /// Whether it took an interruption of its agent's (S699), one that waited
  /// for its limit's reset or for its connection: its turn was cut short, so
  /// it goes on from there as it's back, as one its pause cut does.
  final bool tookTry;

  /// Whether Pause all was pulled with Compact large contexts first (S708;
  /// handbrake/p2 C): its agent, over the threshold, finishes its step as
  /// every other, compacts, then stops, with no limit but Pause now's
  /// ([hurriedAt]). Kept until its agent is back, as its sheet tells it.
  final bool compactsFirst;

  /// Whether it stopped its agent's turn to compact it (S708), at its step's
  /// end or its minute: that turn goes on once its agent is back, whose line
  /// says so, with the [cutCalls] it was at. [cutting] until its server
  /// answers ([CutTurn]), at its terminal's report count [cutAt]: a turn that
  /// starts after it is stopped too, by hc's word or by its transcript's
  /// past [cutIn], where it was asked. [cutLate] once as long as its pull
  /// [given] it is over again before that turn could be stopped: its server
  /// stops it where it is by then, a command it runs too, if it can.
  final bool cut;
  final bool cutting;
  final bool cutLate;
  final Duration? given;
  final int? cutAt;
  final Place? cutIn;
  final Set<String> cutCalls;

  /// Whether its goal was under way as this pause stopped its turn, which
  /// paused the goal (S534; [AgentWorld.goalGoing]): its resume puts it back
  /// going, as its session ran ([TerminalRec.owesGoal]).
  final bool goalGoing;

  /// Whether what comes for its agent from any other than you waits until
  /// it's back (S685), as for a paused one: from its pull on. Not the
  /// weekly pause's, which nobody pulled: a turn calls it off.
  bool get holdsTheirs =>
      cause != PauseCause.weekly || goal == PauseGoal.archived;

  /// Whether Resume all let go of it as it was pulled (S161, as before):
  /// a Pause all's that holds its chat no longer, resumed in its turn.
  final bool letGo;

  /// Whether what it ended was at rest, with nothing under way to come back
  /// to (S783; startup.md, The agents after a restart): a restart's, once
  /// what its terminal ended was read, or Pause all's, once Resume all let
  /// go of it. Nothing starts its agent but work that comes for it
  /// ([AgentRecord.asleep]).
  final bool rests;

  /// Its check's answer, `PauseCompacts`, while its step asks it.
  final bool? compacts;

  /// Its own compaction's id.
  final int? compaction;

  /// Whether its compaction ran: at its turn's end, it marks.
  final bool compacted;
  final PausePhase phase;

  /// `NoSession` while it has none.
  final Deadline? deadline;

  /// The latest terminal whose end it took, by its record's id: it was
  /// open as the terminal closed.
  final int? took;

  bool get marked => step == PauseStep.stop;

  /// Whether its terminal's end alone cut the turn it [cuts], as far as it
  /// knew at its mark (S852): its agent may have ended that one by itself
  /// meanwhile, as its transcript tells, which takes it back
  /// ([TurnEnded.byItself], [TranscriptsRead.endedIn]). Not one it stopped
  /// to compact its agent ([cut]).
  bool get cutByItsEnd => cuts && !cut;

  /// Paused for: an archive's goal reads Archive.
  PauseCause get pausedFor =>
      goal == PauseGoal.archived ? PauseCause.archive : cause;

  @override
  bool get open => phase == PausePhase.open;

  PauseRec copyWith({
    PauseCause? cause,
    PauseGoal? goal,
    PauseStep? step,
    Object? compacts = _keep,
    Object? compaction = _keep,
    bool? compacted,
    PausePhase? phase,
    Object? deadline = _keep,
    int? took,
    bool? letGo,
    bool? rests,
    int? hurriedAt,
    bool? turnOver,
    bool? cuts,
    bool? onItsWay,
    bool? thenAll,
    DateTime? by,
    bool? asksStep,
    bool? stepOver,
    bool? tookTry,
    bool? compactsFirst,
    bool? cut,
    bool? cutting,
    bool? cutLate,
    Duration? given,
    int? cutAt,
    Place? cutIn,
    Set<String>? cutCalls,
    bool? goalGoing,
  }) => PauseRec(
    id,
    attempt: attempt,
    cause: cause ?? this.cause,
    letGo: letGo ?? this.letGo,
    rests: rests ?? this.rests,
    hurriedAt: hurriedAt ?? this.hurriedAt,
    at: at,
    pulledIn: pulledIn,
    turnOver: turnOver ?? this.turnOver,
    cuts: cuts ?? this.cuts,
    onItsWay: onItsWay ?? this.onItsWay,
    thenAll: thenAll ?? this.thenAll,
    by: by ?? this.by,
    asksStep: asksStep ?? this.asksStep,
    stepOver: stepOver ?? this.stepOver,
    tookTry: tookTry ?? this.tookTry,
    compactsFirst: compactsFirst ?? this.compactsFirst,
    cut: cut ?? this.cut,
    cutting: cutting ?? this.cutting,
    cutLate: cutLate ?? this.cutLate,
    given: given ?? this.given,
    cutAt: cutAt ?? this.cutAt,
    cutIn: cutIn ?? this.cutIn,
    cutCalls: cutCalls ?? this.cutCalls,
    goalGoing: goalGoing ?? this.goalGoing,
    goal: goal ?? this.goal,
    step: step ?? this.step,
    compacts: identical(compacts, _keep) ? this.compacts : compacts as bool?,
    compaction: identical(compaction, _keep)
        ? this.compaction
        : compaction as int?,
    compacted: compacted ?? this.compacted,
    phase: phase ?? this.phase,
    deadline: identical(deadline, _keep)
        ? this.deadline
        : deadline as Deadline?,
    took: took ?? this.took,
  );

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'attempt': attempt,
    'cause': cause.name,
    'goal': goal.name,
    'step': step.name,
    'compacts': ?compacts,
    'compaction': ?compaction,
    if (compacted) 'compacted': true,
    if (letGo) 'letGo': true,
    if (rests) 'rests': true,
    'phase': phase.name,
    'deadline': ?deadline?.toJson(),
    'took': ?took,
    'hurriedAt': ?hurriedAt,
    'at': ?at?.toUtc().toIso8601String(),
    'pulledIn': ?pulledIn?.toJson(),
    if (turnOver) 'turnOver': true,
    if (cuts) 'cuts': true,
    if (onItsWay) 'onItsWay': true,
    if (thenAll) 'thenAll': true,
    'by': ?by?.toUtc().toIso8601String(),
    if (asksStep) 'asksStep': true,
    if (stepOver) 'stepOver': true,
    if (tookTry) 'tookTry': true,
    if (compactsFirst) 'compactsFirst': true,
    if (cut) 'cut': true,
    if (cutting) 'cutting': true,
    if (cutLate) 'cutLate': true,
    'givenMs': ?given?.inMilliseconds,
    'cutAt': ?cutAt,
    'cutIn': ?cutIn?.toJson(),
    if (cutCalls.isNotEmpty) 'cutCalls': [...cutCalls],
    if (goalGoing) 'goalGoing': true,
  };

  static PauseRec fromJson(Map<String, Object?> json) => PauseRec(
    json['id']! as int,
    attempt: json['attempt']! as int,
    cause: _known(PauseCause.values, json['cause']),
    goal: _known(PauseGoal.values, json['goal']),
    step: _known(PauseStep.values, json['step']),
    compacts: json['compacts'] as bool?,
    compaction: json['compaction'] as int?,
    compacted: json['compacted'] == true,
    phase: _known(PausePhase.values, json['phase']),
    deadline: _deadline(json['deadline']),
    took: json['took'] as int?,
    letGo: json['letGo'] == true,
    rests: json['rests'] == true,
    hurriedAt: json['hurriedAt'] as int?,
    at: _time(json['at']),
    pulledIn: Place.fromJson(json['pulledIn']),
    turnOver: json['turnOver'] == true,
    cuts: json['cuts'] == true,
    onItsWay: json['onItsWay'] == true,
    thenAll: json['thenAll'] == true,
    by: _time(json['by']),
    asksStep: json['asksStep'] == true,
    stepOver: json['stepOver'] == true,
    tookTry: json['tookTry'] == true,
    compactsFirst: json['compactsFirst'] == true,
    cut: json['cut'] == true,
    cutting: json['cutting'] == true,
    cutLate: json['cutLate'] == true,
    given: switch (json['givenMs']) {
      final int ms => Duration(milliseconds: ms),
      _ => null,
    },
    cutAt: json['cutAt'] as int?,
    cutIn: Place.fromJson(json['cutIn']),
    cutCalls: {...?(json['cutCalls'] as List?)?.cast<String>()},
    goalGoing: json['goalGoing'] == true,
  );
}

// Interruptions.

enum InterruptionPhase { trying, waiting, closed }

/// What a restart ended of its agent's work (S452; startup.md, The agents
/// after a restart): its [turn], open as hc lost its terminal, and what it
/// left running past its turn ([TerminalRec.leftRunning]): the [commands]
/// running in the background, the [wakes] it set that hadn't come, its
/// [crons], which its resume brings back, and its [goal] under way (S787). Its try's line says which, the
/// commands by the names its new terminal owes ([TerminalRec.owesLine];
/// S683), but its wakes and its goal: those are its loop's at its own pace,
/// which Ruddr sets again itself once it rests (S532; TerminalRec.owesLoop),
/// and a goal that Ruddr puts back going there too (TerminalRec.owesGoal), so
/// a restart that ended them alone types no line
/// ([InterruptionRec.asksNothing]).
enum RestartEnded { turn, commands, wakes, crons, goal }

/// An interruption (A1): opened by a turn's failure, or a lost terminal's
/// with its session kept; waiting for you once given up; closed when a
/// later turn ends, a pause takes it, or you resume.
final class InterruptionRec extends AgentRec {
  const InterruptionRec(
    super.id, {
    required this.interruption,
    this.phase = InterruptionPhase.trying,
    this.ended = const {},
    this.wentOn = false,
  });

  final Interruption interruption;
  final InterruptionPhase phase;

  /// A restart's (S452): what it ended of its agent's work, which its
  /// try's line names. None for any other interruption.
  final Set<RestartEnded> ended;

  /// Whether its agent went on (S818): its try went in and it works on it, or
  /// another turn of it began once its limit had let go; until that turn's
  /// end closes this, or its failure opens another in its place.
  final bool wentOn;

  /// A restart's that ended its agent's wakes alone (S532; the
  /// coordinator's finding on round 1), or its goal between two turns
  /// (S787): its try asks nothing of its agent, which its line would name
  /// nothing of, as Ruddr sets the loop those wakes were again itself once it
  /// rests (TerminalRec.owesLoop), and puts its goal back going
  /// (TerminalRec.owesGoal), so it types none.
  bool get asksNothing =>
      ended.isNotEmpty &&
      ended.every((it) => it == RestartEnded.wakes || it == RestartEnded.goal);

  @override
  bool get open => phase != InterruptionPhase.closed;

  InterruptionRec copyWith({
    Interruption? interruption,
    InterruptionPhase? phase,
    Set<RestartEnded>? ended,
    bool? wentOn,
  }) => InterruptionRec(
    id,
    interruption: interruption ?? this.interruption,
    phase: phase ?? this.phase,
    ended: ended ?? this.ended,
    wentOn: wentOn ?? this.wentOn,
  );

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'interruption': interruption.toJson(),
    'phase': phase.name,
    if (ended.isNotEmpty) 'ended': [for (final it in ended) it.name],
    if (wentOn) 'wentOn': true,
  };

  static InterruptionRec fromJson(Map<String, Object?> json) => InterruptionRec(
    json['id']! as int,
    interruption: Interruption.fromJson(
      (json['interruption']! as Map).cast(),
    ),
    phase: _known(InterruptionPhase.values, json['phase']),
    ended: {
      for (final name in (json['ended'] as List? ?? const []).cast<String>())
        ?_told(RestartEnded.values, name),
    },
    wentOn: json['wentOn'] == true,
  );
}

// Version moves.

/// A version move's phases (S147): asked until admitted; launched, its
/// relaunch move under way; then settled, kept failed or cancelled.
enum VersionPhase { asked, launched, settled, failed, cancelled }

/// A move onto a newer Claude Code or Codex (S147; agents.md, Onto a new
/// Claude Code or Codex): asked for the [target] found installed at
/// [foundAt]; due once its transcript marks a turn's end after that, or
/// once Update all now asks ([now]); admitted at its rest, a minute after
/// the latest move of the fleet, as its relaunch move ([attempt]) at
/// [startedAt]; settled once that move is done, kept failed once it fails,
/// with [why]. A newer target takes an asked one's place; a launch of any
/// other move cancels an asked one, since it launches the installed
/// version too.
final class VersionRec extends AgentRec {
  const VersionRec(
    super.id, {
    required this.target,
    required this.foundAt,
    this.phase = VersionPhase.asked,
    this.now = false,
    this.attempt,
    this.startedAt,
    this.why,
  });

  final String target;
  final DateTime foundAt;
  final VersionPhase phase;

  /// Whether Update all now made it due at its current rest.
  final bool now;

  /// Its relaunch move's attempt, once admitted.
  final int? attempt;

  /// When it was admitted, before its old terminal stopped: the fleet's
  /// next move goes a minute after it.
  final DateTime? startedAt;

  /// Why it couldn't come back, kept failed.
  final String? why;

  @override
  bool get open =>
      phase == VersionPhase.asked || phase == VersionPhase.launched;

  VersionRec copyWith({
    VersionPhase? phase,
    bool? now,
    int? attempt,
    DateTime? startedAt,
    String? why,
  }) => VersionRec(
    id,
    target: target,
    foundAt: foundAt,
    phase: phase ?? this.phase,
    now: now ?? this.now,
    attempt: attempt ?? this.attempt,
    startedAt: startedAt ?? this.startedAt,
    why: why ?? this.why,
  );

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'target': target,
    'foundAt': foundAt.toUtc().toIso8601String(),
    'phase': phase.name,
    if (now) 'now': true,
    'attempt': ?attempt,
    'startedAt': ?startedAt?.toUtc().toIso8601String(),
    'why': ?why,
  };

  static VersionRec fromJson(Map<String, Object?> json) => VersionRec(
    json['id']! as int,
    target: json['target']! as String,
    foundAt: DateTime.parse(json['foundAt']! as String),
    phase: _known(VersionPhase.values, json['phase']),
    now: json['now'] == true,
    attempt: json['attempt'] as int?,
    startedAt: _time(json['startedAt']),
    why: json['why'] as String?,
  );
}

/// What a task that is a subagent's has after when it started, before its words
/// ([TerminalRec.tasks]; S977): a version from before reads its words the same.
const subagentTaskMark = '#subagent';

/// Whether [task] is a subagent at work, and not a command (S977).
bool isSubagentTask(String task) =>
    task.split(' ').first.endsWith(subagentTaskMark);

/// Whether version [a] is older than [b], as Claude Code's and Codex's
/// versions read: their dotted numbers in order, a part with no number
/// read as its text.
bool olderVersion(String a, String b) {
  final x = a.split(RegExp(r'[.\-+]'));
  final y = b.split(RegExp(r'[.\-+]'));
  for (var i = 0; i < x.length || i < y.length; i++) {
    final p = i < x.length ? x[i] : '0';
    final q = i < y.length ? y[i] : '0';
    final (n, m) = (int.tryParse(p), int.tryParse(q));
    final order = n != null && m != null ? n.compareTo(m) : p.compareTo(q);
    if (order != 0) return order < 0;
  }
  return false;
}

/// A name a kept record holds that this version doesn't know, as a newer one
/// wrote it (S888): [name], of what [what] names. The record can't be read
/// with it, as where its agent stands hangs on it ([_known]).
final class UnknownName implements Exception {
  const UnknownName(this.what, this.name);

  final String what;
  final Object? name;

  @override
  String toString() => 'no $what this Ruddr knows is called "$name"';
}

/// The one of [values] a record names [name], which where its agent stands
/// hangs on, as a phase or a step. Throws [UnknownName] for one this version
/// doesn't know: its record is then left as it is ([AgentMoves.keepUnread]).
T _known<T extends Enum>(List<T> values, Object? name) =>
    _told(values, name) ?? (throw UnknownName('$T', name));

/// The one of [values] a record names [name]; null for one this version
/// doesn't know, passed over where it only tells something, as what a restart
/// ended (S888).
T? _told<T extends Enum>(List<T> values, Object? name) =>
    values.where((each) => each.name == name).firstOrNull;

/// Who a record says asked for something, you where it [name]s nobody. One
/// this version doesn't know is none of yours: the server.
Asker _asker(Object? name) =>
    name == null ? Asker.you : _told(Asker.values, name) ?? Asker.server;

Deadline? _deadline(Object? json) => switch (json) {
  final Map<Object?, Object?> deadline => Deadline.fromJson(deadline.cast()),
  _ => null,
};

RunsOn? _runsOn(Object? json) => switch (json) {
  final Map<Object?, Object?> pick => RunsOn.fromJson(pick.cast()),
  _ => null,
};

RoleChoice? _role(Object? json) => switch (json) {
  final Map<Object?, Object?> role => RoleChoice(role['role'] as String?),
  _ => null,
};
