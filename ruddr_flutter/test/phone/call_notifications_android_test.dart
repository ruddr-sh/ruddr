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

  test(
    "Given Search's decision posted as a notification on Android, "
    'when the app reads the notifications showing, which Android lists with no payload, '
    "then it finds Search's decision and a tap can still read when it was posted.",
    () async {
      final android = FakeAndroidNotifications(messenger);
      final notifications = CallNotifications(
        FlutterLocalNotificationsPlugin(),
      );
      await notifications.start();
      await postPushed(
        notifications,
        CallsPage.searchDecision,
        posted: CallsPage.at,
      );

      final showing = await notifications.showing();
      final deliveredPayload = android.shown.values.single['payload'] as String;

      expect(
        [for (final shown in showing) (shown.id, shown.item)],
        [(42, pushedAs(42, CallsPage.searchDecision.item))],
      );
      expect(pushedOf(deliveredPayload)?.posted, CallsPage.at);
    },
  );

  test(
    "Given Search's decision that the app showed as it left the screen of an Android phone, "
    'when its notification is posted silent, '
    'then Android is told to make no sound of it, on the Calls channel (S838).',
    () async {
      final android = FakeAndroidNotifications(messenger);
      final notifications = CallNotifications(
        FlutterLocalNotificationsPlugin(),
      );
      await notifications.start();

      await notifications.post(
        pushedAs(42, CallsPage.searchDecision.item),
        (title: 'Search · Decision', body: 'Search: empty state'),
        posted: CallsPage.at,
        silent: true,
      );

      final details =
          android.shown.values.single['platformSpecifics']
              as Map<Object?, Object?>;
      expect((details['channelId'], details['silent']), ('calls', true));
    },
  );

  test(
    "Given Retry fix's numbered Allow? already showing on Android while Ruddr is behind, "
    'when the same numbered push is delivered again a second later, '
    'then Android shows one notification for it.',
    () async {
      final android = FakeAndroidNotifications(messenger);
      final notifications = CallNotifications(
        FlutterLocalNotificationsPlugin(),
      );
      await notifications.start();
      await postPushed(
        notifications,
        CallsPage.retryPush,
        posted: CallsPage.at,
      );

      await postPushed(
        notifications,
        CallsPage.retryPush,
        posted: CallsPage.at.add(const Duration(seconds: 1)),
      );

      expect(android.shown.keys.map((key) => key.$2), [43]);
    },
  );

  test(
    "Given Search's two numbered replies showing on Android with the words 'First reply' and 'Second reply', "
    'when the first reply is posted again with words changed twice, '
    'then Android shows its newest words and still shows the second reply.',
    () async {
      final android = FakeAndroidNotifications(messenger);
      final notifications = CallNotifications(
        FlutterLocalNotificationsPlugin(),
      );
      await notifications.start();
      final first = pushedAs(46, CallsPage.searchReply.item);
      final second = pushedAs(47, CallsPage.searchSecondReply.item);
      await notifications.post(first, (
        title: 'Reply',
        body: 'First reply',
      ), posted: CallsPage.at);
      await notifications.post(second, (
        title: 'Reply',
        body: 'Second reply',
      ), posted: CallsPage.at);

      await notifications.post(first, (
        title: 'Reply',
        body: 'First edit',
      ), posted: CallsPage.at.add(const Duration(seconds: 1)));
      await notifications.post(first, (
        title: 'Reply',
        body: 'Second edit',
      ), posted: CallsPage.at.add(const Duration(seconds: 2)));

      expect([
        for (final MapEntry(key: (_, id), value: note) in android.shown.entries)
          (id, note['body']),
      ], unorderedEquals([(46, 'Second edit'), (47, 'Second reply')]));
    },
  );

  test("Given Search's decision showing on Android from an unnumbered push, "
      'when the same decision is pushed as call 42, '
      'then only the numbered notification shows.', () async {
    final android = FakeAndroidNotifications(messenger);
    final notifications = CallNotifications(FlutterLocalNotificationsPlugin());
    await notifications.start();
    await notifications.post(CallsPage.searchDecision.item, (
      title: 'Decision',
      body: null,
    ), posted: CallsPage.at);

    await postPushed(
      notifications,
      CallsPage.searchDecision,
      posted: CallsPage.at.add(const Duration(seconds: 1)),
    );

    expect(android.shown.keys.map((key) => key.$2), [42]);
  });

  test("Given Search's decision's notification showing on Android, "
      'when the app takes it down, '
      'then Android shows none.', () async {
    final android = FakeAndroidNotifications(messenger);
    final notifications = CallNotifications(FlutterLocalNotificationsPlugin());
    await notifications.start();
    await postPushed(
      notifications,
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
      await postPushed(
        notifications,
        CallsPage.searchDecision,
        posted: CallsPage.at,
      );
      await postPushed(
        notifications,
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
    "Given Cadernos's two finished turns, calls 44 and 48, pushed to Android,",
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
            notifications.post(pushedAs(44, CallsPage.cadernosFinished.item), (
              title: 'Cadernos · Finished',
              body: 'The notes view landed',
            ), posted: CallsPage.at),
            notifications.post(pushedAs(48, CallsPage.cadernosFinished.item), (
              title: 'Cadernos · Finished',
              body: 'Its captures follow',
            ), posted: CallsPage.at),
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
            notifications.post(pushedAs(44, CallsPage.cadernosFinished.item), (
              title: 'Cadernos · Finished',
              body: 'The notes view landed',
            ), posted: CallsPage.at),
            notifications.post(pushedAs(48, CallsPage.cadernosFinished.item), (
              title: 'Cadernos · Finished',
              body: 'Its captures follow',
            ), posted: CallsPage.at),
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
      await notifications.post(CallsPage.searchDecision.item, (
        title: 'Decision',
        body: null,
      ), posted: CallsPage.at);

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
    await postPushed(notifications, CallsPage.retryPush, posted: CallsPage.at);

    await onPushBehind(
      RemoteMessage(data: {...CallsPage.searchDecision.item.data, 'gone': '1'}),
    );

    expect(
      [for (final (_, id) in android.shown.keys) id],
      [CallsPage.retryPush.id],
    );
  });

  group(
    "Given Retry fix's Allow?'s notification showing on Android, on a phone that holds no token and keeps Studio-PC, as after its PC reset its pairing, a push of Search's decision sealed to it before the reset,",
    () {
      late FakeAndroidNotifications android;
      late Outside outside;
      late RemoteMessage sealedBefore;

      setUp(() async {
        reachLoopback();
        FlutterSecureStorage.setMockInitialValues({});
        outside = await Outside.stand(messenger);
        final keep = KeychainTokens();
        await keep.writePaired('token-1', outside.studio);
        sealedBefore = sealedPush({
          ...pushedAs(42, CallsPage.searchDecision.item).data,
          'heading': 'Search · Decision',
          'title': 'Search: empty state',
        }, await keep.noteKey());
        await keep.clear();
        android = FakeAndroidNotifications(messenger);
        final notifications = CallNotifications(
          FlutterLocalNotificationsPlugin(),
        );
        await notifications.start();
        await postPushed(
          notifications,
          CallsPage.retryPush,
          posted: CallsPage.at,
        );
      });

      group("when FCM brings that push while the app is behind,", () {
        setUp(() => onPushBehind(sealedBefore));

        test(
          "then Search's decision's notification shows too, in the words its push carries (A576).",
          () {
            expect(
              [
                for (final shown in android.shown.values)
                  (shown['title'], shown['body']),
              ],
              [
                (CallsPage.retryPush.heading, CallsPage.retryPush.title),
                ('Search · Decision', 'Search: empty state'),
              ],
            );
          },
        );

        test(
          'then the handler looks for no PC: Studio-PC\'s ways in see no look (A387).',
          () {
            expect(outside.looks, 0);
          },
        );
      });
    },
  );
}
