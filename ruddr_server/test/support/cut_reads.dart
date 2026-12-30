import 'package:ruddr_server/src/reads_aside.dart' show ReadsOver;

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
