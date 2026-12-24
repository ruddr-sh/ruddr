import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/chat_filter.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/rail_choices.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';

import '../support/app.dart';
import '../support/captures.dart' show windowRectOf;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

// A swipe across the phone's Home moves to the next view, All ⇆ Focus ⇆
// Projects (phone.md, *A swipe across Home's list moves to the next view*;
// design page 51, *The phone's Home*): the lens's raised ground and the
// head's titles follow the finger, then settle as motion.md says. A swipe
// from the screen's edge stays Android's back, and a scroll stays the
// list's. Home's ⋮ went (small/p2 A).

/// Starts the app on the phone, on Home's All, with [chats], the drawing's
/// unless given.
Future<void> startOnHome(WidgetTester tester, {List<Chat>? chats}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: FakeBackend(chats: chats ?? ChatState.atRest));
  await settle(tester);
}

/// Twenty resting chats a minute apart, more than Home shows at once.
final twentyChats = [
  for (var index = 1; index <= 20; index++)
    Chat(
      id: ChatId(index),
      name: 'Check $index',
      project: 'kestrel',
      folder: '~/code/kestrel',
      seed: 'check-$index',
      latest: 'Round $index of the review is up.',
      latestAt: ChatState.drawnAt.subtract(Duration(minutes: index)),
    ),
];

/// Taps [label], a lens or a view's title, and waits out what it moves.
Future<void> tapView(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).first);
  await settle(tester);
}

/// The view Home shows: All, Focus or Projects.
String viewShown(WidgetTester tester) {
  final views = ProviderScope.containerOf(tester.element(find.byType(Home)));
  if (views.read(railProvider).view == RailView.projects) return 'Projects';
  return views.read(railChoicesProvider).lens == ChatsLens.focus
      ? 'Focus'
      : 'All';
}

/// Where a swipe across Home's list starts: near its right side for one to
/// the left, and near its left for one to the right, clear of the screen's
/// edges.
Offset swipeStart(WidgetTester tester, {required bool left}) {
  // One with no rows to show takes no room of the list's scroll.
  final list = windowRectOf(tester, find.byType(ChatList, skipOffstage: false));
  return Offset(screenWidth(tester) * (left ? .85 : .15), list.center.dy);
}

/// How far Home's list has scrolled from its top, in logical pixels.
double listScrolled(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.ancestor(
        of: find.byType(ChatList, skipOffstage: false),
        matching: find.byType(Scrollable),
      ),
    )
    .position
    .pixels;

/// The width of the phone's screen, in the window's points.
double screenWidth(WidgetTester tester) =>
    tester.view.physicalSize.width / tester.view.devicePixelRatio;

/// Drags a finger across Home's list by [across] of the screen's width, to
/// the left for a negative one, as slowly as a swipe that isn't flung, and
/// lets it go.
Future<void> swipeAcross(WidgetTester tester, double across) async {
  final finger = await holdAcross(tester, across);
  await finger.up();
  await settle(tester);
}

/// Puts a finger on Home's list and moves it by [across] of the screen's
/// width, to the left for a negative one, holding it there.
Future<TestGesture> holdAcross(WidgetTester tester, double across) async {
  final width = screenWidth(tester);
  final finger = await tester.startGesture(
    swipeStart(tester, left: across < 0),
  );
  // Past the touch's slop first, so that the swipe takes the rest.
  final slop = across < 0 ? -20.0 : 20.0;
  await finger.moveBy(Offset(slop, 0));
  await finger.moveBy(Offset(across * width - slop, 0));
  await tester.pump();
  return finger;
}

/// The middle of the lens's raised ground, across.
double groundAt(WidgetTester tester) => tester
    .getCenter(
      find.descendant(
        of: find.byType(LensTabs),
        matching: find.byType(TabMark),
      ),
    )
    .dx;

/// The middle of the lens [label], across.
double lensAt(WidgetTester tester, String label) => tester
    .getCenter(
      find.descendant(of: find.byType(LensTabs), matching: find.text(label)),
    )
    .dx;

/// The ink of the head's title [label].
Color titleInk(WidgetTester tester, String label) => tester
    .widget<Text>(
      find.descendant(of: find.byType(PhoneAppBar), matching: find.text(label)),
    )
    .style!
    .color!;

