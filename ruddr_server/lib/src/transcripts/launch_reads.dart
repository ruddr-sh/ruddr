import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../generated/protocol.dart';
import '../agents/agent_programs.dart';
import '../timing/call_timing.dart';
import '../reads_aside.dart';
import '../server_clock.dart';
import 'file_tail.dart';
import 'line_machine.dart';
import 'packed_transcript.dart';
import 'pager.dart';
import 'run_ledger.dart';

/// The model, effort and permission mode an agent ran with, as its
/// transcript names them; null for one it names none of.
typedef LaunchChoices = ({
  String? model,
  String? effort,
  String? permissionMode,
});

/// The choices the transcript at [path], of a [kind] agent, names its agent
/// last ran with, read back from its end (SPEC §8.5; S48's probe on Claude
/// Code 2.1.322 and Codex 0.167), by its program's [ChoicesReader] (S180).
/// Nones for a file that names none, and for a kind the server doesn't
/// know.
///
/// Given [from], where the transcript ended as the agent's launch resumed
/// it, only a line from there on names them (L274): a chat runs on what
/// its launch picked until a line written after that launch says
/// otherwise, as a resumed conversation's earlier lines name what it ran
/// on before a pick relaunched it.
///
/// Given [since], when its agent's labels last named what it runs on
/// (AgentProgram.labelsRunsOn), only a line written after it names its model
/// and effort (S989): one from before is the older word.
///
/// Only its last [scan] bytes name them (S840), as a launch, and the message
/// it goes ahead of, wait for this read: a choice named further back is one
/// not named, which its chat's row has. Claude names its own at each turn,
/// some 30 KB from its session's end.
Future<LaunchChoices> launchNamedIn(
  AgentKind kind,
  String path, {
  int from = 0,
  DateTime? since,
  int scan = 8 * 1024 * 1024,
}) async {
  const none = (model: null, effort: null, permissionMode: null);
  final file = transcriptAt(path);
  final reader = programOf(kind)?.choicesReader();
  if (reader == null || !await file.exists()) return none;
  LaunchChoices newer(LaunchChoices named) =>
      since == null || (reader.at?.isAfter(since) ?? false)
      ? named
      : (model: null, effort: null, permissionMode: named.permissionMode);
  final raf = await file.open();
  try {
    await for (final (:offset, :text) in linesBefore(
      raf,
      await raf.length(),
      budget: ReadBudget(scan),
    )) {
      if (offset < from) break;
      if (text == null) continue;
      if (reader.take(text) case final named?) return newer(named);
    }
    return newer(reader.named);
  } finally {
    await raf.close();
  }
}

/// What an agent's transcript names of the choices it ran with (S180;
/// launchNamedIn), read from its end a line at a time.
abstract interface class ChoicesReader {
  /// Reads [line], the newest not read yet: the choices the lines read
  /// name, once they're known, else null to read on.
  LaunchChoices? take(String line);

  /// The choices the lines read name, once there's none left to read.
  LaunchChoices get named;

  /// When the newest line that names a model, or an effort, was written;
  /// null for none read (S989).
  DateTime? get at;
}

/// The version of its program an agent's transcript names, and the time
/// of the line that names it (S147).
typedef VersionNamed = ({String version, DateTime? at});

/// The version of its program the transcript at [path], of a [kind] agent,
/// names its agent ran on last (S147; SPEC §25's notes on transcripts),
/// and when that line was written, as its adapter reads it
/// (TranscriptAdapter.versionOf): read back from its end for an agent
/// whose every line names it, as nearly all of Claude's do, else from its
/// start, where Codex's session names it once, in a line a resume doesn't
/// write again (S147's probe). Either within [scan] bytes, so a transcript
/// that names none isn't read whole. Null for a file that names none
/// there, and for a kind the server doesn't know.
Future<VersionNamed?> versionNamedIn(
  AgentKind kind,
  String path, {
  int scan = 1024 * 1024,
}) async {
  final file = transcriptAt(path);
  final program = programOf(kind);
  if (program == null || !await file.exists()) return null;
  final adapter = program.adapter();
  final raf = await file.open();
  try {
    final lines = program.versionOnEveryLine
        ? linesBefore(raf, await raf.length(), budget: ReadBudget(scan))
        : linesFrom(raf, 0, budget: ReadBudget(scan));
    await for (final (offset: _, :text) in lines) {
      if (text == null) continue;
      if (adapter.versionOf(text) case final named?) return named;
    }
    return null;
  } finally {
    await raf.close();
  }
}

