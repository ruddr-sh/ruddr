import 'dart:async';

import '../reads_aside.dart' show CouldNot;
import '../serial.dart';
import 'file_tail.dart';
import 'launch_reads.dart';

/// What an agent's program keeps of one subagent of a session (S975): the
/// [id] it goes by, its own transcript's [path], and what its agent's
/// transcript may leave out of it: its task's words, its kind and its
/// model's id, and what it was [startedBy], a subagent's own id or the
/// session's, each null where its record tells none; the ordinal its own lines
/// start at, [ownFrom], past a copy of its agent's history, null for one that
/// begins with none; and whether it says that it [isOver] (S976).
typedef SubagentRecord = ({
  String id,
  String path,
  String? words,
  String? agentType,
  String? model,
  String? startedBy,
  int? ownFrom,
  bool isOver,
});

/// Where an agent's program keeps a record of its own of each subagent of one
/// session (S975; AgentProgram.subagentRecordsOf), as Claude and Codex do:
/// the subagents they start in turn are filed beside them.
abstract interface class SubagentRecords {
  /// The record of [run], as its call or its id names it; null while it isn't
  /// there, or can't be read.
  Future<SubagentRecord?> of(LeftRun run);

  /// The record of each subagent that one of [calls] started, by that call, as
  /// its own file names it (S976): nothing else is read for it. None of an
  /// agent whose records don't name theirs, as Codex's.
  Future<Map<String, SubagentRecord>> startedBy(Set<String> calls);

  /// Where the lines of [record]'s own begin in its transcript (S976): past the
  /// copy of its agent's history that one of Codex's begins with. 0 for all of
  /// it.
  Future<int> startOf(SubagentRecord record);
}

