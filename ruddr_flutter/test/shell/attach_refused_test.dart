import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show CardFoot;
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import '../support/pull_review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../fidelity/phone_chat_test.dart' show rowOf;
import 'composer_images_test.dart' show openSearch;
import 'note_images_test.dart' show openAtEnd, openNotes;
import 'notes_test.dart' show noteCard, reportedWhile;
import 'quick_note_test.dart' show inCorner, openNoteDialog;
import 'review_note_card_test.dart' show inNewNote;
import 'review_notes_test.dart' show ctrlClick, line44;

// What keeps a clip from attaching an image is said by the clip you pressed,
// in every place that has one (A538): on a Mac its dialog never opened, and
// nothing said so.

/// What a clip says of a dialog that answers "No dialog could open.".
final words = find.text(
  "The image couldn't be attached: No dialog could open.",
);

/// A picker whose dialog answers "No dialog could open.".
GivenImages noDialog() => GivenImages(
  refusal: PlatformException(code: 'none', message: 'No dialog could open.'),
);

/// Presses the clip [clip] finds, whose refusal the app reports too, and
/// waits out what that moves.
Future<void> pressClip(WidgetTester tester, Finder clip) async {
  await reportedWhile(() async {
    await tester.tap(clip);
    await tester.pump();
  });
  await settle(tester);
}

/// Opens Search at 14:32 in a desktop window, its pictures from [images].
Future<void> openSearchWith(WidgetTester tester, GivenImages images) =>
    openSearch(
      tester,
      FakeBackend(chats: ChatState.atRest),
      images,
      at: DateTime(2026, 11, 6, 14, 32),
    );

