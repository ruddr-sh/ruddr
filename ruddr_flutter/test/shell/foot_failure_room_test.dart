import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/change.dart' show ServerChanges;
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/server_setup.dart' show SetupFailed;
import 'package:ruddr_flutter/src/shell/startup.dart' show FootLineView;
import 'package:ruddr_flutter/src/shell/wsl.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart' show deliver, mouseIn;
import '../support/keys.dart' show shownTip;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show midMotion, settle;
import '../support/phone.dart' show setWindowSize;
import '../support/server_setup.dart';
import '../support/wsl.dart';
import '../widgets/tip_test.dart' show tipReads;
import 'server_setup_flow_test.dart' show linuxCarrying;

// The foot says a failure in the room that the bar's figures leave (A523;
// startup.md, *The app, on Windows*): what failed stands whole, and why is
// cut with … before the figures, and whole in its tip.

/// Why WSL didn't start, in 400 characters.
final longReason = 'The distribution is being updated by another program. ' * 8;
final reason400 = longReason.substring(0, 400);

const headline = "Couldn't start WSL";

/// Opens the app on Windows in a window [wide] points by 800, its server's
/// machine read as [machine], and WSL off, whose start would fail for [why].
Future<void> openWithWslOff(
  WidgetTester tester, {
  required double wide,
  required Machine machine,
  required String why,
}) async {
  final backend = FakeBackend(machine: machine);
  await showDesktop(
    tester,
    backend,
    window: Size(wide, 800),
    overrides: [
      wslProvider.overrideWithValue(FakeWsl()..failure = WslFailed(why)),
    ],
  );
  backend.loseServer(after: const Duration(seconds: 3));
  await deliver(tester);
  await tester.pump();
}

/// Clicks Start the WSL, once it has opened, and lets its start fail.
Future<void> startTheWsl(WidgetTester tester) async {
  await settle(tester);
  await tester.tap(onBar(find.text('Start the WSL')));
  await settle(tester);
}

/// Opens the app in a window [wide] points by 800, its older server being
/// updated by [setup], whose install.sh runs until the test ends it, and the
/// foot saying so.
Future<FakeBackend> openUpdating(
  WidgetTester tester,
  FakeServerSetup setup, {
  double wide = 1280,
}) async {
  setup.held = Completer();
  final backend = FakeBackend(
    machine: MachinePage.drawn,
    serverRuns: const ServerChanges(build: 'b5', buildNumber: 5, changes: []),
  );
  await showDesktop(
    tester,
    backend,
    window: Size(wide, 800),
    overrides: linuxCarrying('b7', number: 7, setup: setup),
  );
  await tester.pump(const Duration(seconds: 1));
  return backend;
}

/// Ends [setup]'s install.sh, failed for want of a network.
void updateFails(FakeServerSetup setup) {
  setup
    ..failure = const SetupFailed('curl: (6) Could not resolve host')
    ..held!.complete();
}

/// The foot's line, and its text that says [words].
final line = find.byType(FootLineView);
Finder saying(String words) =>
    find.descendant(of: line, matching: find.text(words));

/// How a failure for [why], said as [headline], stands on the bar: whether its headline is whole,
/// whether its reason is cut, and whether it ends before the machine's
/// figures and the agents' that show.
({bool headlineWhole, bool reasonCut, bool beforeAgents, bool beforeMachine})
footStands(WidgetTester tester, String headline, String why) {
  bool cut(String words) => tester
      .renderObject<RenderParagraph>(
        find.descendant(of: saying(words), matching: find.byType(RichText)),
      )
      .didExceedMaxLines;
  final head = tester.getRect(saying(headline));
  final said = tester.getRect(line);
  final agents = [
    for (final mark in [claudeMark, codexMark, Glyphs.limit])
      for (final element in barFigure(mark).evaluate())
        tester.getRect(find.byElementPredicate((each) => each == element)).left,
  ];
  return (
    headlineWhole: !cut(headline) && head.right <= said.right,
    reasonCut: cut(why),
    beforeAgents: agents.isNotEmpty && agents.every((at) => said.right <= at),
    beforeMachine: said.right <= tester.getRect(barFigure(Glyphs.cpu)).left,
  );
}

const cutBeforeTheFigures = (
  headlineWhole: true,
  reasonCut: true,
  beforeAgents: true,
  beforeMachine: true,
);

