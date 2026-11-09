import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../shell/from_agents_captures_test.dart'
    show openOnDesktop, openOnPhone;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// Search's thread as the page draws it, then your next ask, a call that
/// ended and one that runs on: the chat page's `d-command`.
final thread = [
  ...ChatState.searchThread,
  YourMessage(
    id: 'search-8',
    at: DateTime(2026, 11, 6, 14, 30),
    text: 'Capture B with no search history too.',
  ),
  ToolCall(
    id: 'search-9',
    at: DateTime(2026, 11, 6, 14, 30, 20),
    name: 'Read',
    summary: '~/code/Larch/lib/search/empty_state.dart',
    callId: 'toolu-read',
  ),
  ToolCall(
    id: 'search-10',
    at: DateTime(2026, 11, 6, 14, 30, 40),
    name: 'Bash',
    summary: 'Capture B with no search history',
    callId: 'toolu-capture',
    running: true,
  ),
];

/// The chats, Search's agent at work on that call since 14:30:40.
final chats = [
  for (final chat in ChatState.chats)
    if (chat.id == ChatState.search.id)
      chat.copyWith(
        state: AgentState.working,
        since: DateTime(2026, 11, 6, 14, 30),
        running: true,
        command: 'Capture B with no search history',
        commandSince: DateTime(2026, 11, 6, 14, 30, 40),
      )
    else
      chat,
];

void main() {
  testWidgets(
    'Given Search\'s agent running a call that its thread holds, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(tester, chats: chats, thread: thread);

      final size = await captureWindow(tester, 'live-call.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s agent running a call that its thread holds, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(tester, chats: chats, thread: thread);

      final size = await captureWindow(tester, 'live-call.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s agent running a call that its thread holds on the phone, in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnPhone(tester, chats: chats, thread: thread);

      final size = await captureWindow(tester, 'phone-live-call.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Search\'s agent running a call that its thread holds on the phone, in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnPhone(tester, chats: chats, thread: thread);

      final size = await captureWindow(tester, 'phone-live-call.dark');

      expect(size, phoneDrawing);
    },
  );
}
