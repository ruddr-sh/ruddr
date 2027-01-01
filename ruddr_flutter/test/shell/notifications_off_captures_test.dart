import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/mac_notifications.dart';
import 'package:ruddr_flutter/src/shell/notifications_off.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/mac_notifications.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show settle;
import '../support/notifications_off.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart';

// Captures of a device whose notifications are off (A599), which no page
// draws, for the coordinator to look at: Home's foot and Machine's sheet on
// the phone, and the window's foot and Machine's panel on a Mac.

final _onAMac = TargetPlatformVariant.only(TargetPlatform.macOS);

/// The chats at rest, Search's agent having called you at 14:26.
FakeBackend _calledBackend() => FakeBackend(
  chats: [
    for (final chat in ChatState.atRest)
      chat.id == ChatState.search.id
          ? chat.copyWith(forYouAt: DateTime(2026, 11, 6, 14, 26))
          : chat,
  ],
  machine: MachinePage.drawn,
);

/// What a device keeps whose Ruddr was put away at 14:21.
KeptOff _awaySince() => KeptOff(OffKept(away: DateTime(2026, 11, 6, 14, 21)));

/// Home on a phone whose notifications are off, in [brightness], opened at
/// 14:31.
Future<void> _showPhoneOff(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showPhone(
    tester,
    _calledBackend(),
    overrides: [
      pushProvider.overrideWithValue(FakePush()..shows = false),
      ..._awaySince().overrides,
    ],
  );
  await settle(tester);
}

/// Ruddr's window on a Mac whose notifications are off, in [brightness],
/// opened at 14:31, [window] its size when given.
Future<void> _showMacOff(
  WidgetTester tester,
  Brightness brightness, {
  Size? window,
}) async {
  setSystemBrightness(tester, brightness);
  FakeMacNotifications(tester.binding.defaultBinaryMessenger, allowed: false);
  final notifications = await MacNotifications.start(front: () => true);
  await showDesktop(
    tester,
    _calledBackend(),
    window: window,
    frame: FakeFrame(lights: 79),
    overrides: [
      systemNotificationsProvider.overrideWithValue(notifications),
      ..._awaySince().overrides,
    ],
  );
  await deliver(tester);
  await settle(tester);
}

void main() {
  group(
    'Given a phone whose notifications are off, Search having called you,',
    () {
      testWidgets('when Home is captured in the light theme, '
          'then the capture is the size of a phone drawing.', (tester) async {
        await _showPhoneOff(tester, Brightness.light);

        final size = await captureWindow(tester, 'off-phone-home.light');

        expect(size, phoneDrawing);
      });

      testWidgets('when Home is captured in the dark theme, '
          'then the capture is the size of a phone drawing.', (tester) async {
        await _showPhoneOff(tester, Brightness.dark);

        final size = await captureWindow(tester, 'off-phone-home.dark');

        expect(size, phoneDrawing);
      });

      testWidgets(
        "when Machine's sheet opens in the light theme and is captured, "
        'then the capture is the size of a phone drawing.',
        (tester) async {
          await _showPhoneOff(tester, Brightness.light);
          await openMachineSheet(tester);

          final size = await captureWindow(tester, 'off-phone-machine.light');

          expect(size, phoneDrawing);
        },
      );

      testWidgets(
        "when Machine's sheet opens in the dark theme and is captured, "
        'then the capture is the size of a phone drawing.',
        (tester) async {
          await _showPhoneOff(tester, Brightness.dark);
          await openMachineSheet(tester);

          final size = await captureWindow(tester, 'off-phone-machine.dark');

          expect(size, phoneDrawing);
        },
      );
    },
  );

  group(
    'Given a Mac whose notifications are off, Search having called you,',
    () {
      testWidgets('when the window is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        await _showMacOff(tester, Brightness.light);

        final size = await captureWindow(tester, 'off-mac.light');

        expect(size, desktopDrawing);
      }, variant: _onAMac);

      testWidgets('when the window is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        await _showMacOff(tester, Brightness.dark);

        final size = await captureWindow(tester, 'off-mac.dark');

        expect(size, desktopDrawing);
      }, variant: _onAMac);

      testWidgets('when Machine opens in the light theme and is captured, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        await _showMacOff(tester, Brightness.light);
        await openMachinePanel(tester, findGlyph(Glyphs.ram));

        final size = await captureWindow(tester, 'off-mac-machine.light');

        expect(size, desktopDrawing);
      }, variant: _onAMac);

      testWidgets('when Machine opens in the dark theme and is captured, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        await _showMacOff(tester, Brightness.dark);
        await openMachinePanel(tester, findGlyph(Glyphs.ram));

        final size = await captureWindow(tester, 'off-mac-machine.dark');

        expect(size, desktopDrawing);
      }, variant: _onAMac);

      testWidgets(
        'when a window 400 points wide is captured in the light theme, '
        'then the capture is that size.',
        (tester) async {
          await _showMacOff(
            tester,
            Brightness.light,
            window: const Size(400, 800),
          );

          final size = await captureWindow(tester, 'off-mac-narrow.light');

          expect(size, const Size(400, 800));
        },
        variant: _onAMac,
      );
    },
  );
}
