import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/phone/push.dart';

import '../support/android_notifications.dart';
import '../support/calls.dart';
import '../support/local_servers.dart';
import '../support/paired_runtime.dart';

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

  group(
    "Given Cadernos's two finished turns, calls 44 and 48, pushed to Android, neither read in time,",
    () {
      late FakeAndroidNotifications android;
      late CallNotifications notifications;

      setUp(() async {
        android = FakeAndroidNotifications(messenger);
        notifications = CallNotifications(FlutterLocalNotificationsPlugin());
        await notifications.start();
      });

      test(
        'when the app posts both at once, in the same second, '
        "then Android shows both, each under its call's id (S564).",
        () async {
          await Future.wait([
            notifications.post(
              pushedAs(44, CallsPage.cadernosFinished.item),
              null,
              posted: CallsPage.at,
            ),
            notifications.post(
              pushedAs(48, CallsPage.cadernosFinished.item),
              null,
              posted: CallsPage.at,
            ),
          ]);

          expect([
            for (final (_, id) in android.shown.keys) id,
          ], unorderedEquals([44, 48]));
        },
      );

      test(
        "when the app posts both at once, in the same second, and FCM then brings call 44's gone while it's behind, "
        "then call 48's alone shows (S564).",
        () async {
          await Future.wait([
            notifications.post(
              pushedAs(44, CallsPage.cadernosFinished.item),
              null,
              posted: CallsPage.at,
            ),
            notifications.post(
              pushedAs(48, CallsPage.cadernosFinished.item),
              null,
              posted: CallsPage.at,
            ),
          ]);
          await onPushBehind(
            RemoteMessage(
              data: {
                ...pushedAs(44, CallsPage.cadernosFinished.item).data,
                'gone': '1',
              },
            ),
          );

          expect([for (final (_, id) in android.shown.keys) id], [48]);
        },
      );
    },
  );

  test(
    "Given Search's decision's notification showing on Android from a push that named no row, as a server's from before S564, "
    "when FCM brings its gone, naming its call's row, 42, while the app is behind, "
    'then Android shows none.',
    () async {
      final android = FakeAndroidNotifications(messenger);
      final notifications = CallNotifications(
        FlutterLocalNotificationsPlugin(),
      );
      await notifications.start();
      await notifications.post(
        CallsPage.searchDecision.item,
        null,
        posted: CallsPage.at,
      );

      await onPushBehind(
        RemoteMessage(
          data: {
            ...pushedAs(42, CallsPage.searchDecision.item).data,
            'gone': '1',
          },
        ),
      );

      expect(android.shown, isEmpty);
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
    "Given Retry fix's Allow?'s notification showing on Android, on a phone that holds its pairing's token, "
    "when FCM brings Search's decision's own push while the app is behind and the server refuses its read, "
    "then Search's decision's notification shows too, its kind alone.",
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      await KeychainTokens().write('token-1');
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

  group(
    "Given Retry fix's Allow?'s notification showing on Android, on a phone that holds no token and keeps Studio-PC, as after its PC reset its pairing,",
    () {
      late FakeAndroidNotifications android;
      late Outside outside;

      setUp(() async {
        reachLoopback();
        FlutterSecureStorage.setMockInitialValues({});
        outside = await Outside.stand(messenger);
        final keep = KeychainTokens();
        await keep.writePaired('token-1', outside.studio);
        await keep.clear();
        android = FakeAndroidNotifications(messenger);
        final notifications = CallNotifications(
          FlutterLocalNotificationsPlugin(),
        );
        await notifications.start();
        await notifications.post(
          CallsPage.retryPush.item,
          CallsPage.retryPush,
          posted: CallsPage.at,
        );
      });

      group(
        "when FCM brings Search's decision's own push while the app is behind,",
        () {
          setUp(
            () => onPushBehind(
              RemoteMessage(data: CallsPage.searchDecision.item.data),
            ),
          );

          test(
            "then Search's decision's notification shows too, its kind alone (A387).",
            () {
              expect(
                [for (final shown in android.shown.values) shown['title']],
                [CallsPage.retryPush.heading, 'Decision'],
              );
            },
          );

          test(
            'then the handler looks for no PC: Studio-PC\'s ways in see no look (A387).',
            () {
              expect(outside.looks, 0);
            },
          );
        },
      );
    },
  );
}
