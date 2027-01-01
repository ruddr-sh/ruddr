import 'dart:convert';
import 'dart:io';

import '../agents/taught_skills.dart';
import '../generated/protocol.dart';
import '../one_line.dart';
import '../transcripts/adapter.dart';
import '../transcripts/chat_addresses.dart' show ShellSaid;
import '../transcripts/chat_tokens.dart';
import '../transcripts/chat_work.dart';
import '../transcripts/launch_reads.dart';
import '../transcripts/run_ledger.dart';
import 'claude_adapter.dart' show ClaudeAdapter, toolFilesOf, toolWordsOf;
import 'claude_run_ends.dart';

// What Claude Code's transcript tells beside its items (S180): its
// work, its choices and its background tasks, read as before the
// agents' contract.

/// The calls of Claude Code's that write a file, with the key of their
/// input that names it.
const claudeWrites = {
  'Write': 'file_path',
  'Edit': 'file_path',
  'MultiEdit': 'file_path',
  'NotebookEdit': 'notebook_path',
};

/// The calls of Claude Code's that name a file ([toolFilesOf]): those that
/// write one, Read, and Artifact.
final _claudeTouches = {...claudeWrites.keys, 'Read', 'Artifact'};

/// What Claude Code's [line] tells of its work (S130; workOf): the file
/// of each Write, Edit, MultiEdit and NotebookEdit call, those any call of
/// its names ([toolFilesOf]; S741), and the folder the line was written in,
/// its `cwd`.
LineWork? claudeWork(String line) {
  final worked = <String>[];
  if (cwdField.firstMatch(line) case final match?) {
    if (stringIn(match[1]!) case final cwd? when isFullPath(cwd)) {
      worked.add(cwd);
    }
  }
  final wrote = <String>[];
  final touched = <String>[];
  if (line.contains('"tool_use"') &&
      _claudeTouches.any((name) => line.contains('"$name"'))) {
    final json = jsonObject(line);
    final message = json?['message'];
    final content = message is Map ? message['content'] : null;
    if (json?['type'] == 'assistant' && content is List) {
      for (final block in content.whereType<Map>()) {
        final name = block['name'];
        final input = block['input'];
        if (block['type'] != 'tool_use' || input is! Map) continue;
        touched.addAll(toolFilesOf(stringOf(name), input).where(isFullPath));
        if (input[claudeWrites[name]] case final String path
            when isFullPath(path)) {
          wrote.add(path);
        }
      }
    }
  }
  if (worked.isEmpty && wrote.isEmpty && touched.isEmpty) return null;
  return (
    wrote: wrote,
    touched: touched,
    worked: worked,
    ownFolder: false,
    at: lineTimeOf(line),
  );
}

/// What Claude Code's [line] says of the shell commands it ran (S1027;
/// ShellSaid): a Bash call's, and what any call gave back, by the call's id.
List<ShellSaid> claudeShellSaid(String line) {
  if (!line.contains('"tool_use"') && !line.contains('"tool_result"')) {
    return const [];
  }
  final message = jsonObject(line)?['message'];
  final content = message is Map ? message['content'] : null;
  return [
    if (content is List)
      for (final block in content.whereType<Map>())
        ?switch (block) {
          {
            'type': 'tool_use',
            'name': 'Bash',
            'id': final String call,
            'input': {'command': final String command},
          } =>
            (call: call, command: command, printed: null, goesOnAs: null),
          {'type': 'tool_result', 'tool_use_id': final String call} => (
            call: call,
            command: null,
            printed: ClaudeAdapter.resultText(block['content']),
            goesOnAs: null,
          ),
          _ => null,
        },
  ];
}

/// What Claude's reply [line] tells of its request (S357): its input,
/// cache and output tokens together, by its message's id, which each of
/// its blocks' lines repeats with its usage; null for a line that is no
/// reply, or one that counts none, as an error Claude Code writes itself.
LineTokens? claudeTokens(String line) {
  if (!line.contains('"usage"') || !line.contains('"assistant"')) return null;
  final json = jsonObject(line);
  final message = json?['message'];
  if (json?['type'] != 'assistant' || message is! Map) return null;
  final usage = ClaudeAdapter.usageOf(message);
  if (usage == null || usage.input + usage.output <= 0) return null;
  return RequestRead(
    key: stringOf(message['id']),
    at: lineTimeOf(line),
    tokens: usage.input + usage.output,
  );
}