/// The `timestamp` an agent's [json] line carries, in UTC; null for none.
DateTime? jsonTimeOf(Map<String, Object?>? json) =>
    switch (json?['timestamp']) {
      final String stamp => DateTime.tryParse(stamp)?.toUtc(),
      _ => null,
    };

/// A command an agent left running in the background that hasn't reported
/// back (S58): its call's summary, as a running call shows it, whether
/// that is code, as its adapter marks it (S426; ChatItem.toolSummaryCode),
/// and when the call was made. Its command is null for one a script built,
/// as through a variable, which nothing names until its record does
/// (S336); its mark null for one a scan kept before S426.
typedef BackgroundCommand = ({String? command, bool? code, DateTime since});

/// One thing that runs under an agent, as its transcript tells it now (S975;
/// BackgroundRun): a command it left running past its call, or a subagent
/// from its start to its end, whether a turn waits for it or not. What its
/// lines don't tell is null, never guessed.
final class LeftRun {
  const LeftRun({
    required this.kind,
    required this.since,
    this.id,
    this.call,
    this.words,
    this.code,
    this.agentType,
    this.model,
    this.startedBy,
    this.askedAt,
    this.counted = true,
  });

  /// What it goes by its whole life ([BackgroundRun.id]), as its agent names
  /// it: Claude's task, a subagent's own id the same, Codex's session or a
  /// subagent's thread, Grok's call, Antigravity's task. Null for a subagent
  /// of Claude's its turn waits for, until its own record is found
  /// ([SubagentRecords]): the turn's transcript names it as it ends.
  final String? id;

  /// The call that started it, whose id Claude's record of a subagent names.
  final String? call;
  final BackgroundRunKind kind;

  /// Its words, its call's summary as a running call shows it, or a
  /// subagent's short name, and whether they're code ([BackgroundCommand]).
  final String? words;
  final bool? code;

  /// When its call was made, or a subagent's latest start.
  final DateTime since;

  /// When its agent gave it its newest task as it worked, for a subagent of
  /// Codex's; null for the one it started with. It's at work since then again
  /// where its own transcript tells that its turn was over before
  /// ([SubagentRuns]), as one that failed, whose agent's tells no end.
  final DateTime? askedAt;

  /// What its process, or one before it, had it do last: its start, or its
  /// newest task.
  DateTime get newestAt => askedAt ?? since;

  /// A subagent's kind, and its model by its id or a name its agent takes.
  final String? agentType, model;

  /// The [id] of the subagent that started it; null for the agent itself.
  final String? startedBy;

  /// Whether its chat's record counts it among what its agent left running
  /// (AgentService.taskOf), which a launch at its rest waits for and a
  /// restart names (S977): a command, and a subagent at work beside its turns.
  /// Never one a turn waits for, which is that turn's, nor what a subagent
  /// started, which is its own.
  final bool counted;

  bool get isSubagent => kind == BackgroundRunKind.subagent;

  /// Whether [other] is this run, from the same start on (S976).
  bool isSameRun(LeftRun other) =>
      (call != null && call == other.call) ||
      (id != null && id == other.id && since == other.since);

  /// It, as its chat's record counts it: since the newest its agent had it do,
  /// as a process counts what it started ([newestAt]).
  BackgroundCommand get command =>
      (command: words, code: code, since: newestAt);

  LeftRun copyWith({
    String? id,
    BackgroundRunKind? kind,
    String? words,
    String? agentType,
    String? model,
    String? startedBy,
    DateTime? since,
    DateTime? askedAt,
    bool? counted,
  }) => LeftRun(
    id: id ?? this.id,
    call: call,
    kind: kind ?? this.kind,
    words: words ?? this.words,
    code: code,
    since: since ?? this.since,
    askedAt: askedAt ?? this.askedAt,
    agentType: agentType ?? this.agentType,
    model: model ?? this.model,
    startedBy: startedBy ?? this.startedBy,
    counted: counted ?? this.counted,
  );
}

