import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../shell/note_to_agent_test.dart'
    show
        designPages,
        emulator,
        implementer,
        listed,
        releaseNotes,
        rowOf,
        sendIn,
        sheet;
import '../shell/notes_test.dart' show textField, titles;
import '../shell/projects_rail_test.dart' show projectView, viewLink;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart' show tapAndSettle;
import '../support/system.dart';

// A note goes to an agent on the phone (L153): the note's Send to an agent
// lists the project's chats as the phone's sheet, and Notes' Find stands in
// the app bar, as Decisions' does.

/// kestrel's three notes, with Design pages and its member, and Release
/// notes.
FakeBackend kestrelsNotes() => FakeBackend(
  chats: [designPages, implementer, releaseNotes],
  projects: [Projects.kestrel],
  notes: {Projects.kestrel.id: NotesState.notes},
);

/// Opens kestrel's Notes from Projects on the phone, on [backend].
Future<void> openNotesOnThePhone(
  WidgetTester tester,
  FakeBackend backend,
) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await tapAndSettle(tester, viewLink('Projects'));
  await tapAndSettle(tester, projectView('Notes'));
}

void main() {
  group("Given kestrel's chats Design pages and its member, and Release notes, "
      'and its Notes open from Projects on the phone,', () {
    testWidgets('when you open the first note and tap its Send to an agent, '
        "then the phone's sheet lists Design pages and Release notes.", (
      tester,
    ) async {
      await openNotesOnThePhone(tester, kestrelsNotes());

      await tapAndSettle(tester, textField(emulator));
      await tapAndSettle(tester, sendIn(emulator));

      expect(
        Popover.inSheet(tester.element(sheet)),
        isTrue,
        reason: "the list is the phone's sheet",
      );
      expect(listed(tester), ['Design pages', 'Release notes']);
    });

    testWidgets('when you send the first note to Release notes, '
        'then Release notes gets it as your message.', (tester) async {
      final backend = kestrelsNotes();
      await openNotesOnThePhone(tester, backend);

      await tapAndSettle(tester, textField(emulator));
      await tapAndSettle(tester, sendIn(emulator));
      await tapAndSettle(tester, rowOf('Release notes'));

      expect([for (final (chat, _) in backend.sent) chat], [releaseNotes.id]);
    });

    testWidgets('when you type reviews in the app bar\'s Find, '
        'then only the note whose title holds it shows.', (tester) async {
      await openNotesOnThePhone(tester, kestrelsNotes());

      await tester.enterText(
        find.descendant(
          of: find.byType(NotesFind),
          matching: find.byType(EditableText),
        ),
        'reviews',
      );
      await settle(tester);

      expect(titles(tester), ['Where the reviews page goes']);
    });
  });

  group("Given kestrel's chats Design pages and its member, and Release notes, "
      'and its Notes open from Projects on the phone, '
      "and the first note's sheet up,", () {
    testWidgets('when it is captured in the light theme, '
        "then the capture is the phone's drawing's size.", (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openNotesOnThePhone(tester, kestrelsNotes());
      await tapAndSettle(tester, textField(emulator));
      await tapAndSettle(tester, sendIn(emulator));

      expect(
        await captureWindow(tester, 'l153/phone.sheet.light'),
        phoneDrawing,
      );
    });

    testWidgets('when it is captured in the dark theme, '
        "then the capture is the phone's drawing's size.", (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openNotesOnThePhone(tester, kestrelsNotes());
      await tapAndSettle(tester, textField(emulator));
      await tapAndSettle(tester, sendIn(emulator));

      expect(
        await captureWindow(tester, 'l153/phone.sheet.dark'),
        phoneDrawing,
      );
    });
  });

  group("Given kestrel's Notes open from Projects on the phone, "
      'and Find looking for need,', () {
    testWidgets('when it is captured in the light theme, '
        "then the capture is the phone's drawing's size.", (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openNotesOnThePhone(tester, kestrelsNotes());
      await tester.enterText(
        find.descendant(
          of: find.byType(NotesFind),
          matching: find.byType(EditableText),
        ),
        'need',
      );
      await settle(tester);

      expect(
        await captureWindow(tester, 'l153/phone.find.light'),
        phoneDrawing,
      );
    });

    testWidgets('when it is captured in the dark theme, '
        "then the capture is the phone's drawing's size.", (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openNotesOnThePhone(tester, kestrelsNotes());
      await tester.enterText(
        find.descendant(
          of: find.byType(NotesFind),
          matching: find.byType(EditableText),
        ),
        'need',
      );
      await settle(tester);

      expect(await captureWindow(tester, 'l153/phone.find.dark'), phoneDrawing);
    });
  });
}
