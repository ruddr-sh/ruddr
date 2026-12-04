// Turns a probe's or a live run's recording into a kit's (S179; AGENTS.md,
// Sensitive content; test/contract/kits/README.md), as
// sanitize_transcript.dart turns a transcript into a fixture: each keeps
// only what the server's readers read of it, and what's of the owner's
// gets stand-ins.
//
//   dart run tool/sanitize_recording.dart <kind> <in> <out> [--hide <text>=<stand-in>]…
//
// The kinds:
//
// - `conversation`: a program's input and output, as JSON lines of
//   `{"in": …}`, `{"out": …}` and `{"exit": …}`: Claude's headless usage
//   session and Codex's app server. Each answer keeps what the usage,
//   models and lists readers read, its windows' figures and times made
//   up; a notification keeps its method alone, but Cursor's commands'.
// - `events`: hc's event notifications for a terminal, as JSON lines.
// - `hook`: a hook's input, one JSON object, keeping what the hooks read.
// - `json`: one JSON object: hc's answer to `terminal.read`, a command
//   line hc ran, or what was typed.
// - `terminal`: a terminal's raw output and input, as JSON lines of
//   `{"out": <base64>}`, `{"in": <base64>}` and `{"hook": …}`.
//
// A conversation's windows each take the next made-up figure and reset,
// in the order they come: [madeUpUsed]% then one more each, the reset an
// hour later each, so a reader that drops or swaps one reads otherwise.
// Each made-up value is of the recorded one's kind, and a window holds only
// what it held, so a live run's shape check sees what the reader would.
//
// Each `--hide` puts its stand-in in place of its text, everywhere, in
// every kind; a stand-in of a terminal's output has its text's length, so
// the screen keeps its layout. Give the owner's home folder, name and
// email, as `--hide /home/<you>=/home/someone`: they're never written in
// the repository, here or in a test. Run it on probe sessions only.
import 'dart:convert';
import 'dart:io';

/// Made-up figures for the first window's use, and its reset, in place of
/// the account's: each window after takes one more, an hour later.
const madeUpUsed = 25;
const madeUpResetEpoch = 1795204800;

/// How many windows were made up so far.
var _madeUp = 0;

/// The next window's made-up figure and reset.
({int used, int resetsAt}) _nextWindow() {
  final window = (
    used: madeUpUsed + _madeUp,
    resetsAt: madeUpResetEpoch + 3600 * _madeUp,
  );
  _madeUp++;
  return window;
}

/// [epoch] seconds as Claude writes a reset: ISO 8601, in UTC.
String _iso(int epoch) => DateTime.fromMillisecondsSinceEpoch(
  epoch * 1000,
  isUtc: true,
).toIso8601String().replaceFirst('.000Z', '.000000+00:00');

Future<void> main(List<String> args) async {
  if (args.length < 3) {
    stderr.writeln(
      'usage: sanitize_recording.dart <kind> <in> <out> [--hide <text>=<stand-in>]…',
    );
    exit(64);
  }
  final hides = <String, String>{};
  for (var i = 3; i < args.length; i++) {
    if (args[i] == '--hide' && i + 1 < args.length) {
      final pair = args[++i];
      final at = pair.indexOf('=');
      hides[pair.substring(0, at)] = pair.substring(at + 1);
    }
  }
  final text = await File(args[1]).readAsString();
  final out = switch (args[0]) {
    'conversation' => conversation(text, hides),
    'events' => _lines(text, (line) => hidden(event(line), hides)),
    'hook' => '${jsonEncode(hook(jsonDecode(hidden(text, hides))))}\n',
    'json' => '${hidden(text.trim(), hides)}\n',
    'terminal' => terminal(text, hides),
    final kind => throw ArgumentError('no kind $kind'),
  };
  await File(args[2]).writeAsString(out);
}

