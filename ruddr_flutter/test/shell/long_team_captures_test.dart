import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../support/captures.dart';
import '../support/long_team.dart';
import '../support/system.dart';

void main() {
  testWidgets('Given a team of 26 in the light theme with its strip open, '
      'when the window is captured at its first rows, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await openTeamIn(
      tester,
      teamBackend(teamOf(to: 26)),
      window: desktopDrawing,
    );

    final size = await captureWindow(tester, 'long-team.top.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a team of 26 in the light theme with its strip open, '
      'when its rows scroll half way and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await openTeamIn(
      tester,
      teamBackend(teamOf(to: 26)),
      window: desktopDrawing,
    );
    await scrollStrip(tester, by: 220);

    final size = await captureWindow(tester, 'long-team.middle.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a team of 26 in the light theme with its strip open, '
      'when its rows scroll to the last one and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await openTeamIn(
      tester,
      teamBackend(teamOf(to: 26)),
      window: desktopDrawing,
    );
    await scrollStrip(tester, by: 2000);

    final size = await captureWindow(tester, 'long-team.end.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a team of 26 in the dark theme with its strip open, '
      'when the window is captured at its first rows, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await openTeamIn(
      tester,
      teamBackend(teamOf(to: 26)),
      window: desktopDrawing,
    );

    final size = await captureWindow(tester, 'long-team.top.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a team of 26 in the dark theme with its strip open, '
      'when its rows scroll half way and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await openTeamIn(
      tester,
      teamBackend(teamOf(to: 26)),
      window: desktopDrawing,
    );
    await scrollStrip(tester, by: 220);

    final size = await captureWindow(tester, 'long-team.middle.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a team of 26 in the dark theme with its strip open, '
      'when its rows scroll to the last one and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await openTeamIn(
      tester,
      teamBackend(teamOf(to: 26)),
      window: desktopDrawing,
    );
    await scrollStrip(tester, by: 2000);

    final size = await captureWindow(tester, 'long-team.end.dark');

    expect(size, desktopDrawing);
  });
}
