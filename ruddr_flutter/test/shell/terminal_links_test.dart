import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';

import '../support/fixtures.dart';
import '../support/images.dart' show fakeClipboard;
import '../support/motion.dart';
import '../support/pages.dart' show FakePageWeb;
import '../support/side_lines.dart' show mouseCursor;
import '../support/terminal.dart';
import 'live_terminal_test.dart' show letItDraw;
import 'screen_view_test.dart'
    show clickIntoScreen, keysNote, openRetryFixScreen, pressCtrlC;

// In an agent's terminal, a link opens and what you select copies, as in
// VS Code's own terminal (terminal.md, *Ctrl+click opens a link* and
// *Ctrl+C copies what you selected*): on Claude's login screen, as A252's
// probe recorded hc's paint of it, its sign-in address broken over two
// lines, and on a link the agent marked as one (OSC 8).

/// The screen view.
Finder get screenView => find.byType(ScreenView);

/// Opens Retry fix's screen on [backend], its live pages on [web], and has
/// its agent print [printed] on it.
Future<void> showPrinting(
  WidgetTester tester,
  FakeBackend backend,
  FakePageWeb web,
  String printed,
) async {
  await openRetryFixScreen(
    tester,
    backend,
    overrides: [pageWebProvider.overrideWithValue(web)],
  );
  backend.printOnTerminal(ChatState.retryFix.id, printed);
  await letItDraw(tester);
}

/// Clicks [at] in the window with Ctrl held, and waits out what that
/// opens.
Future<void> ctrlClickAt(WidgetTester tester, Offset at) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.tapAt(at, kind: PointerDeviceKind.mouse);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump(kDoubleTapTimeout);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Drags the mouse from [from] to [to] in the window, as a selection is
/// made, and lets go.
Future<void> dragAcross(WidgetTester tester, Offset from, Offset to) async {
  final mouse = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
  await mouse.moveTo(Offset.lerp(from, to, .5)!);
  await tester.pump();
  await mouse.moveTo(to);
  await tester.pump();
  await mouse.up();
  await tester.pump(kDoubleTapTimeout);
}

/// Where the login screen's address starts, on its first line.
Offset addressStart(WidgetTester tester) =>
    terminalCellOf(tester, screenView, 'https://claude.ai/oauth');

/// Past the end of the login screen's address, on its second line.
Offset pastAddressEnd(WidgetTester tester) =>
    terminalCellOf(tester, screenView, 'OntoTheNextLineWhole123', at: 30);

