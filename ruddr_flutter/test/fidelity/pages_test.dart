import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/system.dart';

/// Draws a state of the decisions page's group 4 in [brightness]: the
/// window as a desktop drawing, Design pages open, on [backend], and the
/// page given the window, its column showing [shows], or [docked] beside
/// the chat, as wide as the panel, with the page's [still] where the
/// WebView goes.
Future<FakePageWeb> drawPage(
  WidgetTester tester,
  Brightness brightness, {
  required FakeBackend backend,
  PageShows shows = const PageList(),
  int still = 1,
  bool docked = false,
}) async {
  final web = FakePageWeb()
    ..still = docked ? pageStill(still, width: 472) : pageStill(still);
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(PagesPage.v2Entry.at.add(const Duration(minutes: 4))),
    overrides: [pageWebProvider.overrideWithValue(web)],
  );
  await readDecisions(tester);
  await showChat(tester, PagesPage.chat.id);
  if (docked) {
    await openPageIn(tester, shows: shows);
  } else {
    await openPageExpanded(tester, shows: shows);
  }
  await decodeStill(tester);
  return web;
}

/// Decodes the page's still, so that the window draws it.
Future<void> decodeStill(WidgetTester tester) async {
  final images = [
    for (final element in find.byType(Image).evaluate())
      ((element.widget as Image).image, element),
  ];
  await tester.runAsync(
    () => Future.wait([
      for (final (image, element) in images) precacheImage(image, element),
    ]),
  );
  await tester.pump();
  await tester.pump(motionLimit);
}

/// The page drawing: v1, no notes yet, your note being written on the Try
/// it rule.
Future<void> drawNoting(WidgetTester tester, Brightness brightness) async {
  final web = await drawPage(
    tester,
    brightness,
    backend: PagesPage.backend(row: PagesPage.page.copyWith(seenVersion: 1)),
  );
  web.shown.tell(
    const PageNoteClick(
      path: PagesPage.rulePath,
      tag: 'li',
      text: PagesPage.ruleText,
      rect: Rect.fromLTWH(156, 138, 600, 22),
      viewport: Size(904, 720),
      address: '#d-card',
      name: 'From the card',
    ),
  );
  await letPageSettle(tester);
  await tester.enterText(
    inPage(find.byType(EditableText)),
    PagesPage.noteWords,
  );
  await tester.pump();
}

/// The pthread drawing: your note's thread, the agent's reply and yours,
/// and v2, which answered it.
Future<void> drawThread(WidgetTester tester, Brightness brightness) => drawPage(
  tester,
  brightness,
  backend: PagesPage.backend(
    row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
    view: PagesPage.v2,
    questions: [PagesPage.p9],
  ),
  shows: const PageNoteShows('n1'),
  still: 2,
);

/// The pround drawing: v2 published since you saw v1, its changes counted,
/// and P9 beside the page.
Future<void> drawRound(WidgetTester tester, Brightness brightness) => drawPage(
  tester,
  brightness,
  backend: PagesPage.backend(
    row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 1),
    view: PagesPage.v2,
    questions: [PagesPage.p9],
  ),
  shows: const PageQuestionShows(DecisionId(9)),
  still: 2,
);

/// The page as its questions wait: v2, seen, with P9 and P10 open on it.
FakeBackend waitingBackend() => PagesPage.backend(
  row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
  view: PagesPage.v2,
  questions: [PagesPage.p10, PagesPage.p9],
);

/// The page's list drawing: v2 given the window, its column listing the
/// questions open on it and your note.
Future<void> drawList(WidgetTester tester, Brightness brightness) =>
    drawPage(tester, brightness, backend: waitingBackend(), still: 2);

/// The page docked beside the chat: v2, laid out at the panel's width
/// (L46).
Future<void> drawDocked(WidgetTester tester, Brightness brightness) => drawPage(
  tester,
  brightness,
  backend: waitingBackend(),
  still: 2,
  docked: true,
);

/// The page docked, its questions and notes as a list over it, from
/// Threads.
Future<void> drawDockedList(WidgetTester tester, Brightness brightness) async {
  await drawDocked(tester, brightness);
  await openThreads(tester);
}

/// Design pages' Pages, listing herdr's pages in the side panel (design
/// page 9, *The chat's pages*): the decisions page and Where things stand,
/// then Brief's Projects page.
Future<void> drawChatPages(WidgetTester tester, Brightness brightness) async {
  final web = FakePageWeb()..still = pageStill(2, width: 472);
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: HerdrPages.backend(),
    frame: FakeFrame(),
    clock: drawingClock(PagesPage.v2Entry.at.add(const Duration(minutes: 4))),
    overrides: [pageWebProvider.overrideWithValue(web)],
  );
  await readDecisions(tester);
  await showChat(tester, PagesPage.chat.id);
  await openPages(tester);
}

