import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'cursor_kit.dart';

/// The fake `hc` and `ruddr` of [HookRun] and the launch's
/// (cursor_launch.dart): each call recorded in `calls` under PROBE_ROOT,
/// its command's name and its arguments; `hc` failing while `refuses`
/// is there, as an hc unavailable does; `hc events` playing the lines of
/// `events` there, when it holds any, then ending, as hc's events end
/// with their core; and `hc read` printing the screens of `screens`
/// there, a JSON list, one each read, its last from then on; and
/// `ruddr hook`, as the CLI's, reading its input to its end (S268), kept
/// in `hooked` there.
const fakeCommands = '''#!/usr/bin/python3
import json
import os
import sys

root = os.environ['PROBE_ROOT']
with open(os.path.join(root, 'calls'), 'a') as log:
    log.write(json.dumps([os.path.basename(sys.argv[0])] + sys.argv[1:]) + '\\n')
if os.path.basename(sys.argv[0]) == 'hc' and os.path.exists(os.path.join(root, 'refuses')):
    sys.exit(1)
if sys.argv[1:2] == ['hook']:
    with open(os.path.join(root, 'hooked'), 'a') as hooked:
        hooked.write(sys.stdin.read())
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

/// The fake `date`: PROBE_NOW, the seconds the caller asks for.
const fakeDate = '#!/bin/sh\necho "\$PROBE_NOW"\n';

/// What the hooks call besides `hc`, `ruddr` and `date`, each of which a
/// Mac has (S268, S276): its system's tools, and no jq. Cursor's launch and
/// hooks call Node too, the one Cursor's CLI carries ([cursorNodeIn]).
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
  'dirname',
  'readlink',
  'cksum',
  'mkfifo',
  'ls',
  'awk',
  'tr',
  'base64',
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

/// The clock of Cursor's Node in a run, for `cursor/hook.mjs` (S276;
/// mechanics only): `Date` reads PROBE_NOW, in milliseconds since the
/// epoch, where the run gives one, else the time it is.
const nodeClock = r'''
const now = process.env.PROBE_NOW;
if (now) {
  const at = Number(now);
  const Real = Date;
  globalThis.Date = class extends Real {
    constructor(...args) {
      super(...(args.length === 0 ? [at] : args));
    }

    static now() {
      return at;
    }
  };
}
''';

/// Writes in [folder] the Node a run's Cursor carries beside its CLI
/// (mechanics only): Cursor's own ([cursorNode]), on the run's clock
/// ([nodeClock]) for `cursor/hook.mjs`; with [readsNothing], a reader
/// (`cursor/reader.mjs`) that reads nothing, and records what its
/// follower runs with in PROBE_ROOT's `follower`.
Future<void> cursorNodeIn(String folder, {bool readsNothing = false}) async {
  final node = cursorNode();
  final clock = await File('$folder/clock.mjs').writeAsString(nodeClock);
  // What its reader does: record its follower and read nothing, or read.
  final reader = readsNothing
      ? r'''case " $* " in *" --follow "*) printf '%s\n' "$@" > "$PROBE_ROOT/follower" ;; esac
    exit 0'''
      : "exec '$node' \"\$@\"";
  final script = await File('$folder/node').writeAsString('''#!/bin/sh
case " \$* " in
  *"/reader.mjs "*)
    $reader ;;