/// The whole list of what runs under a chat's agent (S975; BackgroundRun),
/// from what its transcript tells runs ([take]) and what each subagent's own
/// adds: what it is, where its agent's transcript doesn't say; the subagents
/// it started and the commands it left running, theirs in turn too; and its
/// own end, where its agent's tells none, as of one of Codex's that failed.
///
/// A subagent's transcript is found as it starts, looked for every
/// [FileTail]'s `existsPoll` for as long as [looksFor], then followed while
/// the subagent is at work and no longer, by the same reader its agent's is
/// read by ([readerOf]): until its agent's transcript tells its end, or its own
/// does ([overAtNow]), which is asked first, as one that's over is read no
/// further (S1016). One its agent gives a task after that is at work again, and
/// followed anew. [changed] tells that [all] may have changed: it's asked at
/// once then, never read from the disk.
///
/// Only what the agent's process started since [since] is there, as of its
/// commands (AgentService.readBackground): an earlier one's ended with it,
/// whatever a transcript says.
final class SubagentRuns {
  SubagentRuns({
    required this.records,
    required this.readerOf,
    required this.since,
    required this._changed,
    this.overAtNow,
    this.looksFor = const Duration(seconds: 10),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// Its subagents' own records; null for an agent whose program keeps none
  /// known: each is as its agent's transcript tells it.
  final SubagentRecords? records;

  /// The reader of a subagent's own transcript.
  final BackgroundReader Function(String path) readerOf;

  /// When the newest turn of the subagent that keeps a record was over, by the
  /// end of its own transcript now ([TranscriptService.overAtNow]), null for one
  /// at work; null for an agent whose own tells each end.
  final Future<DateTime?> Function(SubagentRecord record)? overAtNow;

  final DateTime since;

  /// How long a subagent's own record is looked for after its start: one of a
  /// program that keeps none is as its agent's transcript tells it.
  final Duration looksFor;

  final void Function() _changed;
  final void Function(String message) _log;

  /// What its agent's transcript tells runs, as last taken, each subagent's
  /// node with it.
  var _runs = const <({LeftRun run, _Subagent? subagent})>[];
  var _closed = false;

  /// Takes [runs], all that its agent's transcript tells runs now.
  void take(List<LeftRun> runs) {
    if (_closed) return;
    _runs = _levelOf(runs, _runs);
  }

  /// All that runs, the oldest first: each command left running, and each
  /// subagent at work, once it's known by its id.
  List<LeftRun> get all {
    // Those of one time in the order they're told.
    final all = _listed(_runs).indexed.toList()
      ..sort(
        (a, b) => switch (a.$2.since.compareTo(b.$2.since)) {
          0 => a.$1.compareTo(b.$1),
          final order => order,
        },
      );
    return [for (final (_, run) in all) run];
  }

  /// The own record of each of [all]'s subagents that's found, by its id
  /// (S976).
  Map<String, SubagentRecord> get recordsFound => _recordsIn(_runs);

  static Map<String, SubagentRecord> _recordsIn(
    List<({LeftRun run, _Subagent? subagent})> level,
  ) => {
    for (final (run: _, :subagent) in level)
      if (subagent?.record case final record?) ...{
        record.id: record,
        ..._recordsIn(subagent!.started),
      },
  };

  /// Whether one its agent started ended by its own transcript alone, its
  /// agent's telling it at work still: it's out of [all], and what its agent's
  /// record counts is read again without it (S977).
  bool get endedUntold => _runs.any((it) => it.subagent?.isOver ?? false);

  /// How many subagents' own transcripts it follows now.
  int get followed => _followedIn(_runs);

  static int _followedIn(List<({LeftRun run, _Subagent? subagent})> level) {
    var followed = 0;
    for (final (run: _, :subagent) in level) {
      if (subagent == null) continue;
      if (subagent.tail != null) followed++;
      followed += _followedIn(subagent.started);
    }
    return followed;
  }

  /// Follows none any more.
  void close() {
    _closed = true;
    _end(_runs);
    _runs = const [];
  }

  /// [runs], a transcript's, each subagent with the node it had among [had],
  /// or a new one, whose reads begin; those of the subagents gone end.
  List<({LeftRun run, _Subagent? subagent})> _levelOf(
    List<LeftRun> runs,
    List<({LeftRun run, _Subagent? subagent})> had,
  ) {
    final left = [...had];
    final records = this.records;
    final level = [
      for (final run in runs)
        if (!run.newestAt.isBefore(since))
          (
            run: run,
            subagent: run.isSubagent && records != null
                ? _nodeOf(run, left, records)
                : null,
          ),
    ];
    _end(left);
    return level;
  }

  /// The node of [run] among [had], taken from there, unless it has started
  /// again since, or its agent gave it a task after its own transcript told its
  /// end; else a new one.
  _Subagent _nodeOf(
    LeftRun run,
    List<({LeftRun run, _Subagent? subagent})> had,
    SubagentRecords records,
  ) {
    final at = had.indexWhere(
      (it) =>
          it.subagent != null &&
          it.run.since == run.since &&
          (run.call == null ? it.run.id == run.id : it.run.call == run.call),
    );
    // One an earlier process started, or its own transcript told the end of, is
    // at work since the task it was given.
    var since = run.since.isBefore(this.since) ? run.newestAt : run.since;
    if (at >= 0) {
      final node = had[at].subagent!;
      final over = node.isOver;
      node.run = run;
      if (!over || node.isOver) {
        had.removeAt(at);
        return node;
      }
      since = run.newestAt;
    }
    final node = _Subagent(run, since: since);
    unawaited(_find(node, records));
    return node;
  }

  void _end(List<({LeftRun run, _Subagent? subagent})> level) {
    for (final (run: _, :subagent) in level) {
      if (subagent == null) continue;
      subagent.ended = true;
      _letGoOf(subagent);
    }
  }

  /// Follows [node]'s transcript no more, nor what it started.
  void _letGoOf(_Subagent node) {
    unawaited(node.tail?.close());
    node.tail = null;
    _end(node.started);
    node.started = const [];
  }

  List<LeftRun> _listed(
    List<({LeftRun run, _Subagent? subagent})> level, {
    String? startedBy,
  }) => [
    for (final (:run, :subagent) in level)
      if (subagent == null)
        run.copyWith(startedBy: startedBy)
      else if (!subagent.isOver)
        if (run.id ?? subagent.record?.id ?? subagent.unrecorded
            case final id?) ...[
          run.copyWith(
            id: id,
            since: subagent.since,
            words: run.words ?? subagent.record?.words,
            agentType: subagent.record?.agentType ?? run.agentType,
            model: subagent.record?.model ?? run.model,
            startedBy: startedBy,
          ),
          ..._listed(subagent.started, startedBy: id),
        ],
  ];

  /// Finds [node]'s own record, then follows its transcript.
  Future<void> _find(_Subagent node, SubagentRecords records) async {
    final looked = Stopwatch()..start();
    SubagentRecord? record;
    while (true) {
      try {
        record = await records.of(node.run);
      } on Object catch (error) {
        _log.couldNot('look for a subagent\'s own record', error);
      }
      if (_closed || node.ended) return;
      if (record != null || looked.elapsed >= looksFor) break;
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (_closed || node.ended) return;
    }
    if (record == null) {
      // Its program keeps none: its call names it.
      node.unrecorded = node.run.call;
      _changed();
      return;
    }
    node.record = record;
    _changed();
    final reader = readerOf(record.path);
    final reads = Serial('a subagent\'s reads');
    var owed = false;
    // One read takes all that was written until it begins.
    void read() {
      if (owed) return;
      owed = true;
      unawaited(
        reads.run(() {
          owed = false;
          return _read(node, reader);
        }),
      );
    }

    final tail = node.tail = FileTail(record.path, log: _log);
    tail.lines.listen((_) => read());
    // What it held before the tail followed it.
    await tail.caughtUp();
    read();
  }

  /// Reads on what [node]'s own transcript tells, by [reader].
  Future<void> _read(_Subagent node, BackgroundReader reader) async {
    if (_closed || node.ended || node.isOver) return;
    final LeftRunning left;
    try {
      final over = await overAtNow?.call(node.record!);
      if (_closed || node.ended) return;
      if (over != null) node.overAt = over;
      if (node.isOver) {
        // Its agent's transcript may never tell that end.
        _letGoOf(node);
        _changed();
        return;
      }
      left = await reader.left();
    } on Object catch (error) {
      _log.couldNot('read a subagent\'s transcript', error);
      return;
    }
    if (_closed || node.ended || node.isOver) return;
    node.started = _levelOf(left.runs, node.started);
    _changed();
  }
}

/// One subagent at work, as [SubagentRuns] follows it.
final class _Subagent {
  _Subagent(this.run, {required this._since});

  /// It, as its agent's transcript told it last.
  LeftRun run;

  /// Since when it's at work: its start, or the task its agent gave it once its
  /// own transcript had told its end, read before that task came or after it, as
  /// once the server started again (S977).
  DateTime get since => switch (overAt) {
    final at? when !at.isBefore(_since) => run.newestAt,
    _ => _since,
  };
  final DateTime _since;

  SubagentRecord? record;

  /// What it goes by with no record of its own: the id of its call.
  String? unrecorded;

  /// Its own transcript's tail, while it's at work.
  FileTail? tail;

  /// What it left running and the subagents it started, as its own transcript
  /// told last.
  List<({LeftRun run, _Subagent? subagent})> started = const [];

  /// When its newest turn was over, by its own transcript.
  DateTime? overAt;

  /// Whether its agent's transcript told its end.
  var ended = false;

  /// Whether its own transcript told its end since the newest task its agent
  /// gave it.
  bool get isOver => switch (overAt) {
    final at? => !at.isBefore(run.newestAt),
    null => false,
  };
}
