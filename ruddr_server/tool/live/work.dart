// A live run's work session (S850): what an agent writes as it works that a
// plain turn never does, each a step of one session, one after another, so its
// start is paid once: a command left running and its end, words sent while it
// works, a turn cut short, a file written and changed, with Codex's words on the
// way, a long paste, a goal, a compaction with a turn after it, and a wake it
// asks for itself. On its
// cheapest model and neutral words, on a scratch hc core of the run's own. Each
// step keeps where its transcript ended, raw, for into_kit.dart, which cuts it
// into the kit's `work/<step>.jsonl`; Codex's goal, which stands in its home's
// own database, keeps its row there beside it.
//
// Probes recorded each of these once, by hand (test/contract/kits/README.md),
// and a newer version was held to none of them. What can't be made on demand,
// a limit reached or no room at the maker's, stays a probe's.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:sqlite3/sqlite3.dart';

import 'agents.dart';
import 'hooks.dart' show recordingHooks;
import 'probe_core.dart';
import 'session.dart' show quiet, sessionRecipe;

/// A step of the work session: its [name], which its kit keeps it by, and
/// what it does, until its transcript holds what it's for.
typedef WorkStep = ({
  String name,
  Future<void> Function(WorkSession session) does,
});

/// [kind]'s steps, in the order they run; none for an agent whose live run is
/// on demand alone (Grok's and Antigravity's).
List<WorkStep> workOf(AgentKind kind) => switch (kind) {
  AgentKind.claude => _claude,
  AgentKind.codex => _codex,
  _ => const [],
};

/// A paste of more than its agent draws whole: each line two words.
final longPaste = [
  'Reply with one word: delta.',
  for (var line = 1; line <= 40; line++) 'tide $line',
].join('\n');

final _claude = <WorkStep>[
  (
    name: 'left_running',
    does: (session) async {
      await session.says(
        'Use the Bash tool with run_in_background set to true to run '
        '`sleep 20; echo probe-done`. Do not wait for it. Then reply with one '
        'word: started.',
      );
      // Its notice, which starts a turn of its own.
      await session.holds('<task-notification>', 'its command\'s end');
      await session.rests();
    },
  ),
  (
    name: 'queued',
    does: (session) => session.saysAsItRuns(
      'Run `sleep 6` with the Bash tool twice, one call at a time, waiting for '
      'each to finish. Then reply with the word done.',
      command: 'sleep 6',
      then: () async {
        await session.sends('Also end your reply with the word zeta.');
        await session.holds('"enqueue"', 'your words in its queue');
      },
    ),
  ),
  (
    name: 'stopped',
    does: _stops('with the Bash tool', '[Request interrupted by user'),
  ),
  (
    name: 'files',
    does: (session) async {
      await session.says(
        'Write a file named tide.txt in this folder with the Write tool, '
        'holding one line: low tide. Then change low to high in it with the '
        'Edit tool. Then reply done.',
      );
      await session.holds('"name":"Write"', 'its write of the file');
      await session.holds('"name":"Edit"', 'its edit of the file');
    },
  ),
  (name: 'pasted', does: (session) => session.says(longPaste)),
  (
    name: 'goal_met',
    does: (session) async {
      await session.says(
        '/goal the file tide.txt in this folder says high tide',
      );
      await session.holds('"met":true', 'its goal met');
    },
  ),
  (
    name: 'goal_cleared',
    does: (session) => session.saysAsItRuns(
      '/goal you have run the Bash command `sleep 7` twice, one call after '
      'another',
      command: 'sleep 7',
      then: () => session.sends('/goal clear'),
    ),
  ),
  (
    name: 'woken',
    does: (session) async {
      await session.says(
        'Use the CronCreate tool to schedule the prompt "Reply with one word: '
        'blue." to run once, at the next whole minute that is at least one '
        'minute from now. Then reply with the word scheduled.',
      );
      await session.holds('scheduled_task_fire', 'its wake');
      await session.rests();
    },
  ),
  (name: 'compacted', does: _compacts('"compact_boundary"')),
];