/// What Claude's reply [line] names of its model and effort, or null for a
/// line that is no reply, or one Claude made up for a line of its own
/// (`<synthetic>`).
({String? model, String? effort})? claudeReply(String line) {
  if (!line.contains('"assistant"')) return null;
  final json = jsonObject(line);
  final message = json?['message'];
  if (json?['type'] != 'assistant' || message is! Map) return null;
  final answered = stringOf(message['model']);
  if (answered == null || answered.isEmpty || answered.startsWith('<')) {
    return null;
  }
  return (
    model: stringOf(json?['requestedModel']) ?? answered,
    effort: stringOf(json?['effort']),
  );
}

/// The permission mode Claude's `permission-mode` [line] names, or null.
String? claudeMode(String line) {
  if (!line.contains('"permission-mode"')) return null;
  final json = jsonObject(line);
  if (json?['type'] != 'permission-mode') return null;
  return stringOf(json?['permissionMode']);
}

/// What Claude's transcript names of its choices, from its end (S48's
/// probe on Claude Code 2.1.322; launchNamedIn): its latest reply's model,
/// as asked (`requestedModel`), else as it answered (`message.model`), and
/// that reply's `effort`, then its latest `permission-mode` line's mode.
final class ClaudeChoices implements ChoicesReader {
  ({String? model, String? effort})? _reply;
  String? _mode;

  @override
  DateTime? at;

  @override
  LaunchChoices? take(String line) {
    if (_reply == null) {
      if (claudeReply(line) case final reply?) {
        _reply = reply;
        at = jsonTimeOf(jsonObject(line));
      }
    }
    _mode ??= claudeMode(line);
    return _reply != null && _mode != null ? named : null;
  }

  @override
  LaunchChoices get named =>
      (model: _reply?.model, effort: _reply?.effort, permissionMode: _mode);
}

/// What begins the text of a skill Claude Code loaded, before the skill's
/// folder (S289, read on Claude Code 2.1.333): this mark and the folder
/// on its first line, a blank line, then the skill's body, its file after
/// its front matter.
const skillFolderMark = 'Base directory for this skill: ';

/// The skill whose text, as Claude Code loaded it, is [text]: its folder,
/// and the hash of its body, trimmed (TaughtSkills.hashOf), as
/// TaughtSkills.bodyOf reads its file; null for a text that is no skill's.
({String folder, String hash})? heldSkillOf(String text) {
  if (!text.startsWith(skillFolderMark)) return null;
  final end = text.indexOf('\n');
  final folder = text
      .substring(skillFolderMark.length, end < 0 ? text.length : end)
      .trim();
  if (folder.isEmpty) return null;
  final body = end < 0 ? '' : text.substring(end).trim();
  return (folder: folder, hash: TaughtSkills.hashOf(body));
}

/// The name Claude's Skill tool loads the skill in [folder] by,
/// `<plugin>:<skill>` (S289, read on Claude Code 2.1.333): its plugin's
/// manifest's name, the plugin's folder two up from the skill's, and the
/// skill's folder's; null for a manifest that names none. A manifest it
/// can't read throws.
Future<String?> pluginSkillNameOf(String folder) async {
  final skill = Directory(folder);
  final manifest = jsonDecode(
    await File(
      '${skill.parent.parent.path}/.claude-plugin/plugin.json',
    ).readAsString(),
  );
  if (manifest case {'name': final String plugin}) {
    return '$plugin:${folder.substring(folder.lastIndexOf('/') + 1)}';
  }
  return null;
}

