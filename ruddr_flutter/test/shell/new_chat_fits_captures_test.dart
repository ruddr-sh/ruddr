import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/new_chat_card.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import 'agent_card_test.dart' show chooseAgent;
import 'new_chat_runs_on_test.dart' show openNewChat, tapInCard;

// New chat's card on the desktop with nothing under its rows, captured (A820;
// picker.md, *A new chat*), for the coordinator to look at: a new chat, one on
// Grok after a pick, and Ask an agent's New chat.

void main() {
  testWidgets('Given Search open on the desktop, '
      'when a new chat is opened from it and the window is captured, '
      'then the capture is the size of a desktop drawing (A820).', (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    await openNewChat(tester, NewChatOn.backend());

    final size = await captureWindow(tester, 'new-chat');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a new chat on the desktop, '
      'when Grok 4.6 is picked in its card and the window is captured, '
      'then the capture is the size of a desktop drawing (A820).', (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    await openNewChat(tester, NewChatOn.backend());
    await chooseAgent(tester, 'Grok');
    await tapInCard(tester, 'Grok 4.6');

    final size = await captureWindow(tester, 'new-chat-grok');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given harbor's PRs on the desktop, "
    "when you ask from #5602's row, click New chat and the window is captured, "
    'then the capture is the size of a desktop drawing (A820).',
    (tester) async {
      await startOnHarbor(tester, NewChatOn.onAll(HarborAsk.backend()));
      await askFromRow(tester, 5602);
      await clickInSheet(tester, 'New chat');

      final size = await captureWindow(tester, 'ask-new-chat');

      expect(size, desktopDrawing);
    },
  );
}
