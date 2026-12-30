import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show AppExitResponse;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell.dart' show Shell;
import 'package:ruddr_flutter/src/shell/calls.dart' show placeAgain;
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/mac_window.dart';
import 'package:ruddr_flutter/src/shell/pause.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show railProvider;
import 'package:ruddr_flutter/src/shell/reopen.dart' show ReopenButton;
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart'
    show systemNotificationsProvider;
import 'package:ruddr_flutter/src/shell/title_bar.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart' show WhatsNewSheet;
import 'package:ruddr_flutter/src/shell/window_bar.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/calls.dart'
    show CallsPage, FakeNotifications, containerOf, shownAs;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/heads.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'window_frame_test.dart' show answerScreens, answerWindow, windowChannel;

// A Mac's window (platform.md, *A Mac's window*; mac-window/p1 A): macOS's
// own lights stand over the head at the window's top left, which begins
// after them, and at the window's edge in full screen, where macOS takes
// them away; no head there ends in Windows' buttons; an empty part of one
// moves the window, and a double click there is the Mac's own; the red
// light closes the window and leaves the app running. Windows' window
// beside it stays as it was.

/// How far macOS's lights reach from the window's left edge, in a window
/// with a unified toolbar, as macOS 27.0.1 places them.
const lights = 79.0;

/// A Mac's app, and Windows'.
final onAMac = TargetPlatformVariant.only(TargetPlatform.macOS);
final onWindows = TargetPlatformVariant.only(TargetPlatform.windows);

/// The list's head, the row at the window's top left.
Finder get listHead =>
    find.descendant(of: find.byType(Rail), matching: find.byType(WindowDrag));

/// The open chat's head.
Finder get chatHead => find.descendant(
  of: find.byType(ChatArea),
  matching: find.byType(WindowDrag),
);

/// The side panel's head: a page's and a review's too.
Finder get panelHead => find.descendant(
  of: find.byType(SidePanelView),
  matching: find.byType(WindowDrag),
);

/// The button in [head] that [glyph] draws.
Finder buttonIn(Finder head, GlyphData glyph) =>
    find.descendant(of: head, matching: findGlyph(glyph));

/// Where what [head] draws begins, from the window's left edge.
double startOf(WidgetTester tester, Finder head) =>
    drawnUnder(tester.element(head)).map((each) => each.left).reduce(math.min);

/// Where what [head] draws ends, from the window's left edge.
double endOf(WidgetTester tester, Finder head) =>
    drawnUnder(tester.element(head)).map((each) => each.right).reduce(math.max);

/// How far before the window's buttons [end] is in Windows' window, which
/// [open] opens in its frame and which then goes: what a Mac keeps before
/// the window's edge.
Future<double> beforeWindowsButtons(
  WidgetTester tester, {
  required Future<void> Function(FakeFrame frame) open,
  required double Function() end,
}) async {
  await open(FakeFrame());
  final before = tester.getRect(find.byType(WindowButtons)).left - end();
  await tester.pumpWidget(const SizedBox.shrink());
  return before;
}

/// Where Reopen ends, from the window's left edge.
double reopenEnd(WidgetTester tester) =>
    tester.getRect(find.byType(ReopenButton)).right;

/// Where the panel's head's Close ends, from the window's left edge.
double closeEnd(WidgetTester tester) =>
    tester.getRect(buttonIn(panelHead, Glyphs.x)).right;

/// The middle of the widest part of [head] where nothing is drawn.
Offset emptyIn(WidgetTester tester, Finder head) =>
    emptyUnder(tester.element(head));

/// Starts the app in [frame], a desktop window as wide as a drawing, on
/// chats at rest, with any other [overrides].
Future<void> startOnChats(
  WidgetTester tester, {
  required FakeFrame frame,
  FakeBackend? backend,
  Size size = desktopDrawing,
  List<Override> overrides = const [],
}) async {
  setWindowSize(tester, size);
  await pumpApp(
    tester,
    backend: backend ?? FakeBackend(chats: ChatState.atRest),
    frame: frame,
    overrides: overrides,
  );
  await settle(tester);
}

