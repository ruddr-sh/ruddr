import 'dart:async';

import 'reads_aside.dart' show ReadsOver;

/// The zone the server lives in ([inOneZone]): what a call sets going that isn't
/// its own runs there, out of the call's.
Zone get serverZone => _serverZone;
Zone _serverZone = Zone.root;

/// What [start] gives, run with all it sets going in one zone that hears each
/// error nobody else does, and tells it to [log] with where it began (S971):
/// none ends the server. A read that the server's stop ended ([ReadsOver]) is
/// none of them, as the stop says so of them all, once (S968).
///
/// One, as Dart never hands an error from one error zone to another. With
/// Serverpod's servers in a zone of their own and Ruddr's in another, a read
/// that failed for both ended the server where it began in the one, and left
/// the other waiting for good where it began there. Whoever awaits [start]
/// hears its error, whatever zone they're in, thrown at once or later.
Future<T> inOneZone<T>(
  Future<T> Function() start, {
  required void Function(String message) log,
}) {
  // Made out here, whose errors reach who awaits it.
  final started = Completer<T>();
  runZonedGuarded(
    () {
      _serverZone = Zone.current;
      Future.sync(start).then(started.complete, onError: started.completeError);
    },
    (error, stack) {
      if (error is! ReadsOver) log('an error nobody heard: $error\n$stack');
    },
  );
  return started.future;
}
