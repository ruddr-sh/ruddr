import '../generated/protocol.dart';
import 'launch_reads.dart' show LeftRun;

/// One thing an agent ran beside its turn, from one start of it on, as its
/// transcript tells it (S976): what it is, and its end once that's told. One
/// that starts again after its end is another, under the same id.
final class RanRun {
  RanRun(this.run, {this.command, this.printsTo});

  /// It, as it was told first; its id once it's named.
  LeftRun run;

  /// A command itself, where its words are its agent's own for it, and the file
  /// it prints to, as its agent's record names it.
  final String? command;
  final String? printsTo;

  /// Its end, null for none told; then the tokens it took, and how long it ran,
  /// where its agent says.
  RunEnd? end;
  int? tokens;
  Duration? took;

  /// When its newest turn was over by a subagent's own transcript, where its
  /// agent's may tell no end (S1016; BackgroundReader.noteOver); null for none
  /// told.
  DateTime? overAt;

  String? get id => run.id;
}

/// What an agent ran beside its turns, as the lines of its transcript read so
/// far tell (S976): each subagent, from each of its starts on, and the commands
/// it left running, with what became of each. It's what a call that started a
/// subagent is marked by, wherever its page is, and what a command's view and a
/// run's say once they ended.
///
/// Kept with its transcript's scan ([kept]), so a start reads none of it again.
/// It holds every subagent, and of the commands that ended the newest
/// [_keptCommands]. Plain data, as the scan it's part of.
final class RunLedger {
  RunLedger();

  /// The one [scan] keeps of its transcript, what's [running] by it told from
  /// here on where the ledger doesn't have it under way: empty of all else for a
  /// scan that keeps none.
  ///
  /// One older than its scan, as a server from before S976 leaves it once
  /// someone goes back to it, tells only what had ended (S990): the lines that
  /// one read may have ended the rest, and nothing says so.
  RunLedger.keptIn(KeptScan scan, {Iterable<LeftRun> running = const []}) {
    if (scan.ran case ScannedRuns(:final readTo, :final mark, :final runs)) {
      _take(runs);
      if (readTo != scan.readTo || mark != scan.mark) {
        _runs.removeWhere((ran) => ran.end == null);
      }
    }
    for (final run in running) {
      if (run.id case final id? when !_isUnderWay(id)) started(run);
    }
  }

  bool _isUnderWay(String id) => switch (latest(id)) {
    final ran? => ran.end == null,
    null => false,
  };

  void _take(List<ScannedRun> rows) {
    for (final row in rows) {
      if (row case ScannedRun(wrote: true, :final id?, :final call?)) {
        _wrote[call] = id;
        continue;
      }
      final tookMs = row.tookMs;
      _runs.add(
        RanRun(
            LeftRun(
              id: row.id,
              call: row.call,
              kind: row.subagent
                  ? BackgroundRunKind.subagent
                  : BackgroundRunKind.command,
              words: row.words,
              code: row.code,
              since: row.since,
              agentType: row.agentType,
              model: row.model,
            ),
            command: row.command,
            printsTo: row.printsTo,
          )
          ..end = row.end
          ..tokens = row.tokens
          ..took = tookMs == null ? null : Duration(milliseconds: tookMs)
          ..overAt = row.overAt,
      );
    }
  }

  static const _keptCommands = 64;

  /// How much of a command it keeps, in characters.
  static const commandCut = 2000;

  /// Each start, oldest first.
  final _runs = <RanRun>[];

  Iterable<RanRun> get runs => _runs;

  /// The newest [count] starts of subagents, oldest first.
  List<RanRun> newestSubagents(int count) => [
    for (final ran in _runs.reversed)
      if (ran.run.isSubagent) ran,
  ].take(count).toList().reversed.toList();

  /// What [id] ran as last; null for nothing of that id.
  RanRun? latest(String id) =>
      _runs.reversed.where((ran) => ran.id == id).firstOrNull;

