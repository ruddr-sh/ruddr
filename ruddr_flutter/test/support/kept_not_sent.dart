import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/goals.dart' show GoalLine;
import 'package:ruddr_flutter/src/model/shortcuts.dart' show MessageChip;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/pause.dart' show WaitLine;
import 'package:ruddr_flutter/src/shell/queue_link.dart';

import '../shell/queue_test.dart' show inThread;
import 'app.dart';
import 'cut_off.dart';
import 'fixtures.dart';

// A message of yours that waited for its agent, which ended first (S766;
// A557): the server keeps it in its chat as Not sent, by the item it waited
// by, on every device.

/// Your message [text] to an agent, sent at 14:30 as [sendId], which the
/// server keeps as [id] until that agent is up, or, given why it never went
/// in, [notSent], since that agent ended.
YourMessage keptMessage(
  String text, {
  String id = 'held:3',
  String? sendId = 'send-3',
  String? notSent,
  List<String> images = const [],
  List<MessageChip> chips = const [],
  GoalLine? goal,
}) => YourMessage(
  id: id,
  at: DateTime(2026, 11, 6, 14, 30),
  text: text,
  images: images,
  queued: true,
  held: true,
  notSent: notSent,
  chips: chips,
  sendId: sendId,
  goal: goal,
);

/// A server with every chat at rest, Search's thread ending with [yours],
/// and [images] the bytes of what they carry, by their ids there.
CutOff searchKeeping(
  List<YourMessage> yours, {
  List<Chat>? chats,
  Map<String, Uint8List> images = const {},
}) => CutOff(
  chats: chats ?? ChatState.atRest,
  projects: Projects.all,
  threads: {
    ChatState.search.id: [...ChatState.searchThread, ...yours],
  },
  images: {
    for (final MapEntry(key: id, value: bytes) in images.entries)
      (ChatState.search.id, id): bytes,
  },
  clock: drawingClock(),
);

/// Every chat at rest, Search archived at 14:40.
List<Chat> get searchArchived => [
  for (final chat in ChatState.atRest)
    chat.id == ChatState.search.id
        ? chat.copyWith(
            agentId: null,
            archivedAt: DateTime(2026, 11, 6, 14, 40),
          )
        : chat,
];

/// Holds [backend]'s answer to the next Send again, until the test ends.
void holdSendAgain(FakeBackend backend) {
  final held = Completer<void>();
  backend.holdSendAgain = held;
  addTearDown(held.complete);
}

/// Those of [messages] the open chat's thread shows, by their words, from the
/// top, each as often as it shows.
String fromTheTop(WidgetTester tester, List<String> messages) {
  final shown = [
    for (final words in messages)
      for (final element in inThread(words).evaluate())
        (
          words: words,
          top: tester
              .getTopLeft(find.byElementPredicate((each) => each == element))
              .dy,
        ),
  ]..sort((a, b) => a.top.compareTo(b.top));
  return [for (final (:words, top: _) in shown) words].join(' / ');
}

/// What each line under a message of yours reads, with what you can do
/// about it, as `Not sent · its agent ended · Send again · Edit`, from the
/// top.
List<String> linesUnderYours(WidgetTester tester) => [
  for (final line in find.byType(WaitLine).evaluate())
    _reads(tester, find.byElementPredicate((element) => element == line)),
];

String _reads(WidgetTester tester, Finder line) {
  final inLinks = find.descendant(
    of: find.descendant(of: line, matching: find.byType(QueueLink)),
    matching: find.byType(RichText),
  );
  final links = [
    for (final link in tester.widgetList<RichText>(inLinks))
      link.text.toPlainText(),
  ];
  final linked = inLinks.evaluate().toSet();
  final words = [
    for (final element
        in find
            .descendant(of: line, matching: find.byType(RichText))
            .evaluate())
      if (!linked.contains(element))
        (element.widget as RichText).text.toPlainText(),
  ].join();
  return words.replaceAllMapped('\uFFFC', (_) => links.removeAt(0));
}
