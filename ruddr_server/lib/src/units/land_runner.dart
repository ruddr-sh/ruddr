import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// The argument that starts the server's executable as a land's runner
/// (S164), as `--check` starts its check.
const landRunArgument = '--land-run';

/// The line the runner prints once it holds its lock, the last it prints.
const landRunLocked = 'ruddr-land-run: locked';

/// The line a command's shell writes to its output and its errors once its
/// own startup is done, before it runs the command: what came before, a
/// profile's greeting or an interactive shell's word on its terminal, isn't
/// the command's.
const landRunStarts = 'ruddr-land: its command starts';

/// Runs a land's command as its runner (S164), so its outcome outlives the
/// server: [args] are its lock file, its status file, its output file, then
/// the command. It takes the lock, which the system frees once the runner
/// ends however it ends, prints [landRunLocked], runs the command with its
/// output and its errors to the output file, each from its line
/// [landRunStarts] on, then writes the command's exit to the status file
/// whole, through a file beside it renamed, and only then lets the lock go,
/// as it closes the lock's file, and ends last. Returns the command's exit,
/// or 75 when the lock is held, as by another runner.
Future<int> runLand(List<String> args) async {
  if (args.length < 4) {
    stderr.writeln('$landRunArgument <lock> <status> <output> <command…>');
    return 64;
  }
  final [lock, status, output, program, ...rest] = args;
  final held = await File(lock).open(mode: FileMode.append);
  try {
    await held.lock(FileLock.exclusive);
  } on FileSystemException catch (error) {
    await held.close();
    stderr.writeln('$lock is held: ${error.osError?.message ?? error}');
    return 75;
  }
  try {
    return await _run(status, output, program, rest);
  } finally {
    // The lock goes with the last of its file's descriptors, and dart:io
    // closes a file the collector finds unreachable: closed here, once the
    // status is in place, the file stays reachable while the command runs,
    // however much it writes (L471).
    await held.close();
  }
}

/// Runs [program] with [rest] as [runLand] does once it holds its lock:
/// prints [landRunLocked], runs it with its output and its errors to
/// [output], then writes its exit to [status], and returns it.
Future<int> _run(
  String status,
  String output,
  String program,
  List<String> rest,
) async {
  stdout.writeln(landRunLocked);
  await stdout.flush();
  final sink = File(output).openWrite();
  int exit;
  try {
    final process = await Process.start(program, rest);
    unawaited(process.stdin.close());
    Future<void> copy(Stream<List<int>> stream) {
      var started = false;
      return stream
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())
          .forEach((line) {
            if (!started) {
              started = line == landRunStarts;
              return;
            }
            sink.writeln(line);
          });
    }

    await Future.wait([copy(process.stdout), copy(process.stderr)]);
    exit = await process.exitCode;
  } on ProcessException catch (error) {
    sink.writeln(error.message);
    exit = 127;
  }
  await sink.close();
  final part = File('$status.part');
  await part.writeAsString('$exit\n', flush: true);
  await part.rename(status);
  return exit;
}
