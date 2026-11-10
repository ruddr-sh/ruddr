import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// Opens Search as the team state draws it: its run of team lines open, and
/// then its strip open under its header, which a click in the thread would
/// close. Its agents work and their avatars never come to rest, so each step
/// waits out the rest's motion.
Future<void> openTeam(WidgetTester tester) async {
  openChat(tester, TeamState.search.id);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.tap(find.text('From reviewer'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.tap(find.byType(TeamButton));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets('Given the team drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: TeamState.chats,
        threads: {TeamState.search.id: TeamState.searchThread},
      ),
      frame: FakeFrame(),
    );
    await openTeam(tester);

    final size = await captureWindow(tester, 'team.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the team drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: TeamState.chats,
        threads: {TeamState.search.id: TeamState.searchThread},
      ),
      frame: FakeFrame(),
    );
    await openTeam(tester);

    final size = await captureWindow(tester, 'team.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the team drawing in the light theme, its coordinator '
      'running a call since 14:29:48, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [
          for (final chat in TeamState.chats)
            if (chat.id == TeamState.search.id)
              chat.copyWith(
                running: true,
                command: 'Ask the prototyper for a no-history capture',
                commandSince: DateTime(2026, 11, 6, 14, 29, 48),
              )
            else
              chat,
        ],
        threads: {TeamState.search.id: TeamState.searchThread},
      ),
      frame: FakeFrame(),
    );
    await openTeam(tester);

    final size = await captureWindow(tester, 'team-command.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the team drawing in the dark theme, its coordinator '
      'running a call since 14:29:48, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [
          for (final chat in TeamState.chats)
            if (chat.id == TeamState.search.id)
              chat.copyWith(
                running: true,
                command: 'Ask the prototyper for a no-history capture',
                commandSince: DateTime(2026, 11, 6, 14, 29, 48),
              )
            else
              chat,
        ],
        threads: {TeamState.search.id: TeamState.searchThread},
      ),
      frame: FakeFrame(),
    );
    await openTeam(tester);

    final size = await captureWindow(tester, 'team-command.dark');

    expect(size, desktopDrawing);
  });
}
