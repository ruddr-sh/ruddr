import 'package:ruddr_server/src/reads_aside.dart' show ReadsOver;
import 'package:test/test.dart' show addTearDown;

/// Runs [body] as a server does what it still does once it's asked to end
/// (S983): from its start on, each read of a transcript is cut at its next
/// piece, whoever makes it. What comes after [body], as the server's next
/// start, reads again.
Future<T> withReadsCut<T>(Future<T> Function() body) async {
  ReadsOver.stands = true;
  try {
    return await body();
  } finally {
    ReadsOver.stands = false;
  }
}

/// Ends the reads by [stop], as a server's stop does, until the test or the
/// group that calls it is over. A stop is the process's own, for good, and a
/// batch of the checks (tool/test_batches.dart) runs other files in the same
/// one after it: each would read nothing.
void endsReadsHere(void Function() stop) {
  addTearDown(() => ReadsOver.stands = false);
  stop();
}
