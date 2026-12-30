import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/home.dart' show Home;
import 'package:ruddr_flutter/src/shell/chat_area.dart' show ChatArea;
import 'package:ruddr_flutter/src/widgets/section_label.dart' show SectionLabel;
import 'package:ruddr_flutter/src/shell/rail_choices.dart';

import '../phone/home_find_test.dart' show clearOf, homeGlass, typeIn;
import '../phone/projects_test.dart' show tapAndSettle;
import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_filter.dart' show KeptRailChoices, showDesktopKept;
import '../support/chat_menu.dart' show archivedFoot, archivedRowOf, railRowOf;
import '../support/fixtures.dart';
import '../support/focus.dart' show letRowsGlide, lookThrough;
import '../support/handed_view.dart';
import '../support/long_rail.dart';
import '../support/motion.dart';
import '../support/phone.dart' show phoneDrawing, setWindowSize;

// The chats' list stays where you left it, and what you open in it comes
// into sight (L641): a row you click stays under the pointer as the new chat
// you leave goes from over it; the list goes back to its top as you turn to
// Focus or to All, opens where it stood after a quit, and stays there in a
// window made narrow and wide again; and Archived's rows come into sight as
// they open.

/// Shows [backend]'s chats in a desktop window.
Future<void> showDesktop(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  await readDecisions(tester);
}

