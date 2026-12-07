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
  final lines = File(args.first).readAsLinesSync();
  // Whether its program read its input: then its input's close ended it.
  final reads = lines.any(
    (line) => (jsonDecode(line) as Map<String, Object?>).containsKey('in'),
  );
  for (var at = 0; at < lines.length; at++) {
    final entry = jsonDecode(lines[at]) as Map<String, Object?>;
    switch (entry) {
      case {'argv': final List<Object?> recorded} when given != null:
        final ran = [for (final word in recorded) '$word'];
        if (ran.join('\u0000') != given.join('\u0000')) {
          stderr.writeln(
            '${args.first}:${at + 1}: run with ${jsonEncode(given)}, '
            'recorded with ${jsonEncode(ran)}',
          );
          exit(70);
        }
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
