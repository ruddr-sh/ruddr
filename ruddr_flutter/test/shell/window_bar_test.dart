import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart' show ChatTerminal;
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/page_markdown.dart' show PageMarkdown;
import 'package:ruddr_flutter/src/shell/pause.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/title_bar.dart';
import 'package:ruddr_flutter/src/shell/window_bar.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_terminals.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/keys.dart' show pressKey;
import '../support/page_fixtures.dart' show MarkdownPage, PagesPage;
import '../support/pages.dart';
import '../support/system.dart';
import '../support/terminal.dart';
import 'new_page_test.dart' show newPageField;
import 'screen_view_test.dart' show clickIntoScreen, openRetryFixScreen;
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
            matching: find.text('kestrel · Design pages'),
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
          tester.view
            ..physicalSize = desktopWithCodeRoom
            ..devicePixelRatio = 1;
          addTearDown(tester.view.reset);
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

          expect(
            headerRowOf(tester).right - decisions().right,
            moreOrLessEquals(beforeButtons),
          );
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
    "then its header row ends in the window's buttons, at its top.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ProjectState.chats),
        frame: FakeFrame(),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      expect(buttonsOf(tester).topRight, headerRowOf(tester).topRight);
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

  group(
    'Given a desktop window whose box holds "abcd", its cursor in the middle,',
    () {
      /// The app on [frame], with that box.
      Future<void> pumpWritten(WidgetTester tester, FakeFrame frame) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          frame: frame,
        );
        await showChat(tester, ChatState.search.id);
        await tester.tap(composerField, kind: PointerDeviceKind.mouse);
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'abcd',
            selection: TextSelection.collapsed(offset: 2),
          ),
        );
        await tester.pump();
      }

      testWidgets('when you minimize it by its button, '
          'then the box keeps the keys, its cursor where it was (A552).', (
        tester,
      ) async {
        final frame = FakeFrame();
        await pumpWritten(tester, frame);

        await tester.tap(
          findGlyph(Glyphs.minimize),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();

        final box = tester.widget<EditableText>(composerField);
        expect(frame.calls, [FrameCall.minimize]);
        expect(
          (box.focusNode.hasFocus, box.controller.selection),
          (true, const TextSelection.collapsed(offset: 2)),
        );
      });

      testWidgets('when you maximize it by its button, '
          'then the box keeps the keys, its cursor where it was (A552).', (
        tester,
      ) async {
        final frame = FakeFrame();
        await pumpWritten(tester, frame);

        await tester.tap(
          findGlyph(Glyphs.maximize),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();

        final box = tester.widget<EditableText>(composerField);
        expect(frame.calls, [FrameCall.toggleMaximized]);
        expect(
          (box.focusNode.hasFocus, box.controller.selection),
          (true, const TextSelection.collapsed(offset: 2)),
        );
      });

      testWidgets('when you drag it by its bar, '
          'then the box keeps the keys, its cursor where it was (A552).', (
        tester,
      ) async {
        final frame = FakeFrame();
        await pumpWritten(tester, frame);

        await tester.dragFrom(
          besideName(tester),
          const Offset(120, 40),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();

        final box = tester.widget<EditableText>(composerField);
        expect(frame.calls, [FrameCall.startDragging]);
        expect(
          (box.focusNode.hasFocus, box.controller.selection),
          (true, const TextSelection.collapsed(offset: 2)),
        );
      });
    },
  );

  group(
    "Given a desktop window on an agent's screen, its terminal with your keys,",
    () {
      late FakeFrame frame;
      late FakeBackend backend;

      setUp(() {
        frame = FakeFrame();
        backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..screens[ChatState.retryFix.id] = FailedState.screen;
      });

      /// The app on that screen, clicked into.
      Future<void> pumpScreen(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await openRetryFixScreen(tester, backend, frame: frame);
        await clickIntoScreen(tester);
      }

      testWidgets('when you minimize it by its button, and type l, '
          'then l goes to the agent (A552).', (tester) async {
        await pumpScreen(tester);

        await tester.tap(
          findGlyph(Glyphs.minimize),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
        await tester.pump();

        expect(frame.calls, [FrameCall.minimize]);
        expect(backend.typedIn(ChatState.retryFix.id), 'l');
      });

      testWidgets('when you drag it by its bar, and type l, '
          'then l goes to the agent (A552).', (tester) async {
        await pumpScreen(tester);

        await tester.dragFrom(
          besideName(tester),
          const Offset(120, 40),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
        await tester.pump();

        expect(frame.calls, [FrameCall.startDragging]);
        expect(backend.typedIn(ChatState.retryFix.id), 'l');
      });

      testWidgets('when you click Projects in the rail, and type l, '
          'then l goes to no agent.', (tester) async {
        await pumpScreen(tester);

        await tester.tap(
          find.descendant(
            of: find.byType(Rail),
            matching: find.text('Projects'),
          ),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
        await tester.pump();

        expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
      });
    },
  );

  testWidgets(
    'Given a desktop window on a terminal of yours, flutter run, with your keys, '
    'when you maximize it by its button, and type l, '
    'then l goes to its shell (A552).',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.chats)
        ..addChatTerminal(
          ChatTerminal(
            address: 't-run',
            chat: ChatState.search.id,
            name: 'flutter run',
            startedAt: DateTime(2026, 12, 7, 13, 58),
          ),
        );
      await startOnTerminals(tester, backend, chat: ChatState.search.id);
      await openTerminals(tester);
      await clickIntoTerminal(tester, yourTerminal);

      await tester.tap(
        findGlyph(Glyphs.maximize),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
      await tester.pump();

      expect(backend.typedInYours('t-run'), 'l');
    },
  );

  testWidgets(
    "Given a desktop window on a page's Markdown, your cursor at the fifth character of its text, "
    'when you minimize it by its button, '
    'then the text keeps the keys, its cursor where it was (A552).',
    (tester) async {
      final frame = FakeFrame();
      await startWithPage(
        tester,
        MarkdownPage.backend(),
        FakePageWeb(),
        frame: frame,
      );
      await openPageExpanded(tester);
      await tester.tap(inLiveHead(find.text('Markdown')));
      await letPageSettle(tester);
      final text = find.descendant(
        of: find.byType(PageMarkdown),
        matching: find.byType(EditableText),
      );
      await tester.showKeyboard(text);
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: tester.widget<EditableText>(text).controller.text,
          selection: const TextSelection.collapsed(offset: 5),
        ),
      );
      await tester.pump();

      await tester.tap(
        findGlyph(Glyphs.minimize),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();

      final box = tester.widget<EditableText>(text);
      expect(frame.calls, [FrameCall.minimize]);
      expect(
        (box.focusNode.hasFocus, box.controller.selection),
        (true, const TextSelection.collapsed(offset: 5)),
      );
    },
  );

  testWidgets('Given a desktop window on a new page, pub written in its field, '
      'when you minimize it by its button, '
      'then the field is there still, pub in it, with the keys (A552).', (
    tester,
  ) async {
    final frame = FakeFrame();
    await startWithPage(
      tester,
      PagesPage.backend(),
      FakePageWeb(),
      frame: frame,
    );
    await pressKey(tester, LogicalKeyboardKey.keyT, ctrl: true);
    await letPageSettle(tester);
    await tester.enterText(newPageField, 'pub');
    await tester.pump();

    await tester.tap(findGlyph(Glyphs.minimize), kind: PointerDeviceKind.mouse);
    await letPageSettle(tester);

    final field = tester.widget<EditableText>(newPageField);
    expect(frame.calls, [FrameCall.minimize]);
    expect((field.focusNode.hasFocus, field.controller.text), (true, 'pub'));
  });
}