void main() {
  readsSemantics();

  group('Given Search open, and a picker whose dialog does not open,', () {
    late GivenImages images;

    setUp(() => images = noDialog());

    testWidgets('when you click Attach an image, '
        'then why stands whole in the window, clear of the clip.', (
      tester,
    ) async {
      await openSearchWith(tester, images);

      await pressClip(tester, findGlyph(Glyphs.clip));

      final said = tester.getRect(words);
      final window =
          Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(
        (
          inside: window.intersect(said) == said,
          clear: !said.overlaps(tester.getRect(findGlyph(Glyphs.clip))),
        ),
        (inside: true, clear: true),
      );
    });

    testWidgets('when you click Attach an image, '
        'then why grows from the clip as it comes, short of whole.', (
      tester,
    ) async {
      await openSearchWith(tester, images);

      final grown = <double?>[];
      await reportedWhile(() async {
        await tester.tap(findGlyph(Glyphs.clip));
        grown.addAll(
          await eachFrame(
            tester,
            motionLimit,
            () => words.evaluate().isEmpty ? null : grownOf(tester, words),
          ),
        );
      });

      await settle(tester);
      final whole = grownOf(tester, words);

      expect(grown, contains(inExclusiveRange(0, whole)));
    });

    testWidgets('when you click Attach an image and then write, '
        "then why is gone by motion.md's limit.", (tester) async {
      await openSearchWith(tester, images);
      await pressClip(tester, findGlyph(Glyphs.clip));

      await typeInComposer(tester, 'Both widths, please.');
      await tester.pump(motionLimit);
      await tester.pump();

      expect(words, findsNothing);
    });

    testWidgets(
      'when you click Attach an image, and again once its dialog gives search-light.png, '
      'then search-light.png waits in the box, and why is gone.',
      (tester) async {
        await openSearchWith(tester, images);
        await pressClip(tester, findGlyph(Glyphs.clip));
        images
          ..refusal = null
          ..files = [
            YourImage(name: 'search-light.png', bytes: searchScreen()),
          ];

        await tester.tap(findGlyph(Glyphs.clip));
        await tester.pump();
        await settle(tester);

        expect(
          (
            waits: chipOf('search-light.png').evaluate().length,
            why: words.evaluate().length,
          ),
          (waits: 1, why: 0),
        );
      },
    );
  });

  group('Given Search open, '
      "and Linux's file dialog refused over /proc/1421/root,", () {
    late GivenImages images;

    /// What the clip says of it.
    final helps = find.text(
      "The file dialog didn't open. Paste the picture instead.",
    );

    setUp(
      () => images = GivenImages(
        refusal: DBusAccessDeniedException(
          DBusMethodErrorResponse.accessDenied(
            'Portal operation not allowed: Unable to open /proc/1421/root',
          ),
        ),
      ),
    );

    testWidgets(
      'when you click Attach an image, '
      'then the clip says to paste the picture instead, with no word of /proc.',
      (tester) async {
        await openSearchWith(tester, images);

        await pressClip(tester, findGlyph(Glyphs.clip));

        expect(
          (
            helps: helps.evaluate().length,
            proc: find.textContaining('/proc').evaluate().length,
          ),
          (helps: 1, proc: 0),
        );
      },
    );

    testWidgets(
      'when you click Attach an image, and then paste a picture you copied at 14:32, '
      'then pasted-1432.png waits in the box, and what the clip said is gone.',
      (tester) async {
        await openSearchWith(tester, images);
        await pressClip(tester, findGlyph(Glyphs.clip));
        images.clipboard = searchScreen();

        await pasteWithCtrlV(tester);
        await settle(tester);

        expect(
          (
            waits: chipOf('pasted-1432.png').evaluate().length,
            says: helps.evaluate().length,
          ),
          (waits: 1, says: 0),
        );
      },
    );

    testWidgets(
      'when you click Attach an image, click the box where the words stand over it, and paste a picture you copied at 14:32, '
      'then pasted-1432.png waits in the box.',
      (tester) async {
        await openSearchWith(tester, images);
        await pressClip(tester, findGlyph(Glyphs.clip));
        images.clipboard = searchScreen();
        final overTheBox = tester
            .getRect(helps)
            .intersect(tester.getRect(composerField));

        await tester.tapAt(overTheBox.center, kind: PointerDeviceKind.mouse);
        await tester.pump();
        await pasteWithCtrlV(tester);
        await settle(tester);

        expect(chipOf('pasted-1432.png'), findsOneWidget);
      },
    );
  });

  testWidgets(
    'Given the note dialog open, and a picker whose dialog does not open, '
    "when you click the clip at the dialog's foot, "
    'then the clip says why.',
    (tester) async {
      await openNotes(
        tester,
        FakeBackend(chats: ChatState.atRest),
        images: noDialog(),
      );
      await openNoteDialog(tester);

      await pressClip(tester, inCorner(findGlyph(Glyphs.clip)));

      expect(words, findsOneWidget);
    },
  );

  testWidgets(
    "Given kestrel's note on the emulator open in Notes, and a picker whose dialog does not open, "
    "when you click the clip at the note's foot, "
    'then the clip says why.',
    (tester) async {
      await openNotes(
        tester,
        FakeBackend(
          chats: ChatState.atRest,
          projects: ProjectState.projects,
          notes: {Projects.kestrel.id: NotesState.notes},
        ),
        images: noDialog(),
      );
      final note = noteCard('Native fidelity through the emulator');
      await openAtEnd(tester, note);

      await pressClip(
        tester,
        find.descendant(of: note, matching: findGlyph(Glyphs.clip)),
      );

      expect(words, findsOneWidget);
    },
  );

  testWidgets(
    "Given a new note's card open on a review's line 44, and a picker whose dialog does not open, "
    "when you click the clip at the card's foot, "
    'then the clip says why.',
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(github: PullReview.githubOf(threads: const [])),
        overrides: [noDialog().override],
      );
      await openReviewOnFile(tester, 'picker.dart');
      await ctrlClick(tester, line44);
      await letPageSettle(tester);

      await pressClip(
        tester,
        inNewNote(find.bySemanticsLabel(CardFoot.picturesLabel)),
      );

      expect(words, findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's chat on the phone with 300 points of keyboard up, and a picker whose dialog does not open, "
    'when you tap Attach an image, '
    'then why stands whole between the top of the screen and the keyboard.',
    (tester) async {
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        overrides: [noDialog().override],
      );
      await tester.tap(rowOf('Search · Larch'));
      await settle(tester);
      await raiseKeyboard(tester, 300);
      await settle(tester);

      await pressClip(tester, findGlyph(Glyphs.clip));

      final said = tester.getRect(words);
      expect(
        (
          underTheTop: said.top >= 0,
          overTheKeyboard: said.bottom <= phoneScreen.height - 300,
        ),
        (underTheTop: true, overTheKeyboard: true),
      );
    },
  );

  testWidgets(
    'Given Search open, and a picked file that the system lets nobody read, '
    'when you click Attach an image, '
    "then the clip gives the system's own reason, with no path.",
    (tester) async {
      await openSearchWith(
        tester,
        GivenImages(
          refusal: const FileSystemException(
            'Cannot open file',
            '/pictures/harbor.png',
            OSError('Permission denied', 13),
          ),
        ),
      );

      await pressClip(tester, findGlyph(Glyphs.clip));

      expect(
        find.text("The image couldn't be attached: Permission denied"),
        findsOneWidget,
      );
    },
  );
}
