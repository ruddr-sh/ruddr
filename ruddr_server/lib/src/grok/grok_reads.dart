import 'package:toml/toml.dart';

import '../agents/settings_file.dart';
import '../generated/protocol.dart'
    show BackgroundRunKind, KeptScan, ScannedCommand, ScannedWake;
import '../one_line.dart';
import '../transcripts/adapter.dart' show entryTime, jsonObject, stringOf;
import '../transcripts/chat_tokens.dart';
import '../transcripts/chat_work.dart';
import '../transcripts/entry.dart';
import '../transcripts/launch_reads.dart';
import 'grok_adapter.dart';
import 'grok_goals.dart' show grokLoopCommandOf;
import 'grok_models.dart';

/// The choices a Grok session's transcript names it ran with (S317;
/// launchNamedIn), from its end: what its session runs on, its newest
/// `runs_on` line's model and effort (GrokMirror), a pick's too, as its
/// adapter reads it. It names no permission mode.
final class GrokChoices implements ChoicesReader {
  ({String model, String effort})? _runsOn;

  @override
  DateTime? at;

  @override
  LaunchChoices? take(String line) {
    if (!line.contains('"grok":"runs_on"')) return null;
    if (const GrokAdapter().parse(line) case RunsOnEntry(
      :final model,
      :final effort,
    )) {
      _runsOn = (model: model, effort: effort);
      at = entryTime(jsonObject(line)?['at']);
      return named;
    }
    return null;
  }

  @override
  LaunchChoices get named => (
    model: _runsOn?.model,
    effort: _runsOn?.effort,
    permissionMode: null,
  );
}

/// Grok's own config at [path], `config.toml` in its home: its `[models]`
/// table's keys whose values are strings, as TOML reads them.
SettingsFile<Map<String, String>> grokConfigFile(
  String? path, {
  void Function(String message)? log,
}) => SettingsFile(path: path, parse: grokModels, empty: const {}, log: log);

/// The keys of the `[models]` table of [text], a TOML file such as Grok's
/// `config.toml`, whose values are strings. Throws [TomlException] for a
/// text that isn't TOML, as a file still being written can be, so that none
/// of it counts.
Map<String, String> grokModels(String text) => {
  if (TomlDocument.parse(text).toMap()['models'] case final Map models)
    for (final MapEntry(:key, :value) in models.entries)
      if (key is String && value is String) key: value,
};

/// Grok's own settings (S98, S318), its `config.toml`, which every launch
/// that names a model or an effort, each `/model` and each `/effort`
/// writes (design page 58, Your default): its `[models]` table's
/// `default`, the model with the settings Grok's picker names it with, as
/// `gpt-6-luna[fast=false]`, its model the id its list names it by, its
/// context with it where it names one, `grok-4.7[context=500k]` for
/// `grok-4.7[context=500k,fast=false]` (GrokModels.listedIdOf; S499); and
/// its `default_reasoning_effort`. It gives no context window.
final class GrokSettings implements AgentSettings {
  GrokSettings(this.file);

  final SettingsFile<Map<String, String>> file;

  @override
  String? get path => file.path;

  @override
  String? get model => switch (settingText(file.current['default'])) {
    final model? => GrokModels.listedIdOf(model),
    null => null,
  };

  @override
  String? effortOf(String? model) =>
      settingText(file.current['default_reasoning_effort']);

  @override
  int? windowOf(String? model) => null;
}

/// The calls of Grok's that write a file, by their tool as its reader's
/// line names it (S387's probe on Grok 2.0.9): `editToolCall`, which wrote
/// a new file and edited it, and `deleteToolCall`, which removed it, each
/// by its `path`.
const grokWrites = {'editToolCall', 'deleteToolCall'};

