import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/shell.dart' show Shell;
import 'package:ruddr_flutter/src/shell/chat_area.dart' show ChatArea;
import 'package:ruddr_flutter/src/shell/chat_find_view.dart' show ChatFindView;
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/find_field.dart' show FindField;
import 'package:ruddr_flutter/src/shell/margin.dart' show ThreadCardBody;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePane;
import 'package:ruddr_flutter/src/shell/reopen.dart' show ReopenButton;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show WindowBody;
import 'package:ruddr_flutter/src/shell/side_widths.dart';

import '../support/app.dart';
import '../support/chat_find.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/handed_view.dart';
import '../support/key_stops.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/semantics.dart';
import '../support/side_lines.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'chat_threads_test.dart' show longReply;
import 'thread_long_test.dart' show underHeadOf;

// Threads in a lane of its own between the chat and its panel, on a window
// with room for it (threads.md, *A lane on a wide window*; threads-lane/p1 A;
// design page 74): it opens 400 wide from 1,544 points, the panel keeping what
// you were reading, and shares the panel under that, as it always did.

/// A window [points] of the app's own wide, in the pixels it's drawn in.
Size _windowOf(double points) => Size(points * Shell.zoom, 990);

/// Starts on Design pages, which has its threads, the decisions page and P8, in
/// a window [points] wide on [frame], its pages drawn on [web].
Future<void> _start(
  WidgetTester tester, {
  required double points,
  FakeFrame? frame,
  FakePageWeb? web,
}) => startWithPage(
  tester,
  withThreads(PagesPage.backend()),
  web ?? FakePageWeb(),
  frame: frame ?? FakeFrame(),
  size: _windowOf(points),
);

/// Opens P8 in the panel, and waits it out.
Future<void> _openP8(WidgetTester tester) async {
  openDecision(tester, DecisionsPage.p8.id);
  await letPageOpen(tester);
}

/// Clicks [label]'s button in [side]'s head, and waits out what it moves.
Future<void> _click(WidgetTester tester, String label, Finder side) async {
  await tester.tap(
    find.descendant(of: side, matching: find.bySemanticsLabel(label)),
  );
  await letPageSettle(tester);
}

const _close = 'Close the panel';

/// Clicks Threads' All, in [side], which shows every thread, and waits out what
/// it moves.
Future<void> _clickAll(WidgetTester tester, Finder side) async {
  await tester.tap(find.descendant(of: side, matching: find.text('All')));
  await letPageSettle(tester);
}

/// Clicks [thread]'s card and its Open in the panel, which gives it Threads'
/// place, and waits out what they move.
Future<void> _giveThreads(WidgetTester tester, ChatThread thread) async {
  await tester.tap(headOfCard(thread));
  await letPageSettle(tester);
  await _click(tester, 'Open in the panel', cardOf(thread));
}

/// The thread that shows in Threads' place, by its view.
ChatThreadId _threadGiven(WidgetTester tester) => tester
    .widget<ThreadWhole>(find.byType(ThreadWhole).hitTestable())
    .thread
    .id;

/// The words of Threads' Find, in [side].
Finder _findIn(Finder side) => find.descendant(
  of: find.descendant(
    of: find.descendant(of: side, matching: find.byType(ChatThreads)),
    matching: find.byType(FindField),
  ),
  matching: find.byType(EditableText),
);

/// Whether the cursor is in Threads' Find, in [side].
bool _cursorInFind(WidgetTester tester, Finder side) =>
    tester.widget<EditableText>(_findIn(side)).focusNode.hasFocus;

/// Threads as [side] shows it: its list, which takes a click.
Finder _threadsIn(Finder side) =>
    find.descendant(of: side, matching: find.byType(ChatThreads)).hitTestable();

/// How wide the chat, the lane and the panel stand, to the whole point of the
/// app's own.
({int chat, int lane, int panel}) _widths(WidgetTester tester) => (
  chat: tester.getSize(find.byType(ChatArea)).width.round(),
  lane: tester.getSize(threadsLane).width.round(),
  panel: tester.getSize(sidePanel).width.round(),
);

/// [points], to within the whole pixel a side stands on.
Matcher _about(double points) => moreOrLessEquals(points, epsilon: 1);

