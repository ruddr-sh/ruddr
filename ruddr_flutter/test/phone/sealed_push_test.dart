import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/push_note.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/asleep.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/phone/push.dart';

import '../support/android_notifications.dart';
import '../support/calls.dart';

/// When the phone's computer says that it goes to sleep, and the fields of the
/// push that says so (S892).
final _slept = DateTime(2026, 11, 6, 22, 35);
final _asleep = {
  'type': 'asleep',
  'at': '${_slept.millisecondsSinceEpoch}',
  'name': 'Studio-PC',
  'pc': 'e1',
};

/// A push through Anywhere's relay carries its fields as a note sealed to
/// the phone's note key (SPEC §24), which the phone opens behind the app
/// and in front; a push through your own Firebase carries them in the
/// clear. What a call's says is pushed_words_test's.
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
      await postPushed(
        notifications,
        CallsPage.retryPush,
        posted: CallsPage.at,
      );
    });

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
      "when FCM brings the word that the phone's computer went to sleep at 22:35 sealed to that key while the app is behind, "
      'then the phone keeps the word, and posts nothing (A669).',
      () async {
        await onPushBehind(
          RemoteMessage(
            data: {'note': PushNote.seal(_asleep, phone.publicKey)},
          ),
        );
        final kept = await KeychainTokens().asleepWord();

        expect(
          kept,
          ComputerAsleep(since: _slept, name: 'Studio-PC', pc: 'e1'),
        );
        expect(
          [for (final (_, id) in android.shown.keys) id],
          [CallsPage.retryPush.id],
        );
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

    test(
      "when FCM brings the word that the phone's computer went to sleep at 22:35 sealed to that key, "
      'then the phone keeps the word (A669).',
      () async {
        final told = AsleepBehind.heard().first;
        inFront.add(
          RemoteMessage(
            data: {'note': PushNote.seal(_asleep, phone.publicKey)},
          ),
        );
        await told.timeout(const Duration(seconds: 10));
        final kept = await KeychainTokens().asleepWord();

        expect(
          kept,
          ComputerAsleep(since: _slept, name: 'Studio-PC', pc: 'e1'),
        );
      },
    );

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