final _codex = <WorkStep>[
  (
    name: 'left_running',
    does: (session) async {
      await session.says(
        'Start the shell command `sleep 20; echo probe-done` with your '
        'exec_command tool, with yield_time_ms set to 1000, so that it returns '
        'while the command still runs. Do not wait for it, do not poll it and '
        'do not stop it. Then reply with the one word started.',
      );
      // By its session's id, once it ended.
      await session.holds('"CommandExecution"', 'its command\'s end');
    },
  ),
  (
    name: 'queued',
    does: (session) => session.saysAsItRuns(
      'Run the shell command `sleep 8` and wait until it has finished. Then '
      'reply with the word done.',
      command: 'sleep 8',
      then: () => session.sends('Also end your reply with the word zeta.'),
    ),
  ),
  (name: 'stopped', does: _stops('with your shell tool', '"turn_aborted"')),
  (
    name: 'files',
    does: (session) async {
      await session.says(
        'Before each step, write one short sentence saying what you will do '
        'next. With a patch, add a file named tide.txt in this folder holding '
        'one line: low tide. With another patch, change low to high in it. '
        'Then reply done.',
      );
      await session.holds(
        RegExp(r'"type":"FileChange"[\s\S]*"type":"FileChange"'),
        'its two patches of the file',
      );
    },
  ),
  (
    name: 'goal_paused',
    does: (session) async {
      await session.saysAsItRuns(
        '/goal run the shell command `sleep 9` three separate times, one after '
        'another, then reply with the word done',
        command: 'sleep 9',
        then: () => session.sends('/goal pause'),
      );
      await session.holds('"status":"paused"', 'its goal paused');
    },
  ),
  (
    name: 'goal_cleared',
    does: (session) async {
      await session.sends('/goal clear');
      await session.holds('User cleared the goal.', 'its goal cleared');
      await session.rests();
    },
  ),
  (name: 'compacted', does: _compacts('"type":"compacted"')),
];

/// A turn cut short as it runs a command with [shell], which its transcript
/// says as [says].
Future<void> Function(WorkSession) _stops(String shell, String says) =>
    (session) => session.saysAsItRuns(
      'Run `sleep 40` $shell, then reply done.',
      command: 'sleep 40',
      then: () async {
        await session.keys(['esc']);
        await session.holds(says, 'its turn cut short');
      },
    );

/// A compaction, whose line is [says], then a turn, whose first reading of the
/// context comes after it.
Future<void> Function(WorkSession) _compacts(String says) => (session) async {
  await session.sends('/compact');
  await session.holds(says, 'its compaction');
  await session.rests();
  await session.says('Reply with one word: after.');
};

/// Records [agent]'s work session into [out], its hooks copied from
/// [repoHooks], run by [cli] with [exports], its home of the run's own where it
/// has one: each step that failed, with why, by the path its kit keeps it at. A
/// step that fails, whatever ended it, as hc's refusal of a message to an agent
/// that asks something, leaves the ones after it to run, once its agent rests
/// again; where it doesn't, none of them ran. A goal's row that can't be read
/// fails by its own path, and its step stands. It waits [patience] for each
/// thing a step waits for. [then] goes on in the session after its steps, in no
/// recording of theirs.
Future<List<String>> recordWork(
  LiveAgent agent,
  String out,
  String repoHooks, {
  required String cli,
  Map<String, String> exports = const {},
  void Function(String line) note = print,
  Duration patience = const Duration(minutes: 3),
  Future<void> Function(WorkSession session)? then,
}) async {
  final toDo = workOf(agent.kind);
  if (toDo.isEmpty) return const [];
  await Directory(out).create(recursive: true);
  final failed = <String>[];
  final marks = <({String step, int from, int to})>[];
  final probe = await ProbeCore.start(cli: cli, exports: exports);
  try {
    final hooks = await recordingHooks(
      repoHooks,
      '${probe.root}/hooks',
      '$out/hooks',
    );
    final recipe = sessionRecipe(
      agent,
      hooks,
      probe.work,
      model: agent.model,
      effort: 'low',
    );
    final terminal = await probe.run(
      LaunchRecipe(
        argv: [...recipe.argv, ...await _flagsOf(agent, out, exports)],
        env: recipe.env,
        labels: recipe.labels,
      ),
    );
    await probe.settle(terminal);
    final session = WorkSession._(probe, terminal, agent.kind, patience);
    for (final (index, step) in toDo.indexed) {
      String path(WorkStep step) => 'work/${step.name}.jsonl';
      try {
        final (:from, :to) = await session._run(step);
        marks.add((step: step.name, from: from, to: to));
        note('${agent.name}: ${step.name}');
      } on Object catch (error) {
        failed.add('${path(step)}: ${saidBy(error)}');
        note('${agent.name}: ${step.name}: $error');
        if (!await session._restsAgain()) {
          failed.addAll([
            for (final next in toDo.skip(index + 1))
              '${path(next)}: never ran, as its agent didn\'t rest after '
                  '${step.name}',
          ]);
          break;
        }
        continue;
      }
      final goal = '${step.name}.goal.json';
      try {
        if (await _goalRow(agent.kind, exports, session) case final row?) {
          await File('$out/$goal').writeAsString(row);
        }
      } on Object catch (error) {
        failed.add('work/$goal: ${saidBy(error)}');
        note('${agent.name}: $goal: $error');
      }
    }
    await then?.call(session);
    await probe.kill(terminal);
    if (session._transcript case final transcript?) {
      final kept = await File(transcript).copy('$out/transcript.jsonl');
      final (:calls, :tokens) = tokensOf(await kept.readAsLines());
      note('${agent.name}: its work took $tokens tokens, in $calls calls');
    }
  } finally {
    await probe.stop();
  }
  await File('$out/marks.json').writeAsString(
    jsonEncode([
      for (final (:step, :from, :to) in marks)
        {'step': step, 'from': from, 'to': to},
    ]),
  );
  return failed;
}

