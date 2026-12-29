import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/phone/push.dart';

import '../support/calls.dart';
import '../support/ios_notifications.dart';
import '../support/local_servers.dart';
import '../support/paired_runtime.dart';

// The calls' notifications on an iPhone (S548), as on Android (calls.md,
// *A42's answers*): posted, or shown by Ruddr's extension from a push
// (S551), read back by what they keep, which iOS lists in their payloads,
// taken down, and the permission to show them asked for as Android's is.
// Without its Firebase settings, an iPhone's build runs without push, as
// Android's does.

/// Firebase's start on its iOS side, as it answers once the build had no
/// `GoogleService-Info.plist`: no app of its own.
const _firebaseStarts = BasicMessageChannel<Object?>(
  'dev.flutter.pigeon.firebase_core_platform_interface.FirebaseCoreHostApi.initializeCore',
  StandardMessageCodec(),
);

void main() {
  late TestDefaultBinaryMessenger messenger;

  setUp(() {
    messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    IOSFlutterLocalNotificationsPlugin.registerWith();
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test("Given Search's decision posted as a notification on an iPhone, "
      'when the app reads the notifications showing, which iOS lists with their payloads and no tag, '
      "then it finds Search's decision, posted when it was (S548).", () async {
    FakeIOSNotifications(messenger);
    final notifications = CallNotifications(FlutterLocalNotificationsPlugin());
    await notifications.start();
    await postPushed(
      notifications,
      CallsPage.searchDecision,
      posted: CallsPage.at,
    );

    final showing = await notifications.showing();

    expect(
      [for (final shown in showing) (shown.id, shown.item, shown.posted)],
      [(42, pushedAs(42, CallsPage.searchDecision.item), CallsPage.at)],
    );
  });

  test(
    "Given Search's decision that the app showed as it left an iPhone's screen, "
    'when its notification is posted silent, '
    'then iOS is told to play no sound, at its passive level (S838).',
    () async {
      final iOS = FakeIOSNotifications(messenger);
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

      expect(
        (
          iOS.posted.single['presentSound'],
          iOS.posted.single['interruptionLevel'],
        ),
        (false, InterruptionLevel.passive.index),
      );
    },
  );

  test("Given Search's decision's notification showing on an iPhone, "
      'when the app takes it down, '
      'then iOS shows none (S548).', () async {
    final iOS = FakeIOSNotifications(messenger);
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

    expect(iOS.shown, isEmpty);
  });

  test(
    "Given Search's decision shown on an iPhone by Ruddr's extension from its push, under APNs' own identifier, "
    'when the app reads the notifications showing, '
    "then it finds Search's decision, posted when the push came (S551).",
    () async {
      FakeIOSNotifications(messenger).showFromPush(
        'apns-5f2c',
        id: 1766286000,
        title: 'Search · Decision',
        body: 'Search: empty state',
        payload: payloadOf(CallsPage.searchDecision.item, CallsPage.at),
      );
      final notifications = CallNotifications(
        FlutterLocalNotificationsPlugin(),
      );
      await notifications.start();

      final showing = await notifications.showing();

      expect(
        [for (final shown in showing) (shown.id, shown.item, shown.posted)],
        [(1766286000, CallsPage.searchDecision.item, CallsPage.at)],
      );
    },
  );

  test(
    "Given Search's decision and Observações's check shown on an iPhone by Ruddr's extension from their pushes, each under APNs' own identifier, "
    "when the app takes Search's decision down, "
    "then iOS shows Observações's check alone (S551).",
    () async {
      final iOS = FakeIOSNotifications(messenger)
        ..showFromPush(
          'apns-5f2c',
          id: 1766286000,
          title: 'Search · Decision',
          body: 'Search: empty state',
          payload: payloadOf(CallsPage.searchDecision.item, CallsPage.at),
        )
        ..showFromPush(
          'apns-9b1e',
          id: 1766286001,
          title: 'Observações · Ready to check',
          body: 'Screen check',
          payload: payloadOf(CallsPage.screenCheck.item, CallsPage.at),
        );
      final notifications = CallNotifications(
        FlutterLocalNotificationsPlugin(),
      );
      await notifications.start();

      await notifications.takeDown(CallsPage.searchDecision.item);

      expect(iOS.shown.keys, ['apns-9b1e']);
    },
  );

  group(
    "Given Search's decision, call 42, and Observações's check, call 41, pushed to an iPhone,",
    () {
      late FakeIOSNotifications iOS;
      late CallNotifications notifications;

      setUp(() async {
        iOS = FakeIOSNotifications(messenger);
        notifications = CallNotifications(FlutterLocalNotificationsPlugin());
        await notifications.start();
      });

      test(
        'when the app posts both at once, in the same second, '
        "then iOS shows both, each under its call's id (S548, S564).",
        () async {
          await Future.wait([
            notifications.post(pushedAs(42, CallsPage.searchDecision.item), (
              title: 'Search · Decision',
              body: 'Search: empty state',
            ), posted: CallsPage.at),
            notifications.post(pushedAs(41, CallsPage.screenCheck.item), (
              title: 'Observações · Ready to check',
              body: 'Observações screen',
            ), posted: CallsPage.at),
          ]);
          final showing = await notifications.showing();

          expect(
            {for (final shown in showing) shown.id: shown.item},
            {
              42: pushedAs(42, CallsPage.searchDecision.item),
              41: pushedAs(41, CallsPage.screenCheck.item),
            },
          );
        },
      );

      test(
        "when the app posts both at once, in the same second, and FCM then brings call 42's gone while it's behind, "
        "then iOS shows Observações's check alone, call 41's (S564).",
        () async {
          await Future.wait([
            notifications.post(pushedAs(42, CallsPage.searchDecision.item), (
              title: 'Search · Decision',
              body: 'Search: empty state',
            ), posted: CallsPage.at),
            notifications.post(pushedAs(41, CallsPage.screenCheck.item), (
              title: 'Observações · Ready to check',
              body: 'Observações screen',
            ), posted: CallsPage.at),
          ]);
          await onPushBehind(
            RemoteMessage(
              data: {
                ...pushedAs(42, CallsPage.searchDecision.item).data,
                'gone': '1',
              },
            ),
          );

          expect(iOS.shown.keys, ['41']);
        },
      );
    },
  );

  test(
    "Given two replies to your notes on Search's decision, calls 46 and 47, pushed to an iPhone, alike but for their rows, "
    'when the app posts both, '
    'then iOS shows both, under 46 and 47 (S564).',
    () async {
      final iOS = FakeIOSNotifications(messenger);
      final notifications = CallNotifications(
        FlutterLocalNotificationsPlugin(),
      );
      await notifications.start();

      await notifications.post(pushedAs(46, CallsPage.searchReply.item), (
        title: 'Search · Reply',
        body: 'Search: empty state',
      ), posted: CallsPage.searchReply.at);
      await notifications.post(
        pushedAs(47, CallsPage.searchSecondReply.item),
        (title: 'Search · Reply', body: 'Search: empty state'),
        posted: CallsPage.searchSecondReply.at,
      );

      expect(iOS.shown.keys, ['46', '47']);
    },
  );

  test(
    "Given two replies to your notes on Search's decision pushed to an iPhone by a server from before S564, whose pushes name no row, "
    'when the app posts the first and, a minute later, the second, '
    'then iOS shows both, each posted when it was (S548).',
    () async {
      FakeIOSNotifications(messenger);
      final notifications = CallNotifications(
        FlutterLocalNotificationsPlugin(),
      );
      await notifications.start();

      await notifications.post(CallsPage.searchReply.item, (
        title: 'Reply',
        body: null,
      ), posted: CallsPage.searchReply.at);
      await notifications.post(CallsPage.searchSecondReply.item, (
        title: 'Reply',
        body: null,
      ), posted: CallsPage.searchSecondReply.at);
      final showing = await notifications.showing();

      expect(
        [for (final shown in showing) (shown.item, shown.posted)],
        unorderedEquals([
          (CallsPage.searchReply.item, CallsPage.searchReply.at),
          (CallsPage.searchSecondReply.item, CallsPage.searchSecondReply.at),
        ]),
      );
    },
  );

  test(
    "Given the calls' notifications started on an iPhone, "
    'when the app asks for its permission to notify, '
    'then iOS is asked to show and sound them, and nothing else (S548).',
    () async {
      final iOS = FakeIOSNotifications(messenger);
      final notifications = CallNotifications(
        FlutterLocalNotificationsPlugin(),
      );
      await notifications.start();

      await notifications.askPermission();

      expect(
        [
          for (final asked in iOS.asked)
            {
              for (final MapEntry(:key, :value) in asked.entries)
                if (value == true) key,
            },
        ],
        [
          {'alert', 'sound'},
        ],
      );
    },
  );

  test(
    "Given an iPhone's build with no Firebase settings, whose Firebase starts with no app of its own, "
    'when the app starts, '
    'then it starts with no push (S548).',
    () async {
      messenger.setMockMessageHandler(
        _firebaseStarts.name,
        (_) async =>
            _firebaseStarts.codec.encodeMessage(<Object?>[<Object?>[]]),
      );
      addTearDown(
        () => messenger.setMockMessageHandler(_firebaseStarts.name, null),
      );

      final push = await startPush(TargetPlatform.iOS);

      expect(push, isNull);
    },
  );

  test(
    "Given an iPhone's build whose Firebase starts from its settings, "
    'when the app starts, '
    "then it starts with Firebase's push, as Android's does (S548).",
    () async {
      final firebase = FakePush();

      final push = await startPush(
        TargetPlatform.iOS,
        firebase: () async => firebase,
      );

      expect(push, same(firebase));
    },
  );

  group(
    "Given Retry fix's Allow?'s notification showing on an iPhone, on a phone that holds no token and keeps Studio-PC, as after its PC reset its pairing, a push of Search's decision sealed to it before the reset,",
    () {
      late FakeIOSNotifications iOS;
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
        iOS = FakeIOSNotifications(messenger);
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
                for (final shown in iOS.shown.values)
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
