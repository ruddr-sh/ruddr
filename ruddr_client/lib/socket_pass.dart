/// Bytes passed both ways between two sockets, unread: the server's localhost
/// proxy's tunnel (S375) and the Windows app's Wi-Fi relay (A310) pass a
/// connection on through it. Apart from the client's main library, as it
/// reads `dart:io`.
library;

import 'dart:async';
import 'dart:io';

/// Passes [a]'s bytes, or [aSends] in their place where [a]'s first ones
/// were read already, to [b], and [b]'s to [a], until both end, then ends
/// both. A side that ends ends what it sends to; one that breaks breaks
/// the other.
Future<void> passBothWays(
  Socket a,
  Socket b, {
  Stream<List<int>>? aSends,
}) async {
  await Future.wait([_pipe(aSends ?? a, b), _pipe(b, a)]);
  a.destroy();
  b.destroy();
}

/// [from]'s bytes to [to] until [from] ends, which ends [to]'s side; one
/// that breaks breaks [to].
Future<void> _pipe(Stream<List<int>> from, Socket to) async {
  try {
    await to.addStream(from);
    await to.close();
  } on Object {
    to.destroy();
  }
}