/// The background tasks a Claude agent started that haven't ended, as its
/// transcript at [path] tells (SPEC §8.6; S39's probe on Claude Code
/// 2.1.319, S39b's on 2.1.321, S58's on 2.1.322): a Bash call run in the
/// background names its task in its result, `toolUseResult.backgroundTaskId`,
/// and the agent takes the task's `<task-notification>`, naming it by
/// `<task-id>`, once it ended, as a user line at rest or a queued command
/// mid-turn. A task the agent stops with TaskStop gets no notification: it
/// ends with that call's result, which names it in `toolUseResult.task_id`.
///
/// Each task's command is its Bash call's summary, as a running call's is
/// (toolSummary), and its time the call's: the call is among the agent's
/// newest Bash calls when its result names the task, at once for one run in
/// the background, and once Ctrl+B sends a running one there.
///
/// A Monitor and a background Agent are tasks too (S452's probe, on Claude
/// Code 2.1.346): a Monitor's result names its task in
/// `toolUseResult.taskId`, a background Agent's in `agentId` (`isAsync`),
/// each its call's summary as its card's. Each ends with a notice of its
/// task as a Bash task does, one that says its `<status>`: a Monitor's
/// notice of each line its command prints says none, and ends nothing.
///
/// A subagent is at work from its Agent call, whether the turn waits for it
/// or not (S975): one it waits for until its call's result, which an
/// interrupt writes too, one in the background as any task is. Its agent
/// starts one that ended again by a message (S975's probe, on 2.1.358): a
/// SendMessage's result names it, `resumedAgentId`, and its next end's notice
/// says the same `<task-id>`. A subagent's own transcript tells what it
/// started by the same lines.
///
/// The same read tells the skills its session holds (S289), as Claude Code
/// 2.1.333 writes them: a skill it loads, by its Skill tool or a slash
/// command, is a meta user line whose text is the skill's
/// ([heldSkillOf]), and a compaction puts the copies it holds back in an
/// `invoked_skills` attachment, each skill's `content` that same text. The
/// newest of each skill's, by its folder, is the one it holds, in its
/// context since the newest line that put it there, its load or a
/// compaction's put back (L348); a subagent's is its own. And so do the
/// lines that told it a skill changed since it loaded it (TaughtSkills
/// .changedLine): the server's typed note's, as Claude took it, at rest
/// or mid-turn, its paste marks put back as sent (sentText).
///
/// And so do the wakes its agent set for itself that haven't come (S452's
/// probe, on Claude Code 2.1.346): a ScheduleWakeup's, its result naming
/// when it's due (`toolUseResult.scheduledFor`), until a loop's fire at or
/// after then (a `scheduled_task_fire` of `taskKind` loop, which names no
/// call of its) or a ScheduleWakeup that stops the loop, which cancels each
/// of them; and a CronCreate's, by the id its result names, until its
/// CronDelete's result names it, or, for one that fires once, its fire,
/// which names it (`taskId`).
final class BackgroundTasks extends BackgroundReader {
  BackgroundTasks(String path) : super(path, _TaskScan());
}

/// What [BackgroundTasks] has read.
final class _TaskScan extends TranscriptScan {
  /// The tasks that haven't ended, by task id, oldest first.
  final _running = <String, LeftRun>{};

  /// The agent's newest Bash, Monitor and Agent calls, by call id, at most
  /// [_keptCalls].
  final _calls = <String, LeftRun>{};
  static const _keptCalls = 64;

  /// The agent's Agent calls whose result hasn't come, by call id: the
  /// subagents its turn waits for, and one being sent to the background.
  final _waited = <String, LeftRun>{};

  /// The ids of the agent's TaskStop and CronDelete calls whose result
  /// hasn't come yet.
  final _stops = <String>{};

  /// The agent's ScheduleWakeup wakes that haven't come, oldest first: when
  /// each is due, and when its call's result set it (S452).
  final _wakes = <({DateTime due, DateTime since})>[];

  /// The agent's crons that haven't gone, by id, oldest first: whether each
  /// fires once, and when its call's result set it (S452).
  final _crons = <String, ({bool once, DateTime since})>{};

  /// The skills the session holds, by their folders: each one's hash,
  /// and the place of the newest line that put that copy in its context,
  /// its load or a compaction's put back (L348).
  final _skills = <String, ({String hash, int at})>{};

  /// The skills the server's typed notes told the session changed, by
  /// their names: the place of the newest line that told it.
  final _told = <String, int>{};

  /// The place of the next line the skills' reads take: the order of the
  /// lines they read.
  var _place = 0;

  /// What it ran, from each start on, and how each ended (S976).
  var _ran = RunLedger();

  /// The commands of the newest Bash and Monitor calls themselves, by call id,
  /// while [_calls] holds them.
  final _commands = <String, String>{};

  /// Its second reads the wakes, the crons, and the Monitor and Agent
  /// tasks too (S452): a scan the first kept holds none of them. One kept
  /// before S975 doesn't tell which of them is a subagent, nor what a turn waits
  /// for: a subagent at work then counts as a command to its end (S990).
  @override
  String get reading => 'claude 2';

