import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';

import '../shell/page_pane_test.dart' show pageWords;
import '../shell/question_note_test.dart' show decisionsViewRowClicked;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/decisions_view.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../shell/up_one_level_test.dart' show pressEscape;

/// Where the page's rules are in its window given the window, the sheet
/// starting 98 in, as its still draws them: the first, and the third, the
/// Try it rule, which your note n1 and P9 are on.
const firstRule = Rect.fromLTWH(98, 86, 592, 22);
const thirdRule = Rect.fromLTWH(98, 138, 592, 22);

/// Draws a state of the decisions page's group 4 in [brightness]: the
/// window as a desktop drawing, or as big as [window], Design pages open,
/// on [backend], and the page given the window, beside its margin showing
/// [shows], or [docked] beside the chat, as wide as the panel, with the
/// page's [still] where the WebView goes, [stillWidth] wide, or as wide as
/// the page is laid out; its [threads] beside it in the margin, as Threads
/// stands them, or not. The page tells its notes' elements and its
/// questions' are at [notePlaces] and [questionPlaces].
Future<FakePageWeb> drawPage(
  WidgetTester tester,
  Brightness brightness, {
  required FakeBackend backend,
  PageShows shows = const PageList(),
  bool threads = false,
  int still = 1,
  bool docked = false,
  Size window = desktopDrawing,
  int? stillWidth,
  Map<String, Rect> notePlaces = const {},
  Map<String, Rect> questionPlaces = const {},
}) async {
  final web = FakePageWeb()
    ..still = pageStill(still, width: stillWidth ?? (docked ? 472 : 904))
    ..notePlaces.addAll(notePlaces)
    ..questionPlaces.addAll(questionPlaces);
  tester.view
    ..physicalSize = window
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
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
  if (threads) await openThreads(tester);
  await decodeStill(tester);
  return web;
}

