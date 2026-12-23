import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:xml/xml.dart';

import '../support/android_notifications.dart';
import '../support/firebase.dart';
import '../support/ios_notifications.dart';

// FCM's auto-init (A382's map, §4, 1 to 3; A387): off in the manifest and
// the plist, so that a phone registers with FCM only once a pairing or a
// paired launch starts its push, which turns it on before it asks for its
// target, and off again, persisted, as that push ends.

/// FCM's auto-init as Android's manifest sets it, by its meta-data's
/// value: none for none.
String? _androidAutoInit() =>
    XmlDocument.parse(
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
        )
        .findAllElements('meta-data')
        .where(
          (data) =>
              data.getAttribute('android:name') ==
              'firebase_messaging_auto_init_enabled',
        )
        .map((data) => data.getAttribute('android:value'))
        .singleOrNull;

/// What the iPhone's Info.plist sets [key] to, by its value's element:
/// none for none.
String? _iPhoneSets(String key) {
  final dict = XmlDocument.parse(
    File('ios/Runner/Info.plist').readAsStringSync(),
  ).rootElement.childElements.single.childElements.toList();
  // A plist's dict holds each key's element before its value's.
  for (var at = 0; at + 1 < dict.length; at += 2) {
    if (dict[at].innerText == key) return dict[at + 1].name.local;
  }
  return null;
}

/// What the app asked of FCM's auto-init and its target, in order.
List<String> _autoInitAndTarget(FakeFirebase firebase) => [
  for (final call in firebase.calls)
    if (call.startsWith('Messaging#setAutoInitEnabled') ||
        call == 'Messaging#getToken')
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

  test("Given the Android app's manifest, "
      'when Firebase reads it as the app starts, '
      "then FCM's auto-init is off.", () {
    expect(_androidAutoInit(), 'false');
  });

  test("Given the iPhone app's Info.plist, "
      'when Firebase reads it as the app starts, '
      "then FCM's auto-init is off.", () {
    expect(_iPhoneSets('FirebaseMessagingAutoInitEnabled'), 'false');
  });

  test("Given the iPhone app's Info.plist, "
      'when Firebase reads it as the app starts, '
      'then its data collection is off, so it logs no heartbeat (L497).', () {
    expect(_iPhoneSets('FirebaseDataCollectionDefaultEnabled'), 'false');
  });

  group(
    "Given an Android phone whose build has Firebase's settings, its auto-init off,",
    () {
      late FakeFirebase firebase;

      setUp(() {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        AndroidFlutterLocalNotificationsPlugin.registerWith();
        FakeAndroidNotifications(messenger);
        firebase = FakeFirebase(messenger);
      });

      test(
        'when its push starts and is asked for its target, '
        "then FCM's auto-init is turned on before the target is asked for.",
        () async {
          final push = await FirebasePushStarts(
            KeychainTokens(),
            PushIdentity(),
          ).start();
          await push!.token();

          expect(_autoInitAndTarget(firebase), [
            'Messaging#setAutoInitEnabled true',
            'Messaging#getToken',
          ]);
        },
      );

      test(
        'when its push starts, then ends, '
        "then FCM's auto-init is turned on, then off again, which FCM keeps for the next launch.",
        () async {
          final starts = FirebasePushStarts(KeychainTokens(), PushIdentity());
          await starts.start();
          await starts.end();

          expect(_autoInitAndTarget(firebase), [
            'Messaging#setAutoInitEnabled true',
            'Messaging#setAutoInitEnabled false',
          ]);
        },
      );
    },
  );

  group(
    "Given an iPhone whose build has Firebase's settings, its auto-init off,",
    () {
      late FakeFirebase firebase;

      setUp(() {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        IOSFlutterLocalNotificationsPlugin.registerWith();
        FakeIOSNotifications(messenger);
        firebase = FakeFirebase(messenger);
      });

      test(
        'when its push starts and is asked for its target, '
        "then FCM's auto-init is turned on before the target is asked for.",
        () async {
          final push = await FirebasePushStarts(
            KeychainTokens(),
            PushIdentity(),
          ).start();
          await push!.token();

          expect(_autoInitAndTarget(firebase), [
            'Messaging#setAutoInitEnabled true',
            'Messaging#getToken',
          ]);
        },
      );

      test(
        'when its push starts, then ends, '
        "then FCM's auto-init is turned on, then off again, which FCM keeps for the next launch.",
        () async {
          final starts = FirebasePushStarts(KeychainTokens(), PushIdentity());
          await starts.start();
          await starts.end();

          expect(_autoInitAndTarget(firebase), [
            'Messaging#setAutoInitEnabled true',
            'Messaging#setAutoInitEnabled false',
          ]);
        },
      );
    },
  );
}