/// A wake an agent set for itself that hasn't come (S452): a ScheduleWakeup's,
/// by when it's [due], which a resume doesn't bring back, or a [cron]'s, by
/// its id, which Claude's resume brings back on its own (S452's probe, on
/// Claude Code 2.1.346); and when its call's result set it.
typedef PendingWake = ({String? cron, DateTime? due, DateTime since});

/// What an agent left running past its turn, as its transcript tells at a
/// read (S452): the commands it left running in the background, those its
/// chat's record counts ([LeftRun.counted]), and the wakes it set for itself
/// that haven't come; and all that runs under it, those commands among them
/// (S975), and the subagents it started last, those that ended too, with what
/// became of each ([ran]; S976).
typedef LeftRunning = ({
  List<BackgroundCommand> commands,
  List<PendingWake> wakes,
  List<LeftRun> runs,
  List<RanRun> ran,
});

/// What runs under an agent's process now (S975;
/// AgentService.readBackground): of all its transcript tells, those the
/// process started, [since] on; the subagents its transcript tells of last,
/// as [LeftRunning.ran]; and that [transcript], beside which its subagents
/// keep theirs ([SubagentRuns]), null for none yet.
typedef RunsNow = ({
  List<LeftRun> runs,
  List<RanRun> ran,
  String? transcript,
  DateTime since,
});

/// How many of the subagents an agent started last [LeftRunning.ran] has.
const ranKept = 64;

/// What the record of a command an agent left running tells, whole, once it
/// ended (S976), for an agent that keeps what it printed nowhere else, as
/// Codex.
typedef CommandRecord = ({String command, String printed, RunEnd end});

/// The skills an agent's session holds as it loaded them, and the lines
/// that told it they changed since, as its transcript tells (S289):
/// [held], each skill's folder, with the hash of its body
/// (TaughtSkills.hashOf) and the place of the newest line that put that
/// copy in the session's context, its load or a compaction's put back
/// (L348); [told], each skill the server's typed note told it
/// changed (TaughtSkills.changedLine), by its name, with the place of the
/// newest such line. A later line has a higher place.
typedef SkillsHeld = ({
  Map<String, ({String hash, int at})> held,
  Map<String, int> told,
});