/// What [error] says, on one line.
String saidBy(Object error) => switch (error) {
  StateError(:final message) => message,
  _ => '$error',
}.split('\n').first;

/// What a session's transcript, its [lines], says it took: how many times it
/// asked its model, and the tokens those read and wrote, its cache's too.
/// Claude's gives them with each line of an answer, by the answer's id; Codex's
/// on a line of their own.
({int calls, int tokens}) tokensOf(Iterable<String> lines) {
  final took = <Object, int>{};
  for (final (index, line) in lines.indexed) {
    switch (jsonDecode(line)) {
      case {
        'message': {
          'id': final String id,
          'usage': final Map<String, Object?> usage,
        },
      }:
        took[id] = [
          for (final name in const [
            'input_tokens',
            'cache_creation_input_tokens',
            'cache_read_input_tokens',
            'output_tokens',
          ])
            (usage[name] as int?) ?? 0,
        ].reduce((all, each) => all + each);
      case {
        'payload': {
          'type': 'token_count',
          'info': {
            'last_token_usage': {'total_tokens': final int tokens},
          },
        },
      }:
        took[index] = tokens;
    }
  }
  return (
    calls: took.length,
    tokens: took.values.fold(0, (all, each) => all + each),
  );
}

/// What [agent]'s work session adds to its launch's command line, for its steps
/// to run unasked and its goals to stand.
Future<List<String>> _flagsOf(
  LiveAgent agent,
  String out,
  Map<String, String> exports,
) async => switch (agent.kind) {
  AgentKind.claude => const [
    '--allowedTools',
    'Bash(sleep:*)',
    'Bash(echo:*)',
    ...['Read', 'Write', 'Edit', 'CronCreate', 'ToolSearch'],
  ],
  AgentKind.codex => [
    if (await _withoutPersistent(out, exports) case final models?) ...[
      '-c',
      'model_catalog_json=${jsonEncode(models)}',
    ],
  ],
  _ => const [],
};

/// Codex's own list of its models, without the effort `persistent`, written in
/// [out]: with one of that effort on its account, a chat's `/goal` is a plain
/// message (S534's probe). Null where its home keeps none.
Future<String?> _withoutPersistent(
  String out,
  Map<String, String> exports,
) async {
  final homes = [
    ?exports['CODEX_HOME'],
    '${Platform.environment['HOME']}/.codex',
  ];
  for (final home in homes) {
    final kept = File('$home/models_cache.json');
    if (!await kept.exists()) continue;
    if (jsonDecode(await kept.readAsString()) case {
      'models': final List<Object?> models,
    }) {
      final list = File('$out/models.json');
      await list.writeAsString(
        jsonEncode({
          'models': [
            for (final model in models.cast<Map<String, Object?>>())
              {
                ...model,
                'supported_reasoning_levels': [
                  for (final level
                      in (model['supported_reasoning_levels'] as List?) ??
                          const [])
                    if ((level as Map)['effort'] != 'persistent') level,
                ],
              },
          ],
        }),
      );
      return list.path;
    }
  }
  return null;
}