  @override
  KeptScan kept(KeptScan row) => row.copyWith(
    commands: [
      for (final run in _calls.values) _scanned(run),
      for (final MapEntry(key: task, value: run) in _running.entries)
        _scanned(run, task: task),
      for (final run in _waited.values) _scanned(run).copyWith(waited: true),
    ],
    stopping: [..._stops],
    wakes: [
      for (final (:due, :since) in _wakes) ScannedWake(due: due, since: since),
      for (final MapEntry(key: cron, value: (:once, :since)) in _crons.entries)
        ScannedWake(cron: cron, once: once, since: since),
    ],
    skills: [
      for (final MapEntry(key: folder, value: (:hash, :at)) in _skills.entries)
        ScannedSkill(skill: folder, hash: hash, at: at),
    ],
    told: [
      for (final MapEntry(key: name, value: at) in _told.entries)
        ScannedSkill(skill: name, at: at),
    ],
    place: _place,
    ran: _ran.keptWith(row),
  );

  /// [run] as it's kept: by its [task] once it has one, else by its call; a
  /// subagent by both, as its call names it in the thread
  /// ([ChatStep.runId]).
  static ScannedCommand _scanned(LeftRun run, {String? task}) => ScannedCommand(
    call: task == null || run.isSubagent ? run.call : null,
    task: task,
    command: run.words,
    code: run.code,
    since: run.since,
    subagent: run.isSubagent,
    agentType: run.agentType,
    model: run.model,
    counted: run.counted ? null : false,
  );

  /// Whether [row] keeps the mark of each task it holds running (S426): a
  /// task kept before it reads its transcript whole.
  @override
  bool marksKept(KeptScan row) => !row.commands.any(
    (command) =>
        command.task != null && command.command != null && command.code == null,
  );

  @override
  void restore(KeptScan row) {
    _running.clear();
    _calls.clear();
    _waited.clear();
    _commands.clear();
    for (final scanned in row.commands) {
      final run = LeftRun(
        id: scanned.task,
        call: scanned.call,
        kind: scanned.subagent ?? false
            ? BackgroundRunKind.subagent
            : BackgroundRunKind.command,
        words: scanned.command,
        code: scanned.code,
        since: scanned.since,
        agentType: scanned.agentType,
        model: scanned.model,
        counted: scanned.counted ?? true,
      );
      if (scanned.task case final task?) {
        _running[task] = run;
      } else if (scanned.call case final call?) {
        (scanned.waited ?? false ? _waited : _calls)[call] = run;
      }
    }
    _stops
      ..clear()
      ..addAll(row.stopping ?? const []);
    _wakes.clear();
    _crons.clear();
    for (final wake in row.wakes ?? const <ScannedWake>[]) {
      switch (wake) {
        case ScannedWake(:final cron?):
          _crons[cron] = (once: wake.once ?? false, since: wake.since);
        case ScannedWake(:final due?):
          _wakes.add((due: due, since: wake.since));
      }
    }
    _skills
      ..clear()
      ..addAll({
        for (final skill in row.skills ?? const <ScannedSkill>[])
          skill.skill: (hash: skill.hash ?? '', at: skill.at),
      });
    _told
      ..clear()
      ..addAll({
        for (final skill in row.told ?? const <ScannedSkill>[])
          skill.skill: skill.at,
      });
    _place = row.place ?? 0;
    _ran = RunLedger.keptIn(row, running: _running.values);
  }

  static const _marks = [
    '"name":"Bash"',
    '"name":"Monitor"',
    '"name":"Agent"',
    'backgroundTaskId',
    '"toolUseResult":{"taskId":',
    '"async_launched"',
    '"resumedAgentId"',
    '<task-notification>',
    '"TaskStop"',
    '"task_id"',
    '"scheduledFor"',
    '"scheduled_task_fire"',
    '"humanSchedule"',
    '"name":"CronDelete"',
    '"toolUseResult":{"id":',
    skillFolderMark,
    TaughtSkills.changedMark,
  ];
  static final _needles = ScanNeedles(_marks);

  /// While a turn waits for a subagent: any call's result, which may be its.
  static final _needlesWaiting = ScanNeedles([..._marks, '"tool_result"']);

  @override
  Iterable<LeftRun> get runs => [..._running.values, ..._waited.values];

  @override
  Iterable<PendingWake> get wakes => [
    for (final (:due, :since) in _wakes) (cron: null, due: due, since: since),
    for (final MapEntry(key: cron, value: (once: _, :since)) in _crons.entries)
      (cron: cron, due: null, since: since),
  ];

