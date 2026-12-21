import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/push_note.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/decision.dart' show DecisionId;
import 'package:ruddr_flutter/src/phone/push.dart';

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
        'kindAlone': (notes['kindAlone']! as Map)['fields'],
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
    "Given the payload the extension keeps of Search's decision, as its tests write it, "
    'when the app reads it back, '
    "then it is Search's decision, posted when the push came (S551).",
    () {
      const payload =
          '{"chatId":"12","decisionId":"7","posted":"1766286000000","type":"decision"}';

      final pushed = pushedOf(payload);

      expect(pushed, (
        item: const CallItem(
          CallType.decision,
          ChatId(12),
          decision: DecisionId(7),
        ),
        posted: DateTime.fromMillisecondsSinceEpoch(1766286000000),
      ));
    },
  );
}
