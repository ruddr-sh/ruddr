// What a kit's recording holds, read straight from its lines by none of the
// server's code (S179; test/contract): what the contract holds the
// server's readers to, so a reader that loses a turn's end, empties a
// reply or drops a window fails its check. A transcript by the format its
// kit names (kit.yaml's `ways.transcript`), never by its agent's name; an
// account's answer by its own shape.
import 'dart:convert';

/// What a transcript holds: the turns that ended, the agent's words in
/// order, the id of each tool call it made, and each line it gave again
/// under the same id, as it gave it last: its words, and whether they're a
/// progress note then, as Grok's reader gives a reply again as a note once
/// a call follows it (S505). None for a format that gives no line again.
typedef TranscriptHolds = ({
  int turnEnds,
  List<String> words,
  List<String> calls,
  Map<String, ({String text, bool note})> again,
});

/// [lines], a session that set a goal, up to the line that says it's met: the
/// goal stands at their end (S790).
Iterable<String> whileGoalStands(Iterable<String> lines) =>
    lines.takeWhile((line) => !_met.hasMatch(line));

/// [lines], a session that left a command running, up to the line that says it
/// ended (S850): it runs still at their end.
Iterable<String> whileItRuns(Iterable<String> lines) =>
    lines.takeWhile((line) => !_ended.hasMatch(line));

/// How Claude's notice of a task and Codex's record of a command each say it
/// ended.
final _ended = RegExp('<task-notification>|"type":"CommandExecution"');

/// How Claude's `goal_status`, Codex's goal and Grok's call each say a goal is
/// met.
final _met = RegExp(r'"met":true|"status":"(?:complete|GOAL_STATUS_COMPLETE)"');

/// The transcript formats [transcriptHolds] reads, by the name a kit gives
/// its own.
const transcriptFormats = {
  'claude-code',
  'codex-rollout',
  'antigravity-steps',
  'grok-lines',
};

/// What [lines], a transcript in [format], hold.
///
/// Throws [ArgumentError] for a format it doesn't read, naming it: a new
/// agent's kit names its own, and this learns it.
TranscriptHolds transcriptHolds(String? format, Iterable<String> lines) {
  if (!transcriptFormats.contains(format)) {
    throw ArgumentError.value(
      format,
      'format',
      'no reading of this transcript format (${transcriptFormats.join(', ')})',
    );
  }
  var turnEnds = 0;
  final words = <String>[];
  final calls = <String>[];
  // Grok's words by their lines' ids, a line given again as it grew, and
  // the ids given again.
  final grokWords = <String, String>{};
  final again = <String, ({String text, bool note})>{};
  for (final line in lines) {
    final json = _object(line);
    if (json == null) continue;
    switch ((format, json)) {
      // Claude Code's: a turn's end is its duration line; a reply's
      // blocks, its words and its tool calls.
      case ('claude-code', {'type': 'system', 'subtype': 'turn_duration'}):
        turnEnds++;
      case (
            'claude-code',
            {'type': 'assistant', 'message': {'content': final List content}},
          )
          when json['isApiErrorMessage'] != true:
        for (final block in content) {
          switch (block) {
            case {'type': 'text', 'text': final String text}:
              words.add(text);
            case {'type': 'tool_use', 'id': final String id}:
              calls.add(id);
          }
        }
      // Codex's rollout: a turn's end is its task's completion; its words,
      // each agent message's parts; its calls, the tools it called.
      case (
        'codex-rollout',
        {'type': 'event_msg', 'payload': {'type': 'task_complete'}},
      ):
        turnEnds++;
      case (
        'codex-rollout',
        {
          'type': 'event_msg',
          'payload': {
            'type': 'item_completed',
            'item': {'type': 'AgentMessage', 'content': final List content},
          },
        },
      ):
        words.add(
          [
            for (final part in content)
              if (part case {'text': final String text}) text,
          ].join(),
        );
      case (
        'codex-rollout',
        {
          'type': 'response_item',
          'payload': {
            'type': 'custom_tool_call' || 'function_call',
            'call_id': final String id,
          },
        },
      ):
        calls.add(id);
      // Antigravity's steps (S259): its model's steps, each its words, and
      // its calls, each by the step of its result, the steps after it in
      // order, as no result names its call; a step that calls no tool ends
      // its turn.
      case (
        'antigravity-steps',
        {'type': 'PLANNER_RESPONSE', 'step_index': final int step},
      ):
        if (json['content'] case final String text
            when text.trim().isNotEmpty) {
          words.add(text);
        }
        final called = switch (json['tool_calls']) {
          final List called => called,
          _ => const [],
        };
        if (called.isEmpty) turnEnds++;
        for (var k = 0; k < called.length; k++) {
          calls.add('agy-call:${step + 1 + k}');
        }
      // The transcript the server writes as it follows Grok's store (S317):
      // a turn's end the server's line; its words its reader's, each by its
      // id, as it is last; its calls each by its line's id.
      case ('grok-lines', {'grok': 'turn'}):
        turnEnds++;
      case (
        'grok-lines',
        {
              'type': 'assistantText',
              'id': final String id,
              'text': final String text,
            } &&
            final line,
      ):
        if (text.trim().isNotEmpty) {
          if (grokWords.containsKey(id) || again.containsKey(id)) {
            again[id] = (text: text, note: line['note'] == true);
          }
          grokWords[id] = text;
        }
      case ('grok-lines', {'type': 'toolCall', 'id': final String id}):
        if (!calls.contains(id)) calls.add(id);
    }
  }
  return (
    turnEnds: turnEnds,
    words: [...words, ...grokWords.values],
    calls: calls,
    again: again,
  );
}

