import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/quiet_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

/// How far the panel that [panel] finds has come in under the header, from
/// 0 to 1: as far as the fold that brings it has opened.
double cameIn(WidgetTester tester, Finder panel) => tester
    .widget<SizeTransition>(
      find.ancestor(of: panel, matching: find.byType(SizeTransition)).first,
    )
    .sizeFactor
    .value;

/// Pumps a frame at a time, at 60 Hz, until the panel that [panel] finds
/// has come in halfway, so that a capture catches it midway. It stops at
/// motion.md's limit.
Future<void> pumpHalfway(WidgetTester tester, Finder panel) async {
  const frame = Duration(milliseconds: 16);
  var moving = Duration.zero;
  while (cameIn(tester, panel) < .5 && moving < motionLimit) {
    await tester.pump(frame);
    moving += frame;
  }
}

/// Starts the app at a desktop drawing's size with Search open as the team
/// drawing has it, its team at rest, whose avatars stand still.
Future<void> showSearchWithTeam(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: TeamState.atRest,
      threads: {TeamState.search.id: TeamState.searchThread},
    ),
    frame: FakeFrame(),
  );
  await showChat(tester, TeamState.search.id);
}

void main() {
  testWidgets(
    'Given Round 2 at rest, S24 and A24 changed as it showed, in the light theme, '
    'when you click its strip and the window is captured with its state halfway in, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = QuietPage.backend(state: QuietPage.beforeRest);
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      await tester.tap(stateStrip);
      await tester.pump();
      await pumpHalfway(tester, find.byType(StatePanel));
      final size = await captureWindow(tester, 'state-opening-midway.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Round 2 at rest, S24 and A24 changed as it showed, in the dark theme, '
    'when you click its strip and the window is captured with its state halfway in, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = QuietPage.backend(state: QuietPage.beforeRest);
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      await tester.tap(stateStrip);
      await tester.pump();
      await pumpHalfway(tester, find.byType(StatePanel));
      final size = await captureWindow(tester, 'state-opening-midway.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given Search open with its team at rest, in the light theme, '
      'when you click its team button and the window is captured with its strip halfway in, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showSearchWithTeam(tester);

    await tester.tap(find.byType(TeamButton));
    await tester.pump();
    await pumpHalfway(tester, find.byType(TeamStrip));
    final size = await captureWindow(tester, 'team-opening-midway.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search open with its team at rest, in the dark theme, '
      'when you click its team button and the window is captured with its strip halfway in, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showSearchWithTeam(tester);

    await tester.tap(find.byType(TeamButton));
    await tester.pump();
    await pumpHalfway(tester, find.byType(TeamStrip));
    final size = await captureWindow(tester, 'team-opening-midway.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given Round 2 at rest on the phone, S24 and A24 changed as it showed, in the light theme, '
    'when you tap its strip and the window is captured with its state halfway in, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = QuietPage.backend(
        state: QuietPage.beforeRest,
        chats: QuietPage.phoneChats,
        decisions: QuietPage.phoneDecisions,
        thread: QuietPage.phoneThread,
      );
      await showRound2OnPhone(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      await tester.tap(stateStrip);
      await tester.pump();
      await pumpHalfway(tester, find.byType(StatePanel));
      final size = await captureWindow(
        tester,
        'phone-state-opening-midway.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Round 2 at rest on the phone, S24 and A24 changed as it showed, in the dark theme, '
    'when you tap its strip and the window is captured with its state halfway in, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = QuietPage.backend(
        state: QuietPage.beforeRest,
        chats: QuietPage.phoneChats,
        decisions: QuietPage.phoneDecisions,
        thread: QuietPage.phoneThread,
      );
      await showRound2OnPhone(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      await tester.tap(stateStrip);
      await tester.pump();
      await pumpHalfway(tester, find.byType(StatePanel));
      final size = await captureWindow(
        tester,
        'phone-state-opening-midway.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