/// Starts the app in [frame] with Design pages open, and gives its page the
/// whole window.
Future<void> openPageWhole(
  WidgetTester tester, {
  required FakeFrame frame,
  List<Override> overrides = const [],
}) async {
  await startWithPage(
    tester,
    PagesPage.backend(),
    FakePageWeb(),
    frame: frame,
    overrides: overrides,
  );
  await openPageExpanded(tester);
}

/// Starts the app in [frame] with Design pages open, and gives its review
/// the whole window.
Future<void> openReviewWhole(
  WidgetTester tester, {
  required FakeFrame frame,
  List<Override> overrides = const [],
}) async {
  await startWithReview(
    tester,
    ReviewPage.backend(),
    frame: frame,
    overrides: overrides,
  );
  await openReviewExpanded(tester);
}

/// Has macOS take the lights of [frame]'s window away, as it enters full
/// screen, and waits out what that moves.
Future<void> enterFullScreen(WidgetTester tester, FakeFrame frame) async {
  frame.lights!.value = 0;
  await tester.pump();
  await settle(tester);
}

/// Drags the mouse from [from] by 120 pixels to the right and 40 down, and
/// lets go.
Future<void> dragFrom(WidgetTester tester, Offset from) async {
  await tester.dragFrom(
    from,
    const Offset(120, 40),
    kind: PointerDeviceKind.mouse,
  );
  await letPageSettle(tester);
}

/// Double-clicks [at].
Future<void> doubleClick(WidgetTester tester, Offset at) async {
  await tester.tapAt(at, kind: PointerDeviceKind.mouse);
  await tester.pump(kDoubleTapMinTime);
  await tester.tapAt(at, kind: PointerDeviceKind.mouse);
  await tester.pump(kDoubleTapTimeout);
}

/// The app in a Mac's window, as a test holds it.
typedef MacApp = ({
  FakeFrame frame,
  FakeBackend backend,
  FakeNotifications notifications,
});

/// The app in a Mac's window behind, with Search open.
final behindOnSearch = AppPlace(
  platform: TargetPlatform.macOS,
  front: false,
  chat: ChatState.search.id,
  reads: [conversationNamed(ChatState.search.id.value)],
);

/// Starts the app in a Mac's window in front, and opens Search.
Future<MacApp> openSearchInFront(WidgetTester tester) async {
  final mac = (
    frame: FakeFrame(lights: lights),
    backend: FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    ),
    notifications: FakeNotifications(),
  );
  addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
  await moveAppTo(tester, AppLifecycleState.resumed);
  await startOnChats(
    tester,
    frame: mac.frame,
    backend: mac.backend,
    overrides: [
      systemNotificationsProvider.overrideWithValue(mac.notifications),
    ],
  );
  await showChat(tester, ChatState.search.id);
  return mac;
}

/// Has the red light close [frame]'s window: it loses the focus and macOS
/// hides it, both before the app draws another frame.
Future<void> closeWindow(WidgetTester tester, FakeFrame frame) async {
  frame.focused.value = false;
  await moveAppTo(tester, AppLifecycleState.hidden);
  await tester.idle();
}

/// Presses ⌘Q as the Mac does, which finds the key in the app's menu
/// (macos/Runner's MainMenu.xib): its `terminate:` asks the app whether it
/// may quit, and this gives the app's answer; null when no item of the menu
/// has the key, and nothing happens.
Future<AppExitResponse?> pressCommandQ(WidgetTester tester) async {
  final menu = File('macos/Runner/Base.lproj/MainMenu.xib').readAsStringSync();
  final action = RegExp(
    r'<menuItem [^>]*keyEquivalent="q"[^>]*>\s*<connections>\s*'
    r'<action selector="([^"]+)"',
  ).firstMatch(menu)?.group(1);
  if (action != 'terminate:') return null;
  return tester.binding.handleRequestAppExit();
}

