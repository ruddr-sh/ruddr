import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';

import '../shell/call_icons_test.dart' show pointAtIconOf;
import '../shell/from_agents_captures_test.dart'
    show openOnDesktop, openOnPhone;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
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
    kind: ToolKind.read,
    summary: '~/code/Larch/lib/search/empty_state.dart',
    files: ['~/code/Larch/lib/search/empty_state.dart'],
    callId: 'toolu-read',
  ),
  ToolCall(
    id: 'search-10',
    at: DateTime(2026, 11, 6, 14, 30, 40),
    name: 'Bash',
    kind: ToolKind.run,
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

/// Search's thread as the page draws it, then your next ask, five calls that
/// ended and its capture of B, which runs on.
final longThread = [
  ...ChatState.searchThread,
  YourMessage(
    id: 'search-8',
    at: DateTime(2026, 11, 6, 14, 30),
    text: 'Capture B with no search history too.',
  ),
  for (final (n, name, kind, summary, file) in [
    (
      9,
      'Read',
      ToolKind.read,
      '~/code/Larch/lib/search/empty_state.dart',
      true,
    ),
    (10, 'Grep', ToolKind.search, 'recent searches', false),
    (
      11,
      'Edit',
      ToolKind.edit,
      '~/code/Larch/lib/search/empty_state.dart',
      true,
    ),
    (12, 'Bash', ToolKind.run, 'Run the search tests', false),
    (
      13,
      'Read',
      ToolKind.read,
      '~/code/Larch/lib/search/search_history.dart',
      true,
    ),
  ])
    ToolCall(
      id: 'search-$n',
      at: DateTime(2026, 11, 6, 14, 30, n),
      name: name,
      kind: kind,
      asCalled: name,
      summary: summary,
      files: file ? [summary] : null,
      callId: 'toolu-$n',
    ),
  ToolCall(
    id: 'search-14',
    at: DateTime(2026, 11, 6, 14, 30, 40),
    name: 'Bash',
    kind: ToolKind.run,
    summary: 'Capture B with no search history',
    callId: 'toolu-capture',
    running: true,
  ),
];

/// Search's thread as the page draws it, then your next ask, its capture of
/// B, which ended, and its Read of empty_state.dart, which runs on.
final readingThread = [
  ...ChatState.searchThread,
  YourMessage(
    id: 'search-8',
    at: DateTime(2026, 11, 6, 14, 30),
    text: 'Capture B with no search history too.',
  ),
  ToolCall(
    id: 'search-9',
    at: DateTime(2026, 11, 6, 14, 30, 20),
    name: 'Bash',
    kind: ToolKind.run,
    summary: 'Capture B with no search history',
    callId: 'toolu-capture',
  ),
  ToolCall(
    id: 'search-10',
    at: DateTime(2026, 11, 6, 14, 30, 40),
    name: 'Read',
    kind: ToolKind.read,
    summary: '~/code/Larch/lib/search/empty_state.dart',
    files: ['~/code/Larch/lib/search/empty_state.dart'],
    callId: 'toolu-read',
    running: true,
  ),
];

/// The chats, Search's agent at work on that Read since 14:30:40.
final readingChats = [
  for (final chat in ChatState.chats)
    if (chat.id == ChatState.search.id)
      chat.copyWith(
        state: AgentState.working,
        since: DateTime(2026, 11, 6, 14, 30),
        running: true,
        command: '~/code/Larch/lib/search/empty_state.dart',
        commandSince: DateTime(2026, 11, 6, 14, 30, 40),
      )
    else
      chat,
];

/// Search's thread as the page draws it, then your next ask and its capture
/// of B, which ended.
final writingThread = [
  ...ChatState.searchThread,
  YourMessage(
    id: 'search-8',
    at: DateTime(2026, 11, 6, 14, 30),
    text: 'Capture B with no search history too.',
  ),
  ToolCall(
    id: 'search-9',
    at: DateTime(2026, 11, 6, 14, 30, 20),
    name: 'Bash',
    kind: ToolKind.run,
    summary: 'Capture B with no search history',
    callId: 'toolu-capture',
  ),
];

/// The chats, Search's agent writing notes in its scratchpad since 14:30:40
/// as hc says it, Writing and the notes' whole path.
final writingChats = [
  for (final chat in ChatState.chats)
    if (chat.id == ChatState.search.id)
      chat.copyWith(
        state: AgentState.working,
        status: 'Writing ${FileState.scratchpad}/empty_state_notes.md',
        since: DateTime(2026, 11, 6, 14, 30, 40),
      )
    else
      chat,
];

/// Clicks the line of what the agent does now, which opens the run over it,
/// and waits out the motion: the agent's avatar never comes to rest.
Future<void> openTheRun(WidgetTester tester) async {
  await tester.tap(find.byType(LiveLine));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Rests the pointer on [text] on the line of what the agent does now, and
/// waits out its tip's coming in.
Future<void> pointAt(WidgetTester tester, String text) async {
  final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(pointer.removePointer);
  await pointer.addPointer(location: Offset.zero);
  await pointer.moveTo(
    tester.getCenter(
      find.descendant(of: find.byType(LiveLine), matching: find.text(text)),
    ),
  );
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets(
    'Given Search\'s agent reading empty_state.dart, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(tester, chats: readingChats, thread: readingThread);

      final size = await captureWindow(tester, 'live-file.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s agent reading empty_state.dart, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(tester, chats: readingChats, thread: readingThread);

      final size = await captureWindow(tester, 'live-file.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s agent reading empty_state.dart, the pointer on its name on the line of what it does now, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(tester, chats: readingChats, thread: readingThread);
      await pointAt(tester, 'empty_state.dart');

      final size = await captureWindow(tester, 'live-file-tip.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's agent writing notes in its scratchpad, as hc says it with their whole path, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(tester, chats: writingChats, thread: writingThread);

      final size = await captureWindow(tester, 'live-hc-file.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's agent writing notes in its scratchpad, as hc says it with their whole path, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(tester, chats: writingChats, thread: writingThread);

      final size = await captureWindow(tester, 'live-hc-file.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's agent writing notes in its scratchpad, as hc says it with their whole path, the pointer on their name on the line of what it does now, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(tester, chats: writingChats, thread: writingThread);
      await pointAt(tester, 'empty_state_notes.md');

      final size = await captureWindow(tester, 'live-hc-file-tip.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s agent running a call after five, its run opened from the line of what it does now, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(tester, chats: chats, thread: longThread);
      await openTheRun(tester);

      final size = await captureWindow(tester, 'live-run-open.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s agent running a call after five, its run opened from the line of what it does now, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(tester, chats: chats, thread: longThread);
      await openTheRun(tester);

      final size = await captureWindow(tester, 'live-run-open.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's agent running a call after five, its run opened from the line of what it does now, the pointer resting on its Edit's pencil, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(tester, chats: chats, thread: longThread);
      await openTheRun(tester);
      await pointAtIconOf(tester, 'empty_state.dart');

      final size = await captureWindow(tester, 'live-run-tip.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s agent running a call after five, its run folded into the line of what it does now, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(tester, chats: chats, thread: longThread);

      final size = await captureWindow(tester, 'live-run-folded.light');

      expect(size, desktopDrawing);
    },
  );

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
