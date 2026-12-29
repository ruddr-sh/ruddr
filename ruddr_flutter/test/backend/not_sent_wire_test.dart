import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show NoMessage, Refused;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver;

// A message of yours the server kept for an agent that ended first (S766):
// its item says why it never went in and what you picked in it, and Send
// again and Edit go by that item.

/// Your message "Try /simplify", as the server keeps it for its agent.
wire.ChatItem _kept({String? notSent, List<wire.MessageChip>? chips}) =>
    wire.ChatItem(
      id: 'held:3',
      kind: wire.ChatItemKind.userText,
      at: DateTime.utc(2026, 11, 6, 14, 30),
      text: 'Try /simplify',
      sendId: 'send-3',
      held: true,
      queued: true,
      running: false,
      truncated: false,
      notSent: notSent,
      chips: chips,
    );

void main() {
  test('Given a message of yours whose agent ended before it went in, '
      'when the app maps it, '
      'then it says why, and which send of yours it is.', () {
    final message = itemOf(_kept(notSent: 'its agent ended'))! as YourMessage;

    expect((message.notSent, message.sendId), ('Its agent ended.', 'send-3'));
  });

  test('Given a message of yours that waits, from a server before S766, '
      'when the app maps it, '
      'then it says no reason, and holds no pick.', () {
    final message = itemOf(_kept())! as YourMessage;

    expect((message.notSent, message.chips.length), (null, 0));
  });

  test(
    'Given a message of yours the server keeps with the command simplify picked in it, '
    'when the app maps it, '
    'then it holds the pick where it stands in its words.',
    () {
      final message =
          itemOf(
                _kept(
                  chips: [
                    wire.MessageChip(
                      kind: wire.MessageChipKind.command,
                      start: 4,
                      end: 13,
                      value: 'simplify',
                    ),
                  ],
                ),
              )!
              as YourMessage;

      expect(message.chips, const [
        MessageChip(
          kind: ChipKind.command,
          start: 4,
          end: 13,
          value: 'simplify',
        ),
      ]);
    },
  );

  group('Given a message of yours Not sent in chat 2,', () {
    late FakeApi api;
    late ServerBackend backend;

    setUp(() {
      api = FakeApi();
      backend = backendOver(api);
    });

    test('when you send it again, '
        'then the server is asked to send that message again.', () async {
      await backend.sendAgain(const ChatId(2), 'held:3');

      expect(api.calls, [
        ['sendAgain', 2, 'held:3'],
      ]);
    });

    test('when you send it again and the server refuses it, '
        "then the refusal comes in the server's words.", () async {
      api.sendAgainRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.stopped,
        message: 'its chat is archived',
      );

      final refusal = await backend
          .sendAgain(const ChatId(2), 'held:3')
          .then<Object?>((_) => null, onError: (Object error) => error);

      expect(
        refusal,
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          'Its chat is archived.',
        ),
      );
    });

    test('when you take it back and the server keeps it no more, '
        'then the refusal says that there is no such message.', () async {
      api.cancelRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.notFound,
        message: 'no message held:3 in chat 2',
      );

      final refusal = await backend
          .cancel(const ChatId(2), 'held:3')
          .then<Object?>((_) => null, onError: (Object error) => error);

      expect(refusal, isA<NoMessage>());
    });

    test(
      'when you take it back as it goes again, '
      "then the refusal comes in the server's words, the message there still.",
      () async {
        api.cancelRefusal = wire.AgentException(
          kind: wire.AgentErrorKind.invalid,
          message: 'message held:3 is going in already',
        );

        final refusal = await backend
            .cancel(const ChatId(2), 'held:3')
            .then<Object?>((_) => null, onError: (Object error) => error);

        expect(
          refusal,
          allOf(
            isNot(isA<NoMessage>()),
            isA<Refused>().having(
              (refused) => refused.reason,
              'reason',
              'Message held:3 is going in already.',
            ),
          ),
        );
      },
    );
  });
}
