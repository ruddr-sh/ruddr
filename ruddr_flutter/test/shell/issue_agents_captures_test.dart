import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;

import '../support/captures.dart';
import '../support/issue_agents.dart';
import '../support/issues.dart';
import '../support/phone_issues.dart';
import '../support/system.dart' show setSystemBrightness;

// Captures of a project's Issues with your agents on some (A795; design page 157): its
// five states, the list as wide as the page draws it, and the phone's with the section
// open and the filter on, light and dark, for the coordinator.

/// A window whose Issues' list stands about as wide as the page's, 1180 points at the
/// app's zoom, beside the rail.
const _window = Size(1597, 760);

/// Community of [backend] in [brightness], [does] done to it, captured as [name].
Future<Size> _capture(
  WidgetTester tester,
  String name, {
  required Brightness brightness,
  FakeBackend? backend,
  Size window = _window,
  Future<void> Function()? does,
}) async {
  setSystemBrightness(tester, brightness);
  // The app that stood before it goes, its list with it.
  await tester.pumpWidget(const SizedBox());
  await startOnIssues(tester, backend ?? AgentIssues.backend(), window: window);
  await showIssueTab(tester, IssueTab.community);
  await does?.call();
  return captureWindow(tester, 'issue-agents.$name.${brightness.name}');
}

/// The page's five states in [brightness]: from a server that doesn't say who is on
/// each, with your agents, folded, with a pull request, and finding.
Future<List<Size>> _five(WidgetTester tester, Brightness brightness) async => [
  await _capture(
    tester,
    'older',
    brightness: brightness,
    backend: HarborIssues.backend(),
  ),
  await _capture(tester, 'with', brightness: brightness),
  await _capture(
    tester,
    'folded',
    brightness: brightness,
    does: () => clickAgents(tester),
  ),
  await _capture(
    tester,
    'pulls',
    brightness: brightness,
    does: () => clickPullFilter(tester),
  ),
  await _capture(
    tester,
    'finding',
    brightness: brightness,
    does: () => findInIssues(tester, 'nielsen stream'),
  ),
];

/// The phone's list in [brightness], then with the filter on.
Future<List<Size>> _phone(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startOnIssuesPhone(tester, AgentIssues.backend(), size: phoneScreen);
  await showIssueTab(tester, IssueTab.community);
  final open = await captureWindow(
    tester,
    'issue-agents.phone.${brightness.name}',
  );
  await clickPullFilter(tester);
  return [
    open,
    await captureWindow(tester, 'issue-agents.phone.pulls.${brightness.name}'),
  ];
}

/// The list in a window as narrow as [_narrow] in [brightness], where the agent's
/// name goes and Find is at its least.
Future<Size> _captureNarrow(WidgetTester tester, Brightness brightness) =>
    _capture(tester, 'narrow', brightness: brightness, window: _narrow);

const _narrow = Size(1100, 760);

void main() {
  testWidgets('Given Issues with your agents on some, in the light theme, '
      'when it is captured in a window 1100 points wide, '
      "then the capture is the window's size.", (tester) async {
    expect(await _captureNarrow(tester, Brightness.light), _narrow);
  });

  testWidgets('Given Issues with your agents on some, in the dark theme, '
      'when it is captured in a window 1100 points wide, '
      "then the capture is the window's size.", (tester) async {
    expect(await _captureNarrow(tester, Brightness.dark), _narrow);
  });

  testWidgets('Given Issues with your agents on some, in the light theme, '
      'when each of its five states is captured, '
      "then each capture is the window's size.", (tester) async {
    expect(await _five(tester, Brightness.light), everyElement(_window));
  });

  testWidgets('Given Issues with your agents on some, in the dark theme, '
      'when each of its five states is captured, '
      "then each capture is the window's size.", (tester) async {
    expect(await _five(tester, Brightness.dark), everyElement(_window));
  });

  testWidgets(
    'Given Issues with your agents on some, on the phone in the light theme, '
    'when it is captured, then with the filter on, '
    "then each capture is the screen's size.",
    (tester) async {
      expect(await _phone(tester, Brightness.light), everyElement(phoneScreen));
    },
  );

  testWidgets(
    'Given Issues with your agents on some, on the phone in the dark theme, '
    'when it is captured, then with the filter on, '
    "then each capture is the screen's size.",
    (tester) async {
      expect(await _phone(tester, Brightness.dark), everyElement(phoneScreen));
    },
  );
}