void main() {
  group("Given a Mac's window with its lights over the list,", () {
    testWidgets('when the app starts, '
        "then the list's head begins after them.", (tester) async {
      await startOnChats(tester, frame: FakeFrame(lights: lights));

      expect(startOf(tester, listHead), greaterThan(lights));
    }, variant: onAMac);

    testWidgets(
      'when it enters full screen, '
      "then the list's head begins where the window does, as far from the edge as it stood from the lights.",
      (tester) async {
        final frame = FakeFrame(lights: lights);
        await startOnChats(tester, frame: frame);
        final before = startOf(tester, listHead);

        await enterFullScreen(tester, frame);

        expect(
          startOf(tester, listHead),
          moreOrLessEquals(before - lights, epsilon: .01),
        );
      },
      variant: onAMac,
    );

    testWidgets('when it enters full screen, '
        "then the list's head is on its way to the edge midway.", (
      tester,
    ) async {
      final frame = FakeFrame(lights: lights);
      await startOnChats(tester, frame: frame);
      final before = startOf(tester, listHead);

      frame.lights!.value = 0;
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        startOf(tester, listHead),
        allOf(lessThan(before), greaterThan(before - lights)),
      );
    }, variant: onAMac);

    testWidgets('when it enters full screen, '
        "then the list's head is at the edge within motion.md's limit.", (
      tester,
    ) async {
      final frame = FakeFrame(lights: lights);
      await startOnChats(tester, frame: frame);

      frame.lights!.value = 0;
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(startOf(tester, listHead), lessThan(lights));
    }, variant: onAMac);

    testWidgets('when the app starts with the list at its narrowest, '
        "then its head's name and buttons stand apart inside it.", (
      tester,
    ) async {
      await startOnChats(
        tester,
        frame: FakeFrame(
          lights: lights,
          sideWidths: const SideWidths(rail: SideWidths.railLeast),
        ),
      );

      final head = tester.getRect(listHead);
      final name = tester.getRect(
        find.descendant(of: listHead, matching: find.text('ruddr')),
      );
      final plus = tester.getRect(buttonIn(listHead, Glyphs.plus));
      expect(tester.takeException(), isNull);
      expect(name.right, lessThan(plus.left));
      expect(plus.right, lessThanOrEqualTo(head.right));
    }, variant: onAMac);

    testWidgets("when an empty part of the list's head is dragged, "
        'then the window is asked to follow the pointer.', (tester) async {
      final frame = FakeFrame(lights: lights);
      await startOnChats(tester, frame: frame);

      await dragFrom(tester, emptyIn(tester, listHead));

      expect(frame.calls, [FrameCall.startDragging]);
    }, variant: onAMac);

    testWidgets("when Ruddr's name in the list's head is pressed, "
        'then Changes opens.', (tester) async {
      await startOnChats(tester, frame: FakeFrame(lights: lights));

      await tester.tap(
        find.descendant(of: listHead, matching: find.text('ruddr')),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);

      expect(
        tester.widget<WhatsNewSheet>(find.byType(WhatsNewSheet)).all,
        isTrue,
      );
    }, variant: onAMac);

    testWidgets("when the list's + is dragged, "
        'then the window is asked nothing.', (tester) async {
      final frame = FakeFrame(lights: lights);
      await startOnChats(tester, frame: frame);

      await dragFrom(tester, tester.getCenter(buttonIn(listHead, Glyphs.plus)));

      expect(frame.calls, isEmpty);
    }, variant: onAMac);

    testWidgets("when an empty part of the list's head is double-clicked, "
        "then the window does what the Mac's own setting says.", (
      tester,
    ) async {
      final frame = FakeFrame(lights: lights);
      await startOnChats(tester, frame: frame);

      await doubleClick(tester, emptyIn(tester, listHead));

      expect(frame.calls, [FrameCall.doubleClickHead]);
    }, variant: onAMac);
  });

  testWidgets(
    "Given reduced motion and a Mac's window with its lights over the list, "
    'when it enters full screen, '
    "then one frame puts the list's head at the edge and nothing moves.",
    (tester) async {
      setReducedMotion(tester);
      final frame = FakeFrame(lights: lights);
      await startOnChats(tester, frame: frame);

      frame.lights!.value = 0;
      await deliver(tester);

      expect(tester.hasRunningAnimations, isFalse);
      expect(startOf(tester, listHead), lessThan(lights));
    },
    variant: onAMac,
  );

  testWidgets("Given Windows' window, "
      'when the app starts, '
      "then the list's head begins where a Mac's lights would stand.", (
    tester,
  ) async {
    await startOnChats(tester, frame: FakeFrame());

    expect(startOf(tester, listHead), lessThan(lights));
  }, variant: onWindows);

  group("Given Search open in a Mac's window,", () {
    testWidgets('when it shows, '
        'then no button of Windows\' is in the window.', (tester) async {
      await startOnChats(tester, frame: FakeFrame(lights: lights));

      await showChat(tester, ChatState.search.id);

      expect(find.byType(WindowButtons), findsNothing);
    }, variant: onAMac);

    testWidgets(
      'when it shows, '
      "then its head ends as near the window's edge as on Windows it ends before the buttons.",
      (tester) async {
        Future<void> openSearch(FakeFrame frame) async {
          await startOnChats(tester, frame: frame);
          await showChat(tester, ChatState.search.id);
        }

        final before = await beforeWindowsButtons(
          tester,
          open: openSearch,
          end: () => endOf(tester, chatHead),
        );

        await openSearch(FakeFrame(lights: lights));

        expect(
          desktopDrawing.width - endOf(tester, chatHead),
          moreOrLessEquals(before, epsilon: .01),
        );
      },
      variant: onAMac,
    );

    testWidgets('when its project, a link in its head, is pressed, '
        "then the project's view opens.", (tester) async {
      await startOnChats(tester, frame: FakeFrame(lights: lights));
      await showChat(tester, ChatState.search.id);

      await tester.tap(
        find.descendant(of: chatHead, matching: find.text('Larch')),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);

      expect(
        containerOf(tester).read(railProvider).project,
        ChatState.search.projectId,
      );
    }, variant: onAMac);

    testWidgets('when an empty part of its head is dragged, '
        'then the window is asked to follow the pointer.', (tester) async {
      final frame = FakeFrame(lights: lights);
      await startOnChats(tester, frame: frame);
      await showChat(tester, ChatState.search.id);

      await dragFrom(tester, emptyIn(tester, chatHead));

      expect(frame.calls, [FrameCall.startDragging]);
    }, variant: onAMac);

    testWidgets('when its project, a link in its head, is dragged, '
        'then the window is asked nothing.', (tester) async {
      final frame = FakeFrame(lights: lights);
      await startOnChats(tester, frame: frame);
      await showChat(tester, ChatState.search.id);

      await dragFrom(
        tester,
        tester.getCenter(
          find.descendant(of: chatHead, matching: find.text('Larch')),
        ),
      );

      expect(frame.calls, isEmpty);
    }, variant: onAMac);
  });

  group("Given a Mac's window running one build,", () {
    /// Installs another build once [open] opened the window running the
    /// first, and lets Reopen come in.
    Future<void> Function(FakeFrame frame) reopening(
      WidgetTester tester,
      Future<void> Function(FakeFrame frame, List<Override> overrides) open,
    ) => (frame) async {
      final install = FakeInstall(build: 'b1');
      await open(frame, runningBuild('b1', install: install));
      install.install('b2');
      await letPageOpen(tester);
    };

    testWidgets(
      'when another is installed with Search open, '
      "then Reopen stands after the head's Pause, as near the window's edge as on Windows it stands before the buttons.",
      (tester) async {
        final open = reopening(tester, (frame, overrides) async {
          await startOnChats(tester, frame: frame, overrides: overrides);
          await showChat(tester, ChatState.search.id);
        });
        final before = await beforeWindowsButtons(
          tester,
          open: open,
          end: () => reopenEnd(tester),
        );

        await open(FakeFrame(lights: lights));

        expect(
          tester.getRect(find.byType(PauseButton)).right,
          lessThan(tester.getRect(find.byType(ReopenButton)).left),
        );
        expect(
          desktopDrawing.width - reopenEnd(tester),
          moreOrLessEquals(before, epsilon: .01),
        );
      },
      variant: onAMac,
    );

    testWidgets(
      'when another is installed with a page given the whole window, '
      "then Reopen stands after the page's Close, as near the window's edge as on Windows it stands before the buttons.",
      (tester) async {
        final open = reopening(
          tester,
          (frame, overrides) =>
              openPageWhole(tester, frame: frame, overrides: overrides),
        );
        final before = await beforeWindowsButtons(
          tester,
          open: open,
          end: () => reopenEnd(tester),
        );

        await open(FakeFrame(lights: lights));

        expect(
          closeEnd(tester),
          lessThan(tester.getRect(find.byType(ReopenButton)).left),
        );
        expect(
          desktopDrawing.width - reopenEnd(tester),
          moreOrLessEquals(before, epsilon: .01),
        );
      },
      variant: onAMac,
    );

    testWidgets(
      'when another is installed with a review given the whole window, '
      "then Reopen stands after the review's Close, as near the window's edge as on Windows it stands before the buttons.",
      (tester) async {
        final open = reopening(
          tester,
          (frame, overrides) =>
              openReviewWhole(tester, frame: frame, overrides: overrides),
        );
        final before = await beforeWindowsButtons(
          tester,
          open: open,
          end: () => reopenEnd(tester),
        );

        await open(FakeFrame(lights: lights));

        expect(
          closeEnd(tester),
          lessThan(tester.getRect(find.byType(ReopenButton)).left),
        );
        expect(
          desktopDrawing.width - reopenEnd(tester),
          moreOrLessEquals(before, epsilon: .01),
        );
      },
      variant: onAMac,
    );
  });

  group("Given Design pages open in a Mac's window,", () {
    testWidgets(
      'when its page opens beside the chat, '
      "then the page's head begins at the panel's edge, no lights' room in it.",
      (tester) async {
        await startWithPage(
          tester,
          PagesPage.backend(),
          FakePageWeb(),
          frame: FakeFrame(lights: lights),
        );

        await openPageIn(tester);

        expect(
          startOf(tester, panelHead) - tester.getRect(panelHead).left,
          lessThan(lights),
        );
      },
      variant: onAMac,
    );

    testWidgets(
      'when its page opens beside the chat, '
      "then the page's Close is as near the window's edge as on Windows it is before the buttons.",
      (tester) async {
        Future<void> openPage(FakeFrame frame) async {
          await startWithPage(
            tester,
            PagesPage.backend(),
            FakePageWeb(),
            frame: frame,
          );
          await openPageIn(tester);
        }

        final before = await beforeWindowsButtons(
          tester,
          open: openPage,
          end: () => closeEnd(tester),
        );

        await openPage(FakeFrame(lights: lights));

        expect(
          desktopDrawing.width - closeEnd(tester),
          moreOrLessEquals(before, epsilon: .01),
        );
      },
      variant: onAMac,
    );

    testWidgets('when its page is given the whole window, '
        "then the page's head begins after the lights.", (tester) async {
      await openPageWhole(tester, frame: FakeFrame(lights: lights));

      expect(startOf(tester, panelHead), greaterThan(lights));
    }, variant: onAMac);

    testWidgets('when its page beside the chat is given the whole window, '
        "then the page's head stays clear of the lights at every frame.", (
      tester,
    ) async {
      await startWithPage(
        tester,
        PagesPage.backend(),
        FakePageWeb(),
        frame: FakeFrame(lights: lights),
      );
      await openPageIn(tester);

      await tester.tap(buttonIn(panelHead, Glyphs.expand));
      await tester.pump();
      final starts = <double>[];
      for (var frame = 0; frame < 20; frame++) {
        await tester.pump(motionLimit ~/ 20);
        starts.add(startOf(tester, panelHead));
      }

      expect(starts.first, greaterThan(starts.last));
      expect(starts, everyElement(greaterThan(lights)));
    }, variant: onAMac);
  });

  group("Given a page given the whole of a Mac's window,", () {
    testWidgets('when the window enters full screen, '
        "then the page's head begins where the window does.", (tester) async {
      final frame = FakeFrame(lights: lights);
      await openPageWhole(tester, frame: frame);
      final before = startOf(tester, panelHead);

      await enterFullScreen(tester, frame);

      expect(
        startOf(tester, panelHead),
        moreOrLessEquals(before - lights, epsilon: .01),
      );
    }, variant: onAMac);

    testWidgets('when an empty part of its head is dragged, '
        'then the window is asked to follow the pointer.', (tester) async {
      final frame = FakeFrame(lights: lights);
      await openPageWhole(tester, frame: frame);

      await dragFrom(tester, emptyIn(tester, panelHead));

      expect(frame.calls, [FrameCall.startDragging]);
    }, variant: onAMac);

    testWidgets('when its Collapse is dragged, '
        'then the window is asked nothing.', (tester) async {
      final frame = FakeFrame(lights: lights);
      await openPageWhole(tester, frame: frame);

      await dragFrom(
        tester,
        tester.getCenter(buttonIn(panelHead, Glyphs.collapse)),
      );

      expect(frame.calls, isEmpty);
    }, variant: onAMac);
  });

  group("Given Design pages open in Windows' window,", () {
    testWidgets('when its page is given the whole window, '
        "then the page's head begins where a Mac's lights would stand.", (
      tester,
    ) async {
      await openPageWhole(tester, frame: FakeFrame());

      expect(startOf(tester, panelHead), lessThan(lights));
    }, variant: onWindows);

    testWidgets('when its page is given the whole window, '
        "then the page's Close ends before the window's buttons.", (
      tester,
    ) async {
      await openPageWhole(tester, frame: FakeFrame());

      expect(
        tester.getRect(buttonIn(panelHead, Glyphs.x)).right,
        lessThan(tester.getRect(find.byType(WindowButtons)).left),
      );
    }, variant: onWindows);

    testWidgets('when its review is given the whole window, '
        "then the review's head begins where a Mac's lights would stand.", (
      tester,
    ) async {
      await openReviewWhole(tester, frame: FakeFrame());

      expect(startOf(tester, panelHead), lessThan(lights));
    }, variant: onWindows);

    testWidgets('when its review is given the whole window, '
        "then the review's Close ends before the window's buttons.", (
      tester,
    ) async {
      await openReviewWhole(tester, frame: FakeFrame());

      expect(
        tester.getRect(buttonIn(panelHead, Glyphs.x)).right,
        lessThan(tester.getRect(find.byType(WindowButtons)).left),
      );
    }, variant: onWindows);
  });

  group("Given a page given the whole of Windows' window,", () {
    testWidgets('when an empty part of its head is dragged, '
        'then the window is asked to follow the pointer.', (tester) async {
      final frame = FakeFrame();
      await openPageWhole(tester, frame: frame);

      await dragFrom(tester, emptyIn(tester, panelHead));

      expect(frame.calls, [FrameCall.startDragging]);
    }, variant: onWindows);

    testWidgets('when its Collapse is dragged, '
        'then the window is asked nothing.', (tester) async {
      final frame = FakeFrame();
      await openPageWhole(tester, frame: frame);

      await dragFrom(
        tester,
        tester.getCenter(buttonIn(panelHead, Glyphs.collapse)),
      );

      expect(frame.calls, isEmpty);
    }, variant: onWindows);
  });

  group("Given a review given the whole of a Mac's window,", () {
    testWidgets('when it shows, '
        'then its head begins after the lights.', (tester) async {
      await openReviewWhole(tester, frame: FakeFrame(lights: lights));

      expect(startOf(tester, panelHead), greaterThan(lights));
    }, variant: onAMac);

    testWidgets(
      'when it shows, '
      "then its Close is as near the window's edge as on Windows it is before the buttons.",
      (tester) async {
        final before = await beforeWindowsButtons(
          tester,
          open: (frame) => openReviewWhole(tester, frame: frame),
          end: () => closeEnd(tester),
        );

        await openReviewWhole(tester, frame: FakeFrame(lights: lights));

        expect(
          desktopDrawing.width - closeEnd(tester),
          moreOrLessEquals(before, epsilon: .01),
        );
      },
      variant: onAMac,
    );

    testWidgets('when the window enters full screen, '
        'then its head begins where the window does.', (tester) async {
      final frame = FakeFrame(lights: lights);
      await openReviewWhole(tester, frame: frame);
      final before = startOf(tester, panelHead);

      await enterFullScreen(tester, frame);

      expect(
        startOf(tester, panelHead),
        moreOrLessEquals(before - lights, epsilon: .01),
      );
    }, variant: onAMac);

    testWidgets('when an empty part of its head is dragged, '
        'then the window is asked to follow the pointer.', (tester) async {
      final frame = FakeFrame(lights: lights);
      await openReviewWhole(tester, frame: frame);

      await dragFrom(tester, emptyIn(tester, panelHead));

      expect(frame.calls, [FrameCall.startDragging]);
    }, variant: onAMac);

    testWidgets('when its Collapse is dragged, '
        'then the window is asked nothing.', (tester) async {
      final frame = FakeFrame(lights: lights);
      await openReviewWhole(tester, frame: frame);

      await dragFrom(
        tester,
        tester.getCenter(buttonIn(panelHead, Glyphs.collapse)),
      );

      expect(frame.calls, isEmpty);
    }, variant: onAMac);
  });

  group("Given a Mac's window narrow enough for the phone's layout,", () {
    const narrow = Size(500, 700);

    testWidgets('when the app starts, '
        'then its bar is as tall as a head.', (tester) async {
      await startOnChats(
        tester,
        frame: FakeFrame(lights: lights),
        size: narrow,
      );

      expect(
        tester.getSize(find.byType(TitleBar)).height,
        moreOrLessEquals(ChatArea.header * Shell.zoom, epsilon: 1),
      );
    }, variant: onAMac);

    testWidgets('when the app starts, '
        "then its bar's mark is after the lights.", (tester) async {
      await startOnChats(
        tester,
        frame: FakeFrame(lights: lights),
        size: narrow,
      );

      expect(startOf(tester, find.byType(TitleBar)), greaterThan(lights));
    }, variant: onAMac);

    testWidgets('when the app starts, '
        "then none of Windows' buttons is in it.", (tester) async {
      await startOnChats(
        tester,
        frame: FakeFrame(lights: lights),
        size: narrow,
      );

      expect(find.byType(WindowButtons), findsNothing);
    }, variant: onAMac);

    testWidgets('when an empty part of its bar is double-clicked, '
        "then the window does what the Mac's own setting says.", (
      tester,
    ) async {
      final frame = FakeFrame(lights: lights);
      await startOnChats(tester, frame: frame, size: narrow);

      await doubleClick(tester, tester.getCenter(find.byType(TitleBar)));

      expect(frame.calls, [FrameCall.doubleClickHead]);
    }, variant: onAMac);
  });

  testWidgets("Given Search open in front in a Mac's window, "
      'when its red light closes it, '
      'then the server is told that the app is behind, on Search.', (
    tester,
  ) async {
    final mac = await openSearchInFront(tester);

    await closeWindow(tester, mac.frame);

    expect(mac.backend.places.last, behindOnSearch);
  }, variant: onAMac);

  group("Given Search open in a Mac's window that its red light closed,", () {
    /// Opens Search in front, and has the red light close the window.
    Future<MacApp> closeOnSearch(WidgetTester tester) async {
      final mac = await openSearchInFront(tester);
      await closeWindow(tester, mac.frame);
      return mac;
    }

    testWidgets('when a minute passes, '
        'then the server is told again that the app is behind.', (
      tester,
    ) async {
      final mac = await closeOnSearch(tester);
      final told = mac.backend.places.length;

      await tester.pump(placeAgain);

      expect(mac.backend.places.skip(told), [behindOnSearch]);
    }, variant: onAMac);

    testWidgets('when Search calls, '
        'then its call shows as a notification.', (tester) async {
      final mac = await closeOnSearch(tester);
      final call = shownAs(CallsPage.searchDecision, CallShow.notification);

      mac.backend.call(call);
      await tester.idle();

      expect(mac.notifications.shown, [call]);
    }, variant: onAMac);

    testWidgets('when its agent writes and the Dock brings the window back, '
        'then Search is still open, with what its agent wrote.', (
      tester,
    ) async {
      final mac = await closeOnSearch(tester);
      final answer = AgentMessage(
        id: 'closed-1',
        at: ChatState.drawnAt,
        text: 'The empty state is in.',
      );

      mac.backend.write(ChatState.search.id, [answer]);
      await moveAppTo(tester, AppLifecycleState.resumed);
      mac.frame.focused.value = true;
      await deliver(tester);
      await settle(tester);

      expect(
        find.descendant(
          of: find.byType(ChatArea),
          matching: find.textContaining(answer.text),
        ),
        findsOne,
      );
    }, variant: onAMac);

    testWidgets('when ⌘Q is pressed, '
        'then the app quits.', (tester) async {
      await closeOnSearch(tester);

      final exit = await pressCommandQ(tester);

      expect(exit, AppExitResponse.exit);
    }, variant: onAMac);
  });

  group("Given a Mac's window whose runner says its lights reach 79 px,", () {
    late List<String> asked;
    late List<MethodCall> window;

    /// Answers the app as the Mac's runner does, and window_manager as a
    /// window at rest would, until the test ends.
    void answerAsAMac(WidgetTester tester) {
      asked = [];
      window = [];
      answerWindow(tester);
      answerScreens(tester);
      final messenger = tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(windowChannel, (call) async {
          window.add(call);
          return false;
        })
        ..setMockMethodCallHandler(MacWindow.channel, (call) async {
          asked.add(call.method);
          return call.method == 'lights' ? lights : null;
        });
      addTearDown(
        () => messenger.setMockMethodCallHandler(MacWindow.channel, null),
      );
    }

    testWidgets(
      'when the app starts its frame, '
      "then macOS's own buttons stay, and the frame says how far they reach.",
      (tester) async {
        answerAsAMac(tester);

        final frame = await DesktopFrame.start();

        final style = window.singleWhere(
          (call) => call.method == 'setTitleBarStyle',
        );
        expect((style.arguments as Map)['windowButtonVisibility'], isTrue);
        expect(frame.lights?.value, lights);
      },
      variant: onAMac,
    );

    testWidgets('when macOS takes them away for full screen, '
        'then the frame says they reach nowhere.', (tester) async {
      answerAsAMac(tester);
      final frame = await DesktopFrame.start();

      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        MacWindow.channel.name,
        MacWindow.channel.codec.encodeMethodCall(
          const MethodCall('lights', 0.0),
        ),
        (_) {},
      );

      expect(frame.lights?.value, 0);
    }, variant: onAMac);

    testWidgets(
      'when a head is double-clicked, '
      'then the runner is asked for what the Mac does, and window_manager for nothing.',
      (tester) async {
        answerAsAMac(tester);
        final frame = await DesktopFrame.start();
        asked.clear();
        window.clear();

        await frame.doubleClickHead();

        expect(asked, ['doubleClick']);
        expect(window, isEmpty);
      },
      variant: onAMac,
    );
  });

  testWidgets("Given Windows' window, "
      'when the app starts its frame, '
      "then the system's own buttons go, for the app to draw them.", (
    tester,
  ) async {
    final window = <MethodCall>[];
    answerScreens(tester);
    answerWindow(tester);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      windowChannel,
      (call) async {
        window.add(call);
        return false;
      },
    );

    final frame = await DesktopFrame.start();

    final style = window.singleWhere(
      (call) => call.method == 'setTitleBarStyle',
    );
    expect((style.arguments as Map)['windowButtonVisibility'], isFalse);
    expect(frame.lights, isNull);
  }, variant: onWindows);
}
