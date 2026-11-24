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
//   session and Codex's app server. Each answer keeps what the usage and
//   models readers read, its windows' figures and times made up; a
//   notification keeps its method alone.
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

/// A conversation's lines, each answer as its readers read it.
String conversation(String text, Map<String, String> hides) {
  // What each request asked, by its id: Claude's control request's subtype,
  // Codex's method.
  final asked = <String, String>{};
  return _lines(text, (line) {
    final entry = jsonDecode(line) as Map<String, Object?>;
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
    if (entry case {'out': final String said}) {
      final Object? message;
      try {
        message = jsonDecode(said);
      } on FormatException {
        // A line of no JSON, as a login shell's profile prints.
        return jsonEncode({'out': ''});
      }
      return jsonEncode({
        'out': hidden(jsonEncode(answer(message, asked)), hides),
      });
    }
    return line;
  });
}

/// [message] as its readers read it.
Object? answer(Object? message, Map<String, String> asked) => switch (message) {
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
                      'displayName': model['displayName'],
                      'supportsEffort': model['supportsEffort'],
                      'supportedEffortLevels': model['supportedEffortLevels'],
                    },
              ],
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
      _ => <String, Object?>{},
    },
  },
  {'method': final String method} => {'method': method},
  _ => <String, Object?>{},
};

/// Claude's windows, their figures and times made up: the five hours', the
/// week's and each model's own week, as the usage reader reads them.
Object? _claudeLimits(Object? limits) {
  if (limits is! Map) return limits;
  Map<String, Object?> madeUp() {
    final next = _nextWindow();
    return {'utilization': next.used, 'resets_at': _iso(next.resetsAt)};
  }

  Object? window(Object? value) => value is Map ? madeUp() : null;
  return {
    'five_hour': window(limits['five_hour']),
    'seven_day': window(limits['seven_day']),
    if (limits['model_scoped'] case final List models)
      'model_scoped': [
        for (final model in models)
          if (model is Map)
            {'display_name': model['display_name'], ...madeUp()},
      ],
  };
}

/// Codex's windows, their figures and times made up, as the usage reader
/// reads them.
Object? _codexLimits(Object? limits) {
  if (limits is! Map) return limits;
  Object? window(Object? value) {
    if (value is! Map) return null;
    final next = _nextWindow();
    return {
      'usedPercent': next.used,
      'windowDurationMins': value['windowDurationMins'],
      'resetsAt': next.resetsAt,
    };
  }

  return {
    'primary': window(limits['primary']),
    'secondary': window(limits['secondary']),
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
/// tool's input, which Allow?'s card and a question's decisions show.
Map<String, Object?> hook(Object? input) {
  if (input is! Map) {
    throw const FormatException('a hook\'s input is an object');
  }
  return {
    for (final key in const ['hook_event_name', 'tool_name', 'tool_input'])
      if (input.containsKey(key)) key: input[key],
  };
}

/// A terminal's events, their bytes with each hidden text as a stand-in of
/// its length.
String terminal(String text, Map<String, String> hides) {
  final sameLength = {
    for (final MapEntry(:key, :value) in hides.entries)
      key: value.length == key.length
          ? value
          : (value * (key.length ~/ value.length + 1)).substring(0, key.length),
  };
  return _lines(text, (line) {
    final entry = jsonDecode(line) as Map<String, Object?>;
    return jsonEncode({
      for (final MapEntry(:key, :value) in entry.entries)
        key: switch ((key, value)) {
          ('out' || 'in', final String bytes) => base64.encode(
            hiddenBytes(base64.decode(bytes), sameLength),
          ),
          (_, final String text) => hidden(text, hides),
          _ => value,
        },
    });
  });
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
