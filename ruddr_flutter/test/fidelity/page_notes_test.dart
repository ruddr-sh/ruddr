import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/semantics.dart';
import 'pages_test.dart'
    show
        besideMargin,
        drawPage,
        drawPhonePage,
        firstRule,
        marginRule,
        phoneRule,
        thirdRule;

// A page's notes going together, captured for the coordinator's gate
// (S81's switch and Send notes; decisions.md, *A page's notes go together
// or at once*): docked, given the window and on the phone, light and dark.

/// The decisions page going together, P9 open on it, n1 talked over and
/// sent, and n4 and your write in it waiting: two to send.
FakeBackend togetherBackend() => PagesPage.backend(
  row: PagesPage.together,
  view: PagesPage.v1Waiting,
  questions: [PagesPage.p9],
);

/// Given the window: n4 whole in the margin at the page's first rule, its
/// words and your write in it dimmed, each saying it waits, with n4's
/// Delete shown; and the bar's switch on Together with Send notes, its
/// words and count.
Future<void> drawWindow(WidgetTester tester, Brightness brightness) async {
  await drawPage(
    tester,
    brightness,
    backend: togetherBackend(),
    shows: const PageNoteShows('n4'),
    notePlaces: {'n4': firstRule, 'n1': thirdRule},
    questionPlaces: {'9': thirdRule},
  );
  await tester.tap(inPage(find.textContaining(PagesPage.n4.words!)));
  await letPageSettle(tester);
}

/// Docked in a full-HD window: the bar's switch on Together with Send
/// notes, its icon and count, and n4 picked from Threads, whole in the
/// margin beside the page (L95).
Future<void> drawDocked(WidgetTester tester, Brightness brightness) async {
  final web = await drawPage(
    tester,
    brightness,
    backend: togetherBackend(),
    docked: true,
    window: wideWindow,
    stillWidth: besideMargin,
  );
  web.shown
    ..notePlaces['n4'] = marginRule(0)
    ..notePlaces['n1'] = marginRule(2)
    ..questionPlaces['9'] = marginRule(2)
    ..tellPlaces();
  await openThreads(tester);
  await tester.tap(
    inPage(
      find.bySemanticsLabel(RegExp('^Your note on A decision opens from its')),
    ),
  );
  await letPageSettle(tester);
}

/// On the phone: the page at P9 from its card, and its ‹ Threads, its
/// list up in the sheet, its head the switch on Together and Send notes
/// with its words and count.
Future<void> drawPhone(WidgetTester tester, Brightness brightness) async {
  await drawPhonePage(
    tester,
    brightness,
    backend: togetherBackend(),
    notePlaces: {'n4': phoneRule(0), 'n1': phoneRule(2)},
    questionPlaces: {'9': phoneRule(2)},
  );
  await backToTheList(tester);
}

void main() {
  readsSemantics();

  testWidgets('Given the notes given the window in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawWindow(tester, Brightness.light);

    final size = await captureWindow(tester, 'page-notes.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the notes given the window in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawWindow(tester, Brightness.dark);

    final size = await captureWindow(tester, 'page-notes.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the notes docked in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a full-HD window.', (tester) async {
    await drawDocked(tester, Brightness.light);

    final size = await captureWindow(tester, 'page-notes-docked.light');

    expect(size, wideWindow);
  });

  testWidgets('Given the notes docked in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a full-HD window.', (tester) async {
    await drawDocked(tester, Brightness.dark);

    final size = await captureWindow(tester, 'page-notes-docked.dark');

    expect(size, wideWindow);
  });

  testWidgets('Given the notes on the phone in the light theme, '
      'when the screen is captured, '
      "then the capture is the size of a phone's drawing.", (tester) async {
    await drawPhone(tester, Brightness.light);

    final size = await captureWindow(tester, 'page-notes-phone.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the notes on the phone in the dark theme, '
      'when the screen is captured, '
      "then the capture is the size of a phone's drawing.", (tester) async {
    await drawPhone(tester, Brightness.dark);

    final size = await captureWindow(tester, 'page-notes-phone.dark');

    expect(size, phoneDrawing);
  });
}
