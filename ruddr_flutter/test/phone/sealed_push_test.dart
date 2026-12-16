import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/push_note.dart';
import 'package:ruddr_flutter/src/backend/phone_ways.dart' show PinnedHttps;
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/phone/push.dart';

import '../support/android_notifications.dart';
import '../support/calls.dart';
import '../support/local_servers.dart';
import '../support/pc_tls.dart';
import 'push_behind_test.dart' show searchDecisionSent;

/// A push through Anywhere's relay carries its fields as a note sealed to
/// the phone's note key (SPEC §24), which the phone opens behind the app
/// and in front; a push through your own Firebase carries them in the
/// clear.
void main() {
  late TestDefaultBinaryMessenger messenger;

  setUp(() {
    messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    FlutterSecureStorage.setMockInitialValues({});
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  // The push handler makes its https its isolate's own, pinned to the PC
  // the phone keeps: each test puts back the one before.
  setUp(reachLoopback);

  setUp(() {
    final pinned = PinnedHttps.here.pc;
    addTearDown(() => PinnedHttps.here.pc = pinned);
  });

  group("Given the phone's note key in its keychain, "
      "and Retry fix's Allow?'s notification showing on Android,", () {
    late FakeAndroidNotifications android;
    late NoteKeyPair phone;

    setUp(() async {
      android = FakeAndroidNotifications(messenger);
      phone = await KeychainTokens().noteKey();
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

    test(
      "when FCM brings Search's decision's push sealed to that key while the app is behind, the phone keeping the test PC over https at 127.0.0.1, which holds Search's decision's call, "
      "then Search's decision's notification shows its chat and kind over its title, read from the PC, as a clear push's does.",
      () async {
        final [port] = await freePorts(1);
        await fakeRuddr(
          port,
          secure: testPcSecurity(),
          calls: {'/calls/read': searchDecisionSent},
        );
        await KeychainTokens().writePaired(
          'phone-token',
          PairedPc(
            addresses: const ['127.0.0.1'],
            port: port,
            key: testPcKey,
            name: 'Studio-PC',
          ),
        );

        await onPushBehind(
          RemoteMessage(
            data: {
              'note': PushNote.seal(
                CallsPage.searchDecision.item.data,
                phone.publicKey,
              ),
            },
          ),
        );

        expect(
          [
            for (final MapEntry(key: (_, id), value: shown)
                in android.shown.entries)
              if (id == CallsPage.searchDecision.id)
                (shown['title'], shown['body']),
          ],
          [('Search · Decision', 'Search: empty state')],
        );
      },
    );

    test(
      "when FCM brings Retry fix's Allow?'s gone sealed to that key while the app is behind, "
      'then no notification shows.',
      () async {
        await onPushBehind(
          RemoteMessage(
            data: {
              'note': PushNote.seal({
                ...CallsPage.retryPush.item.data,
                'gone': '1',
              }, phone.publicKey),
            },
          ),
        );

        expect(android.shown, isEmpty);
      },
    );

    test(
      "when FCM brings Search's decision's push sealed to another key while the app is behind, "
      "then Retry fix's alone shows, and nothing is posted.",
      () async {
        await onPushBehind(
          RemoteMessage(
            data: {
              'note': PushNote.seal(
                CallsPage.searchDecision.item.data,
                NoteKeyPair.generate().publicKey,
              ),
            },
          ),
        );

        expect(
          [for (final (_, id) in android.shown.keys) id],
          [CallsPage.retryPush.id],
        );
      },
    );
  });

  group("Given the phone's note key in its keychain, "
      'and its push hearing FCM while the app is in front,', () {
    late NoteKeyPair phone;
    late StreamController<RemoteMessage> inFront;
    late Future<CallItem> firstGone;

    setUp(() async {
      phone = await KeychainTokens().noteKey();
      inFront = StreamController<RemoteMessage>();
      addTearDown(inFront.close);
      final push = FirebasePush(
        inFront.stream,
        CallNotifications(FlutterLocalNotificationsPlugin()),
        keep: KeychainTokens(),
      );
      firstGone = push.gone.first;
    });

    test("when FCM brings Search's decision's gone sealed to that key, "
        "then the app hears Search's decision gone.", () async {
      inFront.add(
        RemoteMessage(
          data: {
            'note': PushNote.seal({
              ...CallsPage.searchDecision.item.data,
              'gone': '1',
            }, phone.publicKey),
          },
        ),
      );
      final gone = await firstGone.timeout(const Duration(seconds: 10));

      expect(gone, CallsPage.searchDecision.item);
    });

    test("when FCM brings Search's decision's gone in the clear, "
        "then the app hears Search's decision gone.", () async {
      inFront.add(
        RemoteMessage(
          data: {...CallsPage.searchDecision.item.data, 'gone': '1'},
        ),
      );
      final gone = await firstGone.timeout(const Duration(seconds: 10));

      expect(gone, CallsPage.searchDecision.item);
    });

    test(
      "when FCM brings Search's decision's gone sealed to another key, and Retry fix's Allow?'s gone in the clear after it, "
      "then the first gone the app hears is Retry fix's Allow?'s.",
      () async {
        inFront
          ..add(
            RemoteMessage(
              data: {
                'note': PushNote.seal({
                  ...CallsPage.searchDecision.item.data,
                  'gone': '1',
                }, NoteKeyPair.generate().publicKey),
              },
            ),
          )
          ..add(
            RemoteMessage(
              data: {...CallsPage.retryPush.item.data, 'gone': '1'},
            ),
          );
        final gone = await firstGone.timeout(const Duration(seconds: 10));

        expect(gone, CallsPage.retryPush.item);
      },
    );
  });
}
