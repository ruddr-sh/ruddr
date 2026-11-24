// The player's terminal (S179; Player.terminalScript): runs in a terminal
// in place of an agent whose terminal a kit recorded, `{"out": …}`,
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
//   waited for where the agent waited for it.
//
// It keeps what the hooks answered in `$HOME/decision` and the keys each
// wait read, in hex, in `$HOME/typed`, for a test to read, and runs on
// once the recording ends, as an agent at rest, until its input closes.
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
  final input = stdin.listen((bytes) {
    given.addAll(bytes);
    if (!wake.isCompleted) wake.complete();
  });
  Future<void> waitFor(List<int> end) async {
    while (true) {
      final text = latin1.decode(given);
      final at = text.indexOf(latin1.decode(end));
      if (at >= 0) {
        final read = given.sublist(0, at + end.length);
        given.removeRange(0, at + end.length);
        File('$home/typed').writeAsStringSync(
          '${[for (final byte in read) byte.toRadixString(16).padLeft(2, '0')].join()}\n',
          mode: FileMode.append,
        );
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
        running[name] = _run(_hookOf(hooks, name), recorded);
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