  @override
  SkillsHeld get skillsHeld => (held: _skills, told: _told);

  @override
  RunLedger get ran => _ran;

  @override
  ScanNeedles get needles => _waited.isEmpty ? _needles : _needlesWaiting;

  @override
  void read(String line) {
    final calls =
        line.contains('"name":"Bash"') ||
        line.contains('"name":"Monitor"') ||
        line.contains('"name":"Agent"');
    final starts =
        line.contains('backgroundTaskId') ||
        line.contains('"toolUseResult":{"taskId":') ||
        line.contains('"async_launched"');
    final again = line.contains('"resumedAgentId"');
    final waited = _waited.isNotEmpty && line.contains('"tool_result"');
    final ends = line.contains('<task-notification>');
    final stops =
        line.contains('"TaskStop"') || line.contains('"name":"CronDelete"');
    final stopped =
        _stops.isNotEmpty &&
        (line.contains('"task_id"') || line.contains('"toolUseResult":{"id":'));
    final loads = line.contains(skillFolderMark);
    final tells = line.contains(TaughtSkills.changedMark);
    final wakes = line.contains('"scheduledFor"');
    final crons = line.contains('"humanSchedule"');
    final fires = line.contains('"scheduled_task_fire"');
    if (!calls &&
        !starts &&
        !again &&
        !waited &&
        !ends &&
        !stops &&
        !stopped &&
        !loads &&
        !tells &&
        !wakes &&
        !crons &&
        !fires) {
      return;
    }
    final json = jsonObject(line);
    if (json == null) return;
    if (loads) _readSkills(json);
    if (tells) _readTold(json);
    if ((calls || stops) && json['type'] == 'assistant') {
      for (final block in _blocksOf(json)) {
        switch (block) {
          case {'type': 'tool_use', 'name': 'TaskStop', 'id': final String id}:
            _stops.add(id);
          case {
            'type': 'tool_use',
            'name': 'CronDelete',
            'id': final String id,
          }:
            _stops.add(id);
          case {
            'type': 'tool_use',
            'name': final String name && ('Bash' || 'Monitor' || 'Agent'),
            'id': final String id,
            'input': final Object? input,
          }:
            final (:text, :code) = _summary(name, input);
            final subagent = name == 'Agent';
            final run = _calls[id] = LeftRun(
              call: id,
              kind: subagent
                  ? BackgroundRunKind.subagent
                  : BackgroundRunKind.command,
              words: text,
              code: code,
              since: entryTime(json['timestamp']),
              agentType: subagent ? _inputOf(input, 'subagent_type') : null,
              model: subagent ? _inputOf(input, 'model') : null,
            );
            if (subagent) {
              _waited[id] = run.copyWith(counted: false);
              _ran.started(run);
            } else if (_inputOf(input, 'command') case final command?) {
              _commands[id] = command;
            }
            if (_calls.length > _keptCalls) {
              _commands.remove(_calls.keys.first);
              _calls.remove(_calls.keys.first);
            }
        }
      }
    }
    if (json['type'] == 'user') {
      if (starts) {
        // A Bash call's task, a Monitor's, or a background Agent's (S452).
        final (task, tool) = switch (json['toolUseResult']) {
          {'backgroundTaskId': final String id} when id.isNotEmpty => (
            id,
            'Bash',
          ),
          {'taskId': final String id, 'timeoutMs': num _} => (id, 'Monitor'),
          {'isAsync': true, 'agentId': final String id} => (id, 'Agent'),
          _ => (null, null),
        };
        if ((task, tool) case (final String id, final String tool)) {
          final call = _resultsIn(json).firstOrNull;
          final kind = tool == 'Agent'
              ? BackgroundRunKind.subagent
              : BackgroundRunKind.command;
          final started =
              _calls.remove(call) ??
              LeftRun(
                call: call,
                kind: kind,
                words: tool,
                code: false,
                since: entryTime(json['timestamp']),
              );
          // A call kept before S975 doesn't tell that it's an Agent's.
          final run = _running[id] = started.copyWith(
            id: id,
            kind: kind,
            model: switch (json['toolUseResult']) {
              {'resolvedModel': final String model} when tool == 'Agent' =>
                model,
              _ => null,
            },
          );
          if (!run.isSubagent) {
            _ran.started(
              run,
              command: _commands.remove(call),
              printsTo: switch (json['toolUseResult']) {
                {'backgroundOutputPath': final String path} => path,
                _ => null,
              },
            );
          } else {
            if (call != null) _ran.named(call, id);
            _ran.startedBefore(run);
          }
        }
      }
      if (again) {
        if (json['toolUseResult'] case {
          'resumedAgentId': final String id,
        } when id.isNotEmpty) {
          if (!_running.containsKey(id)) {
            final before = _ran.latest(id)?.run;
            _ran.started(
              _running[id] = LeftRun(
                id: id,
                call: _resultsIn(json).firstOrNull,
                kind: BackgroundRunKind.subagent,
                words: before?.words,
                code: before?.code,
                since: entryTime(json['timestamp']),
                agentType: before?.agentType,
                model: before?.model,
              ),
            );
          }
        }
      }
      if (waited) _readWaited(json);
      if (stopped) {
        // A stop that failed names nothing in its result: what it stopped
        // runs on.
        for (final block in _blocksOf(json)) {
          if (block case {
            'type': 'tool_result',
            'tool_use_id': final String call,
          } when _stops.remove(call)) {
            switch (json['toolUseResult']) {
              case {'task_id': final String id}:
                _running.remove(id);
                _ran.ended(
                  id,
                  RunEnd(
                    how: RunEnding.stopped,
                    at: entryTime(json['timestamp']),
                  ),
                );
              case {'id': final String id}:
                _crons.remove(id);
            }
          }
        }
      }
      if (wakes) _readWake(json);
      if (crons) _readCron(json);
    }
    if (fires) _readFire(json);
    if (!ends) return;
    // Where the agent takes it: not its enqueue, which it may not take yet.
    final taken = switch (json['type']) {
      'user' => true,
      'attachment' => (json['attachment'] as Map?)?['type'] == 'queued_command',
      _ => false,
    };
    if (!taken) return;
    for (final (:task, :end, :tokens, :took) in claudeTaskEnds(
      line,
      entryTime(json['timestamp']),
    )) {
      _running.remove(task);
      _ran.ended(task, end, tokens: tokens, took: took);
    }
  }

