import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/picture.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer_images.dart';
import 'package:ruddr_flutter/src/shell/message_images.dart';
import 'package:ruddr_flutter/src/shell/notes_state.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import 'notes_test.dart'
    show UnreachableNotes, noteCard, reportedWhile, textField;
import 'quick_note_test.dart'
    show inCorner, keepNote, noteBox, openNoteDialog, writeNote;
import '../support/keys.dart' show findTip;

// A project's notes hold images (L114): Notes' box and the note dialog's
// take them, pasted or by the clip, as every message box does; a note keeps
// them on the server, each new one going with every save until one lands,
// and shows them under its words at rest, as a message does, and as chips
// over them while it is open.

/// A made-up picture of Search's empty state, which the note
/// [withPicture] carries.
final picture = searchScreen();

/// The id the server keeps [picture] by.
const pictureId = '20261106T143200.000Z-pasted-1432.png';

/// kestrel's note on Search's empty state, its text naming [picture] by its
/// token.
final withPicture = Note(
  id: 'e1a2b3c4-5d6e-4f70-8a9b-0c1d2e3f4a10',
  project: Projects.kestrel.id,
  title: "Search's empty state",
  text: 'Its empty state [image 1] needs a hint.',
  images: const [NoteImage.kept(pictureId)],
  updatedAt: DateTime(2026, 11, 6, 14, 40),
);

/// A backend with every chat at rest, and kestrel's three notes with
/// [withPicture], the server keeping [picture] for it.
FakeBackend notesWithPicture() => FakeBackend(
  chats: ChatState.atRest,
  projects: ProjectState.projects,
  notes: {
    Projects.kestrel.id: [...NotesState.notes, withPicture],
  },
  noteImages: {(withPicture.id, pictureId): picture},
);

/// Starts the app on [backend] in a desktop window as large as a drawing,
/// its images coming from [images], and opens kestrel's Notes.
Future<void> openNotes(
  WidgetTester tester,
  FakeBackend backend, {
  GivenImages? images,
  List<Override> overrides = const [],
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    overrides: [(images ?? GivenImages()).override, ...overrides],
  );
  await deliver(tester);
  await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
  await settle(tester);
}

/// Opens the note [card] finds at its text, the caret after its words.
Future<void> openAtEnd(WidgetTester tester, Finder card) async {
  await tester.tap(textField(card));
  await settle(tester);
  final text = tester.widget<EditableText>(textField(card)).controller.text;
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    ),
  );
  await tester.pump();
}

/// Lets a note written in be saved, a moment after you stop.
Future<void> letItSave(WidgetTester tester) async {
  await tester.pump(NotesNotifier.saveAfter);
  await settle(tester);
}

/// kestrel's three notes on a server that holds the first save of a note
/// until it is [release]d.
class _HeldNotes extends FakeBackend {
  _HeldNotes()
    : super(
        chats: ChatState.atRest,
        projects: ProjectState.projects,
        notes: {Projects.kestrel.id: NotesState.notes},
      );

  final release = Completer<void>();

  var _held = false;

  @override
  Future<Note> saveNote(Note note, {DraftPlace? box}) async {
    if (!_held) {
      _held = true;
      await release.future;
    }
    return super.saveNote(note, box: box);
  }
}

/// The pictures under [card]'s words.
Finder shotsIn(Finder card) =>
    find.descendant(of: card, matching: find.byType(MessageShot));

/// The chips waiting over [card]'s words.
Finder chipsIn(Finder card) =>
    find.descendant(of: card, matching: find.byType(ImageChip));

/// The bytes of note [id]'s images, as the server keeps them, in order.
Future<List<List<int>>> keptFor(FakeBackend backend, String id) async => [
  for (final image in backend.noteImagesOf(id))
    (await backend.readPicture(image, InNote(id))).bytes,
];

/// [project]'s notes as the server has them, by text and how many images
/// each names.
Future<List<(String, int)>> textsOn(
  FakeBackend backend,
  Project project,
) async => [
  for (final note in await backend.notes(project.id))
    (note.text, note.images.length),
];

