import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../shell/live_terminal_test.dart' show letItDraw;
import '../support/fixtures.dart';
import '../support/images.dart' show fakeClipboard;
import '../support/motion.dart';
import '../support/pages.dart' show FakePageWeb;
import '../support/terminal.dart';
import 'emergency_test.dart'
    show emergency, onScreen, pumpThrough, pushRetryFixScreen;

// On the phone, a tap on a link in the agent's terminal opens it, as
// Ctrl+click does on the desktop (terminal.md, *On the phone*), and its
// Ctrl+C copies what you selected: on Claude's login screen, as A252's
// probe recorded hc's paint of it.

void main() {
  group(
    "Given Retry fix's agent at Claude's login on the phone, its terminal 56 columns wide, "
    'and its sign-in address broken over two lines,',
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        )..terminalSizes[ChatState.retryFix.id] = (56, 40);
        web = FakePageWeb();
      });

      Future<void> showLogin(WidgetTester tester) async {
        await pushRetryFixScreen(
          tester,
          backend,
          overrides: [pageWebProvider.overrideWithValue(web)],
        );
        backend.printOnTerminal(ChatState.retryFix.id, hcPaintClaudeLogin);
        await letItDraw(tester);
      }

      testWidgets('when its second line is pressed long and let go, '
          'then nothing opens.', (tester) async {
        await showLogin(tester);

        await tester.longPressAt(
          terminalCellOf(tester, emergency, 'OntoTheNextLineWhole123', at: 4),
        );
        await tester.pump(kDoubleTapTimeout);
        await tester.pump(motionLimit);
        await tester.pump();

        expect(web.sites, isEmpty);
      });

      testWidgets(
        'when "Paste" is pressed long, which selects it, and then ^C is tapped, '
        'then the clipboard holds "Paste", and Ctrl+C neither asks nor goes to the agent.',
        (tester) async {
          await showLogin(tester);
          final clipboard = fakeClipboard(tester);

          await tester.longPressAt(
            terminalCellOf(tester, emergency, 'Paste code', at: 2),
          );
          await tester.pump(kDoubleTapTimeout);
          await tester.tap(onScreen(find.text('^C')));
          await pumpThrough(tester);

          expect(
            (
              copied: clipboard.text,
              asked: onScreen(
                find.text('Send Ctrl+C to the agent?'),
              ).evaluate().length,
              typed: backend.typedIn(ChatState.retryFix.id),
            ),
            (copied: 'Paste', asked: 0, typed: ''),
          );
        },
      );

      testWidgets('when its second line is tapped, '
          'then the whole address opens, and the keyboard stays down.', (
        tester,
      ) async {
        await showLogin(tester);

        await tester.tapAt(
          terminalCellOf(tester, emergency, 'OntoTheNextLineWhole123', at: 4),
        );
        await tester.pump(kDoubleTapTimeout);
        await tester.pump(motionLimit);
        await tester.pump();

        expect(
          (
            opened: web.shownSite.loads.join(' '),
            keyboard: tester.testTextInput.isVisible,
          ),
          (opened: claudeLoginUrl, keyboard: false),
        );
      });
    },
  );
}
