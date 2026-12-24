/// What Anywhere's two ends share (anywhere.md, *How the two meet*; S479,
/// A332): the protocol a phone dials its server's endpoint with, the relays
/// both dial, and a QUIC stream as a side of a pass ([passBetween]), as the
/// server passes each stream on to its Wi-Fi listener and the phone passes
/// each of its connections into one. Lifted from the server's endpoint
/// (A332), where both reach it. Apart from the client's main library, as it
/// reads iroh's.
library;

import 'dart:async';

import 'package:iroh_quic/iroh_quic.dart' show RecvStream, SendStream;

import 'socket_pass.dart';

/// The protocol a phone dials its server's endpoint with.
const anywhereAlpn = 'ruddr/1';

/// The relays a phone and its server reach each other through where no
/// direct path opens: Ruddr's own, iroh-relay's at Vultr, in the US, Brazil
/// and Europe (anywhere/p2 A). Both ends know all three from the start, so
/// adding one takes no new version (anywhere/p4 B). Until Ruddr opens to
/// others, São Paulo's alone is up: the other two names resolve nowhere,
/// and an endpoint takes none of them as its home relay.
const anywhereRelays = <String>[
  'https://relay-us.ruddr.sh/',
  'https://relay-br.ruddr.sh/',
  'https://relay-eu.ruddr.sh/',
];

/// How a server closes the connection of a phone it doesn't admit
/// (anywhere.md, *How the two meet*): one that isn't paired with it, while
/// no code of its own pairs one.
const anywhereNotAdmitted = (errorCode: 1, reason: 'not admitted');

/// Whether [closed], what iroh says ended a connection, is its server
/// closing it as [anywhereNotAdmitted]: the server's own word, as only the
/// holder of the key the phone dialled closes it so.
bool closedAsNotAdmitted(String closed) =>
    closed ==
    'closed by peer: ${anywhereNotAdmitted.reason} '
        '(code ${anywhereNotAdmitted.errorCode})';

/// How long after a relay's denial each end dials its relays again by
/// itself (S608, A441): after the first, the second and the third in a row,
/// and the third's after each one more. A denial alone proves nothing, as a
/// relay whose question to ruddr.sh fails denies everyone; and each dial is
/// a call to ruddr.sh.
const relayTries = [
  Duration(minutes: 1),
  Duration(minutes: 5),
  Duration(minutes: 15),
];

/// The wait before the next dial of the relays after [denials] in a row,
/// one or more ([relayTries]).
Duration relayTryAfter(int denials) =>
    relayTries[(denials < relayTries.length ? denials : relayTries.length) - 1];

/// The QUIC error code a stream whose other side broke is ended with.
const _broken = 2;

/// How many bytes a pass reads of a stream at once.
const _chunk = 64 * 1024;

/// A QUIC stream as a side of a pass ([passBetween]): the bytes [received]
/// gives until its end, and [send], which takes the other side's, each
/// written once the one before it is, then finished. Broken, each half not
/// ended yet is ended at once, so the other end knows.
PassSide quicStreamSide(SendStream send, RecvStream received) {
  var finished = false;
  var readAll = false;
  Stream<List<int>> bytes() async* {
    while (true) {
      final read = await received.read(_chunk);
      if (read == null) {
        readAll = true;
        return;
      }
      yield read;
    }
  }

  return (
    sends: bytes(),
    take: (otherBytes) async {
      await for (final chunk in otherBytes) {
        await send.writeAll(chunk);
      }
    },
    end: () async {
      await send.finish();
      finished = true;
    },
    destroy: () {
      if (!finished) unawaited(send.reset(_broken).catchError((_) {}));
      if (!readAll) unawaited(received.stop(_broken).catchError((_) {}));
    },
  );
}
