import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/review_pane.dart';
import 'package:ruddr_flutter/src/widgets/window_shots.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/code_cursor.dart' show clickWord;
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart'
    show FakePageWeb, letPageSettle, openPageIn, startWithPage;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/side_lines.dart';
import 'panel_per_chat_test.dart' show pageBesideDesignPages;
import 'projects_rail_test.dart' show showView, viewLink;
import 'rail_glide_test.dart' show writeLines;
import 'warm_chat_test.dart' show fieldOf, restOn, rowOf;

// A210: going back from Projects to Chats glides. A project's view shows
// over the chat it leaves open, and the chat's side panel stays built out
// of sight while it does, still and costing nothing, as the chat's view
// does (A181): back in Chats it stands as it stood, nothing in it built
// anew, the keys where it left them. Opening another chat lets it go.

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
      'then the review, kept out of sight, builds, lays out and paints nothing.',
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

        expect((work.built, work.laidOut, work.painted), (0, 0, 0));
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

    testWidgets('when Search opens, '
        'then the review is let go once Search stands.', (tester) async {
      await startWithReview(tester, ReviewPage.backend());
      await openReviewDocked(tester);
      await showView(tester, 'Projects');

      await showChat(tester, ChatState.search.id);

      expect(keptReview, findsNothing);
    });
  });

  testWidgets(
    "Given the review docked beside Design pages, and Herdr's Decisions shown with p8 docked, "
    'when p8 expands, '
    'then the review, kept out of sight, builds, lays out and paints nothing.',
    (tester) async {
      await startWithReview(tester, ReviewPage.backend());
      await openReviewDocked(tester);
      await showProject(tester, Projects.herdr.id, page: ProjectPage.decisions);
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

      final work = await workUnder(keptReview, () => showView(tester, 'Chats'));

      expect((work.made, codeWithKeys.evaluate().length), (0, 1));
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, and Projects shown, '
    'when you click Chats, '
    'then midway the page stands whole, with no fade (L194).',
    (tester) async {
      await pageBesideDesignPages(tester, HerdrPages.backend(), FakePageWeb());
      await showView(tester, 'Projects');

      await tester.tap(viewLink('Chats'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(opacityOf(tester, find.byType(PagePane)), 1);
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, its view painting only a while after it wakes, and Projects shown, '
    'when you click Chats, '
    'then in the first frame what the window drew of the page stands over its view, which draws nothing yet (L195).',
    (tester) async {
      final web = FakePageWeb()..paintsLate = true;
      await pageBesideDesignPages(tester, HerdrPages.backend(), web);
      await showView(tester, 'Projects');

      await tester.tap(viewLink('Chats'));
      await tester.pump();
      final firstFrame = (
        draws: web.shown.draws,
        pictures: find.byType(WindowShotView).evaluate().length,
      );
      // Lets the view paint, so that nothing waits on it as the test ends.
      web.shown.paint();
      await letPageSettle(tester);

      expect(firstFrame, (draws: false, pictures: 1));
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, and Projects shown, '
    "when Ctrl rests the pointer on Design pages' row, "
    'then its preview shows, and one view of the page runs.',
    (tester) async {
      final web = FakePageWeb();
      await pageBesideDesignPages(tester, HerdrPages.backend(), web);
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
}
