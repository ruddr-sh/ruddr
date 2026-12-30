import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart' show WidgetTester;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/thread.dart';

import 'fixtures.dart';
import 'motion.dart' show settle;
import 'semantics.dart' show screenReaderNodes;

// What a screen reader hears of the steps at a chat's foot, and of an agent's words
// among them, on both devices: in Search's chat, under your question.

/// Search's agent's read of [name], in Search's folder, at 14:[minute].
ToolCall readsFile(String name, {required int minute}) => ToolCall(
  id: name,
  at: DateTime(2026, 11, 6, 14, minute),
  name: 'Read',
  kind: ToolKind.read,
  files: ['lib/src/search/$name'],
);

/// Its start of [chat]'s agent, at 14:[minute].
TeamCall startsAgent(ChatId chat, {required int minute}) => TeamCall(
  id: 'started',
  at: DateTime(2026, 11, 6, 14, minute),
  kind: TeamCallKind.started,
  text: 'Fix the retry.',
  toChat: chat,
);

/// What Search's agent says, [text], as its message [id], at 14:[minute].
AgentMessage saysThere(String id, String text, {required int minute}) =>
    AgentMessage(id: id, at: DateTime(2026, 11, 6, 14, minute), text: text);

/// The reviewer's [text] to it, which starts a turn you didn't, at 14:[minute].
FromAgent reviewerSays(String text, {required int minute}) => FromAgent(
  id: 'mail',
  at: DateTime(2026, 11, 6, 14, minute),
  text: text,
  terminal: 't12',
  name: 'reviewer',
);

/// Search and Retry fix, your question in Search's chat and what's under it,
/// its agent's [steps] and words.
FakeBackend searchAfter(List<ThreadItem> steps) => FakeBackend(
  chats: [ChatState.search, ChatState.retryFix],
  threads: {
    ChatState.search.id: [
      YourMessage(
        id: 'asked',
        at: DateTime(2026, 11, 6, 14, 10),
        text: 'Look at the empty search.',
      ),
      ...steps,
    ],
  },
);

/// Presses the one button a screen reader hears by [name], which words beside it can
/// say too, and waits out what that moves.
Future<void> pressHeard(WidgetTester tester, String name) async {
  final button = screenReaderNodes().singleWhere(
    (node) =>
        node.label == name &&
        node.getSemanticsData().hasAction(SemanticsAction.tap),
  );
  button.owner!.performAction(button.id, SemanticsAction.tap);
  await settle(tester);
}

/// How a screen reader hears what takes a tap and starts with each of [names]: as
/// a button or not, and whether open, where it says so. None for one it doesn't
/// reach.
List<(String, {bool button, bool? open})> heardAs(List<String> names) {
  final taps = [
    for (final node in screenReaderNodes().map(
      (node) => node.getSemanticsData(),
    ))
      if (node.hasAction(SemanticsAction.tap)) node,
  ];
  return [
    for (final name in names)
      for (final node in taps)
        if (node.label.split('\n').first == name)
          (
            name,
            button: node.flagsCollection.isButton,
            open: switch (node.flagsCollection.isExpanded) {
              Tristate.none => null,
              final open => open == Tristate.isTrue,
            },
          ),
  ];
}
