import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/markdown_edits.dart' show MarkdownEdit;
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;
import 'package:ruddr_flutter/src/shell/page_markdown.dart' show PageMarkdown;
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/review_pane.dart';
import 'package:ruddr_flutter/src/widgets/window_shots.dart';
import 'package:ruddr_flutter/src/widgets/zoom.dart' show InZoom;

import '../support/app.dart';
import '../support/builds.dart';
import '../support/code_cursor.dart' show clickWord;
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart'
    show
        FakePageWeb,
        inLiveHead,
        letPageSettle,
        openPageIn,
        startWithPage,
        viewsDrawn;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/side_lines.dart';
import 'opens_in_turn_test.dart' show seenOf;
import 'page_edit_test.dart' show changeFirstItem, yourItem;
import 'page_pane_test.dart' show pageWords, ruleClicked;
import 'panel_per_chat_test.dart' show pageBesideDesignPages;
import 'projects_rail_test.dart' show showView, viewLink;
import 'rail_glide_test.dart' show writeLines;
import 'warm_chat_test.dart' show fieldOf, restOn, rowOf;

// A210: going back from Projects to Chats glides. A project's view shows
// over the chat it leaves open, and the chat's side panel stays built out
// of sight while it does, still and costing nothing, as the chat's view
// does (A181): back in Chats it stands as it stood, nothing in it built
// anew, the keys where it left them. It goes with its chat's place (A811). A
// page's view alone goes meanwhile, to the page's keeper, for the chat's
// preview to show, and its pane takes the same view back (A283).

/// The review in the side panel, in sight or kept out of it.
final keptReview = find.byType(ReviewPane, skipOffstage: false);

/// The picker's line 12, which the test clicks to put the keys in the code.
const _line12 = '    final picked = ref.watch(pickedProvider);';

/// The focus of the review's code, while it has the keys.
Finder get codeWithKeys => find.ancestor(
  of: reviewCode,
  matching: find.byWidgetPredicate(
    (widget) => widget is Focus && (widget.focusNode?.hasPrimaryFocus ?? false),
  ),
);

