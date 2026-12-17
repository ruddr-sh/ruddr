import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';

import '../support/captures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'note_undo_test.dart' show openKestrelsNotes;
import 'notes_test.dart' show cardShown, kestrelsNotes, noteCard, titles;
import '../support/keys.dart' show findTip;

// Find a note (shell.md, *One Find*; L153): the Decisions view's Find, at
// the right of Notes' header, "Find a note". As you type, the notes whose
// title or text hold your words show, and how many; × or Escape clears it.

/// Where you type what Notes' Find looks for.
Finder get findField => find.descendant(
  of: find.byType(NotesFind),
  matching: find.byType(EditableText),
);

/// What [finder] finds in Notes' Find.
Finder inFind(Finder finder) =>
    find.descendant(of: find.byType(NotesFind), matching: finder);

/// Types [text] in Notes' Find, and waits out what it moves.
Future<void> typeInFind(WidgetTester tester, String text) async {
  await tester.enterText(findField, text);
  await settle(tester);
}

void main() {
  group("Given kestrel's three notes, open on its Notes,", () {
    testWidgets('when Notes opens, '
        'then its Find reads Find a note.', (tester) async {
      await openKestrelsNotes(tester, kestrelsNotes());

      expect(inFind(find.text('Find a note')), findsOneWidget);
    });

    testWidgets('when you type reviews in Find, '
        'then only the note whose title holds it shows, and 1 found.', (
      tester,
    ) async {
      await openKestrelsNotes(tester, kestrelsNotes());

      await typeInFind(tester, 'reviews');

      expect(titles(tester), ['Where the reviews page goes']);
      expect(inFind(find.text('1 found')), findsOneWidget);
    });

    testWidgets(
      'when you type GIGABYTES in Find, '
      'then only the note whose text holds it shows, its case aside, and 1 found.',
      (tester) async {
        await openKestrelsNotes(tester, kestrelsNotes());

        await typeInFind(tester, 'GIGABYTES');

        expect(titles(tester), ['Native fidelity through the emulator']);
        expect(inFind(find.text('1 found')), findsOneWidget);
      },
    );

    testWidgets('when you type need in Find, '
        'then the two notes whose text holds it show, and 2 found.', (
      tester,
    ) async {
      await openKestrelsNotes(tester, kestrelsNotes());

      await typeInFind(tester, 'need');

      expect(titles(tester), [
        'Native fidelity through the emulator',
        'Where the reviews page goes',
      ]);
      expect(inFind(find.text('2 found')), findsOneWidget);
    });

    testWidgets('when you type reviews in Find and click its ×, '
        'then the three notes show again, and Find is empty.', (tester) async {
      await openKestrelsNotes(tester, kestrelsNotes());

      await typeInFind(tester, 'reviews');
      await tester.tap(inFind(findTip('Clear')));
      await settle(tester);

      expect(titles(tester), [
        'Native fidelity through the emulator',
        'Where the reviews page goes',
        'Threads that fork and fold back',
      ]);
      expect(tester.widget<EditableText>(findField).controller.text, isEmpty);
    });

    testWidgets('when you type reviews in Find and press Escape, '
        'then the three notes show again, and Find is empty.', (tester) async {
      await openKestrelsNotes(tester, kestrelsNotes());

      await typeInFind(tester, 'reviews');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      expect(titles(tester), [
        'Native fidelity through the emulator',
        'Where the reviews page goes',
        'Threads that fork and fold back',
      ]);
      expect(tester.widget<EditableText>(findField).controller.text, isEmpty);
    });

    testWidgets('when you type reviews in Find, '
        'then midway the first note, which it leaves out, is folding away.', (
      tester,
    ) async {
      await openKestrelsNotes(tester, kestrelsNotes());
      final first = noteCard('Native fidelity through the emulator');
      final shown = cardShown(tester, first);

      await tester.enterText(findField, 'reviews');
      await tester.pump();
      await tester.pump(midMotion);

      expect(cardShown(tester, first), inExclusiveRange(0, shown));
    });

    testWidgets(
      'when you type reviews in Find, '
      'then the notes it leaves out have folded away within motion.md\'s limit.',
      (tester) async {
        await openKestrelsNotes(tester, kestrelsNotes());

        await tester.enterText(findField, 'reviews');
        await tester.pump();
        final moved = await settle(tester);

        expect(titles(tester), ['Where the reviews page goes']);
        expect(moved, lessThanOrEqualTo(motionLimit));
      },
    );
  });

  testWidgets(
    "Given kestrel's three notes, open on its Notes, "
    'and the system asking for no animations, '
    'when you type reviews in Find, '
    'then one frame after, only the note whose title holds it shows, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openKestrelsNotes(tester, kestrelsNotes());

      await tester.enterText(findField, 'reviews');
      await tester.pump();

      expect(titles(tester), ['Where the reviews page goes']);
      expect(moving(tester), isFalse);
    },
  );

  group(
    "Given kestrel's three notes, open on its Notes, Find looking for need,",
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openKestrelsNotes(tester, kestrelsNotes());
        await typeInFind(tester, 'need');

        expect(await captureWindow(tester, 'l153/find.light'), desktopDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openKestrelsNotes(tester, kestrelsNotes());
        await typeInFind(tester, 'need');

        expect(await captureWindow(tester, 'l153/find.dark'), desktopDrawing);
      });
    },
  );
}
