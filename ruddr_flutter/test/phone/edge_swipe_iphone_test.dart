import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/issue_screen.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/phone/threads_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart' show NameField;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/margin.dart' show ThreadCardLook;
import 'package:ruddr_flutter/src/shell/mentions.dart' show MentionChip;
import 'package:ruddr_flutter/src/shell/state_panel.dart' show StatePanel;

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/edge_swipe.dart';
import '../support/fixtures.dart';
import '../support/issues.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pair_with_pc.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/phone_issues.dart' show openLocalDatabaseOnPhone;
import '../support/quiet_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import '../support/templates.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import '../support/way_back.dart';
import 'phone_line_test.dart'
    show listShows, startOnTwoThatNameEachOther, tapItsMention, whereItWasAsked;
import 'pair_with_pc_test.dart' show phoneKeepingNothing;
import 'quick_backs_test.dart' show quick;
import 'roles_screen_test.dart'
    show on, openNewChatsRoleIn, rolesScreen, templateScreen;
import 'way_back_test.dart' show pickInKestrel;

// A swipe from the edge goes back on an iPhone, under your finger, as its ←
// does (A560; phone.md; motion.md's Phone row). By itself: the app keeps the
// platform it first drew on. Android's edge, its own Back's, is in
// edge_swipe_android_test.dart.

/// In the strip at the screen's edge, and past it, in points.
const onTheEdge = 6.0;
const offTheEdge = 40.0;

