// A live run's recorder of a program's conversation (S179's probe, made
// the live tier's in S183): runs `<program> [args…]` with its input and
// output passed through line by line, and writes each line, in the order
// they came, to `<log>` as JSON lines: {"in": …} for what it read,
// {"out": …} for what it wrote, {"err": …} for what it wrote on its error
// output, passed through there too, as a logged-out `agy usage` says why
// (L317), and {"exit": code} at its end, after {"argv": […]}, the
// arguments it ran its program with (S230), first, which a player of it
// can hold the server's to.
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
  write('argv', args.sublist(2));
  final done = Completer<void>();
  final out = process.stdout
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen((line) {
        write('out', line);
        stdout.writeln(line);
      }, onDone: () => done.complete());
  final errorsDone = Completer<void>();
  final err = process.stderr
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen((line) {
        write('err', line);
        stderr.writeln(line);
      }, onDone: () => errorsDone.complete());
  final input = stdin
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen((line) {
        write('in', line);
        process.stdin.writeln(line);
      }, onDone: () => process.stdin.close());
  // Told to end by a signal, as a talk ends a program its input's close
  // doesn't end (S230, Cursor's): its program is too, and its end kept.
  final signals = ProcessSignal.sigterm.watch().listen((_) {
    process.kill();
  });
  final code = await process.exitCode;
  await signals.cancel();
  await done.future;
  await errorsDone.future;
  await out.cancel();
  await err.cancel();
  await input.cancel();
  write('exit', code);
  await log.close();
  exit(code);
}
