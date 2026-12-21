import 'dart:async';

import 'package:firebase_core_platform_interface/test.dart'
    show setupFirebaseCoreMocks;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/push_note.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/phone/push.dart';

import '../support/calls.dart';
import '../support/ios_notifications.dart';

// An iPhone's pushes (S551): each call's push shows through Ruddr's
// Notification Service Extension, which opens its note with the key the
// app keeps in the App Group's keychain, and a tap on it opens its call as
// a tap on a notification the app posted does.

/// How long a wait on the app's push waits at most.
const _within = Duration(seconds: 10);

/// flutter_secure_storage's channel to its iOS side.
const _keychain = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

/// An iPhone's keychain behind [_keychain]: each entry under its name, in
/// the access group its write named, which a read finds only by naming the
/// same group, as iOS's keychain does. It keeps the options of each write.
final class _Keychain {
  _Keychain(TestDefaultBinaryMessenger messenger) {
    messenger.setMockMethodCallHandler(_keychain, _handle);
    addTearDown(() => messenger.setMockMethodCallHandler(_keychain, null));
  }

  /// Each entry, by its access group and its name.
  final _entries = <(String?, String), String>{};

  /// The options of each write, by the entry's name.
  final written = <String, Map<Object?, Object?>>{};

  Future<Object?> _handle(MethodCall call) async {
    final arguments = call.arguments as Map<Object?, Object?>;
    final options = arguments['options'] as Map<Object?, Object?>;
    final at = (options['groupId'] as String?, arguments['key'] as String);
    switch (call.method) {
      case 'write':
        _entries[at] = arguments['value'] as String;
        written[at.$2] = options;
      case 'read':
        return _entries[at];
      case 'delete':
        _entries.remove(at);
    }
    return null;
  }
}

/// FlutterFire's channel to its messaging's iOS side.
const _messaging = MethodChannel('plugins.flutter.io/firebase_messaging');

/// FlutterFire's messaging on an iPhone behind [_messaging]: the push whose
/// notification's tap started the app, [launchedBy], none for an app you
/// started yourself, and each tap it tells as the app runs ([opens]).
final class _Messaging {
  _Messaging(this._messenger, {this.launchedBy}) {
    _messenger.setMockMethodCallHandler(_messaging, _handle);
    addTearDown(() => _messenger.setMockMethodCallHandler(_messaging, null));
  }

  final TestDefaultBinaryMessenger _messenger;

  /// The push the tap that started the app was on, as iOS gives its
  /// notification's keys to FlutterFire.
  final Map<String, Object?>? launchedBy;

  Future<Object?> _handle(MethodCall call) async => switch (call.method) {
    'Messaging#getInitialMessage' => launchedBy,
    _ => null,
  };

  /// Tells the app of a tap on the notification of the push [message], as
  /// FlutterFire's iOS side does while the app runs.
  Future<void> opens(Map<String, Object?> message) async {
    await _messenger.handlePlatformMessage(
      _messaging.name,
      _messaging.codec.encodeMethodCall(
        MethodCall('Messaging#onMessageOpenedApp', message),
      ),
      (_) {},
    );
  }
}

/// A push of [data] as FlutterFire's iOS side gives it.
Map<String, Object?> _pushOf(Map<String, Object?> data) => {
  'data': data,
  'contentAvailable': false,
  'mutableContent': true,
};

void main() {
  late TestDefaultBinaryMessenger messenger;

  setUp(() {
    messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    IOSFlutterLocalNotificationsPlugin.registerWith();
    setupFirebaseCoreMocks();
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test(
    "Given an iPhone's keychain with no note key yet, "
    'when the app makes its note key, '
    "then it keeps it in the App Group's keychain, readable from the phone's first unlock on, on this phone alone (S551).",
    () async {
      final keychain = _Keychain(messenger);

      await KeychainTokens().noteKey();

      expect(
        [
          for (final name in ['groupId', 'accessibility'])
            keychain.written['ruddr.note.key']?[name],
        ],
        ['group.sh.ruddr.app', 'first_unlock_this_device'],
      );
    },
  );

  test(
    "Given an iPhone whose app made its note key, "
    'when the app reads its note key again, as it starts again, '
    "then it finds the one it made, in the App Group's keychain (S551).",
    () async {
      _Keychain(messenger);
      final made = await KeychainTokens().noteKey();

      final kept = await KeychainTokens().keptNoteKey();

      expect(kept?.publicKey, made.publicKey);
    },
  );

  test(
    "Given Search's decision shown on an iPhone by Ruddr's extension from its push, while the app wasn't running, "
    'when you tap it, which starts the app, '
    "then the app opens Search's decision (S551).",
    () async {
      _Keychain(messenger);
      FakeIOSNotifications(messenger);
      _Messaging(
        messenger,
        launchedBy: _pushOf({
          'note': 'the note, as it came',
          'NotificationId': 1766286000,
          'payload': payloadOf(CallsPage.searchDecision.item, CallsPage.at),
        }),
      );

      final push = await FirebasePush.start();
      final item = await push?.tapped.first.timeout(_within);

      expect(item, CallsPage.searchDecision.item);
    },
  );

  test(
    "Given Search's decision shown on an iPhone by Ruddr's extension from its push, while the app runs behind, "
    'when you tap it, '
    "then the app opens Search's decision (S551).",
    () async {
      _Keychain(messenger);
      FakeIOSNotifications(messenger);
      final messaging = _Messaging(messenger);
      final push = await FirebasePush.start();
      final tapped = push?.tapped.first.timeout(_within);

      await messaging.opens(
        _pushOf({
          'note': 'the note, as it came',
          'NotificationId': 1766286000,
          'payload': payloadOf(CallsPage.searchDecision.item, CallsPage.at),
        }),
      );
      final item = await tapped;

      expect(item, CallsPage.searchDecision.item);
    },
  );

  test(
    "Given Search's decision's gone, which FCM brought as an iPhone's app opened, before the shell listened, "
    "when the shell listens, and FCM then brings Observações's check's gone, "
    "then the shell takes Search's gone first, as FCM brought it (S551).",
    () async {
      final keep = MemoryTokens();
      final key = await keep.noteKey();
      final inFront = StreamController<RemoteMessage>();
      addTearDown(inFront.close);
      final push = FirebasePush(
        inFront.stream,
        CallNotifications(FlutterLocalNotificationsPlugin()),
        keep: keep,
      );
      final code = push.codes.first.timeout(_within);
      inFront
        ..add(
          RemoteMessage(
            data: {
              'note': PushNote.seal({
                ...CallsPage.searchDecision.item.data,
                'gone': '1',
              }, key.publicKey),
            },
          ),
        )
        // FCM's messages are read in turn: once the code after it came,
        // the gone was read.
        ..add(const RemoteMessage(data: {'type': 'pairing', 'code': 'C1'}));
      await code;

      final first = push.gone.first.timeout(_within);
      inFront.add(
        RemoteMessage(
          data: {
            'note': PushNote.seal({
              ...CallsPage.screenCheck.item.data,
              'gone': '1',
            }, key.publicKey),
          },
        ),
      );
      final gone = await first;

      expect(gone, CallsPage.searchDecision.item);
    },
  );
}