void main() {
  group("Given kestrel's notes, one carrying a picture,", () {
    final card = noteCard("Search's empty state");

    testWidgets('when its Notes opens, '
        'then that note shows the picture under its words, numbered 1.', (
      tester,
    ) async {
      await openNotes(tester, notesWithPicture());

      expect(imageOf(picture, within: shotsIn(card)), findsOneWidget);
      expect(numbersOnShots(tester, card), [1]);
    });

    testWidgets('when its Notes opens, '
        'then no chip waits over that note\'s words.', (tester) async {
      await openNotes(tester, notesWithPicture());

      expect(chipsIn(card), findsNothing);
    });

    testWidgets(
      'when its Notes opens, '
      "then the note's words draw the picture's marker where its token stands.",
      (tester) async {
        await openNotes(tester, notesWithPicture());

        expect(
          drawnInField(tester, textField(card)),
          'Its empty state <1> needs a hint.',
        );
      },
    );

    testWidgets(
      'when you open that note, '
      'then its picture waits as a chip over its words, and none stands under them.',
      (tester) async {
        await openNotes(tester, notesWithPicture());

        await tester.tap(textField(card));
        await settle(tester);

        expect(chipsIn(card), findsOneWidget);
        expect(shotsIn(card), findsNothing);
      },
    );

    testWidgets(
      'when you open that note, '
      'then its words glide down as the chips open over them, never jumping.',
      (tester) async {
        await openNotes(tester, notesWithPicture());
        final atRest = tester.getTopLeft(textField(card)).dy;

        await tester.tap(textField(card));
        await tester.pump();
        await tester.pump(Motion.full.medium ~/ 2);
        final midway = tester.getTopLeft(textField(card)).dy;
        await settle(tester);
        final open = tester.getTopLeft(textField(card)).dy;

        expect(
          (down: open > atRest, midway: midway > atRest && midway < open),
          (down: true, midway: true),
        );
      },
    );

    testWidgets(
      "when you open that note and click its chip's ×, "
      'then a moment later the server no longer keeps the picture, nor its token.',
      (tester) async {
        final backend = notesWithPicture();
        await openNotes(tester, backend);
        await tester.tap(textField(card));
        await settle(tester);

        await tester.tap(
          find.descendant(of: chipsIn(card), matching: findGlyph(Glyphs.x)),
        );
        await letItSave(tester);

        expect(
          await textsOn(backend, Projects.kestrel),
          contains(('Its empty state needs a hint.', 0)),
        );
        expect(backend.noteImagesOf(withPicture.id), isEmpty);
      },
    );
  });

  group("Given kestrel's notes, open on its Notes, and a picture on the clipboard,", () {
    final card = noteCard('Where the reviews page goes');
    const words =
        'Once chats and Needs you exist, see whether running reviews still '
        'need a page.';

    testWidgets(
      'when you paste it after the words of Where the reviews page goes, '
      'then a moment later the server keeps the note with it, its token where you pasted it.',
      (tester) async {
        final backend = notesWithPicture();
        await openNotes(
          tester,
          backend,
          images: GivenImages(clipboard: picture),
        );
        await openAtEnd(tester, card);

        await pasteWithCtrlV(tester);
        await letItSave(tester);

        expect(
          await textsOn(backend, Projects.kestrel),
          contains(('$words [image 1]', 1)),
        );
        expect(await keptFor(backend, NotesState.reviews.id), [picture]);
      },
    );

    testWidgets(
      'when you paste it after its words, a moment passes, and Notes opens again, '
      'then the note comes back with the picture under its words.',
      (tester) async {
        final backend = notesWithPicture();
        await openNotes(
          tester,
          backend,
          images: GivenImages(clipboard: picture),
        );
        await openAtEnd(tester, card);
        await pasteWithCtrlV(tester);
        await letItSave(tester);

        await showProject(tester, Projects.kestrel.id);
        await settle(tester);
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
        await settle(tester);

        expect(imageOf(picture, within: shotsIn(card)), findsOneWidget);
      },
    );

    testWidgets(
      'when you paste it after its words, a moment passes, and you write again, '
      'then the next save names the picture by the id the first got, sending no bytes.',
      (tester) async {
        final backend = notesWithPicture();
        await openNotes(
          tester,
          backend,
          images: GivenImages(clipboard: picture),
        );
        await openAtEnd(tester, card);
        await pasteWithCtrlV(tester);
        await letItSave(tester);
        final [first] = backend.noteImagesOf(NotesState.reviews.id);

        await typeInField(tester, textField(card), ' Soon.');
        await letItSave(tester);

        expect(
          [for (final image in backend.savedNotes.last.images) image.id],
          [first],
        );
      },
    );

    testWidgets(
      'when you paste it after its words, and write again while its save is under way, '
      'then the next save, once that lands, names the picture by the id it got.',
      (tester) async {
        final backend = _HeldNotes();
        await openNotes(
          tester,
          backend,
          images: GivenImages(clipboard: picture),
        );
        await openAtEnd(tester, card);
        await pasteWithCtrlV(tester);
        await tester.pump(NotesNotifier.saveAfter);
        await typeInField(tester, textField(card), ' Soon.');
        await tester.pump(NotesNotifier.saveAfter);

        backend.release.complete();
        await settle(tester);

        final [first] = backend.noteImagesOf(NotesState.reviews.id);
        expect(
          [for (final image in backend.savedNotes.last.images) image.id],
          [first],
        );
      },
    );
  });

  testWidgets(
    'Given a note whose first pasted picture is being saved and a different picture available to pick, '
    'when you replace its picture and words before that save lands, '
    'then the next save keeps the replacement alone with the newer words.',
    (tester) async {
      final backend = _HeldNotes();
      final replacement = searchScreen(dark: true);
      final card = noteCard('Where the reviews page goes');
      await openNotes(
        tester,
        backend,
        images: GivenImages(
          clipboard: picture,
          files: [YourImage(name: 'replacement.png', bytes: replacement)],
        ),
      );
      await openAtEnd(tester, card);
      await pasteWithCtrlV(tester);
      await tester.pump(NotesNotifier.saveAfter);

      await tester.tap(
        find.descendant(of: chipsIn(card), matching: findGlyph(Glyphs.x)),
      );
      await tester.enterText(textField(card), 'Use the darker picture.');
      await tester.tap(
        find.descendant(of: card, matching: findTip('Attach an image')),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(NotesNotifier.saveAfter);
      backend.release.complete();
      await settle(tester);

      expect(await keptFor(backend, NotesState.reviews.id), [replacement]);
      expect(
        (await backend.notes(
          Projects.kestrel.id,
        )).singleWhere((n) => n.id == NotesState.reviews.id).text,
        'Use the darker picture. [image 1]',
      );
    },
  );

  testWidgets(
    'Given a blank quick note in pebble_sync and a picture available to pick, '
    'when you attach it and Keep without typing any words, '
    'then the project keeps the image-only note.',
    (tester) async {
      final backend = notesWithPicture();
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        overrides: [
          GivenImages(
            files: [YourImage(name: 'alone.png', bytes: picture)],
          ).override,
        ],
      );
      await deliver(tester);
      await showChat(tester, ChatState.retryFix.id);
      await openNoteDialog(tester);

      await tester.tap(inCorner(findTip('Attach an image')));
      await tester.pump();
      await tester.pump();
      await keepNote(tester);

      final note = (await backend.notes(Projects.pebbleSync.id)).single;
      expect((note.title, note.text), ('', '[image 1]'));
      expect(await keptFor(backend, note.id), [picture]);
    },
  );

  testWidgets(
    "Given kestrel's notes on a server the app can't reach, and a picture on the clipboard, "
    'when its pasted picture fails to save and you write again after reaching the server, '
    'then the save that lands carries the picture.',
    (tester) async {
      final card = noteCard('Where the reviews page goes');

      final backend = UnreachableNotes();
      await openNotes(tester, backend, images: GivenImages(clipboard: picture));
      await openAtEnd(tester, card);
      final failures = await reportedWhile(() async {
        await pasteWithCtrlV(tester);
        await letItSave(tester);
      });

      backend.reaches = true;
      await typeInField(tester, textField(card), ' Soon.');
      await letItSave(tester);

      expect(failures, [
        isA<StateError>().having(
          (e) => e.message,
          'reason',
          "the server can't be reached",
        ),
      ]);
      expect(await keptFor(backend, NotesState.reviews.id), [picture]);
    },
  );

  group(
    "Given Retry fix open on the desktop, in pebble_sync, and a picture to pick,",
    () {
      testWidgets(
        "when the note dialog's clip picks it, words are written and Keep is clicked, "
        "then pebble_sync's notes hold the note with the picture, its token after the words.",
        (tester) async {
          final backend = notesWithPicture();
          setDesktopDrawingSize(tester);
          await pumpApp(
            tester,
            backend: backend,
            frame: FakeFrame(),
            overrides: [
              GivenImages(
                files: [YourImage(name: 'search.png', bytes: picture)],
              ).override,
            ],
          );
          await deliver(tester);
          await showChat(tester, ChatState.retryFix.id);
          await openNoteDialog(tester);
          await writeNote(tester, 'The empty state needs a hint.');
          await tester.showKeyboard(noteBox);

          await tester.tap(inCorner(findTip('Attach an image')));
          await tester.pump();
          await tester.pump();
          await keepNote(tester);

          final [kept] = await backend.notes(Projects.pebbleSync.id);
          expect(kept.text, 'The empty state needs a hint. [image 1]');
          expect(await keptFor(backend, kept.id), [picture]);
        },
      );

      testWidgets("when the note dialog opens, "
          'then its clip stands at its foot\'s start, Keep at its end.', (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: notesWithPicture(), frame: FakeFrame());
        await deliver(tester);
        await showChat(tester, ChatState.retryFix.id);

        await openNoteDialog(tester);

        final clip = tester.getRect(inCorner(findTip('Attach an image')));
        final keep = tester.getRect(inCorner(find.text('Keep')));
        final box = tester.getRect(noteBox);
        expect(
          (
            underBox: clip.top > box.bottom && keep.top > box.bottom,
            clipFirst: clip.right < keep.left,
          ),
          (underBox: true, clipFirst: true),
        );
        // The box shows no clip of its own beside its words.
        expect(inCorner(findGlyph(Glyphs.clip)), findsOneWidget);
      });
    },
  );
}