/// Where things stand picked from Design pages' Pages: docked, its bar's
/// back arrow to the list.
Future<void> drawPickedPage(WidgetTester tester, Brightness brightness) async {
  await drawChatPages(tester, brightness);
  await tester.tap(find.text('Where things stand · v2 · 2 threads'));
  await letPageSettle(tester);
  await decodeStill(tester);
}

/// The page's card in Design pages' chat on the desktop, with the page's one
/// row in Needs you, as its questions wait.
Future<void> drawCard(WidgetTester tester, Brightness brightness) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: waitingBackend(),
    frame: FakeFrame(),
    clock: drawingClock(PagesPage.v2Entry.at.add(const Duration(minutes: 4))),
    overrides: [pageWebProvider.overrideWithValue(FakePageWeb())],
  );
  await readDecisions(tester);
  await showChat(tester, PagesPage.chat.id);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Home on the phone as the page's questions wait, each in Needs you.
Future<void> drawPhoneHome(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showHome(
    tester,
    waitingBackend(),
    at: PagesPage.v2Entry.at.add(const Duration(minutes: 4)),
  );
  await tester.pump(motionLimit);
  await tester.pump();
}

/// The page's card in Design pages' chat on the phone.
Future<void> drawPhoneCard(WidgetTester tester, Brightness brightness) async {
  await drawPhoneHome(tester, brightness);
  await showChat(tester, PagesPage.chat.id);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Question [id] of the page on its own screen on the phone, as its row in
/// Needs you opens it.
Future<void> drawPhoneQuestion(
  WidgetTester tester,
  Brightness brightness,
  DecisionId id,
) async {
  setSystemBrightness(tester, brightness);
  await showPhoneDecision(
    tester,
    waitingBackend(),
    id,
    at: PagesPage.v2Entry.at.add(const Duration(minutes: 4)),
  );
}

void main() {
  testWidgets('Given the page drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawNoting(tester, Brightness.light);

    final size = await captureWindow(tester, 'page.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the page drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawNoting(tester, Brightness.dark);

    final size = await captureWindow(tester, 'page.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the note's thread drawing in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawThread(tester, Brightness.light);

    final size = await captureWindow(tester, 'pthread.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the note's thread drawing in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawThread(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pthread.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the next version's drawing in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawRound(tester, Brightness.light);

    final size = await captureWindow(tester, 'pround.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the next version's drawing in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawRound(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pround.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the page's list drawing in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawList(tester, Brightness.light);

    final size = await captureWindow(tester, 'plist.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the page's list drawing in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawList(tester, Brightness.dark);

    final size = await captureWindow(tester, 'plist.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the page docked in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDocked(tester, Brightness.light);

    final size = await captureWindow(tester, 'pdock.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the page docked in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDocked(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pdock.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the docked page's list in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDockedList(tester, Brightness.light);

    final size = await captureWindow(tester, 'pdock-list.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the docked page's list in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDockedList(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pdock-list.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given Design pages' pages listed in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawChatPages(tester, Brightness.light);

    final size = await captureWindow(tester, 'chatpages.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given Design pages' pages listed in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawChatPages(tester, Brightness.dark);

    final size = await captureWindow(tester, 'chatpages.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a page picked from the list in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawPickedPage(tester, Brightness.light);

    final size = await captureWindow(tester, 'chatpages-pick.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a page picked from the list in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawPickedPage(tester, Brightness.dark);

    final size = await captureWindow(tester, 'chatpages-pick.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given the page's card and its row in Needs you in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawCard(tester, Brightness.light);

      final size = await captureWindow(tester, 'pcard.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the page's card and its row in Needs you in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawCard(tester, Brightness.dark);

      final size = await captureWindow(tester, 'pcard.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the phone's Home with the page's questions in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawPhoneHome(tester, Brightness.light);

      final size = await captureWindow(tester, 'phone-page-home.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the phone's Home with the page's questions in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawPhoneHome(tester, Brightness.dark);

      final size = await captureWindow(tester, 'phone-page-home.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets("Given the page's card in the phone's chat in the light theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneCard(tester, Brightness.light);

    final size = await captureWindow(tester, 'phone-page-card.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given the page's card in the phone's chat in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneCard(tester, Brightness.dark);

    final size = await captureWindow(tester, 'phone-page-card.dark');

    expect(size, phoneDrawing);
  });

  testWidgets("Given P9 on the phone's screen in the light theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneQuestion(tester, Brightness.light, PagesPage.p9.id);

    final size = await captureWindow(tester, 'phone-page-p9.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given P9 on the phone's screen in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneQuestion(tester, Brightness.dark, PagesPage.p9.id);

    final size = await captureWindow(tester, 'phone-page-p9.dark');

    expect(size, phoneDrawing);
  });

  testWidgets("Given P10 on the phone's screen in the light theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneQuestion(tester, Brightness.light, PagesPage.p10.id);

    final size = await captureWindow(tester, 'phone-page-p10.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given P10 on the phone's screen in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneQuestion(tester, Brightness.dark, PagesPage.p10.id);

    final size = await captureWindow(tester, 'phone-page-p10.dark');

    expect(size, phoneDrawing);
  });
}
