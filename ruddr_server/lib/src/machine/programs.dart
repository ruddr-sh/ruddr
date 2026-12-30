import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../process_tree.dart';
import '../starts/starts.dart';

/// What a program run by [runWithin] gave: its exit code and what it
/// printed.
typedef ProgramRun = ({int code, String out, String err});

/// [executable] run with [arguments], its exit code and what it printed;
/// null when it didn't end and close its output within [timeout], and was
/// killed with all it started ([endedWithin]), outright, as an interactive
/// shell ignores a plain stop. Its output counts in
/// the time: a child it leaves running, as a login shell's profile may
/// start, can hold the output open past its exit, and what it printed is
/// left unread then. Its input is closed at once, so a profile that reads
/// it reads nothing.
///
/// [environment] is what it runs with over the server's, or alone with
/// [includeParentEnvironment] false.
///
/// It starts through the server's spawner ([Starts.here]; S825). Throws
/// [ProcessException] when it can't start.
Future<ProgramRun?> runWithin(
  String executable,
  List<String> arguments, {
  required Duration timeout,
  Map<String, String>? environment,
  bool includeParentEnvironment = true,
}) async {
  final process = await Starts.here.start(
    executable,
    arguments,
    environment: environment,
    includeParentEnvironment: includeParentEnvironment,
  );
  unawaited(process.stdin.close().catchError((_) {}));
  const text = Utf8Decoder(allowMalformed: true);
  final out = StringBuffer();
  final err = StringBuffer();
  final outRead = process.stdout.transform(text).listen(out.write);
  final errRead = process.stderr.transform(text).listen(err.write);
  try {
    final (code, _, _) = await endedWithin(
      process,
      timeout,
      () => (
        process.exitCode,
        outRead.asFuture<void>(),
        errRead.asFuture<void>(),
      ).wait,
      executable: executable,
      arguments: arguments,
      outright: true,
    );
    return (code: code, out: '$out', err: '$err');
  } on TookTooLong {
    await (outRead.cancel(), errRead.cancel()).wait;
    return null;
  }
}

/// Whether [path] is a file that runs: a file, through its links, with any
/// of its execute bits (0o111).
bool isRunnable(String path) => _runs(FileStat.statSync(path));

/// Those of [paths] that run, as [isRunnable] says, each asked in the
/// background, all at once: a PATH in WSL holds Windows' own folders, whose
/// files answer slowly.
Future<Set<String>> runnableOf(Iterable<String> paths) async {
  final runs = <String>{};
  await Future.wait([
    for (final path in paths.toSet())
      FileStat.stat(path).then((stat) {
        if (_runs(stat)) runs.add(path);
      }),
  ]);
  return runs;
}

bool _runs(FileStat stat) =>
    stat.type == FileSystemEntityType.file && (stat.mode & 0x49) != 0;
