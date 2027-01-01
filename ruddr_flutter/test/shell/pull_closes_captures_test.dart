import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;

import '../support/app.dart' show FakeFrame;
import '../support/captures.dart';
import '../support/keys.dart' show findTip;
import '../support/motion.dart' show settle;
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

/// One of its own, one of a project of yours, and one of none (A807).
final _elsewhere = [HarborPulls.issues[4007]!, tidesClosed, docsClosed];

/// harbor's PRs with #5602 closing [_elsewhere] in its row, as in its review.
FakeBackend _elsewhereBackend() => closingBackend(
  closes: _elsewhere,
  pulls: [
    for (final pull in HarborPulls.all)
      if (pull.number == 5602) tideTablesClosing(_elsewhere) else pull,
  ],
  standing: _standing,
);

/// The lane, whose row of #5602 closes issues of three repositories; then its
/// review given the window, its bar naming them.
Future<List<Size>> _captureElsewhere(
  WidgetTester tester, {
  required Brightness brightness,
}) async {
  setSystemBrightness(tester, brightness);
  await startOnHarbor(tester, _elsewhereBackend(), window: _window);
  final row = await captureWindow(
    tester,
    'pull-closes.elsewhere.row.${brightness.name}',
  );
  await openPullFromRow(tester, 5602);
  await tester.tap(findTip('Expand'));
  await settle(tester);
  return [
    row,
    await captureWindow(tester, 'pull-closes.elsewhere.bar.${brightness.name}'),
  ];
}

/// The same on the phone: the lane, then the review.
Future<List<Size>> _captureElsewherePhone(
  WidgetTester tester, {
  required Brightness brightness,
}) async {
  setSystemBrightness(tester, brightness);
  await startOnHarborPhone(tester, _elsewhereBackend());
  final row = await captureWindow(
    tester,
    'pull-closes.elsewhere.phone.row.${brightness.name}',
  );
  await openPullFromRow(tester, 5602);
  return [
    row,
    await captureWindow(
      tester,
      'pull-closes.elsewhere.phone.${brightness.name}',
    ),
  ];
}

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

/// The review on the phone, harbor#5602 by its name, closing [closes], captured as
/// `pull-closes.head.[name]`.
Future<Size> _captureHead(
  WidgetTester tester,
  String name, {
  required List<PullRequestIssue> closes,
  required Brightness brightness,
}) async {
  setSystemBrightness(tester, brightness);
  await startOnHarborPhone(
    tester,
    closingBackend(closes: closes, row: namedRow, standing: _standing),
  );
  await openPullFromRow(tester, 5602);
  return captureWindow(tester, 'pull-closes.head.$name.${brightness.name}');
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

  testWidgets(
    'Given a review that closes issues of three repositories, in the light theme, '
    'when its row shows in the lane, then the review has the window, each captured, '
    "then each capture is the window's size (A807).",
    (tester) async {
      final sizes = await _captureElsewhere(
        tester,
        brightness: Brightness.light,
      );

      expect(sizes, everyElement(_window));
    },
  );

  testWidgets(
    'Given a review that closes issues of three repositories, on the phone in the light theme, '
    'when its row shows, then the review opens, each captured, '
    "then each capture is the screen's size (A807).",
    (tester) async {
      final sizes = await _captureElsewherePhone(
        tester,
        brightness: Brightness.light,
      );

      expect(sizes, everyElement(phoneDrawing));
    },
  );

  testWidgets(
    'Given a review that closes issues of three repositories, in the dark theme, '
    'when its row shows in the lane, then the review has the window, each captured, '
    "then each capture is the window's size (A807).",
    (tester) async {
      final sizes = await _captureElsewhere(
        tester,
        brightness: Brightness.dark,
      );

      expect(sizes, everyElement(_window));
    },
  );

  testWidgets(
    'Given a review that closes issues of three repositories, on the phone in the dark theme, '
    'when its row shows, then the review opens, each captured, '
    "then each capture is the screen's size (A807).",
    (tester) async {
      final sizes = await _captureElsewherePhone(
        tester,
        brightness: Brightness.dark,
      );

      expect(sizes, everyElement(phoneDrawing));
    },
  );

  testWidgets(
    'Given a review by its name that closes one issue, on the phone in the light theme, '
    'when it opens and is captured, '
    "then the capture is the screen's size (A807).",
    (tester) async {
      final size = await _captureHead(
        tester,
        'one',
        closes: _one,
        brightness: Brightness.light,
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a review by its name that closes two issues, on the phone in the light theme, '
    'when it opens and is captured, '
    "then the capture is the screen's size (A807).",
    (tester) async {
      final size = await _captureHead(
        tester,
        'two',
        closes: _two,
        brightness: Brightness.light,
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a review by its name that closes three issues, on the phone in the light theme, '
    'when it opens and is captured, '
    "then the capture is the screen's size (A807).",
    (tester) async {
      final size = await _captureHead(
        tester,
        'three',
        closes: _elsewhere,
        brightness: Brightness.light,
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a review by its name that closes one issue, on the phone in the dark theme, '
    'when it opens and is captured, '
    "then the capture is the screen's size (A807).",
    (tester) async {
      final size = await _captureHead(
        tester,
        'one',
        closes: _one,
        brightness: Brightness.dark,
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a review by its name that closes two issues, on the phone in the dark theme, '
    'when it opens and is captured, '
    "then the capture is the screen's size (A807).",
    (tester) async {
      final size = await _captureHead(
        tester,
        'two',
        closes: _two,
        brightness: Brightness.dark,
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a review by its name that closes three issues, on the phone in the dark theme, '
    'when it opens and is captured, '
    "then the capture is the screen's size (A807).",
    (tester) async {
      final size = await _captureHead(
        tester,
        'three',
        closes: _elsewhere,
        brightness: Brightness.dark,
      );

      expect(size, phoneDrawing);
    },
  );
}
