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
//   up; a notification keeps its method alone. An answer printed as one
//   JSON object over its lines, as Grok's, is kept over its lines, each
//   indented as Grok indents it, so its reader still joins them.
// - `models`: what a models read reads in its agent's home besides its
//   answer (ModelPart.readsInHome), Grok's model cache: each model's id,
//   name and settings' values, as its reader reads them.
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
    'models' => modelsKept(text),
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
  text = _printedAnswers(text);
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
      final kept = answer(message, asked, lists: lists);
      // One printed over its lines, as its program printed it.
      if (entry[_spread] == true) {
        return [
          for (final each in _indented.convert(kept).split('\n'))
            jsonEncode({'out': hidden(each, hides)}),
        ].join('\n');
      }
      return jsonEncode({'out': hidden(jsonEncode(kept), hides)});
    }
    return line;
  });
}

/// The mark of a conversation's line that stands for an answer its program
/// printed over its lines ([_printedAnswers]), kept so ([conversation]).
const _spread = 'spread';

/// How Grok indents a JSON answer it prints over its lines.
const _indented = JsonEncoder.withIndent('  ');

/// [text], a conversation's lines, with each run of its output's lines
/// that hold no JSON alone but one JSON object together, from the line
/// that opens it, `{`, as Grok prints its `usage --json` and `inspect
/// --json` (S318), as one line of it, marked [_spread], which
/// [conversation] keeps over its lines again; a run that never closes one
/// kept as it was.
String _printedAnswers(String text) {
  final lines = const LineSplitter().convert(text);
  final out = <String>[];
  final run = <String>[];
  final said = <String>[];
  for (final line in lines) {
    final printed = line.isEmpty
        ? null
        : switch (jsonDecode(line)) {
            {'out': final String said} => said,
            _ => null,
          };
    // Any line once one opened, a value alone in it too.
    if (printed != null &&
        (run.isNotEmpty || (printed.startsWith('{') && !_isJson(printed)))) {
      run.add(line);
      said.add(printed);
      if (_object(said.join('\n')) case final joined?) {
        out.add(jsonEncode({'out': jsonEncode(joined), _spread: true}));
        run.clear();
        said.clear();
      }
      continue;
    }
    out
      ..addAll(run)
      ..add(line);
    run.clear();
    said.clear();
  }
  out.addAll(run);
  return [for (final line in out) '$line\n'].join();
}

/// What [text] holds as one JSON object; null for none.
Map<String, Object?>? _object(String text) {
  try {
    return switch (jsonDecode(text)) {
      final Map<String, Object?> json => json,
      _ => null,
    };
  } on FormatException {
    return null;
  }
}

/// Whether [text] reads as JSON alone.
bool _isJson(String text) {
  try {
    jsonDecode(text);
    return true;
  } on FormatException {
    return false;
  }
}

