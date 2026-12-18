/// Bytes passed both ways between two sockets, unread: the server's localhost
/// proxy's tunnel (S375) and the Windows app's Wi-Fi relay (A310) pass a
/// connection on through it, and the server's Anywhere endpoint passes a
/// QUIC stream on to a socket through [passBetween] (S479). Apart from the
/// client's main library, as it reads `dart:io`.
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
}) => passBetween(socketSide(a, sends: aSends), socketSide(b));

/// One side of a pass ([passBetween]): the bytes it [sends], and its half
/// that takes the other side's, which [take] fills until they end and
/// [end] then ends; [destroy] breaks it whole.
typedef PassSide = ({
  Stream<List<int>> sends,
  Future<void> Function(Stream<List<int>> bytes) take,
  Future<void> Function() end,
  void Function() destroy,
});

/// [socket] as a side of a pass: its bytes, or [sends] in their place
/// where its first ones were read already.
PassSide socketSide(Socket socket, {Stream<List<int>>? sends}) => (
  sends: sends ?? socket,
  take: socket.addStream,
  end: socket.close,
  destroy: socket.destroy,
);

/// Passes [a]'s bytes to [b], and [b]'s to [a], as [passBothWays] passes
/// a socket's, for any two sides: until both end, then destroys both. A
/// side that ends ends what it sends to; one that breaks breaks the
/// other.
Future<void> passBetween(PassSide a, PassSide b) async {
  await Future.wait([_pipe(a.sends, b), _pipe(b.sends, a)]);
  a.destroy();
  b.destroy();
}

/// [from]'s bytes to [to] until [from] ends, which ends [to]'s half; one
/// that breaks breaks [to].
Future<void> _pipe(Stream<List<int>> from, PassSide to) async {
  try {
    await to.take(from);
    await to.end();
  } on Object {
    to.destroy();
  }
}
