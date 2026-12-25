import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/clock_icon.dart';
import 'package:ruddr_flutter/src/shell/goes_on_closed.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart' show newChatProvider;
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/clock_icon.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/windows_notifications.dart';
import 'package_notifications_test.dart' show startNotifications;

// A new version that comes while Ruddr's window is closed (platform.md, *With
// its window closed*; A546): Ruddr takes it by itself, and comes back closed,
// with nothing of yours lost.

/// Starts Ruddr as build b1, [install] beside it, on Search's chat, in [frame]
/// with [icon] by the clock.
Future<void> startB1(
  WidgetTester tester, {
  required FakeInstall install,
  required FakeFrame frame,
  required FakeBackend backend,
  FakeClockIcon? icon,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: frame,
    clock: drawingClock(CallsPage.at),
    overrides: [
      ...runningBuild('b1', install: install),
      ...byTheClock(icon ?? FakeClockIcon()),
    ],
  );
  await showChat(tester, ChatState.search.id);
  await settle(tester);
}

/// Starts the new version as `main` starts it with what [install] was asked to
/// give it, its window closed.
Future<ClosingFrame> startNext(
  WidgetTester tester, {
  required FakeInstall install,
  required FakeBackend backend,
  SystemNotifications? notifications,
}) async {
  await tester.pumpWidget(const SizedBox());
  final frame = ClosingFrame(closed: true);
  await pumpApp(
    tester,
    backend: backend,
    frame: frame,
    clock: drawingClock(CallsPage.at),
    overrides: [
      ...startedWith([
        ...install.starts.single.where(
          (arg) => arg != InstalledApp.startsClosed,
        ),
      ]),
      ...byTheClock(FakeClockIcon()),
      systemNotificationsProvider.overrideWithValue(notifications),
    ],
  );
  await settle(tester);
  return frame;
}

void main() {
  testWidgets('Given Ruddr closed by the clock, '
      'when a new version has been there for a minute, '
      'then it starts, to stay closed, and this one ends.', (tester) async {
    final install = FakeInstall(build: 'b1');
    final frame = ClosingFrame();
    await startB1(
      tester,
      install: install,
      frame: frame,
      backend: callsBackend(),
    );
    frame.close();
    await settle(tester);

    install.install('b2');
    await deliver(tester);
    await tester.pump(renewsAfter);
    await settle(tester);

    expect(install.starts.single, contains('--closed'));
    expect(frame.calls, [FrameCall.quit]);
  });

  testWidgets('Given a new version there already, '
      'when you close Ruddr and open it within the minute, '
      'then it is as you left it, the new version waiting for Reopen.', (
    tester,
  ) async {
    final install = FakeInstall(build: 'b2');
    final frame = ClosingFrame();
    final icon = FakeClockIcon();
    await startB1(
      tester,
      install: install,
      frame: frame,
      backend: callsBackend(),
      icon: icon,
    );

    frame.close();
    await tester.pump(renewsAfter ~/ 2);
    icon.pick(ClockPick.open);
    await tester.pump(renewsAfter);
    await settle(tester);

    expect(install.starts, isEmpty);
    expect(find.byType(ReopenButton), findsOneWidget);
  });

  testWidgets('Given words begun in a new chat, which this window alone holds, '
      'when Ruddr is closed and a new version has been there for a minute, '
      'then it stays as it is, your words with it.', (tester) async {
    final install = FakeInstall(build: 'b1');
    final frame = ClosingFrame();
    await startB1(
      tester,
      install: install,
      frame: frame,
      backend: callsBackend(),
    );
    containerOf(tester).read(newChatProvider.notifier).open();
    await settle(tester);
    await writeInComposer(tester, 'Look into the slow start');
    frame.close();
    await settle(tester);

    install.install('b2');
    await deliver(tester);
    await tester.pump(renewsAfter);
    await settle(tester);

    expect(install.starts, isEmpty);
    expect(frame.calls, isEmpty);
  });

  testWidgets('Given words begun to Search as Ruddr was closed, '
      'when the new version it took is opened, '
      'then it is on Search, your words in its box.', (tester) async {
    final install = FakeInstall(build: 'b2');
    final frame = ClosingFrame();
    final backend = callsBackend();
    await startB1(tester, install: install, frame: frame, backend: backend);
    await writeInComposer(tester, 'Try it with no filter');
    frame.close();
    await tester.pump(renewsAfter);
    await settle(tester);

    final next = await startNext(tester, install: install, backend: backend);
    await next.bringForward();
    await settle(tester);

    expect(containerOf(tester).read(openChatIdProvider), ChatState.search.id);
    expect(
      tester.widget<EditableText>(composerField).controller.text,
      'Try it with no filter',
    );
  });

  testWidgets(
    "Given a call of Cadernos's in Windows' notifications from before Ruddr took a new version, "
    'when you open it, '
    'then the new one opens on Cadernos.',
    (tester) async {
      final windows = FakeWindowsToasts(tester.binding.defaultBinaryMessenger);
      final before = await startNotifications(from: null);
      await before.show(CallsPage.cadernosFinished);
      final install = FakeInstall(build: 'b2');
      final frame = ClosingFrame();
      final backend = callsBackend();
      await startB1(tester, install: install, frame: frame, backend: backend);
      frame.close();
      await tester.pump(renewsAfter);
      await settle(tester);
      final next = await startNext(
        tester,
        install: install,
        backend: backend,
        notifications: await startNotifications(from: null),
      );

      windows.click(openedPayload(CallsPage.cadernosFinished));
      await settle(tester);

      expect(next.closed.value, isFalse);
      expect(
        containerOf(tester).read(openChatIdProvider),
        ChatState.cadernos.id,
      );
    },
  );
}