/// The commands an agent left running in the background, as its transcript
/// at [path] tells, by its program's reader (S180): Claude's background
/// tasks, Codex's commands that outlived their exec call; and, in the same
/// read, the skills its session holds, Claude's (S289). Read as the file
/// grows, each read going on from where the last stopped,
/// a line still being written read whole the next time; reads run one at a
/// time.
///
/// The first read of a chat's transcript reads it whole, which the owner's
/// hold up to 1.3 GiB of (S91): a stretch longer than [inlineBytes] is read
/// apart ([readApart]), so the server's loop answers meanwhile, and only
/// the lines whose bytes hold what the reader looks for are decoded. With
/// a [ScanKeeper] ([keepIn]), its scan is kept as it moves, and its first
/// read takes the one kept, reading on from where it stopped, never from
/// the transcript's first byte, while the transcript still fits it (S354;
/// startup.md, *It keeps each transcript's scan too*).
abstract base class BackgroundReader {
  BackgroundReader(this.path, this._scan);

  /// The reader of a [kind] agent's transcript at [path], its program's;
  /// null for a kind the server doesn't know.
  static BackgroundReader? of(AgentKind kind, String path) =>
      programOf(kind)?.backgroundReaderOf(path);

  final String path;

  /// What the lines read so far told, and where the next read starts.
  TranscriptScan _scan;

  /// What reads it, and the version of that reading ([TranscriptScan.reading]).
  String get reading => _scan.reading;
  Future<void> _reading = Future.value();

  /// Where its scan is kept, as chat [_chatId]'s transcript's (S354); none
  /// keeps it in memory alone.
  ScanKeeper? _keeper;
  int? _chatId;

  /// Whether its first read looked for its scan kept.
  var _looked = false;

  /// Keeps its scan through [keeper] as it moves, as chat [chatId]'s
  /// transcript's, whoever moves it, its read or its tail as it feeds its
  /// ledger ([CommandLedger.readOn]), and takes the one kept at its first
  /// read (S354).
  void keepIn(ScanKeeper keeper, int chatId) {
    _keeper = keeper;
    _chatId = chatId;
    _scan.ledger?.onTailMoved = () => keeper.moved(this);
  }

  /// Its scan as it stands now, to keep, taken in one step: what it found,
  /// where it stopped, and the mark of the bytes before, whoever moved it,
  /// its tail included (S354). Null before it read any, or with no chat to
  /// keep it as.
  KeptScan? kept() {
    final chatId = _chatId;
    final scan = _scan;
    if (chatId == null || scan.offset == 0) return null;
    return scan.kept(
      KeptScan(
        chatId: chatId,
        path: path,
        reading: scan.reading,
        readTo: scan.offset,
        mark: scan.place.mark,
        commands: const [],
        at: serverNow().toUtc(),
      ),
    );
  }

  /// The ones running now, oldest first, and the wakes its agent set that
  /// haven't come ([TranscriptScan.wakes]), by the transcript as it is now,
  /// in one read (S452).
  Future<LeftRunning> left() => _readNow().then((_) {
    final runs = List<LeftRun>.unmodifiable(_scan.runs);
    return (
      commands: List<BackgroundCommand>.unmodifiable([
        for (final run in runs)
          if (run.counted) run.command,
      ]),
      wakes: List<PendingWake>.unmodifiable(_scan.wakes),
      runs: runs,
      ran: _scan.ran?.newestSubagents(ranKept) ?? const [],
    );
  });

  /// Its transcript's one record of the commands its agent left running,
  /// by the transcript as it is now (S336; TranscriptScan.ledger): the one
  /// its tail feeds on as it reads on, and its pages ask. Null for an agent
  /// whose transcript keeps none, at once: its tail and its pages never
  /// wait on a read that keeps nothing for them, as of Claude's.
  Future<CommandLedger?> ledger() async {
    if (_scan.ledger == null) return null;
    await _readNow();
    return _scan.ledger;
  }

  /// All its agent ran beside its turns, and how each ended, by the transcript
  /// as it is now (S976; [TranscriptScan.ran]); null for an agent whose scan
  /// keeps none, at once.
  Future<RunLedger?> ran() async {
    if (_scan.ran == null) return null;
    await _readNow();
    return _scan.ran;
  }

  /// When the newest turn of subagent [id] was over by its own transcript, as
  /// [noteOver] was told last; null for none.
  DateTime? overAtOf(String id) => _scan.ran?.latest(id)?.overAt;

  /// Takes that the newest turn of subagent [id], at work by the transcript it
  /// reads, was over [at] by its own (S1016), after the reads before it, and
  /// keeps that with its scan: a start reads the subagent's no more for it.
  Future<void> noteOver(String id, DateTime at) =>
      _reading = _reading.then((_) {
        final ran = _scan.ran?.latest(id);
        if (ran == null) return;
        ran.overAt = at;
        _keeper?.moved(this);
      });

  /// Where the lines of its transcript's own start, before its first read of
  /// it: past the copy of its agent's history that a subagent's of Codex's
  /// begins with (S1016). Null while none of its own is there.
  Future<int?> startsAt() async => 0;

  /// Whether it has read its transcript once, so that a read of it now reads
  /// only what came since.
  bool get hasRead => _scan.offset > 0;

  /// The skills the agent's session holds, and the lines that told it they
  /// changed, by the transcript as it is now (S289; TranscriptScan
  /// .skillsHeld).
  Future<SkillsHeld> skillsHeld() => _readNow().then((_) {
    final (:held, :told) = _scan.skillsHeld;
    return (
      held: Map<String, ({String hash, int at})>.unmodifiable(held),
      told: Map<String, int>.unmodifiable(told),
    );
  });

  /// Reads on, after the reads before it.
  Future<void> _readNow() {
    final read = _reading.then((_) => _readOn());
    _reading = read.then<void>((_) {}, onError: (Object _) {});
    return read;
  }

  Future<void> _readOn() async {
    final file = transcriptAt(path);
    if (!await file.exists()) return;
    final keeper = _keeper;
    if (keeper != null && !_looked) {
      _looked = true;
      await _takeKept(keeper, file);
    }
    final end = await file.length();
    final scan = _scan;
    if (end <= scan.offset) return;
    final whole = scan.offset == 0 ? Stopwatch() : null;
    whole?.start();
    if (whole != null) {
      final start = await startsAt();
      if (start == null) return;
      if (start > 0) {
        scan.place
          ..offset = start
          ..before = await _bytesBefore(file, start);
      }
    }
    if (end - scan.offset > inlineBytes) {
      _scan = (await _readApart(scan, path, end))..tookOver(scan, path);
    } else {
      final from = scan.offset;
      final raf = await file.open();
      final Uint8List bytes;
      try {
        await raf.setPosition(from);
        bytes = await raf.read(end - from);
      } finally {
        await raf.close();
      }
      // Past the lines its tail took meanwhile, which moved its place to
      // the start of a line they hold (S354; CommandLedger.readOn).
      final past = scan.offset - from;
      if (past < bytes.length) scan.take(Uint8List.sublistView(bytes, past));
    }
    if (keeper == null) return;
    if (whole != null) {
      keeper.log(
        'read $path whole: $end bytes in ${whole.elapsedMilliseconds} ms'
        '${switch (kept()) {
          final row? => '; its scan keeps ${keptSize(row)}',
          null => '',
        }}',
      );
    }
    keeper.moved(this);
  }

  /// Takes its scan as [keeper] kept it, when its transcript, [file],
  /// still fits where it stopped (S354): as long as that at least, and the
  /// bytes before it as they were, by its mark, read by the same reading.
  /// Else it reads its transcript whole, and says why.
  Future<void> _takeKept(ScanKeeper keeper, File file) async {
    KeptScan? row;
    try {
      row = await keeper.keptAt(path);
    } on Object catch (error) {
      keeper.log('could not read the scan kept of $path: $error');
    }
    final String why;
    if (row == null) {
      why = 'none kept';
    } else if (row.reading != _scan.reading) {
      why = 'kept by another reading, ${row.reading}';
    } else if (!_scan.marksKept(row)) {
      why = 'kept before the marks of the commands it holds running';
    } else if (await file.length() < row.readTo) {
      why = 'shorter than where its kept scan stopped';
    } else {
      final before = await _bytesBefore(file, row.readTo);
      if (FileTail.markOf(before) == row.mark) {
        _scan
          ..restore(row)
          ..place.offset = row.readTo
          ..place.before = before;
        return;
      }
      why = 'rewritten before where its kept scan stopped';
    }
    keeper.log('reading $path whole: $why');
  }

  /// The [FileTail.checked] bytes of [file] before [offset], or as many as there
  /// are ([ScanPlace.before]).
  static Future<Uint8List> _bytesBefore(File file, int offset) async {
    final raf = await file.open();
    try {
      await raf.setPosition(max(0, offset - FileTail.checked));
      return await raf.read(min(offset, FileTail.checked));
    } finally {
      await raf.close();
    }
  }

  /// [scan] once it has read [path] up to [end], apart: a copy goes there,
  /// and comes back.
  static Future<TranscriptScan> _readApart(
    TranscriptScan scan,
    String path,
    int end,
  ) => readApart(() => scan.readTo(path, end), of: path);
}

