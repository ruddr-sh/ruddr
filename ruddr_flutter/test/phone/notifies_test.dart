import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/phone/push.dart';

import '../support/android_notifications.dart';
import '../support/firebase.dart';
import '../support/ios_notifications.dart';

// Whether a phone shows what calls you, as its system tells its push (A599):
// by the app's own switch and the Calls channel's on Android, and by what an
// iPhone lets the app show; and what each asks again once you refused.

/// The phone's push, started as a paired launch starts it, its permission
/// asked as the app asks it then.
Future<Push> _startedPush() async {
  final push = await FirebasePushStarts(
    KeychainTokens(),
    PushIdentity(),
  ).start();
  await push!.askPermission();
  return push;
}

/// An iPhone's settings of the app, as iOS numbers them: 1 for what's on, 0
/// for what's off.
Map<String, int> _iPhone({
  required int allowed,
  int banners = 0,
  int lockScreen = 0,
  int centre = 0,
}) => {
  'authorizationStatus': allowed,
  'alert': banners,
  'lockScreen': lockScreen,
  'notificationCenter': centre,
};

void main() {
  late TestDefaultBinaryMessenger messenger;

  setUp(() {
    messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    FlutterSecureStorage.setMockInitialValues({});
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  /// Android's notifications under [permission], behind Ruddr's push.
  FakeAndroidNotifications onAndroid(AndroidPermission permission) {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    FakeFirebase(messenger);
    return FakeAndroidNotifications(messenger, permission: permission);
  }

  /// An iPhone's, its [settings] as iOS has them.
  void onIPhone(Map<String, int> settings) {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    IOSFlutterLocalNotificationsPlugin.registerWith();
    FakeIOSNotifications(messenger);
    FakeFirebase(messenger).settings = settings;
  }

  test('Given an Android phone that never asked, '
      'when Ruddr starts and you refuse, '
      'then it shows nothing that calls you.', () async {
    final permission = AndroidPermission()..answers.add(false);
    onAndroid(permission);

    final push = await _startedPush();

    expect(await push.notifies(), isFalse);
  });

  test('Given an Android phone that never asked, '
      'when Ruddr has not asked it yet, '
      'then it does not say whether it shows what calls you.', () async {
    onAndroid(AndroidPermission());

    final push = await FirebasePushStarts(
      KeychainTokens(),
      PushIdentity(),
    ).start();

    expect(await push!.notifies(), isNull);
  });

  group('Given an Android phone where you refused once,', () {
    late AndroidPermission permission;

    setUp(() {
      permission = AndroidPermission(refusals: 1);
      onAndroid(permission);
    });

    test(
      'when Ruddr starts again, '
      'then Android asks nothing, its second time kept for Open Settings.',
      () async {
        await _startedPush();

        expect(permission.asked, 0);
      },
    );

    test('when Open Settings has Android ask again and you allow it, '
        'then it shows what calls you.', () async {
      permission.answers.add(true);
      final push = await _startedPush();

      final asked = await push.askAgain();

      expect(
        (asked: asked, shows: await push.notifies()),
        (asked: true, shows: true),
      );
    });

    test('when Open Settings has Android ask again and you refuse it, '
        'then it asks no third time.', () async {
      permission.answers.add(false);
      final push = await _startedPush();
      await push.askAgain();

      final asked = await push.askAgain();

      expect((asked: asked, times: permission.asked), (asked: false, times: 1));
    });
  });

  test('Given an Android phone where you allowed them, '
      "when you turned its Calls channel off, "
      'then it shows nothing that calls you.', () async {
    onAndroid(AndroidPermission(allowed: true)..importance = 0);

    final push = await _startedPush();

    expect(await push.notifies(), isFalse);
  });

  test('Given an Android phone where you allowed them, '
      'when you made its Calls channel silent, '
      'then it shows what calls you still.', () async {
    onAndroid(AndroidPermission(allowed: true)..importance = 2);

    final push = await _startedPush();

    expect(await push.notifies(), isTrue);
  });

  test('Given an iPhone where you refused them, '
      'when Ruddr reads its settings, '
      'then it shows nothing that calls you, and asks no more.', () async {
    onIPhone(_iPhone(allowed: 0));
    final push = await _startedPush();

    final shows = await push.notifies();

    expect(
      (shows: shows, asks: await push.askAgain()),
      (shows: false, asks: false),
    );
  });

  test('Given an iPhone that never asked, '
      'when Ruddr reads its settings, '
      'then it does not say whether it shows what calls you.', () async {
    onIPhone(_iPhone(allowed: -1));
    final push = await _startedPush();

    final shows = await push.notifies();

    expect(shows, isNull);
  });

  test('Given an iPhone where you allowed them, '
      'when its banners and notification centre are off and its lock screen on, '
      'then it shows what calls you.', () async {
    onIPhone(_iPhone(allowed: 1, lockScreen: 1));
    final push = await _startedPush();

    final shows = await push.notifies();

    expect(shows, isTrue);
  });

  test('Given an iPhone where you allowed them, '
      'when its banners, notification centre and lock screen are all off, '
      'then it shows nothing that calls you.', () async {
    onIPhone(_iPhone(allowed: 1));
    final push = await _startedPush();

    final shows = await push.notifies();

    expect(shows, isFalse);
  });
}
