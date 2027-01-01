import '../agents/effort_slugs.dart';
import '../generated/protocol.dart'
    show BackgroundRunKind, KeptScan, RunEnd, RunEnding, ScannedCommand;
import '../one_line.dart';
import '../transcripts/adapter.dart' show entryTime, jsonObject, stringOf;
import '../transcripts/chat_addresses.dart' show ShellSaid;
import '../transcripts/chat_tokens.dart';
import '../transcripts/chat_work.dart';
import '../transcripts/launch_reads.dart';
import '../transcripts/run_ledger.dart';
import 'antigravity_adapter.dart'
    show
        AntigravityAdapter,
        antigravityTaskEnds,
        antigravityTaskLeft,
        antigravityWrites;

/// The choices an Antigravity conversation's transcript names it ran with
/// (S259; launchNamedIn): the model its newest step of its model's ran on,
/// by its slug, with its effort where the slug names one
/// ([EffortSlugs.split]), as its adapter reads it. It names no permission
/// mode.
final class AntigravityChoices implements ChoicesReader {
  ({String model, String? effort})? _ranOn;

  @override
  DateTime? at;

  @override
  LaunchChoices? take(String line) {
    if (!line.contains('"PLANNER_RESPONSE"')) return null;
    final json = jsonObject(line);
    if (json?['type'] != 'PLANNER_RESPONSE') return null;
    final slug = stringOf(json?['model']);
    if (slug == null || slug.isEmpty) return null;
    _ranOn = EffortSlugs.split(slug);
    at = entryTime(json?['created_at']);
    return named;
  }

  @override
  LaunchChoices get named => (
    model: _ranOn?.model,
    effort: _ranOn?.effort,
    permissionMode: null,
  );
}

/// What a step of Antigravity's model, [line], tells of its work (S130,
/// S387; workOf): the file each of its calls that writes one names
/// ([antigravityWrites]) by its full `Path`, and the file any of them names
/// so (S741), at its step's time, each call and its files as its adapter
/// reads them ([AntigravityAdapter.callsOf],
/// [AntigravityAdapter.filesOf]). The step that calls it names no result,
/// so the call itself tells the write, as Claude's do; nor does a call
/// name a folder of agy's recordings: its conversation's folder is its
/// chat's. Null for any other line.
LineWork? antigravityWork(String line) {
  if (!line.contains('"PLANNER_RESPONSE"') || !line.contains('"Path"')) {
    return null;
  }
  final json = jsonObject(line);
  if (json == null || json['type'] != 'PLANNER_RESPONSE') return null;
  final wrote = <String>[];
  final touched = <String>[];
  for (final (:tool, :args, index: _) in AntigravityAdapter.callsOf(json)) {
    for (final path
        in AntigravityAdapter.filesOf(tool, args) ?? const <String>[]) {
      if (!isFullPath(path)) continue;
      touched.add(path);
      if (antigravityWrites.contains(tool)) wrote.add(path);
    }
  }
  if (touched.isEmpty) return null;
  return (
    wrote: wrote,
    touched: touched,
    worked: const [],
    ownFolder: false,
    at: entryTime(json['created_at']),
  );
}

/// What a step of an Antigravity conversation says of the shell commands it ran
/// (S1027; ShellSaid): each `run_command` its model called, and what a call's own
/// step gave back, by the id the two share ([AntigravityAdapter.callIdOf]).
List<ShellSaid> antigravityShellSaid(String line) {
  final json = jsonObject(line);
  final step = json?['step_index'];
  if (json == null || step is! int) return const [];
  return switch (json['type']) {
    'PLANNER_RESPONSE' => [
      for (final (:index, :tool, :args) in AntigravityAdapter.callsOf(json))
        if (args['CommandLine'] case final String command
            when tool == 'run_command')
          (
            call: AntigravityAdapter.callIdOf(step + 1 + index),
            command: command,
            printed: null,
            goesOnAs: null,
          ),
    ],
    'GENERIC' => [
      if (json['content'] case final String printed)
        (
          call: AntigravityAdapter.callIdOf(step),
          command: null,
          printed: printed,
          goesOnAs: null,
        ),
    ],
    _ => const [],
  };
}

