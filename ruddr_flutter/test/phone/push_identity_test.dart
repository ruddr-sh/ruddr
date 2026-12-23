import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/phone/push.dart';

import '../support/android_notifications.dart';
import '../support/firebase.dart';
import '../support/iroh.dart' show until;
import '../support/ios_notifications.dart';

// The phone's push identity has one queue (L497): FCM's auto-init's sets,
// its token's asks and Google's forgettings, a pairing's end's or the
// retry's at an unpaired launch, each wait for the one asked before, so
// that a pairing's push never takes a token about to be deleted, while its
// start waits for none of it. Only a pairing's end forgets the phone.

/// What the app asked of the phone's push identity at Firebase, in order:
/// FCM's auto-init's sets, its target's asks, and the push token's and the
/// installation's deletes.
List<String> _identity(FakeFirebase firebase) => [
  for (final call in firebase.calls)
    if (call.startsWith('Messaging#setAutoInitEnabled') ||
        call == 'Messaging#getToken' ||
        call == 'Messaging#deleteToken' ||
        call == 'Installations#delete')
      call,
];

void main() {
  late TestDefaultBinaryMessenger messenger;

  setUp(() {
    messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    FlutterSecureStorage.setMockInitialValues({});
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group(
    "Given an Android phone paired, whose build has Firebase's settings, its notifications failing to start,",
    () {
      late FakeFirebase firebase;
      late MemoryTokens keep;
      late PushIdentity identity;

      setUp(() {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        AndroidFlutterLocalNotificationsPlugin.registerWith();
        FakeAndroidNotifications(messenger).failToStart = true;
        firebase = FakeFirebase(messenger);
        keep = MemoryTokens('token-1');
        identity = PushIdentity();
      });

      test(
        'when its push starts, '
        "then it fails, FCM's auto-init turned on, then off again, nothing of Firebase deleted and nothing owed to Google.",
        () async {
          Object? failed;
          try {
            await FirebasePushStarts(keep, identity).start();
          } catch (error) {
            failed = error;
          }

          expect(
            [failed, _identity(firebase), keep.forgettingOwed],
            [
              isNotNull,
              [
                'Messaging#setAutoInitEnabled true',
                'Messaging#setAutoInitEnabled false',
              ],
              false,
            ],
          );
        },
      );
    },
  );

  group(
    "Given an Android phone whose build has Firebase's settings, its push ended with its pairing, Google's delete of its push token still in flight,",
    () {
      late FakeFirebase firebase;
      late MemoryTokens keep;
      late PushIdentity identity;

      setUp(() async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        AndroidFlutterLocalNotificationsPlugin.registerWith();
        FakeAndroidNotifications(messenger);
        firebase = FakeFirebase(messenger)..holdingDeletes = true;
        keep = MemoryTokens('token-1');
        identity = PushIdentity();
        final ended = FirebasePushStarts(keep, identity);
        await (await ended.start())!.token();
        unawaited(ended.end());
        await until(
          () => firebase.heldDeletes.isNotEmpty,
          what: 'the push token\'s delete',
        );
      });

      group(
        'when a new pairing\'s push starts, the delete is then done, and the push is asked for its target,',
        () {
          late bool startedInFlight;
          late String? target;

          setUp(() async {
            final started = await FirebasePushStarts(keep, identity).start();
            startedInFlight = !firebase.heldDeletes.single.isCompleted;
            firebase.heldDeletes.single.complete();
            target = await started!.token();
          });

          test('then the push started while the delete was in flight.', () {
            expect(startedInFlight, isTrue);
          });

          test(
            "then FCM's auto-init is turned on, and the target asked for, only once the push token and the installation are deleted.",
            () {
              expect(_identity(firebase), [
                'Messaging#setAutoInitEnabled true',
                'Messaging#getToken',
                'Messaging#setAutoInitEnabled false',
                'Messaging#deleteToken',
                'Installations#delete',
                'Messaging#setAutoInitEnabled true',
                'Messaging#getToken',
              ]);
            },
          );

          test('then the target is a new one, not the one deleted.', () {
            expect(target, 'fcm-target-2');
          });
        },
      );
    },
  );

  group(
    "Given an unpaired Android phone that owes Google its forgetting, whose build has Firebase's settings, its launch's delete of its push token in flight,",
    () {
      late FakeFirebase firebase;
      late MemoryTokens keep;
      late PushIdentity identity;

      setUp(() async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        AndroidFlutterLocalNotificationsPlugin.registerWith();
        FakeAndroidNotifications(messenger);
        firebase = FakeFirebase(messenger)..holdingDeletes = true;
        keep = MemoryTokens()..forgettingOwed = true;
        identity = PushIdentity();
        unawaited(FirebasePushStarts(keep, identity).forgetOwed());
        await until(
          () => firebase.heldDeletes.isNotEmpty,
          what: 'the push token\'s delete',
        );
      });

      group(
        'when a pairing\'s push starts, the delete is then done, and the push is asked for its target,',
        () {
          late String? target;

          setUp(() async {
            final started = await FirebasePushStarts(keep, identity).start();
            firebase.heldDeletes.single.complete();
            target = await started!.token();
          });

          test(
            "then FCM's auto-init is turned on, and the target asked for, only once the push token and the installation are deleted.",
            () {
              expect(_identity(firebase), [
                'Messaging#setAutoInitEnabled false',
                'Messaging#deleteToken',
                'Installations#delete',
                'Messaging#setAutoInitEnabled true',
                'Messaging#getToken',
              ]);
            },
          );

          test('then the target is a new one, not the one deleted.', () {
            expect(target, 'fcm-target-2');
          });

          test('then the phone owes Google no forgetting.', () {
            expect(keep.forgettingOwed, isFalse);
          });
        },
      );
    },
  );

  group(
    "Given an unpaired Android phone that owes Google its forgetting, whose build has Firebase's settings, FCM's auto-init left on, as by an app closed before its pairing's end turned it off,",
    () {
      late FakeFirebase firebase;
      late MemoryTokens keep;
      late PushIdentity identity;

      setUp(() {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        AndroidFlutterLocalNotificationsPlugin.registerWith();
        FakeAndroidNotifications(messenger);
        firebase = FakeFirebase(messenger, autoInit: true);
        keep = MemoryTokens()..forgettingOwed = true;
        identity = PushIdentity();
      });

      test(
        'when it forgets what it owes, '
        "then FCM's auto-init is turned off, which FCM keeps, before its push token and its installation are deleted.",
        () async {
          await FirebasePushStarts(keep, identity).forgetOwed();

          expect(
            [_identity(firebase), firebase.autoInit],
            [
              [
                'Messaging#setAutoInitEnabled false',
                'Messaging#deleteToken',
                'Installations#delete',
              ],
              false,
            ],
          );
        },
      );
    },
  );

  group(
    "Given an unpaired iPhone that owes Google its forgetting, whose build has Firebase's settings, with no APNs token, as its auto-init stayed off since its launch,",
    () {
      late FakeFirebase firebase;
      late MemoryTokens keep;
      late PushIdentity identity;

      setUp(() {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        IOSFlutterLocalNotificationsPlugin.registerWith();
        FakeIOSNotifications(messenger);
        firebase = FakeFirebase(messenger)..apnsToken = null;
        keep = MemoryTokens()..forgettingOwed = true;
        identity = PushIdentity();
      });

      test(
        'when it forgets what it owes, '
        "then FCM's auto-init is turned off and its installation at Firebase alone deleted, and it owes Google no forgetting.",
        () async {
          await FirebasePushStarts(keep, identity).forgetOwed();

          expect(
            [_identity(firebase), keep.forgettingOwed],
            [
              ['Messaging#setAutoInitEnabled false', 'Installations#delete'],
              false,
            ],
          );
        },
      );

      test(
        'when it forgets what it owes, and a pairing\'s push then starts and is asked for its target, '
        'then the target is a new one, made for the new installation.',
        () async {
          await FirebasePushStarts(keep, identity).forgetOwed();
          final started = await FirebasePushStarts(keep, identity).start();
          final target = await started!.token();

          expect(target, 'fcm-target-2');
        },
      );
    },
  );
}
