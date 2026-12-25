import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/shell/chat_menu.dart' show ChatMenuButton;
import 'package:ruddr_flutter/src/shell/chat_terminals.dart'
    show StartingTerminalFace;
import 'package:ruddr_flutter/src/shell/context_donut.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/chat_terminals.dart';
import '../support/fixtures.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'compaction_test.dart' show compactNow, inPopover, openDonut;
import 'live_line_test.dart' show lineStop, onLine;

// Captures of what a press shows while the server is asked (A519), for the
// coordinator: Stopping… in the live line; the donut and its card once
// Compact now waits for its agent's next rest; and the terminals' panel, and
// the phone's sheet, on the face as one starts.

/// Search at work at 142k of its 600k window.
final _search =
    CompactionState.searchAtRest(
      tokens: 142000,
      window: 600000,
      ended: DateTime(2026, 11, 6, 15, 20),
      warmUntil: DateTime(2026, 11, 6, 16, 20),
      autoCompact: true,
    ).copyWith(
      state: AgentState.working,
      word: 'working',
      status: 'Reading the schema',
      turnSince: DateTime(2026, 11, 6, 15, 20, 30),
    );

/// Opens Search at work in a window as a drawing's, in [brightness], the
/// server holding what you do to a chat.
Future<void> _openSearch(WidgetTester tester, Brightness brightness) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  final backend = FakeBackend(
    chats: CompactionState.withChat(_search),
    threads: {_search.id: TeamState.searchThread},
  );
  holdChatActs(backend);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(CompactionState.drawnAt),
  );
  await showChat(tester, _search.id);
}

/// Clicks Stop on Search's live line, and lets what it moves end.
Future<void> _stop(WidgetTester tester) async {
  await tester.tap(lineStop);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Clicks Compact now in Search's donut's card, which closes, and lets what
/// it moves end.
Future<void> _compact(WidgetTester tester) async {
  await openDonut(tester);
  await tester.tap(compactNow);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Search with a terminal of yours, dev server, the server holding what you
/// do to a chat.
FakeBackend _withTerminal(WidgetTester tester) {
  final backend = FakeBackend(chats: ChatState.chats)
    ..addChatTerminal(
      ChatTerminal(
        address: 't-dev',
        chat: ChatState.search.id,
        name: 'dev server',
        startedAt: DateTime(2026, 12, 7, 14, 2),
      ),
    );
  holdChatActs(backend);
  return backend;
}

/// Presses New terminal in Search in [brightness], and lets its panel open.
Future<void> _startTerminal(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startOnTerminals(
    tester,
    _withTerminal(tester),
    chat: ChatState.search.id,
  );
  await pressKey(tester, LogicalKeyboardKey.backquote, ctrl: true, shift: true);
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  testWidgets('Given Search at work, in the light theme, '
      'when Stop is clicked and the window is captured, '
      'then the capture holds Stopping….', (tester) async {
    await _openSearch(tester, Brightness.light);

    await _stop(tester);
    await captureWindow(tester, 'press-stopping.light');

    expect(onLine('Stopping…'), findsOneWidget);
  });

  testWidgets('Given Search at work, in the dark theme, '
      'when Stop is clicked and the window is captured, '
      'then the capture holds Stopping….', (tester) async {
    await _openSearch(tester, Brightness.dark);

    await _stop(tester);
    await captureWindow(tester, 'press-stopping.dark');

    expect(onLine('Stopping…'), findsOneWidget);
  });

  testWidgets('Given Search at work, in the light theme, '
      'when Compact now is clicked and the window is captured, '
      "then the capture holds the donut with no ring.", (tester) async {
    await _openSearch(tester, Brightness.light);

    await _compact(tester);
    await captureWindow(tester, 'press-compact-waits.light');

    expect(find.byType(Donut), findsNothing);
  });

  testWidgets('Given Search at work, in the dark theme, '
      'when Compact now is clicked and the window is captured, '
      "then the capture holds the donut with no ring.", (tester) async {
    await _openSearch(tester, Brightness.dark);

    await _compact(tester);
    await captureWindow(tester, 'press-compact-waits.dark');

    expect(find.byType(Donut), findsNothing);
  });

  testWidgets('Given Search at work, in the light theme, '
      'when Compact now is clicked, its donut opened again and the window captured, '
      'then the capture holds Compacts at its next rest.', (tester) async {
    await _openSearch(tester, Brightness.light);
    await _compact(tester);

    await openDonut(tester);
    await captureWindow(tester, 'press-compact-card.light');

    expect(inPopover('Compacts at its next rest'), findsOneWidget);
  });

  testWidgets('Given Search at work, in the dark theme, '
      'when Compact now is clicked, its donut opened again and the window captured, '
      'then the capture holds Compacts at its next rest.', (tester) async {
    await _openSearch(tester, Brightness.dark);
    await _compact(tester);

    await openDonut(tester);
    await captureWindow(tester, 'press-compact-card.dark');

    expect(inPopover('Compacts at its next rest'), findsOneWidget);
  });

  testWidgets(
    'Given Search with a terminal of yours, dev server, in the light theme, '
    'when New terminal is pressed and the window is captured, '
    "then the capture holds the face in the terminals' panel.",
    (tester) async {
      await _startTerminal(tester, Brightness.light);

      await captureWindow(tester, 'press-terminal.light');

      expect(find.byType(StartingTerminalFace), findsOneWidget);
    },
  );

  testWidgets(
    'Given Search with a terminal of yours, dev server, in the dark theme, '
    'when New terminal is pressed and the window is captured, '
    "then the capture holds the face in the terminals' panel.",
    (tester) async {
      await _startTerminal(tester, Brightness.dark);

      await captureWindow(tester, 'press-terminal.dark');

      expect(find.byType(StartingTerminalFace), findsOneWidget);
    },
  );

  testWidgets(
    'Given Search with a terminal of yours, dev server, on the phone, in the light theme, '
    'when New terminal is picked in its menu and the screen is captured, '
    "then the capture holds the face in the terminals' sheet.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startPhoneOnTerminals(
        tester,
        _withTerminal(tester),
        chat: ChatState.search.id,
      );

      await tester.tap(find.byType(ChatMenuButton));
      await settle(tester);
      await tester.tap(menuItem('New terminal'));
      await tester.pump();
      await tester.pump(motionLimit);
      await captureWindow(tester, 'press-terminal-phone.light');

      expect(
        find.descendant(
          of: terminalsSheet,
          matching: find.byType(StartingTerminalFace),
        ),
        findsOneWidget,
      );
    },
  );
}