/// What a transcript holds of the commands its agent's shell tool asked to
/// run (S189): each command it [ran], as its shell ran it, and what it was
/// [told] of each call, its result's text, in order.
typedef CommandsHeld = ({List<String> ran, List<String> told});

/// What [lines], a transcript in [format], hold of the commands its agent
/// ran and what it was told of its calls: Claude Code's, a `Bash` call's
/// command once its result isn't an error, and each result's text; Codex's
/// rollout, each command execution it completed, by the command line its
/// shell ran, and each call's output.
///
/// Throws [ArgumentError] for a format it doesn't read commands of, naming
/// it.
CommandsHeld commandsHeld(String? format, Iterable<String> lines) {
  if (format != 'claude-code' && format != 'codex-rollout') {
    throw ArgumentError.value(
      format,
      'format',
      'no reading of the commands of this transcript format',
    );
  }
  final ran = <String>[];
  final told = <String>[];
  final asked = <String, String>{};
  String textOf(Object? content) => switch (content) {
    final String text => text,
    final List parts => [
      for (final part in parts)
        if (part case {'text': final String text}) text,
    ].join('\n'),
    _ => '',
  };
  for (final line in lines) {
    final json = _object(line);
    if (json == null) continue;
    switch ((format, json)) {
      // Claude Code's: its Bash calls, and the results it was given.
      case (
        'claude-code',
        {'type': 'assistant', 'message': {'content': final List content}},
      ):
        for (final block in content) {
          if (block case {
            'type': 'tool_use',
            'id': final String id,
            'name': 'Bash',
            'input': {'command': final String command},
          }) {
            asked[id] = command;
          }
        }
      case (
        'claude-code',
        {'type': 'user', 'message': {'content': final List content}},
      ):
        for (final block in content) {
          if (block case {
            'type': 'tool_result',
            'tool_use_id': final String id,
          }) {
            told.add(textOf(block['content']));
            if (block['is_error'] != true && asked[id] != null) {
              ran.add(asked[id]!);
            }
          }
        }
      // Codex's rollout: each command execution it completed, the last
      // word of its shell's command line, and each call's output.
      case (
        'codex-rollout',
        {
          'type': 'event_msg',
          'payload': {
            'type': 'item_completed',
            'item': {'type': 'CommandExecution', 'command': final List command},
          },
        },
      ):
        if (command.lastOrNull case final String run) ran.add(run);
      case (
        'codex-rollout',
        {
          'type': 'response_item',
          'payload': {
            'type': 'custom_tool_call_output' || 'function_call_output',
            'output': final Object? output,
          },
        },
      ):
        told.add(textOf(output));
    }
  }
  return (ran: ran, told: told);
}

