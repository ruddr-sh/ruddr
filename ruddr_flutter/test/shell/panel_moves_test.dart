import 'dart:math' as math;

import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/wire.dart'
    show pageEntryOf, reviewPageViewOf;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decision_field.dart' show DecisionFoot;
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/mentions.dart' show MentionsFor;
import 'package:ruddr_flutter/src/shell/window_bar.dart' show WindowDrag;
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/page_views.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewCode;
import 'package:ruddr_flutter/src/widgets/fold.dart' show RestsOnFoot;
import 'package:ruddr_flutter/src/widgets/follows_foot.dart' show FollowsFoot;

import '../support/app.dart';
import '../support/builds.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/quiet_fixtures.dart';
import '../support/pages.dart'
    show
        FakePageWeb,
        doorTo,
        letPageSettle,
        openPageIn,
        openThreads,
        startWithPage,
        theMargin,
        viewOf;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'decisions_newest_first_test.dart' show showDesignPagesDecisions;
import 'page_margin_test.dart' show twoNotesBackend, webWith;
import 'panel_bars_test.dart' show openDesignPagesWith, panelBarOf;
import 'projects_rail_test.dart' show railRow, showView, viewLink;
import 'review_agent_notes_test.dart' show onLines42To43;
import 'side_panel_test.dart' show showP8;

// A280: the chat list's moves stay smooth beside a full side panel. A panel
// builds as its own inputs change, never as the window around it builds:
// going from Projects to Chats, and a new chat pushing the others down,
// make, build and lay out none of its rows beside a list of decisions as
// long as a coordinator's, nor the code of a review, nor a card's thread or
// a decision's question, options and thread, through the whole move; each
// kind builds as its own part of the panel changes, and whether it is on
// show reaches only what reads it, which marks replies seen as it shows. A
// view out of sight, kept or on its way out, keeps its head, its bars and
// its layout as they stood: the window buttons' room is the view on show's.
// As a panel goes still, Flutter's text field and focus widgets in its box
// build once, a cost that doesn't grow with what the panel holds (answer
// A). A page's pane stands through Projects as it was, its margin's cards
// too, its view alone away with the page's keeper meanwhile, and back in
// Chats it takes the same view again (L194; A283).

/// Design pages' Decisions in its side panel, in sight or kept out of it.
final decisionsList = find.byType(ChatDecisions, skipOffstage: false);

/// The review's code in Design pages' side panel, in sight or kept out of
/// it.
final keptCode = find.byType(ReviewCode, skipOffstage: false);

/// The decisions page's pane in Design pages' side panel.
final keptPagePane = find.byType(PagePane, skipOffstage: false);

/// The decisions page's margin in Design pages' side panel, in sight or
/// kept out of it.
final keptMargin = find.byType(PageMargin, skipOffstage: false);

/// Design pages' head, in sight or kept out of it: the bar at the top of
/// its chat's view, the first a window's drag takes in it.
final designPagesHead = find
    .descendant(
      of: find.byWidgetPredicate(
        (widget) =>
            widget is MentionsFor &&
            widget.chat == DecisionsPage.designPages.id,
        skipOffstage: false,
      ),
      matching: find.byType(WindowDrag, skipOffstage: false),
    )
    .first;

/// How tall Design pages' head stands.
double headHeight(WidgetTester tester) =>
    tester.getSize(designPagesHead).height;

/// The view the decisions page's pane shows in Design pages' panel
/// ([PageViews]).
Object? pageViewShown(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(RuddrApp)),
).read(pageViewsProvider).shownOf(PagesPage.chat.id, PagesPage.id);

