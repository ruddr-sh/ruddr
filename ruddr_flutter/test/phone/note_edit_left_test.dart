import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;

import '../shell/edits_go_with_notes_test.dart' show clickEdit;
import '../shell/note_edit_left_test.dart' as desktop;
import '../shell/page_answers_test.dart' show editBox;
import '../shell/page_docked_test.dart' show n4Row;
import '../shell/page_notes_test.dart' show sendNotes, waitingBackend;
import '../support/app.dart' show mouseIn;
import '../support/begun.dart' show heldIn;
import '../support/handed_view.dart' show closeRuddr;
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_answers_test.dart' show editN4, startOnPhone, tapEditOfN4;
import 'page_notes_test.dart' show inSheet;

// An edit you leave of a note that waits for Send notes, on the phone (A702):
// kept for its next Edit there, wherever you left it (the desktop's:
// test/shell/note_edit_left_test.dart).

void main() {
  readsSemantics();

  testWidgets(
    "Given n4 waiting for Send notes beside P9's question, its Edit tapped in the page's sheet on the phone, its words changed to Only who opened it. and Escape pressed on its keyboard, "
    'when its Edit is tapped again, '
    'then its box opens on Only who opened it.',
    (tester) async {
      await startOnPhone(tester, waitingBackend());
      await editN4(tester);
      await desktop.leaveOn(tester, 'Only who opened it.');

      await tapEditOfN4(tester);

      expect(heldIn(tester, editBox), 'Only who opened it.');
    },
  );

  testWidgets(
    "Given n4 waiting for Send notes beside P9's question, its Edit tapped in the page's sheet on the phone, its words changed to Only who opened it., Escape pressed on its keyboard, and the page's threads listed again, "
    "when the sheet's Send notes is tapped, the server refuses it, and n4 is opened and its Edit tapped again, "
    'then its box opens on Only who opened it.',
    (tester) async {
      final backend = waitingBackend();
      await startOnPhone(tester, backend);
      await editN4(tester);
      await desktop.leaveOn(tester, 'Only who opened it.');
      await backToTheList(tester);
      backend.pageActFailure = const Refused('Its chat is archived.');

      await tester.tap(inSheet(sendNotes));
      await letPageSettle(tester);
      await tester.tap(n4Row);
      await letPageSettle(tester);
      await tapEditOfN4(tester);

      expect(tester.takeException(), isA<Refused>());
      expect(heldIn(tester, editBox), 'Only who opened it.');
    },
  );

  testWidgets(
    "Given n4 waiting for Send notes beside P9's question, its edit to Only who opened it. left on the desktop with Escape, "
    'when its Edit is tapped on the phone, '
    'then its box opens on Only who opened it.',
    (tester) async {
      final backend = waitingBackend();
      await desktop.openN4(tester, backend);
      await clickEdit(tester, await mouseIn(tester), desktop.n4Words);
      await desktop.leaveOn(tester, 'Only who opened it.');
      await closeRuddr(tester);
      await startOnPhone(tester, backend);

      await editN4(tester);

      expect(heldIn(tester, editBox), 'Only who opened it.');
    },
  );
}
