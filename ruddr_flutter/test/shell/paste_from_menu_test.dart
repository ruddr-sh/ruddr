import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/composer_images.dart' show ImageChip;

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/selection.dart';
import 'composer_test.dart' show written;
import 'feedback_test.dart'
    show openChatOn, openSendFeedback, searchOnOpus, wordsField;
import 'quick_note_test.dart' show noteBox, openNoteDialog;

// Paste in a box's own menu is the box's Ctrl+V (A644; AGENTS.md, Code: what
// one place can do, the same piece in another can do too): a right click's on
// the desktop offers it for a picture you copied as for words, wherever the
// box takes pictures. The phone's is in phone/paste_from_menu_test.dart.

/// A screenshot of Search's empty state.
final screen = searchScreen();

/// Opens Search at 14:32 in a desktop window, the system's clipboard its own.
Future<void> openSearch(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(chats: ChatState.atRest),
    frame: FakeFrame(),
    clock: drawingClock(DateTime(2026, 11, 6, 14, 32)),
  );
  await showChat(tester, ChatState.search.id);
  await settle(tester);
}

/// Right-clicks [field] and clicks Paste in its menu.
Future<void> pasteFromMenu(WidgetTester tester, Finder field) async {
  await rightClick(tester, field);
  await tester.tap(inMenu('Paste'));
  await settle(tester);
}

void main() {
  final onWindows = TargetPlatformVariant.only(TargetPlatform.windows);

  testWidgets(
    'Given Search open on the desktop at 14:32 and a screenshot copied, '
    'when you right-click its box and click Paste, '
    'then the screenshot waits in it as a chip named pasted-1432.png.',
    (tester) async {
      putOnClipboard(image: screen);
      await openSearch(tester);

      await pasteFromMenu(tester, composerField);

      expect(
        imageOf(screen, within: chipOf('pasted-1432.png')),
        findsOneWidget,
      );
    },
    variant: onWindows,
  );

  testWidgets('Given Search open on the desktop and a screenshot copied, '
      'when you right-click its box, '
      'then nothing of the clipboard is read.', (tester) async {
    final reads = putOnClipboard(image: screen);
    await openSearch(tester);

    await rightClick(tester, composerField);

    expect(inMenu('Paste'), findsOneWidget);
    expect(reads, isEmpty);
  }, variant: onWindows);

  testWidgets(
    'Given Search open on the desktop and harbor.png copied in the Explorer of Windows, '
    'when you right-click its box, '
    'then Paste is there, and nothing of the clipboard is read.',
    (tester) async {
      final reads = putOnClipboard(files: [r'C:\Pictures\harbor.png']);
      await openSearch(tester);

      await rightClick(tester, composerField);

      expect(inMenu('Paste'), findsOneWidget);
      expect(reads, isEmpty);
    },
    variant: onWindows,
  );

  testWidgets(
    "Given Search open on the desktop and a sheet's cells copied, their picture beside them, "
    'when you right-click its box and click Paste, '
    'then their words alone stand in it.',
    (tester) async {
      putOnClipboard(text: 'atlas 4', image: screen);
      await openSearch(tester);

      await pasteFromMenu(tester, composerField);

      expect(written(tester), 'atlas 4');
      expect(find.byType(ImageChip), findsNothing);
    },
    variant: onWindows,
  );

  testWidgets('Given Search open on the desktop and words copied, '
      'when you right-click its box and click Paste, '
      'then the words stand in it.', (tester) async {
    putOnClipboard(text: 'Both widths, please.');
    await openSearch(tester);

    await pasteFromMenu(tester, composerField);

    expect(written(tester), 'Both widths, please.');
  }, variant: onWindows);

  testWidgets(
    "Given 'Both widths' written in Search's box on the desktop and nothing copied, "
    'when you double-click widths and right-click it, '
    'then its menu holds Cut, Search, Copy and Select all, and no Paste.',
    (tester) async {
      putOnClipboard();
      await openSearch(tester);
      await writeInComposer(tester, 'Both widths');

      await doubleClickThenRightClickWordIn(tester, composerField, 'widths');

      expect(toolbarLabels(tester).join(', '), 'Cut, Search, Copy, Select all');
    },
    variant: onWindows,
  );

  testWidgets(
    "Given 'Both widths' written in Search's box on the desktop and a screenshot copied, "
    'when you double-click widths and right-click it, '
    'then its menu holds Paste where it stands for words, after Copy.',
    (tester) async {
      putOnClipboard(image: screen);
      await openSearch(tester);
      await writeInComposer(tester, 'Both widths');

      await doubleClickThenRightClickWordIn(tester, composerField, 'widths');

      expect(
        toolbarLabels(tester).join(', '),
        'Cut, Search, Copy, Paste, Select all',
      );
    },
    variant: onWindows,
  );

  testWidgets(
    'Given P8 in the side panel on the desktop and a screenshot copied, '
    'when you right-click its box and click Paste, '
    'then the screenshot waits in it.',
    (tester) async {
      putOnClipboard(image: screen);
      await showDecision(
        tester,
        DecisionsPage.backend(),
        DecisionsPage.p8.id,
        frame: FakeFrame(),
      );

      await pasteFromMenu(tester, decisionWords);

      expect([for (final image in imagesHeld(tester)) image.bytes], [screen]);
    },
    variant: onWindows,
  );

  testWidgets(
    'Given the note dialog open on the desktop and a screenshot copied, '
    'when you right-click its box and click Paste, '
    'then the screenshot waits in it.',
    (tester) async {
      putOnClipboard(image: screen);
      await openSearch(tester);
      await openNoteDialog(tester);

      await pasteFromMenu(tester, noteBox);

      expect([for (final image in imagesHeld(tester)) image.bytes], [screen]);
    },
    variant: onWindows,
  );

  testWidgets(
    "Given Send feedback's form open on the desktop, whose box takes no pictures, and a screenshot copied, "
    'when you right-click its box, '
    'then its menu offers no Paste.',
    (tester) async {
      putOnClipboard(image: screen);
      await openChatOn(
        tester,
        FakeBackend(
          chats: [searchOnOpus],
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        searchOnOpus,
      );
      await openSendFeedback(tester);
      await tester.enterText(wordsField, 'Not both widths');

      await doubleClickThenRightClickWordIn(tester, wordsField, 'widths');

      expect(inMenu('Copy'), findsOneWidget);
      expect(inMenu('Paste'), findsNothing);
    },
    variant: onWindows,
  );
}