void main() {
  readsSemantics();

  group(
    'Given Design pages open in a desktop window beside its Decisions listing 120 decisions, and Projects shown,',
    () {
      testWidgets('when you click Chats, '
          'then its Decisions make, build and lay out none of their rows.', (
        tester,
      ) async {
        await showDesignPagesDecisions(
          tester,
          DecisionsPage.many(120),
          frame: FakeFrame(),
        );
        await showView(tester, 'Projects');

        final work = await workUnder(
          decisionsList,
          () => showView(tester, 'Chats'),
        );

        expect((work.made, work.built, work.laidOut), (0, 0, 0));
      });

      testWidgets(
        'when you click Chats, '
        "then in each frame of the switch Design pages' head stands as tall as it stood before Projects.",
        (tester) async {
          await showDesignPagesDecisions(
            tester,
            DecisionsPage.many(120),
            frame: FakeFrame(),
          );
          final stood = headHeight(tester);
          await showView(tester, 'Projects');

          await tester.tap(viewLink('Chats'));
          final heights = await eachFrame(
            tester,
            motionLimit,
            () => headHeight(tester),
          );

          expect(heights, everyElement(stood));
        },
      );

      testWidgets('when you click Chats, '
          'then midway its Decisions are fading in.', (tester) async {
        await showDesignPagesDecisions(
          tester,
          DecisionsPage.many(120),
          frame: FakeFrame(),
        );
        await showView(tester, 'Projects');

        await tester.tap(viewLink('Chats'));
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          opacityOf(tester, find.byType(PanelDecisions)),
          inExclusiveRange(0, 1),
        );
      });

      testWidgets(
        'when you click Chats, '
        "then midway Design pages' row lies between its place in Projects and its place in Chats.",
        (tester) async {
          await showDesignPagesDecisions(
            tester,
            DecisionsPage.many(120),
            frame: FakeFrame(),
          );
          await showView(tester, 'Projects');
          final inProjects = tester.getTopLeft(railRow('Design pages')).dy;

          await tester.tap(viewLink('Chats'));
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(railRow('Design pages')).dy;
          await settle(tester);

          final inChats = tester.getTopLeft(railRow('Design pages')).dy;
          expect(inChats, isNot(inProjects));
          expect(
            midway,
            inExclusiveRange(
              math.min(inChats, inProjects),
              math.max(inChats, inProjects),
            ),
          );
        },
      );

      testWidgets('when you click Chats, '
          "then within motion.md's limit the window is at rest.", (
        tester,
      ) async {
        await showDesignPagesDecisions(
          tester,
          DecisionsPage.many(120),
          frame: FakeFrame(),
        );
        await showView(tester, 'Projects');

        await tester.tap(viewLink('Chats'));
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
      });
    },
  );

  group(
    'Given Design pages open in a desktop window beside its Decisions listing 120 decisions,',
    () {
      testWidgets(
        'when you click +, '
        'then its Decisions, as they fade out, make, build and lay out none of their rows.',
        (tester) async {
          await showDesignPagesDecisions(
            tester,
            DecisionsPage.many(120),
            frame: FakeFrame(),
          );

          final work = await workUnder(decisionsList, () async {
            await chooseNewChat(tester);
            await tester.pump();
            await settle(tester);
          }, goes: true);

          expect((work.made, work.built, work.laidOut), (0, 0, 0));
        },
      );

      testWidgets(
        'when you click +, '
        "then in each frame of its fade Design pages' head stands as tall as it stood.",
        (tester) async {
          await showDesignPagesDecisions(
            tester,
            DecisionsPage.many(120),
            frame: FakeFrame(),
          );
          final stood = headHeight(tester);

          await chooseNewChat(tester);
          final heights = await eachFrame(
            tester,
            motionLimit,
            () => headHeight(tester),
          );

          expect(heights, everyElement(stood));
        },
      );

      testWidgets('when you click +, '
          'then midway its Decisions are fading out.', (tester) async {
        await showDesignPagesDecisions(
          tester,
          DecisionsPage.many(120),
          frame: FakeFrame(),
        );

        await chooseNewChat(tester);
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          opacityOf(tester, find.byType(PanelDecisions)),
          inExclusiveRange(0, 1),
        );
      });

      testWidgets(
        'when you click +, '
        "then midway Design pages' row lies between where it stood and where the new chat pushes it.",
        (tester) async {
          await showDesignPagesDecisions(
            tester,
            DecisionsPage.many(120),
            frame: FakeFrame(),
          );
          final stood = tester.getTopLeft(railRow('Design pages')).dy;

          await chooseNewChat(tester);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(railRow('Design pages')).dy;
          await settle(tester);

          final pushed = tester.getTopLeft(railRow('Design pages')).dy;
          expect(pushed, greaterThan(stood));
          expect(midway, inExclusiveRange(stood, pushed));
        },
      );

      testWidgets('when you click +, '
          "then within motion.md's limit the window is at rest.", (
        tester,
      ) async {
        await showDesignPagesDecisions(
          tester,
          DecisionsPage.many(120),
          frame: FakeFrame(),
        );

        await chooseNewChat(tester);
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
      });
    },
  );

  testWidgets(
    'Given the review docked beside Design pages, and Projects shown, '
    'when you click Chats, '
    'then its code makes, builds and lays out none of its lines.',
    (tester) async {
      await startWithReview(tester, ReviewPage.backend(), frame: FakeFrame());
      await openReviewDocked(tester);
      await showView(tester, 'Projects');

      final work = await workUnder(keptCode, () => showView(tester, 'Chats'));

      expect((work.made, work.built, work.laidOut), (0, 0, 0));
    },
  );

  testWidgets(
    'Given the review docked beside Design pages, '
    'when you click +, '
    'then its code, as it fades out, makes, builds and lays out none of its lines.',
    (tester) async {
      await startWithReview(tester, ReviewPage.backend(), frame: FakeFrame());
      await openReviewDocked(tester);

      final work = await workUnder(keptCode, () async {
        await chooseNewChat(tester);
        await tester.pump();
        await settle(tester);
      }, goes: true);

      expect((work.made, work.built, work.laidOut), (0, 0, 0));
    },
  );

  testWidgets(
    'Given the review docked beside Design pages, '
    "when you click the chat's Decisions, "
    'then its code, covered as they fade in, makes, builds and lays out none of its lines.',
    (tester) async {
      await startWithReview(tester, ReviewPage.backend(), frame: FakeFrame());
      await openReviewDocked(tester);

      final work = await workUnder(keptCode, () async {
        await tester.tap(doorTo(PanelKind.decisions));
        await tester.pump();
        await settle(tester);
      });

      expect((work.made, work.built, work.laidOut), (0, 0, 0));
    },
  );

  testWidgets(
    "Given the review docked beside Design pages, its notes going at once, and Design pages' agent's own note on lines 42 to 43, unread until its card showed, "
    'when you click +, '
    "then the note's thread in its card, as it fades out, makes, builds and lays out nothing.",
    (tester) async {
      final backend = ReviewPage.backend(
        row: ReviewPage.row.copyWith(notes: PageNotes.atOnce),
        view: reviewPageViewOf(
          ReviewPage.id,
          [onLines42To43()],
          unread: ['n2'],
        ),
      );
      await startWithReview(tester, backend, frame: FakeFrame());
      await openReviewDocked(tester);
      final read = backend.pageReads.join(' ');

      // Its messages, and not its box, whose text field builds once as the panel
      // goes still (A280's answer A).
      final work = await workUnder(
        find.descendant(
          of: find.byType(NoteCard, skipOffstage: false),
          matching: find.byType(RestsOnFoot, skipOffstage: false),
        ),
        () async {
          await chooseNewChat(tester);
          await tester.pump();
          await settle(tester);
        },
        goes: true,
      );

      expect(
        (read, work.made, work.built, work.laidOut),
        ('${(ReviewPage.id, 'n2')}', 0, 0, 0),
      );
    },
  );

  testWidgets(
    "Given the review docked beside Design pages, its notes going at once, Projects shown, and Design pages' agent's own note on lines 42 to 43 come meanwhile, "
    'when you click Chats, '
    "then the server, which hadn't read it, reads it as its card shows.",
    (tester) async {
      final backend = ReviewPage.backend(
        row: ReviewPage.row.copyWith(notes: PageNotes.atOnce),
      );
      await startWithReview(tester, backend, frame: FakeFrame());
      await openReviewDocked(tester);
      await showView(tester, 'Projects');
      backend.openAgentNote(ReviewPage.id, pageEntryOf(onLines42To43())!);
      await letPageSettle(tester);
      final readBefore = backend.pageReads.join(' ');

      await showView(tester, 'Chats');
      await letPageSettle(tester);

      expect(
        (readBefore, backend.pageReads.join(' ')),
        ('', '${(ReviewPage.id, 'n2')}'),
      );
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, and Projects shown, '
    'when you click Chats, '
    "then its pane comes back as it stood, not made anew, with the same view, from the page's keeper (L194; A283).",
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(),
        FakePageWeb(),
        frame: FakeFrame(),
      );
      await openPageIn(tester);
      final pane = tester.state(keptPagePane);
      final view = pageViewShown(tester);
      await showView(tester, 'Projects');

      await showView(tester, 'Chats');

      expect(
        (
          madeAnew: !identical(tester.state(keptPagePane), pane),
          sameView: identical(pageViewShown(tester), view),
        ),
        (madeAnew: false, sameView: true),
      );
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, and Projects shown, '
    'when you click Chats, '
    'then its first frame draws the view it had, which never left the window (A812).',
    (tester) async {
      final web = FakePageWeb();
      await startWithPage(tester, PagesPage.backend(), web, frame: FakeFrame());
      await openPageIn(tester);
      await showView(tester, 'Projects');
      await letPageSettle(tester);

      await tester.tap(viewLink('Chats'));
      await tester.pump();
      final drawn = viewOf(web.shown).evaluate().length;
      await letPageSettle(tester);

      expect((drawn: drawn, built: web.shown.mounts), (drawn: 1, built: 1));
    },
  );

  testWidgets(
    "Given the decisions page docked beside Design pages, n4's card, n1's and P9's in its margin, and Projects shown, "
    'when you click Chats, '
    'then its margin makes, builds and lays out none of its cards (A283).',
    (tester) async {
      await startWithPage(
        tester,
        twoNotesBackend(),
        webWith(),
        frame: FakeFrame(),
      );
      await openPageIn(tester);
      await openThreads(tester);
      await showView(tester, 'Projects');

      final work = await workUnder(keptMargin, () async {
        await tester.tap(viewLink('Chats'));
        await tester.pump();
        await settle(tester);
      });

      expect((work.made, work.built, work.laidOut), (0, 0, 0));
    },
  );

  testWidgets(
    "Given the decisions page docked beside Design pages, n4's card, n1's and P9's in its margin, "
    'when you click +, '
    'then its margin, as it fades out, makes, builds and lays out none of its cards.',
    (tester) async {
      await startWithPage(
        tester,
        twoNotesBackend(),
        webWith(),
        frame: FakeFrame(),
      );
      await openPageIn(tester);
      await openThreads(tester);

      final work = await workUnder(theMargin, () async {
        await chooseNewChat(tester);
        await tester.pump();
        await settle(tester);
      }, goes: true);

      expect((work.made, work.built, work.laidOut), (0, 0, 0));
    },
  );

  testWidgets(
    "Given the decisions page docked beside Design pages, Projects shown, and its agent's reply come meanwhile, "
    'when you click Chats, '
    "then the server, which heard nothing of it, hears you saw the page's reply as it shows.",
    (tester) async {
      final backend = PagesPage.backend();
      await startWithPage(tester, backend, FakePageWeb(), frame: FakeFrame());
      await openPageIn(tester);
      await showView(tester, 'Projects');
      backend
        ..agentPages = [PagesPage.page.copyWith(replyUnseen: true)]
        ..pagesSeen.clear();
      await letPageSettle(tester);
      final seenBefore = backend.pagesSeen.join(' ');

      await showView(tester, 'Chats');
      await letPageSettle(tester);

      expect(
        (seenBefore, backend.pagesSeen.contains((PagesPage.id, null))),
        ('', true),
      );
    },
  );

  group("Given P8 docked beside Design pages, its chat's state strip showing,", () {
    testWidgets(
      'when you click +, '
      "then midway the decision's bar, fading out, stands as tall as it stood.",
      (tester) async {
        await openDesignPagesWith(
          tester,
          states: {PagesPage.chat.id: QuietPage.atRest},
        );
        await showP8(tester);
        final stood = panelBarOf(tester).height;

        await chooseNewChat(tester);
        await tester.pump();
        await tester.pump(midMotion);

        expect(panelBarOf(tester).height, stood);
      },
    );

    testWidgets(
      'when you click +, '
      "then the decision's question, options and thread, as it fades out, make, build and lay out nothing.",
      (tester) async {
        await openDesignPagesWith(
          tester,
          states: {PagesPage.chat.id: QuietPage.atRest},
        );
        await showP8(tester);

        final work = await workUnder(
          find.descendant(
            of: find.byType(DecisionPane),
            matching: find.byType(FollowsFoot),
          ),
          () async {
            await chooseNewChat(tester);
            await tester.pump();
            await settle(tester);
          },
          goes: true,
        );

        expect((work.made, work.built, work.laidOut), (0, 0, 0));
      },
    );
  });

  testWidgets(
    'Given P8 docked beside Design pages, once with 2 of its decisions and once with 120, '
    'when you click + in each, '
    "then the decision's box, as it goes still, builds as many widgets with 120 decisions as with 2 (A280's answer A).",
    (tester) async {
      await showDesignPagesDecisions(tester, [
        DecisionsPage.p8,
        ...DecisionsPage.many(2),
      ], frame: FakeFrame());
      await showP8(tester);
      final withTwo = await workUnder(find.byType(DecisionFoot), () async {
        await chooseNewChat(tester);
        await tester.pump();
        await settle(tester);
      }, goes: true);
      await tester.pumpWidget(const SizedBox());
      await showDesignPagesDecisions(tester, [
        DecisionsPage.p8,
        ...DecisionsPage.many(120),
      ], frame: FakeFrame());
      await showP8(tester);

      final withMany = await workUnder(find.byType(DecisionFoot), () async {
        await chooseNewChat(tester);
        await tester.pump();
        await settle(tester);
      }, goes: true);

      expect(withMany.built, withTwo.built);
    },
  );
}