/// The longest stretch of a transcript read on the server's own loop
/// (S91): about 6 ms of it. A longer one is read apart ([readApart]).
const inlineBytes = 1024 * 1024;

/// The reads [readApart] makes at once, at most, whoever reads: each holds
/// a core while it lasts, and more would take those the server's loop and
/// the agents need (S91's probe: twelve at once on four cores held a page
/// 2.4 s).
const readsApart = 2;
var _apart = 0;

/// Those that wait for their turn, in the order they came, each with the
/// transcript it reads.
final _waiting = <({Completer<void> turn, String? of})>[];

/// How many long reads wait for their turn now.
int get longReadsWaiting => _waiting.length;

/// The transcripts whose long reads go before the others that wait, asked as a
/// turn comes: those of the chats you look at (S945). None without it.
Iterable<String> Function()? firstReadApart;

/// How many reads wait for their turn apart now, those under way not among
/// them.
int get readsWaiting => _waiting.length;

/// Lets go of the reads of transcripts, as the server stops (S828): those
/// apart under way end where they stand, however long their transcript is, and
/// they, those that wait and any asked later throw [ReadsOver]; and so does
/// one made on the server's loop, at its next part (S983).
void stopReadsApart() {
  endReads();
  for (final (:turn, of: _) in _waiting) {
    turn.completeError(ReadsOver());
  }
  _waiting.clear();
}

