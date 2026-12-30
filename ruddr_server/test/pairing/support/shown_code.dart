import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pairing/pairing.dart';
import 'package:test/test.dart';

/// The QR [pairing]'s Pair a phone panel shows, the panel open until the test
/// or group that opened it ends, or a phone pairs with its code.
Future<PairingQr> codeShown(Pairing pairing) {
  final shown = Completer<PairingQr>();
  final panel = pairing.pairPhone().listen(
    (event) {
      if (event.code case final code? when !shown.isCompleted) {
        shown.complete(code);
      }
    },
    onError: (Object error, StackTrace trace) {
      if (!shown.isCompleted) shown.completeError(error, trace);
    },
  );
  addTearDown(panel.cancel);
  return shown.future;
}
