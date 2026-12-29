import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/chat_map.dart';
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart'
    show replyInThreadDraft;
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;

import 'app.dart';
import 'fixtures.dart';
import 'images.dart' show searchScreen;
import 'motion.dart' show settle;
import 'thread_fixtures.dart';
import 'threads.dart';

// A reply you began on one device on a message further back in its chat than
// the other has read (A626; threads.md, *Reply in thread*).

/// Design pages' agent's message, early in its chat.
final lamp = AgentMessage(
  id: 'lamp',
  at: Threaded.at(9, 0),
  text: 'The lamp at the far mooring stays lit.',
);

/// A picture alone, as you sent it early in Design pages.
final quay = YourMessage(
  id: 'quay',
  at: Threaded.at(9, 0),
  text: '',
  images: const ['quay.png'],
);

/// Design pages, [source] its first message with your question on each of its
/// [drawings] and the agent's answer after it, which the app reads two at a
/// time: as many pages back from its newest one. It has one thread, Done until
/// Clear all, and another device began one on [source], or on its words [on],
/// with [draft].
FakeBackend begunFarBack(
  ThreadItem source, {
  required String draft,
  QuotedWords? on,
  int drawings = 3,
}) {
  final chat = Threaded.chat.id;
  final backend = FakeBackend(
    chats: [Threaded.chat],
    projects: Projects.all,
    threads: {
      chat: [
        source,
        for (var at = 1; at <= drawings; at++) ...[
          YourMessage(
            id: 'ask-$at',
            at: Threaded.at(10, at * 2),
            text: 'What does drawing $at show?',
          ),
          AgentMessage(
            id: 'answer-$at',
            at: Threaded.at(10, at * 2 + 1),
            // Taller than the window, so the chat reads no page to fill it.
            text: List.filled(60, 'Drawing $at shows its berth.').join('\n\n'),
          ),
        ],
      ],
    },
    pageSize: 2,
    chatThreads: {
      chat: [Threaded.done],
    },
    threadItems: Threaded.threadItems,
    images: {(chat, 'quay.png'): searchScreen()},
  );
  backend.boxDrafts.write(
    replyInThreadDraft(chat, source.id, on).place!,
    BoxDraft(
      text: draft,
      extra: jsonEncode({
        'from': {'item': source.id, 'words': ?on?.toJson()},
      }),
    ),
  );
  return backend;
}

/// The map of [begunFarBack]'s chat on as many [drawings], in stretches of a
/// page each, by which the chat opens far up.
ChatMap mapOfFarBack({required int drawings}) => ChatMap(
  stretches: [
    MapStretch(cursor: '2', from: lamp.at, to: Threaded.at(10, 2)),
    for (var at = 2; at <= drawings; at++)
      MapStretch(
        cursor: '${at * 2}',
        from: Threaded.at(10, at * 2 - 1),
        to: Threaded.at(10, at * 2),
      ),
    MapStretch(
      from: Threaded.at(10, drawings * 2 + 1),
      to: Threaded.at(10, drawings * 2 + 1),
    ),
  ],
);

/// Finds what [finder] finds in the begun thread's card.
Finder inBegun(Finder finder) =>
    find.descendant(of: replyCard, matching: finder);

/// What the begun thread's card's title reads, as you'd type over it.
String begunTitle(WidgetTester tester) => tester
    .widget<EditableText>(inBegun(find.byType(EditableText)).first)
    .controller
    .text;

/// Sends the begun thread from its card's box.
Future<void> sendBegun(WidgetTester tester) async {
  await tester.tap(inBegun(find.byType(SendButton)));
  await deliver(tester);
  await settle(tester);
}