/// What a step of Antigravity's model (S259; AntigravityAdapter) tells of
/// its request (S357): the tokens it sent, those its cache gave, and its
/// output, together, keyed by its step's id; null for any other line, or
/// a step that counts none.
LineTokens? antigravityTokens(String line) {
  if (!line.contains('"PLANNER_RESPONSE"')) return null;
  final json = jsonObject(line);
  final step = json?['step_index'];
  final created = stringOf(json?['created_at']);
  if (json?['type'] != 'PLANNER_RESPONSE' || step is! int || created == null) {
    return null;
  }
  final usage = AntigravityAdapter.usageOf(json!);
  final tokens = usage == null ? 0 : usage.input + usage.output;
  if (tokens <= 0) return null;
  return RequestRead(
    key: AntigravityAdapter.idOf(created, step),
    at: entryTime(created),
    tokens: tokens,
  );
}

/// The commands an Antigravity agent left running past their call's wait
/// (S732's probe, on 1.6.4), as its transcript at [path] tells them: a
/// command still running once its call's `WaitMsBeforeAsync` is over goes on
/// as a task of agy's own, its result's step `RUNNING` and naming the task,
/// "Tool is running as a background task with task id: …", with the command
/// after it. Its agent ends its turn on that, "Waiting for the command to
/// finish.", hc saying it works still, until a message of agy's own tells
/// the task's end ([antigravityTaskEnds]), or its notice, as the session is
/// back, that every task was stopped.
///
/// Its subagents (`invoke_subagent`) are none of them: how its transcript
/// names one, and tells its end, isn't known (S974).
final class AntigravityTasks extends BackgroundReader {
  AntigravityTasks(String path) : super(path, _TaskScan());
}

/// What [AntigravityTasks] has read.
final class _TaskScan extends TranscriptScan {
  /// The ones running, by their tasks, oldest first.
  final _running = <String, LeftRun>{};

  /// Each it ran, and how it ended (S976).
  var _ran = RunLedger();

  static final _needles = ScanNeedles([
    '"RUNNING"',
    'Task id ',
    'background tasks have been stopped',
  ]);

  static final _allStopped = RegExp(
    r'^\[Message\] .*? sender=system .*? content=\[Notice\] All your '
    r'subagents and background tasks have been stopped',
    multiLine: true,
  );

  @override
  String get reading => 'antigravity 1';

  @override
  KeptScan kept(KeptScan row) => row.copyWith(
    commands: [
      for (final MapEntry(key: task, value: run) in _running.entries)
        ScannedCommand(
          task: task,
          command: run.words,
          code: run.code,
          since: run.since,
        ),
    ],
    ran: _ran.keptWith(row),
  );

  @override
  void restore(KeptScan row) {
    _running.clear();
    for (final ScannedCommand(:task, :command, :code, :since) in row.commands) {
      if (task == null) continue;
      _running[task] = _run(task, words: command, code: code, since: since);
    }
    _ran = RunLedger.keptIn(row, running: _running.values);
  }

  static LeftRun _run(
    String task, {
    required String? words,
    required bool? code,
    required DateTime since,
  }) => LeftRun(
    id: task,
    kind: BackgroundRunKind.command,
    words: words,
    code: code,
    since: since,
  );

  @override
  Iterable<LeftRun> get runs => _running.values;

  @override
  RunLedger get ran => _ran;

  @override
  ScanNeedles get needles => _needles;

  @override
  void read(String line) {
    final json = jsonObject(line);
    final content = stringOf(json?['content']);
    if (json == null || content == null) return;
    switch (json['type']) {
      case 'GENERIC' when json['status'] == 'RUNNING':
        if (antigravityTaskLeft(content)
            case (
                  :final task,
                  :final command,
                  :final log,
                )?) {
          _ran.started(
            _running[task] = _run(
              task,
              words: oneLine(command),
              code: true,
              since: entryTime(json['created_at']),
            ),
            command: command,
            printsTo: log,
          );
        }
      case 'SYSTEM_MESSAGE':
        for (final (:task, :finished, :exitCode) in antigravityTaskEnds(
          content,
        )) {
          _running.remove(task);
          _ran.ended(
            task,
            finished
                ? RunEnd(
                    how: (exitCode ?? 0) == 0
                        ? RunEnding.done
                        : RunEnding.failed,
                    at: entryTime(json['created_at']),
                    exitCode: exitCode,
                  )
                // Its terminal's end took it.
                : RunEnd(how: RunEnding.restart),
          );
        }
        if (_allStopped.hasMatch(content)) {
          for (final task in _running.keys) {
            _ran.ended(task, RunEnd(how: RunEnding.restart));
          }
          _running.clear();
        }
    }
  }
}
