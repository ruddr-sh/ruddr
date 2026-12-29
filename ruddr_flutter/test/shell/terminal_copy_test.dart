import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:xterm2/xterm.dart' show TerminalView;

import '../support/chat_terminals.dart';
import '../support/fixtures.dart';
import '../support/images.dart' show fakeClipboard;
import '../support/motion.dart';
import '../support/terminal.dart';
import 'live_terminal_test.dart';
import 'screen_view_test.dart' show pressCtrlC;
import 'terminal_links_test.dart' show dragAcross;

// What you select in a terminal goes as you copy it, and as you type (A627;
// terminal.md, *Ctrl+C copies what you selected*), so that Ctrl+C after it
// stops the program, as in VS Code's own terminal on Windows.

void main() {
  group(
    'Given bash, a terminal of yours of Search holding your keys, port 3000 is taken on its screen, '
    'and 3000 dragged across in it,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(chats: ChatState.chats)
          ..yourScreens['t-bash'] = 'port 3000 is taken'
          ..addChatTerminal(
            ChatTerminal(
              address: 't-bash',
              chat: ChatState.search.id,
              name: 'bash',
              startedAt: DateTime(2026, 11, 6, 14, 2),
            ),
          ),
      );

      Future<void> dragged(WidgetTester tester) async {
        await startOnTerminals(tester, backend, chat: ChatState.search.id);
        await openTerminals(tester);
        await letItDraw(tester);
        await clickIntoTerminal(
          tester,
          yourTerminal,
          kind: PointerDeviceKind.mouse,
        );
        await dragAcross(
          tester,
          terminalCellOf(tester, yourTerminal, '3000'),
          terminalCellOf(tester, yourTerminal, '3000', at: 4),
        );
      }

      testWidgets('when you press Ctrl+C twice, '
          'then the first copies 3000, and the second goes to its shell.', (
        tester,
      ) async {
        final clipboard = fakeClipboard(tester);
        await dragged(tester);

        await pressCtrlC(tester);
        final typedFirst = backend.typedInYours('t-bash');
        await pressCtrlC(tester);

        expect(clipboard.text, contains('3000'));
        expect(typedFirst, isEmpty);
        expect(backend.typedInYours('t-bash'), keyBytes.ctrlC);
      });

      testWidgets('when you press Enter and then Ctrl+C, '
          'then its shell gets both, and nothing is copied.', (tester) async {
        final clipboard = fakeClipboard(tester);
        await dragged(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await pressCtrlC(tester);

        expect(
          backend.typedInYours('t-bash'),
          '${keyBytes.enter}${keyBytes.ctrlC}',
        );
        expect(clipboard.text, isEmpty);
      });

      testWidgets('when its program prints more, '
          'then 3000 stays selected.', (tester) async {
        await dragged(tester);

        backend.printOnChatTerminal('t-bash', '\r\nretrying');
        await letItDraw(tester);

        expect(
          tester
              .widget<TerminalView>(terminalIn(yourTerminal))
              .controller!
              .selection,
          isNotNull,
        );
      });
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its terminal holding your keys, ready dragged across in it, "
    'when you press Ctrl+C twice, '
    'then the first copies ready, and the second asks to send it to the agent.',
    (tester) async {
      final backend = retryFixShowing('ready');
      await openRetryFixScreen(tester, backend);
      final clipboard = fakeClipboard(tester);
      await clickIntoTerminal(tester, screenView);
      await dragAcross(
        tester,
        terminalCellOf(tester, screenView, 'ready'),
        terminalCellOf(tester, screenView, 'ready', at: 8),
      );

      await pressCtrlC(tester);
      await settle(tester);
      final askedFirst = find
          .text('Send Ctrl+C to the agent?')
          .evaluate()
          .length;
      await pressCtrlC(tester);
      await settle(tester);

      expect(clipboard.text.trimRight(), 'ready');
      expect(askedFirst, 0);
      expect(find.text('Send Ctrl+C to the agent?'), findsOneWidget);
    },
  );
}
