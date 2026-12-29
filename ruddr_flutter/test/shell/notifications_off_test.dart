import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart' show CallShow;
import 'package:ruddr_flutter/src/shell/mac_notifications.dart';
import 'package:ruddr_flutter/src/shell/notifications_off.dart' show OffKept;
import 'package:ruddr_flutter/src/shell/startup.dart' show FootLineView;
import 'package:ruddr_flutter/src/shell/system_notifications.dart';
import 'package:ruddr_flutter/src/shell/system_settings.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/calls.dart' show CallsPage, shownAs;
import '../support/disk_trouble.dart';
import '../support/fixtures.dart';
import '../support/mac_notifications.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/notifications_off.dart';
import '../support/threads.dart' show iconNamed;
import '../support/windows_notifications.dart';
import 'package_notifications_test.dart' show startNotifications;

// A computer whose notifications are off (A599): Machine has a row while
// they are, on a Mac as macOS tells it and on Windows as Windows does, and
// the window's foot says it once something called you behind the window.

final _onAMac = TargetPlatformVariant.only(TargetPlatform.macOS);
final _onWindows = TargetPlatformVariant.only(TargetPlatform.windows);

/// The foot's line.
const lineWords = 'Notifications are off: what waited is here';

/// [hour]:[minute] on the day the drawings read the machine, at 14:31, which
/// every test here starts at.
DateTime _at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// How many lines read [words] in sight.
int inSight(String words) => find
    .textContaining(words, findRichText: true)
    .hitTestable()
    .evaluate()
    .length;

/// What [finder] finds in the window's foot's line.
Finder inFootLine(Finder finder) =>
    find.descendant(of: find.byType(FootLineView), matching: finder);

/// The app's window on [backend], behind another app, with [notifications],
/// what its [settings] open, and what it [kept] of them, when given.
Future<FakeFrame> showBehind(
  WidgetTester tester,
  FakeBackend backend,
  SystemNotifications notifications, {
  OpenedSettings? settings,
  KeptOff? kept,
}) async {
  final frame = FakeFrame(focused: false);
  await showDesktop(
    tester,
    backend,
    frame: frame,
    overrides: [
      systemNotificationsProvider.overrideWithValue(notifications),
      ?settings?.override,
      ...?kept?.overrides,
    ],
  );
  return frame;
}

/// Comes to the window, and lets what it says come.
Future<void> comeTo(WidgetTester tester, FakeFrame frame) async {
  frame.focused.value = true;
  await deliver(tester);
  await settle(tester);
}

/// The Mac's notifications as `main` starts them.
Future<MacNotifications> _onMac() async =>
    (await MacNotifications.start(front: () => false))!;