  /// Ends each subagent its turn waited for whose call's result [json] holds:
  /// its answer, or an interrupt's or a failure's words in its place; none for
  /// one that only goes on in the background from here.
  void _readWaited(Map<String, Object?> json) {
    final at = entryTime(json['timestamp']);
    for (final block in _blocksOf(json)) {
      if (block case {
        'type': 'tool_result',
        'tool_use_id': final String call,
      } when _waited.remove(call) != null) {
        switch (claudeCallRun(json['toolUseResult'], at)) {
          case CallRun(:final id, end: final end?, :final tokens, :final took):
            _ran
              ..named(call, id)
              ..endedOf(call, end, tokens: tokens, took: took);
          case CallRun():
            break;
          case null:
            _ran.endedOf(
              call,
              block['is_error'] == true && !_isRefused(block['content'])
                  ? RunEnd(
                      how: RunEnding.failed,
                      at: at,
                      why: switch (block['content']) {
                        final String words => oneLine(words),
                        _ => null,
                      },
                    )
                  : RunEnd(how: RunEnding.stopped, at: at),
            );
        }
      }
    }
  }

  /// Whether [content], a call's result's, is what Claude writes in its place
  /// as you interrupt it, or refuse it.
  static bool _isRefused(Object? content) =>
      content is String &&
      content.startsWith("The user doesn't want to proceed with this tool use");

  /// Keeps the wake a ScheduleWakeup's result [json] set, or drops each
  /// one it holds for the one that stopped the loop (S452).
  void _readWake(Map<String, Object?> json) {
    switch (json['toolUseResult']) {
      case {'stopped': true}:
        _wakes.clear();
      case {'scheduledFor': final num due, 'clampedDelaySeconds': num _}
          when due > 0:
        _wakes.add((
          due: DateTime.fromMillisecondsSinceEpoch(due.toInt(), isUtc: true),
          since: entryTime(json['timestamp']),
        ));
    }
  }

  /// Keeps the cron a CronCreate's result [json] names (S452).
  void _readCron(Map<String, Object?> json) {
    if (json['toolUseResult'] case {
      'id': final String id,
      'humanSchedule': String _,
      'recurring': final bool recurring,
    }) {
      _crons[id] = (once: !recurring, since: entryTime(json['timestamp']));
    }
  }