  /// The one call [call] started; null for a call that started none.
  RanRun? startedBy(String call) =>
      _runs.reversed.where((ran) => ran.run.call == call).firstOrNull;

  /// What became of the subagent call [call] started, or wrote to, as that
  /// call's line has it ([ChatItem.ran]); null for one that did neither, and for
  /// one whose subagent has no id known.
  CallRun? runOf(String call) {
    final ran = startedBy(call);
    if (ran == null) {
      return switch (_wrote[call]) {
        final id? => CallRun(id: id, agentType: latest(id)?.run.agentType),
        null => null,
      };
    }
    final id = ran.id;
    return id == null || !ran.run.isSubagent
        ? null
        : CallRun(
            id: id,
            agentType: ran.run.agentType,
            end: ran.end,
            tokens: ran.tokens,
            took: ran.took,
          );
  }

  /// The subagent each call that only wrote to one wrote to, by that call.
  final _wrote = <String, String>{};

  /// Call [call] wrote to subagent [id], which starts no run of its.
  void wrote(String call, String id) => _wrote[call] = id;

  /// [run] started: with the [command] itself and the file it [printsTo], where
  /// it's one whose agent names them.
  void started(LeftRun run, {String? command, String? printsTo}) {
    _runs.add(
      RanRun(
        run,
        command: command == null || command == run.words
            ? null
            : command.length > commandCut
            ? command.substring(0, commandCut)
            : command,
        printsTo: printsTo,
      ),
    );
  }

  /// [run] is under way, or was, since before its transcript's scan kept a
  /// ledger (S990): it's told from here on, once, and nothing where it already
  /// is.
  void startedBefore(LeftRun run) {
    if (run.id case final id? when latest(id) == null) started(run);
  }

  /// The subagent call [call] started, which its turn waited for, goes by [id].
  void named(String call, String id) {
    if (startedBy(call) case final ran? when ran.id == null) {
      ran.run = ran.run.copyWith(id: id);
    }
  }

  /// What [id] ran as last came to [end]: what it [took] and its [tokens] join
  /// what an earlier word of the same end told, as a stop's own does before its
  /// notice.
  void ended(String id, RunEnd end, {int? tokens, Duration? took}) =>
      _end(latest(id), end, tokens: tokens, took: took);

  /// As [ended], for the subagent call [call] started, which may have no id.
  void endedOf(String call, RunEnd end, {int? tokens, Duration? took}) =>
      _end(startedBy(call), end, tokens: tokens, took: took);

  void _end(RanRun? ran, RunEnd end, {int? tokens, Duration? took}) {
    if (ran == null) return;
    ran
      ..end ??= end
      ..tokens ??= tokens
      ..took ??= took;
    if (ran.run.isSubagent) return;
    final over = [
      for (final each in _runs)
        if (!each.run.isSubagent && each.end != null) each,
    ];
    if (over.length > _keptCommands) _runs.remove(over.first);
  }

  /// It, as [scan], its transcript's, keeps it ([KeptScan.ran]).
  ScannedRuns keptWith(KeptScan scan) =>
      ScannedRuns(readTo: scan.readTo, mark: scan.mark, runs: kept);

  /// Each start, and each call that only wrote to a subagent, as it's kept.
  List<ScannedRun> get kept => [
    for (final RanRun(
          :run,
          :command,
          :printsTo,
          :end,
          :tokens,
          :took,
          :overAt,
        )
        in _runs)
      ScannedRun(
        id: run.id,
        call: run.call,
        subagent: run.isSubagent,
        words: run.words,
        code: run.code,
        since: run.since,
        agentType: run.agentType,
        model: run.model,
        command: command,
        printsTo: printsTo,
        end: end,
        tokens: tokens,
        tookMs: took?.inMilliseconds,
        overAt: overAt,
      ),
    for (final MapEntry(key: call, value: id) in _wrote.entries)
      ScannedRun(
        id: id,
        call: call,
        subagent: true,
        since: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        wrote: true,
      ),
  ];
}