/// [text] with each of [hides]' texts as its stand-in.
String hidden(String text, Map<String, String> hides) {
  var out = text;
  for (final MapEntry(:key, :value) in hides.entries) {
    out = out.replaceAll(key, value);
  }
  return out;
}

String _lines(String text, String Function(String line) each) => [
  for (final line in const LineSplitter().convert(text))
    if (line.isNotEmpty) '${each(line)}\n',
].join();

/// A conversation's lines, each answer as its readers read it, its
/// windows made up from the first figure on.
String conversation(
  String text,
  Map<String, String> hides, {
  bool printed = false,
}) {
  _madeUp = 0;
  // What each request asked, by its id: Claude's control request's subtype,
  // Codex's method.
  final asked = <String, String>{};
  // Whether it's Claude's lists' talk (S230), which asks for its /skills
  // menu: its initialize keeps its commands, as no other talk's does.
  final lists = const LineSplitter()
      .convert(text)
      .any(
        (line) =>
            line.isNotEmpty &&
            switch (jsonDecode(line)) {
              {'in': final String sent} => switch (jsonDecode(sent)) {
                {'request': {'subtype': 'get_skills_dialog'}} => true,
                _ => false,
              },
              _ => false,
            },
      );
  return _lines(text, (line) {
    final entry = jsonDecode(line) as Map<String, Object?>;
    // The arguments its program ran with (S230), as a player holds the
    // server's to.
    if (entry case {'argv': final List<Object?> argv}) {
      return jsonEncode({
        'argv': [for (final word in argv) hidden('$word', hides)],
      });
    }
    if (entry case {'in': final String sent}) {
      final message = jsonDecode(sent);
      switch (message) {
        case {
          'request_id': final Object id,
          'request': {'subtype': final String s},
        }:
          asked['$id'] = s;
        case {'id': final Object id, 'method': final String method}:
          asked['$id'] = method;
      }
      return jsonEncode({'in': hidden(sent, hides)});
    }
    // What it wrote on its error output (L317), as it wrote it: a
    // program's words on why it ended, as a logged-out `agy usage`'s.
    if (entry case {'err': final String said}) {
      return jsonEncode({'err': hidden(said, hides)});
    }
    if (entry case {'out': final String said}) {
      final Object? message;
      try {
        message = jsonDecode(said);
      } on FormatException {
        // A line of no JSON, as a login shell's profile prints; [printed]'s
        // each a line of the list its program prints, kept (L274).
        return jsonEncode({'out': printed ? hidden(said, hides) : ''});
      }
      return jsonEncode({
        'out': hidden(
          jsonEncode(answer(message, asked, lists: lists)),
          hides,
        ),
      });
    }
    return line;
  });
}

/// Each map of [items], a list, with only those of [keys] it holds.
List<Map<String, Object?>> _each(Object? items, List<String> keys) => [
  for (final item in (items is List ? items : const []))
    if (item is Map)
      {
        for (final key in keys)
          if (item.containsKey(key)) key: item[key],
      },
];

