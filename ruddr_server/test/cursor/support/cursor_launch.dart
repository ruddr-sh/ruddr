import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'hook_run.dart';

/// The real `hooks/cursor/launch.sh`, run as a Cursor agent's terminal runs
/// it, in hc terminal `t7`, on a PATH of what a Mac has of what it calls
/// alone, and no jq ([macTools]), with a fake Cursor CLI that records what
/// it runs with, and the chat's transcript as it starts, and, asked for
/// its status, says it's logged in, or `Not logged in` once [logOut] made
/// it so; a fake `hc` that records its calls and plays the events given it
/// ([fakeCommands]); a fake `tty` that names a file in place of its
/// terminal; a `date` that writes the seconds alone ([macDate]); and beside
/// the CLI, Cursor's own Node, on the run's clock, whose reader, unless
/// [reads], records what its follower runs with and reads nothing
/// ([cursorNodeIn]). Its home, config and state folders are scratch ones
/// of its own, removed after the test or group that made it (mechanics
/// only).
final class CursorLaunch {
  CursorLaunch._(this.root);

  static Future<CursorLaunch> create({bool reads = false}) async {
    final root = await Directory.systemTemp.createTemp('cursor-launch.');
    addTearDown(() => root.delete(recursive: true));
    final bin = await Directory('${root.path}/bin').create();
    final cli = File('${bin.path}/cursor-agent');
    await cli.writeAsString(r'''#!/bin/sh
if [ "$1" = status ]; then
  if [ -e "$PROBE_ROOT/logged-out" ]; then
    echo 'Not logged in'
  else
    echo '✓ Logged in as owner@example.com'
  fi
  exit 0
fi
printf '%s\n' "$@" > "$PROBE_ROOT/argv"
printf '%s' "$RUDDR_TTY" > "$PROBE_ROOT/tty"
printf '%s' "$RUDDR_CURSOR_HOOK_LINES" > "$PROBE_ROOT/lines"
printf '%s' "$RUDDR_CURSOR_NODE" > "$PROBE_ROOT/node"
prev=
for arg in "$@"; do
  [ "$prev" = --resume ] && chat=$arg
  prev=$arg
done
/bin/cp "$XDG_STATE_HOME/ruddr/cursor/$chat.jsonl" "$PROBE_ROOT/started-with" || true
''');
    final hc = File('${bin.path}/hc');
    await hc.writeAsString(fakeCommands);
    await cursorNodeIn(bin.path, readsNothing: !reads);
    final tty = File('${bin.path}/tty');
    await tty.writeAsString('#!/bin/sh\necho "\$PROBE_ROOT/terminal"\n');
    final date = File('${bin.path}/date');
    await date.writeAsString(macDate);
    await Process.run('/bin/chmod', [
      '+x',
      cli.path,
      hc.path,
      tty.path,
      date.path,
    ]);
    await macSystem('${root.path}/system');
    return CursorLaunch._(root.path);
  }

  final String root;

  /// The state folder its transcripts go under.
  String get state => '$root/state';

  /// Cursor's login file, under its config folder.
  File get login => File('$root/config/cursor/auth.json');

  /// Makes its Cursor say it's logged out.
  Future<void> logOut() => File('$root/logged-out').writeAsString('');

  /// Has `hc events` play [lines] ([hcEvents]).
  Future<void> playEvents(String lines) =>
      File('$root/events').writeAsString(lines);

  /// Starts the launch with [arguments], Cursor's own, at [now]
  /// milliseconds: its process, which ends once Cursor has.
  Future<Process> start(List<String> arguments, {int now = 0}) => Process.start(
    '/bin/sh',
    ['hooks/cursor/launch.sh', ...arguments],
    environment: {
      'PATH': '$root/bin:$root/system',
      'HOME': '$root/home',
      'XDG_STATE_HOME': state,
      'XDG_CONFIG_HOME': '$root/config',
      'XDG_RUNTIME_DIR': root,
      'HC_TERMINAL_ID': 't7',
      'RUDDR_CURSOR_CLI': '$root/bin/cursor-agent',
      'RUDDR_LOGIN_EVERY': '0.05',
      'PROBE_ROOT': root,
      'PROBE_NOW': '$now',
    },
    includeParentEnvironment: false,
  );

  /// Runs the launch as [start] does, until Cursor has ended.
  Future<void> run(List<String> arguments, {int now = 0}) async {
    final process = await start(arguments, now: now);
    final errors = process.stderr.transform(utf8.decoder).join();
    await process.stdout.drain<void>();
    final code = await process.exitCode;
    if (code != 0) throw StateError('launch.sh ended $code: ${await errors}');
  }

  /// Whether Cursor has started.
  bool get started => File('$root/argv').existsSync();

  /// The arguments Cursor ran with.
  Future<List<String>> argv() async =>
      const LineSplitter().convert(await File('$root/argv').readAsString());

  /// What its follower runs with, on the Node beside Cursor's CLI; empty
  /// before it starts.
  List<String> follower() {
    final file = File('$root/follower');
    return file.existsSync() ? file.readAsLinesSync() : const [];
  }

  /// The file standing for its terminal.
  String get terminal => '$root/terminal';

  /// The terminal Cursor's environment gave its hooks, RUDDR_TTY.
  Future<String> hooksTerminal() => File('$root/tty').readAsString();

  /// The file of their lines Cursor's environment gave its hooks,
  /// RUDDR_CURSOR_HOOK_LINES.
  Future<String> hooksLines() => File('$root/lines').readAsString();

  /// The Node Cursor's environment gave its hooks, RUDDR_CURSOR_NODE.
  Future<String> hooksNode() => File('$root/node').readAsString();

  /// A copy of the chat's transcript as Cursor started.
  String get startedWith => '$root/started-with';

  /// The chats Cursor keeps, under its config folder, where the launch's
  /// reader reads them.
  String get chats => '$root/config/cursor/chats';

  /// What was written to its terminal, as text.
  String written() {
    final file = File('$root/terminal');
    return file.existsSync() ? file.readAsStringSync() : '';
  }

  /// The lines of the transcript at [path], each as JSON.
  List<Object?> linesOf(String path) {
    final file = File(path);
    if (!file.existsSync()) return const [];
    return [
      for (final line in file.readAsLinesSync())
        if (line.isNotEmpty) jsonDecode(line),
    ];
  }

  /// The labels it set on its terminal, by name, as its `hc label` calls
  /// set them.
  Map<String, String> labels() {
    final file = File('$root/calls');
    if (!file.existsSync()) return const {};
    return {
      for (final line in file.readAsLinesSync())
        if ((jsonDecode(line) as List).cast<String>() case [
          'hc',
          'label',
          't7',
          ...final pairs,
        ])
          for (final pair in pairs)
            pair.substring(0, pair.indexOf('=')): pair.substring(
              pair.indexOf('=') + 1,
            ),
    };
  }
}
