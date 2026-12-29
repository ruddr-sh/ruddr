import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';
import 'package:ruddr_flutter/src/shell/windows_package.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/clock_icon.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/handed_view.dart' show closeRuddr;
import '../support/motion.dart';
import '../support/windows_notifications.dart';
import 'goes_on_closed_test.dart' show pressClose, startByTheClock;

// The identity the calls' Windows notifications answer to (A406;
// platform.md, *How people get it*): the package's, for an app that runs
// from one, as the Microsoft Store installs it, else the app's own, the one
// they had before; and a click that starts the app, as one in the
// notification centre once it has gone.

/// Ruddr's package, as the Store would name it.
const package = WindowsPackage('LemonSoftware.Ruddr_8wekyb3d8bbwe!Ruddr');

/// The app's notifications as `main` starts them on Windows, in [from], the
/// package it runs from, or none.
Future<WindowsNotifications> startNotifications({
  required WindowsPackage? from,
}) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.windows;
  try {
    final started = await WindowsNotifications.start(
      icon: r'C:\Ruddr\app_icon.ico',
      package: from,
    );
    return started ?? (throw StateError('Windows refused the app'));
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

void main() {
  late FakeWindowsToasts windows;

  setUp(() {
    windows = FakeWindowsToasts(
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger,
    );
  });

  testWidgets(
    "Given Observações's check, Search's decision and Retry fix's Allow? notified while Ruddr is closed to the desktop's corner, "
    'when Ruddr reopens there and the check is settled on the phone, '
    'then Windows keeps the decision and the Allow? alone.',
    (tester) async {
      final backend = callsBackend();
      await startByTheClock(
        tester,
        frame: ClosingFrame(),
        icon: FakeClockIcon(),
        backend: backend,
        notifications: await startNotifications(from: package),
      );
      await pressClose(tester);
      await deliverCall(
        tester,
        backend,
        shownAs(CallsPage.screenCheck, CallShow.notification),
      );
      await deliverCall(tester, backend, CallsPage.searchDecision);
      await deliverCall(
        tester,
        backend,
        shownAs(CallsPage.retryPush, CallShow.notification),
      );
      final beforeReopen = windows.showing.map((toast) => toast.$2).toList();

      await closeRuddr(tester);
      await startByTheClock(
        tester,
        frame: ClosingFrame(closed: true),
        icon: FakeClockIcon(),
        backend: backend,
        notifications: await startNotifications(from: package),
      );
      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);

      expect(beforeReopen, ['41', '42', '43']);
      expect(windows.showing.map((toast) => toast.$2), ['42', '43']);
    },
  );

  group(
    'Given Ruddr run from its package, LemonSoftware.Ruddr_8wekyb3d8bbwe!Ruddr to Windows,',
    () {
      late WindowsNotifications notifications;

      setUp(() async {
        notifications = await startNotifications(from: package);
      });

      test("when Search's decision, call 42, calls in a notification, "
          "then Windows shows it under the package's ID.", () async {
        await notifications.show(CallsPage.searchDecision);

        expect(windows.showing, [
          ('LemonSoftware.Ruddr_8wekyb3d8bbwe!Ruddr', '42'),
        ]);
      });

      test("when Search's decision calls, then no longer waits, "
          'then no notification of it is left.', () async {
        await notifications.show(CallsPage.searchDecision);
        await notifications.remove(CallsPage.searchDecision.id);

        expect(windows.showing, isEmpty);
      });
    },
  );

  test(
    'Given Ruddr installed as a package, LemonSoftware.Ruddr_8wekyb3d8bbwe!Ruddr to Windows, '
    'when it starts, '
    "then Windows gives it the clicks on that ID's notifications.",
    () async {
      await startNotifications(from: package);

      expect(windows.registered, 'LemonSoftware.Ruddr_8wekyb3d8bbwe!Ruddr');
    },
  );

  group('Given Ruddr run with no package,', () {
    late WindowsNotifications notifications;

    setUp(() async {
      notifications = await startNotifications(from: null);
    });

    test("when Search's decision, call 42, calls in a notification, "
        "then Windows shows it under the app's own ID.", () async {
      await notifications.show(CallsPage.searchDecision);

      expect(windows.showing, [
        ('io.github.marcelomendoncasoares.ruddr', '42'),
      ]);
    });
  });

  testWidgets(
    "Given Ruddr started from its package by a click on Observações's check in the notification centre, "
    'when its window starts, '
    "then Observações's chat opens with its check in the side panel.",
    (tester) async {
      final notifications = await startNotifications(from: package);
      windows.click(
        '{"call":"41","type":"decision","chatId":"${ChatState.observacoes.id.value}","decisionId":"${DecisionsPage.screenCheck.id.value}"}',
      );

      await pumpApp(
        tester,
        backend: callsBackend(),
        frame: FakeFrame(),
        clock: drawingClock(CallsPage.at),
        overrides: [
          systemNotificationsProvider.overrideWithValue(notifications),
        ],
      );
      await tester.pump();
      await tester.pump(motionLimit);

      final container = containerOf(tester);
      expect(container.read(openChatIdProvider), ChatState.observacoes.id);
      expect(
        container.read(sidePanelProvider).decision,
        DecisionsPage.screenCheck.id,
      );
    },
  );
}