void main() {
  readsSemantics();

  group("Given the review docked beside Design pages, and Projects shown,", () {
    testWidgets('when you click Chats, '
        'then the review comes back as it stood, nothing in it made anew.', (
      tester,
    ) async {
      await startWithReview(tester, ReviewPage.backend());
      await openReviewDocked(tester);
      await showView(tester, 'Projects');

      final work = await workUnder(keptReview, () => showView(tester, 'Chats'));

      expect(work.made, 0);
    });

    testWidgets(
      "when Design pages' agent writes three lines 600 ms apart, "
      'then the review, brought up to date out of sight with its chat, makes and paints nothing (A811).',
      (tester) async {
        final backend = ReviewPage.backend();
        await startWithReview(tester, backend);
        await openReviewDocked(tester);
        await showView(tester, 'Projects');

        final work = await workUnder(
          keptReview,
          () => writeLines(
            tester,
            backend,
            ReviewPage.chat.id,
            lines: const ['Reading.', 'Testing.', 'Done.'],
            apart: const Duration(milliseconds: 600),
          ),
        );

        expect((work.made, work.painted), (0, 0));
      },
    );

    testWidgets("when you drag the rail's line 50 px, widening the rail, "
        'then the review, kept out of sight, builds and lays out nothing.', (
      tester,
    ) async {
      await startWithReview(tester, ReviewPage.backend(), frame: FakeFrame());
      await openReviewDocked(tester);
      await showView(tester, 'Projects');

      final work = await workUnder(
        keptReview,
        () => dragMouse(tester, railLineOf(tester), 50),
      );

      expect((work.built, work.laidOut), (0, 0));
    });

    testWidgets(
      'when Search opens, '
      "then in the switch's first frame the review still stands, out of sight.",
      (tester) async {
        await startWithReview(tester, ReviewPage.backend());
        await openReviewDocked(tester);
        await showView(tester, 'Projects');

        openChat(tester, ChatState.search.id);
        await tester.pump();

        expect(keptReview, findsOneWidget);
      },
    );

    testWidgets('when Search opens and Design pages is deleted, '
        'then the review is let go with it (A811).', (tester) async {
      final backend = ReviewPage.backend();
      await startWithReview(tester, backend);
      await openReviewDocked(tester);
      await showView(tester, 'Projects');

      await showChat(tester, ChatState.search.id);
      await backend.deleteChat(ReviewPage.chat.id);
      await deliver(tester);
      await settle(tester);

      expect(keptReview, findsNothing);
    });
  });

  testWidgets(
    "Given the review docked beside Design pages, and Kestrel's Decisions shown with p8 docked, "
    'when p8 expands, '
    'then the review, kept out of sight, builds, lays out and paints nothing.',
    (tester) async {
      await startWithReview(tester, ReviewPage.backend());
      await openReviewDocked(tester);
      await showProject(
        tester,
        Projects.kestrel.id,
        page: ProjectPage.decisions,
      );
      openDecision(tester, DecisionsPage.p8.id);
      await letPageSettle(tester);

      final work = await workUnder(keptReview, () async {
        await tester.tap(find.bySemanticsLabel('Expand'));
        await letPageSettle(tester);
      });

      expect((work.built, work.laidOut, work.painted), (0, 0, 0));
    },
  );

  group(
    'Given the review docked beside Design pages in a desktop window, its code clicked, and Projects shown,',
    () {
      testWidgets('when you click Chats, '
          "then the review's code has the keys again.", (tester) async {
        await startWithReview(tester, ReviewPage.backend(), frame: FakeFrame());
        await openReviewDocked(tester);
        await clickWord(tester, reviewCode, _line12, 'picked');
        await showView(tester, 'Projects');

        await showView(tester, 'Chats');

        expect(codeWithKeys, findsOneWidget);
      });

      testWidgets("when you click Design pages' row, "
          'then its composer has the keys, as opening a chat gives them.', (
        tester,
      ) async {
        await startWithReview(tester, ReviewPage.backend(), frame: FakeFrame());
        await openReviewDocked(tester);
        await clickWord(tester, reviewCode, _line12, 'picked');
        await showView(tester, 'Projects');

        await tester.tap(rowOf(ReviewPage.chat.id));
        await settle(tester);

        final composer = tester.widget<EditableText>(
          fieldOf(ReviewPage.chat.id),
        );
        expect(composer.focusNode.hasPrimaryFocus, isTrue);
      });
    },
  );

  testWidgets(
    "Given Design pages' panel holding the decisions page under Pages and the review under Code in a desktop window, its code clicked, and Projects shown, "
    'when you click Chats, '
    'then the review comes back as it stood, nothing in it made anew, its code with the keys.',
    (tester) async {
      final backend = FakeBackend(
        chats: DecisionsPage.chats,
        projects: Projects.all,
        pages: [PagesPage.page, ReviewPage.row],
        pageViews: {
          PagesPage.id: PagesPage.v1Bare,
          ReviewPage.id: ReviewPage.viewOf(),
        },
        pageFiles: PagesPage.files,
        reviews: {ReviewPage.id: ReviewPage.reviewOf()},
        reviewFiles: {
          (ReviewPage.id, ReviewPage.picker, CodeSide.head):
              ReviewPage.pickerAtHead,
        },
      );
      await startWithPage(tester, backend, FakePageWeb(), frame: FakeFrame());
      await openPageIn(tester);
      await openReviewDocked(tester);
      await clickWord(tester, reviewCode, _line12, 'picked');
      await showView(tester, 'Projects');

      // The + of the line the clicks' mouse rests on comes back with it
      // (A358), in the measure its line gives it, not made anew with the
      // review.
      final work = await workUnder(
        keptReview,
        () => showView(tester, 'Chats'),
        apart: find.ancestor(of: notePluses, matching: find.byType(InZoom)),
      );

      expect((work.made, codeWithKeys.evaluate().length), (0, 1));
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, and Projects shown, '
    'when you click Chats, '
    'then midway the page stands as far into its fade as its chat (A811).',
    (tester) async {
      await pageBesideDesignPages(
        tester,
        KestrelPages.backend(),
        FakePageWeb(),
      );
      await showView(tester, 'Projects');

      await tester.tap(viewLink('Chats'));
      await tester.pump();
      await tester.pump(midMotion);

      final page = opacityOf(tester, find.byType(PagePane));
      expect(page, inExclusiveRange(0, 1));
      expect(page, seenOf(tester, PagesPage.chat.id));
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, its view painting only a while after it wakes, and Projects shown, '
    'when you click Chats, '
    'then what the window drew of the page stands over its view from the first frame, and as it wakes, which draws nothing yet (L195; A815).',
    (tester) async {
      final web = FakePageWeb()..paintsLate = true;
      await pageBesideDesignPages(tester, KestrelPages.backend(), web);
      await showView(tester, 'Projects');
      int pictures() => find.byType(WindowShotView).evaluate().length;

      await tester.tap(viewLink('Chats'));
      await tester.pump();
      final first = pictures();
      await tester.pump(motionLimit);
      await tester.pump();
      final woken = (draws: web.shown.draws, pictures: pictures());
      // Lets the view paint, so that nothing waits on it as the test ends.
      web.shown.paint();
      await letPageSettle(tester);

      expect(
        (first: first, woken: woken),
        (first: 1, woken: (draws: false, pictures: 1)),
      );
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, and Projects shown, '
    "when Ctrl rests the pointer on Design pages' row, "
    'then its preview shows, and one view of the page runs.',
    (tester) async {
      final web = FakePageWeb();
      await pageBesideDesignPages(tester, KestrelPages.backend(), web);
      await showView(tester, 'Projects');
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(viewLink('Projects')));
      addTearDown(mouse.removePointer);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await restOn(tester, mouse, PagesPage.chat.id);
      final previewed = (
        previews: find.text('Preview').evaluate().length,
        running: web.surfaces
            .where((surface) => !surface.disposed && !surface.paused)
            .length,
      );
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await letPageSettle(tester);

      expect(previewed, (previews: 1, running: 1));
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, and Projects shown, '
    'when you click Chats, '
    'then the page shows in the view it showed before Projects, loaded once and awake (A283).',
    (tester) async {
      final web = FakePageWeb();
      await pageBesideDesignPages(tester, KestrelPages.backend(), web);
      await showView(tester, 'Projects');

      await showView(tester, 'Chats');
      await letPageSettle(tester);

      expect(
        (
          views: viewsDrawn(tester, web).join(' '),
          loads: web.shown.loads.length,
          paused: web.shown.paused,
        ),
        (views: '(v1, 1.0)', loads: 1, paused: false),
      );
    },
  );

  group('Given the decisions page docked beside Design pages, and Projects shown,', () {
    late FakePageWeb web;
    late TestGesture mouse;

    setUp(() {
      web = FakePageWeb();
    });

    /// The decisions page beside Design pages on [web], Projects shown, and
    /// a mouse on Projects.
    Future<void> pageThenProjects(WidgetTester tester) async {
      await pageBesideDesignPages(tester, KestrelPages.backend(), web);
      await showView(tester, 'Projects');
      mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(viewLink('Projects')));
      addTearDown(mouse.removePointer);
    }

    testWidgets(
      "when Ctrl rests the pointer on Design pages' row, "
      'then its preview draws the view its pane showed, the only one drawn (A283).',
      (tester) async {
        await pageThenProjects(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await restOn(tester, mouse, PagesPage.chat.id);
        final drawn = viewsDrawn(tester, web);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await letPageSettle(tester);

        expect(drawn, [('v1', 1.0)]);
      },
    );

    testWidgets(
      "when Ctrl rests the pointer on Design pages' row, is let go, and you click Chats, "
      'then the page shows in the view its pane and the preview showed, loaded once (A283).',
      (tester) async {
        await pageThenProjects(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await restOn(tester, mouse, PagesPage.chat.id);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await letPageSettle(tester);

        await showView(tester, 'Chats');
        await letPageSettle(tester);

        expect(
          (
            views: viewsDrawn(tester, web).join(' '),
            loads: web.shown.loads.length,
          ),
          (views: '(v1, 1.0)', loads: 1),
        );
      },
    );

    testWidgets(
      "when Ctrl rests the pointer on Design pages' row, a key puts its preview away, and you click Chats as it fades out, "
      'then the pane takes the view back once the preview lets it go, the only one drawn, loaded once (A283).',
      (tester) async {
        await pageThenProjects(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await restOn(tester, mouse, PagesPage.chat.id);
        await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
        await tester.tap(viewLink('Chats'));
        await settle(tester);
        await letPageSettle(tester);

        expect(
          (
            views: viewsDrawn(tester, web).join(' '),
            loads: web.shown.loads.length,
          ),
          (views: '(v1, 1.0)', loads: 1),
        );
      },
    );

    testWidgets(
      "when Ctrl rests the pointer on Design pages' row, a key puts its preview away, and the pointer clicks Chats as it fades out, "
      'then no frame leaves the page out: each draws its view or its picture (L195; A283).',
      (tester) async {
        await pageThenProjects(tester);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await restOn(tester, mouse, PagesPage.chat.id);

        await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
        await mouse.moveTo(tester.getCenter(viewLink('Chats')));
        await tester.tap(viewLink('Chats'));
        final drawn = await eachFrame(
          tester,
          motionLimit,
          () =>
              viewsDrawn(tester, web).any((view) => view.$2 > 0) ||
              find.byType(WindowShotView).evaluate().isNotEmpty,
        );
        await letPageSettle(tester);

        expect(drawn, everyElement(isTrue));
      },
    );

    testWidgets(
      "when Ctrl rests the pointer on Design pages' row, and you click Chats with Ctrl still held, "
      'then the page shows in the view the preview showed, the only one drawn, loaded once (A283).',
      (tester) async {
        await pageThenProjects(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await restOn(tester, mouse, PagesPage.chat.id);
        await tester.tap(viewLink('Chats'));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await settle(tester);
        await letPageSettle(tester);

        expect(
          (
            views: viewsDrawn(tester, web).join(' '),
            loads: web.shown.loads.length,
          ),
          (views: '(v1, 1.0)', loads: 1),
        );
      },
    );
  });

  testWidgets(
    "Given the decisions page docked beside Design pages, its view slow to paint, and Projects shown, "
    "when Ctrl rests the pointer on Design pages' row, its preview paints, Ctrl and the pointer leave it, and you click Chats, "
    'then the first frame draws the picture the preview left, and so does the one it wakes in, the view not painted yet (L195; A283; A815).',
    (tester) async {
      final web = FakePageWeb()..paintsLate = true;
      await pageBesideDesignPages(tester, KestrelPages.backend(), web);
      await showView(tester, 'Projects');
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(viewLink('Projects')));
      addTearDown(mouse.removePointer);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await restOn(tester, mouse, PagesPage.chat.id);
      web.shown.paint();
      await letPageSettle(tester);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await mouse.moveTo(tester.getCenter(viewLink('Projects')));
      await settle(tester);

      int pictures() => find.byType(WindowShotView).evaluate().length;

      await tester.tap(viewLink('Chats'));
      await tester.pump();
      final first = pictures();
      await tester.pump(motionLimit);
      await tester.pump();
      final woken = (draws: web.shown.draws, pictures: pictures());
      web.shown.paint();
      await letPageSettle(tester);

      expect(
        (first: first, woken: woken),
        (first: 1, woken: (draws: false, pictures: 1)),
      );
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, a note started on its rule in v1, and Projects shown, '
    "when Ctrl rests the pointer on Design pages' row, its row is clicked, Ctrl let go, and v2 published, "
    'then the page shows v2, the note no longer holding it (A283).',
    (tester) async {
      final backend = PagesPage.backend();
      final web = FakePageWeb();
      await pageBesideDesignPages(tester, backend, web);
      web.shown.tell(ruleClicked());
      await letPageSettle(tester);
      await tester.enterText(pageWords, 'Keep the rule near this example.');
      await letPageSettle(tester);
      await showView(tester, 'Projects');
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(viewLink('Projects')));
      addTearDown(mouse.removePointer);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await restOn(tester, mouse, PagesPage.chat.id);
      await mouse.down(tester.getCenter(rowOf(PagesPage.chat.id)));
      await mouse.up();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);
      backend.publishPage(PagesPage.id, PagesPage.v2);
      await letPageSettle(tester);

      expect(web.inSight.single.loads.single.pathSegments[1], 'v2');
    },
  );

  group("Given a Markdown page open in Design pages' panel,", () {
    late FakePageWeb web;

    setUp(() => web = FakePageWeb());

    /// Shows Projects, rests the pointer on Design pages' row with Ctrl
    /// held until its preview shows the page, lets Ctrl go and the
    /// pointer leave, and clicks Chats; and waits out what each moves.
    Future<void> previewAndBack(WidgetTester tester) async {
      await showView(tester, 'Projects');
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(viewLink('Projects')));
      addTearDown(mouse.removePointer);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await restOn(tester, mouse, PagesPage.chat.id);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await mouse.moveTo(tester.getCenter(viewLink('Projects')));
      await settle(tester);
      await showView(tester, 'Chats');
      await letPageSettle(tester);
    }

    testWidgets('and your edit of its first item not saved yet, '
        "when its chat's preview in Projects shows it, you come back to Chats and click Save as v2, "
        'then the server saves your edit (A268; A283).', (tester) async {
      final backend = MarkdownPage.backend();
      await startWithPage(tester, backend, web);
      await openPageIn(tester);
      await tester.tap(inLiveHead(find.text('Edit')).hitTestable());
      await letPageSettle(tester);
      await changeFirstItem(tester);

      await previewAndBack(tester);
      await tester.tap(inLiveHead(find.text('Save as v2')).hitTestable());
      await letPageSettle(tester);

      expect(
        [for (final save in backend.markdownSaves) save.changes],
        [
          [
            const MarkdownEdit(from: 5, to: 5, lines: [yourItem]),
          ],
        ],
      );
    });

    testWidgets(
      "when its chat's preview in Projects shows it, you come back to Chats and click Markdown, "
      'then the whole Markdown editor opens (A268; A283).',
      (tester) async {
        await startWithPage(tester, MarkdownPage.backend(), web);
        await openPageIn(tester);

        await previewAndBack(tester);
        await tester.tap(inLiveHead(find.text('Markdown')).hitTestable());
        await letPageSettle(tester);

        expect(find.byType(PageMarkdown), findsOneWidget);
      },
    );
  });
}