void main() {
  group("Given Retry fix's agent at Claude's login on a terminal 56 columns wide, "
      'and its sign-in address broken over two lines,', () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..terminalSizes[ChatState.retryFix.id] = (56, 40);
      web = FakePageWeb();
    });

    testWidgets('when its first line is clicked with Ctrl held, '
        'then the whole address opens beside the chat.', (tester) async {
      await showPrinting(tester, backend, web, hcPaintClaudeLogin);

      await ctrlClickAt(
        tester,
        terminalCellOf(tester, screenView, 'claude.ai/oauth'),
      );

      expect(web.shownSite.loads, [Uri.parse(claudeLoginUrl)]);
    });

    testWidgets('when its second line is clicked with Ctrl held, '
        'then the whole address opens beside the chat.', (tester) async {
      await showPrinting(tester, backend, web, hcPaintClaudeLogin);

      await ctrlClickAt(
        tester,
        terminalCellOf(tester, screenView, 'OntoTheNextLineWhole123', at: 4),
      );

      expect(web.shownSite.loads, [Uri.parse(claudeLoginUrl)]);
    });

    testWidgets('when its second line is clicked without Ctrl, '
        'then nothing opens, and the keys are yours.', (tester) async {
      await showPrinting(tester, backend, web, hcPaintClaudeLogin);

      await tester.tapAt(
        terminalCellOf(tester, screenView, 'OntoTheNextLineWhole123', at: 4),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(kDoubleTapTimeout);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        (opened: web.sites.length, keys: keysNote.evaluate().length),
        (opened: 0, keys: 1),
      );
    });

    testWidgets('when the mouse rests on its second line and Ctrl goes down, '
        "then the pointer is a link's hand.", (tester) async {
      await showPrinting(tester, backend, web, hcPaintClaudeLogin);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(
        terminalCellOf(tester, screenView, 'OntoTheNextLineWhole123', at: 4),
      );
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      expect(mouseCursor, SystemMouseCursors.click);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    });

    testWidgets(
      'when the room right of its first line, past its 56 columns, is clicked with Ctrl held, '
      'then nothing opens.',
      (tester) async {
        await showPrinting(tester, backend, web, hcPaintClaudeLogin);
        final lastCell = terminalCellOf(
          tester,
          screenView,
          'z-ProbeLoginWrapsHere0',
          at: 21,
        );

        await ctrlClickAt(
          tester,
          lastCell.translate(3 * terminalCellSize(tester, screenView).width, 0),
        );

        expect(web.sites, isEmpty);
      },
    );

    testWidgets(
      'when the mouse rests on its second line with Ctrl held and the agent writes "  * Building" over that line, '
      "then the pointer is no link's hand.",
      (tester) async {
        await showPrinting(tester, backend, web, hcPaintClaudeLogin);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(
          terminalCellOf(tester, screenView, 'OntoTheNextLineWhole123', at: 4),
        );
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
        addTearDown(
          () => tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft),
        );

        final line = terminalLineOf(
          tester,
          screenView,
          'OntoTheNextLineWhole123',
        );
        backend.printOnTerminal(
          ChatState.retryFix.id,
          '\x1b[${line + 1};1H\x1b[2K  * Building',
        );
        await letItDraw(tester);

        expect(mouseCursor, SystemMouseCursors.basic);
      },
    );

    testWidgets(
      'when the address is dragged across from its start to past its end and Ctrl+C is pressed, '
      'then the clipboard holds the whole address as one line, and nothing goes to the agent.',
      (tester) async {
        await showPrinting(tester, backend, web, hcPaintClaudeLogin);
        final clipboard = fakeClipboard(tester);

        await dragAcross(tester, addressStart(tester), pastAddressEnd(tester));
        await pressCtrlC(tester);

        expect(
          (
            copied: clipboard.text,
            typed: backend.typedIn(ChatState.retryFix.id),
            asked: find.text('Send Ctrl+C to the agent?').evaluate().length,
          ),
          (copied: claudeLoginUrl, typed: '', asked: 0),
        );
      },
    );

    testWidgets(
      'when its terminal is clicked into, the address dragged across and Ctrl+C pressed, '
      'then the clipboard holds the whole address, the keys stay yours, and no key goes to the agent.',
      (tester) async {
        await showPrinting(tester, backend, web, hcPaintClaudeLogin);
        final clipboard = fakeClipboard(tester);

        await clickIntoScreen(tester);
        await dragAcross(tester, addressStart(tester), pastAddressEnd(tester));
        await pressCtrlC(tester);

        expect(
          (
            copied: clipboard.text,
            keys: keysNote.evaluate().length,
            typed: backend
                .typedIn(ChatState.retryFix.id)
                .replaceAll(focusInReport, ''),
          ),
          (copied: claudeLoginUrl, keys: 1, typed: ''),
        );
      },
    );

    testWidgets(
      'when its terminal is clicked into, the address dragged across, the terminal clicked again and Ctrl+C pressed, '
      'then Ctrl+C asks first, and no key goes to the agent yet.',
      (tester) async {
        await showPrinting(tester, backend, web, hcPaintClaudeLogin);
        final clipboard = fakeClipboard(tester);

        await clickIntoScreen(tester);
        await dragAcross(tester, addressStart(tester), pastAddressEnd(tester));
        await clickIntoScreen(tester);
        await pressCtrlC(tester);
        await tester.pump(motionLimit);

        expect(
          (
            asked: find.text('Send Ctrl+C to the agent?').evaluate().length,
            copied: clipboard.text,
            typed: backend
                .typedIn(ChatState.retryFix.id)
                .replaceAll(focusInReport, ''),
          ),
          (asked: 1, copied: '', typed: ''),
        );
      },
    );
  });

  group(
    "Given Retry fix's agent printing a sign-in address whose next= is an address of its own, "
    'and its state= ending in an underscore,',
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        );
        web = FakePageWeb();
      });

      testWidgets('when its next= address is clicked with Ctrl held, '
          'then the whole sign-in address opens, its underscore kept.', (
        tester,
      ) async {
        await showPrinting(
          tester,
          backend,
          web,
          'Sign in: https://example.com/login?next=https://example.com/back'
          '&state=a_\r\n',
        );

        await ctrlClickAt(
          tester,
          terminalCellOf(tester, screenView, 'example.com/back'),
        );

        expect(web.shownSite.loads, [
          Uri.parse(
            'https://example.com/login?next=https://example.com/back&state=a_',
          ),
        ]);
      });
    },
  );

  group(
    'Given Retry fix\'s agent printing "left" and "right" seven spaces apart,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        );
      });

      testWidgets(
        'when its terminal is clicked into, the seven spaces dragged across and Ctrl+C pressed, '
        'then the clipboard holds the seven spaces, and Ctrl+C neither asks nor goes to the agent.',
        (tester) async {
          await showPrinting(
            tester,
            backend,
            FakePageWeb(),
            'left       right\r\n',
          );
          final clipboard = fakeClipboard(tester);

          await clickIntoScreen(tester);
          await dragAcross(
            tester,
            terminalCellOf(tester, screenView, 'left', at: 4),
            terminalCellOf(tester, screenView, 'left', at: 10),
          );
          await pressCtrlC(tester);
          await tester.pump(motionLimit);

          expect(
            (
              copied: clipboard.text,
              asked: find.text('Send Ctrl+C to the agent?').evaluate().length,
              typed: backend
                  .typedIn(ChatState.retryFix.id)
                  .replaceAll(focusInReport, ''),
            ),
            (copied: '       ', asked: 0, typed: ''),
          );
        },
      );
    },
  );

  group(
    'Given Retry fix\'s agent printing "Read the guide.", '
    'and "the guide" marked as a link to https://example.com/guide (OSC 8),',
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        );
        web = FakePageWeb();
      });

      testWidgets('when "the guide" is clicked with Ctrl held, '
          'then https://example.com/guide opens beside the chat.', (
        tester,
      ) async {
        await showPrinting(
          tester,
          backend,
          web,
          'Read \x1b]8;;https://example.com/guide\x1b\\the guide'
          '\x1b]8;;\x1b\\.\r\n',
        );

        await ctrlClickAt(
          tester,
          terminalCellOf(tester, screenView, 'the guide', at: 4),
        );

        expect(web.shownSite.loads, [Uri.parse('https://example.com/guide')]);
      });
    },
  );

  group(
    'Given Retry fix\'s agent printing two addresses in brackets side by side, "(https://example.com/guide),(https://example.org/ticket)",',
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        );
        web = FakePageWeb();
      });

      testWidgets('when the second is clicked with Ctrl held, '
          'then https://example.org/ticket opens beside the chat.', (
        tester,
      ) async {
        await showPrinting(
          tester,
          backend,
          web,
          '(https://example.com/guide),(https://example.org/ticket)\r\n',
        );

        await ctrlClickAt(
          tester,
          terminalCellOf(tester, screenView, 'example.org'),
        );

        expect(web.shownSite.loads, [Uri.parse('https://example.org/ticket')]);
      });

      testWidgets('when the first is clicked with Ctrl held, '
          'then https://example.com/guide opens beside the chat.', (
        tester,
      ) async {
        await showPrinting(
          tester,
          backend,
          web,
          '(https://example.com/guide),(https://example.org/ticket)\r\n',
        );

        await ctrlClickAt(
          tester,
          terminalCellOf(tester, screenView, 'example.com'),
        );

        expect(web.shownSite.loads, [Uri.parse('https://example.com/guide')]);
      });
    },
  );

  group("Given Retry fix's agent printing https://example.com/docs/café,", () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      );
      web = FakePageWeb();
    });

    testWidgets(
      'when it is clicked with Ctrl held, '
      'then https://example.com/docs/café opens beside the chat, its é kept.',
      (tester) async {
        await showPrinting(
          tester,
          backend,
          web,
          'Read https://example.com/docs/caf\u00e9\r\n',
        );

        await ctrlClickAt(tester, terminalCellOf(tester, screenView, 'docs'));

        expect(web.shownSite.loads, [
          Uri.parse('https://example.com/docs/caf\u00e9'),
        ]);
      },
    );
  });

  group("Given Retry fix's agent printing 120 numbered lines and then https://example.com/guide, "
      'and the mouse resting on that address with Ctrl held,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      );
    });

    testWidgets('when the wheel turns up through its history, the mouse still, '
        "then the pointer is no link's hand.", (tester) async {
      await showPrinting(
        tester,
        backend,
        FakePageWeb(),
        '${[for (var line = 1; line <= 120; line++) 'line $line'].join('\r\n')}'
        '\r\nhttps://example.com/guide\r\n',
      );
      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        mouse.hover(terminalCellOf(tester, screenView, 'example.com')),
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      addTearDown(() => tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft));

      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -600)));
      await settle(tester);

      expect(mouseCursor, SystemMouseCursors.basic);
    });
  });
}
