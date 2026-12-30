import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show MessageBox;
import 'package:ruddr_flutter/src/shell/margin.dart' show YourNote;
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;
import 'package:ruddr_flutter/src/shell/page_card.dart' show PageLineView;
import 'package:ruddr_flutter/src/shell/page_web.dart' show PageNoteClick;

import '../support/app.dart';
import '../support/begun_rows.dart' show bringHere;
import '../support/decision_panel.dart' show inThread;
import '../support/images.dart';
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_asks.dart' show HarborAsk;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/sent_notes.dart' show boxIn;
import 'page_answers_test.dart' show actionOf, editBox, openP9;
import 'page_margin_test.dart' show n4Card, newNoteCard, webWith;
import 'page_notes_test.dart' show restOn, wordsIn, sendNotes;
import 'page_pane_test.dart' show pageSend, pageWords, ruleClicked, threadOn;
import 'review_notes_test.dart' show ctrlClick, line42;

// A page's notes take images, as a chat's thread does (S191; AGENTS.md,
// Code: one way a message is written): the reply's box, the new note's and
// a waiting note's edit box take them, pasted or attached; each note's
// thread draws them under its words, as your bubble does; and the server
// keeps them with the page's chat's, which types each one's path into its
// agent after the note's line (S84).

/// A screenshot of Search's empty state.
final screen = searchScreen();

/// The id the server keeps [screen] by as n5 carried it, with Design
/// pages' images.
const screenId = '20261106T131300.000Z-search-today.png';

/// n5's words, before its screenshot's marker.
const n5Words = 'And when, as here:';

/// Your write in n4, n5, waiting, carrying [screen], its marker after its
/// words, [n5Words].
final n5WithScreen = PageEntry(
  kind: PageEntryKind.write,
  at: PagesPage.n4More.at,
  id: 'n5',
  note: 'n4',
  words: '$n5Words [image 1]',
  images: const [screenId],
);

/// n5 as [screen] alone, with no words.
final n5OfScreen = PageEntry(
  kind: PageEntryKind.write,
  at: PagesPage.n4More.at,
  id: 'n5',
  note: 'n4',
  words: '[image 1]',
  images: const [screenId],
);

/// The id the server keeps [screen] by as you pasted it at 14:32.
const pastedId = '20261106T143200.000Z-pasted-1432.png';

/// n5 as [screen] alone, pasted at 14:32.
final n5Pasted = PageEntry(
  kind: PageEntryKind.write,
  at: PagesPage.n4More.at,
  id: 'n5',
  note: 'n4',
  words: '[image 1]',
  images: const [pastedId],
);

/// Your note's words on P9's question from the page, before its
/// screenshot's marker.
const p9Words = 'Like this?';

/// P9's view with your note on its question from the page, n2, waiting,
/// carrying [screen], its marker after its words, [p9Words].
final p9ViewWithScreen = PagesPage.p9View.copyWith(
  thread: [
    ...PagesPage.p9View.thread,
    DecisionEntry(
      kind: DecisionEntryKind.note,
      at: DateTime(2026, 11, 6, 14, 24),
      id: 'n2',
      pin: 'q',
      version: 1,
      path: PagesPage.rulePath,
      element: PagesPage.ruleText,
      address: '#d-card',
      pageVersion: 1,
      text: '$p9Words [image 1]',
      images: const [screenId],
    ),
  ],
);

/// The decisions page going together, P9 open on it with
/// [p9ViewWithScreen]'s note waiting, the server keeping [screen] with
/// Design pages' images.
FakeBackend p9NotedWithScreen() => PagesPage.backend(
  row: PagesPage.together,
  view: PagesPage.v1Talked,
  questions: [PagesPage.p9],
  images: {(PagesPage.chat.id, screenId): screen},
)..tellView(PagesPage.p9.id, p9ViewWithScreen);

/// v2 seen, its note answered, P9 open on it.
FakeBackend answeredOnV2() => PagesPage.backend(
  row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
  view: PagesPage.v2,
  questions: [PagesPage.p9],
);

