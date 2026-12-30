import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart' show deliver;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_send_notes.dart';
import '../support/semantics.dart';
import '../support/to_send.dart';

// A long press on Send notes, on the phone, lists what it sends in a sheet
// (A710), the desktop's rows (test/shell/page_to_send_test.dart).

void main() {
  readsSemantics();

  group(
    'Given your note n4, your reply in it and your answer A to P9 waiting on the decisions page, open on the phone,',
    () {
      late FakeBackend backend;

      setUp(() => backend = threeWait());

      Future<void> given(WidgetTester tester) =>
          openPageOnPhone(tester, backend);

      testWidgets('when Send notes is pressed long, '
          'then a sheet lists the three, and nothing is sent.', (tester) async {
        await given(tester);

        await tester.longPress(phoneSendNotes);
        await letPageSettle(tester);

        expect(toSendRows(tester), [
          (on: onN4, words: PagesPage.n4.words!),
          (on: onN4, words: PagesPage.n4More.words!),
          (on: 'P9 · A', words: PagesPage.p9View.question),
        ]);
        expect(backend.notesSent, isEmpty);
      });

      testWidgets(
        "when Send notes is pressed long, and your reply's row tapped, "
        "then the sheet goes, and n4's thread shows.",
        (tester) async {
          await given(tester);
          await tester.longPress(phoneSendNotes);
          await letPageSettle(tester);

          await tester.tap(toSendRow(PagesPage.n4More.words!));
          await letPageSettle(tester);

          expect(toSendCard, findsNothing);
          expect(
            find.descendant(
              of: theSheet,
              matching: find.textContaining(PagesPage.n4More.words!),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when Send notes is pressed long, and all three are sent from the PC, '
        'then none waits, and the sheet that listed them goes.',
        (tester) async {
          await given(tester);
          await tester.longPress(phoneSendNotes);
          await letPageSettle(tester);
          final listed = toSendRows(tester).length;

          await backend.sendPageNotes(PagesPage.id);
          // The phone hears of it, and only then does the sheet begin to go.
          await deliver(tester);
          await letPageSettle(tester);

          expect(
            (
              listed: listed,
              waiting: stillWaiting(backend).length,
              sheets: toSendCard.evaluate().length,
            ),
            (listed: 3, waiting: 0, sheets: 0),
          );
        },
      );
    },
  );
}
