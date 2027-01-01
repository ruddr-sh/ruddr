import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;

import '../support/app.dart' show FakeFrame;
import '../support/captures.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/pull_asks.dart' show openPullFromRow;
import '../support/pull_closes.dart';
import '../support/pull_requests.dart';
import '../support/system.dart' show setSystemBrightness;

// Captures of a review's bar that names the issues it closes (A770), for the
// coordinator: with one and with two, in a panel as it's drawn and 400 points wide, the
// issue open in the review's place, and the phone's review and issue; its pull request
// open on GitHub, where you can close it.

const _standing = PullStanding(
  state: PullState.open,
  may: {PullAct.draft, PullAct.close},
  login: 'you-there',
);

final _one = [HarborPulls.issues[4007]!];
final _two = [HarborPulls.issues[4007]!, HarborPulls.issues[3410]!];

/// harbor's PR #5602's review, closing [closes], beside the PRs in [brightness], its
/// panel [panel] points wide, captured as [name]; when it [opens], #4007 from its badge
/// too, as `[name].issue`. The captures' sizes.
Future<List<Size>> _capture(
  WidgetTester tester,
  String name, {
  required List<PullRequestIssue> closes,
  required Brightness brightness,
  double? panel,
  bool opens = false,
}) async {
  setSystemBrightness(tester, brightness);
  await startOnHarbor(
    tester,
    closingBackend(
      closes: closes,
      standing: _standing,
      says: 'Fixes ${closes.map((each) => '#${each.number}').join(' and ')}.',
    ),
    window: _window,
    frame: FakeFrame(sideWidths: SideWidths(panel: panel)),
  );
  await openPullFromRow(tester, 5602);
  final sizes = [
    await captureWindow(tester, 'pull-closes.$name.${brightness.name}'),
  ];
  if (!opens) return sizes;
  await clickBarBadge(tester, 4007);
  return [
    ...sizes,
    await captureWindow(tester, 'pull-closes.$name.issue.${brightness.name}'),
  ];
}

/// The review on the phone, then the issue from its head.
Future<List<Size>> _capturePhone(
  WidgetTester tester, {
  required Brightness brightness,
}) async {
  setSystemBrightness(tester, brightness);
  await startOnHarborPhone(
    tester,
    closingBackend(closes: _one, standing: _standing),
  );
  await openPullFromRow(tester, 5602);
  final review = await captureWindow(
    tester,
    'pull-closes.phone.${brightness.name}',
  );
  await clickBarBadge(tester, 4007);
  return [
    review,
    await captureWindow(tester, 'pull-closes.phone.issue.${brightness.name}'),
  ];
}

/// The review that closes five issues on the phone, then its sheet of those its head
/// has no room for.
Future<List<Size>> _captureMany(
  WidgetTester tester, {
  required Brightness brightness,
}) async {
  setSystemBrightness(tester, brightness);
  await startOnHarborPhone(
    tester,
    closingBackend(
      closes: fiveIssues,
      says: 'Reads the tide once.',
      standing: _standing,
    ),
  );
  await openPullFromRow(tester, 5602);
  final review = await captureWindow(
    tester,
    'pull-closes.phone.many.${brightness.name}',
  );
  await tapMoreIssues(tester);
  return [
    review,
    await captureWindow(
      tester,
      'pull-closes.phone.many.sheet.${brightness.name}',
    ),
  ];
}

/// A window that holds a desktop drawing's 1280 by 800 at the app's zoom.
const _window = Size(1408, 880);

