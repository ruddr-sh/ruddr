import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/pause.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/title_bar.dart';
import 'package:ruddr_flutter/src/shell/window_bar.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart' show PagesPage;
import '../support/pages.dart' show doorTo;
import '../support/phone.dart';
import '../support/system.dart';
import 'side_panel_test.dart' show openDesignPages, panelOf, showP8;

/// Where the window's buttons stand.
Rect buttonsOf(WidgetTester tester) =>
    tester.getRect(find.byType(WindowButtons));

/// The header row of what the chat area shows, a row of the window's bar.
Rect headerRowOf(WidgetTester tester) => tester.getRect(
  find.descendant(of: find.byType(ChatArea), matching: find.byType(WindowDrag)),
);

/// The side panel's head, a row of the window's bar.
Rect panelHeadOf(WidgetTester tester) => tester.getRect(
  find.descendant(
    of: find.byType(SidePanelView),
    matching: find.byType(WindowDrag),
  ),
);

/// The colour the rail's mark gives its dot.
Color? railDotOf(WidgetTester tester) => tester
    .widget<Glyph>(
      find.descendant(of: find.byType(Rail), matching: findGlyph(Glyphs.mark)),
    )
    .accent;

/// Every chat at rest with nothing waiting on you: Retry fix's push answered.
final nothingWaits = [
  for (final chat in ChatState.atRest) chat.copyWith(approvals: const []),
];

/// A point in the rail's top row beside the app's name, between it and +,
/// where nothing takes the pointer: the name itself is a button, the door to
/// Changes (design page 13).
Offset besideName(WidgetTester tester) =>
    tester.getCenter(find.text('ruddr')) + const Offset(80, 0);

