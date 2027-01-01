import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/agent_card_test.dart' show chooseAgent;
import '../shell/new_chat_runs_on_test.dart' show tapInCard;
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/new_chat_card.dart';
import '../support/phone.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/system.dart';
import 'new_chat_name_test.dart' show nameNewChat;
import 'sideways_test.dart' show setSideways, sideways;

// A new chat on the phone, captured (A820; phone.md, *New chat*), for the
// coordinator to look at: at rest, over the keyboard, with long names, in no
// project, at the largest text, turned sideways, on Grok after a pick, and Ask
// an agent's New chat.

/// The room the owner's phone gives the app between its bars, and how tall its
/// keyboard stands.
const _owners = Size(412, 861);
const _keyboard = 330.0;

void main() {
  testWidgets('Given a new chat on the phone in the light theme, '
      'when the screen is captured, '
      'then the capture is the size of the phone (A820).', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await openNewChatOnPhone(tester, NewChatOn.backend(), size: _owners);

    final size = await captureWindow(tester, 'new-chat-phone');

    expect(size, _owners);
  });

  testWidgets('Given a new chat on the phone in the dark theme, '
      'when the screen is captured, '
      'then the capture is the size of the phone (A820).', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await openNewChatOnPhone(tester, NewChatOn.backend(), size: _owners);

    final size = await captureWindow(tester, 'new-chat-phone.dark');

    expect(size, _owners);
  });

  testWidgets('Given a new chat on the phone in the light theme, '
      'when the keyboard is up and the screen is captured, '
      'then the capture is the size of the phone (A820).', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await openNewChatOnPhone(tester, NewChatOn.backend(), size: _owners);
    await raiseKeyboard(tester, _keyboard);
    await settle(tester);

    final size = await captureWindow(tester, 'new-chat-keyboard-phone');

    expect(size, _owners);
  });

  testWidgets('Given a new chat on the phone in the dark theme, '
      'when the keyboard is up and the screen is captured, '
      'then the capture is the size of the phone (A820).', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await openNewChatOnPhone(tester, NewChatOn.backend(), size: _owners);
    await raiseKeyboard(tester, _keyboard);
    await settle(tester);

    final size = await captureWindow(tester, 'new-chat-keyboard-phone.dark');

    expect(size, _owners);
  });

  testWidgets('Given a new chat on the phone, in a project with a long name, '
      'when you give it a long name and the screen is captured, '
      'then the capture is the size of the phone (A820).', (tester) async {
    await openNewChatOnPhone(tester, NewChatOn.backend(), size: _owners);
    await chooseNewChatsProject(tester, NewChatOn.tideTables.name);
    await nameNewChat(tester, 'Count the free berths before the regatta');
    await settle(tester);

    final size = await captureWindow(tester, 'new-chat-long-phone');

    expect(size, _owners);
  });

  testWidgets('Given a new chat on the phone, '
      'when No project is chosen and the screen is captured, '
      'then the capture is the size of the phone (A820).', (tester) async {
    await openNewChatOnPhone(tester, NewChatOn.backend(), size: _owners);
    await chooseNewChatsProject(tester, 'No project');

    final size = await captureWindow(tester, 'new-chat-no-project-phone');

    expect(size, _owners);
  });

  testWidgets('Given a phone at its largest text, '
      'when a new chat is opened and the screen is captured, '
      'then the capture is the size of the phone (A820).', (tester) async {
    setTextScale(tester, largestText);
    await openNewChatOnPhone(tester, NewChatOn.backend(), size: _owners);

    final size = await captureWindow(tester, 'new-chat-largest-text-phone');

    expect(size, _owners);
  });

  testWidgets('Given a new chat on the phone, '
      'when the phone is turned sideways and the screen is captured, '
      'then the capture is the size of a phone turned sideways (A820).', (
    tester,
  ) async {
    await openNewChatOnPhone(tester, NewChatOn.backend(), size: _owners);
    setSideways(tester);
    await settle(tester);

    final size = await captureWindow(tester, 'new-chat-sideways-phone');

    expect(size, sideways);
  });

  testWidgets('Given a new chat on the phone, '
      'when Grok 4.6 is picked in its card, the keyboard comes up and the screen is captured, '
      'then the capture is the size of the phone (A820).', (tester) async {
    await openNewChatOnPhone(tester, NewChatOn.backend(), size: _owners);
    await chooseAgent(tester, 'Grok');
    await tapInCard(tester, 'Grok 4.6');
    await raiseKeyboard(tester, _keyboard);
    await settle(tester);

    final size = await captureWindow(tester, 'new-chat-grok-phone');

    expect(size, _owners);
  });

  testWidgets("Given harbor's PRs on the phone, "
      "when you ask from #5602's row, tap New chat and the screen is captured, "
      'then the capture is the size of the phone (A820).', (tester) async {
    await startOnHarborPhone(tester, NewChatOn.onAll(HarborAsk.backend()));
    await pressRowLong(tester, 5602);
    await tapInRowMenu(tester, 'Ask an agent');
    await clickInSheet(tester, 'New chat');

    final size = await captureWindow(tester, 'ask-new-chat-phone');

    expect(size, phoneDrawing);
  });

  testWidgets(
    "Given harbor's PRs on the phone, "
    "when you ask from #5602's row, tap New chat, pick Grok 4.6 in its card and the screen is captured, "
    'then the capture is the size of a phone drawing (A820).',
    (tester) async {
      await startOnHarborPhone(tester, NewChatOn.onAll(HarborAsk.backend()));
      await pressRowLong(tester, 5602);
      await tapInRowMenu(tester, 'Ask an agent');
      await clickInSheet(tester, 'New chat');
      await chooseAgent(tester, 'Grok');
      await tapInCard(tester, 'Grok 4.6');

      final size = await captureWindow(tester, 'ask-new-chat-grok-phone');

      expect(size, phoneDrawing);
    },
  );
}