/// [message] as its readers read it; with [lists], as an agent's lists'
/// talk's (S230).
Object? answer(
  Object? message,
  Map<String, String> asked, {
  bool lists = false,
}) => switch (message) {
  {
    'type': 'control_response',
    'response': {'request_id': final Object id} && final Map response,
  } =>
    {
      'type': 'control_response',
      'response': {
        'subtype': response['subtype'],
        'request_id': id,
        'error': ?response['error'],
        if (response['response'] case final Map<String, Object?> body)
          'response': switch (asked['$id']) {
            'initialize' => {
              'models': [
                for (final model in (body['models'] as List? ?? const []))
                  if (model is Map)
                    {
                      'value': model['value'],
                      // The model its alias names (L274).
                      'resolvedModel': ?model['resolvedModel'],
                      'displayName': model['displayName'],
                      'supportsEffort': model['supportsEffort'],
                      'supportedEffortLevels': model['supportedEffortLevels'],
                    },
              ],
              // Its commands, as its lists' reader reads them (S230).
              if (lists)
                'commands': _each(body['commands'], const [
                  'name',
                  'description',
                  'argumentHint',
                  'builtin',
                ]),
            },
            // Its /skills menu's rows and its built-in skills, as its
            // lists' reader reads them (S230).
            'get_skills_dialog' => {
              'skills': _each(body['skills'], const [
                'name',
                'display_name',
                'advertised',
                'source',
              ]),
            },
            'reload_skills' => {
              'skills': _each(body['skills'], const ['name', 'builtin']),
            },
            'get_usage' => {
              'rate_limits_available': body['rate_limits_available'],
              'rate_limits': _claudeLimits(body['rate_limits']),
            },
            _ => <String, Object?>{},
          },
      },
    },
  {'id': final Object id, 'error': final Map error} => {
    'id': id,
    'error': {'code': error['code'], 'message': error['message']},
  },
  {'id': final Object id, 'result': final Object? result} => {
    'id': id,
    'result': switch ((asked['$id'], result)) {
      ('account/rateLimits/read', final Map result) => {
        'rateLimits': _codexLimits(result['rateLimits']),
        if (result['rateLimitResetCredits'] case {
          'availableCount': final int count,
        })
          'rateLimitResetCredits': {'availableCount': count},
      },
      ('model/list', final Map result) => {
        'nextCursor': ?result['nextCursor'],
        'data': [
          for (final model in (result['data'] as List? ?? const []))
            if (model is Map)
              {
                for (final key in const [
                  'id',
                  'model',
                  'displayName',
                  'isDefault',
                  'defaultReasoningEffort',
                  'supportedReasoningEfforts',
                ])
                  if (model.containsKey(key)) key: model[key],
              },
        ],
      },
      // Codex's skills, as its lists' reader reads them, with no folder
      // (S230).
      ('skills/list', final Map result) => {
        'data': [
          for (final entry in (result['data'] as List? ?? const []))
            if (entry is Map)
              {
                'skills': _each(entry['skills'], const [
                  'name',
                  'description',
                  'shortDescription',
                  'scope',
                  'enabled',
                  'pluginId',
                ]),
              },
        ],
      },
      _ => <String, Object?>{},
    },
  },
  // Cursor's commands, as its lists' reader reads them (S230).
  {
    'method': 'session/update',
    'params': {
      'update': {
        'sessionUpdate': 'available_commands_update',
        'availableCommands': final Object? commands,
      },
    },
  } =>
    {
      'method': 'session/update',
      'params': {
        'update': {
          'sessionUpdate': 'available_commands_update',
          'availableCommands': [
            for (final command in _each(commands, const [
              'name',
              'description',
              'input',
            ]))
              {
                ...command,
                if (command['input'] case final Map input)
                  'input': {'hint': ?input['hint']},
              },
          ],
        },
      },
    },
  {'method': final String method} => {'method': method},
  // Antigravity's headless command's answer (S259): its status, its
  // error's words, which are agy's own, and its command's data as its
  // readers read it: its `/usage`'s groups, each by its name, each bucket
  // by its window, its share left and its reset made up, a window not
  // started keeping the epoch; its `/skills`' skills, each by its name, its
  // words and whether it's agy's own.
  {'status': final String status} && final Map said
      when said.containsKey('conversation_id') =>
    {
      'status': status,
      'error': ?said['error'],
      if (said['command'] case {
        'name': final String name,
        'data': final Map data,
      })
        'command': {'name': name, 'data': _antigravityData(name, data)},
    },
  // Cursor's dashboard answer, as its reader prints it, its one key
  // (cursor/usage.mjs): its period, a month from the made-up reset on, and
  // each pool's share used, made up; its error's words, which are its
  // reader's. Claude's turn holds a usage and an error among others.
  final Map cursor && {'usage': final Map usage} when cursor.length == 1 => {
    'usage': _cursorUsage(usage),
  },
  final Map cursor && {'error': final String error} when cursor.length == 1 => {
    'error': error,
  },
  // The account's windows a turn reports, as a token's check reads them
  // (L222): each of `unifiedWindows`' five hours and week, its share used
  // and its reset made up.
  {
    'type': 'rate_limit_event',
    'rate_limit_info': {'unifiedWindows': final Map windows},
  } =>
    {
      'type': 'rate_limit_event',
      'rate_limit_info': {'unifiedWindows': _turnWindows(windows)},
    },
  // A turn's end, as a token's check reads it (S203): whether it failed,
  // and on what; Claude's words for a failure, which are its own, and
  // made up for an answer, which is the model's.
  {'type': 'result'} && final Map result => {
    'type': 'result',
    'subtype': result['subtype'],
    'is_error': result['is_error'],
    'api_error_status': result['api_error_status'],
    'result': result['is_error'] == true
        ? result['result']
        : _likeIt(result['result']),
  },
  _ => <String, Object?>{},
};