  /// Drops what a scheduled fire [json] ends (S452): a loop's fire, each
  /// ScheduleWakeup wake due by its time; a cron's that fires once, that
  /// cron.
  void _readFire(Map<String, Object?> json) {
    if (json case {'type': 'system', 'subtype': 'scheduled_task_fire'}) {
      if (json['taskKind'] == 'loop') {
        final at = entryTime(json['timestamp']);
        _wakes.removeWhere((wake) => !wake.due.isAfter(at));
      } else if (json['taskId'] case final String id
          when _crons[id]?.once ?? false) {
        _crons.remove(id);
      }
    }
  }

  /// Keeps the skills [json] holds, as [BackgroundTasks] reads them: a
  /// meta user line's text, or each of an `invoked_skills` attachment's;
  /// none of a subagent's line.
  void _readSkills(Map<String, Object?> json) {
    if (json['isSidechain'] == true) return;
    final texts = switch (json) {
      {
        'type': 'user',
        'isMeta': true,
        'message': {'content': final Object? content},
      } =>
        switch (content) {
          final String text => [text],
          final List<Object?> blocks => [
            for (final block in blocks)
              if (block case {'type': 'text', 'text': final String text}) text,
          ],
          _ => const <String>[],
        },
      {
        'type': 'attachment',
        'attachment': {
          'type': 'invoked_skills',
          'skills': final List<Object?> skills,
        },
      } =>
        [
          for (final skill in skills)
            if (skill case {'content': final String text}) text,
        ],
      _ => const <String>[],
    };
    for (final text in texts) {
      if (heldSkillOf(text) case (:final folder, :final hash)) {
        // A compaction's put back of the copy it holds is that copy again
        // in its context, where what told it the skill changed is no more
        // (L348).
        _skills[folder] = (hash: hash, at: _place++);
      }
    }
  }

  /// Keeps the skills [json] told the session changed: the lines of the
  /// server's typed notes (typedNote) in it, one whole or joined to other
  /// messages (joinedIn), as Claude took it: a user line's text, or a queued
  /// command's; none of a subagent's line, or of a tool's result.
  void _readTold(Map<String, Object?> json) {
    if (json['isSidechain'] == true) return;
    final content = switch (json) {
      {'type': 'user'} when json['isMeta'] != true => switch (json['message']) {
        {'content': final Object? content} => content,
        _ => null,
      },
      {
        'type': 'attachment',
        'attachment': {
          'type': 'queued_command',
          'prompt': final Object? prompt,
        },
      } =>
        prompt,
      _ => null,
    };
    final texts = switch (content) {
      final String text => [text],
      final List<Object?> blocks => [
        for (final block in blocks)
          if (block case {'type': 'text', 'text': final String text}) text,
      ],
      _ => const <String>[],
    };
    for (final text in texts) {
      final sent = sentText(text);
      final notes = isTypedNote(sent)
          ? [sent]
          : joinedIn(sent)?.notes.where(isTypedNote) ?? const <String>[];
      for (final skill in notes.expand(TaughtSkills.changedIn)) {
        _told[skill] = _place++;
      }
    }
  }

  /// What a running call of [name] shows of its [input]: its words, else
  /// its name (S58), and whether they're code (S426; [toolWordsOf]).
  static ({String text, bool code}) _summary(String name, Object? input) =>
      switch (toolWordsOf(name, input)) {
        (text: '', code: _) => (text: name, code: false),
        final words => words,
      };

  /// What [input], a call's, gives [field]; null for none.
  static String? _inputOf(Object? input, String field) => switch (input) {
    final Map<dynamic, dynamic> input => switch (stringOf(input[field])) {
      final value? when value.isNotEmpty => value,
      _ => null,
    },
    _ => null,
  };

  /// The calls whose results [json]'s message holds.
  static List<String> _resultsIn(Map<String, Object?> json) => [
    for (final block in _blocksOf(json))
      if (block case {
        'type': 'tool_result',
        'tool_use_id': final String call,
      })
        call,
  ];

  /// The content blocks of [json]'s message: none when its content is
  /// text.
  static Iterable<Object?> _blocksOf(Map<String, Object?> json) =>
      switch (json['message']) {
        {'content': final List<Object?> blocks} => blocks,
        _ => const [],
      };
}