/// The page telling the window you clicked v2's Try it rule, P9's element,
/// to note it, at the card's state.
const p9RuleClicked = PageNoteClick(
  path: '#rule-tryit',
  tag: 'li',
  text:
      "Try it opens over the window, in an overlay with the option's own "
      'build (P9).',
  rect: Rect.fromLTWH(160, 300, 600, 22),
  viewport: Size(904, 720),
  address: '#d-card',
  name: 'From the card',
);

/// The decisions page going together, n4 and [n5], which carries [screen],
/// waiting, P9 open on it, the server keeping [screen] with Design pages'
/// images.
FakeBackend n5WaitingWithScreen({PageEntry? n5}) => PagesPage.backend(
  row: PagesPage.together,
  view: AgentPageView(
    page: PagesPage.id,
    version: 1,
    file: PagesPage.file,
    thread: [
      PagesPage.note,
      PagesPage.reply,
      PagesPage.addIt,
      PagesPage.n4,
      n5 ?? n5WithScreen,
    ],
  ),
  questions: [PagesPage.p9],
  images: {
    (PagesPage.chat.id, screenId): screen,
    (PagesPage.chat.id, pastedId): screen,
  },
);

/// Your words in a note's thread reading [words], in your bubble, past the
/// line its card's head quotes them in.
Finder yourWords(String words) => find.descendant(
  of: find.byType(YourNote),
  matching: find.textContaining(words),
);

/// Your [words], written in the page's note field, with the clipboard's
/// image pasted after them by Ctrl+V, sent with its Send, and what that
/// moves waited out.
Future<void> sendWithPasted(WidgetTester tester, String words) async {
  await tester.enterText(pageWords, words);
  await tester.pump();
  await pasteWithCtrlV(tester);
  await tester.tap(pageSend);
  await letPageSettle(tester);
}

/// Shows n4 given the window over [backend], in a desktop window, whose
/// keyboard's Enter keeps an edit, resting on the words [n5Words] so that
/// their Edit shows.
Future<void> showN4(WidgetTester tester, FakeBackend backend) async {
  await startWithPage(tester, backend, webWith(), frame: FakeFrame());
  await openPageExpanded(tester, shows: const PageNoteShows('n4'));
  await restOn(tester, wordsIn(n5Words));
}

/// The Edit beside n5's words, [n5Words].
Finder get n5Edit => actionOf(wordsIn(n5Words), 'Edit');

/// The same screenshot in the dark theme, n1's second image.
final darkScreen = searchScreen(dark: true);

/// The id the server keeps [darkScreen] by, with Design pages' images.
const darkScreenId = '20261106T131400.000Z-search-dark.png';

/// Your note on the rule, n1, carrying [screen] and [darkScreen], their
/// markers after its words.
final noteWithScreens = PageEntry(
  kind: PageEntryKind.note,
  at: PagesPage.note.at,
  id: 'n1',
  note: 'n1',
  words: 'Like these: [image 1] [image 2]',
  images: const [screenId, darkScreenId],
  version: 1,
  path: PagesPage.rulePath,
  text: PagesPage.ruleText,
  address: '#d-card',
);

/// The page's line in Design pages for [entry], yours on the rule.
PageLine lineOf(PageEntry entry) => PageLine(
  id: 'page:1:${entry.id}:0',
  at: entry.at,
  page: PagesPage.id,
  entry: entry,
);

/// The decisions page as you saw v1, its card in Design pages with [line]
/// after it, the server keeping [screen] and [darkScreen] with Design
/// pages' images.
FakeBackend withLine(PageLine line) => PagesPage.backend(
  row: PagesPage.page.copyWith(seenVersion: 1),
  view: PagesPage.v1,
  lines: [line],
  images: {
    (PagesPage.chat.id, screenId): screen,
    (PagesPage.chat.id, darkScreenId): darkScreen,
  },
);

/// The chat's line for your words on the page, which [line] says.
Finder lineSaying(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(PageLineView));

