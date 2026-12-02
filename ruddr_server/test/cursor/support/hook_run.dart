import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// The fake `hc` and `ruddr` of [HookRun] and the launch's
/// (cursor_launch.dart): each call recorded in `calls` under PROBE_ROOT,
/// its command's name and its arguments; `hc events` playing the lines of
/// `events` there, when it holds any, then ending, as hc's events end
/// with their core; and `hc read` printing the screens of `screens`
/// there, a JSON list, one each read, its last from then on; and
/// `ruddr hook`, as the CLI's, reading its input to its end (S268).
const fakeCommands = '''#!/usr/bin/python3
import json
import os
import sys

root = os.environ['PROBE_ROOT']
with open(os.path.join(root, 'calls'), 'a') as log:
    log.write(json.dumps([os.path.basename(sys.argv[0])] + sys.argv[1:]) + '\\n')
if sys.argv[1:2] == ['hook']:
    sys.stdin.read()
if sys.argv[1:2] == ['events']:
    events = os.path.join(root, 'events')
    if os.path.exists(events):
        with open(events) as lines:
            sys.stdout.write(lines.read())
if sys.argv[1:2] == ['read']:
    screens = os.path.join(root, 'screens')
    if os.path.exists(screens):
        reads = os.path.join(root, 'reads')
        count = len(open(reads).read()) if os.path.exists(reads) else 0
        with open(reads, 'a') as mark:
            mark.write('.')
        with open(screens) as text:
            shown = json.load(text)
        sys.stdout.write(shown[min(count, len(shown) - 1)])
''';

/// The fake `date`: an ISO time, PROBE_AT, when asked for UTC (`-u`), else
/// PROBE_NOW, the milliseconds or seconds the caller asks for.
const fakeDate =
    '#!/bin/sh\n'
    'if [ "\$1" = -u ]; then echo "\$PROBE_AT"; else echo "\$PROBE_NOW"; fi\n';

/// What the hooks call besides `hc`, `ruddr` and `date`, each of which a
/// Mac has (S268): POSIX's tools, and no jq.
const macTools = [
  'cat',
  'sed',
  'grep',
  'tail',
  'wc',
  'cut',
  'mkdir',
  'rm',
  'sleep',
];

/// Makes [folder] the system folder of a Mac's PATH, as the hooks call it:
/// a link to each of [macTools] as this machine has it, and nothing else
/// (mechanics only).
Future<void> macSystem(String folder) async {
  await Directory(folder).create(recursive: true);
  for (final tool in macTools) {
    final found = Process.runSync('/bin/sh', ['-c', 'command -v $tool']);
    await Link('$folder/$tool').create((found.stdout as String).trim());
  }
}

/// The `date` of a Mac's PATH, as the hooks may call it (S268): `date +%s`,
/// which BSD's and GNU's both write, PROBE_NOW; any other format, as GNU's
/// `%N`, `%3N` or `-u`, it refuses, as no BSD `date` writes it so.
const macDate = r'''#!/bin/sh
if [ "$#" = 1 ] && [ "$1" = '+%s' ]; then
  echo "$PROBE_NOW"
else
  echo "date: illegal time format: $*" >&2
  exit 1
fi
''';

/// hc's events for terminal [terminal], as `hc events --json --terminal`
/// prints them, one JSON line each: its snapshot first, then each of
/// [events], `(type, data)`, then a heartbeat (mechanics only).
String hcEvents(String terminal, List<(String, Object?)> events) => [
  jsonEncode({'channel': null, 'seq': 1, 'terminals': <Object?>[]}),
  for (final (index, (type, data)) in events.indexed)
    jsonEncode({
      'jsonrpc': '2.0',
      'method': 'event',
      'params': {
        'data': data,
        'seq': index + 2,
        'terminal': terminal,
        'type': type,
      },
    }),
  jsonEncode({
    'jsonrpc': '2.0',
    'method': 'heartbeat',
    'params': {'seq': events.length + 1},
  }),
].map((line) => '$line\n').join();

/// Ruddr's real hooks, in `hooks/`, run as an agent runs them, with a
/// fake `hc` and a fake `ruddr` that record their calls ([fakeCommands]),
/// a fake `date` that reads the run's time, and a file in place of its
/// agent's terminal; its folders are scratch ones of its own, removed
/// after the test or group that made it (mechanics only).
final class HookRun {
  HookRun._(this.root, this.commands, {this.asOnAMac = false});

