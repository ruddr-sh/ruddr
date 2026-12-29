import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/call.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/motion.dart';

// What the app tells the server it showed you (S834; SPEC §24): each call
// before you, as its toast in front or in the chat you read, so that one no
// app showed goes on to your phone.

void main() {
  testWidgets("Given the desktop app in front on Search's chat, "
      "when Observações's check calls as a toast, "
      'then the server hears that the app showed it.', (tester) async {
    final backend = callsBackend();
    await startOnSearch(tester, backend, frame: FakeFrame());

    await deliverCall(tester, backend, CallsPage.screenCheck);

    expect(backend.places.last.shown, [CallsPage.screenCheck.id]);
  });

  testWidgets("Given the desktop app in front on Search's chat, "
      "when Search's own decision calls, "
      'then the server hears you have it before you.', (tester) async {
    final backend = callsBackend();
    await startOnSearch(tester, backend, frame: FakeFrame());

    await deliverCall(
      tester,
      backend,
      shownAs(CallsPage.searchDecision, CallShow.toast),
    );

    expect(backend.places.last.shown, [CallsPage.searchDecision.id]);
  });

  testWidgets(
    "Given the desktop app that went behind another as the server took it to be in front, on Search's chat, "
    "when Observações's check calls as a toast, "
    'then the server hears nothing of it shown.',
    (tester) async {
      final backend = callsBackend();
      await startOnSearch(tester, backend, frame: FakeFrame(focused: false));

      await deliverCall(tester, backend, CallsPage.screenCheck);

      expect(backend.places.last.shown, isEmpty);
    },
  );

  testWidgets(
    "Given Observações's check in the desktop's toast, its time then up, "
    'when the same call comes again, as on a line opened again, '
    'then no toast shows.',
    (tester) async {
      final backend = callsBackend();
      await startOnSearch(tester, backend, frame: FakeFrame());
      await deliverCall(tester, backend, CallsPage.screenCheck);
      await tester.pump(const Duration(seconds: 30));
      await tester.pump(motionLimit);

      await deliverCall(tester, backend, CallsPage.screenCheck);
      await tester.pump(motionLimit);

      expect(onToast(find.text('Open')), findsNothing);
    },
  );
}
