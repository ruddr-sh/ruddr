import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/phone/qr_scanner.dart';
import 'package:ruddr_flutter/src/shell/system_settings.dart';

import '../support/captures.dart';
import '../support/motion.dart';
import '../support/pair_with_pc.dart';
import '../support/system.dart';

final _scan = find.text('Scan the code');
final _ready = find.text('Point at the code in Pair a phone');
final _denied = find.text("Ruddr can't use the camera");
final _missing = find.text('This phone has no camera');
final _busy = find.text('Another app is using the camera');
final _didNotStart = find.text("The camera didn't start");
final _settings = find.text('Open Settings');
final _manual = find.text('Type it instead');

Future<void> _scanCode(WidgetTester tester) async {
  await tapAndSlide(tester, _scan);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Given an Android phone in the light theme whose owner can still refuse the camera, '
    'when Scan the code is tapped and its permission refused, '
    'then the square says the camera is refused with Open Settings and the manual route below (A594).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final camera = PhoneCamera(
        tester,
        present: true,
        allowed: false,
        permissionAnswers: [false],
        afterOpening: ScanCamera.ready,
      );
      await showPairingPhone(tester, unpairedPhone());

      await _scanCode(tester);
      await captureWindow(tester, 'scan-camera-refused.android.light');

      final square = tester.getRect(find.byType(ScanSquare));
      expect(square.contains(tester.getCenter(_denied)), isTrue);
      expect(square.contains(tester.getCenter(_settings)), isTrue);
      expect(tester.getTopLeft(_manual).dy, greaterThan(square.bottom));
      expect(_ready, findsNothing);
      expect(camera.dialogues, 1);
    },
    variant: TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'Given an Android phone in the dark theme whose camera permission can no longer be asked for, '
    'when Scan the code is tapped, '
    'then the square says the camera is refused with Open Settings and the manual route below (A594).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final camera = PhoneCamera(
        tester,
        present: true,
        allowed: false,
        permissionAnswers: [],
        afterOpening: ScanCamera.ready,
      );
      await showPairingPhone(tester, unpairedPhone());

      await _scanCode(tester);
      await captureWindow(tester, 'scan-camera-refused.android.dark');

      final square = tester.getRect(find.byType(ScanSquare));
      expect(square.contains(tester.getCenter(_denied)), isTrue);
      expect(square.contains(tester.getCenter(_settings)), isTrue);
      expect(tester.getTopLeft(_manual).dy, greaterThan(square.bottom));
      expect(_ready, findsNothing);
      expect(camera.dialogues, 0);
    },
    variant: TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'Given an iPhone in the light theme whose owner can still refuse the camera, '
    'when Scan the code is tapped and its permission refused, '
    'then the square says the camera is refused with Open Settings and the manual route below (A594).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final camera = PhoneCamera(
        tester,
        present: true,
        allowed: false,
        permissionAnswers: [false],
        afterOpening: ScanCamera.ready,
      );
      await showPairingPhone(tester, unpairedPhone());

      await _scanCode(tester);
      await captureWindow(tester, 'scan-camera-refused.ios.light');

      final square = tester.getRect(find.byType(ScanSquare));
      expect(square.contains(tester.getCenter(_denied)), isTrue);
      expect(square.contains(tester.getCenter(_settings)), isTrue);
      expect(tester.getTopLeft(_manual).dy, greaterThan(square.bottom));
      expect(_ready, findsNothing);
      expect(camera.dialogues, 1);
    },
    variant: TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets(
    'Given an iPhone in the dark theme whose camera permission can no longer be asked for, '
    'when Scan the code is tapped, '
    'then the square says the camera is refused with Open Settings and the manual route below (A594).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final camera = PhoneCamera(
        tester,
        present: true,
        allowed: false,
        permissionAnswers: [],
        afterOpening: ScanCamera.ready,
      );
      await showPairingPhone(tester, unpairedPhone());

      await _scanCode(tester);
      await captureWindow(tester, 'scan-camera-refused.ios.dark');

      final square = tester.getRect(find.byType(ScanSquare));
      expect(square.contains(tester.getCenter(_denied)), isTrue);
      expect(square.contains(tester.getCenter(_settings)), isTrue);
      expect(tester.getTopLeft(_manual).dy, greaterThan(square.bottom));
      expect(_ready, findsNothing);
      expect(camera.dialogues, 0);
    },
    variant: TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets(
    'Given an Android phone in the dark theme whose camera is refused for good, '
    'when its owner opens Settings from Scan and returns after allowing the camera, '
    'then the camera pairs by the code without another tap on Scan (A594).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final camera = PhoneCamera(
        tester,
        present: true,
        allowed: false,
        permissionAnswers: [],
        afterOpening: ScanCamera.ready,
      );
      final opened = <SettingsPart>[];
      final backend = unpairedPhone();
      await showPairingPhone(
        tester,
        backend,
        overrides: [
          openSettingsProvider.overrideWithValue((part) async {
            opened.add(part);
            await moveAppTo(tester, AppLifecycleState.paused);
          }),
        ],
      );
      await _scanCode(tester);

      await tester.tap(_settings);
      camera.allowed = true;
      await moveAppTo(tester, AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      final showedPrompt = _ready.evaluate().length;
      camera.reads(studioQr().payload);
      await tester.pumpAndSettle();

      expect(opened, [SettingsPart.camera]);
      expect(showedPrompt, 1);
      expect(backend.pairedOnWiFi, [studioQr()]);
    },
    variant: TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'Given an iPhone in the light theme whose camera is refused for good, '
    'when its owner opens Settings from Scan and returns after allowing the camera, '
    'then the camera pairs by the code without another tap on Scan (A594).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final camera = PhoneCamera(
        tester,
        present: true,
        allowed: false,
        permissionAnswers: [],
        afterOpening: ScanCamera.ready,
      );
      final opened = <SettingsPart>[];
      final backend = unpairedPhone();
      await showPairingPhone(
        tester,
        backend,
        overrides: [
          openSettingsProvider.overrideWithValue((part) async {
            opened.add(part);
            await moveAppTo(tester, AppLifecycleState.paused);
          }),
        ],
      );
      await _scanCode(tester);

      await tester.tap(_settings);
      camera.allowed = true;
      await moveAppTo(tester, AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      final showedPrompt = _ready.evaluate().length;
      camera.reads(studioQr().payload);
      await tester.pumpAndSettle();

      expect(opened, [SettingsPart.camera]);
      expect(showedPrompt, 1);
      expect(backend.pairedOnWiFi, [studioQr()]);
    },
    variant: TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets(
    'Given an Android phone in the light theme with no camera, '
    'when Scan the code is tapped, '
    'then the square says there is no camera and leaves Type it below (A594).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final camera = PhoneCamera(
        tester,
        present: false,
        allowed: false,
        permissionAnswers: [true],
        afterOpening: ScanCamera.ready,
      );
      await showPairingPhone(tester, unpairedPhone());

      await _scanCode(tester);
      await captureWindow(tester, 'scan-camera-missing.android.light');

      final square = tester.getRect(find.byType(ScanSquare));
      expect(square.contains(tester.getCenter(_missing)), isTrue);
      expect(tester.getTopLeft(_manual).dy, greaterThan(square.bottom));
      expect(_settings, findsNothing);
      expect(_ready, findsNothing);
      expect(camera.dialogues, 0);
    },
    variant: TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'Given an iPhone in the dark theme with no camera, '
    'when Scan the code is tapped, '
    'then the square says there is no camera and leaves Type it below (A594).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final camera = PhoneCamera(
        tester,
        present: false,
        allowed: false,
        permissionAnswers: [true],
        afterOpening: ScanCamera.ready,
      );
      await showPairingPhone(tester, unpairedPhone());

      await _scanCode(tester);
      await captureWindow(tester, 'scan-camera-missing.ios.dark');

      final square = tester.getRect(find.byType(ScanSquare));
      expect(square.contains(tester.getCenter(_missing)), isTrue);
      expect(tester.getTopLeft(_manual).dy, greaterThan(square.bottom));
      expect(_settings, findsNothing);
      expect(_ready, findsNothing);
      expect(camera.dialogues, 0);
    },
    variant: TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets(
    'Given an Android phone in the dark theme whose camera another app holds, '
    'when Scan opens and that app releases the camera, '
    'then Scan explains the wait and points at the code once it can scan (A594).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final camera = PhoneCamera(
        tester,
        present: true,
        allowed: true,
        permissionAnswers: [],
        afterOpening: ScanCamera.busy,
      );
      await showPairingPhone(tester, unpairedPhone());

      await _scanCode(tester);
      await captureWindow(tester, 'scan-camera-busy.android.dark');
      final wasBusy = _busy.evaluate().length;
      final couldOpenSettings = _settings.evaluate().isNotEmpty;
      final offeredTyping = _manual.evaluate().length;
      final wasPrompting = _ready.evaluate().isNotEmpty;
      camera.reports(ScanCamera.ready);
      await tester.pumpAndSettle();

      expect(wasBusy, 1);
      expect(couldOpenSettings, isFalse);
      expect(offeredTyping, 1);
      expect(wasPrompting, isFalse);
      expect(_busy, findsNothing);
      expect(_ready, findsOneWidget);
    },
    variant: TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'Given an iPhone in the light theme whose camera another app holds, '
    'when Scan opens and that app releases the camera, '
    'then Scan explains the wait and points at the code once it can scan (A594).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final camera = PhoneCamera(
        tester,
        present: true,
        allowed: true,
        permissionAnswers: [],
        afterOpening: ScanCamera.busy,
      );
      await showPairingPhone(tester, unpairedPhone());

      await _scanCode(tester);
      await captureWindow(tester, 'scan-camera-busy.ios.light');
      final wasBusy = _busy.evaluate().length;
      final couldOpenSettings = _settings.evaluate().isNotEmpty;
      final offeredTyping = _manual.evaluate().length;
      final wasPrompting = _ready.evaluate().isNotEmpty;
      camera.reports(ScanCamera.ready);
      await tester.pumpAndSettle();

      expect(wasBusy, 1);
      expect(couldOpenSettings, isFalse);
      expect(offeredTyping, 1);
      expect(wasPrompting, isFalse);
      expect(_busy, findsNothing);
      expect(_ready, findsOneWidget);
    },
    variant: TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets(
    'Given an Android phone whose camera its owner has refused once, '
    'when Ruddr returns to the foreground and the owner then opens Scan again and allows it, '
    'then Scan asks again only on that second visit and opens the camera (A594).',
    (tester) async {
      final camera = PhoneCamera(
        tester,
        present: true,
        allowed: false,
        permissionAnswers: [false, true],
        afterOpening: ScanCamera.ready,
      );
      await showPairingPhone(tester, unpairedPhone());
      await _scanCode(tester);

      await moveAppTo(tester, AppLifecycleState.paused);
      await moveAppTo(tester, AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      final dialoguesOnReturn = camera.dialogues;
      final semantics = tester.ensureSemantics();
      try {
        await tester.pump();
        await tapAndSlide(tester, find.bySemanticsLabel('Back'));
      } finally {
        semantics.dispose();
      }
      await _scanCode(tester);

      expect(dialoguesOnReturn, 1);
      expect(camera.dialogues, 2);
      expect(_ready, findsOneWidget);
    },
    variant: TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'Given an Android phone whose camera access check passes but whose scanner finds no rear camera, '
    'when Scan the code is tapped, '
    'then the square says there is no camera and leaves Type it below (A594).',
    (tester) async {
      PhoneCamera(
        tester,
        present: true,
        allowed: true,
        permissionAnswers: [],
        afterOpening: ScanCamera.ready,
        startError: 'MOBILE_SCANNER_NO_CAMERA_ERROR',
      );
      await showPairingPhone(tester, unpairedPhone());

      await _scanCode(tester);

      final square = tester.getRect(find.byType(ScanSquare));
      expect(square.contains(tester.getCenter(_missing)), isTrue);
      expect(tester.getTopLeft(_manual).dy, greaterThan(square.bottom));
      expect(_settings, findsNothing);
      expect(_ready, findsNothing);
    },
    variant: TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    "Given an iPhone whose scanner fails on its first start, "
    'when Scan opens and the owner comes back after the camera recovers, '
    'then Scan explains the failed start above Type it and resumes scanning on return (A594).',
    (tester) async {
      await moveAppTo(tester, AppLifecycleState.resumed);
      final camera = PhoneCamera(
        tester,
        present: true,
        allowed: true,
        permissionAnswers: [],
        afterOpening: ScanCamera.ready,
        startError: 'MOBILE_SCANNER_GENERIC_ERROR',
      );
      await showPairingPhone(tester, unpairedPhone());

      await _scanCode(tester);
      final square = tester.getRect(find.byType(ScanSquare));
      final failedInSquare =
          _didNotStart.tryEvaluate() &&
          square.contains(tester.getCenter(_didNotStart));
      final manualBelow = tester.getTopLeft(_manual).dy > square.bottom;
      final settingsShown = _settings.tryEvaluate();
      final readyWhileFailed = _ready.tryEvaluate();
      await moveAppTo(tester, AppLifecycleState.paused);
      camera.startError = null;
      await moveAppTo(tester, AppLifecycleState.resumed);
      await framesUntilFound(tester, _ready);
      await settle(tester);

      expect(failedInSquare, isTrue);
      expect(manualBelow, isTrue);
      expect(settingsShown, isFalse);
      expect(readyWhileFailed, isFalse);
      expect(_didNotStart, findsNothing);
      expect(_ready, findsOneWidget);
    },
    variant: TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets('Given an open Scan screen whose camera another app takes, '
      'when the interruption arrives, '
      'then the busy words fade in and settle within motion’s limit.', (
    tester,
  ) async {
    await moveAppTo(tester, AppLifecycleState.resumed);
    final camera = PhoneCamera(
      tester,
      present: true,
      allowed: true,
      permissionAnswers: [],
      afterOpening: ScanCamera.ready,
    );
    await showPairingPhone(tester, unpairedPhone());
    await _scanCode(tester);
    final wasReady = _ready.evaluate().length;

    camera.reports(ScanCamera.busy);
    // Deliver the platform event before measuring its first frame.
    await tester.idle();
    await tester.pump();
    final animating = tester.hasRunningAnimations;
    await tester.pump(midMotion);
    final opacity = opacityOf(tester, _busy);
    await tester.pump(motionLimit - midMotion);

    expect(wasReady, 1);
    expect(animating, isTrue);
    expect(opacity, allOf(greaterThan(0), lessThan(1)));
    expect(opacityOf(tester, _busy), 1);
    expect(_ready, findsNothing);
  });

  testWidgets(
    'Given an open Scan screen with reduced motion whose camera another app takes, '
    'when the interruption arrives, '
    'then the busy words replace the scanning instruction in one frame.',
    (tester) async {
      setReducedMotion(tester);
      await moveAppTo(tester, AppLifecycleState.resumed);
      final camera = PhoneCamera(
        tester,
        present: true,
        allowed: true,
        permissionAnswers: [],
        afterOpening: ScanCamera.ready,
      );
      await showPairingPhone(tester, unpairedPhone());
      await _scanCode(tester);
      final wasReady = _ready.evaluate().length;

      camera.reports(ScanCamera.busy);
      await tester.idle();
      await tester.pump();

      expect(wasReady, 1);
      expect(opacityOf(tester, _busy), 1);
      expect(tester.hasRunningAnimations, isFalse);
      expect(_ready, findsNothing);
    },
  );
}
