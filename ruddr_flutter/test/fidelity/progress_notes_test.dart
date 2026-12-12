import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../shell/from_agents_captures_test.dart' show openOnDesktop;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// The chats, Search's agent Codex, at rest.
final chats = <Chat>[
  for (final chat in ChatState.chats)
    if (chat.id == ChatState.search.id)
      Chat(
        id: chat.id,
        name: chat.name,
        project: chat.project,
        projectId: chat.projectId,
        palette: chat.palette,
        folder: chat.folder,
        latest: chat.latest,
        latestAt: chat.latestAt,
        seed: chat.seed,
        kind: AgentKind.codex,
      )
    else
      chat,
];

/// Search's thread as the page draws it, then your next ask and Codex's
/// turn for it, as L220's probe ran one: a progress note before each step,
/// its MCP call, its patch's file, its command, then its reply (L220;
/// other-agents.md, part 3).
final thread = [
  ...ChatState.searchThread,
  YourMessage(
    id: 'search-8',
    at: DateTime(2026, 11, 6, 14, 30),
    text: 'Note the empty state, then count the files.',
  ),
  AgentMessage(
    id: 'search-9',
    at: DateTime(2026, 11, 6, 14, 30, 2),
    text: 'I’ll call the probe server’s echo tool with `hello`.',
    progress: true,
  ),
  ToolCall(
    id: 'search-10',
    at: DateTime(2026, 11, 6, 14, 30, 4),
    name: 'probe · echo',
    summary: 'hello',
  ),
  AgentMessage(
    id: 'search-11',
    at: DateTime(2026, 11, 6, 14, 30, 6),
    text: 'I’ll apply a patch to create `notes.txt`.',
    progress: true,
  ),
  ToolCall(
    id: 'search-12',
    at: DateTime(2026, 11, 6, 14, 30, 8),
    name: 'Edit',
    summary: '~/code/Larch/notes.txt',
    files: ['~/code/Larch/notes.txt'],
  ),
  AgentMessage(
    id: 'search-13',
    at: DateTime(2026, 11, 6, 14, 30, 10),
    text: 'I’ll run `ls` in the workspace folder.',
    progress: true,
  ),
  ToolCall(
    id: 'search-14',
    at: DateTime(2026, 11, 6, 14, 30, 12),
    name: 'command',
    summary: 'ls',
    summaryCode: true,
  ),
  AgentMessage(
    id: 'search-15',
    at: DateTime(2026, 11, 6, 14, 30, 14),
    text: 'The folder holds **1 file**.',
    messageId: 'search-15',
  ),
];

/// Opens Codex's run to all its lines, as a click on its last line does,
/// and waits out what it moves.
Future<void> openTheRun(WidgetTester tester) async {
  await tester.tap(
    find.descendant(of: find.byType(ThreadView), matching: find.text('ls')),
  );
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets(
    'Given Codex\'s turn with its progress notes in Search, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(tester, chats: chats, thread: thread);

      final size = await captureWindow(tester, 'codex-run.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Codex\'s turn with its progress notes in Search, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(tester, chats: chats, thread: thread);

      final size = await captureWindow(tester, 'codex-run.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Codex\'s turn with its progress notes in Search, its run opened, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(tester, chats: chats, thread: thread);
      await openTheRun(tester);

      final size = await captureWindow(tester, 'codex-run-open.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Codex\'s turn with its progress notes in Search, its run opened, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(tester, chats: chats, thread: thread);
      await openTheRun(tester);

      final size = await captureWindow(tester, 'codex-run-open.dark');

      expect(size, desktopDrawing);
    },
  );
}