/// One window an account answered: its use in percent, its reset, its
/// length in minutes and its kind, as the window's name in the answer says
/// (`fiveHours`, `week`, `model` or `unknown`), and a model's own window's
/// model.
typedef Answered = ({
  double used,
  DateTime? resetsAt,
  int? minutes,
  String kind,
  String? name,
});

/// The status a token's check's conversation [lines] ended on (S203), as
/// `{"out": …}` lines: its turn's result's, which said it failed; null
/// for none.
int? refusedStatus(Iterable<String> lines) {
  for (final line in lines.toList().reversed) {
    if (_object(line) case {'out': final String said}) {
      if (_object(said) case {
        'type': 'result',
        'is_error': true,
        'api_error_status': final int status,
      }) {
        return status;
      }
    }
  }
  return null;
}

/// What a usage reading's conversation [lines], as `{"out": …}` lines,
/// answered: each window of the account's, and the resets it holds, null
/// when it says none, with when the first of those it holds available
/// expires (S363), null when none does.
({List<Answered> windows, int? resetsLeft, DateTime? firstResetExpiresAt})
usageAnswered(Iterable<String> lines) {
  final windows = <Answered>[];
  int? resetsLeft;
  DateTime? firstResetExpiresAt;
  for (final said in _said(lines)) {
    switch (said) {
      // Claude's get_usage answer: its five hours, its week and each
      // model's own week, by their names.
      case {
        'response': {
          'response': {'rate_limits': final Map limits},
        },
      }:
        for (final (window, kind, name) in [
          (limits['five_hour'], 'fiveHours', null),
          (limits['seven_day'], 'week', null),
          for (final model in switch (limits['model_scoped']) {
            final List models => models,
            _ => const [],
          })
            (model, 'model', (model as Map?)?['display_name'] as String?),
        ]) {
          if (window case {'utilization': final num used}) {
            windows.add((
              used: used.toDouble(),
              resetsAt: switch (window['resets_at']) {
                final String at => DateTime.parse(at),
                _ => null,
              },
              minutes: kind == 'fiveHours' ? 300 : 10080,
              kind: kind,
              name: name,
            ));
          }
        }
      // Codex's account/rateLimits/read answer: its primary and secondary
      // windows, each its own length, and the resets the account holds.
      case {'result': {'rateLimits': final Map limits} && final Map result}:
        for (final window in [limits['primary'], limits['secondary']]) {
          if (window case {'usedPercent': final num used}) {
            final minutes = window['windowDurationMins'] as int?;
            windows.add((
              used: used.toDouble(),
              resetsAt: switch (window['resetsAt']) {
                final int at => DateTime.fromMillisecondsSinceEpoch(
                  at * 1000,
                  isUtc: true,
                ),
                _ => null,
              },
              minutes: minutes,
              kind: switch (minutes) {
                300 => 'fiveHours',
                10080 => 'week',
                _ => 'unknown',
              },
              name: null,
            ));
          }
        }
        if (result['rateLimitResetCredits'] case {
          'availableCount': final int count,
        }) {
          resetsLeft = count;
        }
        // Each credit it holds available, by when it expires.
        if (result['rateLimitResetCredits'] case {
          'credits': final List credits,
        }) {
          for (final credit in credits) {
            if (credit case {
              'status': 'available',
              'expiresAt': final int at,
            }) {
              final expires = DateTime.fromMillisecondsSinceEpoch(
                at * 1000,
                isUtc: true,
              );
              if (firstResetExpiresAt == null ||
                  expires.isBefore(firstResetExpiresAt)) {
                firstResetExpiresAt = expires;
              }
            }
          }
        }
      // Grok's `usage --json` (S318): its month, by the share of it used
      // and its reset, the month before that reset its length.
      case {
        'period': 'monthly',
        'usedPercent': final num used,
        'resetsAt': final String resets,
      }:
        final reset = DateTime.parse(resets).toUtc();
        final before = DateTime.utc(reset.year, reset.month, 0).day;
        final start = DateTime.utc(
          reset.year,
          reset.month - 1,
          reset.day < before ? reset.day : before,
          reset.hour,
          reset.minute,
          reset.second,
        );
        windows.add((
          used: used.toDouble(),
          resetsAt: reset,
          minutes: reset.difference(start).inMinutes,
          kind: 'unknown',
          name: null,
        ));
      // Grok's `usage --json` of a week (S414): its week, by the share of
      // it used and its reset.
      case {
        'period': 'weekly',
        'usedPercent': final num used,
        'resetsAt': final String resets,
      }:
        windows.add((
          used: used.toDouble(),
          resetsAt: DateTime.parse(resets).toUtc(),
          minutes: 10080,
          kind: 'week',
          name: null,
        ));
      // Antigravity's `/usage` answer: each model group's buckets, each a
      // window of its length, by the share of it left, a window not
      // started resetting at the epoch, which is none.
      case {
        'command': {
          'name': 'usage',
          'data': {'groups': final List groups},
        },
      }:
        for (final group in groups.whereType<Map>()) {
          for (final bucket in switch (group['buckets']) {
            final List buckets => buckets.whereType<Map>(),
            _ => const <Map>[],
          }) {
            final (kind, minutes) = switch (bucket['window']) {
              '5h' => ('fiveHours', 300),
              'weekly' => ('week', 10080),
              _ => ('unknown', null),
            };
            if (minutes == null) continue;
            if (bucket['remaining_fraction'] case final num left) {
              final reset = switch (bucket['reset_time']) {
                final String at => DateTime.parse(at),
                _ => null,
              };
              windows.add((
                used: (1 - left.toDouble()) * 100,
                resetsAt: reset == null || reset.millisecondsSinceEpoch == 0
                    ? null
                    : reset,
                minutes: minutes,
                kind: kind,
                name: group['name'] as String?,
              ));
            }
          }
        }
    }
  }
  return (
    windows: windows,
    resetsLeft: resetsLeft,
    firstResetExpiresAt: firstResetExpiresAt,
  );
}

