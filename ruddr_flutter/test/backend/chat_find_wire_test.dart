import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_find.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver;

// Find in a chat on the wire (A550 over S758's chat.find): each kind of
// thing it finds, how far back it has read, its last word, and how it ends
// with none.

/// Search's id on the server.
const search = 2;

/// What the server found by [id] at nine, [text] its words.
wire.ChatFoundItem foundBy(
  String id,
  wire.ChatFoundKind kind, {
  String text = 'How full its context is.',
  String? by,
  String? bySeed,
  String? code,
}) => wire.ChatFoundItem(
  itemId: id,
  kind: kind,
  at: DateTime.utc(2026, 12, 3, 9),
  by: by,
  bySeed: bySeed,
  code: code,
  text: text,
  marks: [wire.ChatFoundMark(start: 13, end: 20)],
);

void main() {
  group("Given a Find of 'the context' in Search,", () {
    late FakeApi api;
    late List<ChatFound> told;
    late List<Object> errors;
    late bool over;

    setUp(() async {
      api = FakeApi();
      told = [];
      errors = [];
      over = false;
      final listening = backendOver(api)
          .findInChat(const ChatId(search), 'the context')
          .listen(told.add, onError: errors.add, onDone: () => over = true);
      addTearDown(listening.cancel);
      await pumpEventQueue();
    });

    test('when it starts, '
        'then the server is asked for them as you typed them.', () {
      expect(api.calls, [
        ['findInChat', search, 'the context'],
      ]);
    });

    test("when the server finds auditor's mail, "
        "then the app has every field of it the server's.", () async {
      api.chatFinds[search]!.single.add(
        wire.ChatFound(
          items: [
            foundBy(
              'mail-1',
              wire.ChatFoundKind.mailIn,
              by: 'auditor',
              bySeed: 'chat 23',
            ),
          ],
          done: false,
          more: false,
        ),
      );
      await pumpEventQueue();

      expect(told.last.items, [
        FoundItem(
          itemId: 'mail-1',
          kind: FoundKind.mailIn,
          at: DateTime.utc(2026, 12, 3, 9),
          name: 'auditor',
          seed: 'chat 23',
          text: 'How full its context is.',
        ),
      ]);
    });

    test(
      'when the server finds one of each kind, and one the app has no word for, '
      'then the app has each in its order, less that one.',
      () async {
        api.chatFinds[search]!.single.add(
          wire.ChatFound(
            items: [
              foundBy('1', wire.ChatFoundKind.yours),
              foundBy('2', wire.ChatFoundKind.agent),
              foundBy('3', wire.ChatFoundKind.mailIn),
              foundBy('4', wire.ChatFoundKind.mailOut),
              foundBy('5', wire.ChatFoundKind.unknown),
              foundBy('6', wire.ChatFoundKind.decision),
              foundBy('7', wire.ChatFoundKind.page),
              foundBy('8', wire.ChatFoundKind.thread),
              foundBy('9', wire.ChatFoundKind.attached),
            ],
            done: false,
            more: false,
          ),
        );
        await pumpEventQueue();

        expect(
          [for (final item in told.last.items) (item.itemId, item.kind)],
          [
            ('1', FoundKind.yours),
            ('2', FoundKind.agent),
            ('3', FoundKind.mailIn),
            ('4', FoundKind.mailOut),
            ('6', FoundKind.decision),
            ('7', FoundKind.page),
            ('8', FoundKind.thread),
            ('9', FoundKind.attached),
          ],
        );
      },
    );

    test('when the server finds decision p4, '
        'then the app names it P4.', () async {
      api.chatFinds[search]!.single.add(
        wire.ChatFound(
          items: [foundBy('p4', wire.ChatFoundKind.decision, code: 'p4')],
          done: false,
          more: false,
        ),
      );
      await pumpEventQueue();

      expect(told.last.items.single.name, 'P4');
    });

    test(
      'when the server says only that it has read back to 28 November, '
      'then the app has that day, nothing found, and more to come.',
      () async {
        api.chatFinds[search]!.single.add(
          wire.ChatFound(
            items: [],
            readBackTo: DateTime.utc(2026, 11, 28, 9),
            done: false,
            more: false,
          ),
        );
        await pumpEventQueue();

        final ChatFound(:items, :readBackTo, :done) = told.last;
        expect(
          (items.length, readBackTo, done),
          (0, DateTime.utc(2026, 11, 28, 9), false),
        );
      },
    );

    test('when the server stops at as many as it tells, '
        'then the app has its last word, with more left.', () async {
      api.chatFinds[search]!.single.add(
        wire.ChatFound(items: [], done: true, more: true),
      );
      await pumpEventQueue();

      expect((told.last.done, told.last.more), (true, true));
    });

    test('when the server refuses it, '
        "then it ends with the refusal in the server's words.", () async {
      api.chatFinds[search]!.single.addError(
        wire.AgentException(
          kind: wire.AgentErrorKind.notFound,
          message: 'no chat 2',
        ),
      );
      await pumpEventQueue();

      expect(
        errors.single,
        isA<Refused>().having((it) => it.reason, 'reason', 'No chat 2.'),
      );
    });

    test(
      'when it ends with no last word, as the connection drops, '
      'then the server is asked no second time, and the Find ends.',
      () async {
        await api.chatFinds[search]!.single.close();
        await pumpEventQueue();

        expect((asked: api.calls.length, over: over), (asked: 1, over: true));
      },
    );
  });
}