/// What Grok's [line], its reader's (GrokMirror), tells of its work (S130,
/// S387; workOf): the file each of its calls that writes one names
/// ([grokWrites]) by its full `path`, the file any call of its names so
/// (S741), and the folder its shell's call ran in, its `workingDirectory`,
/// else its session's own, its chat's (LineWork.ownFolder), as Grok 4.7's
/// calls on 2.0.21 name none (S505's recording; S507), each at its call's
/// time, the call as its adapter reads it ([GrokAdapter.callOf]). Its store
/// writes a call once it ended, and its line names no result (grok/p2 B),
/// so the call itself tells the write, as Claude's do. Null for any other
/// line.
LineWork? grokWork(String line) {
  if (!line.contains('"toolCall"')) return null;
  final json = jsonObject(line);
  if (json == null || json['type'] != 'toolCall') return null;
  final (:tool, :args, :file) = GrokAdapter.callOf(json);
  final wrote = [
    if (grokWrites.contains(tool) && file != null && isFullPath(file)) file,
  ];
  final touched = [if (file != null && isFullPath(file)) file];
  final shell = tool == 'shellToolCall';
  final named = shell ? args['workingDirectory'] : null;
  final worked = [if (named is String && isFullPath(named)) named];
  // One that names no folder runs in its session's own.
  final ownFolder = shell && named == null;
  if (touched.isEmpty && worked.isEmpty && !ownFolder) return null;
  return (
    wrote: wrote,
    touched: touched,
    worked: worked,
    ownFolder: ownFolder,
    at: entryTime(json['at']),
  );
}

/// What a line of a Grok chat's transcript, as the server writes it
/// (GrokMirror), tells of its requests (S357): a turn's line, at its end,
/// the input tokens of all its model's calls, its `usage.json` giving no
/// output, keyed by the line's id, none for a turn that counts none, with
/// how many messages went in before it, as its `sent` counts them
/// ([TurnRead]), which go by when the turn began; and a message's line,
/// `userText`, yours, or `notice`, Grok's own (S429), its going in
/// ([MessageIn]): the reader may write the next turn's message before the
/// line of the turn before, which its rest writes, so a sum takes its
/// messages by count and time, never by where their lines stand. Null for
/// any other line.
LineTokens? grokTokens(String line) {
  if (line.contains('"userText"') || line.contains('"notice"')) {
    return switch (jsonObject(line)) {
      {'type': 'userText' || 'notice', 'at': final String at}
          when DateTime.tryParse(at) != null =>
        MessageIn(DateTime.parse(at).toUtc()),
      _ => null,
    };
  }
  if (!line.contains('"grok":"turn"')) return null;
  final json = jsonObject(line);
  if (json?['grok'] != 'turn') return null;
  return TurnRead(
    key: stringOf(json?['id']),
    sent: switch (json?['sent']) {
      final int sent => sent,
      _ => null,
    },
    at: entryTime(json?['at']),
    tokens: switch (json?['tokens']) {
      final int tokens when tokens > 0 => tokens,
      _ => 0,
    },
  );
}

/// The commands and subagents a Grok agent left running in the background
/// that haven't reported back, as its transcript at [path], the server's
/// own (GrokMirror), tells (S453's probe of Grok 2.0.15; other-agents.md,
/// *What it leaves running past its turn*): a call whose result left a
/// task running, its line naming that task (`background`), its shell's
/// command asked to run in the background or past its `block_until_ms`,
/// or its Task's subagent run in the background, runs from that call until
/// the notice of its end, a notice of Grok's own that names that call's
/// line and what `ended` (S429), or an await whose result saw it end
/// (`ends`), as Grok takes the end of one it awaited with no notice after.
/// A match of a watched command's output, or a worker's message, ends
/// none. A command Grok stops with its shell's `kill` ends at the notice
/// that tells it so, or at the await after it; one its process's end
/// killed at the first message after a resume, whose reminder names it
/// (S541). Grok's loop runs as a background command its loop skill
/// watches the output of for its pattern, `^AGENT_LOOP_TICK_` or
/// `^AGENT_LOOP_WAKE_` (S530): that one is its wake, as Claude's
/// ScheduleWakeup's is, which a resume drops and Ruddr sets again (S541;
/// TerminalRec.owesLoop), never a command a restart asks it to run again,
/// due its interval or its own pace's `sleep` after its call.
///
/// Each one's command is its call's summary, as its adapter draws the call
/// (GrokAdapter): a shell's command, as code, a subagent's description, as
/// words; and its time the call's. A subagent's kind and its model are its
/// call's arguments' (S975); one its turn waits for isn't written until it
/// ended, so none tells it at work. One a restart ended, whose end its store
/// never tells, is the record's to drop (AgentService.readBackground): the
/// process that ran it is gone.
final class GrokCommands extends BackgroundReader {
  GrokCommands(String path) : super(path, _GrokScan());
}