/// Gives the turn of a read that ended to the first of those that wait, those
/// of the transcripts [firstReadApart] names before any other.
void _turnEnded() {
  if (_waiting.isEmpty) {
    _apart--;
    return;
  }
  final first = {...?firstReadApart?.call()};
  final at = _waiting.indexWhere((waiting) => first.contains(waiting.of));
  _waiting.removeAt(max(at, 0)).turn.complete();
}

/// What [read] gives, run in an isolate of its own after the reads apart
/// before it, [readsApart] at once at most (S91): what it reads with goes
/// there as a copy, and what it gives comes back. A transcript's background
/// commands read so (S58), and its links and artifacts (S103, S113). One [of]
/// a transcript of a chat you look at goes before those that wait
/// ([firstReadApart]), and stops none under way. Its wait for them counts for
/// the call running now ([CallPart.longRead]).
///
/// Throws [ReadsOver] once [stopReadsApart] was called, in the middle of it
/// too.
Future<T> readApart<T>(FutureOr<T> Function() read, {String? of}) async {
  if (ReadsOver.stands) throw ReadsOver();
  if (_apart < readsApart) {
    _apart++;
  } else {
    final turn = Completer<void>();
    _waiting.add((turn: turn, of: of));
    await CallTiming.timed(CallPart.longRead, () => turn.future);
    // The server stopped as its turn came.
    if (ReadsOver.stands) {
      _apart--;
      throw ReadsOver();
    }
  }
  try {
    return await readUntilStop(read);
  } finally {
    _turnEnded();
  }
}

/// What a [BackgroundReader] has read of its transcript: where its next
/// read starts, the start of a line, and what the lines before told. Plain
/// data, so that an isolate can read on with a copy and hand it back.
abstract base class TranscriptScan {
  /// Where the next read starts, and the bytes before it (S354).
  ScanPlace get place => _scanPlace;
  final _scanPlace = ScanPlace();

  /// Where the next read starts: a line's start, as a line still being
  /// written is read again, whole, the next time.
  int get offset => place.offset;

  /// What reads it, and the version of that reading (S354): a scan kept
  /// by another reads its transcript whole again, and so does the version
  /// before where someone goes back to it: 45 GB of them on one PC, at some
  /// 15 MB a second (S990). So a change to what a scan reads keeps it, and
  /// takes up what was kept before as it stands ([restore]): what that doesn't
  /// tell isn't told. Another is for what was kept that would be wrong now.
  String get reading;

  /// [row], its transcript's scan kept where this one stopped, with what
  /// it found there (S354; [KeptScan]).
  KeptScan kept(KeptScan row);

  /// Takes what [row], a scan kept by the same [reading], found where it
  /// stopped (S354).
  void restore(KeptScan row);

  /// Whether [row], a scan kept by the same [reading], keeps the mark of
  /// each command it holds running, whether its words are code (S426;
  /// BackgroundCommand.code): one kept before the mark, with a command
  /// running then, is read again whole, as one kept by another reading is,
  /// so that the command reads as its call marks it. Only a transcript
  /// with something running at the restart pays for it.
  bool marksKept(KeptScan row) => true;

  /// All that runs, oldest first: each command left running, and each
  /// subagent at work its lines tell of (S975).
  Iterable<LeftRun> get runs;

  /// All its agent ran beside its turns, from each start on, and how each
  /// ended (S976), as the lines read so far tell; null for an agent whose
  /// transcript's scan keeps none.
  RunLedger? get ran => null;

  /// The wakes its agent set for itself that haven't come, as the lines
  /// read so far tell (S452): its ScheduleWakeup's, then its crons, each
  /// oldest first; none for an agent whose transcript tells none.
  Iterable<PendingWake> get wakes => const [];

  /// The one record of the commands its agent left running, as the lines
  /// read so far tell (S336); null for an agent whose transcript keeps
  /// none, as Claude's background tasks name no call of the line's.
  CommandLedger? get ledger => null;

  /// Where the line [read] reads now starts.
  var lineAt = 0;

  /// The skills the agent's session holds, and the lines that told it they
  /// changed (S289), as the lines read so far tell; none for an agent whose
  /// transcript tells none, as Ruddr types its skills to Codex (S45).
  SkillsHeld get skillsHeld => (held: const {}, told: const {});

  /// What a line holds when it may tell [read] anything, after the lines
  /// read before it: none of the others is read.
  ScanNeedles get needles;

  /// Reads one whole [line] of the transcript.
  void read(String line);

  /// Takes the place of [before], the scan it copied to read on apart
  /// from it, at the transcript at [path], keeping what others hold of it:
  /// its record of the commands left running, a tail's (S336; [ledger]).
  void tookOver(TranscriptScan before, String path) {}

  /// Reads the whole lines of [bytes], which start at [offset], and moves
  /// [offset] past the last of them: those before [whole], where the last one
  /// ends, when it's known.
  void take(Uint8List bytes, [int? whole]) {
    final to = whole ?? wholeIn(bytes, 0, bytes.length);
    takeLines(
      bytes,
      to,
      // Each line's, as the one before it may have it look for another.
      (bytes, from, to) => needles.firstIn(bytes, from, to),
      (start, end) {
        lineAt = offset + start;
        read(lineIn(bytes, start, end));
      },
    );
    place.pass(bytes, to);
  }

  /// This scan once it has read the transcript at [path] from [offset] up
  /// to [end].
  TranscriptScan readTo(String path, int end) {
    readLines(path, offset, end, take);
    return this;
  }
}

