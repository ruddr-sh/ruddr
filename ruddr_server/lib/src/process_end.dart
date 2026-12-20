import 'dart:async';
import 'dart:io';

/// How long [endProcess] gives a process to end at each step, unless
/// told: after its ask, after SIGTERM and after SIGKILL.
const endProcessWithin = Duration(seconds: 5);

/// Ends [process] by its own pid, as the server stops what it started: a
/// page's Chromium (S93) and a review's language servers (S116). With
/// [ask], which asks it to end its own way, it has [within] to end once
/// that completes; then SIGTERM, and [within] again; then SIGKILL, and
/// [within] once more. An [ask] that throws, as to one gone already, goes
/// straight on to SIGTERM. Completes with whether it ended, and never
/// throws: an exit that's an error, as a git run's is once the spawner it
/// ran in ended (S546; Starts), is its end too, as nothing reaches it
/// after.
Future<bool> endProcess(
  Process process, {
  Future<void> Function()? ask,
  Duration within = endProcessWithin,
}) async {
  Future<bool> ended() => process.exitCode
      .then<bool>((_) => true, onError: (Object _) => true)
      .timeout(within, onTimeout: () => false);
  if (ask != null) {
    try {
      await ask();
      if (await ended()) return true;
    } on Object {
      // Gone already, or deaf to it: the signals do.
    }
  }
  process.kill();
  if (await ended()) return true;
  process.kill(ProcessSignal.sigkill);
  return ended();
}
