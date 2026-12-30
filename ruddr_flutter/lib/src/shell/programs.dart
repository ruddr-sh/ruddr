import 'dart:async';
import 'dart:convert';
import 'dart:io';

// A program of this computer's that the app runs for what it says, or for what
// it does and how it ended: none can hold the app for ever (A683). What runs on
// purpose, as the next version of Ruddr does, isn't run by this.

/// What a command run wrote, and how it ended: on this computer, or in WSL.
typedef CommandRun = ({int code, String out, String err});

/// How long a program that only answers may take, where its call gives no
/// reason for longer (A683).
const answersWithin = Duration(seconds: 30);

/// How long one told to stop has to end, and one that ended has until what it
/// wrote is read, which something it started may still hold open.
const endsWithin = Duration(seconds: 10);

/// Runs [executable] with [arguments], and [environment] beside the app's:
/// what it wrote, read by [text], and how it ended. It reads [input], when
/// given, to its end.
///
/// - **One still running [within],** when given, is stopped, by its own
///   process, and gives null: once it ended, or, still there after [stops],
///   ended by force and waited for no more. With [stops] null, as for an
///   install.sh that first takes back what it began, it's waited for.
/// - **One that writes [until],** plain ASCII, when given, is left to run on
///   from there, by itself, and reads as ended well, having written nothing.
/// - **With [words] false,** one that ended reads as having written nothing: a
///   program it leaves running, as `start` does, can hold open what it wrote to
///   for as long as that one runs. With them, it's read for [endsWithin] past
///   its end at most.
///
/// [started] is told its process as it starts. Throws [ProcessException] when
/// it can't run.
Future<CommandRun?> runWithin(
  String executable,
  List<String> arguments, {
  Duration? within,
  Duration? stops = endsWithin,
  String? until,
  bool words = true,
  Map<String, String>? environment,
  Stream<List<int>>? input,
  String Function(List<int> bytes) text = _utf8,
  void Function(int process)? started,
}) async {
  final process = await Process.start(
    executable,
    arguments,
    environment: environment,
  );
  started?.call(process.pid);
  final wrote = Completer<int>();
  final out = <int>[];
  final err = <int>[];
  final reads = [
    process.stdout.listen((bytes) {
      out.addAll(bytes);
      if (until != null &&
          !wrote.isCompleted &&
          latin1.decode(out).contains(until)) {
        wrote.complete(0);
      }
    }),
    process.stderr.listen(err.addAll),
  ];
  final read = Future.wait([for (final each in reads) each.asFuture<void>()])
    ..ignore();
  void readNoMore() {
    for (final each in reads) {
      unawaited(each.cancel());
    }
  }

  if (input != null) unawaited(_give(input, process.stdin));
  final ends = Future.any([process.exitCode, wrote.future]);
  final int code;
  try {
    code = await (within == null ? ends : ends.timeout(within));
  } on TimeoutException {
    process.kill();
    await (stops == null
        ? process.exitCode
        : process.exitCode.timeout(
            stops,
            onTimeout: () {
              process.kill(ProcessSignal.sigkill);
              return -1;
            },
          ));
    readNoMore();
    return null;
  }
  if (wrote.isCompleted) return (code: 0, out: '', err: '');
  if (!words) return (code: code, out: '', err: '');
  await read.timeout(
    endsWithin,
    onTimeout: () {
      readNoMore();
      return const [];
    },
  );
  return (code: code, out: text(out), err: text(err));
}

/// UTF-8, any byte that's none of it aside, as one in the environment launchd
/// tells of a job.
String _utf8(List<int> bytes) => utf8.decode(bytes, allowMalformed: true);

/// Gives [input] to a command, [stdin] its own, and ends it there. A command
/// that ends before it read it all leaves the rest: how it ended says why.
Future<void> _give(Stream<List<int>> input, IOSink stdin) async {
  stdin.done.ignore();
  try {
    await stdin.addStream(input);
  } on Object {
    // It ended, or was stopped, or [input] did: it reads no more.
  } finally {
    await stdin.close().then<void>((_) {}, onError: (Object _) {});
  }
}
