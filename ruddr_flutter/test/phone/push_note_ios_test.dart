import 'dart:convert';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/push_note.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/chat_thread.dart' show ChatThreadId;
import 'package:ruddr_flutter/src/model/decision.dart' show DecisionId;
import 'package:ruddr_flutter/src/phone/push.dart';

import '../support/ios_notifications.dart';

// What Ruddr's Notification Service Extension holds to the app (S551):
// the notes its tests open, which the app's PushNote sealed as the server
// seals one, to a key made for the fixture alone (ios/PushNote/Tests/
// PushNoteTests/notes.json); the words it names each kind by; and the
// payload it keeps, which the app reads back as one of its own. The
// extension's own tests run on the Mac (`swift test` in ios/PushNote).

/// The extension's fixture.
final _fixture =
    jsonDecode(
          File(
            'ios/PushNote/Tests/PushNoteTests/notes.json',
          ).readAsStringSync(),
        )
        as Map<String, Object?>;

/// The fixture's note of the name [name].
String _noteOf(String name) => _named(name)['note']! as String;

/// What the extension keeps of the note of the name [name], as its own
/// tests hold it to: its notification's id and its payload.
({int id, String payload}) _keptOf(String name) {
  final kept = _named(name)['kept']! as Map<String, Object?>;
  return (
    id: kept['NotificationId']! as int,
    payload: kept['payload']! as String,
  );
}

Map<String, Object?> _named(String name) =>
    (_fixture['notes']! as Map<String, Object?>)[name]! as Map<String, Object?>;

void main() {
  test(
    "Given the extension's notes, sealed to its fixture key, "
    "when the app's PushNote opens each with that key, "
    'then each gives the fields it sealed but the one sealed to another key, which gives none (S551).',
    () {
      final key = NoteKeyPair.fromText(_fixture['key']! as String)!;
      final notes = _fixture['notes']! as Map<String, Object?>;

      final opened = {
        for (final MapEntry(key: name, value: sealed) in notes.entries)
          name: PushNote.open((sealed! as Map)['note'] as String, key),
      };

      expect(opened, {
        'words': (notes['words']! as Map)['fields'],
        'day': (notes['day']! as Map)['fields'],
        'finished': (notes['finished']! as Map)['fields'],
        'finishedAgain': (notes['finishedAgain']! as Map)['fields'],
        'thread': (notes['thread']! as Map)['fields'],
        'kindAlone': (notes['kindAlone']! as Map)['fields'],
        'disk': (notes['disk']! as Map)['fields'],
        'gone': (notes['gone']! as Map)['fields'],
        'unknownKind': (notes['unknownKind']! as Map)['fields'],
        'otherKey': null,
      });
    },
  );

  test(
    'Given the words the extension names each kind of call by, '
    "when held to the app's, "
    'then each kind is named as kindOf names it before its decision is read (S551).',
    () {
      final kinds = _fixture['kinds']! as Map<String, Object?>;

      expect(kinds, {
        for (final type in CallType.values) type.name: kindOf(type),
      });
    },
  );

  test(
    "Given the payload the extension keeps of Search's decision, call 41, as its tests hold it to, "
    'when the app reads it back, '
    "then it is Search's decision, call 41, posted when the push came (S551, S564).",
    () {
      final payload = _keptOf('words').payload;

      final pushed = pushedOf(payload);

      expect(pushed, (
        item: const CallItem(
          CallType.decision,
          ChatId(12),
          decision: DecisionId(7),
          call: 41,
        ),
        posted: DateTime.fromMillisecondsSinceEpoch(1766286000000),
      ));
    },
  );

  test(
    "Given the payload the extension keeps of an answer in Search's side thread 9, call 44, as its tests hold it to, "
    'when the app reads it back, '
    "then it is that thread's answer, which its tap opens (S834).",
    () {
      final payload = _keptOf('thread').payload;

      final pushed = pushedOf(payload);

      expect(
        pushed?.item,
        const CallItem(
          CallType.finished,
          ChatId(12),
          thread: ChatThreadId(9),
          call: 44,
        ),
      );
    },
  );

  test(
    "Given the payload the extension keeps of the disk's call, of no chat, as its tests hold it to, "
    'when the app reads it back, '
    "then it is the disk's call, posted when the push came (A536).",
    () {
      final payload = _keptOf('disk').payload;

      final pushed = pushedOf(payload);

      expect(pushed, (
        item: const CallItem(CallType.disk, null, call: -3),
        posted: DateTime.fromMillisecondsSinceEpoch(1766286000000),
      ));
    },
  );

  test(
    "Given Search's two finished turns, calls 42 and 43, which two extensions showed on an iPhone in the same second, "
    "when FCM brings call 42's gone, sealed to the phone's key, while the app is behind, "
    "then iOS shows call 43's alone (S564).",
    () async {
      final messenger =
          TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      IOSFlutterLocalNotificationsPlugin.registerWith();
      FlutterSecureStorage.setMockInitialValues({
        'ruddr.note.key': _fixture['key']! as String,
      });
      final first = _keptOf('finished');
      final second = _keptOf('finishedAgain');
      final iOS = FakeIOSNotifications(messenger)
        ..showFromPush(
          'apns-42',
          id: first.id,
          title: 'Search · Finished',
          body: 'The empty state is in.',
          payload: first.payload,
        )
        ..showFromPush(
          'apns-43',
          id: second.id,
          title: 'Search · Finished',
          body: 'Its tests pass too.',
          payload: second.payload,
        );

      await onPushBehind(RemoteMessage(data: {'note': _noteOf('gone')}));

      expect(iOS.shown.keys, ['apns-43']);
    },
  );
}