esac
exec '$node' --import '${clock.uri}' "\$@"
''');
  await Process.run('/bin/chmod', ['+x', script.path]);
}

/// hc's events for terminal [terminal], as `hc events --json --terminal`
/// prints them, one JSON line each: its snapshot first, then each of
/// [events], `(type, data)`, then a heartbeat; then, given [afterHeartbeat],
/// each of those and a heartbeat again (mechanics only).
String hcEvents(
  String terminal,
  List<(String, Object?)> events, {
  List<(String, Object?)> afterHeartbeat = const [],
}) {
  var seq = 1;
  String event(String type, Object? data) => jsonEncode({
    'jsonrpc': '2.0',
    'method': 'event',
    'params': {'data': data, 'seq': ++seq, 'terminal': terminal, 'type': type},
  });
  String heartbeat() => jsonEncode({
    'jsonrpc': '2.0',
    'method': 'heartbeat',
    'params': {'seq': seq},
  });
  return [
    jsonEncode({'channel': null, 'seq': seq, 'terminals': <Object?>[]}),
    for (final (type, data) in events) event(type, data),
    heartbeat(),
    if (afterHeartbeat.isNotEmpty) ...[
      for (final (type, data) in afterHeartbeat) event(type, data),
      heartbeat(),
    ],
  ].map((line) => '$line\n').join();
}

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
  /// the seconds, `date +%s`, and refuses anything else ([macDate]). With
  /// [cursor], Cursor's Node is installed, off the hooks' PATH as Cursor's
  /// CLI is, at [node], on the run's clock ([cursorNodeIn]).
  static Future<HookRun> create({
    bool commandsOnPath = true,
    bool asOnAMac = false,
    bool cursor = false,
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
    if (cursor) {
      final installed = await Directory(
        '${root.path}/share/cursor-agent/versions/1',
      ).create(recursive: true);
      await cursorNodeIn(installed.path);
    }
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

  /// Cursor's Node, as its install puts it beside its CLI, made with
  /// [create]'s `cursor`.
  String get node => '$root/share/cursor-agent/versions/1/node';

  /// Starts Cursor's own process as its CLI execs it, once [create]'s
  /// `cursor` made its Node ([node]): that Node on the `index.js` beside
  /// it, which guards itself as Cursor does on Linux, through the native
  /// addon of Cursor's own install ([cursorNode]), so its own user reads
  /// nothing of it through `/proc` but its command line (probed
  /// 2026-11-30), then waits. It's started once guarded, and stopped by its
  /// pid after the test (mechanics only).
  ///
  /// Throws [StateError] where it can't guard itself.
  Future<Process> startCursor() async {
    final installed = File(node).parent.path;
    final script = await File('$installed/index.js').writeAsString(r'''
const { readdirSync } = require('node:fs');
const folder = process.argv[2];
const addon = readdirSync(folder).find((name) => /^merkle-tree-napi\..*\.node$/.test(name));
if (!addon || !require(`${folder}/${addon}`).denySameUserMemoryAccess()) {
  console.log('unguarded');
  process.exit(1);
}
console.log('guarded');
setInterval(() => {}, 1 << 30);
''');
    final cursor = await Process.start(
      node,
      [script.path, File(cursorNode()).parent.path],
      environment: {'PATH': '/usr/bin:/bin'},
    );
    addTearDown(() async {
      cursor.kill();
      await cursor.exitCode;
    });
    unawaited(cursor.stderr.drain<void>());
    final first = await cursor.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .first;
    if (first != 'guarded') {
      throw StateError('Cursor\'s stand-in couldn\'t guard itself: $first');
    }
    return cursor;
  }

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
  /// hook asks for: `date`'s seconds, Cursor's Node's milliseconds; with
  /// none, Node's clock is the time it is: what it answered.
  Future<String> run(
    String script, {
    List<String> arguments = const [],
    required Map<String, String> environment,
    Map<String, Object?> input = const {},
    String? text,
    int? now = 0,
  }) async {
    final process = await Process.start(
      '/bin/sh',
      ['hooks/$script', ...arguments],
      environment: {
        'PATH': asOnAMac ? '$root/bin:$root/system' : '$root/bin:/usr/bin:/bin',
        'HOME': '$root/home',
        'XDG_RUNTIME_DIR': root,
        'PROBE_ROOT': root,
        'PROBE_NOW': ?now?.toString(),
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

  /// Has the fake `hc` refuse each call from now on, as one unavailable
  /// does, with [refuses]; else take them.
  Future<void> hcRefuses(bool refuses) async {
    final refusing = File('$root/refuses');
    if (refuses) {
      await refusing.writeAsString('');
    } else if (await refusing.exists()) {
      await refusing.delete();
    }
  }

  /// What the `ruddr hook` calls it made read, as one text.
  Future<String> hooked() async {
    final file = File('$root/hooked');
    return await file.exists() ? file.readAsString() : '';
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
