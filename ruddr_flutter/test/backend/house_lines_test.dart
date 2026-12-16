import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

// Your housekeeping, when you ask (SPEC §20; design page 46, house a;
// A237): the server's records of each change an agent made on your ask,
// as the app reads them.

/// A record of a change an agent made on your ask, of [kind], as the server
/// pages it in the chat that asked.
wire.ChatItem houseRecord(
  wire.ChatItemKind kind, {
  required String id,
  String? toName,
  int? toChatId,
  required String text,
}) => wire.ChatItem(
  id: id,
  kind: kind,
  text: text,
  truncated: false,
  running: false,
  queued: false,
  toName: toName,
  toChatId: toChatId,
  at: DateTime.utc(2026, 12, 6, 14, 11),
);

void main() {
  test(
    "Given the server's records of the seven changes an agent makes on your ask, "
    'when the app maps them, '
    'then each is a change of its kind, naming the chat or project it changed and what it gave it.',
    () {
      final items = itemsOf([
        houseRecord(
          wire.ChatItemKind.renamedChat,
          id: 'h-rename',
          toName: 'Payments review',
          toChatId: 7,
          text: 'Payments',
        ),
        houseRecord(
          wire.ChatItemKind.archivedChat,
          id: 'h-archive',
          toName: 'Payments review',
          toChatId: 7,
          text: '',
        ),
        houseRecord(
          wire.ChatItemKind.deletedChat,
          id: 'h-delete',
          toName: 'Old parser',
          toChatId: 8,
          text: '',
        ),
        houseRecord(
          wire.ChatItemKind.madeProject,
          id: 'h-made',
          toName: '~/code/payments',
          text: 'Payments',
        ),
        houseRecord(
          wire.ChatItemKind.renamedProject,
          id: 'h-project',
          toName: 'kestrel',
          text: 'Payments',
        ),
        houseRecord(
          wire.ChatItemKind.recolouredProject,
          id: 'h-colour',
          toName: 'kestrel',
          text: '#5160c8',
        ),
        houseRecord(
          wire.ChatItemKind.wroteNote,
          id: 'h-note',
          toName: 'kestrel',
          text: 'Release plan',
        ),
      ]);

      expect(
        [
          for (final item in items)
            switch (item) {
              HouseChange(
                :final kind,
                :final toName,
                :final toChat,
                :final text,
              ) =>
                (kind, toName, toChat, text),
              _ => item,
            },
        ],
        [
          (
            HouseKind.renamedChat,
            'Payments review',
            const ChatId(7),
            'Payments',
          ),
          (HouseKind.archivedChat, 'Payments review', const ChatId(7), ''),
          (HouseKind.deletedChat, 'Old parser', const ChatId(8), ''),
          (HouseKind.madeProject, '~/code/payments', null, 'Payments'),
          (HouseKind.renamedProject, 'kestrel', null, 'Payments'),
          (HouseKind.recolouredProject, 'kestrel', null, '#5160c8'),
          (HouseKind.wroteNote, 'kestrel', null, 'Release plan'),
        ],
      );
    },
  );

  test(
    "Given a record of a kind newer than this app, as renamedChat was to an app before A237, "
    "when the app reads it from the server's JSON, "
    'then the thread draws nothing for it.',
    () {
      final json = houseRecord(
        wire.ChatItemKind.renamedChat,
        id: 'h-rename',
        toChatId: 3,
        text: 'Payments',
      ).toJson()..['kind'] = 'tidiedTeam';

      final item = itemOf(wire.ChatItem.fromJson(json));

      expect(item, isNull);
    },
  );
}
