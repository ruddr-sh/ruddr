import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;

import '../phone/code_hold_test.dart' show holdOn, lift;
import '../shell/begun_in_place_test.dart'
    show beginAnother, beginOn, shiftClick;
import '../shell/page_margin_test.dart' show webWith;
import '../shell/page_pane_test.dart' show pageWords, ruleClicked;
import '../shell/review_notes_test.dart' show ctrlClick, line42, line44;
import '../shell/review_outdated_test.dart' show showThreads;
import '../support/app.dart' show deliver, showChat;
import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/phone_issues.dart' show goBack;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// A note you begin stays on what you began it on, as design page 142 draws it
// (A704): its row under its line, the line over the box you open elsewhere,
// its row in Threads' list and in a page's margin, and on the phone the box
// and the list in the sheet, each light and dark.

const once =
    'Could this read the provider once, and pass it down?\n\n'
    'Each row watches it too, so one pick builds the whole list again, and on '
    'a long list you can see it.';

/// PR #212's review given the window in [brightness], your note begun on the
/// picker's line 42 and its box closed.
Future<void> drawRow(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  setDesktopDrawingSize(tester);
  await startWithReview(tester, PullReview.backend());
  await openReviewOnFile(tester, 'picker.dart');
  await beginAnother(tester, line: line42, words: once);
}

/// The same, a box opened on line 44 since.
Future<void> drawElsewhere(WidgetTester tester, Brightness brightness) async {
  await drawRow(tester, brightness);
  await ctrlClick(tester, line44);
}

/// The same, the box on lines 42 to 44, which take the first's words.
Future<void> drawWide(WidgetTester tester, Brightness brightness) async {
  await drawElsewhere(tester, brightness);
  await shiftClick(tester, line42);
}

/// The same row in the list's Threads, the box closed.
Future<void> drawThreads(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  setDesktopDrawingSize(tester);
  await beginOn(tester, ReviewPage.backend(), line: line42, words: once);
  await showThreads(tester);
}

/// The decisions page given the window in [brightness], your note begun on its
/// rule and its card closed.
Future<void> drawPageRow(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  setDesktopDrawingSize(tester);
  final web = webWith()..elementPlaces[PagesPage.rulePath] = ruleClicked().rect;
  await startWithPage(tester, PagesPage.backend(), web);
  await openPageExpanded(tester);
  web.shown.tell(ruleClicked());
  await letPageSettle(tester);
  await tester.enterText(pageWords, once);
  await tester.pump(draftPause);
  await deliver(tester);
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await letPageSettle(tester);
  web.shown.tellPlaces();
  await letPageSettle(tester);
}

/// The review on the phone in [brightness], your note begun on line 42 and a
/// finger held on line 44 since.
Future<void> drawPhoneBox(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await openReviewOnPhone(tester, ReviewPage.backend());
  await openOnPhone(tester, 'picker.dart');
  await lift(tester, await holdOn(tester, phoneText(line42.trim())));
  await tester.enterText(inReviewSheet(find.byType(EditableText)), once);
  await tester.pump(draftPause);
  await deliver(tester);
  await goBack(tester);
  await lift(tester, await holdOn(tester, phoneText(line44.trim())));
}

/// The decisions page's threads in the phone's sheet in [brightness], your note
/// begun on its rule among them.
Future<void> drawPhoneThreads(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  final web = FakePageWeb();
  await startPhoneWithPage(tester, PagesPage.backend(), web);
  await showChat(tester, PagesPage.chat.id);
  await openPageIn(tester);
  web.shown.tell(ruleClicked());
  await letPageSettle(tester);
  await tester.enterText(pageWords, once);
  await tester.pump(draftPause);
  await deliver(tester);
  await goBack(tester);
  await openThreads(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given a note begun on the picker's line 42 in PR #212's review and its box closed, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawRow(tester, Brightness.light);

      final size = await captureWindow(tester, 'a704/row.desktop.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a note begun on the picker's line 42 in PR #212's review and its box closed, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawRow(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a704/row.desktop.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a note begun on the picker's line 42 in PR #212's review and a box open on line 44, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawElsewhere(tester, Brightness.light);

      final size = await captureWindow(tester, 'a704/elsewhere.desktop.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a note begun on the picker's line 42 in PR #212's review and a box open on line 44, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawElsewhere(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a704/elsewhere.desktop.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a note begun on the picker's line 42 and the review's list on Threads, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawThreads(tester, Brightness.light);

      final size = await captureWindow(tester, 'a704/threads.desktop.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a note begun on the picker's line 42 and the review's list on Threads, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawThreads(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a704/threads.desktop.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a note begun on the decisions page's rule and its card closed, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawPageRow(tester, Brightness.light);

      final size = await captureWindow(tester, 'a704/page.desktop.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a note begun on the decisions page's rule and its card closed, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawPageRow(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a704/page.desktop.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a note begun on the picker's line 42 and a box open on line 44 on the phone, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await drawPhoneBox(tester, Brightness.light);

      final size = await captureWindow(tester, 'a704/elsewhere.phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a note begun on the picker's line 42 and a box open on line 44 on the phone, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await drawPhoneBox(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a704/elsewhere.phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a note begun on the decisions page's rule and its threads up on the phone, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await drawPhoneThreads(tester, Brightness.light);

      final size = await captureWindow(tester, 'a704/page.phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a note begun on the decisions page's rule and its threads up on the phone, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await drawPhoneThreads(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a704/page.phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a note begun on the picker's line 42 in PR #212's review and a box opened on lines 42 to 44 since, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawWide(tester, Brightness.light);

      final size = await captureWindow(tester, 'a704/wide.desktop.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a note begun on the picker's line 42 in PR #212's review and a box opened on lines 42 to 44 since, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawWide(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a704/wide.desktop.dark');

      expect(size, desktopDrawing);
    },
  );
}