/// What [GrokCommands] has read.
final class _GrokScan extends TranscriptScan {
  /// The ones running, by their calls' lines' ids, oldest first.
  final _running = <String, LeftRun>{};

  /// Its loops' commands running, its wakes (S541), by their calls'
  /// lines' ids, oldest first: each its task, when it's first due, and
  /// when its call was made.
  final _wakes = <String, ({String task, DateTime due, DateTime since})>{};

  /// The task each running one's call left, by that call's line's id.
  final _tasks = <String, String>{};

  /// The calls whose task ended, by their lines' ids, and those tasks: a
  /// call's line its reader gives again after its end, as it does once
  /// what it writes of the call changed, the server's first follow after
  /// S453 included, comes after the notice that ended it, and starts
  /// nothing.
  final _endedCalls = <String>{};
  final _endedTasks = <String>{};

  static const _adapter = GrokAdapter();

  static final _needles = ScanNeedles(['"background"', '"ended"', '"ends"']);

  /// A change of what Grok's mirror writes of a call or a notice gives it
  /// another, so a start reads the transcript whole again, its ends with
  /// it, as those lines given again come after the notices that ended
  /// them; 2 since its loops' commands read as its wakes, and a resume's
  /// reminder ends what it names killed (S541).
  @override
  String get reading => 'grok 2';

  @override
  KeptScan kept(KeptScan row) => row.copyWith(
    commands: [
      for (final MapEntry(key: call, value: run) in _running.entries)
        ScannedCommand(
          call: call,
          task: _tasks[call],
          command: run.words,
          code: run.code,
          since: run.since,
          subagent: run.isSubagent,
          agentType: run.agentType,
          model: run.model,
        ),
    ],
    wakes: [
      for (final MapEntry(key: call, value: (:task, :due, :since))
          in _wakes.entries)
        ScannedWake(task: task, call: call, due: due, since: since),
    ],
  );

  /// Whether [row] tells of each it holds running whether it's a subagent
  /// (S975): one kept before reads its transcript whole.
  @override
  bool marksKept(KeptScan row) =>
      row.commands.every((command) => command.subagent != null);

  @override
  void restore(KeptScan row) {
    _running.clear();
    _wakes.clear();
    _tasks.clear();
    _endedCalls.clear();
    _endedTasks.clear();
    for (final wake in row.wakes ?? const <ScannedWake>[]) {
      if (wake case ScannedWake(:final call?, :final task?, :final due?)) {
        _wakes[call] = (task: task, due: due, since: wake.since);
        _tasks[call] = task;
      }
    }
    for (final scanned in row.commands) {
      final call = scanned.call;
      if (call == null) continue;
      _running[call] = LeftRun(
        id: call,
        call: call,
        kind: scanned.subagent ?? false
            ? BackgroundRunKind.subagent
            : BackgroundRunKind.command,
        words: scanned.command,
        code: scanned.code,
        since: scanned.since,
        agentType: scanned.agentType,
        model: scanned.model,
      );
      if (scanned.task case final task?) _tasks[call] = task;
    }
  }