/// Opens a new chat with +, and lets its row open on top.
Future<void> openNewChat(WidgetTester tester) async {
  await tapPlus(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Clicks the row of the chat named [name], and tells how far down the
/// window its top stood before, halfway through what moves, and at rest.
Future<({double before, double midway, double after})> clickRow(
  WidgetTester tester,
  String name,
) async {
  double top() => tester.getTopLeft(railRowOf(name)).dy;
  final before = top();
  await tester.tap(railRowOf(name));
  await tester.pump();
  await tester.pump(midMotion);
  final midway = top();
  await tester.pump(motionLimit);
  await tester.pump();
  return (before: before, midway: midway, after: top());
}

/// Scrolls [list] down by [by], and lets it come to rest.
Future<void> scrollDown(WidgetTester tester, Finder list, double by) async {
  await tester.drag(list, Offset(0, -by), warnIfMissed: false);
  await settle(tester);
}

/// Makes the window [size], and lets what that moves come to rest.
Future<void> resizeWindow(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// The label of the list's part named [name].
Finder sectionNamed(String name) => find.byWidgetPredicate(
  (widget) => widget is SectionLabel && widget.text == name,
);

/// Where what [finder] finds stands in [list]'s view: whether its top is in
/// sight, and whether it's whole.
({bool top, bool whole}) sightOf(
  WidgetTester tester,
  Finder finder,
  Finder list,
) {
  final view = tester.getRect(list).inflate(.5);
  final at = tester.getRect(finder);
  final top = at.top >= view.top && at.top < view.bottom;
  return (top: top, whole: top && at.bottom <= view.bottom);
}

void main() {
  testWidgets(
    'Given 40 chats on the desktop, Task 1 the newest, and a new chat with nothing in its box open on top of them, '
    "when you click Task 3's row, "
    'then it stays where you clicked it, as the others move and after.',
    (tester) async {
      await showDesktop(tester, FakeBackend(chats: LongRail.tasks(1, 40)));
      await openNewChat(tester);

      final (:before, :midway, :after) = await clickRow(tester, 'Task 3');

      expect(midway, moreOrLessEquals(before, epsilon: 1));
      expect(after, moreOrLessEquals(before, epsilon: 1));
    },
  );

  testWidgets(
    'Given 40 chats on the desktop, Task 1 the newest, and a new chat with "Next: the empty state." in its box open on top of them, '
    "when you click Task 3's row, "
    'then it stays where you clicked it.',
    (tester) async {
      await showDesktop(tester, FakeBackend(chats: LongRail.tasks(1, 40)));
      await openNewChat(tester);
      await writeInComposer(tester, 'Next: the empty state.');

      final (:before, midway: _, :after) = await clickRow(tester, 'Task 3');

      expect(after, moreOrLessEquals(before, epsilon: 1));
    },
  );

  testWidgets(
    'Given the list grouped by project, Tasks 1 to 4 in Larch and 5 to 8 in kestrel under them, and a new chat open on top of them, '
    "when you click Task 6's row, "
    'then it stays where you clicked it.',
    (tester) async {
      final kept = KeptRailChoices();
      await kept.write(const RailChoices(grouped: true));
      await showDesktopKept(
        tester,
        FakeBackend(
          chats: [
            ...LongRail.tasks(1, 4),
            for (var n = 5; n <= 8; n++)
              LongRail.task(n, project: Projects.kestrel),
          ],
        ),
        kept,
      );
      await openNewChat(tester);

      final (:before, midway: _, :after) = await clickRow(tester, 'Task 6');

      expect(after, moreOrLessEquals(before, epsilon: 1));
    },
  );

  testWidgets(
    'Given Focus on the desktop, Tasks 1 to 4 waiting on your Allow?, and a new chat open on top of them, '
    "when you click Task 3's row, "
    'then it stays where you clicked it.',
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          chats: [for (var n = 1; n <= 4; n++) LongRail.task(n, asks: true)],
        ),
      );
      await lookThrough(tester, 'Focus');
      await openNewChat(tester);

      final (:before, midway: _, :after) = await clickRow(tester, 'Task 3');

      expect(after, moreOrLessEquals(before, epsilon: 1));
    },
  );

  testWidgets(
    'Given 40 chats on the desktop, Task 20 cut in half by the foot of their list, '
    "when the last point of the list's view is clicked, "
    'then Task 20 opens.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: LongRail.tasks(1, 40)));
      await readDecisions(tester);
      final row = railRowOf('Task 20');
      await tester.scrollUntilVisible(row, 100, scrollable: railList);
      // Laid out where that left it, before its places are read.
      await tester.pump();
      final view = tester.getRect(railList);
      final position = tester.state<ScrollableState>(railList).position;
      position.jumpTo(position.pixels + tester.getCenter(row).dy - view.bottom);
      await tester.pump();

      await tester.tapAt(view.bottomCenter - const Offset(0, 1));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(ChatArea),
          matching: find.text('Task 20'),
        ),
        findsOneWidget,
      );
    },
  );

  group(
    'Given 40 chats on the desktop, Task 1 waiting on your Allow?, the list scrolled down 600 px,',
    () {
      testWidgets('when you turn to Focus, '
          'then Needs you, its first part, is in sight.', (tester) async {
        await showDesktop(
          tester,
          FakeBackend(
            chats: [LongRail.task(1, asks: true), ...LongRail.tasks(2, 40)],
          ),
        );
        await scrollDown(tester, railList, 600);

        await lookThrough(tester, 'Focus');
        await settle(tester);

        final needsYou = sectionNamed('Needs you');
        expect(sightOf(tester, needsYou, railList).whole, isTrue);
      });

      testWidgets(
        'when you turn to Focus, scroll it down 600 px, and turn to All, '
        'then Task 1 is in sight, at the top.',
        (tester) async {
          await showDesktop(
            tester,
            FakeBackend(
              chats: [LongRail.task(1, asks: true), ...LongRail.tasks(2, 40)],
            ),
          );
          await scrollDown(tester, railList, 600);

          await lookThrough(tester, 'Focus');
          await scrollDown(tester, railList, 600);
          await lookThrough(tester, 'All');
          await settle(tester);

          expect(sightOf(tester, railRowOf('Task 1'), railList).whole, isTrue);
        },
      );
    },
  );

  testWidgets(
    'Given 40 chats on the phone, Task 1 waiting on your Allow?, the list scrolled down 20 px, All and Focus still in sight, '
    'when you turn to Focus, '
    'then the list is back at its top.',
    (tester) async {
      setWindowSize(tester, phoneDrawing);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [LongRail.task(1, asks: true), ...LongRail.tasks(2, 40)],
        ),
      );
      await readDecisions(tester);
      final position = tester.state<ScrollableState>(homeList).position;
      position.jumpTo(20);
      await settle(tester);

      await lookThrough(tester, 'Focus');
      await settle(tester);

      expect(position.pixels, 0);
    },
  );

  group('Given 40 chats on the desktop, the list scrolled down 700 px,', () {
    late FakeBackend backend;
    late FakeHandedView kept;

    setUp(() {
      backend = FakeBackend(chats: LongRail.tasks(3, 42));
      kept = FakeHandedView();
    });

    testWidgets('when Ruddr is closed and started again, '
        'then the row at the top of its view is the same, as far down it.', (
      tester,
    ) async {
      await startRuddr(tester, backend, kept: kept);
      await scrollDown(tester, railList, 700);
      final left = topRowIn(tester, railList);

      await closeRuddr(tester);
      await startRuddr(tester, backend, kept: kept);

      expect(left.name, isNot('Task 3'));
      expect(topRowIn(tester, railList), left);
    });

    testWidgets(
      'when it rests, the power goes with no goodbye, two chats come on top, and Ruddr is started again, '
      'then the row at the top of its view is the same, as far down it.',
      (tester) async {
        await startRuddr(tester, backend, kept: kept);
        await scrollDown(tester, railList, 700);
        final left = topRowIn(tester, railList);

        await letItRest(tester);
        backend.chats = LongRail.tasks(1, 42);
        await startRuddr(tester, backend, kept: kept);

        expect(topRowIn(tester, railList), left);
      },
    );

    testWidgets(
      'when Ruddr is closed and started again, and the chat at the top of its view answers you as it runs, '
      'then the list stays down there, that row gone up without it.',
      (tester) async {
        await startRuddr(tester, backend, kept: kept);
        await scrollDown(tester, railList, 700);
        final left = topRowIn(tester, railList);
        await closeRuddr(tester);
        await startRuddr(tester, backend, kept: kept);

        backend.chats = [
          for (final chat in backend.chats)
            chat.name == left.name
                ? chat.copyWith(
                    latestAt: ChatState.drawnAt,
                    newsAt: ChatState.drawnAt,
                    forYouAt: ChatState.drawnAt,
                  )
                : chat,
        ];
        await letRowsGlide(tester);

        expect(railRowOf('Task 3'), findsNothing);
        expect(railRowOf(left.name), findsNothing);
      },
    );

    testWidgets('when the window is made 500 px wide, '
        'then the row at the top of the list there is the same.', (
      tester,
    ) async {
      await startRuddr(tester, backend, kept: kept);
      await scrollDown(tester, railList, 700);
      final left = topRowIn(tester, railList);

      await resizeWindow(tester, const Size(500, 800));

      expect(topRowIn(tester, homeList).name, left.name);
    });

    testWidgets('when the window is made 500 px wide, and as wide as it was, '
        'then the row at the top of its view is the same, as far down it.', (
      tester,
    ) async {
      await startRuddr(tester, backend, kept: kept);
      await scrollDown(tester, railList, 700);
      final left = topRowIn(tester, railList);
      final wide = tester.view.physicalSize;

      await resizeWindow(tester, const Size(500, 800));
      await resizeWindow(tester, wide);

      expect(topRowIn(tester, railList), left);
    });
  });

  testWidgets('Given 40 chats on the desktop, the list at its foot, '
      'when the window is made 500 px wide and 1600 px tall, and as it was, '
      'then the row at the top of its view is the same, as far down it.', (
    tester,
  ) async {
    await startRuddr(
      tester,
      FakeBackend(chats: LongRail.tasks(1, 40)),
      kept: FakeHandedView(),
    );
    await scrollDown(tester, railList, 5000);
    final left = topRowIn(tester, railList);
    final wide = tester.view.physicalSize;

    await resizeWindow(tester, const Size(500, 1600));
    await resizeWindow(tester, wide);

    expect(topRowIn(tester, railList), left);
  });

  group(
    'Given 40 chats and 3 archived on the desktop, the list at its foot,',
    () {
      Future<void> show(WidgetTester tester) async {
        await showDesktop(
          tester,
          FakeBackend(
            chats: [...LongRail.tasks(1, 40), ...LongRail.archived(3)],
          ),
        );
        await scrollDown(tester, railList, 5000);
      }

      testWidgets('when you click Archived, '
          'then its three rows are in sight, under it.', (tester) async {
        await show(tester);

        await tester.tap(archivedFoot);
        await settle(tester);

        expect(
          [
            sightOf(tester, archivedFoot, railList).whole,
            sightOf(tester, archivedRowOf('Old 1'), railList).whole,
            sightOf(tester, archivedRowOf('Old 3'), railList).whole,
          ],
          [true, true, true],
        );
      });

      testWidgets('when you click Archived, '
          'then it glides up as its rows open, toward where it ends.', (
        tester,
      ) async {
        await show(tester);
        final stood = tester.getRect(archivedFoot).top;

        await tester.tap(archivedFoot);
        await tester.pump();
        await tester.pump(midMotion);
        // Its scroll follows what opened a frame behind.
        await tester.pump(const Duration(milliseconds: 16));
        final gliding = tester.getRect(archivedFoot).top;
        await settle(tester);
        final ended = tester.getRect(archivedFoot).top;

        expect(gliding, inExclusiveRange(ended, stood));
      });
    },
  );

  testWidgets(
    'Given 40 chats and 40 archived on the desktop, the list at its foot, '
    'when you click Archived, '
    'then it stays in sight, its first row under it.',
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          chats: [...LongRail.tasks(1, 40), ...LongRail.archived(40)],
        ),
      );
      await scrollDown(tester, railList, 5000);

      await tester.tap(archivedFoot);
      await settle(tester);

      expect(
        [
          sightOf(tester, archivedFoot, railList).whole,
          sightOf(tester, archivedRowOf('Old 1'), railList).whole,
        ],
        [true, true],
      );
    },
  );

  testWidgets(
    'Given 40 chats and 3 archived on the phone, the list at its foot, '
    'when you tap Archived, '
    "then its last row stands as far over the view's foot as Archived did, clear of the list's fade.",
    (tester) async {
      setWindowSize(tester, phoneDrawing);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [...LongRail.tasks(1, 40), ...LongRail.archived(3)],
        ),
      );
      await readDecisions(tester);
      await scrollDown(tester, homeList, 5000);
      final foot = tester.getRect(archivedFoot).bottom;

      await tester.tap(archivedFoot);
      await settle(tester);

      expect(
        tester.getRect(archivedRowOf('Old 3')).bottom,
        moreOrLessEquals(foot, epsilon: 1),
      );
    },
  );

  testWidgets(
    'Given 10 chats and 3 archived on the phone, Archived folded at the foot of the view, the list at its top, '
    "when you type 'larch' in Find, which finds them all, "
    'then the list stays at its top, though Archived opens.',
    (tester) async {
      setWindowSize(tester, phoneDrawing);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [...LongRail.tasks(1, 10), ...LongRail.archived(3)],
        ),
      );
      await readDecisions(tester);

      final before = topRowIn(tester, homeList);

      await tapAndSettle(tester, homeGlass);
      await typeIn(tester, Home, 'larch');

      expect(archivedRowOf('Old 1'), findsOneWidget);
      expect(topRowIn(tester, homeList), before);
    },
  );

  testWidgets('Given 40 chats on the phone, the list scrolled down 700 px, '
      "when you type 'larch 2' in Find, which finds none, and tap its ×, "
      'then the row at the top of its view is the same, as far down it.', (
    tester,
  ) async {
    setWindowSize(tester, phoneDrawing);
    await pumpApp(tester, backend: FakeBackend(chats: LongRail.tasks(1, 40)));
    await readDecisions(tester);
    await scrollDown(tester, homeList, 700);
    final left = topRowIn(tester, homeList);

    await tapAndSettle(tester, homeGlass);
    await typeIn(tester, Home, 'larch 2');
    await tapAndSettle(tester, clearOf(Home));

    expect(left.name, isNot('Task 1'));
    expect(topRowIn(tester, homeList), left);
  });

  testWidgets(
    'Given 40 chats on the phone, the list scrolled down 700 px, '
    "when you type 'larch' in Find, which finds them all, scroll them to their top, have a chat come on top, and tap Find's ×, "
    'then the row that was at the top of its view is there again, as far down it.',
    (tester) async {
      setWindowSize(tester, phoneDrawing);
      final backend = FakeBackend(chats: LongRail.tasks(2, 41));
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);
      await scrollDown(tester, homeList, 700);
      final left = topRowIn(tester, homeList);

      await tapAndSettle(tester, homeGlass);
      await typeIn(tester, Home, 'larch');
      await scrollDown(tester, homeList, -5000);
      backend.chats = LongRail.tasks(1, 41);
      await letRowsGlide(tester);
      await tapAndSettle(tester, clearOf(Home));

      expect(topRowIn(tester, homeList), left);
    },
  );

  testWidgets('Given 40 chats on the phone, the list at its top, '
      "when you type 'larch' in Find, which finds them all, scroll them down 700 px, and tap Find's ×, "
      'then the list is at its top.', (tester) async {
    setWindowSize(tester, phoneDrawing);
    await pumpApp(tester, backend: FakeBackend(chats: LongRail.tasks(1, 40)));
    await readDecisions(tester);
    final before = topRowIn(tester, homeList);

    await tapAndSettle(tester, homeGlass);
    await typeIn(tester, Home, 'larch');
    await scrollDown(tester, homeList, 700);
    await tapAndSettle(tester, clearOf(Home));

    expect(topRowIn(tester, homeList), before);
  });
}