/// A made-up stand-in for [recorded] of its own kind, so what its reader
/// would make of its shape survives the sanitizer: [number] for a number,
/// [text] for a string, a bool and null as they are, and an empty map or
/// list for one.
Object? _likeIt(
  Object? recorded, {
  num number = 0,
  String text = 'made up',
}) => switch (recorded) {
  num _ => number,
  String _ => text,
  bool _ || null => recorded,
  Map _ => const <String, Object?>{},
  _ => const <Object?>[],
};

/// Claude's windows, their figures and times made up, each of its own
/// kind, and only those it holds: the five hours', the week's and each
/// model's own week, as the usage reader reads them.
Object? _claudeLimits(Object? limits) {
  if (limits is! Map) return _likeIt(limits);
  Object? window(Object? value) {
    if (value is! Map) return _likeIt(value);
    final next = _nextWindow();
    return {
      if (value.containsKey('utilization'))
        'utilization': _likeIt(
          value['utilization'],
          number: next.used,
          text: '${next.used}',
        ),
      if (value.containsKey('resets_at'))
        'resets_at': _likeIt(
          value['resets_at'],
          number: next.resetsAt,
          text: _iso(next.resetsAt),
        ),
    };
  }

  return {
    for (final key in const ['five_hour', 'seven_day'])
      if (limits.containsKey(key)) key: window(limits[key]),
    if (limits.containsKey('model_scoped'))
      'model_scoped': switch (limits['model_scoped']) {
        final List models => [
          for (final model in models)
            if (model is Map)
              {
                if (model.containsKey('display_name'))
                  'display_name': model['display_name'],
                ...(window(model)! as Map),
              }
            else
              _likeIt(model),
        ],
        final other => _likeIt(other),
      },
  };
}

/// The windows a turn of Claude's reports in its `rate_limit_event`, their
/// figures and times made up, each of its own kind, and only those it
/// holds: the five hours' and the week's, each with its `utilization`, a
/// share of 1, and its `resetsAt`, in epoch seconds.
Map<String, Object?> _turnWindows(Map windows) {
  Object? window(Object? value) {
    if (value is! Map) return _likeIt(value);
    final next = _nextWindow();
    return {
      if (value.containsKey('utilization'))
        'utilization': _likeIt(
          value['utilization'],
          number: next.used / 100,
          text: '${next.used / 100}',
        ),
      if (value.containsKey('resetsAt'))
        'resetsAt': _likeIt(
          value['resetsAt'],
          number: next.resetsAt,
          text: _iso(next.resetsAt),
        ),
    };
  }

  return {
    for (final key in const ['five_hour', 'seven_day'])
      if (windows.containsKey(key)) key: window(windows[key]),
  };
}

