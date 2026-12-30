import 'dart:ui' show Rect, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/model/page.dart' show AgentPageView;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show PageMargin, PageThreadLine;
import 'package:ruddr_flutter/src/shell/page_web.dart' show PagePlaces;

import '../support/calls.dart' show containerOf;
import '../support/files_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/read_page.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import 'files_markdown_test.dart'
    show
        berthNote,
        berthsDoc,
        docNote,
        filesBackend,
        pageTopIn,
        paragraph,
        threadsDoc,
        threadsToggle;
import 'page_margin_test.dart'
    show endsBeside, lineOf, n1Card, n4Card, onScreen, twoNotesBackend, webWith;

// The page tells the app where its notes stand only while something beside it
// follows them (A742): the margin's cards and the line from one to its element,
// which come at their elements in the first frame that draws them. What the
// page's script does with it is ./page_places_script_test.dart's; the phone's
// sheet, ../phone/page_places_followed_test.dart's.

/// Whether the page [web] shows is asked to tell where its notes are.
bool asked(FakePageWeb web) => web.shown.layers.last.follows;

/// How far n4's card and n1's stand from their elements now, as the page in
/// sight has them, those of a card that isn't drawn left out.
List<double> offOf(WidgetTester tester, FakePageWeb web) {
  final places = web.inSight.single.notePlaces;
  return [
    for (final (card, note) in [(n4Card, 'n4'), (n1Card, 'n1')])
      if (card.evaluate().isNotEmpty)
        (tester.getTopLeft(card).dy - onScreen(tester, places[note]!).top)
            .abs(),
  ];
}

/// What [read] reads at each frame of a motion, the page [web] shows scrolling
/// 2 points down after each.
Future<List<T>> asItScrolls<T>(
  WidgetTester tester,
  FakePageWeb web,
  T Function() read,
) => eachFrame(tester, motionLimit, () {
  final now = read();
  web.shown.scrollBy(2, rests: false);
  return now;
});