  /// With the fake `hc` and `ruddr` on the hooks' PATH, or, with
  /// [commandsOnPath] false, in a folder of their own off it, where only
  /// their full paths, [hc] and [cli], reach them. With [asOnAMac], the
  /// hooks' PATH holds what a Mac has of what they call alone ([macTools]),
  /// and no jq, and its `date` writes only what BSD's and GNU's both do,
  /// the seconds, `date +%s`, and refuses anything else ([macDate]).
  static Future<HookRun> create({
    bool commandsOnPath = true,
    bool asOnAMac = false,
  }) async {
    final root = await Directory.systemTemp.createTemp('hook-run.');
    addTearDown(() => root.delete(recursive: true));
    final commands = '${root.path}/${commandsOnPath ? 'bin' : 'given'}';
    await Directory('${root.path}/bin').create();
    await Directory(commands).create(recursive: true);
    final hc = File('$commands/hc');
    await hc.writeAsString(fakeCommands);
    final ruddr = File('$commands/ruddr');
    await ruddr.writeAsString(fakeCommands);
    final date = File('${root.path}/bin/date');
    await date.writeAsString(asOnAMac ? macDate : fakeDate);
    await Process.run('/bin/chmod', ['+x', hc.path, ruddr.path, date.path]);
    if (asOnAMac) await macSystem('${root.path}/system');
    return HookRun._(root.path, commands, asOnAMac: asOnAMac);
  }

  /// Whether the hooks' PATH is a Mac's ([create]).
  final bool asOnAMac;

  final String root;

  /// The folder of the fake `hc` and `ruddr`.
  final String commands;

  /// The fake `hc`'s full path.
  String get hc => '$commands/hc';

  /// The fake `ruddr`'s full path.
  String get cli => '$commands/ruddr';

  /// The file that stands for its agent's terminal.
  String get terminal => '$root/terminal';

  /// Has `hc events` play [lines] ([hcEvents]).
  Future<void> playEvents(String lines) =>
      File('$root/events').writeAsString(lines);

  /// Has `hc read` print [screens], one each read, the last from then on.
  Future<void> playScreens(List<String> screens) async {
    // Whole at once, as `hc read` may read it while a hook runs.
    final next = await File(
      '$root/screens.next',
    ).writeAsString(jsonEncode(screens));
    await next.rename('$root/screens');
  }

  /// Runs the hook [script], in `hooks/`, with [arguments] on [input], or
  /// on [text], as given, in its place, in an agent launched as
  /// [environment] says, at [now], the clock's reading in whatever unit the
  /// hook asks `date` for, [at] when it asks for UTC in ISO: what it
  /// answered.
  Future<String> run(
    String script, {
    List<String> arguments = const [],
    required Map<String, String> environment,
    Map<String, Object?> input = const {},
    String? text,
    int now = 0,
    String at = '1970-01-01T00:00:00.000Z',
  }) async {
    final process = await Process.start(
      '/bin/sh',
      ['hooks/$script', ...arguments],
      environment: {
        'PATH': asOnAMac ? '$root/bin:$root/system' : '$root/bin:/usr/bin:/bin',
        'HOME': '$root/home',
        'XDG_RUNTIME_DIR': root,
        'PROBE_ROOT': root,
        'PROBE_NOW': '$now',
        'PROBE_AT': at,
        ...environment,
      },
      includeParentEnvironment: false,
    );
    process.stdin.write(text ?? jsonEncode(input));
    await process.stdin.close();
    final answer = await process.stdout.transform(utf8.decoder).join();
    await process.stderr.drain<void>();
    await process.exitCode;
    return answer;
  }

  /// What was written to its agent's terminal, as text.
  Future<String> written() async {
    final file = File(terminal);
    return await file.exists() ? file.readAsString() : '';
  }

  /// The calls of `hc` and `ruddr` it made, each the command's name and
  /// its arguments.
  Future<List<List<String>>> calls() async {
    final file = File('$root/calls');
    if (!await file.exists()) return const [];
    return [
      for (final line in await file.readAsLines())
        (jsonDecode(line) as List).cast<String>(),
    ];
  }
}
