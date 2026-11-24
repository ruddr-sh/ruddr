// A live run's recorder of a program's conversation (S179's probe, made
// the live tier's in S183): runs `<program> [args…]` with its input and
// output passed through line by line, and writes each line, in the order
// they came, to `<log>` as JSON lines: {"in": …} for what it read,
// {"out": …} for what it wrote, and {"exit": code} at its end. What it
// wrote on its error output goes to `<log>.err`.
//
//   dart record_process.dart <log> <program> [args…]
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final log = File(args.first).openWrite();
  final process = await Process.start(args[1], args.sublist(2));
  void write(String key, Object? value) =>
      log.writeln(jsonEncode({key: value}));
  final done = Completer<void>();
  final out = process.stdout
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen((line) {
        write('out', line);
        stdout.writeln(line);
      }, onDone: () => done.complete());
  final err = File('${args.first}.err').openWrite();
  unawaited(process.stderr.pipe(err));
  final input = stdin
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen((line) {
        write('in', line);
        process.stdin.writeln(line);
      }, onDone: () => process.stdin.close());
  final code = await process.exitCode;
  await done.future;
  await out.cancel();
  await input.cancel();
  write('exit', code);
  await log.close();
  exit(code);
}
