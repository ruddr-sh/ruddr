// A live run's recorder of a program's conversation (S179's probe, made
// the live tier's in S183): runs `<program> [args…]` with its input and
// output passed through line by line, and writes each line, in the order
// they came, to `<log>` as JSON lines: {"in": …} for what it read,
// {"out": …} for what it wrote, {"err": …} for what it wrote on its error
// output, passed through there too, as a logged-out `agy usage` says why
// (L317), and {"exit": code} at its end, after {"argv": […]}, the
// arguments it ran its program with (S230), first, which a player of it
// can hold the server's to. With `--append`, its lines go after those the
// log holds, as each run of a read that runs its program more than once
// does, as Antigravity's lists' (S389): a recording of its runs, each from
// its {"argv": […]} whole, in the order they ended, as a player finds each
// by its arguments. A run's lines are kept until it ends, then written at
// once under the log's lock, so runs that overlap, as Antigravity's
// `/skills` stays open while its ACP and its clean run, never share a line
// or a block.
//
//   dart record_process.dart [--append] <log> <program> [args…]
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> arguments) async {
  final append = arguments.firstOrNull == '--append';
  final args = append ? arguments.sublist(1) : arguments;
  final process = await Process.start(args[1], args.sublist(2));
  final lines = StringBuffer();
  void write(String key, Object? value) =>
      lines.writeln(jsonEncode({key: value}));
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
  // doesn't end (S230): its program is too, and its end kept.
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
  final log = await File(
    args.first,
  ).open(mode: append ? FileMode.append : FileMode.write);
  await log.lock(FileLock.blockingExclusive);
  // At the log's end as it stands under the lock: another run may have
  // written there since it opened.
  await log.setPosition(await log.length());
  await log.writeString('$lines');
  await log.flush();
  await log.unlock();
  await log.close();
  exit(code);
}