/// The efforts a slug's suffix names, in their order, as a printed models
/// list's slugs carry them.
const _slugEfforts = ['none', 'low', 'medium', 'high', 'xhigh', 'max'];

/// What a models list's conversation [lines] answered (L274): each model
/// by its id, in the order it first comes, with the efforts it takes, in
/// the order the answer gives them. Claude's initialize answer names each
/// by its `resolvedModel`, else its `value`, and its
/// `supportedEffortLevels`; Codex's `model/list` each by its `model`, else
/// its `id`, and its `supportedReasoningEfforts`; a list printed as text,
/// a line each, `<slug> - <name>` or `<slug>\t<name>`, each slug its
/// model's at the effort its suffix names, before a fast one's `-fast`,
/// those efforts in their scale's order; Grok's, `  - <id>`, its default's
/// `  * <id> (default)`, each model's efforts the values of its effort
/// setting in the model cache among [kept], the files its read read in
/// its home, by their paths (S318), a model of more than one context
/// once at each, by its id with it, `grok-4.7[context=500k]` (S499). A
/// model is held once, the first kept.
List<(String, List<String>)> modelsAnswered(
  Iterable<String> lines, {
  Map<String, String> kept = const {},
}) {
  final models = <String, List<String>>{};
  final slugs = <String, Set<String>>{};
  // Grok's model cache's models, by their ids.
  final cached = <String, Map>{
    for (final text in kept.values)
      if (_object(text) case {'models': final Map models})
        for (final model in models.values)
          if (model case {'name': final String id}) id: model,
  };
  for (final line in lines) {
    final out = switch (_object(line)) {
      {'out': final String out} => out,
      _ => null,
    };
    if (out == null) continue;
    switch (_object(out)) {
      case {
        'response': {'response': {'models': final List listed}},
      }:
        for (final model in listed.whereType<Map>()) {
          final id = (model['resolvedModel'] ?? model['value']) as String?;
          if (id == null) continue;
          models.putIfAbsent(
            id,
            () => [
              for (final effort
                  in (model['supportedEffortLevels'] as List?) ?? const [])
                '$effort',
            ],
          );
        }
      case {'result': {'data': final List listed}}:
        for (final model in listed.whereType<Map>()) {
          final id = (model['model'] ?? model['id']) as String?;
          if (id == null) continue;
          models.putIfAbsent(
            id,
            () => [
              for (final effort
                  in (model['supportedReasoningEfforts'] as List?) ?? const [])
                if (effort case {'reasoningEffort': final String effort})
                  effort,
            ],
          );
        }
      case null:
        if (RegExp(r'^  [-*] (\S+)(?: \(default\))?$').firstMatch(out)?[1]
            case final id?) {
          final efforts = _grokEfforts(cached[id]);
          switch (_grokContexts(cached[id])) {
            case [_, _, ...] && final contexts:
              for (final context in contexts) {
                models.putIfAbsent('$id[context=$context]', () => efforts);
              }
            case _:
              models.putIfAbsent(id, () => efforts);
          }
          continue;
        }
        final slug = RegExp(r'^(\S+)(?: - |\t)\S').firstMatch(out)?[1];
        if (slug == null) continue;
        final fast = slug.endsWith('-fast');
        final base = fast ? slug.substring(0, slug.length - 5) : slug;
        final cut = base.lastIndexOf('-');
        final suffix = cut > 0 ? base.substring(cut + 1) : null;
        final effort = _slugEfforts.contains(suffix) ? suffix : null;
        final model = effort == null
            ? slug
            : '${base.substring(0, cut)}${fast ? '-fast' : ''}';
        (slugs[model] ??= {}).addAll([?effort]);
    }
  }
  return [
    for (final MapEntry(:key, :value) in models.entries) (key, value),
    for (final MapEntry(:key, :value) in slugs.entries)
      (
        key,
        [
          for (final effort in _slugEfforts)
            if (value.contains(effort)) effort,
        ],
      ),
  ];
}