void main() {
  readsSemantics();

  group('Given P8 beside Design pages in a window of 1544 points,', () {
    testWidgets("when the chat's Threads is clicked, "
        'then Threads stands between the chat and P8.', (tester) async {
      await _start(tester, points: 1544);
      await _openP8(tester);

      await goThrough(tester, PanelKind.threads);

      final lane = tester.getRect(threadsLane);
      expect(
        [lane.left, lane.right],
        [_about(chatOf(tester).right), _about(tester.getRect(sidePanel).left)],
      );
      expect(_threadsIn(threadsLane), findsOneWidget);
      expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
    });

    testWidgets("when the chat's Threads is clicked, "
        'then the chat, Threads and P8 stand at the least each keeps.', (
      tester,
    ) async {
      await _start(tester, points: 1544);
      await _openP8(tester);

      await goThrough(tester, PanelKind.threads);

      expect(_widths(tester), (
        chat: SideWidths.chatLeast.round(),
        lane: SideWidths.laneLeast.round(),
        panel: SideWidths.panelLeast.round(),
      ));
    });
  });

  testWidgets(
    'Given P8 beside Design pages in a window of 1544 points, the last message of its thread A context with no window a 40-line reply of yours, '
    "when the chat's Threads is clicked, "
    "then what shows of that thread's messages in the lane starts one gap under its head.",
    (tester) async {
      await startWithPage(
        tester,
        withThreads(PagesPage.backend())
          ..writeToThread(Threaded.context.id, [longReply]),
        FakePageWeb(),
        frame: FakeFrame(),
        size: _windowOf(1544),
      );
      await _openP8(tester);

      await goThrough(tester, PanelKind.threads);

      expect(
        underHeadOf(tester, Threaded.context),
        moreOrLessEquals(ThreadCardBody.gap * Shell.zoom),
      );
    },
  );

  testWidgets('Given P8 beside Design pages in a window of 1543 points, '
      "when the chat's Threads is clicked, "
      "then Threads takes P8's place in the panel, with no lane.", (
    tester,
  ) async {
    await _start(tester, points: 1543);
    await _openP8(tester);

    await goThrough(tester, PanelKind.threads);

    expect(threadsLane, findsNothing);
    expect(_threadsIn(sidePanel), findsOneWidget);
    expect(find.byType(DecisionPane).hitTestable(), findsNothing);
  });

  testWidgets(
    'Given P8 beside Design pages in a window of 1543 points, its rail as narrow as it goes, '
    "when the chat's Threads is clicked, "
    "then Threads takes P8's place in the panel, with no lane.",
    (tester) async {
      await _start(tester, points: 1543);
      await _openP8(tester);
      await dragMouse(tester, railLineOf(tester), -200);
      await letPageSettle(tester);

      await goThrough(tester, PanelKind.threads);

      expect(threadsLane, findsNothing);
      expect(_threadsIn(sidePanel), findsOneWidget);
      expect(find.byType(DecisionPane).hitTestable(), findsNothing);
    },
  );

  group('Given Design pages in a window of 1745 points,', () {
    testWidgets(
      "when P8 opens and then the chat's Threads, "
      'then P8 stands as wide as a decision is drawn, Threads at its 400, and the chat has the rest (A793).',
      (tester) async {
        await _start(tester, points: 1745);

        await _openP8(tester);
        await goThrough(tester, PanelKind.threads);

        final (:chat, :lane, :panel) = _widths(tester);
        expect(
          [chat, lane, panel],
          [
            _about(
              1745 -
                  SideWidths.drawnRail -
                  SideWidths.laneLeast -
                  SideWidths.drawnPanel,
            ),
            _about(SideWidths.laneLeast),
            _about(SideWidths.drawnPanel),
          ],
        );
      },
    );

    testWidgets("when the decisions page opens and then the chat's Threads, "
        'then the chat gives down to 472 and the page the rest.', (
      tester,
    ) async {
      await _start(tester, points: 1745);

      await openPageIn(tester);
      await goThrough(tester, PanelKind.threads);

      final (:chat, :lane, :panel) = _widths(tester);
      expect(
        [chat, lane, panel],
        [
          _about(SideWidths.chatLeast),
          _about(SideWidths.laneLeast),
          _about(
            1745 -
                SideWidths.drawnRail -
                SideWidths.chatLeast -
                SideWidths.laneLeast,
          ),
        ],
      );
    });

    testWidgets(
      "when the decisions page opens, then the chat's Threads, and Threads closes, "
      'then the page and the chat stand as wide as before it.',
      (tester) async {
        await _start(tester, points: 1745);
        await openPageIn(tester);
        final before = (chatOf(tester), tester.getRect(sidePanel));

        await goThrough(tester, PanelKind.threads);
        await _click(tester, _close, threadsLane);

        expect((chatOf(tester), tester.getRect(sidePanel)), before);
      },
    );

    testWidgets(
      "when the decisions page opens and then the chat's Threads, "
      "then the page's view is laid out at two widths alone, the one it had and the one it rests at.",
      (tester) async {
        final web = FakePageWeb();
        await _start(tester, points: 1745, web: web);

        await openPageIn(tester);
        await goThrough(tester, PanelKind.threads);

        expect({
          for (final surface in web.surfaces)
            for (final size in surface.sizes) size.width.round(),
        }, hasLength(2));
      },
    );

    testWidgets(
      "when the chat's Threads is clicked with no panel open, "
      "then Threads stands beside the chat alone, at the window's end, 400 wide.",
      (tester) async {
        await _start(tester, points: 1745);

        await goThrough(tester, PanelKind.threads);

        final lane = tester.getRect(threadsLane);
        expect(sidePanel, findsNothing);
        expect(
          [lane.left, lane.right, tester.getSize(threadsLane).width],
          [
            _about(chatOf(tester).right),
            _about(tester.getRect(find.byType(WindowBody)).right),
            _about(SideWidths.laneLeast),
          ],
        );
      },
    );

    testWidgets(
      "when Ctrl+F opens the chat's Find, Threads opens beside it and Ctrl+F is pressed again, "
      "then the cursor is in Threads' Find, the chat's staying open.",
      (tester) async {
        await _start(tester, points: 1745);

        await openChatFind(tester);
        await goThrough(tester, PanelKind.threads);
        await openChatFind(tester);

        expect(_cursorInFind(tester, threadsLane), isTrue);
        expect(find.byType(ChatFindView).hitTestable(), findsOneWidget);
      },
    );

    testWidgets(
      "when Ctrl+F opens the chat's Find, Threads opens beside it, the chat's box is clicked and Ctrl+F is pressed again, "
      "then the cursor is in the chat's Find.",
      (tester) async {
        await _start(tester, points: 1745);

        await openChatFind(tester);
        await goThrough(tester, PanelKind.threads);
        await tester.tap(find.byType(Composer));
        await tester.pump();
        await openChatFind(tester);

        expect(chatFindCursor(tester).keys, isTrue);
        expect(_threadsIn(threadsLane), findsOneWidget);
      },
    );

    testWidgets("when Ctrl+3 is pressed, "
        'then Threads opens in its lane.', (tester) async {
      await _start(tester, points: 1745);

      await pressKey(tester, LogicalKeyboardKey.digit3, ctrl: true);
      await letPageSettle(tester);

      expect(_threadsIn(threadsLane), findsOneWidget);
    });

    testWidgets("when P8 opens and a thread's line in the chat is clicked, "
        'then that thread stands whole in the lane, beside P8.', (
      tester,
    ) async {
      await _start(tester, points: 1745);
      await _openP8(tester);

      await tester.ensureVisible(pillOf(Threaded.pause));
      await tester.tap(pillOf(Threaded.pause));
      await letPageSettle(tester);

      expect(
        find.descendant(of: threadsLane, matching: cardOf(Threaded.pause)),
        findsOneWidget,
      );
      expect(lookOf(tester, Threaded.pause), ThreadCardLook.whole);
      expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
    });
  });

  testWidgets(
    'Given Design pages in a window of 3127 points, '
    "when the decisions page opens and then the chat's Threads, "
    'then the chat alone gives Threads its 400, the page keeping half of what the rail leaves.',
    (tester) async {
      await _start(tester, points: 3127);

      await openPageIn(tester);
      await goThrough(tester, PanelKind.threads);

      final half = drawnWideIn(3127);
      final (:chat, :lane, :panel) = _widths(tester);
      expect(
        [chat, lane, panel],
        [
          _about(half - SideWidths.laneLeast),
          _about(SideWidths.laneLeast),
          _about(half),
        ],
      );
    },
  );

  group('Given Threads in its lane beside P8 in a window of 1745 points,', () {
    late FakeFrame frame;

    setUp(() => frame = FakeFrame());

    Future<void> threadsBesideP8(WidgetTester tester) async {
      await _start(tester, points: 1745, frame: frame);
      await _openP8(tester);
      await goThrough(tester, PanelKind.threads);
    }

    testWidgets(
      "when Threads' × is clicked, "
      "then its lane alone closes, P8 staying at the window's end, as wide as a page would alone (A793).",
      (tester) async {
        await threadsBesideP8(tester);
        final p8 = tester.getRect(sidePanel);

        await _click(tester, _close, threadsLane);

        expect(threadsLane, findsNothing);
        expect(tester.getRect(sidePanel).right, p8.right);
        expect(tester.getSize(sidePanel).width, _about(drawnWideIn(1745)));
        expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
      },
    );

    testWidgets("when the chat's Threads is clicked again, "
        'then its lane alone closes, P8 staying (A793).', (tester) async {
      await threadsBesideP8(tester);

      await goThrough(tester, PanelKind.threads);

      expect(threadsLane, findsNothing);
      expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
    });

    testWidgets("when the chat's Threads is clicked twice, "
        'then Threads is back in its lane, beside P8 (A793).', (tester) async {
      await threadsBesideP8(tester);

      await goThrough(tester, PanelKind.threads);
      await goThrough(tester, PanelKind.threads);

      expect(_threadsIn(threadsLane), findsOneWidget);
      expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
    });

    testWidgets('when Ctrl+3 is pressed, '
        'then its lane alone closes, P8 staying (A793).', (tester) async {
      await threadsBesideP8(tester);

      await pressKey(tester, LogicalKeyboardKey.digit3, ctrl: true);
      await letPageSettle(tester);

      expect(threadsLane, findsNothing);
      expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
    });

    testWidgets(
      "when a thread's card is opened and the chat's Threads is clicked, "
      'then its lane alone closes, P8 staying (A793).',
      (tester) async {
        await threadsBesideP8(tester);
        await tester.tap(headOfCard(Threaded.pause));
        await letPageSettle(tester);
        final opened = lookOf(tester, Threaded.pause);

        await goThrough(tester, PanelKind.threads);

        expect(opened, ThreadCardLook.whole);
        expect(threadsLane, findsNothing);
        expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
      },
    );

    testWidgets(
      "when a thread is given Threads' place and the chat's Threads is clicked, "
      'then the list is back in its lane, beside P8.',
      (tester) async {
        await threadsBesideP8(tester);
        await _giveThreads(tester, Threaded.pause);

        await goThrough(tester, PanelKind.threads);

        expect(_threadsIn(threadsLane), findsOneWidget);
        expect(cardOf(Threaded.pause), findsOneWidget);
        expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
      },
    );

    testWidgets("when P8's Decisions is clicked twice, "
        'then the panel closes, Threads staying in its lane (A793).', (
      tester,
    ) async {
      await threadsBesideP8(tester);

      await goThrough(tester, PanelKind.decisions);
      await goThrough(tester, PanelKind.decisions);

      expect(sidePanel, findsNothing);
      expect(_threadsIn(threadsLane), findsOneWidget);
    });

    testWidgets("when the panel's × is clicked, "
        "then P8 closes, and Threads stands at the window's end.", (
      tester,
    ) async {
      await threadsBesideP8(tester);

      await _click(tester, _close, sidePanel);

      expect(sidePanel, findsNothing);
      expect(
        tester.getRect(threadsLane).right,
        _about(tester.getRect(find.byType(WindowBody)).right),
      );
    });

    testWidgets("when Threads' Expand is clicked, "
        'then Threads has the whole window.', (tester) async {
      await threadsBesideP8(tester);

      await _click(tester, 'Expand', threadsLane);

      expect(
        tester.getRect(threadsLane),
        tester.getRect(find.byType(WindowBody)),
      );
      expect(find.byType(DecisionPane).hitTestable(), findsNothing);
    });

    testWidgets("when Threads' Expand is clicked and then its Collapse, "
        'then it is back in its lane, beside P8.', (tester) async {
      await threadsBesideP8(tester);
      final stood = (tester.getRect(threadsLane), tester.getRect(sidePanel));

      await _click(tester, 'Expand', threadsLane);
      await _click(tester, 'Collapse', threadsLane);

      expect((tester.getRect(threadsLane), tester.getRect(sidePanel)), stood);
      expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
    });

    testWidgets("when P8's Expand is clicked, "
        'then P8 has the whole window, over Threads.', (tester) async {
      await threadsBesideP8(tester);

      await _click(tester, 'Expand', sidePanel);

      expect(
        tester.getRect(sidePanel),
        tester.getRect(find.byType(WindowBody)),
      );
      expect(_threadsIn(threadsLane), findsNothing);
    });

    testWidgets('when Threads is clicked and Escape is pressed, '
        "then Threads' lane closes, P8 staying.", (tester) async {
      await threadsBesideP8(tester);

      await _clickAll(tester, threadsLane);
      await pressOn(tester, LogicalKeyboardKey.escape);

      expect(threadsLane, findsNothing);
      expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
    });

    testWidgets('when P8 is clicked and Escape is pressed, '
        'then P8 closes, Threads staying in its lane.', (tester) async {
      await threadsBesideP8(tester);

      await tester.tapAt(tester.getTopLeft(sidePanel) + const Offset(60, 24));
      await letPageSettle(tester);
      await pressOn(tester, LogicalKeyboardKey.escape);

      expect(sidePanel, findsNothing);
      expect(_threadsIn(threadsLane), findsOneWidget);
    });

    testWidgets(
      "when P8's Decisions opens in its place, Threads is clicked and Ctrl+F is pressed, "
      "then the cursor is in Threads' Find.",
      (tester) async {
        await threadsBesideP8(tester);
        await goThrough(tester, PanelKind.decisions);

        await _clickAll(tester, threadsLane);
        await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
        await letPageSettle(tester);

        expect(_cursorInFind(tester, threadsLane), isTrue);
      },
    );

    testWidgets(
      'when Threads is clicked, the window narrows to 1543 points and Ctrl+F is pressed, '
      "then the cursor is in Threads' Find, in the panel.",
      (tester) async {
        await threadsBesideP8(tester);

        await _clickAll(tester, threadsLane);
        setWindowSize(tester, _windowOf(1543));
        await letPageSettle(tester);
        await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
        await letPageSettle(tester);

        expect(_threadsIn(sidePanel), findsOneWidget);
        expect(_cursorInFind(tester, sidePanel), isTrue);
      },
    );

    testWidgets("when Threads' Expand is clicked and Ctrl+2 is pressed, "
        'then P8 has the window, in place of Threads.', (tester) async {
      await threadsBesideP8(tester);

      await _click(tester, 'Expand', threadsLane);
      await pressKey(tester, LogicalKeyboardKey.digit2, ctrl: true);
      await letPageSettle(tester);

      expect(
        tester.getRect(sidePanel),
        tester.getRect(find.byType(WindowBody)),
      );
      expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
      expect(_threadsIn(threadsLane), findsNothing);
    });

    testWidgets(
      "when Threads' Expand is clicked, Ctrl+2 is pressed and P8's Collapse is clicked, "
      'then P8 and Threads stand side by side as they did.',
      (tester) async {
        await threadsBesideP8(tester);
        final stood = (tester.getRect(threadsLane), tester.getRect(sidePanel));

        await _click(tester, 'Expand', threadsLane);
        await pressKey(tester, LogicalKeyboardKey.digit2, ctrl: true);
        await letPageSettle(tester);
        await _click(tester, 'Collapse', sidePanel);

        expect((tester.getRect(threadsLane), tester.getRect(sidePanel)), stood);
        expect(_threadsIn(threadsLane), findsOneWidget);
        expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
      },
    );

    testWidgets("when Threads' Expand is clicked and P10 opens, "
        'then P10 shows, in place of Threads.', (tester) async {
      await threadsBesideP8(tester);

      await _click(tester, 'Expand', threadsLane);
      openDecision(tester, DecisionsPage.p10.id);
      await letPageOpen(tester);

      expect(
        tester.widget<DecisionPane>(find.byType(DecisionPane).hitTestable()).id,
        DecisionsPage.p10.id,
      );
      expect(_threadsIn(threadsLane), findsNothing);
    });

    testWidgets(
      'when Threads is clicked, the decisions page opens and Escape is pressed, '
      'then the page closes, Threads staying in its lane.',
      (tester) async {
        await threadsBesideP8(tester);

        await _clickAll(tester, threadsLane);
        await openPageIn(tester);
        await pressOn(tester, LogicalKeyboardKey.escape);

        expect(find.byType(PagePane).hitTestable(), findsNothing);
        expect(_threadsIn(threadsLane), findsOneWidget);
      },
    );

    testWidgets(
      "when the decisions page is opened from the chat's card and Escape is pressed, "
      'then the page closes, Threads staying in its lane.',
      (tester) async {
        await threadsBesideP8(tester);

        await tester.tap(find.text('Open page'));
        await letPageOpen(tester);
        await pressOn(tester, LogicalKeyboardKey.escape);

        expect(find.byType(PagePane).hitTestable(), findsNothing);
        expect(_threadsIn(threadsLane), findsOneWidget);
      },
    );

    testWidgets(
      "when a thread is given Threads' place, Expand is clicked, Ctrl+F is pressed and then Escape, "
      'then that thread has the whole window again.',
      (tester) async {
        await threadsBesideP8(tester);

        await _giveThreads(tester, Threaded.pause);
        await _click(tester, 'Expand', threadsLane);
        await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
        await letPageSettle(tester);
        await pressKey(tester, LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(
          tester.getRect(threadsLane),
          tester.getRect(find.byType(WindowBody)),
        );
        expect(_threadGiven(tester), Threaded.pause.id);
      },
    );

    testWidgets(
      "when a thread is given Threads' place, Expand is clicked, Ctrl+F is pressed, the window narrows to 1543 points and Escape is pressed, "
      'then that thread has the whole window again, in the panel.',
      (tester) async {
        await threadsBesideP8(tester);

        await _giveThreads(tester, Threaded.pause);
        await _click(tester, 'Expand', threadsLane);
        await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
        await letPageSettle(tester);
        setWindowSize(tester, _windowOf(1543));
        await letPageSettle(tester);
        await pressKey(tester, LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(threadsLane, findsNothing);
        expect(
          tester.getRect(sidePanel),
          tester.getRect(find.byType(WindowBody)),
        );
        expect(_threadGiven(tester), Threaded.pause.id);
      },
    );

    testWidgets(
      "when P8's Expand is clicked, Ctrl+F is pressed and then Escape, "
      'then P8 has the whole window again, over Threads.',
      (tester) async {
        await threadsBesideP8(tester);

        await _click(tester, 'Expand', sidePanel);
        await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
        await letPageSettle(tester);
        await pressKey(tester, LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(
          tester.getRect(sidePanel),
          tester.getRect(find.byType(WindowBody)),
        );
        expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
        expect(_threadsIn(threadsLane), findsNothing);
      },
    );

    testWidgets('when Tab goes round the window, '
        "then it comes on the chat's, Threads' and P8's in that order.", (
      tester,
    ) async {
      await threadsBesideP8(tester);

      final sides = <String>[];
      await tabTo(tester, doorTo(PanelKind.threads));
      for (var press = 0; press < 60 && !sides.contains('P8'); press++) {
        await pressOn(tester, LogicalKeyboardKey.tab);
        final at = FocusManager.instance.primaryFocus!.rect.center;
        final side = tester.getRect(threadsLane).contains(at)
            ? 'Threads'
            : tester.getRect(sidePanel).contains(at)
            ? 'P8'
            : 'the chat';
        if (sides.lastOrNull != side) sides.add(side);
      }

      expect(sides, ['the chat', 'Threads', 'P8']);
    });

    testWidgets("when the lane's line is dragged 60 px left, "
        'then Threads is 60 px wider, P8 as wide as it was.', (tester) async {
      await threadsBesideP8(tester);
      final p8 = tester.getRect(sidePanel);

      await dragMouse(tester, laneLineOf(tester), -60);
      await letPageSettle(tester);

      expect(
        tester.getSize(threadsLane).width,
        _about(SideWidths.laneLeast + 60 / Shell.zoom),
      );
      expect(tester.getRect(sidePanel), p8);
    });

    testWidgets("when the lane's line is dragged 60 px right, "
        'then Threads keeps its 400, its least.', (tester) async {
      await threadsBesideP8(tester);

      await dragMouse(tester, laneLineOf(tester), 60);
      await letPageSettle(tester);

      expect(tester.getSize(threadsLane).width, _about(SideWidths.laneLeast));
    });

    testWidgets(
      "when the lane's line is dragged 60 px left and double-clicked, "
      'then Threads is 400 wide again.',
      (tester) async {
        await threadsBesideP8(tester);

        await dragMouse(tester, laneLineOf(tester), -60);
        await letPageSettle(tester);
        await doubleClickAt(tester, laneLineOf(tester));
        await letPageSettle(tester);

        expect(tester.getSize(threadsLane).width, _about(SideWidths.laneLeast));
      },
    );

    testWidgets('when the window narrows to 1543 points, '
        'then Threads stands in the panel, over P8.', (tester) async {
      await threadsBesideP8(tester);

      setWindowSize(tester, _windowOf(1543));
      await letPageSettle(tester);

      expect(threadsLane, findsNothing);
      expect(_threadsIn(sidePanel), findsOneWidget);
      expect(find.byType(DecisionPane).hitTestable(), findsNothing);
    });

    testWidgets(
      "when the window narrows to 1543 points and Threads' × is clicked, "
      'then P8 is back in the panel.',
      (tester) async {
        await threadsBesideP8(tester);

        setWindowSize(tester, _windowOf(1543));
        await letPageSettle(tester);
        await _click(tester, _close, sidePanel);

        expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
        expect(find.byType(ChatThreads), findsNothing);
      },
    );

    testWidgets('when the window narrows to 1543 points and widens again, '
        'then Threads is back in its lane beside P8.', (tester) async {
      await threadsBesideP8(tester);

      setWindowSize(tester, _windowOf(1543));
      await letPageSettle(tester);
      setWindowSize(tester, _windowOf(1745));
      await letPageSettle(tester);

      expect(_threadsIn(threadsLane), findsOneWidget);
      expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
    });

    testWidgets(
      'when Threads looks for Pause and the window narrows to 1543 points, '
      'then it still looks for Pause, in the panel.',
      (tester) async {
        await threadsBesideP8(tester);

        await tester.enterText(_findIn(threadsLane), 'Pause');
        await letPageSettle(tester);
        setWindowSize(tester, _windowOf(1543));
        await letPageSettle(tester);

        expect(
          find.descendant(of: sidePanel, matching: find.text('Pause')),
          findsOneWidget,
        );
        expect(cardOf(Threaded.pause), findsOneWidget);
        expect(cardOf(Threaded.context), findsNothing);
      },
    );
  });

  group(
    'Given P8 opened beside Threads in its lane, in a window of 1745 points,',
    () {
      Future<void> p8BesideThreads(WidgetTester tester) async {
        await _start(tester, points: 1745);
        await goThrough(tester, PanelKind.threads);
        await _openP8(tester);
      }

      testWidgets(
        "when a thread's line in the chat is clicked and Escape is pressed, "
        'then that thread folds back among the others, P8 staying.',
        (tester) async {
          await p8BesideThreads(tester);

          await tester.ensureVisible(pillOf(Threaded.pause));
          await tester.tap(pillOf(Threaded.pause));
          await letPageSettle(tester);
          final opened = lookOf(tester, Threaded.pause);
          await pressOn(tester, LogicalKeyboardKey.escape);

          expect(opened, ThreadCardLook.whole);
          expect(lookOf(tester, Threaded.pause), isNot(ThreadCardLook.whole));
          expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
        },
      );

      testWidgets(
        "when a thread's line in the chat is clicked and Ctrl+F is pressed, "
        "then the cursor is in Threads' Find, P8 staying.",
        (tester) async {
          await p8BesideThreads(tester);

          await tester.ensureVisible(pillOf(Threaded.pause));
          await tester.tap(pillOf(Threaded.pause));
          await letPageSettle(tester);
          await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
          await letPageSettle(tester);

          expect(_cursorInFind(tester, threadsLane), isTrue);
          expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
        },
      );
    },
  );

  group(
    'Given P8 and then Threads opened in the panel, in a window of 1543 points,',
    () {
      Future<void> threadsOverP8(WidgetTester tester) async {
        await _start(tester, points: 1543);
        await _openP8(tester);
        await goThrough(tester, PanelKind.threads);
      }

      testWidgets('when the window widens to 1544, '
          'then Threads takes its lane, and P8 shows beside it.', (
        tester,
      ) async {
        await threadsOverP8(tester);

        setWindowSize(tester, _windowOf(1544));
        await letPageSettle(tester);

        expect(_threadsIn(threadsLane), findsOneWidget);
        expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
      });

      testWidgets(
        'when Threads is clicked, the window widens to 1544 and Ctrl+F is pressed, '
        "then the cursor is in Threads' Find, in its lane.",
        (tester) async {
          await threadsOverP8(tester);

          await _clickAll(tester, sidePanel);
          setWindowSize(tester, _windowOf(1544));
          await letPageSettle(tester);
          await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
          await letPageSettle(tester);

          expect(_threadsIn(threadsLane), findsOneWidget);
          expect(_cursorInFind(tester, threadsLane), isTrue);
        },
      );

      testWidgets(
        'when Threads is clicked, the window widens to 1544 and Escape is pressed, '
        "then Threads' lane closes, P8 staying.",
        (tester) async {
          await threadsOverP8(tester);

          await _clickAll(tester, sidePanel);
          setWindowSize(tester, _windowOf(1544));
          await letPageSettle(tester);
          await pressOn(tester, LogicalKeyboardKey.escape);

          expect(threadsLane, findsNothing);
          expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
        },
      );
    },
  );

  group(
    'Given Threads in its lane beside P8 in a window of 1745 points that keeps its view,',
    () {
      late FakeBackend backend;
      late FakeHandedView kept;
      late FakeFrame frame;

      setUp(() {
        backend = withThreads(PagesPage.backend());
        kept = FakeHandedView();
        frame = FakeFrame();
      });

      /// Starts Ruddr as it was last left, nothing for the first time.
      Future<void> start(WidgetTester tester) => startRuddr(
        tester,
        backend,
        kept: kept,
        frame: frame,
        size: _windowOf(1745),
      );

      Future<void> threadsBesideP8(WidgetTester tester) async {
        await start(tester);
        await showChat(tester, PagesPage.chat.id);
        await _openP8(tester);
        await goThrough(tester, PanelKind.threads);
      }

      testWidgets('when Ruddr is closed and started again, '
          'then Threads stands in its lane as it did, beside P8.', (
        tester,
      ) async {
        await threadsBesideP8(tester);
        final stood = _widths(tester);

        await closeRuddr(tester);
        await start(tester);

        expect(_widths(tester), stood);
        expect(_threadsIn(threadsLane), findsOneWidget);
        expect(find.byType(DecisionPane).hitTestable(), findsOneWidget);
      });

      testWidgets(
        "when the lane's line is dragged 60 px left, and Ruddr is closed and started again, "
        'then Threads stands in its lane as wide as it was left.',
        (tester) async {
          await threadsBesideP8(tester);

          await dragMouse(tester, laneLineOf(tester), -60);
          await letPageSettle(tester);
          final left = tester.getSize(threadsLane).width;
          await closeRuddr(tester);
          await start(tester);

          expect(left, greaterThan(SideWidths.laneLeast));
          expect(tester.getSize(threadsLane).width, left);
        },
      );
    },
  );

  group(
    'Given Threads in its lane beside the decisions page at Design pages, and Search with neither, in a window of 1745 points,',
    () {
      late FakeFrame frame;
      late FakeInstall install;

      setUp(() {
        frame = FakeFrame();
        install = FakeInstall(build: 'b2');
      });

      Future<void> threadsBesideThePage(WidgetTester tester) async {
        await startWithPage(
          tester,
          withThreads(PagesPage.backend()),
          FakePageWeb(),
          frame: frame,
          size: _windowOf(1745),
          overrides: runningBuild('b1', install: install),
        );
        await openPageIn(tester);
        await goThrough(tester, PanelKind.threads);
      }

      testWidgets('when Search opens, '
          'then no lane stands beside it.', (tester) async {
        await threadsBesideThePage(tester);

        await showChat(tester, ChatState.search.id);
        await letPageSettle(tester);

        expect(threadsLane, findsNothing);
      });

      testWidgets('when Search opens and then Design pages again, '
          'then its Threads stands in its lane as it did, beside the page.', (
        tester,
      ) async {
        await threadsBesideThePage(tester);
        final stood = _widths(tester);

        await showChat(tester, ChatState.search.id);
        await letPageSettle(tester);
        await showChat(tester, PagesPage.chat.id);
        await letPageSettle(tester);

        expect(_widths(tester), stood);
        expect(_threadsIn(threadsLane), findsOneWidget);
        expect(find.byType(PagePane).hitTestable(), findsOneWidget);
      });

      testWidgets('when Reopen is clicked and the app it starts comes up, '
          'then Threads stands in its lane as it did, beside the page.', (
        tester,
      ) async {
        await threadsBesideThePage(tester);
        final stood = _widths(tester);

        await tester.tap(find.byType(ReopenButton));
        await tester.pump();
        await startReopened(
          tester,
          install.starts.single,
          backend: withThreads(PagesPage.backend()),
          frame: frame,
          web: FakePageWeb(),
        );

        expect(_widths(tester), stood);
        expect(_threadsIn(threadsLane), findsOneWidget);
        expect(find.byType(PagePane).hitTestable(), findsOneWidget);
      });
    },
  );

  testWidgets(
    'Given Threads in the panel of Design pages in a window of 1543 points, '
    "when the chat's Threads is clicked again, "
    'then the panel closes (A793).',
    (tester) async {
      await _start(tester, points: 1543);
      await goThrough(tester, PanelKind.threads);

      await goThrough(tester, PanelKind.threads);

      expect(sidePanel, findsNothing);
      expect(threadsLane, findsNothing);
    },
  );

  testWidgets(
    'Given Threads in its lane beside the decisions page at Design pages, in a window of 1745 points, '
    "when the chat's Threads is clicked again, "
    'then its lane alone closes, the page staying (A793).',
    (tester) async {
      await _start(tester, points: 1745);
      await openPageIn(tester);
      await goThrough(tester, PanelKind.threads);

      await goThrough(tester, PanelKind.threads);

      expect(threadsLane, findsNothing);
      expect(find.byType(PagePane).hitTestable(), findsOneWidget);
    },
  );

  group('Given P8 beside Design pages in a window of 1745 points,', () {
    /// Where the chat ends and Threads' lane stands, now.
    ({double chat, double left, double right}) laneNow(WidgetTester tester) {
      final lane = tester.getRect(threadsLane);
      return (chat: chatOf(tester).right, left: lane.left, right: lane.right);
    }

    testWidgets(
      "when the chat's Threads is clicked, "
      "then midway its lane is on its way out from under P8's edge, over the chat, which ends where the lane comes to rest (A794).",
      (tester) async {
        await _start(tester, points: 1745);
        await _openP8(tester);

        await tester.tap(doorTo(PanelKind.threads));
        await tester.pump();
        await tester.pump(midMotion);

        final (:chat, :left, :right) = laneNow(tester);
        final p8 = tester.getRect(sidePanel);
        expect(left, inExclusiveRange(p8.left - SideWidths.laneLeast, p8.left));
        expect(right, greaterThan(p8.left));
        await letPageSettle(tester);
        expect(chat, _about(laneNow(tester).left));
      },
    );

    testWidgets("when the chat's Threads is clicked, "
        "then within motion.md's limit its lane is at rest.", (tester) async {
      await _start(tester, points: 1745);
      await _openP8(tester);

      await tester.tap(doorTo(PanelKind.threads));
      await tester.pump();
      await tester.pump(motionLimit);
      final there = laneNow(tester);
      await letPageSettle(tester);

      expect(there, laneNow(tester));
    });

    testWidgets("when the chat's Threads is clicked under reduced motion, "
        'then the next frame has its lane at rest.', (tester) async {
      setReducedMotion(tester);
      await _start(tester, points: 1745);
      await _openP8(tester);

      await tester.tap(doorTo(PanelKind.threads));
      await tester.pump();
      await tester.pump();
      final next = laneNow(tester);
      await letPageSettle(tester);

      expect(next, laneNow(tester));
    });
  });
}
