import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../shell/note_images_test.dart'
    show keptFor, letItSave, openAtEnd, picture, pictureId, shotsIn;
import '../shell/notes_test.dart' show noteCard;
import '../shell/projects_rail_test.dart' show projectView, viewLink;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import 'projects_test.dart' show tapAndSettle;

// The phone's Notes are the desktop's (L114): a note shows its images under
// its words, and its foot's clip, as it is open, picks them into it.

/// Larch's made-up note on Search's empty state, its text naming [picture]
/// by its token.
final searchNote = Note(
  id: 'f2b3c4d5-6e7f-4a81-9b0c-1d2e3f4a5b20',
  project: Projects.larch.id,
  title: "Search's empty state",
  text: 'Its empty state [image 1] needs a hint.',
  images: const [NoteImage.kept(pictureId)],
  updatedAt: DateTime(2026, 11, 6, 14, 40),
);

/// The chats at rest, and Larch's [searchNote], the server keeping
/// [picture] for it.
FakeBackend larchNote() => FakeBackend(
  chats: ChatState.atRest,
  notes: {
    Projects.larch.id: [searchNote],
  },
  noteImages: {(searchNote.id, pictureId): picture},
);

/// Starts the app on the phone over [backend], the clip picking [picked],
/// and opens Larch's Notes from Projects.
Future<void> openNotesOnPhone(
  WidgetTester tester,
  FakeBackend backend, {
  List<YourImage> picked = const [],
  List<Override> overrides = const [],
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    overrides: [
      GivenImages(files: picked).override,
      ...overrides,
    ],
  );
  await tapAndSettle(tester, viewLink('Projects'));
  await tapAndSettle(tester, projectView('Notes'));
}

void main() {
  readsSemantics();

  group("Given Larch's note carrying a picture, on the phone,", () {
    final card = noteCard("Search's empty state");

    testWidgets('when you tap its Notes, '
        'then the note shows the picture under its words.', (tester) async {
      await openNotesOnPhone(tester, larchNote());

      expect(imageOf(picture, within: shotsIn(card)), findsOneWidget);
    });

    testWidgets(
      "when you open the note and tap its foot's clip, "
      'then a moment later the server keeps the picture it picked with it, after the first.',
      (tester) async {
        final backend = larchNote();
        final second = searchScreen(dark: true);
        await openNotesOnPhone(
          tester,
          backend,
          picked: [YourImage(name: 'search-dark.png', bytes: second)],
        );
        await openAtEnd(tester, card);

        await tester.tap(
          find.descendant(
            of: card,
            matching: find.bySemanticsLabel('Attach an image'),
          ),
        );
        await tester.pump();
        await tester.pump();
        await letItSave(tester);

        expect(await keptFor(backend, searchNote.id), [picture, second]);
      },
    );
  });
}