/// The values of [model]'s effort setting, a model of Grok's cache: its
/// `effort`, `reasoning_effort` or `reasoning`, in their order; none
/// without.
List<String> _grokEfforts(Map? model) {
  for (final setting in switch (model?['parameterDefinitions']) {
    final List settings => settings,
    _ => const [],
  }) {
    if (setting case {
      'id': 'effort' || 'reasoning_effort' || 'reasoning',
      'parameterType': {'enumParameter': {'values': final List values}},
    }) {
      return [
        for (final value in values)
          if (value case {'value': final String value}) value,
      ];
    }
  }
  return const [];
}

/// The values of [model]'s `context` setting, a model of Grok's cache, in
/// their order (S499); none without.
List<String> _grokContexts(Map? model) {
  for (final setting in switch (model?['parameterDefinitions']) {
    final List settings => settings,
    _ => const [],
  }) {
    if (setting case {
      'id': 'context',
      'parameterType': {'enumParameter': {'values': final List values}},
    }) {
      return [
        for (final value in values)
          if (value case {'value': final String value}) value,
      ];
    }
  }
  return const [];
}

/// Each JSON object a conversation's [lines] printed, as `{"out": …}`
/// lines: one a line holds alone, or one a run of lines holds together
/// from the line that opens it, `{`, as Grok prints its answers over their
/// lines (S318), as its readers join them.
Iterable<Map<String, Object?>> _said(Iterable<String> lines) sync* {
  final run = <String>[];
  for (final line in lines) {
    final said = switch (_object(line)) {
      {'out': final String said} => said,
      _ => null,
    };
    if (said == null) {
      run.clear();
      continue;
    }
    if (run.isEmpty) {
      if (_object(said) case final json?) {
        yield json;
        continue;
      }
      if (!said.startsWith('{')) continue;
    }
    // Any line once one opened, a value alone in it too.
    run.add(said);
    if (_object(run.join('\n')) case final json?) {
      run.clear();
      yield json;
    }
  }
}

Map<String, Object?>? _object(String line) {
  try {
    return switch (jsonDecode(line)) {
      final Map<String, Object?> json => json,
      _ => null,
    };
  } on FormatException {
    return null;
  }
}