/// A machine read with none of its agents' limits.
final noLimits = MachinePage.drawn.copyWith(
  remaining: const [],
  providers: const [],
);

void main() {
  testWidgets(
    "Given a start of WSL that failed for a reason of 400 characters, the bar with Claude's and Codex's limits, "
    'when the window narrows to 720 points wide, '
    'then the foot says what failed whole, and its reason cut before the figures (A523).',
    (tester) async {
      await openWithWslOff(
        tester,
        wide: 1280,
        machine: MachinePage.drawn,
        why: reason400,
      );
      await startTheWsl(tester);

      setWindowSize(tester, const Size(720, 800));
      await settle(tester);

      expect(footStands(tester, headline, reason400), cutBeforeTheFigures);
    },
  );

  testWidgets(
    'Given a start of WSL that failed for a reason of 400 characters, the bar with no limits read, '
    'when the window narrows to 720 points wide, '
    'then the foot says what failed whole, and its reason cut before the figures (A523).',
    (tester) async {
      await openWithWslOff(
        tester,
        wide: 1280,
        machine: noLimits,
        why: reason400,
      );
      await startTheWsl(tester);

      setWindowSize(tester, const Size(720, 800));
      await settle(tester);

      expect(footStands(tester, headline, reason400), cutBeforeTheFigures);
    },
  );

  testWidgets(
    "Given an update of the server that failed for a reason of 400 characters, the bar with Claude's and Codex's limits, "
    'when the window narrows to 720 points wide, '
    'then the foot says what failed whole, and its reason cut before the figures (A523).',
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          machine: MachinePage.drawn,
          serverRuns: const ServerChanges(
            build: 'b5',
            buildNumber: 5,
            changes: [],
          ),
        ),
        overrides: linuxCarrying(
          'b7',
          number: 7,
          setup: FakeServerSetup(hasUnit: true)
            ..failure = SetupFailed(reason400),
        ),
      );
      await settle(tester);

      setWindowSize(tester, const Size(720, 800));
      await settle(tester);

      expect(
        footStands(tester, "Couldn't update the server", reason400),
        cutBeforeTheFigures,
      );
    },
  );

  testWidgets(
    "Given WSL off in a window 1280 points wide, the bar with Claude's and Codex's limits, "
    'when its start fails for a reason of 400 characters, '
    'then the foot says what failed whole, and its reason cut before the figures (A523).',
    (tester) async {
      await openWithWslOff(
        tester,
        wide: 1280,
        machine: MachinePage.drawn,
        why: reason400,
      );

      await startTheWsl(tester);

      expect(footStands(tester, headline, reason400), cutBeforeTheFigures);
    },
  );

  testWidgets(
    'Given WSL off in a window 1280 points wide, the bar with no limits read, '
    'when its start fails for a reason of 400 characters, '
    'then the foot says what failed whole, and its reason cut before the figures (A523).',
    (tester) async {
      await openWithWslOff(
        tester,
        wide: 1280,
        machine: noLimits,
        why: reason400,
      );

      await startTheWsl(tester);

      expect(footStands(tester, headline, reason400), cutBeforeTheFigures);
    },
  );

  testWidgets(
    "Given WSL off in a window 1600 points wide, the bar with Claude's and Codex's limits, "
    'when its start fails for a reason of 400 characters, '
    'then the foot says what failed whole, and its reason cut before the figures (A523).',
    (tester) async {
      await openWithWslOff(
        tester,
        wide: 1600,
        machine: MachinePage.drawn,
        why: reason400,
      );

      await startTheWsl(tester);

      expect(footStands(tester, headline, reason400), cutBeforeTheFigures);
    },
  );

  testWidgets(
    'Given WSL off in a window 1600 points wide, the bar with no limits read, '
    'when its start fails for a reason of 400 characters, '
    'then the foot says what failed whole, and its reason cut before the figures (A523).',
    (tester) async {
      await openWithWslOff(
        tester,
        wide: 1600,
        machine: noLimits,
        why: reason400,
      );

      await startTheWsl(tester);

      expect(footStands(tester, headline, reason400), cutBeforeTheFigures);
    },
  );

  testWidgets(
    "Given WSL off in a window 1600 points wide, the bar with Claude's and Codex's limits, "
    'when its start fails for a reason of 400 characters, '
    "then both agents' figures stand, none folded for it (A523).",
    (tester) async {
      await openWithWslOff(
        tester,
        wide: 1600,
        machine: MachinePage.drawn,
        why: reason400,
      );

      await startTheWsl(tester);

      expect(
        (
          claude: barFigure(claudeMark).evaluate().length,
          codex: barFigure(codexMark).evaluate().length,
          door: barFigure(Glyphs.limit).evaluate().length,
        ),
        (claude: 1, codex: 1, door: 0),
      );
    },
  );

  testWidgets(
    'Given a start of WSL that failed for a reason of 400 characters, cut on the bar, '
    'when the pointer rests on it, '
    'then its tip has the reason whole, then Try again (A523).',
    (tester) async {
      await openWithWslOff(
        tester,
        wide: 1280,
        machine: MachinePage.drawn,
        why: reason400,
      );
      await startTheWsl(tester);
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(line));
      await settle(tester);

      expect(
        tester
            .widget<RichText>(
              find.descendant(of: shownTip, matching: find.byType(RichText)),
            )
            .text
            .toPlainText(),
        '$reason400\nTry again',
      );
    },
  );

  testWidgets(
    'Given a start of WSL that failed as the distribution is being updated, whole on the bar, '
    'when the pointer rests on it, '
    'then its tip says Try again alone (A523).',
    (tester) async {
      await openWithWslOff(
        tester,
        wide: 1600,
        machine: MachinePage.drawn,
        why: 'The distribution is being updated.',
      );
      await startTheWsl(tester);
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(line));
      await settle(tester);

      expect(tipReads('Try again'), findsOneWidget);
    },
  );

  testWidgets('Given Providers open while the server updates, '
      'when the update fails, '
      'then the foot says so, and Providers stays open (A523).', (
    tester,
  ) async {
    final setup = FakeServerSetup(hasUnit: true);
    await openUpdating(tester, setup);
    await openProvidersPanel(tester, claudeMark);

    updateFails(setup);
    await settle(tester);

    expect(
      (foot: footSays(tester), panels: providersPanel.evaluate().length),
      (
        foot: "Couldn't update the server · curl: (6) Could not resolve host",
        panels: 1,
      ),
    );
  });

  testWidgets(
    "Given a window where the agents' figures stand whole beside Updating the server…, "
    'when the update fails, whose words are longer, '
    "then Codex's figure starts folding away in place, narrower than it stood (A523).",
    (tester) async {
      final setup = FakeServerSetup(hasUnit: true);
      await openUpdating(tester, setup, wide: 1140);
      final codex = find.ancestor(
        of: barFigure(codexMark),
        matching: find.byType(Fold),
      );
      final stood = tester.getSize(codex).width;

      updateFails(setup);
      await tester.pump();
      await tester.pump();
      await tester.pump(midMotion);
      final folding = tester.getSize(codex).width;

      expect(folding, inExclusiveRange(0, stood));
    },
  );

  testWidgets('Given Providers open, and a foot that says nothing, '
      'when the server is lost, '
      'then the foot says so, and Providers stays open (A523).', (
    tester,
  ) async {
    final backend = FakeBackend(machine: MachinePage.drawn);
    await showDesktop(tester, backend);
    await openProvidersPanel(tester, claudeMark);

    backend.loseServer(after: const Duration(seconds: 3));
    await deliver(tester);
    await settle(tester);

    expect(
      (
        said: footSays(tester)?.startsWith("Can't reach the server"),
        panels: providersPanel.evaluate().length,
      ),
      (said: true, panels: 1),
    );
  });

  testWidgets('Given Machine open, and a foot that says nothing, '
      'when the server is lost, '
      'then the foot says so, and Machine stays open (A523).', (tester) async {
    final backend = FakeBackend(machine: MachinePage.drawn);
    await showDesktop(tester, backend);
    await openMachinePanel(tester, barFigure(Glyphs.cpu));

    backend.loseServer(after: const Duration(seconds: 3));
    await deliver(tester);
    await settle(tester);

    expect(
      (
        said: footSays(tester)?.startsWith("Can't reach the server"),
        panels: machinePanel.evaluate().length,
      ),
      (said: true, panels: 1),
    );
  });
}
