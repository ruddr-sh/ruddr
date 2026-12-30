import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/ask_fields.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/system.dart';

// A project's PRs on the phone, captured (A472; design page 116), light
// and dark: harbor's views in Projects, its Collaborators lane, a row's
// long press, a PR's review from its row, Ask an agent's sheet with its New
// reviewer closed and open, the lane once Docs pass has the review, the
// Collaborators list, and what you ignored as it goes and in its fold (A663).

/// The phone's screen between its bars, as page 116's captures are.
const _screen = Size(412, 861);

void main() {
  testWidgets("Given harbor on GitHub on the phone, in the light theme, "
      "when its views show in Projects and the screen is captured, "
      "then the capture is the size of the phone's screen (A472).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarborPhone(
      tester,
      HarborAsk.backend(),
      page: null,
      size: _screen,
    );

    final size = await captureWindow(tester, 'phone-prs-projects.light');

    expect(size, _screen);
  });

  testWidgets("Given harbor on GitHub on the phone, in the dark theme, "
      "when its views show in Projects and the screen is captured, "
      "then the capture is the size of the phone's screen (A472).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarborPhone(
      tester,
      HarborAsk.backend(),
      page: null,
      size: _screen,
    );

    final size = await captureWindow(tester, 'phone-prs-projects.dark');

    expect(size, _screen);
  });

  testWidgets("Given harbor's PRs on the phone, in the light theme, "
      "when its Collaborators shows and the screen is captured, "
      "then the capture is the size of the phone's screen (A472).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarborPhone(tester, HarborAsk.backend(), size: _screen);

    final size = await captureWindow(tester, 'phone-prs-lane.light');

    expect(size, _screen);
  });

  testWidgets("Given harbor's PRs on the phone, in the dark theme, "
      "when its Collaborators shows and the screen is captured, "
      "then the capture is the size of the phone's screen (A472).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarborPhone(tester, HarborAsk.backend(), size: _screen);

    final size = await captureWindow(tester, 'phone-prs-lane.dark');

    expect(size, _screen);
  });

  testWidgets("Given harbor's PRs on the phone, in the light theme, "
      "when you press #5602's row long and the screen is captured, "
      "then the capture is the size of the phone's screen (A472).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarborPhone(tester, HarborAsk.backend(), size: _screen);
    await pressRowLong(tester, 5602);

    final size = await captureWindow(tester, 'phone-prs-press.light');

    expect(size, _screen);
  });

  testWidgets("Given harbor's PRs on the phone, in the dark theme, "
      "when you press #5602's row long and the screen is captured, "
      "then the capture is the size of the phone's screen (A472).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarborPhone(tester, HarborAsk.backend(), size: _screen);
    await pressRowLong(tester, 5602);

    final size = await captureWindow(tester, 'phone-prs-press.dark');

    expect(size, _screen);
  });

  testWidgets("Given harbor's PRs on the phone, in the light theme, "
      "when you tap #5602's row and the screen is captured, "
      "then the capture is the size of the phone's screen (A472).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarborPhone(tester, HarborAsk.backend(), size: _screen);
    await openPullFromRow(tester, 5602);

    final size = await captureWindow(tester, 'phone-prs-review.light');

    expect(size, _screen);
  });

  testWidgets("Given harbor's PRs on the phone, in the dark theme, "
      "when you tap #5602's row and the screen is captured, "
      "then the capture is the size of the phone's screen (A472).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarborPhone(tester, HarborAsk.backend(), size: _screen);
    await openPullFromRow(tester, 5602);

    final size = await captureWindow(tester, 'phone-prs-review.dark');

    expect(size, _screen);
  });

  testWidgets("Given harbor's PRs on the phone, in the light theme, "
      "when you ask an agent from #5602's row and the screen is captured, "
      "then the capture is the size of the phone's screen (A472).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarborPhone(tester, HarborAsk.backend(), size: _screen);
    await pressRowLong(tester, 5602);
    await tapInRowMenu(tester, 'Ask an agent');

    final size = await captureWindow(tester, 'phone-prs-ask.light');

    expect(size, _screen);
  });

  testWidgets("Given harbor's PRs on the phone, in the dark theme, "
      "when you ask an agent from #5602's row and the screen is captured, "
      "then the capture is the size of the phone's screen (A472).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarborPhone(tester, HarborAsk.backend(), size: _screen);
    await pressRowLong(tester, 5602);
    await tapInRowMenu(tester, 'Ask an agent');

    final size = await captureWindow(tester, 'phone-prs-ask.dark');

    expect(size, _screen);
  });

  testWidgets(
    "Given harbor's PRs on the phone, in the light theme, "
    "when you ask from #5602's row and tap New reviewer and the screen is captured, "
    "then the capture is the size of the phone's screen (A472).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarborPhone(tester, HarborAsk.backend(), size: _screen);
      await pressRowLong(tester, 5602);
      await tapInRowMenu(tester, 'Ask an agent');
      await clickInSheet(tester, 'New reviewer');

      final size = await captureWindow(tester, 'phone-prs-reviewer.light');

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone, in the dark theme, "
    "when you ask from #5602's row and tap New reviewer and the screen is captured, "
    "then the capture is the size of the phone's screen (A472).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarborPhone(tester, HarborAsk.backend(), size: _screen);
      await pressRowLong(tester, 5602);
      await tapInRowMenu(tester, 'Ask an agent');
      await clickInSheet(tester, 'New reviewer');

      final size = await captureWindow(tester, 'phone-prs-reviewer.dark');

      expect(size, _screen);
    },
  );

  testWidgets("Given harbor's PRs on the phone, in the light theme, "
      "when you ask Docs pass from #5602's row and the screen is captured, "
      "then the capture is the size of the phone's screen (A472).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarborPhone(tester, HarborAsk.backend(), size: _screen);
    await pressRowLong(tester, 5602);
    await tapInRowMenu(tester, 'Ask an agent');
    await clickInSheet(tester, 'Docs pass');

    final size = await captureWindow(tester, 'phone-prs-asked.light');

    expect(size, _screen);
  });

  testWidgets("Given harbor's PRs on the phone, in the dark theme, "
      "when you ask Docs pass from #5602's row and the screen is captured, "
      "then the capture is the size of the phone's screen (A472).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarborPhone(tester, HarborAsk.backend(), size: _screen);
    await pressRowLong(tester, 5602);
    await tapInRowMenu(tester, 'Ask an agent');
    await clickInSheet(tester, 'Docs pass');

    final size = await captureWindow(tester, 'phone-prs-asked.dark');

    expect(size, _screen);
  });

  testWidgets("Given harbor's PRs on the phone, in the light theme, "
      "when you open its Collaborators list and the screen is captured, "
      "then the capture is the size of the phone's screen (A472).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarborPhone(
      tester,
      HarborPulls.backend(HarborPulls.all, collaborators: HarborPulls.listed),
      size: _screen,
    );
    await openCollaborators(tester);

    final size = await captureWindow(tester, 'phone-prs-collaborators.light');

    expect(size, _screen);
  });

  testWidgets("Given harbor's PRs on the phone, in the dark theme, "
      "when you open its Collaborators list and the screen is captured, "
      "then the capture is the size of the phone's screen (A472).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarborPhone(
      tester,
      HarborPulls.backend(HarborPulls.all, collaborators: HarborPulls.listed),
      size: _screen,
    );
    await openCollaborators(tester);

    final size = await captureWindow(tester, 'phone-prs-collaborators.dark');

    expect(size, _screen);
  });

  testWidgets(
    "Given harbor's PRs on the phone, in the light theme, "
    "when you tap #5602's row and Ask an agent at its review's foot and the screen is captured, "
    "then the capture is the size of the phone's screen (A472).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarborPhone(tester, HarborAsk.backend(), size: _screen);
      await openPullFromRow(tester, 5602);
      await askFromReview(tester);

      final size = await captureWindow(tester, 'phone-prs-review-ask.light');

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone, in the dark theme, "
    "when you tap #5602's row and Ask an agent at its review's foot and the screen is captured, "
    "then the capture is the size of the phone's screen (A472).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarborPhone(tester, HarborAsk.backend(), size: _screen);
      await openPullFromRow(tester, 5602);
      await askFromReview(tester);

      final size = await captureWindow(tester, 'phone-prs-review-ask.dark');

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given #5602's review on the phone with your note on the picker waiting, in the light theme, "
    "when you tap Ask an agent at its review's foot and the screen is captured, "
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarborPhone(
        tester,
        HarborAsk.backend(thread: [HarborAsk.note]),
        size: _screen,
      );
      await openPullFromRow(tester, 5602);
      await askFromReview(tester);

      final size = await captureWindow(tester, 'phone-prs-notes-ask.light');

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given #5602's review on the phone with your note on the picker waiting, in the dark theme, "
    "when you tap Ask an agent at its review's foot and the screen is captured, "
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarborPhone(
        tester,
        HarborAsk.backend(thread: [HarborAsk.note]),
        size: _screen,
      );
      await openPullFromRow(tester, 5602);
      await askFromReview(tester);

      final size = await captureWindow(tester, 'phone-prs-notes-ask.dark');

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given #5602's review on the phone with your note on the picker waiting, in the light theme, "
    "when you tap Ask an agent at its review's foot, change the line under the ask to Fix what each note says. Ask me before you touch the tests. and the screen is captured, "
    "then the capture is the size of the phone's screen (A675).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarborPhone(
        tester,
        HarborAsk.backend(thread: [HarborAsk.note]),
        size: _screen,
      );
      await openPullFromRow(tester, 5602);
      await askFromReview(tester);
      await writeIn(
        tester,
        lineFieldIn(askSheet),
        'Fix what each note says. Ask me before you touch the tests.',
      );

      final size = await captureWindow(
        tester,
        'phone-prs-notes-ask-changed.light',
      );

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given #5602's review on the phone with your note on the picker waiting, in the dark theme, "
    "when you tap Ask an agent at its review's foot, change the line under the ask to Fix what each note says. Ask me before you touch the tests. and the screen is captured, "
    "then the capture is the size of the phone's screen (A675).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarborPhone(
        tester,
        HarborAsk.backend(thread: [HarborAsk.note]),
        size: _screen,
      );
      await openPullFromRow(tester, 5602);
      await askFromReview(tester);
      await writeIn(
        tester,
        lineFieldIn(askSheet),
        'Fix what each note says. Ask me before you touch the tests.',
      );

      final size = await captureWindow(
        tester,
        'phone-prs-notes-ask-changed.dark',
      );

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given #5602's review on the phone with your note on the picker waiting, in the light theme, "
    "when you tap Ask an agent at its review's foot, empty the line under the ask and the screen is captured, "
    "then the capture is the size of the phone's screen (A675).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarborPhone(
        tester,
        HarborAsk.backend(thread: [HarborAsk.note]),
        size: _screen,
      );
      await openPullFromRow(tester, 5602);
      await askFromReview(tester);
      await writeIn(tester, lineFieldIn(askSheet), '');

      final size = await captureWindow(
        tester,
        'phone-prs-notes-ask-emptied.light',
      );

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given #5602's review on the phone with your note on the picker waiting, in the dark theme, "
    "when you tap Ask an agent at its review's foot, empty the line under the ask and the screen is captured, "
    "then the capture is the size of the phone's screen (A675).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarborPhone(
        tester,
        HarborAsk.backend(thread: [HarborAsk.note]),
        size: _screen,
      );
      await openPullFromRow(tester, 5602);
      await askFromReview(tester);
      await writeIn(tester, lineFieldIn(askSheet), '');

      final size = await captureWindow(
        tester,
        'phone-prs-notes-ask-emptied.dark',
      );

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone, GitHub out of reach since it was read 5 minutes before, and the light theme, "
    'when its Collaborators shows and the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = HarborPulls.backend(HarborPulls.all)
        ..pullRequestsOutOfReach(
          MadeUp.harbor.id,
          readAt: HarborPulls.drawnAt.subtract(const Duration(minutes: 5)),
        );
      await startOnHarborPhone(tester, backend, size: _screen);

      final size = await captureWindow(tester, 'phone-prs-unreached.light');

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given harbor on the phone with no open PR, GitHub out of reach since it was read 5 minutes before, and the light theme, "
    'when its Collaborators shows and the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = HarborPulls.backend(const [])
        ..pullRequestsOutOfReach(
          MadeUp.harbor.id,
          readAt: HarborPulls.drawnAt.subtract(const Duration(minutes: 5)),
        );
      await startOnHarborPhone(tester, backend, size: _screen);

      final size = await captureWindow(
        tester,
        'phone-prs-none-unreached.light',
      );

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone, GitHub out of reach since it was read 5 minutes before, and the dark theme, "
    'when its Collaborators shows and the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = HarborPulls.backend(HarborPulls.all)
        ..pullRequestsOutOfReach(
          MadeUp.harbor.id,
          readAt: HarborPulls.drawnAt.subtract(const Duration(minutes: 5)),
        );
      await startOnHarborPhone(tester, backend, size: _screen);

      final size = await captureWindow(tester, 'phone-prs-unreached.dark');

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given harbor on the phone with no open PR, GitHub out of reach since it was read 5 minutes before, and the dark theme, "
    'when its Collaborators shows and the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = HarborPulls.backend(const [])
        ..pullRequestsOutOfReach(
          MadeUp.harbor.id,
          readAt: HarborPulls.drawnAt.subtract(const Duration(minutes: 5)),
        );
      await startOnHarborPhone(tester, backend, size: _screen);

      final size = await captureWindow(tester, 'phone-prs-none-unreached.dark');

      expect(size, _screen);
    },
  );

  testWidgets("Given harbor's PRs on the phone, in the light theme, "
      "when you ignore #5603 from its row's menu and the screen is captured, "
      "then the capture is the size of the phone's screen (prs-open/p2 A).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.light);
    await startOnHarborPhone(tester, HarborAsk.backend(), size: _screen);
    await pressRowLong(tester, 5603);
    await tapInRowMenu(tester, 'Ignore');

    final size = await captureWindow(tester, 'phone-prs-ignored.light');

    expect(size, _screen);
  });

  testWidgets(
    "Given harbor's PRs on the phone, #5602 and #5603 the only two in its lane and both ignored, in the light theme, "
    'when you open their fold and the screen is captured, '
    "then the capture is the size of the phone's screen (prs-open/p2 A).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = HarborPulls.backend([
        HarborPulls.tideTables.ignoring(true),
        HarborPulls.dockId.ignoring(true),
      ]);
      await startOnHarborPhone(tester, backend, size: _screen);
      await tester.tap(prFold('2 ignored'));
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'phone-prs-ignored-fold.light');

      expect(size, _screen);
    },
  );

  testWidgets("Given harbor's PRs on the phone, in the dark theme, "
      "when you ignore #5603 from its row's menu and the screen is captured, "
      "then the capture is the size of the phone's screen (prs-open/p2 A).", (
    tester,
  ) async {
    setSystemBrightness(tester, Brightness.dark);
    await startOnHarborPhone(tester, HarborAsk.backend(), size: _screen);
    await pressRowLong(tester, 5603);
    await tapInRowMenu(tester, 'Ignore');

    final size = await captureWindow(tester, 'phone-prs-ignored.dark');

    expect(size, _screen);
  });

  testWidgets(
    "Given harbor's PRs on the phone, #5602 and #5603 the only two in its lane and both ignored, in the dark theme, "
    'when you open their fold and the screen is captured, '
    "then the capture is the size of the phone's screen (prs-open/p2 A).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = HarborPulls.backend([
        HarborPulls.tideTables.ignoring(true),
        HarborPulls.dockId.ignoring(true),
      ]);
      await startOnHarborPhone(tester, backend, size: _screen);
      await tester.tap(prFold('2 ignored'));
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'phone-prs-ignored-fold.dark');

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone, two with checks cancelled, in the light theme, "
    "when its Collaborators shows and the screen is captured, "
    "then the capture is the size of the phone's screen (S897).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarborPhone(
        tester,
        HarborPulls.backend(cancelledPulls),
        size: _screen,
      );

      final size = await captureWindow(tester, 'phone-prs-cancelled.light');

      expect(size, _screen);
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone, two with checks cancelled, in the dark theme, "
    "when its Collaborators shows and the screen is captured, "
    "then the capture is the size of the phone's screen (S897).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarborPhone(
        tester,
        HarborPulls.backend(cancelledPulls),
        size: _screen,
      );

      final size = await captureWindow(tester, 'phone-prs-cancelled.dark');

      expect(size, _screen);
    },
  );
}