void main() {
  readsSemantics();
  final iPhone = TargetPlatformVariant.only(TargetPlatform.iOS);

  group('Given Search open from Home on an iPhone,', () {
    Future<void> start(WidgetTester tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));
      await showChat(tester, ChatState.search.id);
    }

    testWidgets(
      'when a finger takes it by the edge and moves 100 points across, '
      'then it moves 100 points with it, Home in sight under it.',
      (tester) async {
        await start(tester);
        final finger = await takeEdge(tester, from: onTheEdge);
        final taken = tester.getTopLeft(find.byType(ChatScreen)).dx;

        await finger.moveBy(const Offset(100, 0));
        await tester.pump();

        expect(
          tester.getTopLeft(find.byType(ChatScreen)).dx - taken,
          moreOrLessEquals(100, epsilon: .01),
        );
        expect(find.byType(Home), findsOneWidget);
        await finger.up();
        await settle(tester);
      },
      variant: iPhone,
    );

    Future<void> tapMore(WidgetTester tester) async {
      await tester.tapAt(tester.getCenter(find.bySemanticsLabel('More').last));
      await settle(tester);
    }

    testWidgets('when it is swiped from the edge and let go 30% across, '
        'then it comes back to its place, a step each frame.', (tester) async {
      await start(tester);
      final finger = await holdFromEdge(tester, from: onTheEdge, across: .3);

      await finger.up();
      final stands = await eachFrame(
        tester,
        motionLimit,
        () => tester.getTopLeft(find.byType(ChatScreen)).dx,
      );

      expect(stands, stepsEachFrameTo(0));
      expect(phoneShows(tester), 'Search');
    }, variant: iPhone);

    testWidgets('when it is swiped from the edge and let go 70% across, '
        'then it goes on out from there, a step each frame, and Home shows.', (
      tester,
    ) async {
      await start(tester);
      final finger = await holdFromEdge(tester, from: onTheEdge, across: .7);

      await finger.up();
      final leaves = await leavesEachFrame(tester, find.byType(ChatScreen));

      expect(leaves, fadesEachFrameAway);
      expect(leaves.first, lessThanOrEqualTo(.3 + 1e-9));
      expect(phoneShows(tester), 'Home');
    }, variant: iPhone);

    testWidgets(
      'when it is swiped from the edge all the way across, and let go there, '
      'then Home shows, and Search opens again from it.',
      (tester) async {
        await start(tester);
        final finger = await holdFromEdge(tester, from: onTheEdge, across: 1.1);
        await finger.up();
        await letPageSettle(tester);
        final home = phoneShows(tester);

        await showChat(tester, ChatState.search.id);

        expect(
          (first: home, then: acrossOf(tester, find.byType(ChatScreen))),
          (first: 'Home', then: 0),
        );
      },
      variant: iPhone,
    );

    testWidgets(
      'when it is swiped from the edge 30% across and let go there, and its ⋮ is tapped, '
      'then its menu opens.',
      (tester) async {
        await start(tester);
        final finger = await holdFromEdge(tester, from: onTheEdge, across: .3);
        await finger.up();
        await letPageSettle(tester);

        await tapMore(tester);

        expect(find.text('Rename').hitTestable(), findsOneWidget);
      },
      variant: iPhone,
    );

    testWidgets(
      'when it is swiped from the edge 30% across, then back to the edge and let go there, and its ⋮ is tapped, '
      'then its menu opens.',
      (tester) async {
        await start(tester);
        final finger = await holdFromEdge(tester, from: onTheEdge, across: .3);
        await finger.moveTo(const Offset(onTheEdge, 400));
        await tester.pump();
        await finger.up();
        await letPageSettle(tester);

        await tapMore(tester);

        expect(find.text('Rename').hitTestable(), findsOneWidget);
      },
      variant: iPhone,
    );

    testWidgets(
      'when a finger takes it by the edge and lets go before the screen has moved, and its ⋮ is tapped, '
      'then its menu opens.',
      (tester) async {
        await start(tester);
        final finger = await takeEdge(tester, from: onTheEdge);
        await finger.up();
        await letPageSettle(tester);

        await tapMore(tester);

        expect(find.text('Rename').hitTestable(), findsOneWidget);
      },
      variant: iPhone,
    );

    testWidgets('when it is flicked from the edge, 60 points across, '
        'then Home shows.', (tester) async {
      await start(tester);

      await flickFromEdge(tester, from: onTheEdge, by: 60, speed: 1200);
      await letPageSettle(tester);

      expect(phoneShows(tester), 'Home');
    }, variant: iPhone);

    testWidgets(
      'when it is swiped from the edge 70% across, and flicked back to the left, '
      'then it still shows, in its place.',
      (tester) async {
        await start(tester);
        final finger = await holdFromEdge(tester, from: onTheEdge, across: .7);

        for (var step = 1; step <= 4; step++) {
          await finger.moveBy(
            const Offset(-16, 0),
            timeStamp: Duration(milliseconds: 200 + 8 * step),
          );
        }
        await finger.up(timeStamp: const Duration(milliseconds: 234));
        await letPageSettle(tester);

        expect(
          (
            shows: phoneShows(tester),
            across: acrossOf(tester, find.byType(ChatScreen)),
          ),
          (shows: 'Search', across: 0),
        );
      },
      variant: iPhone,
    );

    testWidgets('when it is swiped 70% across from off the edge, '
        'then it never moves, and still shows.', (tester) async {
      await start(tester);

      final finger = await holdFromEdge(tester, from: offTheEdge, across: .7);
      final held = acrossOf(tester, find.byType(ChatScreen));
      await finger.up();
      await letPageSettle(tester);

      expect(
        (held: held, shows: phoneShows(tester)),
        (held: 0, shows: 'Search'),
      );
    }, variant: iPhone);

    testWidgets(
      'when its words are half written, and it is swiped from the edge and let go 30% across, '
      'then its box still holds them, and the keyboard.',
      (tester) async {
        await start(tester);
        await tester.enterText(
          find.descendant(
            of: find.byType(ChatScreen),
            matching: find.byType(EditableText),
          ),
          'Half a thought',
        );
        await tester.pump();

        final finger = await holdFromEdge(tester, from: onTheEdge, across: .3);
        await finger.up();
        await settle(tester);

        expect(find.text('Half a thought'), findsOneWidget);
        expect(tester.testTextInput.isVisible, isTrue);
      },
      variant: iPhone,
    );

    testWidgets(
      'when its ⋮ is open in a sheet, and it is swiped from the edge 70% across, '
      'then the sheet stays, and Search under it.',
      (tester) async {
        await start(tester);
        await tester.tap(find.bySemanticsLabel('More').hitTestable());
        await settle(tester);

        final finger = await holdFromEdge(tester, from: onTheEdge, across: .7);
        await finger.up();
        await settle(tester);

        expect(find.text('Rename'), findsOneWidget);
        expect(phoneShows(tester), 'Search');
      },
      variant: iPhone,
    );

    testWidgets(
      'when the system asks for no animations, and it is swiped from the edge and let go 70% across, '
      'then Home shows two frames after, and nothing moves.',
      (tester) async {
        await start(tester);
        setReducedMotion(tester);
        await tester.pump();
        final finger = await holdFromEdge(tester, from: onTheEdge, across: .7);

        await finger.up();
        await tester.pump();
        await tester.pump();

        expect(find.byType(ChatScreen), findsNothing);
        expect(moving(tester), isFalse);
      },
      variant: iPhone,
    );
  });

  group('Given Retry fix open from Search on an iPhone, Search from Home,', () {
    Future<void> start(WidgetTester tester) async {
      await startOnTwoThatNameEachOther(tester);
      await showChat(tester, ChatState.search.id);
      await tapItsMention(tester);
    }

    testWidgets('when it is flicked from the edge, '
        'then Search shows.', (tester) async {
      await start(tester);

      await flickFromEdge(tester, from: onTheEdge, by: 60, speed: 1200);
      await letPageSettle(tester);

      expect(phoneShows(tester), 'Search');
    }, variant: iPhone);

    testWidgets('when it is flicked from the edge twice, 120 ms apart, '
        'then Home shows.', (tester) async {
      await start(tester);

      await flickFromEdge(tester, from: onTheEdge, by: 60, speed: 1200);
      await passFrames(tester, quick);
      await flickFromEdge(tester, from: onTheEdge, by: 60, speed: 1200);
      await letPageSettle(tester);

      expect(phoneShows(tester), 'Home');
    }, variant: iPhone);
  });

  testWidgets('Given Search open on an iPhone, naming Retry fix, '
      "when Retry fix's chip is tapped, and a finger takes it by the edge as it slides in, then lets it go 70% across, "
      'then it moves from where it stood, and Search shows.', (tester) async {
    await startOnTwoThatNameEachOther(tester);
    await showChat(tester, ChatState.search.id);
    final retryFix = find.byWidgetPredicate(
      (widget) => widget is ChatScreen && widget.chat == ChatState.retryFix.id,
    );
    await tester.tap(find.byType(MentionChip).hitTestable());
    await passFrames(tester, const Duration(milliseconds: 48));
    final came = acrossOf(tester, retryFix)!;

    final finger = await takeEdge(tester, from: onTheEdge);
    final taken = acrossOf(tester, retryFix)!;
    await finger.moveBy(Offset(screenWidth(tester) * .7, 0));
    await tester.pump();
    await finger.up();
    await letPageSettle(tester);

    expect(came, greaterThan(0));
    expect(taken, inInclusiveRange(0, came));
    expect(phoneShows(tester), 'Search');
  }, variant: iPhone);

  testWidgets('Given Home on an iPhone, '
      'when a finger swipes from its edge 70% across, '
      'then Home still shows, in its place.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));
    await settle(tester);

    final finger = await holdFromEdge(tester, from: onTheEdge, across: .7);
    final held = acrossOf(tester, find.byType(Home));
    await finger.up();
    await settle(tester);

    expect((held: held, shows: phoneShows(tester)), (held: 0, shows: 'Home'));
  }, variant: iPhone);

  group("Given Round 2's state open over its thread on an iPhone,", () {
    Future<void> start(WidgetTester tester) async {
      await showRound2OnPhone(tester, QuietPage.backend());
      await openState(tester);
    }

    testWidgets(
      'when it is swiped from the edge 70% across, '
      'then its chat stands still under the finger, and once let go, its state closes, as ← does.',
      (tester) async {
        await start(tester);

        final finger = await holdFromEdge(tester, from: onTheEdge, across: .7);
        final held = acrossOf(tester, find.byType(ChatScreen));
        await finger.up();
        await letPageSettle(tester);

        expect(held, 0);
        expect(find.byType(StatePanel), findsNothing);
        expect(find.byType(ChatScreen), findsOneWidget);
      },
      variant: iPhone,
    );

    testWidgets('when it is swiped from the edge and let go 30% across, '
        'then its state stays open.', (tester) async {
      await start(tester);

      final finger = await holdFromEdge(tester, from: onTheEdge, across: .3);
      await finger.up();
      await letPageSettle(tester);

      expect(find.byType(StatePanel), findsOneWidget);
    }, variant: iPhone);
  });

  testWidgets(
    "Given the decisions page open from Design pages' chat on an iPhone, its threads up in its sheet, "
    'when it is swiped from the edge 70% across and let go, '
    "then it follows the finger, and the chat it was opened from shows, as ← leaves it from any depth.",
    (tester) async {
      await startPhoneWithPage(tester, PagesPage.backend(), FakePageWeb());
      await showChat(tester, PagesPage.chat.id);
      await tapAndSettle(tester, find.text('Open page'));
      await openThreads(tester);

      final finger = await holdFromEdge(tester, from: onTheEdge, across: .7);
      final held = acrossOf(tester, find.byType(PageScreen));
      await finger.up();
      await letPageSettle(tester);

      expect(held, greaterThan(.5));
      expect(phoneShows(tester), 'Design pages');
    },
    variant: iPhone,
  );

  testWidgets(
    "Given P8 open from kestrel's Decisions on an iPhone, and Design pages over it from its title, "
    'when the chat is flicked from the edge, and P8 swiped 70% across 120 ms later and let go, '
    "then P8 goes on out from the finger, a step each frame, and kestrel's Decisions show.",
    (tester) async {
      await pickInKestrel(tester, DecisionsPage.backend(), 'P8');
      await tapAndSettle(tester, whereItWasAsked);

      await flickFromEdge(tester, from: onTheEdge, by: 60, speed: 1200);
      await passFrames(tester, quick);
      final finger = await holdFromEdge(tester, from: onTheEdge, across: .7);
      await finger.up();
      final leaves = await leavesEachFrame(tester, find.byType(DecisionScreen));

      expect(leaves, fadesEachFrameAway);
      expect(phoneShows(tester), "kestrel's Decisions");
    },
    variant: iPhone,
  );

  group("Given P13 open from its card in Design pages' chat on an iPhone,", () {
    Future<void> start(WidgetTester tester) async {
      await showHome(
        tester,
        PhoneDecisionPage.backend(
          threads: {
            DecisionsPage.designPages.id: PhoneDecisionPage.designPagesThread,
          },
        ),
      );
      await showChat(tester, DecisionsPage.designPages.id);
      await tapAndSettle(tester, find.text('Open decision'));
    }

    testWidgets(
      'when its second option shows, and it is flicked from the edge, '
      'then the chat shows, as ← leaves P13 from any of its pages.',
      (tester) async {
        await start(tester);
        await swipeToOption(tester, pages: 2);

        await flickFromEdge(tester, from: onTheEdge, by: 60, speed: 1200);
        await letPageSettle(tester);

        expect(phoneShows(tester), 'Design pages');
      },
      variant: iPhone,
    );

    testWidgets(
      'when it is flicked to the left from its edge, '
      'then its pages turn to its first option, and P13 stays in its place.',
      (tester) async {
        await start(tester);

        await flickFromEdge(tester, from: 18, by: -300, speed: 1200);
        await settle(tester);

        expect(answerButton.hitTestable(), findsOneWidget);
        expect(phoneShows(tester), 'P13');
      },
      variant: iPhone,
    );
  });

  testWidgets(
    "Given picker.dart open from its review's list on an iPhone, "
    'when it is swiped from the edge 70% across and let go, '
    'then the review stands still under the finger, and its list shows, as ← does.',
    (tester) async {
      await openReviewOnPhone(tester, ReviewPage.backend());
      await openOnPhone(tester, 'picker.dart');

      final finger = await holdFromEdge(tester, from: onTheEdge, across: .7);
      final held = acrossOf(tester, theReview);
      await finger.up();
      await letPageSettle(tester);

      expect(held, 0);
      expect(
        (shows: phoneShows(tester), list: listShows()),
        (shows: 'a review', list: true),
      );
    },
    variant: iPhone,
  );

  testWidgets(
    "Given Pause beside the name open among Design pages' Threads on an iPhone, "
    'when it is swiped from the edge 70% across and let go, '
    'then the screen stands still under the finger, and the thread folds back among the others, as ← does.',
    (tester) async {
      await startThreadedPhone(tester, Threaded.backend());
      await goThrough(tester, PanelKind.threads);
      await tapThenSettle(tester, cardOf(Threaded.pause));

      final finger = await holdFromEdge(tester, from: onTheEdge, across: .7);
      final held = acrossOf(tester, find.byType(ThreadsScreen));
      await finger.up();
      await settle(tester);

      expect(
        (
          held: held,
          shows: phoneShows(tester),
          looks: lookOf(tester, Threaded.pause),
        ),
        (held: 0, shows: 'threads', looks: ThreadCardLook.line),
      );
    },
    variant: iPhone,
  );

  testWidgets(
    "Given a new role's name being written in Roles and teams on an iPhone, "
    'when it is swiped from the edge 70% across and let go, '
    'then the lists stand still under the finger, and the field goes, as ← does.',
    (tester) async {
      await openNewChatsRoleIn(
        tester,
        TemplatesPage.backend(),
        project: Projects.pebbleSync.name,
      );
      await pickInRole(tester, 'Roles and teams…');
      await tester.tap(on(rolesScreen, iconButtonSaying('New role')));
      await settle(tester);

      final finger = await holdFromEdge(tester, from: onTheEdge, across: .7);
      final held = acrossOf(tester, rolesScreen);
      await finger.up();
      await settle(tester);

      expect(
        (
          held: held,
          field: find.byType(NameField).evaluate().length,
          lists: rolesScreen.hitTestable().evaluate().length,
        ),
        (held: 0, field: 0, lists: 1),
      );
    },
    variant: iPhone,
  );

  testWidgets(
    'Given the implementer open from Roles and teams on an iPhone, those from a new chat, '
    'when it is flicked from the edge twice, 120 ms apart, '
    'then both are gone, and the new chat shows.',
    (tester) async {
      await openNewChatsRoleIn(
        tester,
        TemplatesPage.backend(),
        project: Projects.pebbleSync.name,
      );
      await pickInRole(tester, 'Roles and teams…');
      await tester.tap(on(rolesScreen, find.text('implementer')));
      await settle(tester);

      await flickFromEdge(tester, from: onTheEdge, by: 60, speed: 1200);
      await passFrames(tester, quick);
      await flickFromEdge(tester, from: onTheEdge, by: 60, speed: 1200);
      await letPageSettle(tester);

      expect(
        (
          role: templateScreen.evaluate().length,
          lists: rolesScreen.evaluate().length,
          newChat: find.byType(ChatScreen).hitTestable().evaluate().length,
        ),
        (role: 0, lists: 0, newChat: 1),
      );
    },
    variant: iPhone,
  );

  testWidgets("Given #6150 open from harbor's Issues on an iPhone, "
      'when it is swiped from the edge 70% across and let go, '
      'then it follows the finger, and the list shows.', (tester) async {
    await openLocalDatabaseOnPhone(tester, HarborIssues.backend());

    final finger = await holdFromEdge(tester, from: onTheEdge, across: .7);
    final held = acrossOf(tester, find.byType(IssueScreen));
    await finger.up();
    await letPageSettle(tester);

    expect(held, greaterThan(.5));
    expect(phoneShows(tester), "harbor's Issues");
  }, variant: iPhone);

  group(
    'Given an iPhone that keeps nothing, Type it open over Pair with your PC,',
    () {
      Future<void> start(WidgetTester tester) async {
        await showPairingPhone(
          tester,
          phoneKeepingNothing(),
          scanner: StillScanner(),
        );
        await tapAndSlide(tester, find.text('Type it instead'));
      }

      testWidgets('when it is flicked from the edge, '
          'then Pair with your PC shows.', (tester) async {
        await start(tester);

        await flickFromEdge(tester, from: onTheEdge, by: 60, speed: 1200);
        await settle(tester);

        expect(find.byType(TypeItScreen), findsNothing);
        expect(find.byType(PairWithPcScreen), findsOneWidget);
      }, variant: iPhone);

      testWidgets(
        'when it is flicked from the edge twice, 120 ms apart, '
        'then Type it is gone, and Pair with your PC shows, which goes nowhere back.',
        (tester) async {
          await start(tester);

          await flickFromEdge(tester, from: onTheEdge, by: 60, speed: 1200);
          await passFrames(tester, quick);
          await flickFromEdge(tester, from: onTheEdge, by: 60, speed: 1200);
          await settle(tester);

          expect(find.byType(TypeItScreen), findsNothing);
          expect(find.text('Type it instead').hitTestable(), findsOneWidget);
        },
        variant: iPhone,
      );
    },
  );
}
