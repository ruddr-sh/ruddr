import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/push.dart';

import '../support/android_notifications.dart';
import '../support/calls.dart';

void main() {
  late TestDefaultBinaryMessenger messenger;

  setUp(() {
    messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test("Given Search's decision posted as a notification on Android, "
      'when the app reads the notifications showing, which Android lists with no payload, '
      "then it finds Search's decision, posted when it was.", () async {
    FakeAndroidNotifications(messenger);
    final notifications = CallNotifications(FlutterLocalNotificationsPlugin());
    await notifications.start();
    await notifications.post(
      CallsPage.searchDecision.item,
      CallsPage.searchDecision,
      posted: CallsPage.at,
    );

    final showing = await notifications.showing();

    expect(
      [for (final shown in showing) (shown.id, shown.item, shown.posted)],
      [
        (
          CallsPage.searchDecision.id,
          CallsPage.searchDecision.item,
          CallsPage.at,
        ),
      ],
    );
  });

  test("Given Search's decision's notification showing on Android, "
      'when the app takes it down, '
      'then Android shows none.', () async {
    final android = FakeAndroidNotifications(messenger);
    final notifications = CallNotifications(FlutterLocalNotificationsPlugin());
    await notifications.start();
    await notifications.post(
      CallsPage.searchDecision.item,
      CallsPage.searchDecision,
      posted: CallsPage.at,
    );

    for (final shown in await notifications.showing()) {
      await notifications.remove(shown);
    }

    expect(android.shown, isEmpty);
  });

  test(
    "Given Search's decision's and Retry fix's Allow?'s notifications showing on Android, "
    "when FCM brings Search's decision's gone while the app is behind, "
    "then Retry fix's alone shows.",
    () async {
      final android = FakeAndroidNotifications(messenger);
      final notifications = CallNotifications(
        FlutterLocalNotificationsPlugin(),
      );
      await notifications.start();
      await notifications.post(
        CallsPage.searchDecision.item,
        CallsPage.searchDecision,
        posted: CallsPage.at,
      );
      await notifications.post(
        CallsPage.retryPush.item,
        CallsPage.retryPush,
        posted: CallsPage.at,
      );

      await onPushBehind(
        RemoteMessage(
          data: {...CallsPage.searchDecision.item.data, 'gone': '1'},
        ),
      );

      expect(
        [for (final (_, id) in android.shown.keys) id],
        [CallsPage.retryPush.id],
      );
    },
  );

  test("Given Retry fix's Allow?'s notification showing on Android, "
      "when FCM brings Search's decision's gone while the app is behind, "
      "then Retry fix's still shows, and nothing is posted.", () async {
    final android = FakeAndroidNotifications(messenger);
    final notifications = CallNotifications(FlutterLocalNotificationsPlugin());
    await notifications.start();
    await notifications.post(
      CallsPage.retryPush.item,
      CallsPage.retryPush,
      posted: CallsPage.at,
    );

    await onPushBehind(
      RemoteMessage(data: {...CallsPage.searchDecision.item.data, 'gone': '1'}),
    );

    expect(
      [for (final (_, id) in android.shown.keys) id],
      [CallsPage.retryPush.id],
    );
  });

  test(
    "Given Retry fix's Allow?'s notification showing on Android, "
    "when FCM brings Search's decision's own push while the app is behind and the server refuses its read, "
    "then Search's decision's notification shows too, its kind alone.",
    () async {
      final android = FakeAndroidNotifications(messenger);
      final notifications = CallNotifications(
        FlutterLocalNotificationsPlugin(),
      );
      await notifications.start();
      await notifications.post(
        CallsPage.retryPush.item,
        CallsPage.retryPush,
        posted: CallsPage.at,
      );

      // The test binding answers every request with a 400.
      await onPushBehind(
        RemoteMessage(data: CallsPage.searchDecision.item.data),
      );

      expect(
        [for (final shown in android.shown.values) shown['title']],
        [CallsPage.retryPush.heading, 'Decision'],
      );
    },
  );
}
