import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import '../shell/notes_list_test.dart'
    show builtCards, kestrelsMany, newNoteAtTop, scrollToFoot;
import '../shell/notes_test.dart' show noteCard, titles;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

// Notes on the phone builds only what shows, as the desktop's does (A161).

/// Starts the app on the phone over [backend] and shows kestrel's Notes.
Future<void> openNotesOnPhone(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
  await settle(tester);
}

void main() {
  group("Given kestrel's 167 notes on the phone,", () {
    late FakeBackend backend;

    setUp(() => backend = kestrelsMany(167));

    testWidgets('when its Notes opens, '
        'then it builds only the cards on screen and a little past it.', (
      tester,
    ) async {
      await openNotesOnPhone(tester, backend);

      final (:built, :nearScreen) = builtCards(tester);
      expect(
        (fewerThanAll: built < 167, nearScreen: nearScreen),
        (fewerThanAll: true, nearScreen: true),
      );
    });

    testWidgets('when its Notes is taken to its foot, '
        'then the oldest note shows, last.', (tester) async {
      await openNotesOnPhone(tester, backend);

      await scrollToFoot(tester);

      expect(
        (
          shows: noteCard('Note 167').hitTestable().evaluate().length,
          last: titles(tester).last,
        ),
        (shows: 1, last: 'Note 167'),
      );
    });

    testWidgets("when you tap Notes' + at its foot, "
        'then an empty note opens at the top, its title taking the focus.', (
      tester,
    ) async {
      await openNotesOnPhone(tester, backend);
      await scrollToFoot(tester);

      await tester.tap(notesPlus);
      await settle(tester);

      expect(newNoteAtTop(tester), (atTop: true, empty: true, focused: true));
    });
  });
}
