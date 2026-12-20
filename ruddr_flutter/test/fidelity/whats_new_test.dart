import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/changes_fixtures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart' show openMachineSheet;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Design page 13's five states, beside its drawings: on the desktop What's
// new after a Reopen (`#d-after`), Changes (`#d-log`) and what Reopen brings
// (`#d-staged`); on the phone What's new (`#p-after`), from Machine's sheet
// too (design page 51, *The phone's Home*), and Changes (`#p-log`). The
// server runs 88be31a, which brings two changes of its own.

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
  KnownChanges changes, {
  String version = '',
}) async {
  setPhoneDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ChatState.chats,
      serverRuns: PageChanges.serverRuns,
    ),
    overrides: [
      changesAtStartProvider.overrideWithValue(changes),
      installedVersionProvider.overrideWithValue(version),
    ],
  );
  await settle(tester);
}

/// Starts the app in a desktop window in [brightness], as after the Reopen
/// that brought 5ecfe92, which handed over the decisions page beside Design
/// pages with P9's thread open, its threads taking the window (L98).
Future<void> startUnderThreads(
  WidgetTester tester,
  Brightness brightness,
) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: KestrelPages.backend(),
    frame: FakeFrame(),
    overrides: [
      pageWebProvider.overrideWithValue(FakePageWeb()),
      changesAtStartProvider.overrideWithValue(PageChanges.afterReopen),
      ...startedWith([
        '--chat=${PagesPage.chat.id.value}',
        '--panel=pages',
        '--page=${KestrelPages.decisions.id.value}',
        '--page-question=${PagesPage.p9.id.value}',
        '--page-threads',
      ]),
    ],
  );
  await settle(tester);
}

/// Closes What's new as its Close does, then puts the page's threads away as
/// Threads does, so that Design pages shows.
Future<void> closeThenPutThreadsAway(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(WhatsNewSheet),
      matching: find.text('Close'),
    ),
  );
  await settle(tester);
  await tester.tap(threadsButton);
  await letPageSettle(tester);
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

/// Opens What's new from Machine's sheet on the phone.
Future<void> openFromMachine(WidgetTester tester) async {
  await openMachineSheet(tester);
  await tester.tap(find.text('What\'s new'));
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

  testWidgets('Given the app after the Reopen that brought 5ecfe92, a '
      "page's threads taking the window, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await startUnderThreads(tester, Brightness.light);

    final size = await captureWindow(tester, 'whats-new.under-threads.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the app after the Reopen that brought 5ecfe92, a '
      "page's threads taking the window, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await startUnderThreads(tester, Brightness.dark);

    final size = await captureWindow(tester, 'whats-new.under-threads.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the app after the Reopen that brought 5ecfe92, a '
      "page's threads taking the window, in the light theme, "
      "when What's new is closed, the threads put away and the window "
      'captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await startUnderThreads(tester, Brightness.light);
    await closeThenPutThreadsAway(tester);

    final size = await captureWindow(tester, 'whats-new.closed.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the app after the Reopen that brought 5ecfe92, a '
      "page's threads taking the window, in the dark theme, "
      "when What's new is closed, the threads put away and the window "
      'captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await startUnderThreads(tester, Brightness.dark);
    await closeThenPutThreadsAway(tester);

    final size = await captureWindow(tester, 'whats-new.closed.dark');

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
      PageChanges.staged,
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
    await startOnDesktop(
      tester,
      Brightness.dark,
      PageChanges.staged,
      install: installed(),
    );
    await restOnReopen(tester);

    final size = await captureWindow(tester, 'whats-new.staged.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given the app after the Reopen that brought the second of two builds, which brought 40 changes, more than the sheet shows, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await startOnDesktop(
        tester,
        Brightness.light,
        LongChanges.afterReopen(builds: 2, each: 40),
      );

      final size = await captureWindow(tester, 'whats-new.after-long.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the app after the Reopen that brought the second of two builds, which brought 40 changes, more than the sheet shows, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await startOnDesktop(
        tester,
        Brightness.dark,
        LongChanges.afterReopen(builds: 2, each: 40),
      );

      final size = await captureWindow(tester, 'whats-new.after-long.dark');

      expect(size, desktopDrawing);
    },
  );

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

  testWidgets(
    'Given the phone after the update that brought the second of two builds, which brought 40 changes, more than the sheet shows, in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await startOnPhone(
        tester,
        Brightness.light,
        LongChanges.afterReopen(builds: 2, each: 40),
      );

      final size = await captureWindow(
        tester,
        'whats-new.phone-after-long.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the phone after the update that brought the second of two builds, which brought 40 changes, more than the sheet shows, in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await startOnPhone(
        tester,
        Brightness.dark,
        LongChanges.afterReopen(builds: 2, each: 40),
      );

      final size = await captureWindow(
        tester,
        'whats-new.phone-after-long.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets('Given the phone\'s Changes, grown from What\'s new to the '
      'screen\'s top, in the '
      'light theme, '
      'when the screen is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await startOnPhone(tester, Brightness.light, PageChanges.afterReopen);
    await tester.tap(find.text('All changes'));
    await settle(tester);

    final size = await captureWindow(tester, 'whats-new.phone-log.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the phone\'s Changes, grown from What\'s new to the '
      'screen\'s top, in the '
      'dark theme, '
      'when the screen is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await startOnPhone(tester, Brightness.dark, PageChanges.afterReopen);
    await tester.tap(find.text('All changes'));
    await settle(tester);

    final size = await captureWindow(tester, 'whats-new.phone-log.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the phone started again on the build it ran before, in '
      'the light theme, '
      'when What\'s new is tapped in Machine\'s sheet and the screen is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await startOnPhone(tester, Brightness.light, PageChanges.again);
    await openFromMachine(tester);

    final size = await captureWindow(tester, 'whats-new.phone-machine.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the phone started again on the build it ran before, in '
      'the dark theme, '
      'when What\'s new is tapped in Machine\'s sheet and the screen is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await startOnPhone(tester, Brightness.dark, PageChanges.again);
    await openFromMachine(tester);

    final size = await captureWindow(tester, 'whats-new.phone-machine.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    "Given the phone started again on the build it ran before, which its install stamped 0.3.0, its builds' changes in 0.1.0, 0.2.0 and 0.3.0, in the light theme, "
    "when Machine's sheet opens from Home's foot and the screen is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await startOnPhone(
        tester,
        Brightness.light,
        PageChanges.againIn(first: '0.1.0', before: '0.2.0', running: '0.3.0'),
        version: '0.3.0',
      );
      await openMachineSheet(tester);

      final size = await captureWindow(
        tester,
        'whats-new.phone-machine-sheet.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the phone started again on the build it ran before, which its install stamped 0.3.0, its builds' changes in 0.1.0, 0.2.0 and 0.3.0, in the dark theme, "
    "when Machine's sheet opens from Home's foot and the screen is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await startOnPhone(
        tester,
        Brightness.dark,
        PageChanges.againIn(first: '0.1.0', before: '0.2.0', running: '0.3.0'),
        version: '0.3.0',
      );
      await openMachineSheet(tester);

      final size = await captureWindow(
        tester,
        'whats-new.phone-machine-sheet.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
