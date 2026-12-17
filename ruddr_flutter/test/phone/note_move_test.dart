import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/note_images_test.dart' show picture, pictureId, shotsIn;
import '../shell/note_move_test.dart' show openMove, pickProject;
import '../shell/notes_test.dart' show noteCard;
import '../shell/projects_rail_test.dart' show footRow, projectView, viewLink;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'note_images_test.dart' show openNotesOnPhone, searchNote;
import 'projects_test.dart' show tapAndSettle;

// On the phone, a note moves to another project as on the desktop (S501):
// Move to another project, among the open note's actions, opens the
// projects as the phone's sheet, the new chat's project takes there, and a
// pick moves it, its picture with it. One another device moves leaves the
// Notes open here, and comes into those open there.

/// The chats at rest, and Larch's [searchNote], the server keeping
/// [picture] for it, and counting Larch's one note.
FakeBackend larchNoteCounted() => FakeBackend(
  chats: ChatState.atRest,
  projects: [
    for (final project in Projects.all)
      project.id == Projects.larch.id ? project.withNotes(1) : project,
  ],
  notes: {
    Projects.larch.id: [searchNote],
  },
  noteImages: {(searchNote.id, pictureId): picture},
);

void main() {
  group("Given Larch's note carrying a picture, on the phone, its Notes open,", () {
    final card = noteCard("Search's empty state");

    testWidgets(
      'when you move it to kestrel from its sheet, '
      "then Larch's Notes no longer show it, and the server keeps it in kestrel's.",
      (tester) async {
        final backend = larchNoteCounted();
        await openNotesOnPhone(tester, backend);

        await openMove(tester, card);
        await pickProject(tester, 'kestrel');

        final there = [
          for (final note in await backend.notes(Projects.kestrel.id)) note.id,
        ];

        expect(card, findsNothing);
        expect(there, [searchNote.id]);
      },
    );

    testWidgets(
      'when you move it to kestrel from its sheet, go back, and open kestrel\'s Notes, '
      'then they show it with its picture.',
      (tester) async {
        await openNotesOnPhone(tester, larchNoteCounted());
        await openMove(tester, card);
        await pickProject(tester, 'kestrel');

        await tester.binding.handlePopRoute();
        await settle(tester);
        await tapAndSettle(tester, footRow('Larch'));
        await tapAndSettle(tester, footRow('kestrel'));
        await tapAndSettle(tester, projectView('Notes'));

        expect(imageOf(picture, within: shotsIn(card)), findsOneWidget);
      },
    );

    testWidgets('when another device moves it to kestrel, '
        "then Larch's Notes no longer show it, never opened again.", (
      tester,
    ) async {
      final backend = larchNoteCounted();
      await openNotesOnPhone(tester, backend);

      await backend.moveNote(searchNote.id, Projects.kestrel.id);
      await settle(tester);

      expect(card, findsNothing);
    });
  });

  testWidgets(
    "Given Larch's note carrying a picture, and kestrel's Notes open on the phone, "
    'when another device moves the note to kestrel, '
    "then kestrel's Notes show it with its picture, never opened again.",
    (tester) async {
      final backend = larchNoteCounted();
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await tapAndSettle(tester, viewLink('Projects'));
      await tapAndSettle(tester, footRow('Larch'));
      await tapAndSettle(tester, footRow('kestrel'));
      await tapAndSettle(tester, projectView('Notes'));

      await backend.moveNote(searchNote.id, Projects.kestrel.id);
      await settle(tester);

      expect(
        imageOf(picture, within: shotsIn(noteCard("Search's empty state"))),
        findsOneWidget,
      );
    },
  );
}