/// Where in `bytes[from, to)`, whole lines, the next line that may tell its reader
/// anything holds what says so; -1 for none.
typedef LineFinder = int Function(Uint8List bytes, int from, int to);

/// The line at `bytes[start, end)`, as text.
String lineIn(Uint8List bytes, int start, int end) => utf8.decode(
  Uint8List.sublistView(bytes, start, end),
  allowMalformed: true,
);

/// Where the last line that ends in `bytes[from, to)` ends, just past its newline;
/// [from] where none does.
int wholeIn(Uint8List bytes, int from, int to) {
  var end = to;
  while (end > from && bytes[end - 1] != 0x0a) {
    end--;
  }
  return end;
}

/// Gives [take] where each line of `bytes[0, to)`, whole lines, that [find] finds
/// starts and ends, in order, [find] asked for each once the one before it was taken:
/// the others are passed over with no look at where they end (S1050).
void takeLines(
  Uint8List bytes,
  int to,
  LineFinder find,
  void Function(int start, int end) take,
) {
  var from = 0;
  while (from < to) {
    final at = find(bytes, from, to);
    if (at < 0) return;
    final end = bytes.indexOf(0x0a, at);
    take(wholeIn(bytes, from, at), end);
    from = end + 1;
  }
}

/// Reads the transcript at [path] from [from], a line's start, up to [to], a megabyte
/// at a time, or more for longer lines; with [part], until it has read that many bytes,
/// a line's end among them. Each time, [take] is given the whole lines read past those
/// before, `bytes[0, to)`. Returns where the last it took ends.
///
/// The bytes are one list, read into again each time, so [take] keeps none: a new one
/// for each megabyte costs as much as the search through it. Three quarters of a long
/// record may be lines of 100 KB and more, so each byte is looked at once for where
/// its line ends, and no more (platform-implementer's samples, 2026-12-31).
int readLines(
  String path,
  int from,
  int to,
  void Function(Uint8List bytes, int to) take, {
  int? part,
}) {
  final raf = transcriptAt(path).openSync();
  try {
    raf.setPositionSync(from);
    var bytes = Uint8List(1024 * 1024);
    // How much of a line not ended yet it holds, at its start, read up to [position].
    var held = 0;
    var position = from;
    while (position < to &&
        (part == null || position - from < part || position - held == from)) {
      if (2 * held > bytes.length) {
        bytes = Uint8List(2 * bytes.length)..setRange(0, held, bytes);
      }
      final read = raf.readIntoSync(
        bytes,
        held,
        min(bytes.length, held + to - position),
      );
      if (read == 0) break;
      position += read;
      final end = held + read;
      final whole = wholeIn(bytes, held, end);
      if (whole == held) {
        // It ends further on.
        held = end;
        continue;
      }
      take(bytes, whole);
      bytes.setRange(0, end - whole, bytes, whole);
      held = end - whole;
    }
    return position - held;
  } finally {
    raf.closeSync();
  }
}