void main() {
  testWidgets('Given a review that closes one issue, in the light theme, '
      'when it stands beside the PRs, then its first issue opens from its bar, each captured, '
      "then each capture is the window's size.", (tester) async {
    final sizes = await _capture(
      tester,
      'one',
      closes: _one,
      brightness: Brightness.light,
      opens: true,
    );

    expect(sizes, everyElement(_window));
  });

  testWidgets('Given a review that closes two issues, in the light theme, '
      'when it stands beside the PRs and is captured, '
      "then each capture is the window's size.", (tester) async {
    final sizes = await _capture(
      tester,
      'two',
      closes: _two,
      brightness: Brightness.light,
    );

    expect(sizes, everyElement(_window));
  });

  testWidgets('Given a review that closes one issue, in the light theme, '
      'when it stands in a panel 400 points wide and is captured, '
      "then each capture is the window's size.", (tester) async {
    final sizes = await _capture(
      tester,
      'one.400',
      closes: _one,
      brightness: Brightness.light,
      panel: 400,
    );

    expect(sizes, everyElement(_window));
  });

  testWidgets('Given a review that closes two issues, in the light theme, '
      'when it stands in a panel 400 points wide and is captured, '
      "then each capture is the window's size.", (tester) async {
    final sizes = await _capture(
      tester,
      'two.400',
      closes: _two,
      brightness: Brightness.light,
      panel: 400,
    );

    expect(sizes, everyElement(_window));
  });

  testWidgets(
    'Given a review that closes one issue, on the phone in the light theme, '
    'when it opens, then the issue from its head, each captured, '
    "then each capture is the screen's size.",
    (tester) async {
      final sizes = await _capturePhone(tester, brightness: Brightness.light);

      expect(sizes, everyElement(phoneDrawing));
    },
  );

  testWidgets('Given a review that closes one issue, in the dark theme, '
      'when it stands beside the PRs, then its first issue opens from its bar, each captured, '
      "then each capture is the window's size.", (tester) async {
    final sizes = await _capture(
      tester,
      'one',
      closes: _one,
      brightness: Brightness.dark,
      opens: true,
    );

    expect(sizes, everyElement(_window));
  });

  testWidgets('Given a review that closes two issues, in the dark theme, '
      'when it stands beside the PRs and is captured, '
      "then each capture is the window's size.", (tester) async {
    final sizes = await _capture(
      tester,
      'two',
      closes: _two,
      brightness: Brightness.dark,
    );

    expect(sizes, everyElement(_window));
  });

  testWidgets('Given a review that closes one issue, in the dark theme, '
      'when it stands in a panel 400 points wide and is captured, '
      "then each capture is the window's size.", (tester) async {
    final sizes = await _capture(
      tester,
      'one.400',
      closes: _one,
      brightness: Brightness.dark,
      panel: 400,
    );

    expect(sizes, everyElement(_window));
  });

  testWidgets('Given a review that closes two issues, in the dark theme, '
      'when it stands in a panel 400 points wide and is captured, '
      "then each capture is the window's size.", (tester) async {
    final sizes = await _capture(
      tester,
      'two.400',
      closes: _two,
      brightness: Brightness.dark,
      panel: 400,
    );

    expect(sizes, everyElement(_window));
  });

  testWidgets(
    'Given a review that closes one issue, on the phone in the dark theme, '
    'when it opens, then the issue from its head, each captured, '
    "then each capture is the screen's size.",
    (tester) async {
      final sizes = await _capturePhone(tester, brightness: Brightness.dark);

      expect(sizes, everyElement(phoneDrawing));
    },
  );

  testWidgets(
    'Given a review that closes five issues, on the phone in the light theme, '
    'when it opens, then those its head has no room for, each captured, '
    "then each capture is the screen's size.",
    (tester) async {
      final sizes = await _captureMany(tester, brightness: Brightness.light);

      expect(sizes, everyElement(phoneDrawing));
    },
  );

  testWidgets(
    'Given a review that closes five issues, on the phone in the dark theme, '
    'when it opens, then those its head has no room for, each captured, '
    "then each capture is the screen's size.",
    (tester) async {
      final sizes = await _captureMany(tester, brightness: Brightness.dark);

      expect(sizes, everyElement(phoneDrawing));
    },
  );
}