void main() {
  group('Given a desktop window as wide as a drawing,', () {
    testWidgets(
      'when the app starts, '
      "then no title bar draws over the rail, which starts at the window's top.",
      (tester) async {
        setDesktopDrawingSize(tester);

        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          frame: FakeFrame(),
        );

        expect(find.byType(TitleBar), findsNothing);
        expect(tester.getRect(find.byType(Rail)).top, 0);
      },
    );

    testWidgets(
      'when the app starts, '
      "then the rail's top row has the mark and ruddr, over Chats and Projects.",
      (tester) async {
        setDesktopDrawingSize(tester);

        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          frame: FakeFrame(),
        );

        Rect inRail(Finder finder) => tester.getRect(
          find.descendant(of: find.byType(Rail), matching: finder),
        );
        final mark = inRail(findGlyph(Glyphs.mark));
        final name = inRail(find.text('ruddr'));
        final chats = inRail(find.text('Chats'));
        expect(mark.right, lessThan(name.left));
        expect(mark.bottom, lessThan(chats.top));
        expect(name.bottom, lessThan(chats.top));
      },
    );

    testWidgets(
      'when the app starts, '
      'then the window\'s buttons stand at its top right, with no chat open.',
      (tester) async {
        setDesktopDrawingSize(tester);

        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          frame: FakeFrame(),
        );

        expect(buttonsOf(tester).topRight, Offset(desktopDrawing.width, 0));
      },
    );

    testWidgets('when the app starts, '
        "then the window's buttons take Windows' size in the window's pixels, "
        "never grown by the desktop's zoom.", (tester) async {
      setDesktopDrawingSize(tester);

      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      expect(buttonsOf(tester).size, WindowButtons.size);
    });

    testWidgets('when the minimize button is pressed, '
        'then the window is asked to minimize.', (tester) async {
      setDesktopDrawingSize(tester);
      final frame = FakeFrame();
      await pumpApp(tester, frame: frame);

      await tester.tap(findGlyph(Glyphs.minimize));

      expect(frame.calls, [FrameCall.minimize]);
    });

    testWidgets('when the maximize button is pressed, '
        'then the window is asked to maximize or restore.', (tester) async {
      setDesktopDrawingSize(tester);
      final frame = FakeFrame();
      await pumpApp(tester, frame: frame);

      await tester.tap(findGlyph(Glyphs.maximize));

      expect(frame.calls, [FrameCall.toggleMaximized]);
    });

    testWidgets('when the close button is pressed, '
        'then the window is asked to close.', (tester) async {
      setDesktopDrawingSize(tester);
      final frame = FakeFrame();
      await pumpApp(tester, frame: frame);

      await tester.tap(findGlyph(Glyphs.close));

      expect(frame.calls, [FrameCall.close]);
    });

    testWidgets("when the rail's top row is dragged beside the app's name, "
        'then the window is asked to follow the pointer.', (tester) async {
      setDesktopDrawingSize(tester);
      final frame = FakeFrame();
      await pumpApp(tester, frame: frame);

      await tester.dragFrom(besideName(tester), const Offset(120, 40));
      await tester.pumpAndSettle();

      expect(frame.calls, [FrameCall.startDragging]);
    });

    testWidgets(
      "when the rail's top row is double-clicked beside the app's name, "
      'then the window is asked to maximize or restore.',
      (tester) async {
        setDesktopDrawingSize(tester);
        final frame = FakeFrame();
        await pumpApp(tester, frame: frame);

        await tester.tapAt(besideName(tester));
        await tester.pump(kDoubleTapMinTime);
        await tester.tapAt(besideName(tester));
        await tester.pumpAndSettle();

        expect(frame.calls, [FrameCall.toggleMaximized]);
      },
    );

    testWidgets("when + in the rail's top row is clicked once, "
        'then a new chat opens at once, and the window is asked nothing.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      final frame = FakeFrame();
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: frame,
      );

      await tapPlus(tester);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(Rail)),
      );
      expect(container.read(newChatProvider), isNotNull);
      expect(frame.calls, isEmpty);
    });
  });

  group('Given Search open in a desktop window as wide as a drawing,', () {
    testWidgets('when it shows, '
        "then its header row ends in the window's buttons, at its top, "
        'and its Pause ends before them.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      await showChat(tester, ChatState.search.id);

      final header = headerRowOf(tester);
      final buttons = buttonsOf(tester);
      expect(buttons.topRight, header.topRight);
      expect(
        tester.getRect(find.byType(PauseButton)).right,
        lessThan(buttons.left),
      );
    });

    testWidgets('when an empty part of its header row is dragged, '
        'then the window is asked to follow the pointer.', (tester) async {
      setDesktopDrawingSize(tester);
      final frame = FakeFrame();
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: frame,
      );
      await showChat(tester, ChatState.search.id);
      // Between its Pause and the window's buttons.
      final empty = Offset(
        (tester.getRect(find.byType(PauseButton)).right +
                buttonsOf(tester).left) /
            2,
        headerRowOf(tester).center.dy,
      );

      await tester.dragFrom(empty, const Offset(120, 40));
      await tester.pumpAndSettle();

      expect(frame.calls, [FrameCall.startDragging]);
    });

    testWidgets('when its project in its header row is dragged, '
        'then the window is asked nothing.', (tester) async {
      setDesktopDrawingSize(tester);
      final frame = FakeFrame();
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: frame,
      );
      await showChat(tester, ChatState.search.id);

      await tester.drag(find.byType(ProjectLink), const Offset(120, 40));
      await tester.pumpAndSettle();

      expect(frame.calls, isEmpty);
    });
  });

  group(
    'Given Design pages open in a desktop window as wide as a drawing,',
    () {
      testWidgets('when P8 opens in the side panel beside it, '
          "then the panel's head ends in the window's buttons, at its top, "
          'and its close button ends before them.', (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: DecisionsPage.backend(),
          frame: FakeFrame(),
        );
        await readDecisions(tester);
        await showChat(tester, DecisionsPage.designPages.id);

        await showP8(tester);

        final head = panelHeadOf(tester);
        final buttons = buttonsOf(tester);
        expect(buttons.topRight, Offset(panelOf(tester).right, head.top));
        expect(
          tester
              .getRect(
                find.descendant(
                  of: find.byType(SidePanelView),
                  matching: findGlyph(Glyphs.x),
                ),
              )
              .right,
          lessThan(buttons.left),
        );
      });

      testWidgets("when an empty part of the panel's head is dragged, "
          'then the window is asked to follow the pointer.', (tester) async {
        setDesktopDrawingSize(tester);
        final frame = FakeFrame();
        await pumpApp(tester, backend: DecisionsPage.backend(), frame: frame);
        await readDecisions(tester);
        await showChat(tester, DecisionsPage.designPages.id);
        await showP8(tester);

        await tester.drag(
          find.descendant(
            of: find.byType(SidePanelView),
            matching: find.text('herdr · Design pages'),
          ),
          const Offset(-120, 40),
        );
        await tester.pumpAndSettle();

        expect(frame.calls, [FrameCall.startDragging]);
      });
    },
  );

  group(
    'Given Design pages open with a page of its own and P8, its Decisions ending its header row, in a desktop window as wide as a drawing,',
    () {
      testWidgets(
        'when P8 opens in the side panel beside it, '
        "then the chat's Decisions stays clear of the window's buttons as the panel comes.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(
            tester,
            backend: DecisionsPage.backend()..agentPages = [PagesPage.page],
            frame: FakeFrame(),
          );
          await readDecisions(tester);
          await showChat(tester, DecisionsPage.designPages.id);

          openDecision(tester, DecisionsPage.p8.id);
          await tester.pump();
          final clear = <bool>[];
          for (var frame = 0; frame < 20; frame++) {
            await tester.pump(motionLimit ~/ 20);
            clear.add(
              tester.getRect(doorTo(PanelKind.decisions)).right <
                  buttonsOf(tester).left,
            );
          }

          expect(clear, everyElement(isTrue));
        },
      );

      testWidgets(
        'when P8 opens in the side panel beside it, '
        "then the chat's Decisions keeps before its header row's end the room it kept before the window's buttons.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(
            tester,
            backend: DecisionsPage.backend()..agentPages = [PagesPage.page],
            frame: FakeFrame(),
          );
          await readDecisions(tester);
          await showChat(tester, DecisionsPage.designPages.id);
          Rect decisions() => tester.getRect(doorTo(PanelKind.decisions));
          final beforeButtons = buttonsOf(tester).left - decisions().right;

          await showP8(tester);

          expect(headerRowOf(tester).right - decisions().right, beforeButtons);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open in a desktop window 600 px wide, the narrowest a desktop's layout gets, "
    "when P8 opens in the side panel in the chat's place, "
    "then its head is cut short before the window's buttons, with nothing thrown.",
    (tester) async {
      await openDesignPages(tester, width: 600);

      await showP8(tester);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    "Given field_notebook's Overview open in a desktop window as wide as a drawing, "
    'when it shows, '
    "then its header row ends in the window's buttons, at its top, and its New chat ends before them.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ProjectState.chats),
        frame: FakeFrame(),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      final buttons = buttonsOf(tester);
      expect(buttons.topRight, headerRowOf(tester).topRight);
      expect(
        tester
            .getRect(
              find.descendant(
                of: find.byType(ProjectPageView),
                matching: find.text('New chat'),
              ),
            )
            .right,
        lessThan(buttons.left),
      );
    },
  );

  testWidgets(
    'Given a phone turned sideways, with no window around it, '
    'when the app starts, '
    "then the rail's top row is Chats and Projects with +, and no window's buttons draw.",
    (tester) async {
      setWindowSize(tester, const Size(915, 412));

      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      final chats = tester.getRect(
        find.descendant(of: find.byType(Rail), matching: find.text('Chats')),
      );
      expect(find.text('ruddr'), findsNothing);
      expect(
        tester.getCenter(findGlyph(Glyphs.plus)).dy,
        closeTo(chats.center.dy, 1),
      );
      expect(find.byType(WindowButtons), findsNothing);
    },
  );

  group('Given a desktop window and nothing waiting on you,', () {
    testWidgets('when the app starts, '
        "then the rail's mark's dot takes the colour of its r.", (
      tester,
    ) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: nothingWaits),
        frame: FakeFrame(),
      );

      expect(railDotOf(tester), Palette.light.page);
    });

    testWidgets('when an agent starts waiting on you, '
        "then the rail's mark's dot starts turning amber.", (tester) async {
      final backend = FakeBackend(chats: nothingWaits);
      await pumpApp(tester, backend: backend, frame: FakeFrame());

      backend.chats = ChatState.atRest;
      await deliver(tester);
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(
        railDotOf(tester),
        isNot(anyOf(Palette.light.page, Palette.light.accent)),
      );
    });

    testWidgets('when an agent starts waiting on you, '
        "then the rail's mark's dot is amber within motion.md's limit.", (
      tester,
    ) async {
      final backend = FakeBackend(chats: nothingWaits);
      await pumpApp(tester, backend: backend, frame: FakeFrame());

      backend.chats = ChatState.atRest;
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(railDotOf(tester), Palette.light.accent);
    });
  });

  group('Given a desktop window and an agent waiting on you,', () {
    testWidgets('when the app starts, '
        "then the rail's mark's dot is amber once the chats arrive.", (
      tester,
    ) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      await settle(tester);

      expect(railDotOf(tester), Palette.light.accent);
    });

    testWidgets('when the last thing waiting on you is answered, '
        "then the rail's mark's dot takes the colour of its r again.", (
      tester,
    ) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, frame: FakeFrame());

      backend.chats = nothingWaits;
      await deliver(tester);
      await settle(tester);

      expect(railDotOf(tester), Palette.light.page);
    });
  });

  testWidgets('Given reduced motion, a desktop window and nothing '
      'waiting on you, '
      'when an agent starts waiting on you, '
      "then one frame turns the rail's mark's dot amber and nothing moves.", (
    tester,
  ) async {
    setReducedMotion(tester);
    final backend = FakeBackend(chats: nothingWaits);
    await pumpApp(tester, backend: backend, frame: FakeFrame());

    backend.chats = ChatState.atRest;
    await deliver(tester);

    expect(tester.hasRunningAnimations, isFalse);
    expect(railDotOf(tester), Palette.light.accent);
  });
}
