import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../phone/next_agent_alone_test.dart' show openDesignPagesThere;
import '../shell/agent_card_test.dart' show openCard, pick;
import '../shell/next_agent_alone_test.dart' show noDefaultsOn;
import '../shell/next_agent_test.dart' show openDesignPages, takeOverWith;
import '../support/captures.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart';

// The card of a chat Codex takes over, never used here (A526), on the
// desktop and the phone: a model picked alone, and a pick the server
// refused, which the card's foot says.

/// Design pages at rest on Claude running Opus · high, on a server that
/// knows no default of any agent.
FakeBackend claudeRunning() => noDefaultsOn(
  AgentKind.claude,
  version: '2.1.356',
  runsOn: const RunsOn('Opus', 'high'),
);

void main() {
  testWidgets(
    "Given Design pages on the desktop in the light theme, on Claude, its card open, on a server that knows no default of Codex's, "
    'when Codex and then sol are picked on its card and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      final backend = claudeRunning();
      await openDesignPages(tester, backend);
      await openCard(tester);

      await takeOverWith(tester, 'Codex');
      await pick(tester, 'sol');
      final size = await captureWindow(tester, 'next-agent-model.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages on the desktop in the light theme, on Claude, its card open, on a server that knows no default of Codex's, "
    'when Codex and then sol, which the server refuses, are picked on its card and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      final backend = claudeRunning();
      await openDesignPages(tester, backend);
      await openCard(tester);

      await takeOverWith(tester, 'Codex');
      backend.agentPickRefusals.add("sol isn't one of codex's models: luna");
      await pick(tester, 'sol');
      tester.takeException();
      final size = await captureWindow(tester, 'next-agent-refused.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages on the desktop in the dark theme, on Claude, its card open, on a server that knows no default of Codex's, "
    'when Codex and then sol are picked on its card and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      final backend = claudeRunning();
      await openDesignPages(tester, backend);
      await openCard(tester);

      await takeOverWith(tester, 'Codex');
      await pick(tester, 'sol');
      final size = await captureWindow(tester, 'next-agent-model.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages on the desktop in the dark theme, on Claude, its card open, on a server that knows no default of Codex's, "
    'when Codex and then sol, which the server refuses, are picked on its card and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      final backend = claudeRunning();
      await openDesignPages(tester, backend);
      await openCard(tester);

      await takeOverWith(tester, 'Codex');
      backend.agentPickRefusals.add("sol isn't one of codex's models: luna");
      await pick(tester, 'sol');
      tester.takeException();
      final size = await captureWindow(tester, 'next-agent-refused.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages on the phone in the light theme, on Claude, its card open, on a server that knows no default of Codex's, "
    'when Codex and then sol are picked on its card and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = claudeRunning();
      await openDesignPagesThere(tester, backend);
      await openCard(tester);

      await takeOverWith(tester, 'Codex');
      await pick(tester, 'sol');
      final size = await captureWindow(tester, 'next-agent-model-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Design pages on the phone in the light theme, on Claude, its card open, on a server that knows no default of Codex's, "
    'when Codex and then sol, which the server refuses, are picked on its card and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = claudeRunning();
      await openDesignPagesThere(tester, backend);
      await openCard(tester);

      await takeOverWith(tester, 'Codex');
      backend.agentPickRefusals.add("sol isn't one of codex's models: luna");
      await pick(tester, 'sol');
      tester.takeException();
      final size = await captureWindow(
        tester,
        'next-agent-refused-phone.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Design pages on the phone in the dark theme, on Claude, its card open, on a server that knows no default of Codex's, "
    'when Codex and then sol are picked on its card and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = claudeRunning();
      await openDesignPagesThere(tester, backend);
      await openCard(tester);

      await takeOverWith(tester, 'Codex');
      await pick(tester, 'sol');
      final size = await captureWindow(tester, 'next-agent-model-phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Design pages on the phone in the dark theme, on Claude, its card open, on a server that knows no default of Codex's, "
    'when Codex and then sol, which the server refuses, are picked on its card and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = claudeRunning();
      await openDesignPagesThere(tester, backend);
      await openCard(tester);

      await takeOverWith(tester, 'Codex');
      backend.agentPickRefusals.add("sol isn't one of codex's models: luna");
      await pick(tester, 'sol');
      tester.takeException();
      final size = await captureWindow(tester, 'next-agent-refused-phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