/// [text], a models read's file of Grok's, its model cache
/// (`agent-host/models_cache.json`), as its reader reads it: each model by
/// its key, its id, `name`, its `clientDisplayName`, and each of its
/// settings by its `id` and the values it takes; nothing of its login's.
String modelsKept(String text) {
  final cache = jsonDecode(text);
  final models = cache is Map && cache['models'] is Map
      ? cache['models'] as Map
      : const {};
  return '${jsonEncode({
    'models': {
      for (final MapEntry(:key, :value) in models.entries)
        if (value is Map) '$key': {
            'name': value['name'],
            'clientDisplayName': ?value['clientDisplayName'],
            'parameterDefinitions': [
              for (final setting in switch (value['parameterDefinitions']) {
                final List settings => settings,
                _ => const [],
              })
                if (setting is Map) {
                    'id': setting['id'],
                    'parameterType': {
                      for (final MapEntry(key: type, value: values) in (setting['parameterType'] as Map? ?? const {}).entries) '$type': {
                          'values': [
                            for (final each in switch (values) {
                              {'values': final List values} => values,
                              _ => const [],
                            })
                              if (each is Map) {'value': each['value']},
                          ],
                        },
                    },
                  },
            ],
          },
    },
  })}\n';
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
        if (result['rateLimitResetCredits']
            case {
                  'availableCount': final int count,
                } &&
                final Map credits)
          'rateLimitResetCredits': {
            'availableCount': count,
            if (credits.containsKey('credits'))
              'credits': _codexCredits(credits['credits']),
          },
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
      // Antigravity's ACP session, as its lists' reader reads it: its id
      // alone, which its clean removes (S389); its account's tier and its
      // models left out.
      ('session/new', final Map result) => {
        'sessionId': ?result['sessionId'],
      },
      _ => <String, Object?>{},
    },
  },
  // Antigravity's ACP commands (S389), as its lists' reader reads them:
  // each by its name and its words.
  {
    'method': 'session/update',
    'params':
        {
          'update':
              {'sessionUpdate': 'available_commands_update'} &&
              final Map update,
        } &&
        final Map params,
  } =>
    {
      'method': 'session/update',
      'params': {
        'sessionId': ?params['sessionId'],
        'update': {
          'sessionUpdate': 'available_commands_update',
          'availableCommands': _each(update['availableCommands'], const [
            'name',
            'description',
          ]),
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
  // Grok's `usage --json` (S318): its status and its period, its window's
  // share used and reset made up; its plan, its pay-as-you-go and anything
  // else it holds, as its `partialFailure` (S414), left out.
  {'status': final String status, 'period': final Object? period} &&
      final Map said =>
    {'status': status, 'period': period, ..._grokWindow(said)},
  // Grok's `whoami --format json` (S318): its status and whether its login
  // works; the account it names, its email and names, left out.
  {'status': final String status, 'isAuthenticated': final bool works} => {
    'status': status,
    'isAuthenticated': works,
  },
  // Claude's `auth status --json` (S710): whether its login works and when
  // it runs out, made up in the form it's written in; the account it names,
  // its organisation, its plan and its folders, left out.
  {'loggedIn': final bool works} && final Map said => {
    'loggedIn': works,
    if (said.containsKey('loginExpiresAt'))
      'loginExpiresAt': _likeTime(said['loginExpiresAt']),
  },
  // Grok's `inspect --json` (S318): its skills, each by its name, its
  // words, where it comes from and whether you can run it; nothing else of
  // its configuration's, its folders' paths among it.
  {'grokVersion': _, 'skills': final List skills} => {
    'skills': [
      for (final skill in skills)
        if (skill is Map)
          {
            'name': skill['name'],
            'description': skill['description'],
            'source': {'type': ?(skill['source'] as Map?)?['type']},
            'userInvocable': skill['userInvocable'],
          },
    ],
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

/// A made-up time written as [recorded] is, digit for digit, so its reader
/// takes it, or leaves it, as it would that one; [_likeIt]'s for what is no
/// time's words.
Object? _likeTime(Object? recorded) {
  if (recorded is! String || DateTime.tryParse(recorded) == null) {
    return _likeIt(recorded);
  }
  const digits = '20270105194913255000';
  var next = 0;
  return recorded.replaceAllMapped(
    RegExp(r'\d'),
    (_) => digits[next++ % digits.length],
  );
}

/// Grok's window in [said], its usage's answer, its week or its month,
/// its share used and its reset made up, each of its own kind, and only
/// those it holds.
Map<String, Object?> _grokWindow(Map said) {
  final next = _nextWindow();
  return {
    if (said.containsKey('usedPercent'))
      'usedPercent': _likeIt(said['usedPercent'], number: next.used),
    if (said.containsKey('resetsAt'))
      'resetsAt': _likeIt(
        said['resetsAt'],
        number: next.resetsAt,
        text: DateTime.fromMillisecondsSinceEpoch(
          next.resetsAt * 1000,
          isUtc: true,
        ).toIso8601String(),
      ),
  };
}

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

/// A reset credit's status as Codex's schema words it, as `available`.
final _statusWord = RegExp(r'^[A-Za-z_]+$');

/// Codex's reset credits as the usage reader reads them (S363): each one's
/// status, and when it expires made up, each of its own kind, the first a
/// month after the first window's made-up reset, each after it a day
/// later, while one that never expires keeps its null. Nothing else of a
/// credit's: its id, its title and words, when it was granted, nor a
/// status that isn't a word of its schema's.
Object? _codexCredits(Object? credits) {
  if (credits is! List) return _likeIt(credits);
  var made = 0;
  return [
    for (final credit in credits)
      if (credit is Map)
        {
          // A word of its schema's, as `available`; what else it holds, as
          // words of its own, never goes in.
          if (credit['status'] case final String status
              when _statusWord.hasMatch(status))
            'status': status,
          if (credit.containsKey('expiresAt'))
            'expiresAt': _likeIt(
              credit['expiresAt'],
              number: madeUpResetEpoch + 30 * 86400 + 86400 * made++,
            ),
        },
  ];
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

/// A rest a mirror read (S317; TranscriptMirrors), as a kit keeps it: its
/// session, state and times, when its messages went in, and what its agent
/// kept then, each file as its mirror reads it: Grok's compactions, model
/// and effort whole; of its `usage.json`, each turn's number, end, model,
/// calls and input tokens. Nothing else of its session's, such as the
/// folders it worked in, goes in.
String rest(String line) {
  final rest = jsonDecode(line) as Map<String, Object?>;
  final files = (rest['files'] as Map? ?? const {}).cast<String, Object?>();
  Object? json(Object? text) {
    if (text is! String) return null;
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  return jsonEncode({
    ...rest,
    'files': {
      for (final MapEntry(:key, :value) in files.entries)
        key: switch ((key, json(value))) {
          ('usage.json', {'turns': final List turns}) => jsonEncode({
            'turns': [
              for (final turn in turns)
                if (turn is Map)
                  {
                    for (final field in const [
                      'turnNumber',
                      'endedAt',
                      'primaryModelId',
                      'modelCalls',
                      'inputTokens',
                    ])
                      if (turn.containsKey(field)) field: turn[field],
                  },
            ],
          }),
          _ => value,
        },
    },
  });
}

/// A hook's input, as the hooks read it: its event, its tool, and its
/// tool's input, which Allow?'s card and a question's decisions show; a
/// session's start's session, transcript and source, which its labels
/// name (on-session-start.sh).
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
  final ofLength = sameLength(hides);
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
    streams[way] = hiddenBytes(stream, ofLength);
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

/// [hides] with each stand-in made as many bytes as the text it stands
/// for, in UTF-8, as a recording whose bytes keep their places takes them:
/// a terminal's ([terminal]), a store's (`grok/kit_store.mjs`).
Map<String, String> sameLength(Map<String, String> hides) => {
  for (final MapEntry(:key, :value) in hides.entries)
    key: _ofLength(value, utf8.encode(key).length),
};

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