void main() {
  group("Given the phone's Home on All,", () {
    testWidgets('when its list is swiped left past half the screen, '
        'then Home shows Focus.', (tester) async {
      await startOnHome(tester);

      await swipeAcross(tester, -.7);

      expect(viewShown(tester), 'Focus');
    });

    testWidgets(
      'when its list is swiped left a quarter of the screen and let go, '
      'then Home settles back on All, the raised ground on All.',
      (tester) async {
        await startOnHome(tester);

        await swipeAcross(tester, -.25);

        expect(
          (
            view: viewShown(tester),
            groundOnAll: (groundAt(tester) - lensAt(tester, 'All')).abs() < .5,
          ),
          (view: 'All', groundOnAll: true),
        );
      },
    );

    testWidgets('when its list is flicked left a fifth of the screen, fast, '
        'then Home shows Focus.', (tester) async {
      await startOnHome(tester);

      await tester.flingFrom(
        swipeStart(tester, left: true),
        Offset(-.2 * screenWidth(tester), 0),
        1500,
      );
      await settle(tester);

      expect(viewShown(tester), 'Focus');
    });

    testWidgets('when its list is swiped right past half the screen, '
        'then Home stays on All.', (tester) async {
      await startOnHome(tester);

      await swipeAcross(tester, .7);

      expect(viewShown(tester), 'All');
    });

    testWidgets(
      'when its list is held a third of the screen to the left, '
      "then the lens's raised ground stands between All and Focus, nearer All.",
      (tester) async {
        await startOnHome(tester);

        final finger = await holdAcross(tester, -1 / 3);
        final held = groundAt(tester);
        await finger.up();
        await settle(tester);

        final (all, focus) = (lensAt(tester, 'All'), lensAt(tester, 'Focus'));
        expect(
          (
            between: all < held && held < focus,
            nearerAll: held < (all + focus) / 2,
          ),
          (between: true, nearerAll: true),
        );
      },
    );

    testWidgets(
      'when its list is held seven tenths of the screen to the left, then let go, '
      'then the raised ground goes on from where it was let go to Focus over the motion, standing on Focus within its limit.',
      (tester) async {
        await startOnHome(tester);
        final finger = await holdAcross(tester, -.7);
        final letGo = groundAt(tester);

        await finger.up();
        await tester.pump();
        await tester.pump(midMotion);
        final midway = groundAt(tester);
        await tester.pump(motionLimit - midMotion);
        final atLimit = groundAt(tester);
        await settle(tester);

        expect(
          (
            goesOn: letGo < midway && midway < atLimit,
            view: viewShown(tester),
            atRest: (atLimit - groundAt(tester)).abs() < .5,
          ),
          (goesOn: true, view: 'Focus', atRest: true),
        );
      },
    );

    testWidgets(
      "when its list is swiped left from the screen's right edge, where Android's back gesture is, past half the screen, "
      'then Home stays on All.',
      (tester) async {
        await startOnHome(tester);
        tester.view.systemGestureInsets = const FakeViewPadding(right: 24);
        addTearDown(tester.view.resetSystemGestureInsets);
        await tester.pump();
        final width = screenWidth(tester);
        final list = windowRectOf(tester, find.byType(ChatList));

        final finger = await tester.startGesture(
          Offset(width - 10, list.center.dy),
        );
        await finger.moveBy(const Offset(-20, 0));
        await finger.moveBy(Offset(-.7 * width, 0));
        await finger.up();
        await settle(tester);

        expect(viewShown(tester), 'All');
      },
    );

    testWidgets('when Home shows, '
        'then its head holds the filter, Bring in and +, and no ⋮.', (
      tester,
    ) async {
      await startOnHome(tester);

      final head = find.byType(PhoneAppBar);
      expect(
        (
          filter: find
              .descendant(of: head, matching: find.byType(ChatFilter))
              .evaluate()
              .length,
          bringIn: find
              .descendant(of: head, matching: railBringIn)
              .evaluate()
              .length,
          plus: find
              .descendant(of: head, matching: plusButton)
              .evaluate()
              .length,
          more: find
              .descendant(
                of: head,
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is IconButtonGhost && widget.label == 'More',
                ),
              )
              .evaluate()
              .length,
        ),
        (filter: 1, bringIn: 1, plus: 1, more: 0),
      );
    });
  });

  testWidgets(
    "Given twenty chats on the phone's Home, on All, at the list's top, "
    'when its list is dragged up, drifting left more than half the screen as it goes, '
    'then the list scrolls, Home staying on All.',
    (tester) async {
      await startOnHome(tester, chats: twentyChats);
      final top = listScrolled(tester);

      await tester.timedDragFrom(
        swipeStart(tester, left: true),
        Offset(-.6 * screenWidth(tester), -600),
        const Duration(milliseconds: 600),
      );
      await settle(tester);

      expect(
        (top: top, scrolled: listScrolled(tester) > 0, view: viewShown(tester)),
        (top: 0.0, scrolled: true, view: 'All'),
      );
    },
  );

  group("Given the phone's Home on Focus,", () {
    testWidgets('when its list is swiped left past half the screen, '
        'then Home shows Projects.', (tester) async {
      await startOnHome(tester);
      await tapView(tester, 'Focus');

      await swipeAcross(tester, -.7);

      expect(viewShown(tester), 'Projects');
    });

    testWidgets('when its list is swiped right past half the screen, '
        'then Home shows All.', (tester) async {
      await startOnHome(tester);
      await tapView(tester, 'Focus');

      await swipeAcross(tester, .7);

      expect(viewShown(tester), 'All');
    });

    testWidgets(
      'when its list is held halfway to the left, '
      "then the head's Chats and Projects each stand in an ink between the muted one and the ink.",
      (tester) async {
        await startOnHome(tester);
        await tapView(tester, 'Focus');
        final palette = Palette.of(tester.element(find.byType(Home)));

        final finger = await holdAcross(tester, -.5);
        final inks = (
          chats: titleInk(tester, 'Chats'),
          projects: titleInk(tester, 'Projects'),
        );
        await finger.up();
        await settle(tester);

        expect(
          (
            chats: inks.chats != palette.ink && inks.chats != palette.ink3,
            projects:
                inks.projects != palette.ink && inks.projects != palette.ink3,
          ),
          (chats: true, projects: true),
        );
      },
    );
  });

  testWidgets("Given the phone's Home on Projects, "
      'when its list is swiped right past half the screen, '
      'then Home shows Focus.', (tester) async {
    await startOnHome(tester);
    await tapView(tester, 'Projects');

    await swipeAcross(tester, .7);

    expect(viewShown(tester), 'Focus');
  });
}