void main() {
  readsSemantics();

  group(
    "Given the answered note's thread open on v2, a screenshot on the clipboard,",
    () {
      late FakeBackend backend;

      setUp(() => backend = answeredOnV2());

      Future<void> show(WidgetTester tester) async {
        await startWithPage(
          tester,
          backend,
          FakePageWeb(),
          overrides: [GivenImages(clipboard: screen).override],
        );
        await openPageIn(tester, shows: const PageNoteShows('n1'));
      }

      testWidgets(
        'when Like this is written in its field, the screenshot pasted with Ctrl+V and Send clicked, '
        "then the note's thread shows your words, and the screenshot under them, numbered as their marker.",
        (tester) async {
          await show(tester);

          await sendWithPasted(tester, 'Like this');

          expect(
            (
              words: find
                  .descendant(
                    of: threadOn(PagesPage.ruleText),
                    matching: yourWords('Like this'),
                  )
                  .evaluate()
                  .length,
              screen: imageOf(
                screen,
                within: threadOn(PagesPage.ruleText),
              ).evaluate().length,
            ),
            (words: 1, screen: 1),
          );
          expect(numbersOnShots(tester, threadOn(PagesPage.ruleText)), [1]);
        },
      );

      testWidgets(
        'when Like this is written in its field, the screenshot pasted with Ctrl+V and Send clicked, '
        "then the server keeps the screenshot with Design pages' images, by its name, and your write in n1 names it after your words, the space after it kept.",
        (tester) async {
          await show(tester);

          await sendWithPasted(tester, 'Like this');

          expect(backend.sentImages, [
            (
              PagesPage.chat.id,
              YourImage(name: 'pasted-1424.png', bytes: screen),
            ),
          ]);
          final (_, entry) = backend.pageNotes.single;
          expect(
            (entry.kind, entry.note, entry.words, entry.images.length),
            (PageEntryKind.write, 'n1', 'Like this [image 1] ', 1),
          );
        },
      );
    },
  );

  group('Given the composer open on the rule, a screenshot on the clipboard,', () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = PagesPage.backend();
      web = FakePageWeb();
    });

    Future<void> compose(WidgetTester tester) async {
      await startWithPage(
        tester,
        backend,
        web,
        overrides: [GivenImages(clipboard: screen).override],
      );
      await openPageIn(tester);
      web.shown.tell(ruleClicked());
      await letPageSettle(tester);
    }

    testWidgets(
      'when Too hard? is written, the screenshot pasted with Ctrl+V and Send clicked, '
      "then the new note's thread shows your words, and the screenshot under them.",
      (tester) async {
        await compose(tester);

        await sendWithPasted(tester, 'Too hard?');

        expect(
          (
            words: find
                .descendant(
                  of: threadOn(PagesPage.ruleText),
                  matching: yourWords('Too hard?'),
                )
                .evaluate()
                .length,
            screen: imageOf(
              screen,
              within: threadOn(PagesPage.ruleText),
            ).evaluate().length,
          ),
          (words: 1, screen: 1),
        );
      },
    );

    testWidgets(
      'when Too hard? is written, the screenshot pasted with Ctrl+V and Send clicked, '
      "then the server keeps the screenshot with Design pages' images, and your note on the rule names it after your words, the space after it kept.",
      (tester) async {
        await compose(tester);

        await sendWithPasted(tester, 'Too hard?');

        expect(backend.sentImages, [
          (
            PagesPage.chat.id,
            YourImage(name: 'pasted-1424.png', bytes: screen),
          ),
        ]);
        final (_, entry) = backend.pageNotes.single;
        expect(
          (entry.kind, entry.path, entry.words, entry.images.length),
          (PageEntryKind.note, PagesPage.rulePath, 'Too hard?[image 1] ', 1),
        );
      },
    );
  });

  group('Given v2 open docked, P9 open on it,', () {
    late FakePageWeb web;

    setUp(() => web = FakePageWeb());

    Future<void> show(WidgetTester tester) async {
      await startWithPage(tester, answeredOnV2(), web);
      await openPageIn(tester);
    }

    testWidgets('when its rule is clicked to note, '
        "then the new note's box has its clip, which attaches an image.", (
      tester,
    ) async {
      await show(tester);

      web.shown.tell(ruleClicked());
      await letPageSettle(tester);

      expect(
        find.descendant(
          of: newNoteCard,
          matching: find.bySemanticsLabel('Attach an image'),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets(
    "Given the composer open on v2's rule, See the overlay written and a screenshot pasted after it, "
    "when P9's element is clicked to note, Bring here clicked and Send clicked, "
    "then your note on P9's element, the page's, carries the words and the screenshot, kept with Design pages' images, the space after its token kept (begun-notes/p1 A).",
    (tester) async {
      final backend = answeredOnV2();
      final web = FakePageWeb();
      await startWithPage(
        tester,
        backend,
        web,
        overrides: [GivenImages(clipboard: screen).override],
      );
      await openPageIn(tester);
      web.shown.tell(ruleClicked());
      await letPageSettle(tester);
      await tester.enterText(pageWords, 'See the overlay');
      await tester.pump();
      await pasteWithCtrlV(tester);

      web.shown.tell(p9RuleClicked);
      await letPageSettle(tester);
      await bringHere(tester, theMargin);
      await tester.tap(pageSend);
      await letPageSettle(tester);

      final (_, entry) = backend.pageNotes.single;
      expect(
        (entry.path, entry.words, entry.images.length),
        ('#rule-tryit', 'See the overlay [image 1] ', 1),
      );
      expect(backend.sentImages, [
        (PagesPage.chat.id, YourImage(name: 'pasted-1424.png', bytes: screen)),
      ]);
    },
  );

  group(
    "Given the decisions page going together, P9 open on it with your note on its question from the page waiting, n2, carrying a screenshot the server keeps with Design pages' images,",
    () {
      late FakeBackend backend;

      setUp(() => backend = p9NotedWithScreen());

      /// Opens P9 in the side panel, in a desktop window, whose keyboard's
      /// Enter keeps an edit, resting on your note's words, [p9Words], so
      /// that their Edit shows.
      Future<void> showP9(WidgetTester tester) async {
        await startWithPage(tester, backend, webWith(), frame: FakeFrame());
        await openP9(tester);
        final words = inThread(find.textContaining(p9Words));
        await tester.ensureVisible(words);
        await settle(tester);
        await restOn(tester, words);
      }

      testWidgets('when P9 opens in the panel, '
          "then your note shows its words, and the screenshot under them.", (
        tester,
      ) async {
        await startWithPage(tester, backend, webWith());

        await openP9(tester);

        expect(
          (
            words: inThread(find.textContaining(p9Words)).evaluate().length,
            screen: imageOf(
              screen,
              within: find.byType(DecisionThread),
            ).evaluate().length,
          ),
          (words: 1, screen: 1),
        );
      });

      testWidgets(
        "when your note's Edit is clicked, "
        "then its box holds its words, the screenshot's marker after them, the screenshot's chip over them.",
        (tester) async {
          await showP9(tester);

          await tester.tap(
            actionOf(inThread(find.textContaining(p9Words)), 'Edit'),
          );
          await letPageSettle(tester);

          expect(
            (
              words: drawnInField(tester, editBox),
              chip: imageOf(
                screen,
                within: find.byType(NoteEditBox),
              ).evaluate().length,
            ),
            (words: 'Like this? <1>', chip: 1),
          );
        },
      );

      testWidgets(
        "when your note's Edit is clicked, Yes. written after Like this? and Enter pressed, "
        "then the server keeps the edit as written, the screenshot's token at its end.",
        (tester) async {
          await showP9(tester);

          await tester.tap(
            actionOf(inThread(find.textContaining(p9Words)), 'Edit'),
          );
          await letPageSettle(tester);
          await keyboardPutsCaretAfter(tester, editBox, 'Like this?');
          await typeInField(tester, editBox, ' Yes.');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(backend.decisionNotesEdited, [
            (PagesPage.p9.id, 'n2', 'Like this? Yes. [image 1]'),
          ]);
        },
      );

      testWidgets(
        "when your note's Edit is clicked, Only then. written after the marker and Enter pressed, "
        'then the server keeps the edit with the screenshot, by its name, the marker where it stood.',
        (tester) async {
          await showP9(tester);

          await tester.tap(
            actionOf(inThread(find.textContaining(p9Words)), 'Edit'),
          );
          await letPageSettle(tester);
          await typeInField(tester, editBox, ' Only then.');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(backend.decisionNotesEdited, [
            (PagesPage.p9.id, 'n2', 'Like this? [image 1] Only then.'),
          ]);
          expect(backend.sentImages, [
            (
              PagesPage.chat.id,
              YourImage(name: 'search-today.png', bytes: screen),
            ),
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given a PR's review no agent holds, its notes going at once, and your note Like this? on the picker's lines 42 to 43 waiting there with a screenshot, "
    "when its Edit is clicked, Only then. written after the screenshot's marker and Enter pressed, "
    'then the note shows its new words, and the screenshot under them still (A715).',
    (tester) async {
      final backend = HarborAsk.backend(review: HarborAsk.reviewWithNoThreads)
        ..agentPages = [HarborAsk.row.copyWith(notes: PageNotes.atOnce)];
      await backend.noteOnPage(
        HarborAsk.page,
        version: 0,
        path: '${ReviewPage.picker}:42-43',
        text: ReviewPage.note.text!,
        address: ReviewPage.second,
        words: 'Like this? [image 1]',
        images: [YourImage(name: 'search-today.png', bytes: screen)],
      );
      await startWithReview(tester, backend, frame: FakeFrame());
      await openPageExpanded(
        tester,
        id: HarborAsk.page,
        shows: const PageNoteShows('n1'),
      );

      final note = reviewThreadWords('Like this?');
      await restOn(tester, note);
      await tester.tap(actionOf(note, 'Edit'));
      await letPageSettle(tester);
      await typeInField(tester, editBox, ' Only then.');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await letPageSettle(tester);

      expect(
        (
          box: editBox.evaluate().length,
          words: reviewThreadWords('Only then.').evaluate().length,
          screen: imageOf(
            screen,
            within: find.byType(WaitingToSend),
          ).evaluate().length,
        ),
        (box: 0, words: 1, screen: 1),
      );
    },
  );

  group(
    "Given the decisions page going together, n4 and your write in it, n5, waiting, n5 carrying a screenshot the server keeps with Design pages' images,",
    () {
      late FakeBackend backend;

      setUp(() => backend = n5WaitingWithScreen());

      testWidgets('when n4 shows given the window, '
          'then n5 shows its words, and the screenshot under them.', (
        tester,
      ) async {
        await startWithPage(tester, backend, webWith());

        await openPageExpanded(tester, shows: const PageNoteShows('n4'));

        expect(
          imageOf(
            screen,
            within: find.ancestor(
              of: wordsIn(n5Words),
              matching: find.byType(WaitingToSend),
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        "when n5's Edit is clicked given the window, "
        "then its box holds its words, the screenshot's marker after them, the screenshot's chip over them.",
        (tester) async {
          await showN4(tester, backend);

          await tester.tap(n5Edit);
          await letPageSettle(tester);

          expect(
            (
              words: drawnInField(tester, editBox),
              chip: imageOf(
                screen,
                within: find.byType(NoteEditBox),
              ).evaluate().length,
            ),
            (words: 'And when, as here: <1>', chip: 1),
          );
        },
      );

      testWidgets(
        "when n5's Edit is clicked twice while its screenshot is read back, the first read comes, Only then. is written and any later read comes, "
        'then its box holds its words, the marker and Only then., as written.',
        (tester) async {
          await showN4(tester, backend);
          backend.holdImages();

          await tester.tap(n5Edit);
          await tester.pump();
          await tester.tap(n5Edit);
          await tester.pump();
          backend.letImageCome();
          await letPageSettle(tester);
          await typeInField(tester, editBox, ' Only then.');
          while (backend.letImageCome()) {}
          await letPageSettle(tester);

          expect(
            drawnInField(tester, editBox),
            'And when, as here: <1> Only then.',
          );
        },
      );

      testWidgets(
        "when n5's Edit is clicked given the window, Only then. written after the marker and Enter pressed, "
        'then the server keeps the edit with the screenshot, by its name, the marker where it stood.',
        (tester) async {
          await showN4(tester, backend);

          await tester.tap(n5Edit);
          await letPageSettle(tester);
          await typeInField(tester, editBox, ' Only then.');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(backend.pageNotesEdited, [
            (PagesPage.id, 'n5', 'And when, as here: [image 1] Only then.'),
          ]);
          expect(backend.sentImages, [
            (
              PagesPage.chat.id,
              YourImage(name: 'search-today.png', bytes: screen),
            ),
          ]);
        },
      );

      testWidgets(
        "when n5's Edit is clicked given the window, Only then. written after the marker and Enter pressed, "
        'then n5 shows its words as edited, and the screenshot under them.',
        (tester) async {
          await showN4(tester, backend);

          await tester.tap(n5Edit);
          await letPageSettle(tester);
          await typeInField(tester, editBox, ' Only then.');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(
            imageOf(
              screen,
              within: find.ancestor(
                of: wordsIn('Only then.'),
                matching: find.byType(WaitingToSend),
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when n5's Edit is clicked given the window, the screenshot's chip's × clicked and Enter pressed, "
        'then the server keeps the edit with its words alone, and no image.',
        (tester) async {
          await showN4(tester, backend);

          await tester.tap(n5Edit);
          await letPageSettle(tester);
          await tester.tap(
            find.descendant(
              of: find.byType(NoteEditBox),
              matching: find.bySemanticsLabel('Remove image 1'),
            ),
          );
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(backend.pageNotesEdited, [(PagesPage.id, 'n5', n5Words)]);
          expect(backend.sentImages, isEmpty);
        },
      );

      testWidgets(
        "when n5's Edit is clicked given the window, the screenshot's chip's × clicked and Enter pressed, "
        'then n5 shows its words alone, the screenshot no longer under them.',
        (tester) async {
          await showN4(tester, backend);

          await tester.tap(n5Edit);
          await letPageSettle(tester);
          await tester.tap(
            find.descendant(
              of: find.byType(NoteEditBox),
              matching: find.bySemanticsLabel('Remove image 1'),
            ),
          );
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(
            (
              words: wordsIn(n5Words).evaluate().length,
              screen: imageOf(screen).evaluate().length,
            ),
            (words: 1, screen: 0),
          );
        },
      );

      testWidgets(
        "when n5's Edit is clicked given the window, Only then. written after the marker, Escape pressed, and its Edit clicked again, "
        'then its box holds the words, the marker where it stood, and the screenshot (A702).',
        (tester) async {
          await showN4(tester, backend);

          await tester.tap(n5Edit);
          await letPageSettle(tester);
          await typeInField(tester, editBox, ' Only then.');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);
          await tester.tap(n5Edit);
          await letPageSettle(tester);

          expect(
            drawnInField(tester, editBox),
            'And when, as here: <1> Only then.',
          );
          expect(
            imageOf(screen, within: find.byType(NoteEditBox)),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when n5's Edit is clicked given the window and Escape pressed, "
        'then no box holds the screenshot it read back.',
        (tester) async {
          await showN4(tester, backend);

          await tester.tap(n5Edit);
          await letPageSettle(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(imagesHeld(tester), isEmpty);
        },
      );
    },
  );

  group(
    'Given n5 waiting for Send notes in n4, a screenshot alone, its Edit clicked, the dark one pasted beside it and Escape pressed,',
    () {
      late FakeBackend backend;

      setUp(() => backend = n5WaitingWithScreen(n5: n5OfScreen));

      final n5Shown = imageOf(screen, within: find.byType(WaitingToSend));

      Future<void> given(WidgetTester tester) async {
        await startWithPage(
          tester,
          backend,
          webWith(),
          frame: FakeFrame(),
          overrides: [GivenImages(clipboard: darkScreen).override],
        );
        await openPageExpanded(tester, shows: const PageNoteShows('n4'));
        await restOn(tester, n5Shown);
        await tester.tap(actionOf(n5Shown, 'Edit'));
        await letPageSettle(tester);
        await pasteWithCtrlV(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);
      }

      testWidgets('when its Edit is clicked again, '
          'then its box holds both (A702).', (tester) async {
        await given(tester);

        await tester.tap(actionOf(n5Shown, 'Edit'));
        await letPageSettle(tester);

        final box = find.byType(NoteEditBox);
        expect(imageOf(screen, within: box), findsOneWidget);
        expect(imageOf(darkScreen, within: box), findsOneWidget);
      });

      testWidgets(
        "when Send notes is clicked, n4's box empty, "
        'then n5 goes as it was, and the dark one waits in that box (A702).',
        (tester) async {
          await given(tester);

          await tester.tap(sendNotes);
          await letPageSettle(tester);

          expect(backend.pageNotesEdited, isEmpty);
          expect(
            imageOf(
              darkScreen,
              within: find.ancestor(
                of: boxIn(n4Card),
                matching: find.byType(MessageBox),
              ),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    'Given n5 waiting for Send notes in n4, a screenshot alone pasted at 14:32, and its Edit clicked in the same minute,',
    () {
      late FakeBackend backend;
      late GivenImages given;

      setUp(() {
        backend = n5WaitingWithScreen(n5: n5Pasted);
        given = GivenImages();
      });

      final n5Shown = imageOf(screen, within: find.byType(WaitingToSend));

      Future<void> editN5(WidgetTester tester) async {
        await startWithPage(
          tester,
          backend,
          webWith(),
          frame: FakeFrame(),
          clock: drawingClock(DateTime(2026, 11, 6, 14, 32)),
          overrides: [given.override],
        );
        await openPageExpanded(tester, shows: const PageNoteShows('n4'));
        await restOn(tester, n5Shown);
        await tester.tap(actionOf(n5Shown, 'Edit'));
        await letPageSettle(tester);
      }

      /// Pastes [picture] in the place of the one n5 has.
      Future<void> swapsFor(WidgetTester tester, Uint8List picture) async {
        await tester.enterText(editBox, '');
        await tester.pump();
        given.clipboard = picture;
        await pasteWithCtrlV(tester);
      }

      testWidgets(
        'when the dark one is pasted in its place, Escape pressed and its Edit clicked again, '
        'then its box holds the dark one alone (A702).',
        (tester) async {
          await editN5(tester);

          await swapsFor(tester, darkScreen);
          await letPageSettle(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);
          await tester.tap(actionOf(n5Shown, 'Edit'));
          await letPageSettle(tester);

          final box = find.byType(NoteEditBox);
          expect(imageOf(darkScreen, within: box), findsOneWidget);
          expect(imageOf(screen, within: box), findsNothing);
        },
      );

      testWidgets(
        'when the dark one is pasted in its place, Escape pressed before the server has it, and its Edit clicked again, '
        'then its box holds the dark one alone (A702).',
        (tester) async {
          await editN5(tester);
          final up = Completer<void>();
          addTearDown(up.complete);
          backend.boxDrafts.putUpsWait.add(up.future);

          await swapsFor(tester, darkScreen);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);
          await tester.tap(actionOf(n5Shown, 'Edit'));
          await letPageSettle(tester);

          final box = find.byType(NoteEditBox);
          expect(imageOf(darkScreen, within: box), findsOneWidget);
          expect(imageOf(screen, within: box), findsNothing);
        },
      );

      testWidgets(
        'when the dark one is pasted in its place, Escape pressed and Send notes clicked, '
        "then the dark one waits in n4's box (A702).",
        (tester) async {
          await editN5(tester);

          await swapsFor(tester, darkScreen);
          await letPageSettle(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);
          await tester.tap(sendNotes);
          await letPageSettle(tester);

          expect(
            imageOf(
              darkScreen,
              within: find.ancestor(
                of: boxIn(n4Card),
                matching: find.byType(MessageBox),
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when the same one is pasted in its place, Escape pressed and Send notes clicked, '
        'then no box holds it (A702).',
        (tester) async {
          await editN5(tester);

          await swapsFor(tester, screen);
          await letPageSettle(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);
          await tester.tap(sendNotes);
          await letPageSettle(tester);

          expect(imagesHeld(tester), isEmpty);
        },
      );
    },
  );

  group(
    "Given the decisions page going together, n4 and n5 waiting, n5 carrying a screenshot the server keeps with Design pages' images, the pages' rows on their way,",
    () {
      late FakeBackend backend;
      late List<AgentPage> rows;
      late Completer<void> listed;

      setUp(() {
        listed = Completer<void>();
        backend = n5WaitingWithScreen()..pagesHeld = listed.future;
        rows = backend.agentPages;
        backend.agentPages = [];
      });

      tearDown(() {
        if (!listed.isCompleted) listed.complete();
      });

      testWidgets('when n4 shows given the window, '
          'then n5 shows its words.', (tester) async {
        await startWithPage(tester, backend, webWith());

        await openPageExpanded(tester, shows: const PageNoteShows('n4'));

        expect(wordsIn(n5Words), findsOneWidget);
      });

      testWidgets('when n4 shows given the window and the rows come, '
          'then the screenshot shows under n5\'s words.', (tester) async {
        await startWithPage(tester, backend, webWith());

        await openPageExpanded(tester, shows: const PageNoteShows('n4'));
        backend.agentPages = rows;
        listed.complete();
        await letPageSettle(tester);

        expect(
          imageOf(
            screen,
            within: find.ancestor(
              of: wordsIn(n5Words),
              matching: find.byType(YourNote),
            ),
          ),
          findsOneWidget,
        );
      });
    },
  );

  group(
    'Given the review given the window, no note on it yet, a screenshot on the clipboard,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets(
        'when line 42 is clicked with Ctrl held, Why here? written, the screenshot pasted with Ctrl+V and Add note clicked, '
        "then the server keeps your note on line 42, the screenshot with it, by its name, the space after its token kept.",
        (tester) async {
          await startWithReview(
            tester,
            backend,
            overrides: [GivenImages(clipboard: screen).override],
          );
          await openReviewExpanded(tester);

          await ctrlClick(tester, line42);
          await tester.enterText(
            inReview(find.byType(EditableText)),
            'Why here?',
          );
          await tester.pump();
          await pasteWithCtrlV(tester);
          await tester.tap(inReview(find.text('Add note')));
          await letPageSettle(tester);

          final (_, entry) = backend.pageNotes.single;
          expect(
            (path: entry.path, words: entry.words),
            (path: '${ReviewPage.picker}:42', words: 'Why here?[image 1] '),
          );
          expect(backend.sentImages, [
            (
              ReviewPage.chat.id,
              YourImage(name: 'pasted-1424.png', bytes: screen),
            ),
          ]);
        },
      );
    },
  );
  group(
    "Given your note on the rule carrying the screenshot and its dark twin, its line in Design pages after the page's card,",
    () {
      late FakeBackend backend;

      setUp(() => backend = withLine(lineOf(noteWithScreens)));

      testWidgets('when Design pages opens, '
          'then its line shows both screenshots, under its words.', (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());
        await settle(tester);

        final line = lineSaying('Your note on Decisions page');
        final words = tester
            .getBottomLeft(find.text('Your note on Decisions page'))
            .dy;
        expect(
          (
            screen:
                tester.getTopLeft(imageOf(screen, within: line)).dy >= words,
            dark:
                tester.getTopLeft(imageOf(darkScreen, within: line)).dy >=
                words,
          ),
          (screen: true, dark: true),
        );
      });
    },
  );

  group(
    "Given your write in n1 carrying the screenshot alone, its line in Design pages after the page's card,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = withLine(
          lineOf(
            PageEntry(
              kind: PageEntryKind.write,
              at: PagesPage.addIt.at,
              id: 'n3',
              note: 'n1',
              words: '[image 1]',
              images: const [screenId],
            ),
          ),
        ),
      );

      testWidgets('when Design pages opens, '
          'then its line shows the screenshot, under its words.', (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());
        await settle(tester);

        final words = tester
            .getBottomLeft(find.text('You wrote in a note on Decisions page'))
            .dy;
        expect(
          tester
                  .getTopLeft(
                    imageOf(
                      screen,
                      within: lineSaying(
                        'You wrote in a note on Decisions page',
                      ),
                    ),
                  )
                  .dy >=
              words,
          isTrue,
        );
      });
    },
  );
}