/// The ASCII texts a reader looks for in a line, as bytes: a line's UTF-8
/// holds one exactly when its text does.
///
/// It looks at one byte in as many as the shortest of them has, but where that byte
/// may be part of one (S1050; Horspool's search, for several): a record of
/// gigabytes is looked through some three times as fast as byte by byte.
final class ScanNeedles {
  ScanNeedles(List<String> texts)
    : _needles = [for (final text in texts) ascii.encode(text)] {
    _shortest = _needles.map((needle) => needle.length).reduce(min);
    _skips = Uint32List(256)..fillRange(0, 256, _shortest);
    for (final needle in _needles) {
      for (var i = 0; i < _shortest; i++) {
        _skips[needle[i]] = min(_skips[needle[i]], _shortest - 1 - i);
      }
    }
  }

  final List<Uint8List> _needles;
  late final int _shortest;

  /// How far past a byte the first [_shortest] bytes of a needle may end, by that
  /// byte: 0 for one that they may end with.
  late final Uint32List _skips;

  /// Whether `bytes[from, to)` holds one of the needles.
  bool inBytes(Uint8List bytes, int from, int to) =>
      firstIn(bytes, from, to) >= 0;

  /// Where the first of the needles that `bytes[from, to)` holds starts; -1 for
  /// none.
  int firstIn(Uint8List bytes, int from, int to) {
    final skips = _skips;
    final last = _shortest - 1;
    var i = from + last;
    while (i < to) {
      final skip = skips[bytes[i]];
      if (skip > 0) {
        i += skip;
        continue;
      }
      final at = i - last;
      for (final needle in _needles) {
        if (at + needle.length > to) continue;
        var j = 0;
        while (j < needle.length && bytes[at + j] == needle[j]) {
          j++;
        }
        if (j == needle.length) return at;
      }
      i++;
    }
    return -1;
  }
}

/// Where a transcript's scan stopped, and the bytes before it as its file
/// held them as they were read (S354): a line's start, where its next read
/// starts, and what its kept scan marks that place by ([FileTail.markOf]),
/// so a start that finds those bytes as they were reads on from there.
/// Plain data, as its scan is.
final class ScanPlace {
  /// Where the next read starts.
  var offset = 0;

  /// The [FileTail.checked] bytes before [offset], or as many as there
  /// are.
  var before = Uint8List(0);

  /// The mark of [before], which a kept scan holds.
  int get mark => FileTail.markOf(before);

  /// Moves past the first [end] of [bytes], which start at [offset].
  void pass(Uint8List bytes, int end) {
    if (end == 0) return;
    before = FileTail.lastChecked(before, Uint8List.sublistView(bytes, 0, end));
    offset += end;
  }
}

/// Where a [BackgroundReader]'s scan is kept as it moves, and found again
/// (S354; KeptScans).
abstract interface class ScanKeeper {
  /// The scan kept of the transcript at [path]; null for none.
  Future<KeptScan?> keptAt(String path);

  /// [reader]'s scan moved: it's kept a few at a time, in one step each.
  void moved(BackgroundReader reader);

  /// Logs [message], a whole read and why.
  void log(String message);
}

/// What [row] keeps, numbers alone (S354): its size encoded, and how many
/// of each it holds, so a log measures what's kept without a line of its
/// transcript.
String keptSize(KeptScan row) {
  final counts = {
    'commands': row.commands.length,
    'stopping': row.stopping?.length,
    'skills': row.skills?.length,
    'told': row.told?.length,
    'pending': row.pending?.length,
    'running': row.open?.length,
    'calls': row.calls?.length,
    'polls': row.polls?.length,
    'cells': row.cells?.length,
    'ended': row.ended?.length,
    'script ends': row.scriptEnds?.length,
  };
  return '${utf8.encode(jsonEncode(row.toJson())).length} bytes: '
      '${[
        for (final MapEntry(:key, :value) in counts.entries)
          if (value != null) '$value $key',
      ].join(', ')}';
}