/// Codex's windows, their figures and times made up, each of its own kind,
/// and only those it holds, as the usage reader reads them.
Object? _codexLimits(Object? limits) {
  if (limits is! Map) return _likeIt(limits);
  Object? window(Object? value) {
    if (value is! Map) return _likeIt(value);
    final next = _nextWindow();
    return {
      if (value.containsKey('usedPercent'))
        'usedPercent': _likeIt(
          value['usedPercent'],
          number: next.used,
          text: '${next.used}',
        ),
      if (value.containsKey('windowDurationMins'))
        'windowDurationMins': value['windowDurationMins'],
      if (value.containsKey('resetsAt'))
        'resetsAt': _likeIt(
          value['resetsAt'],
          number: next.resetsAt,
          text: _iso(next.resetsAt),
        ),
    };
  }

  return {
    for (final key in const ['primary', 'secondary'])
      if (limits.containsKey(key)) key: window(limits[key]),
  };
}

/// Cursor's usage, its figures made up and only what it holds of what its
/// reader reads: its period, starting a month before the next made-up
/// reset and ending there, in milliseconds as text, and its auto and named
/// models' pools' shares used, each the next made-up figure.
Map<String, Object?> _cursorUsage(Map usage) {
  final plan = usage['planUsage'];
  final next = _nextWindow();
  final end = next.resetsAt * 1000;
  return {
    if (usage.containsKey('billingCycleStart'))
      'billingCycleStart': '${end - 30 * 24 * 3600 * 1000}',
    if (usage.containsKey('billingCycleEnd')) 'billingCycleEnd': '$end',
    if (plan is Map)
      'planUsage': {
        for (final (index, key) in const [
          'autoPercentUsed',
          'apiPercentUsed',
        ].indexed)
          if (plan.containsKey(key))
            key: _likeIt(plan[key], number: next.used + index),
      },
  };
}

/// Antigravity's command [name]'s [data], as its readers read it: its
/// usage's windows made up, each of its own, and its skills' names, words
/// and whether each is agy's own; nothing of any other command's.
Map<String, Object?> _antigravityData(String name, Map data) => switch (name) {
  'usage' => {
    'groups': [
      for (final group in _each(data['groups'], const ['name', 'buckets']))
        {
          'name': group['name'],
          'buckets': [
            for (final bucket in _each(group['buckets'], const [
              'window',
              'remaining_fraction',
              'reset_time',
            ]))
              _antigravityBucket(bucket),
          ],
        },
    ],
  },
  'skills' => {
    'skills': _each(data['skills'], const ['name', 'description', 'builtin']),
  },
  _ => const <String, Object?>{},
};

/// An Antigravity [bucket], its share left the next made-up figure's
/// remainder and its reset the next made-up one, a window not started yet
/// keeping the epoch, its reset none.
Map<String, Object?> _antigravityBucket(Map<String, Object?> bucket) {
  final next = _nextWindow();
  final epoch = switch (bucket['reset_time']) {
    final String at => DateTime.tryParse(at)?.millisecondsSinceEpoch == 0,
    _ => false,
  };
  return {
    'window': bucket['window'],
    if (bucket.containsKey('remaining_fraction'))
      'remaining_fraction': _likeIt(
        bucket['remaining_fraction'],
        number: (100 - next.used) / 100,
      ),
    if (bucket.containsKey('reset_time'))
      'reset_time': epoch
          ? bucket['reset_time']
          : DateTime.fromMillisecondsSinceEpoch(
              next.resetsAt * 1000,
              isUtc: true,
            ).toIso8601String().replaceFirst('.000Z', 'Z'),
  };
}

/// An hc event as the server reads it: a labels event without
/// `ruddr.limits`, the account's use its status line tells, which the
/// usage recordings stand for, made up.
String event(String line) {
  final event = jsonDecode(line) as Map<String, Object?>;
  if (event case {'type': 'labels', 'data': {'labels': final Map labels}}) {
    labels.remove('ruddr.limits');
  }
  return jsonEncode(event);
}

