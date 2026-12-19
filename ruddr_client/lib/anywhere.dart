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
/// direct path opens, iroh-relay's at Linode (anywhere/p2 A), which chat 26
/// deploys: none yet, so both run direct alone.
const anywhereRelays = <String>[];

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
