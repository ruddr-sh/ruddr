// The player's program (S179; Player.program): runs in place of a program
// whose conversation a kit recorded, `{"in": …}`, `{"out": …}`, `{"err": …}`
// and `{"exit": …}` lines, and replays it: each line it said, on its
// output or its error output (L317), byte for byte, once it was told each
// line it was told before it, which must be the recorded one. It ends as
// its input closes, as a program that reads it does; one whose recording
// was told nothing ends as it did, on its own, as `agy usage` does (L317). A line it's told that differs ends it with 70, naming the
// line, as a program whose conversation changed. With <notes>, it first
// writes there where it runs, as JSON: its folder, what that holds, and
// its pid, for a test of where the server runs its programs: whole, as a
// file of its own renamed over the notes, so players run at once with the
// same notes leave one run's, never two runs' bytes (L353). Given the
// arguments the server ran it with after `--argv`, it plays only for those
// its recording's {"argv": […]} says the program ran with (S230), ending
// with 70 otherwise, naming both: what the program answered came of them.
// A recording of several runs, each from its {"argv": […]}, as a read that
// runs its program more than once records them (S389), plays the first run
// made with those arguments; without them, its first run.
//
//   dart play_process.dart <recording> [<notes>] [--argv <arguments>…]
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> arguments) async {
  final split = arguments.indexOf('--argv');
  final args = split < 0 ? arguments : arguments.sublist(0, split);
  final given = split < 0 ? null : arguments.sublist(split + 1);
  final told = StreamIterator(
    stdin.transform(utf8.decoder).transform(const LineSplitter()),
  );
  if (args.length > 1) {
    final folder = Directory.current;
    final notes = File('${args[1]}.$pid')
      ..writeAsStringSync(
        jsonEncode({
          'folder': folder.path,
          'holds': [for (final entry in folder.listSync()) entry.path],
          'pid': pid,
        }),
      );
    notes.renameSync(args[1]);
  }
  final all = [
    for (final line in File(args.first).readAsLinesSync())
      jsonDecode(line) as Map<String, Object?>,
  ];
  // Where each run starts: at each {"argv": […]}, or at the start for a
  // recording that names none, which plays for any.
  final starts = [
    for (var at = 0; at < all.length; at++)
      if (at == 0 || all[at].containsKey('argv')) at,
  ];
  if (starts.isEmpty) {
    await stdout.flush();
    return;
  }
  List<String>? argvAt(int at) => switch (all[at]) {
    {'argv': final List<Object?> recorded} => [
      for (final word in recorded) '$word',
    ],
    _ => null,
  };
  final start = given == null
      ? 0
      : starts.firstWhere(
          (at) => switch (argvAt(at)) {
            final ran? => ran.join('\u0000') == given.join('\u0000'),
            null => true,
          },
          orElse: () {
            stderr.writeln(
              '${args.first}:${starts.first + 1}: run with '
              '${jsonEncode(given)}, recorded with '
              '${[for (final at in starts) jsonEncode(argvAt(at))].join(', ')}',
            );
            exit(70);
          },
        );
  final end = starts.firstWhere((at) => at > start, orElse: () => all.length);
  // Whether its program read its input: then its input's close ended it.
  final reads = all.sublist(start, end).any((entry) => entry.containsKey('in'));
  for (var at = start; at < end; at++) {
    final entry = all[at];
    switch (entry) {
      case {'out': final String said}:
        stdout.writeln(said);
      case {'err': final String said}:
        stderr.writeln(said);
      case {'in': final String recorded}:
        await stdout.flush();
        if (!await told.moveNext()) {
          exit(0);
        }
        if (told.current != recorded) {
          stderr.writeln(
            '${args.first}:${at + 1}: told ${told.current}, '
            'recorded $recorded',
          );
          exit(70);
        }
      case {'exit': final int code}:
        await stdout.flush();
        await stderr.flush();
        // A program that reads its input ends as it closes.
        if (reads) {
          while (await told.moveNext()) {}
        }
        exit(code);
    }
  }
  await stdout.flush();
}
