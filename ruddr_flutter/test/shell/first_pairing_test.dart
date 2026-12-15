import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/token_keep.dart';

import '../backend/pairing_test.dart' show standing;
import '../backend/server_backend_test.dart' show backendOver, snapshotOf;
import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fake_api.dart';
import '../support/wire_fixtures.dart';
import 'bring_in_test.dart' show railRowOf;

// Every call takes a token (S446): the desktop app at its first start opens
// its chat list once it's paired, and again after its claim when the server
// refused it before, with no loop looking for the server, which it never
// takes for gone.
void main() {
  testWidgets(
    'Given the desktop app at its first start, unpaired, its server refusing its chat list for its token, '
    'when it takes the open claim and the server says it stands paired, '
    'then its chat list opens once more and shows Retry fix, the server never out of reach.',
    (tester) async {
      final api = FakeApi()..claimAnswers.add('paired-desktop');
      final backend = backendOver(api);
      var lost = false;
      void rememberLoss() => lost |= backend.reach.value.lost;
      backend.reach.addListener(rememberLoss);
      addTearDown(() => backend.reach.removeListener(rememberLoss));
      setDesktopDrawingSize(tester);
      unawaited(
        backend.startPairing(
          keep: MemoryTokens(),
          platform: TargetPlatform.windows,
          phone: false,
        ),
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await tester.pump();
      api.refuseList();
      await tester.pump();

      api.pairingWatches.last.states.add(standing(wire.PairingStand.open));
      // Its claim's watch, opened again, closes the one before outside the
      // test's fake time.
      await tester.runAsync(pumpEventQueue);
      api.pairingWatches.last.states.add(standing(wire.PairingStand.paired));
      await tester.pump();
      api.send(snapshotOf([retryFixRow()]));
      await tester.pump(const Duration(minutes: 1));

      expect(
        (
          opened: api.lists.length,
          lost: lost || backend.reach.value.lost,
          rows: railRowOf('Retry fix').evaluate().length,
        ),
        (opened: 2, lost: false, rows: 1),
      );
    },
  );
}
