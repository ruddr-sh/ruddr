// The player's terminal (S179, S183; Player.terminalScript): runs in a
// terminal in place of an agent whose terminal a kit recorded, `{"out": …}`,
// `{"in": …}`, `{"hook": …}` and `{"hookEnded": …}` lines, as the agent's
// own CLI would, with the command line it was launched with, and replays
// it:
//
// - each output, byte for byte, as the agent wrote it, its OSC 7501
//   reports among them;
// - each input it was given, waited for: a paste until its end, a key
//   until that key; what the terminal answered of itself, as a reply to a
//   query, it waits for not;
// - each hook where the agent ran it: the one its `--settings` names for
//   that event, given the recorded input and the agent's environment,
//   waited for where the agent waited for it. The input's transcript is
//   the replay's own, in its home: `$HOME/<its name>`.
//
// It keeps, for a test to read, the arguments it was given, each ended by
// a NUL, in `$HOME/args`; the environment it was started in, as a JSON
// object, in `$HOME/environment`; what the hooks answered in
// `$HOME/decision`; and
// each piece of input it read, in hex, as a line of `$HOME/typed`, in
// order. It runs on once the recording ends, as an agent at rest, reading
// its input until it closes.
//
//   dart play_terminal.dart <recording> [the agent's arguments…]
import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// A bracketed paste's start and end, as a terminal sends them.
const pasteStart = '\x1b[200~';
const pasteEnd = '\x1b[201~';

Future<void> main(List<String> args) async {
  final home = Platform.environment['HOME']!;
  File('$home/args').writeAsStringSync(
    [for (final arg in args.skip(1)) '$arg\x00'].join(),
  );
  File('$home/environment').writeAsStringSync(jsonEncode(Platform.environment));
  final settingsAt = args.indexOf('--settings');
  final settings = settingsAt < 0 ? null : args[settingsAt + 1];
  final hooks = switch (settings) {
    final value? when value.startsWith('{') => jsonDecode(value),
    final path? => jsonDecode(File(path).readAsStringSync()),
    null => const <String, Object?>{},
  };
  // Raw, as the agent's own CLI sets its terminal: each key as it's sent,
  // Enter as its CR.
  if (stdin.hasTerminal) {
    final raw = await Process.start('stty', [
      'raw',
      '-echo',
    ], mode: ProcessStartMode.inheritStdio);
    await raw.exitCode;
  }
  final given = <int>[];
  var wake = Completer<void>();
  final typedLog = File('$home/typed');
  final input = stdin.listen((bytes) {
    typedLog.writeAsStringSync(
      '${[for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0')].join()}\n',
      mode: FileMode.append,
      flush: true,
    );
    given.addAll(bytes);
    if (!wake.isCompleted) wake.complete();
  });
  Future<void> waitFor(List<int> end) async {
    while (true) {
      final text = latin1.decode(given);
      final at = text.indexOf(latin1.decode(end));
      if (at >= 0) {
        given.removeRange(0, at + end.length);
        return;
      }
      wake = Completer<void>();
      await wake.future;
    }
  }

  final running = <String, Future<String>>{};
  for (final line in File(args.first).readAsLinesSync()) {
    final event = jsonDecode(line) as Map<String, Object?>;
    switch (event) {
      case {'out': final String bytes}:
        stdout.add(base64.decode(bytes));
        await stdout.flush();
      case {'in': final String bytes}:
        final typed = base64.decode(bytes);
        final text = latin1.decode(typed);
        if (text.startsWith(pasteStart)) {
          await waitFor(latin1.encode(pasteEnd));
        } else if (!text.startsWith('\x1b')) {
          await waitFor([typed.last]);
        }
      case {'hook': final String name, 'stdin': final String recorded}:
        running[name] = _run(_hookOf(hooks, name), _replays(recorded, home));
      case {'hookEnded': final String name}:
        final answered = await running.remove(name)!;
        File('$home/decision').writeAsStringSync(answered);
    }
  }
  await input.asFuture<void>().catchError((Object _) {});
}

/// The command [hooks], an agent's settings, runs for its hook [event]:
/// its first.
String _hookOf(Object? hooks, String event) {
  final entries = hooks is Map ? hooks['hooks'] : null;
  final first = entries is Map ? entries[event] : null;
  if (first case [{'hooks': [{'command': final String command}, ...]}, ...]) {
    return command;
  }
  throw StateError('the settings name no $event hook');
}

/// [recorded], a hook's input, as the replay's own: its transcript in
/// [home], by its name.
String _replays(String recorded, String home) {
  final input = jsonDecode(recorded);
  if (input case {'transcript_path': final String path}) {
    input['transcript_path'] = '$home/${path.split('/').last}';
    return jsonEncode(input);
  }
  return recorded;
}

/// What [command] answers, given [recorded] on its input, as the agent
/// runs a hook: through `sh -c`, in this environment.
Future<String> _run(String command, String recorded) async {
  final hook = await Process.start('sh', ['-c', command]);
  hook.stdin.write(recorded);
  await hook.stdin.close();
  final out = hook.stdout.transform(utf8.decoder).join();
  unawaited(hook.stderr.drain<void>());
  await hook.exitCode;
  return out;
}
