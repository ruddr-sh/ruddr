import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../shell/from_agents_captures_test.dart' show openOnDesktop;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/system.dart';

// What the live line says through a pause's steps and a compaction, which no
// page draws (S50, L33): captured for the gate alone.

/// The chats, Search's agent at 212k of its window and as [search] makes it.
List<Chat> chatsWith(Chat Function(Chat) search) => [
  for (final chat in ChatState.chats)
    if (chat.id == ChatState.search.id)
      search(
        chat.copyWith(
          context: const AgentContext(tokens: 212000, window: 600000),
        ),
      )
    else
      chat,
];

/// Search's agent pausing while its turn runs, since 14:30.
final endingItsTurn = chatsWith(
  (search) => search.copyWith(
    state: AgentState.working,
    since: DateTime(2026, 11, 6, 14, 30),
    pausing: true,
  ),
);

/// Search's agent pausing, compacting first since 14:30:40.
final compactingToPause = chatsWith(
  (search) => search.copyWith(
    state: AgentState.working,
    since: DateTime(2026, 11, 6, 14, 30),
    pausing: true,
    compactingSince: DateTime(2026, 11, 6, 14, 30, 40),
  ),
);

/// Search's agent pausing at rest, its terminal on its way out, since 14:30.
final pausing = chatsWith(
  (search) => search.copyWith(
    state: AgentState.idle,
    since: DateTime(2026, 11, 6, 14, 30),
    pausing: true,
  ),
);

/// Search's agent compacting for you since 14:30:40.
final compacting = chatsWith(
  (search) => search.copyWith(
    state: AgentState.working,
    since: DateTime(2026, 11, 6, 14, 30),
    compactingSince: DateTime(2026, 11, 6, 14, 30, 40),
  ),
);

void main() {
  testWidgets(
    'Given Search\'s agent ending its turn as it pauses, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(
        tester,
        chats: endingItsTurn,
        thread: ChatState.searchThread,
      );

      final size = await captureWindow(tester, 'live-ending-its-turn.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s agent ending its turn as it pauses, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(
        tester,
        chats: endingItsTurn,
        thread: ChatState.searchThread,
      );

      final size = await captureWindow(tester, 'live-ending-its-turn.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s agent compacting as it pauses, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(
        tester,
        chats: compactingToPause,
        thread: ChatState.searchThread,
      );

      final size = await captureWindow(
        tester,
        'live-compacting-to-pause.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s agent compacting as it pauses, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(
        tester,
        chats: compactingToPause,
        thread: ChatState.searchThread,
      );

      final size = await captureWindow(tester, 'live-compacting-to-pause.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given Search\'s agent at rest as it pauses, in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await openOnDesktop(tester, chats: pausing, thread: ChatState.searchThread);

    final size = await captureWindow(tester, 'live-pausing.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search\'s agent at rest as it pauses, in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await openOnDesktop(tester, chats: pausing, thread: ChatState.searchThread);

    final size = await captureWindow(tester, 'live-pausing.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search\'s agent compacting for you, in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await openOnDesktop(
      tester,
      chats: compacting,
      thread: ChatState.searchThread,
    );

    final size = await captureWindow(tester, 'live-compacting.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search\'s agent compacting for you, in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await openOnDesktop(
      tester,
      chats: compacting,
      thread: ChatState.searchThread,
    );

    final size = await captureWindow(tester, 'live-compacting.dark');

    expect(size, desktopDrawing);
  });
}