/// Where [session]'s goal stands in its agent's own database, as JSON, one
/// value a column, but for the ids: Codex's; null for an agent that keeps none
/// there, or before it keeps one.
Future<String?> _goalRow(
  AgentKind kind,
  Map<String, String> exports,
  WorkSession session,
) async {
  final home = exports['CODEX_HOME'];
  if (kind != AgentKind.codex || home == null) return null;
  final file = File('$home/goals_1.sqlite');
  if (!await file.exists()) return null;
  final id = await session.probe.sessionOf(session.terminal);
  final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
  try {
    db.execute('PRAGMA busy_timeout = 1000');
    final row = db.select('SELECT * FROM thread_goals WHERE thread_id = ?', [
      id,
    ]).firstOrNull;
    return '${jsonEncode({
      'goal': row == null ? null : {
              for (final MapEntry(:key, :value) in row.entries)
                if (key != 'thread_id' && key != 'goal_id') key: value,
            },
    })}\n';
  } finally {
    db.close();
  }
}

/// The session the steps run in: its [terminal] on [probe]'s core.
final class WorkSession {
  WorkSession._(this.probe, this.terminal, this._kind, this._patience);

  final ProbeCore probe;
  final String terminal;
  final AgentKind _kind;
  final Duration _patience;

  String? _transcript;

  /// How many bytes and lines its transcript held as its step began.
  var _bytes = 0;
  var _lines = 0;

  /// The turns hc counted as its step's words went in.
  var _turn = 0;

  Future<({int from, int to})> _run(WorkStep step) async {
    if (_transcript case final path?) {
      final held = await File(path).readAsBytes();
      _bytes = held.length;
      _lines = held.where((byte) => byte == 10).length;
    }
    await step.does(this);
    final file = File(await _path());
    await quiet(file);
    return (
      from: _lines,
      to: (await file.readAsBytes()).where((byte) => byte == 10).length,
    );
  }

  Future<String> _path() async => _transcript ??= await until<String>(
    () => probe.transcriptOf(terminal),
    'its transcript',
    within: const Duration(seconds: 30),
  );

  /// Types [words], as the server types your message.
  Future<void> sends(String words) async {
    _turn = await probe.turnOf(terminal);
    await probe.send(terminal, words);
  }

  Future<void> keys(List<String> keys) => probe.keys(terminal, keys);

  /// Types [words], and waits for the turn they start to end.
  Future<void> says(String words) async {
    await sends(words);
    await probe.rested(terminal, since: _turn, within: _patience);
  }

  /// Types [words], does [then] once its agent runs [command], as its
  /// transcript calls it, and waits until it rests.
  Future<void> saysAsItRuns(
    String words, {
    required String command,
    required Future<void> Function() then,
  }) async {
    await sends(words);
    await holds(_callOf(command), 'its call of `$command`');
    await then();
    await rests();
  }

  /// A call's line of [command], never the message's that asked for it.
  RegExp _callOf(String command) => RegExp(
    _kind == AgentKind.codex
        ? '"type":"(?:custom_tool_call|function_call)"[^\\n]*'
              '${RegExp.escape(command)}'
        : '"command":"${RegExp.escape(command)}"',
  );

  /// Its transcript's lines, each a whole one.
  Future<List<String>> lines() async {
    final held = await File(await _path()).readAsString();
    return held
        .substring(0, held.lastIndexOf('\n') + 1)
        .trimRight()
        .split('\n');
  }

  /// Waits until its agent rests, and rests still 5 s on, past what it goes on
  /// with by itself.
  Future<void> rests() => probe.settle(terminal);

  /// Waits until its transcript holds [words] past where the step began.
  Future<void> holds(Pattern words, String what) => until<bool>(
    () async {
      final file = File(await _path());
      if (!await file.exists()) return null;
      final held = await file.readAsBytes();
      final gained = utf8.decode(
        held.length > _bytes ? held.sublist(_bytes) : held.sublist(held.length),
        allowMalformed: true,
      );
      return gained.contains(words) ? true : null;
    },
    what,
    within: _patience,
  );

  /// Whether its agent rests again after a step that failed, its turn cut short
  /// where it goes on.
  Future<bool> _restsAgain() async {
    try {
      if (await probe.stateOf(terminal) != 'idle') await keys(['esc']);
      await rests();
      return true;
    } on Object {
      return false;
    }
  }
}
