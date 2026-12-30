import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_view_size.dart';
import 'package:ruddr_flutter/src/theme/sizes.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver, heard;

// A170: a chat's model holds the history above its turn that fills the
// devices' view, runs there held as they show open; a member's leaves it
// for its thread to read; the window tells the server its largest view.

/// The server's item [id] of [kind] at 22:30 on 27 November.
wire.ChatItem itemOf(
  wire.ChatItemKind kind,
  String id, {
  String? text,
  int? wholeLength,
  String? wholeAt,
  wire.ChatPageLead? lead,
}) => wire.ChatItem(
  id: id,
  kind: kind,
  text: text,
  truncated: false,
  running: false,
  queued: false,
  wholeLength: wholeLength,
  wholeAt: wholeAt,
  lead: lead,
  at: DateTime.utc(2026, 11, 27, 22, 30),
);

void main() {
  test(
    "Given the server's model of chat 2 whose turn holds your message, a run's rest of six lines from call-1, read back with cursor 11, after which the turn isn't yours, "
    'when the window reads it, '
    'then its turn holds the rest as six lines from call-1, read with cursor 11, the turn not yours after them.',
    () async {
      final api = FakeApi()
        ..wholeModels[2] = wireModelOf(
          2,
          turn: wire.ChatTurn(
            items: [
              itemOf(wire.ChatItemKind.userText, 'ask', text: 'Go on.'),
              itemOf(
                wire.ChatItemKind.runRest,
                'rest:call-1',
                wholeLength: 6,
                wholeAt: '11',
                lead: wire.ChatPageLead(
                  yours: false,
                  turnEnded: false,
                  yourCalls: [],
                ),
              ),
            ],
          ),
        );

      final model = await backendOver(api).model(const ChatId(2));

      final rest = model.turn.items.whereType<RunRest>().single;
      expect(
        (rest.count, rest.firstId, rest.wholeAt, rest.lead?.yours),
        (6, 'call-1', '11', false),
      );
    },
  );

  test(
    "Given the server's model of a member's chat 12 that leaves out its fill, keyed '20@desktop', "
    'when the window reads it, '
    'then its model names the fill it leaves out by that key.',
    () async {
      final api = FakeApi()
        ..wholeModels[12] = wireModelOf(
          12,
          turn: wire.ChatTurn(items: [], before: '20', fillKey: '20@desktop'),
        );

      final model = await backendOver(api).model(const ChatId(12));

      expect(model.fillKey, '20@desktop');
    },
  );

  test("Given a desktop's largest view of a chat 1300 px tall, "
      "when the window opens the chats' models, "
      'then the server is told that view.', () async {
    final api = FakeApi();
    const view = LargestChatView(
      form: 'desktop',
      height: 1300,
      textWidth: 700,
      lineHeight: 20,
      glyphWidth: 7,
      bubbleExtra: 50,
      rowHeight: 30,
      cardHeight: 60,
    );

    heard(backendOver(api).watchModels(view: view));
    await pumpEventQueue();

    expect(
      [for (final told in api.viewsTold) (told?.form, told?.height)],
      [('desktop', 1300.0)],
    );
  });

  test(
    'Given a desktop whose largest display is 2560 by 1440, '
    'when its largest view of a chat is measured, '
    "then it is as tall as the display, its words no wider than the thread's column.",
    () {
      const display = Size(2560, 1440);

      final view = largestChatViewOf(phone: false, display: display);

      expect(
        (
          view.form,
          view.height == display.height,
          view.textWidth < Sizes.desktop.threadColumn!,
        ),
        ('desktop', true, true),
      );
    },
  );

  test(
    'Given a tablet whose screen is 1280 by 800, '
    'when its largest view of a chat is measured, '
    "then it is the screen upright, as tall as its longer side, its words no wider than the thread's column (A655).",
    () {
      const display = Size(1280, 800);

      final view = largestChatViewOf(phone: true, display: display);

      expect(
        (
          view.form,
          view.height == display.longestSide,
          view.textWidth < Sizes.tablet.threadColumn!,
        ),
        ('phone', true, true),
      );
    },
  );

  test(
    'Given a phone whose screen is 412 by 915, '
    'when its largest view of a chat is measured, '
    'then it is the screen upright, as tall as its longer side, its words narrower than its shorter.',
    () {
      const display = Size(915, 412);

      final view = largestChatViewOf(phone: true, display: display);

      expect(
        (
          view.form,
          view.height == display.longestSide,
          view.textWidth < display.shortestSide,
        ),
        ('phone', true, true),
      );
    },
  );
}
