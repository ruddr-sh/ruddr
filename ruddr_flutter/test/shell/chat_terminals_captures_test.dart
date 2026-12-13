import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';

import '../support/captures.dart';
import '../support/chat_terminals.dart';
import '../support/fixtures.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart';

// Captures of a chat's own terminals (A257; design page 38 v10), for the
// coordinator to hold to the drawings: section 5's D open on the desktop
// at 1280 × 800, and section 7's C and Open on the phone, each in the
// light and the dark theme.

/// What flutter run's terminal shows, as the page's `frun` draws it.
const _flutterRun = [
  '\x1b[32myou@desk\x1b[0m:\x1b[36m~/code/larch\x1b[0m\$ flutter run -d windows',
  'Launching lib/main.dart on Windows in debug mode...',
  'Building Windows application... 21.4s',
  '\x1b[32m✓\x1b[0m Built build\\windows\\x64\\runner\\Debug\\larch.exe',
  'Syncing files to device Windows... 96ms',
  '',
  'Flutter run key commands.',
  '\x1b[36mr\x1b[0m Hot reload.',
  '\x1b[36mR\x1b[0m Hot restart.',
  '\x1b[36mh\x1b[0m List all available interactive commands.',
  '\x1b[36mq\x1b[0m Quit (terminate the application on the device).',
  '',
  'Performing hot reload... 412ms',
  'Reloaded 3 of 1,204 libraries in 412ms.',
];

/// Search with flutter run, showing it, and bash, which printed while
/// hidden.
FakeBackend _search() => FakeBackend(chats: ChatState.chats)
  ..addChatTerminal(
    ChatTerminal(
      address: 't-run',
      chat: ChatState.search.id,
      name: 'flutter run',
      startedAt: DateTime(2026, 12, 7, 13, 58),
    ),
  )
  ..addChatTerminal(
    ChatTerminal(
      address: 't-bash',
      chat: ChatState.search.id,
      name: 'bash',
      startedAt: DateTime(2026, 12, 7, 14, 2),
      unseen: true,
    ),
  )
  ..yourScreens['t-run'] = _flutterRun.join('\n');

void main() {
  testWidgets(
    'Given Search with flutter run and bash, bash printed while hidden, and the light theme, '
    'when you click Terminals and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnTerminals(tester, _search(), chat: ChatState.search.id);
      await openTerminals(tester);

      final size = await captureWindow(tester, 'terminals-door-open');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search with flutter run and bash, bash printed while hidden, and the dark theme, '
    'when you click Terminals and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnTerminals(tester, _search(), chat: ChatState.search.id);
      await openTerminals(tester);

      final size = await captureWindow(tester, 'terminals-door-open.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search with flutter run and bash, bash printed while hidden, on the phone, and the light theme, '
    'when Search shows and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startPhoneOnTerminals(tester, _search(), chat: ChatState.search.id);

      final size = await captureWindow(tester, 'terminals-phone-door');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Search with flutter run and bash, bash printed while hidden, on the phone, and the dark theme, '
    'when Search shows and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startPhoneOnTerminals(tester, _search(), chat: ChatState.search.id);

      final size = await captureWindow(tester, 'terminals-phone-door.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Search with flutter run and bash, bash printed while hidden, on the phone, and the light theme, '
    'when you tap Terminals and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startPhoneOnTerminals(tester, _search(), chat: ChatState.search.id);
      await openTerminals(tester);

      final size = await captureWindow(tester, 'terminals-phone-open');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Search with flutter run and bash, bash printed while hidden, on the phone, and the dark theme, '
    'when you tap Terminals and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startPhoneOnTerminals(tester, _search(), chat: ChatState.search.id);
      await openTerminals(tester);

      final size = await captureWindow(tester, 'terminals-phone-open.dark');

      expect(size, phoneDrawing);
    },
  );
}