void main() {
  late FakeBackend backend;

  setUp(
    () => backend = FakeBackend(
      chats: ChatState.atRest,
      machine: MachinePage.drawn,
    ),
  );

  group(
    "Given Ruddr behind another app on a Mac where you refused its notifications,",
    () {
      late FakeMacNotifications mac;

      setUp(
        () => mac = FakeMacNotifications(
          TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger,
          allowed: false,
        ),
      );

      testWidgets("when you come to it and open Machine, "
          'then its row says they are off on this Mac.', (tester) async {
        final frame = await showBehind(tester, backend, await _onMac());

        await comeTo(tester, frame);
        await openMachinePanel(tester, findGlyph(Glyphs.ram));

        expect(inSight('Notifications are off on this Mac'), 1);
      }, variant: _onAMac);

      testWidgets(
        "when Search's agent calls you at 14:36 and you come to it at 14:41, "
        "then the window's foot says they are off.",
        (tester) async {
          final frame = await showBehind(tester, backend, await _onMac());

          await callsYou(tester, backend, ChatState.search.id, at: _at(14, 36));
          await tester.pump(const Duration(minutes: 10));
          await comeTo(tester, frame);

          expect(inFootLine(find.text(lineWords)), findsOneWidget);
        },
        variant: _onAMac,
      );

      testWidgets(
        'when it was away since 14:21, Search called you at 14:26, a new version took its place at 14:31 and you come to it at 14:41, '
        "then the window's foot says they are off.",
        (tester) async {
          backend.chats = [
            for (final chat in backend.chats)
              chat.id == ChatState.search.id
                  ? chat.copyWith(forYouAt: _at(14, 26))
                  : chat,
          ];
          final frame = await showBehind(
            tester,
            backend,
            await _onMac(),
            kept: KeptOff(OffKept(away: _at(14, 21))),
          );

          await tester.pump(const Duration(minutes: 10));
          await comeTo(tester, frame);

          expect(inFootLine(find.text(lineWords)), findsOneWidget);
        },
        variant: _onAMac,
      );

      testWidgets('when nothing calls you and you come to it at 14:41, '
          "then the window's foot says nothing.", (tester) async {
        final frame = await showBehind(tester, backend, await _onMac());

        await tester.pump(const Duration(minutes: 10));
        await comeTo(tester, frame);

        expect(find.byType(FootLineView), findsNothing);
      }, variant: _onAMac);

      testWidgets(
        "when Search calls you, you come to it and click the foot's Open Settings, "
        "then Ruddr's notifications open in the Mac's settings.",
        (tester) async {
          final frame = await showBehind(tester, backend, await _onMac());
          await callsYou(tester, backend, ChatState.search.id, at: _at(14, 36));
          await tester.pump(const Duration(minutes: 10));
          await comeTo(tester, frame);

          await tester.tap(inFootLine(find.text('Open Settings')));
          await tester.pump();

          expect(mac.settingsOpened, 1);
        },
        variant: _onAMac,
      );

      testWidgets(
        'when Search calls you, you come to it, turn them on in System Settings and come back, '
        "then the window's foot says nothing, with nothing clicked.",
        (tester) async {
          final frame = await showBehind(tester, backend, await _onMac());
          await callsYou(tester, backend, ChatState.search.id, at: _at(14, 36));
          await tester.pump(const Duration(minutes: 10));
          await comeTo(tester, frame);
          final before = find.byType(FootLineView).evaluate().length;

          frame.focused.value = false;
          await deliver(tester);
          mac.turn(on: true);
          await comeTo(tester, frame);

          expect(
            (
              before: before,
              after: find.byType(FootLineView).evaluate().length,
            ),
            (before: 1, after: 0),
          );
        },
        variant: _onAMac,
      );

      testWidgets(
        "when Search calls you, you come to it and click the foot's ×, "
        "then the window's foot says nothing.",
        (tester) async {
          final frame = await showBehind(tester, backend, await _onMac());
          await callsYou(tester, backend, ChatState.search.id, at: _at(14, 36));
          await tester.pump(const Duration(minutes: 10));
          await comeTo(tester, frame);

          await tester.tap(inFootLine(iconNamed('Close')));
          await settle(tester);

          expect(find.byType(FootLineView), findsNothing);
        },
        variant: _onAMac,
      );

      testWidgets(
        "when Search calls you, you come to it and its server's disk takes no writes, "
        "then the window's foot says that alone.",
        (tester) async {
          final frame = await showBehind(tester, backend, await _onMac());
          await callsYou(tester, backend, ChatState.search.id, at: _at(14, 36));
          await tester.pump(const Duration(minutes: 10));
          await comeTo(tester, frame);

          await tellDisk(tester, backend, DiskState.refuses);
          await settle(tester);

          expect(
            (disk: inSight(diskRefusesWords), off: inSight(lineWords)),
            (disk: 1, off: 0),
          );
        },
        variant: _onAMac,
      );
    },
  );

  group('Given Ruddr behind another app on a Mac that never asked,', () {
    late FakeMacNotifications mac;

    setUp(
      () => mac = FakeMacNotifications(
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger,
      ),
    );

    testWidgets('when you come to it and open Machine, '
        'then nothing in it speaks of them, and macOS asks nothing.', (
      tester,
    ) async {
      final frame = await showBehind(tester, backend, await _onMac());

      await comeTo(tester, frame);
      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      expect(
        (says: inSight('Notifications'), asked: mac.asked),
        (says: 0, asked: 0),
      );
    }, variant: _onAMac);

    testWidgets(
      "when Observações's check calls at 14:36, you refuse as macOS asks and come to it at 14:41, "
      "then the window's foot says they are off.",
      (tester) async {
        final frame = await showBehind(tester, backend, await _onMac());

        await callsYou(
          tester,
          backend,
          ChatState.observacoes.id,
          at: _at(14, 36),
        );
        backend.call(shownAs(CallsPage.screenCheck, CallShow.notification));
        await deliver(tester);
        mac.answer(allow: false);
        await tester.pump(const Duration(minutes: 10));
        await comeTo(tester, frame);

        expect(inFootLine(find.text(lineWords)), findsOneWidget);
      },
      variant: _onAMac,
    );
  });

  group('Given Ruddr behind another app on Windows,', () {
    late FakeWindowsToasts windows;
    late SystemNotifications notifications;

    setUp(() async {
      windows = FakeWindowsToasts(
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger,
      );
      notifications = await startNotifications(from: null);
    });

    testWidgets("when its notifications are off there and you open Machine, "
        'then its row says they are off on this PC.', (tester) async {
      windows.notifies = false;
      final frame = await showBehind(tester, backend, notifications);

      await comeTo(tester, frame);
      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      expect(inSight('Notifications are off on this PC'), 1);
    }, variant: _onWindows);

    testWidgets(
      "when its notifications are off there and Machine's Open Settings is clicked, "
      "then Windows' settings of them open.",
      (tester) async {
        windows.notifies = false;
        final settings = OpenedSettings();
        final frame = await showBehind(
          tester,
          backend,
          notifications,
          settings: settings,
        );
        await comeTo(tester, frame);
        await openMachinePanel(tester, findGlyph(Glyphs.ram));

        await tapInMachine(tester, find.text('Open Settings'));

        expect(settings.parts, [SettingsPart.notifications]);
      },
      variant: _onWindows,
    );

    testWidgets('when Windows does not know its ID yet and you open Machine, '
        'then nothing in it speaks of them.', (tester) async {
      windows.notifies = null;
      final frame = await showBehind(tester, backend, notifications);

      await comeTo(tester, frame);
      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      expect(inSight('Notifications'), 0);
    }, variant: _onWindows);
  });
}