  @override
  Iterable<LeftRun> get runs => _running.values;

  /// Its loops' commands running, each due its interval or its own pace's
  /// `sleep` after its call (S541): a resume drops each.
  @override
  Iterable<PendingWake> get wakes => [
    for (final (task: _, :due, :since) in _wakes.values)
      (cron: null, due: due, since: since),
  ];

  @override
  ScanNeedles get needles => _needles;

  @override
  void read(String line) {
    final json = jsonObject(line);
    // The tasks a line ends (`ends`): an await's that saw them end, a
    // notice's of a loop's end, and those a resume's reminder names killed
    // on the message it rides (S541).
    if (json?['ends'] case final List<Object?> ends) {
      for (final task in ends.whereType<String>()) {
        _endTask(task);
      }
    }
    switch (json) {
      case {'type': 'toolCall', 'id': final String call}:
        if (json['background'] case final String task when task.isNotEmpty) {
          _start(call, task, json, line);
        }
      case {'type': 'notice', 'call': final String call, 'ended': Map()}:
        _endCall(call);
    }
  }

  /// [task], left running by the call whose line, [json], is [line], by
  /// its id [call]: running from that call, unless it ended already, or
  /// it runs already, as a line given again tells.
  void _start(
    String call,
    String task,
    Map<String, Object?> json,
    String line,
  ) {
    if (_running.containsKey(call) ||
        _wakes.containsKey(call) ||
        _endedCalls.contains(call) ||
        _endedTasks.contains(task)) {
      return;
    }
    if (grokLoopCommandOf(GrokAdapter.callOf(json).args) case (
      wake: _,
      :final seconds,
    )) {
      final since = entryTime(json['at']);
      _wakes[call] = (
        task: task,
        due: since.add(Duration(seconds: seconds ?? 0)),
        since: since,
      );
      _tasks[call] = task;
      return;
    }
    final (:tool, :args, file: _) = GrokAdapter.callOf(json);
    final (:command, :code) = switch (_adapter.parse(line)) {
      ItemEntry(:final item) when item.toolSummary != null => (
        command: item.toolSummary,
        code: item.toolSummaryCode ?? false,
      ),
      _ => switch (args['command']) {
        final String command => (command: oneLine(command), code: true),
        _ => (command: null, code: false),
      },
    };
    final subagent = tool == 'taskToolCall';
    _running[call] = LeftRun(
      id: call,
      call: call,
      kind: subagent ? BackgroundRunKind.subagent : BackgroundRunKind.command,
      words: command,
      code: code,
      since: entryTime(json['at']),
      agentType: subagent ? _typeOf(args['subagentType']) : null,
      model: subagent ? stringOf(args['model']) : null,
    );
    _tasks[call] = task;
  }

  /// The kind [type] tells a subagent is, as its call's arguments give it, a
  /// message with one field, the kind, which holds its name for one of your
  /// own; null for `unspecified`, as none was asked for.
  static String? _typeOf(Object? type) => switch (type) {
    final Map<dynamic, dynamic> type when type.length == 1 => switch ((
      type.keys.single,
      type.values.single,
    )) {
      ('unspecified', _) => null,
      (_, {'name': final String name}) => name,
      (final kind, _) => stringOf(kind),
    },
    _ => null,
  };

  /// The end of the task the call whose line's id is [call] left running.
  void _endCall(String call) {
    _endedCalls.add(call);
    if (_tasks.remove(call) case final task?) _endedTasks.add(task);
    _running.remove(call);
    _wakes.remove(call);
  }

  /// The end of [task], as an await saw it.
  void _endTask(String task) {
    _endedTasks.add(task);
    final call = [
      for (final MapEntry(key: call, value: held) in _tasks.entries)
        if (held == task) call,
    ].firstOrNull;
    if (call != null) _endCall(call);
  }
}
