import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../support/captures.dart';
import '../support/chat_on.dart';
import '../support/pages.dart' show goThrough;
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart' show setSystemBrightness;

// Captures of a chat's Code door with the ring of its pull request, with what the
// chat is on under it, and with Code open (A801; design page 161, *D · On the Code
// door*, its three states), in a window whose chat is as wide as the page's, and of
// the phone's head, light and dark, for the coordinator.

/// A full-HD window at the app's zoom.
const _window = Size(1745, 860);

/// Chart depths in [brightness], [does] done to it, captured as [name].
Future<Size> _capture(
  WidgetTester tester,
  String name, {
  required Brightness brightness,
  Size window = _window,
  Future<void> Function()? does,
}) async {
  setSystemBrightness(tester, brightness);
  // The app that stood before it goes, and its list with it.
  await tester.pumpWidget(const SizedBox());
  await startOnChat(tester, ChartDepths.backend(), window: window);
  await does?.call();
  return captureWindow(tester, 'chat-on.$name.${brightness.name}');
}

/// The page's three states in [brightness].
Future<List<Size>> _three(WidgetTester tester, Brightness brightness) async => [
  await _capture(tester, 'door', brightness: brightness),
  await _capture(
    tester,
    'rest',
    brightness: brightness,
    does: () => restOnCode(tester),
  ),
  await _capture(
    tester,
    'code',
    brightness: brightness,
    does: () => goThrough(tester, PanelKind.code),
  ),
];

void main() {
  testWidgets(
    'Given Chart depths on two pull requests and an issue, in the light theme, '
    'when each of its three states is captured, '
    "then each capture is the window's size.",
    (tester) async {
      expect(await _three(tester, Brightness.light), everyElement(_window));
    },
  );

  testWidgets(
    'Given Chart depths on two pull requests and an issue, in the dark theme, '
    'when each of its three states is captured, '
    "then each capture is the window's size.",
    (tester) async {
      expect(await _three(tester, Brightness.dark), everyElement(_window));
    },
  );

  testWidgets(
    'Given Chart depths on two pull requests and an issue, on the phone in the light theme, '
    'when it is captured, '
    "then the capture is the screen's size.",
    (tester) async {
      final size = await _capture(
        tester,
        'phone',
        brightness: Brightness.light,
        window: phoneDrawing,
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Chart depths on two pull requests and an issue, on the phone in the dark theme, '
    'when it is captured, '
    "then the capture is the screen's size.",
    (tester) async {
      final size = await _capture(
        tester,
        'phone',
        brightness: Brightness.dark,
        window: phoneDrawing,
      );

      expect(size, phoneDrawing);
    },
  );
}