/// A hook's input, as the hooks read it: its event, its tool, and its
/// tool's input, which Allow?'s card and a question's decisions show; a
/// session's start's session, transcript and source, which its labels
/// name (on-session-start.sh); Cursor's stop's generation, model and
/// tokens, which its lines tell, and its shell command's tool call, by
/// which it marks the command on its way (S276; cursor/on-event.sh).
Map<String, Object?> hook(Object? input) {
  if (input is! Map) {
    throw const FormatException('a hook\'s input is an object');
  }
  return {
    for (final key in [
      'hook_event_name',
      'tool_name',
      'tool_input',
      ...switch (input['hook_event_name']) {
        'SessionStart' => ['session_id', 'transcript_path', 'source'],
        'stop' => [
          'generation_id',
          'model',
          'input_tokens',
          'output_tokens',
          'cache_read_tokens',
          'cache_write_tokens',
        ],
        'beforeShellExecution' || 'afterShellExecution' => ['tool_use_id'],
        _ => const <String>[],
      },
    ])
      if (input.containsKey(key)) key: input[key],
  };
}

/// A terminal's events, their bytes with each hidden text as a stand-in of
/// its length: hidden in each way's whole stream, its output's and its
/// input's, so a text that two chunks split is hidden too, and each chunk
/// keeps its length and its place.
String terminal(String text, Map<String, String> hides) {
  final sameLength = {
    for (final MapEntry(:key, :value) in hides.entries)
      key: _ofLength(value, utf8.encode(key).length),
  };
  final entries = [
    for (final line in const LineSplitter().convert(text))
      if (line.isNotEmpty) jsonDecode(line) as Map<String, Object?>,
  ];
  // Each way's stream, hidden whole, then cut where its chunks were.
  final streams = <String, List<int>>{};
  for (final way in const ['out', 'in']) {
    final stream = <int>[
      for (final entry in entries)
        if (entry[way] case final String bytes) ...base64.decode(bytes),
    ];
    streams[way] = hiddenBytes(stream, sameLength);
  }
  // Where each way's next chunk starts in its hidden stream.
  final at = {'out': 0, 'in': 0};
  List<int> next(String way, int length) =>
      streams[way]!.sublist(at[way]!, at[way] = at[way]! + length);
  return [
    for (final entry in entries)
      '${jsonEncode({
        for (final MapEntry(:key, :value) in entry.entries) key: switch ((key, value)) {
            ('out' || 'in', final String bytes) => base64.encode(
              next(key, base64.decode(bytes).length),
            ),
            (_, final String text) => hidden(text, hides),
            _ => value,
          },
      })}\n',
  ].join();
}

/// [standIn]'s ASCII characters, repeated or cut to [length]: as many
/// bytes as the text it stands for, in UTF-8.
String _ofLength(String standIn, int length) {
  final ascii = [
    for (final rune in standIn.runes)
      if (rune < 128) rune,
  ];
  final from = ascii.isEmpty ? 'x'.codeUnits : ascii;
  return String.fromCharCodes([
    for (var i = 0; i < length; i++) from[i % from.length],
  ]);
}

/// [bytes] with each of [hides]' texts, as UTF-8, as its stand-in: byte by
/// byte, so a chunk that splits a character stays as it came.
List<int> hiddenBytes(List<int> bytes, Map<String, String> hides) {
  var out = bytes;
  for (final MapEntry(:key, :value) in hides.entries) {
    final from = utf8.encode(key);
    final to = utf8.encode(value);
    final next = <int>[];
    for (var i = 0; i < out.length;) {
      var match = i + from.length <= out.length;
      for (var j = 0; match && j < from.length; j++) {
        if (out[i + j] != from[j]) match = false;
      }
      if (match) {
        next.addAll(to);
        i += from.length;
      } else {
        next.add(out[i++]);
      }
    }
    out = next;
  }
  return out;
}