/// Decodes the page's still, so that the window draws it: every picture in the
/// window, or those [within] what it finds.
Future<void> decodeStill(WidgetTester tester, {Finder? within}) async {
  final pictures = find.byType(Image);
  final images = [
    for (final element
        in (within == null
                ? pictures
                : find.descendant(of: within, matching: pictures))
            .evaluate())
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
/// it rule, a card in the margin level with it (design page 9, *A new
/// note*).
Future<void> drawNoting(WidgetTester tester, Brightness brightness) async {
  final web = await drawPage(
    tester,
    brightness,
    backend: PagesPage.backend(row: PagesPage.page.copyWith(seenVersion: 1)),
  );
  web.shown.tell(
    PageNoteClick(
      path: PagesPage.rulePath,
      tag: 'li',
      text: PagesPage.ruleText,
      rect: thirdRule,
      viewport: web.shown.sizes.last,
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

/// The pthread drawing: your note's card focused, its thread whole, the
/// agent's reply and yours, and v2, which answered it, beside P9's card on
/// the same rule, with the line to the rule.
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
  notePlaces: {'n1': thirdRule},
  questionPlaces: {'9': thirdRule},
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

/// A new note on a question's element: v2 given the window as its
/// questions wait, the Decisions view row of P10's built list clicked to
/// note at its Try it state, and your words written in the new note's card,
/// the page's, as a note on any element is (the owner, 2026-11-25).
Future<void> drawQuestionNoting(
  WidgetTester tester,
  Brightness brightness,
) async {
  final web = await drawPage(
    tester,
    brightness,
    backend: PagesPage.backend(
      row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
      view: PagesPage.v2,
      questions: [PagesPage.p10, PagesPage.p9],
      // It takes your note at the drawing's time.
      clock: drawingClock(PagesPage.v2Entry.at.add(const Duration(minutes: 4))),
    ),
    still: 2,
  );
  web.shown
    ..tell(const PageAt(address: '#d-tryit', name: 'Try it'))
    ..tell(decisionsViewRowClicked);
  await letPageSettle(tester);
  await tester.enterText(pageWords, 'What opens when clicking here?');
  await tester.pump();
}

/// [drawQuestionNoting]'s note sent: its own thread in the margin, on the
/// row, P10's thread not gaining it.
Future<void> drawQuestionNote(
  WidgetTester tester,
  Brightness brightness,
) async {
  await drawQuestionNoting(tester, brightness);
  await tester.tap(inPage(find.bySemanticsLabel('Send')));
  await letPageSettle(tester);
}

/// The page's list drawing: v2 given the window, its threads beside it,
/// its margin holding P9's card at the rule it's on and P10's at its top,
/// its element at another state; your note, answered, folded under
/// Resolved at its foot.
Future<void> drawList(WidgetTester tester, Brightness brightness) => drawPage(
  tester,
  brightness,
  backend: waitingBackend(),
  still: 2,
  threads: true,
  notePlaces: {'n1': thirdRule},
  questionPlaces: {'9': thirdRule},
);

/// v1 seen, P9 open on it, and your two notes, both open: n1, which its
/// agent replied to once, and n4, newer, with no reply.
FakeBackend twoNotesBackend() => PagesPage.backend(
  row: PagesPage.page.copyWith(seenVersion: 1),
  view: PagesPage.v1TwoNotes,
  questions: [PagesPage.p9],
);

/// The margin at rest (design page 9, *At rest*; A78): v1 given the
/// window, its threads beside it, every card folded to its line, n4's
/// level with the first rule, then P9's and n1's, pushed down from the Try
/// it rule.
Future<void> drawMargin(WidgetTester tester, Brightness brightness) => drawPage(
  tester,
  brightness,
  backend: twoNotesBackend(),
  threads: true,
  notePlaces: {'n4': firstRule, 'n1': thirdRule},
  questionPlaces: {'9': thirdRule},
);

/// A thread focused in the margin (design page 9, *A thread focused*): n1's
/// card whole, with the line to the Try it rule, and n4's folded.
Future<void> drawFocus(WidgetTester tester, Brightness brightness) async {
  await drawMargin(tester, brightness);
  await tester.tap(find.bySemanticsLabel(RegExp('^Your note on Try it opens')));
  await letPageSettle(tester);
}

/// The margin's page with its threads put away again with Threads, given
/// the window: the page takes the window's width (A78).
Future<void> drawMarginAway(WidgetTester tester, Brightness brightness) async {
  await drawMargin(tester, brightness);
  await openThreads(tester);
}

/// v1 seen, P9 open on it, and your two notes, both open, each with its
/// agent's reply, [unread] naming those you haven't read.
FakeBackend repliedBackend(Set<String> unread) => PagesPage.backend(
  row: PagesPage.page.copyWith(seenVersion: 1),
  view: AgentPageView(
    page: PagesPage.id,
    version: 1,
    file: PagesPage.file,
    thread: [...PagesPage.v1TwoNotes.thread, PagesPage.n4Reply],
    unread: unread,
  ),
  questions: [PagesPage.p9],
);

/// The margin at rest with replies you haven't read (design page 9, *At
/// rest*, How it behaves 2): its threads beside it, n4's card and n1's
/// folded, the dot before each one's replies.
Future<void> drawUnread(WidgetTester tester, Brightness brightness) => drawPage(
  tester,
  brightness,
  backend: repliedBackend({'n1', 'n4'}),
  threads: true,
  notePlaces: {'n4': firstRule, 'n1': thirdRule},
  questionPlaces: {'9': thirdRule},
);

/// The page docked, its threads from Threads with n1's reply one you
/// haven't read (design page 9, *Its threads*; L57, A78, L95): in the
/// drawing's window, the panel docked as it stood, the page laid out at
/// what the margin leaves it, and the margin beside it: n4, then P9 and
/// n1, the dot before n1's replies.
Future<void> drawUnreadList(WidgetTester tester, Brightness brightness) async {
  await drawPage(
    tester,
    brightness,
    backend: repliedBackend({'n1'}),
    docked: true,
    stillWidth: besideMargin,
    notePlaces: {'n4': marginRule(0), 'n1': marginRule(2)},
    questionPlaces: {'9': marginRule(2)},
  );
  await openThreads(tester);
}

/// The page docked beside the chat: v2, laid out at the panel's width
/// (L46), its bar its title alone and Threads its icon and count (design
/// page 9, *The page*).
Future<void> drawDocked(WidgetTester tester, Brightness brightness) => drawPage(
  tester,
  brightness,
  backend: waitingBackend(),
  still: 2,
  docked: true,
);

/// The page docked, its questions and threads from Threads (design page
/// 9, *Its threads*; L57, A78, L95): in the drawing's window, the panel
/// docked as it stood, the page laid out at what the margin leaves it, and
/// the margin beside it, P9's card in it at its rule, as given the window,
/// P10's at its top, and Resolved at its foot.
Future<void> drawDockedList(WidgetTester tester, Brightness brightness) async {
  await drawPage(
    tester,
    brightness,
    backend: waitingBackend(),
    still: 2,
    docked: true,
    stillWidth: besideMargin,
    notePlaces: {'n1': marginRule(2)},
    questionPlaces: {'9': marginRule(2)},
  );
  await openThreads(tester);
}

/// n4's card in the margin.
Finder get n4InMargin => inPage(
  find.bySemanticsLabel(RegExp('^Your note on A decision opens from its')),
);

/// A thread docked (design page 9, *A thread focused*; L57): v1, your two
/// notes each with its agent's reply, n4's card clicked in the margin
/// Threads brings, in the drawing's window, the panel docked as it stood
/// (L95): n4's card whole in the margin, level with its rule, the light
/// line to it.
Future<void> drawDockedThread(
  WidgetTester tester,
  Brightness brightness,
) async {
  await drawPage(
    tester,
    brightness,
    backend: repliedBackend(const {}),
    docked: true,
    stillWidth: besideMargin,
    notePlaces: {'n4': marginRule(0), 'n1': marginRule(2)},
    questionPlaces: {'9': marginRule(2)},
  );
  await openThreads(tester);
  await tester.tap(n4InMargin);
  await letPageSettle(tester);
}

/// A new note docked (design page 9, *A new note*; L57): v1, the Try it
/// rule Ctrl+clicked in the drawing's window, the panel docked as it stood
/// (L95), your words written in its card in the margin, level with the
/// rule. The page tells where the ringed rule is once laid out anew, as its
/// script does.
Future<void> drawDockedNote(WidgetTester tester, Brightness brightness) async {
  final web = await drawPage(
    tester,
    brightness,
    backend: PagesPage.backend(row: PagesPage.page.copyWith(seenVersion: 1)),
    docked: true,
    stillWidth: besideMargin,
  );
  web.shown.tell(
    PageNoteClick(
      path: PagesPage.rulePath,
      tag: 'li',
      text: PagesPage.ruleText,
      rect: marginRule(2),
      viewport: web.shown.sizes.last,
      address: '#d-card',
      name: 'From the card',
    ),
  );
  await letPageSettle(tester);
  web.shown.tell(PageRect(rect: marginRule(2), viewport: web.shown.sizes.last));
  await letPageSettle(tester);
  await tester.enterText(pageWords, PagesPage.noteWords);
  await tester.pump();
}

/// How wide the docked page's still is drawn beside its margin, where the
/// drawn panel leaves the page its least (L95).
final besideMargin = SideWidths.pageLeast.toInt();

/// Where the docked page's rule [index], from 0, is in its window beside
/// its margin, as its still, [besideMargin] wide, draws it.
Rect marginRule(int index) =>
    Rect.fromLTWH(24, 86.0 + 26 * index, SideWidths.pageLeast - 48, 16);

/// The page docked in a full-HD window (L57, L95): v2, your answered note
/// and P9 on its Try it rule, the panel docked as it stood, the page laid
/// out at what the margin leaves it, and the margin beside it from
/// Threads: P9's card in it at its rule, P10's at its top, and Resolved at
/// its foot (A78).
Future<void> drawWideList(WidgetTester tester, Brightness brightness) async {
  final web = await drawPage(
    tester,
    brightness,
    backend: waitingBackend(),
    still: 2,
    docked: true,
    window: wideWindow,
    stillWidth: besideMargin,
  );
  web.shown
    ..notePlaces['n1'] = marginRule(2)
    ..questionPlaces['9'] = marginRule(2)
    ..tellPlaces();
  await openThreads(tester);
}

/// A thread docked in a full-HD window (L57, L95): v1, your two notes each
/// with its agent's reply, n4's card clicked, whole in the margin beside
/// the page, level with the page's first rule, the light line to it, then
/// P9's and n1's folded, pushed down from the Try it rule.
Future<void> drawWideThread(WidgetTester tester, Brightness brightness) async {
  final web = await drawPage(
    tester,
    brightness,
    backend: repliedBackend(const {}),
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
  await tester.tap(n4InMargin);
  await letPageSettle(tester);
}

/// A new note docked in a full-HD window (L57, L95): v1, the Try it rule
/// Ctrl+clicked, the margin beside the page, your words written in the new
/// note's card, level with the rule. The page tells where the ringed rule
/// is once laid out anew, as its script does.
Future<void> drawWideNote(WidgetTester tester, Brightness brightness) async {
  final web = await drawPage(
    tester,
    brightness,
    backend: PagesPage.backend(row: PagesPage.page.copyWith(seenVersion: 1)),
    docked: true,
    window: wideWindow,
    stillWidth: besideMargin,
  );
  web.shown.tell(
    PageNoteClick(
      path: PagesPage.rulePath,
      tag: 'li',
      text: PagesPage.ruleText,
      rect: marginRule(2),
      viewport: web.shown.sizes.last,
      address: '#d-card',
      name: 'From the card',
    ),
  );
  await letPageSettle(tester);
  web.shown.tell(PageRect(rect: marginRule(2), viewport: web.shown.sizes.last));
  await letPageSettle(tester);
  await tester.enterText(pageWords, PagesPage.noteWords);
  await tester.pump();
}

/// Design pages' Pages, listing kestrel's pages in the side panel (design
/// page 9, *The chat's pages*): the decisions page and Where things stand,
/// then Brief's Projects page.
Future<void> drawChatPages(WidgetTester tester, Brightness brightness) async {
  final web = FakePageWeb()..still = pageStill(2, width: 472);
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: KestrelPages.backend(),
    frame: FakeFrame(),
    clock: drawingClock(PagesPage.v2Entry.at.add(const Duration(minutes: 4))),
    overrides: [pageWebProvider.overrideWithValue(web)],
  );
  await readDecisions(tester);
  await showChat(tester, PagesPage.chat.id);
  await openPages(tester);
}

/// A Claude artifact opened from its line in Design pages (L52): docked
/// beside the chat, or given the window once [expanded], its bar its title
/// and its host with Open in your browser, over the site's page, a still
/// as wide as the panel rests.
Future<void> drawWeb(
  WidgetTester tester,
  Brightness brightness, {
  bool expanded = false,
}) async {
  final web = siteWeb()
    ..siteStill = siteStill(
      width: expanded ? desktopDrawing.width.round() : 472,
    );
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: artifactBackend(),
    frame: FakeFrame(),
    clock: drawingClock(PagesPage.v2Entry.at.add(const Duration(minutes: 4))),
    overrides: [pageWebProvider.overrideWithValue(web)],
  );
  await readDecisions(tester);
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(artifactLine);
  await letPageSettle(tester);
  if (expanded) {
    await tester.tap(find.bySemanticsLabel('Expand'));
    await letPageSettle(tester);
  }
  await decodeStill(tester);
}

/// Where things stand picked from Design pages' Pages: docked, its bar the
/// panel's head (live.md, *Round 2: the head beside the page*).
Future<void> drawPickedPage(WidgetTester tester, Brightness brightness) async {
  await drawChatPages(tester, brightness);
  await tester.tap(
    find.text('Where things stand · v2 · 2 threads wait on Design pages'),
  );
  await letPageSettle(tester);
  await decodeStill(tester);
}

/// The decisions page opened from P9's row in kestrel's Decisions view
/// (L62): docked beside the view, P9's card in its margin; or, once [back]
/// has gone up past the margin and the page by Escape (A79), Design pages'
/// list in its place, the panel's head naming Design pages.
Future<void> drawProjectPage(
  WidgetTester tester,
  Brightness brightness, {
  bool back = false,
}) async {
  final web = FakePageWeb()..still = pageStill(2, width: 472);
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: KestrelPages.backend(),
    frame: FakeFrame(),
    clock: drawingClock(PagesPage.v2Entry.at.add(const Duration(minutes: 4))),
    overrides: [pageWebProvider.overrideWithValue(web)],
  );
  await readDecisions(tester);
  await showProject(tester, Projects.kestrel.id, page: ProjectPage.decisions);
  await tester.tap(inView(find.text(PagesPage.p9Question)));
  await letPageSettle(tester);
  if (back) {
    await pressEscape(tester);
    await pressEscape(tester);
    await pressEscape(tester);
  }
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

/// Question [id] of the page on the phone, as its row in Needs you opens it:
/// whole in the page's sheet (A628).
Future<void> drawPhoneQuestion(
  WidgetTester tester,
  Brightness brightness,
  DecisionId id,
) async {
  final web = FakePageWeb()
    ..still = pageStill(
      2,
      width: phoneDrawing.width.round(),
      height: phoneDrawing.height.round(),
    )
    ..questionPlaces.addAll({'${id.value}': phoneRule(2)});
  setSystemBrightness(tester, brightness);
  await showPhoneDecision(
    tester,
    waitingBackend(),
    id,
    at: PagesPage.v2Entry.at.add(const Duration(minutes: 4)),
    overrides: [pageWebProvider.overrideWithValue(web)],
  );
  await letPageSettle(tester);
  await decodeStill(tester);
}

/// Draws the decisions page on the phone in [brightness] (design page 9
/// v3, *Phone*; L56): Design pages open on [backend], and the page full
/// screen from its card, its [still] laid out at the phone's width where
/// the web view goes. The page tells its notes' elements and its
/// questions' are at [notePlaces] and [questionPlaces].
Future<FakePageWeb> drawPhonePage(
  WidgetTester tester,
  Brightness brightness, {
  required FakeBackend backend,
  int still = 1,
  Map<String, Rect> notePlaces = const {},
  Map<String, Rect> questionPlaces = const {},
}) async {
  final web = FakePageWeb()
    ..still = pageStill(
      still,
      width: phoneDrawing.width.round(),
      height: phoneDrawing.height.round(),
    )
    ..notePlaces.addAll(notePlaces)
    ..questionPlaces.addAll(questionPlaces);
  setSystemBrightness(tester, brightness);
  await startPhoneWithPage(tester, backend, web);
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await decodeStill(tester);
  return web;
}

/// Where the page's rule [index], from 0, is in its window on the phone, as
/// its still, as wide as the phone, draws it.
Rect phoneRule(int index) => Rect.fromLTWH(24, 86.0 + 26 * index, 326, 16);

/// Puts away the sheet Open page brought up at P9, the question waiting
/// on you (A67c), as Android's Back does twice, the question going back to
/// the sheet's list first (A78; ← leaves the page since L115), and waits
/// out what that moves: the page bare, as v3 draws it.
Future<void> putThreadsAway(WidgetTester tester) async {
  for (var back = 0; back < 2; back++) {
    await tester.binding.handlePopRoute();
    await letPageSettle(tester);
  }
}

/// The page on the phone (v3's *The page*): v1, P9 and your two notes open
/// on it, its bar's Threads counting the three.
Future<void> drawPhoneOpen(WidgetTester tester, Brightness brightness) async {
  await drawPhonePage(tester, brightness, backend: repliedBackend(const {}));
  await putThreadsAway(tester);
}

/// Its threads on the phone (v3's *Its threads*): v1, your two notes each
/// with its agent's reply, from Threads in the sheet over the page's lower
/// half: P9, then n4 and n1 in page order, n1's reply one you haven't read.
Future<void> drawPhoneList(WidgetTester tester, Brightness brightness) async {
  await drawPhonePage(
    tester,
    brightness,
    backend: repliedBackend(const {'n1'}),
    notePlaces: {'n4': phoneRule(0), 'n1': phoneRule(2)},
    questionPlaces: {'9': phoneRule(2)},
  );
  await putThreadsAway(tester);
  await openThreads(tester);
}

/// A thread on the phone (v3's *A thread*): n4 picked from Threads, its
/// thread whole in the sheet, its agent's reply in it, and the light line
/// from the sheet to its rule above it.
Future<void> drawPhoneThread(WidgetTester tester, Brightness brightness) async {
  await drawPhoneList(tester, brightness);
  await tester.tap(
    inPage(find.text('On “${PagesPage.n4.text}” · From the card')),
  );
  await letPageSettle(tester);
}

/// A new note on the phone (v3's *A new note*): v1, its Try it rule
/// long-pressed, the sheet up on a new note on it, your words written.
Future<void> drawPhoneNote(WidgetTester tester, Brightness brightness) async {
  final web = await drawPhonePage(
    tester,
    brightness,
    backend: PagesPage.backend(row: PagesPage.page.copyWith(seenVersion: 1)),
  );
  web.shown.tell(
    PageNoteClick(
      path: PagesPage.rulePath,
      tag: 'li',
      text: PagesPage.ruleText,
      rect: phoneRule(2),
      viewport: web.shown.sizes.last,
      address: '#d-card',
      name: 'From the card',
    ),
  );
  await letPageSettle(tester);
  await tester.enterText(pageWords, PagesPage.noteWords);
  // The sheet grows to hold the words.
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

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

  testWidgets("Given the new note on P10's element drawing in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawQuestionNoting(tester, Brightness.light);

    final size = await captureWindow(tester, 'pquestion-noting.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the new note on P10's element drawing in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawQuestionNoting(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pquestion-noting.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given your note on P10's element, in its own thread, drawing in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawQuestionNote(tester, Brightness.light);

      final size = await captureWindow(tester, 'pquestion-note.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your note on P10's element, in its own thread, drawing in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawQuestionNote(tester, Brightness.dark);

      final size = await captureWindow(tester, 'pquestion-note.dark');

      expect(size, desktopDrawing);
    },
  );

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

  testWidgets('Given the margin at rest in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawMargin(tester, Brightness.light);

    final size = await captureWindow(tester, 'pmargin.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the margin at rest in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawMargin(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pmargin.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a thread focused in the margin in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawFocus(tester, Brightness.light);

    final size = await captureWindow(tester, 'pfocus.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a thread focused in the margin in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawFocus(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pfocus.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given the margin's page with its threads put away in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawMarginAway(tester, Brightness.light);

      final size = await captureWindow(tester, 'pmargin-away.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the margin's page with its threads put away in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawMarginAway(tester, Brightness.dark);

      final size = await captureWindow(tester, 'pmargin-away.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the margin with replies you haven't read in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawUnread(tester, Brightness.light);

      final size = await captureWindow(tester, 'punread.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the margin with replies you haven't read in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawUnread(tester, Brightness.dark);

      final size = await captureWindow(tester, 'punread.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the docked page's list with a reply you haven't read in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawUnreadList(tester, Brightness.light);

      final size = await captureWindow(tester, 'punread-list.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the docked page's list with a reply you haven't read in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawUnreadList(tester, Brightness.dark);

      final size = await captureWindow(tester, 'punread-list.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given a Claude artifact docked in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawWeb(tester, Brightness.light);

    final size = await captureWindow(tester, 'pweb.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a Claude artifact docked in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawWeb(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pweb.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a Claude artifact given the window in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawWeb(tester, Brightness.light, expanded: true);

    final size = await captureWindow(tester, 'pweb-window.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a Claude artifact given the window in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawWeb(tester, Brightness.dark, expanded: true);

    final size = await captureWindow(tester, 'pweb-window.dark');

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

  testWidgets("Given a docked page's thread in the margin in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDockedThread(tester, Brightness.light);

    final size = await captureWindow(tester, 'pdock-thread.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given a docked page's thread in the margin in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDockedThread(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pdock-thread.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a new note docked in the margin in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDockedNote(tester, Brightness.light);

    final size = await captureWindow(tester, 'pdock-note.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a new note docked in the margin in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDockedNote(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pdock-note.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the docked page's list in a full-HD window in the light "
      'theme, '
      'when the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    await drawWideList(tester, Brightness.light);

    final size = await captureWindow(tester, 'pwide-list.light');

    expect(size, wideWindow);
  });

  testWidgets("Given the docked page's list in a full-HD window in the dark "
      'theme, '
      'when the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    await drawWideList(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pwide-list.dark');

    expect(size, wideWindow);
  });

  testWidgets("Given a docked page's thread in a full-HD window in the light "
      'theme, '
      'when the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    await drawWideThread(tester, Brightness.light);

    final size = await captureWindow(tester, 'pwide-thread.light');

    expect(size, wideWindow);
  });

  testWidgets("Given a docked page's thread in a full-HD window in the dark "
      'theme, '
      'when the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    await drawWideThread(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pwide-thread.dark');

    expect(size, wideWindow);
  });

  testWidgets('Given a new note docked in a full-HD window in the light '
      'theme, '
      'when the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    await drawWideNote(tester, Brightness.light);

    final size = await captureWindow(tester, 'pwide-note.light');

    expect(size, wideWindow);
  });

  testWidgets('Given a new note docked in a full-HD window in the dark '
      'theme, '
      'when the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    await drawWideNote(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pwide-note.dark');

    expect(size, wideWindow);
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
    "Given the decisions page opened from kestrel's Decisions view in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawProjectPage(tester, Brightness.light);

      final size = await captureWindow(tester, 'pproject.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the decisions page opened from kestrel's Decisions view in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawProjectPage(tester, Brightness.dark);

      final size = await captureWindow(tester, 'pproject.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages' list, gone back to from the decisions page in kestrel's Decisions view, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawProjectPage(tester, Brightness.light, back: true);

      final size = await captureWindow(tester, 'pproject-list.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages' list, gone back to from the decisions page in kestrel's Decisions view, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawProjectPage(tester, Brightness.dark, back: true);

      final size = await captureWindow(tester, 'pproject-list.dark');

      expect(size, desktopDrawing);
    },
  );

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

  testWidgets("Given P9 on its page on the phone in the light theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneQuestion(tester, Brightness.light, PagesPage.p9.id);

    final size = await captureWindow(tester, 'phone-page-p9.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given P9 on its page on the phone in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneQuestion(tester, Brightness.dark, PagesPage.p9.id);

    final size = await captureWindow(tester, 'phone-page-p9.dark');

    expect(size, phoneDrawing);
  });

  testWidgets("Given P10 on its page on the phone in the light theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneQuestion(tester, Brightness.light, PagesPage.p10.id);

    final size = await captureWindow(tester, 'phone-page-p10.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given P10 on its page on the phone in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneQuestion(tester, Brightness.dark, PagesPage.p10.id);

    final size = await captureWindow(tester, 'phone-page-p10.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the page full screen on the phone in the light theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneOpen(tester, Brightness.light);

    final size = await captureWindow(tester, 'pphone-page.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the page full screen on the phone in the dark theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneOpen(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pphone-page.dark');

    expect(size, phoneDrawing);
  });

  testWidgets("Given the page's threads in its sheet on the phone in the "
      'light theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneList(tester, Brightness.light);

    final size = await captureWindow(tester, 'pphone-list.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given the page's threads in its sheet on the phone in the "
      'dark theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneList(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pphone-list.dark');

    expect(size, phoneDrawing);
  });

  testWidgets("Given a page's thread in its sheet on the phone in the light "
      'theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneThread(tester, Brightness.light);

    final size = await captureWindow(tester, 'pphone-thread.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given a page's thread in its sheet on the phone in the dark "
      'theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneThread(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pphone-thread.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given a new note in the sheet on the phone in the light '
      'theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneNote(tester, Brightness.light);

    final size = await captureWindow(tester, 'pphone-note.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given a new note in the sheet on the phone in the dark '
      'theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneNote(tester, Brightness.dark);

    final size = await captureWindow(tester, 'pphone-note.dark');

    expect(size, phoneDrawing);
  });
}