void main() {
  readsSemantics();

  group(
    'Given v1 given the window, nothing beside it, P9 and your two open notes on it, their elements all in sight,',
    () {
      late FakePageWeb web;

      setUp(
        () => web = webWith(
          n4: const Rect.fromLTWH(98, 260, 592, 22),
          p9: const Rect.fromLTWH(98, 420, 592, 22),
          n1: const Rect.fromLTWH(98, 560, 592, 22),
        ),
      );

      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, twoNotesBackend(), web);
        await openPageExpanded(tester);
      }

      testWidgets('when it shows, '
          "then it isn't asked where they are.", (tester) async {
        await show(tester);

        expect(asked(web), isFalse);
      });

      testWidgets(
        'when Threads is clicked in the midst of a scroll, 80 points down so far, '
        "then each note's card is level with its element in every frame that draws it, as the page scrolls on.",
        (tester) async {
          await show(tester);
          web.shown.scrollBy(80, rests: false);

          await tester.tap(threadsButton);
          final off = await asItScrolls(tester, web, () => offOf(tester, web));

          expect(off.last, hasLength(2));
          expect(off.expand((each) => each), everyElement(lessThan(1)));
        },
      );

      testWidgets(
        'when Threads is clicked and v1 tells where they are in the window it had before, as one still to be laid out anew does, '
        "then each note's card is level with its element.",
        (tester) async {
          await show(tester);
          final before = web.shown.sizes.last;
          web.shown.holdsPlaces = true;
          await openThreads(tester);

          web.shown.tell(
            PagePlaces(notes: {...web.shown.notePlaces}, viewport: before),
          );
          await letPageSettle(tester);

          expect(web.shown.sizes.last, isNot(before));
          expect(offOf(tester, web), [lessThan(1), lessThan(1)]);
        },
      );

      testWidgets('when Threads stands and you zoom v1 to twice its size, '
          "then n4's card is level with its element there.", (tester) async {
        await show(tester);
        await openThreads(tester);

        web.shown.tell(
          PagePlaces(
            notes: {...web.shown.notePlaces},
            viewport: web.shown.sizes.last / 2,
          ),
        );
        await letPageSettle(tester);

        final top = web.shown.notePlaces['n4']!.topLeft * 2;
        expect(
          tester.getTopLeft(n4Card).dy,
          closeTo(onScreen(tester, top & Size.zero).top, 1),
        );
      });

      /// Opens Threads beside v1, then has v2 come with its elements 60 points
      /// further down, as far as waiting to paint, laid out under v1.
      Future<void> v2Waits(WidgetTester tester) async {
        final backend = twoNotesBackend();
        await startWithPage(tester, backend, web);
        await openPageExpanded(tester);
        await openThreads(tester);
        web
          ..paintWaits = true
          ..notePlaces.updateAll((_, at) => at.translate(0, 60));
        backend.publishPage(
          PagesPage.id,
          AgentPageView(
            page: PagesPage.id,
            version: 2,
            file: PagesPage.file,
            thread: PagesPage.v1TwoNotes.thread,
          ),
        );
        for (var frame = 0; frame < 20; frame++) {
          await tester.pump();
          if (web.shown.waitsToPaint && web.shown.sizes.isNotEmpty) break;
        }
      }

      testWidgets(
        'when Threads stands and v2 comes with its elements 60 points further down, '
        "then each note's card is level with its element in every frame, in v1 and then in v2.",
        (tester) async {
          await v2Waits(tester);
          final under = web.inSight.single == web.surfaces.first;

          web.shown.paint();
          final frames = await eachFrame(
            tester,
            motionLimit,
            () => (
              shows: web.surfaces.indexOf(web.inSight.single) + 1,
              off: offOf(tester, web),
            ),
          );

          expect((under, frames.last.shows), (true, 2));
          expect(frames.last.off, hasLength(2));
          expect(
            frames.expand((frame) => frame.off),
            everyElement(lessThan(1)),
          );
        },
      );

      testWidgets(
        'when Threads stands and v2 comes and takes the place of v1, which stands still meanwhile, '
        'then v2 is asked where its elements are once, before what changed since v1 is outlined on it.',
        (tester) async {
          await v2Waits(tester);

          web.shown.paint();
          await letPageSettle(tester);

          final v2 = web.surfaces.last;
          final asked = v2.layers.where((layer) => layer.changes.isEmpty);
          expect(web.inSight.single, v2);
          expect(asked, hasLength(1));
        },
      );

      testWidgets(
        'when Threads is clicked twice, '
        'then it is asked for as long as the margin stands or slides out, and not after.',
        (tester) async {
          await show(tester);
          await openThreads(tester);
          final standing = asked(web);

          await tester.tap(threadsButton);
          final frames = await eachFrame(
            tester,
            motionLimit,
            () => (
              stands: find.byType(PageMargin).evaluate().isNotEmpty,
              asked: asked(web),
            ),
          );

          final sliding = frames.where((frame) => frame.stands);
          expect(standing, isTrue);
          expect(sliding, isNotEmpty);
          expect(sliding.every((frame) => frame.asked), isTrue);
          expect(frames.last, (stands: false, asked: false));
        },
      );
    },
  );

  group(
    "Given v1 on its way into the window, its view taking 1 s to load it, P9 and your two open notes on it read already,",
    () {
      late FakePageWeb web;

      setUp(
        () => web = webWith(
          n4: const Rect.fromLTWH(98, 260, 592, 22),
          p9: const Rect.fromLTWH(98, 420, 592, 22),
          n1: const Rect.fromLTWH(98, 560, 592, 22),
        )..loadTakes = const Duration(seconds: 1),
      );

      /// Opens it and, as it loads, its threads beside it, and gives, at each
      /// frame until it has shown a while, whether its margin stands and how
      /// far down its cards are drawn.
      Future<List<({bool margin, List<double> cards})>> openWithThreads(
        WidgetTester tester,
      ) async {
        await startWithPage(tester, twoNotesBackend(), web);
        await openPageExpanded(tester);
        await tester.tap(threadsButton);
        return eachFrame(
          tester,
          const Duration(milliseconds: 900),
          () => (
            margin: find.byType(PageMargin).evaluate().isNotEmpty,
            cards: [
              for (final card in [n4Card, n1Card])
                if (card.evaluate().isNotEmpty) tester.getTopLeft(card).dy,
            ],
          ),
        );
      }

      testWidgets(
        'when Threads is clicked, '
        "then the margin stands without the notes' cards until the page has told where their elements are, and each is level with its own from its first frame.",
        (tester) async {
          final frames = await openWithThreads(tester);

          expect(
            frames.where((frame) => frame.margin && frame.cards.isEmpty),
            isNotEmpty,
          );
          expect(
            {
              for (final (:cards, margin: _) in frames)
                if (cards.isNotEmpty) cards.join(', '),
            },
            {
              [
                onScreen(tester, web.shown.notePlaces['n4']!).top,
                onScreen(tester, web.shown.notePlaces['n1']!).top,
              ].join(', '),
            },
          );
        },
      );

      testWidgets('when Threads is clicked and the page shows, '
          'then the page has been asked where its elements are once.', (
        tester,
      ) async {
        await openWithThreads(tester);

        expect((asked(web), web.shown.layers.length), (true, 1));
      });

      testWidgets("when Threads is clicked and the page can't be opened, "
          "then the notes' cards stand beside it.", (tester) async {
        web.failing = (
          status: 404,
          why: const Refused('no design/decisions/index.html in v1'),
        );

        final frames = await openWithThreads(tester);

        expect(web.shown.layers, isEmpty);
        expect(frames.last.cards, hasLength(2));
      });
    },
  );

  testWidgets(
    'Given v1 given the window, nothing beside it, scrolled since it was last asked where your note n1 is, '
    "when n1 is opened on it, "
    "then its line ends beside n1's element in every frame that draws it, as the page scrolls on.",
    (tester) async {
      final web = webWith();
      await startWithPage(tester, twoNotesBackend(), web);
      await openPageExpanded(tester);
      await openThreads(tester);
      await openThreads(tester);
      web.shown.scrollBy(60);
      await letPageSettle(tester);

      containerOf(tester)
          .read(sidePanelProvider.notifier)
          .openPage(PagesPage.id, shows: const PageNoteShows('n1'));
      final beside = await asItScrolls(
        tester,
        web,
        () => switch (find.byType(PageThreadLine).evaluate().isEmpty
            ? null
            : lineOf(tester)) {
          (:final end, shown: _) => endsBeside(
            onScreen(tester, web.shown.notePlaces['n1']!),
          ).matches(end, {}),
          null => null,
        },
      );

      expect(beside.last, isTrue);
      expect(beside, isNot(contains(false)));
    },
  );

  testWidgets(
    "Given threads.md in kestrel's Files, as it reads, your note on its paragraph, its threads put away, and reduced motion, "
    'when Threads is clicked, '
    'then one frame shows its card level with the paragraph.',
    (tester) async {
      setReducedMotion(tester);
      await showFilesOn(
        tester,
        filesBackend([threadsDoc], notes: [docNote]),
        FakePageWeb(),
      );
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await tester.tap(threadsToggle);
      await letPageSettle(tester);

      await tester.tap(threadsToggle);
      await tester.pump();

      expect(underRead(tester, noteCard, paragraph), 0);
    },
  );

  testWidgets(
    "Given threads.md, a page of 120 berths, in kestrel's Files, as it reads, your note on the 10th, its card beside it, "
    'when the page scrolls 2 points a frame, '
    'then the card is level with its berth in every frame.',
    (tester) async {
      await showFilesOn(
        tester,
        filesBackend([berthsDoc], notes: [berthNote(10)]),
        FakePageWeb(),
      );
      await openFileInFiles(tester, CodeFiles.threadsDoc);

      final under = await eachFrame(tester, motionLimit, () {
        final now = underRead(tester, noteCard, berth(10));
        scrollRead(tester, 2);
        return now;
      });

      expect(depthOfRead(tester), greaterThan(0));
      expect(under.toSet(), {0});
    },
  );

  group(
    "Given threads.md in kestrel's Files, in Edit, your note on its paragraph, its card beside it,",
    () {
      const paragraph = (first: 3, last: 3);
      late FakePageWeb web;

      setUp(
        () =>
            web = FakePageWeb()
              ..linePlaces[paragraph] = const Rect.fromLTWH(28, 236, 704, 23),
      );

      Future<void> show(WidgetTester tester) async {
        await showFilesOn(
          tester,
          filesBackend([threadsDoc], notes: [docNote]),
          web,
        );
        await openFileInFiles(tester, CodeFiles.threadsDoc);
        await chooseMode(tester, 'Edit');
      }

      /// How far down its card is drawn now; null while it isn't.
      double? cardTop(WidgetTester tester) =>
          noteCard.evaluate().isEmpty ? null : tester.getTopLeft(noteCard).dy;

      /// How far down the paragraph is drawn, as the page has it.
      double blockTop(WidgetTester tester) =>
          pageTopIn(tester) + web.shown.linePlaces[paragraph]!.top;

      testWidgets('when its threads are put away, '
          "then its page isn't asked where the paragraph is any more.", (
        tester,
      ) async {
        await show(tester);
        final standing = asked(web);

        await tester.tap(threadsToggle);
        await letPageSettle(tester);

        expect((standing, asked(web)), (true, false));
      });

      testWidgets(
        'when its threads are put away and brought back in the midst of a scroll, 40 points down so far, '
        'then the card is level with the paragraph in every frame that draws it, as the page scrolls on.',
        (tester) async {
          await show(tester);
          await tester.tap(threadsToggle);
          await letPageSettle(tester);
          web.shown.scrollBy(40, rests: false);

          await tester.tap(threadsToggle);
          final off = await asItScrolls(
            tester,
            web,
            () => switch (cardTop(tester)) {
              final top? => (top - blockTop(tester)).abs(),
              null => null,
            },
          );

          expect(off.last, isNotNull);
          expect(off.nonNulls, everyElement(lessThan(1)));
        },
      );

      testWidgets('when Markdown is chosen, its card beside its line, '
          "then its page isn't asked where the paragraph is any more.", (
        tester,
      ) async {
        await show(tester);

        await chooseMode(tester, 'Markdown');

        expect((cardTop(tester) != null, asked(web)), (true, false));
      });

      testWidgets(
        'when Markdown is chosen and then Edit, its page to tell where the paragraph is a while later, '
        'then the card stays by its line until then, and is level with the paragraph from then on.',
        (tester) async {
          await show(tester);
          await chooseMode(tester, 'Markdown');
          final byLine = cardTop(tester);
          web.shown.holdsPlaces = true;

          await chooseMode(tester, 'Edit');
          final waiting = cardTop(tester);
          web.shown.tellPlaces();
          await letPageSettle(tester);

          expect(byLine, isNotNull);
          expect(waiting, byLine);
          expect(cardTop(tester), closeTo(blockTop(tester), 1));
          expect(byLine, isNot(closeTo(blockTop(tester), 1)));
        },
      );
    },
  );
}
