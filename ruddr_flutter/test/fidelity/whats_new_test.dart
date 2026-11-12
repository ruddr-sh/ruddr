import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/changes_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Design page 13's five states, beside its drawings: on the desktop What's
// new after a Reopen (`#d-after`), Changes (`#d-log`) and what Reopen brings
// (`#d-staged`); on the phone What's new (`#p-after`) and Changes
// (`#p-log`). The server runs 88be31a, which brings two changes of its own.

/// The running build's changes before the build installed, which brings
/// the chats moving to their place and a chat's name in bold.
final staged = KnownChanges(
  build: PageChanges.before,
  own: [
    for (final change in PageChanges.own)
      if (change != PageChanges.moves && change != PageChanges.bold) change,
  ],
  ran: PageChanges.ran.take(2).toList(),
);

/// Starts the app in a desktop window in [brightness], with Search open,
/// as it starts with [changes], and running [install]'s build when given.
Future<void> startOnDesktop(
  WidgetTester tester,
  Brightness brightness,
  KnownChanges changes, {
  FakeInstall? install,
}) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ChatState.chats,
      threads: {ChatState.search.id: ChatState.searchThread},
      serverRuns: PageChanges.serverRuns,
    ),
    frame: FakeFrame(),
    overrides: [
      changesAtStartProvider.overrideWithValue(changes),
      if (install != null) ...runningBuild(changes.build, install: install),
    ],
  );
  openChat(tester, ChatState.search.id);
  await settle(tester);
}

/// Starts the app on the phone in [brightness], as it starts with
/// [changes].
Future<void> startOnPhone(
  WidgetTester tester,
  Brightness brightness,
  KnownChanges changes,
) async {
  setPhoneDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ChatState.chats,
      serverRuns: PageChanges.serverRuns,
    ),
    overrides: [changesAtStartProvider.overrideWithValue(changes)],
  );
  await settle(tester);
}

/// Rests the pointer on Reopen.
Future<void> restOnReopen(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  await mouse.moveTo(tester.getCenter(find.byType(ReopenButton)));
  await settle(tester);
}

/// The build installed, which carries all the running one's changes.
FakeInstall installed() =>
    FakeInstall(build: PageChanges.running, carries: PageChanges.own);

/// Opens Changes from the app's name.
Future<void> openChanges(WidgetTester tester) async {
  await tester.tap(
    find.descendant(of: find.byType(ChangesDoor), matching: find.text('ruddr')),
  );
  await settle(tester);
}

void main() {
  testWidgets('Given the app after the Reopen that brought 5ecfe92, in the '
      'light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await startOnDesktop(tester, Brightness.light, PageChanges.afterReopen);

    final size = await captureWindow(tester, 'whats-new.after.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the app after the Reopen that brought 5ecfe92, in the '
      'dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await startOnDesktop(tester, Brightness.dark, PageChanges.afterReopen);

    final size = await captureWindow(tester, 'whats-new.after.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Changes opened from the app\'s name, in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await startOnDesktop(tester, Brightness.light, PageChanges.againHeard);
    await openChanges(tester);

    final size = await captureWindow(tester, 'whats-new.log.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Changes opened from the app\'s name, in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await startOnDesktop(tester, Brightness.dark, PageChanges.againHeard);
    await openChanges(tester);

    final size = await captureWindow(tester, 'whats-new.log.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the pointer resting on a golden Reopen, in the light '
      'theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await startOnDesktop(
      tester,
      Brightness.light,
      staged,
      install: installed(),
    );
    await restOnReopen(tester);

    final size = await captureWindow(tester, 'whats-new.staged.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the pointer resting on a golden Reopen, in the dark '
      'theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await startOnDesktop(tester, Brightness.dark, staged, install: installed());
    await restOnReopen(tester);

    final size = await captureWindow(tester, 'whats-new.staged.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the phone after the update that brought 5ecfe92, in the '
      'light theme, '
      'when the screen is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await startOnPhone(tester, Brightness.light, PageChanges.afterReopen);

    final size = await captureWindow(tester, 'whats-new.phone-after.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the phone after the update that brought 5ecfe92, in the '
      'dark theme, '
      'when the screen is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await startOnPhone(tester, Brightness.dark, PageChanges.afterReopen);

    final size = await captureWindow(tester, 'whats-new.phone-after.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the phone\'s Changes, risen from What\'s new, in the '
      'light theme, '
      'when the screen is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await startOnPhone(tester, Brightness.light, PageChanges.afterReopen);
    await tester.tap(find.text('All changes'));
    await settle(tester);

    final size = await captureWindow(tester, 'whats-new.phone-log.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the phone\'s Changes, risen from What\'s new, in the '
      'dark theme, '
      'when the screen is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await startOnPhone(tester, Brightness.dark, PageChanges.afterReopen);
    await tester.tap(find.text('All changes'));
    await settle(tester);

    final size = await captureWindow(tester, 'whats-new.phone-log.dark');

    expect(size, phoneDrawing);
  });
}
