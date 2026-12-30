import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_find.dart';
import 'package:ruddr_flutter/src/shell/chat_find_view.dart';
import 'package:ruddr_flutter/src/shell/files_view.dart' show filesFindPause;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;
import 'package:ruddr_flutter/src/widgets/control.dart';
import 'package:ruddr_flutter/src/widgets/found_words.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart' show Avatar;

import 'chat_menu.dart' show chooseInChatMenu;
import 'keys.dart';
import 'motion.dart';
import 'thread_fixtures.dart';

// Find in a chat (A550), as its tests ask for it, tell it what it finds, and
// read what it lists and lights.

/// Where you type what a chat's Find looks for.
Finder get chatFindWords => find.descendant(
  of: find.byType(ChatFindField),
  matching: find.byType(EditableText),
);

/// Opens the Find of the chat showing by Ctrl+F.
Future<void> openChatFind(WidgetTester tester) async {
  await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
  await settle(tester);
}

/// Opens the Find of the chat showing from its ⋮.
Future<void> chooseChatFind(WidgetTester tester) async {
  await chooseInChatMenu(tester, 'Find in this chat');
  await settle(tester);
}

/// Types [words] in the chat's Find, and waits until it looks for them.
Future<void> lookInChat(WidgetTester tester, String words) async {
  await tester.enterText(chatFindWords, words);
  await tester.pump(filesFindPause);
  await tester.pump();
}

/// What the chat's Find that reads now [finds], drawn.
Future<void> tellFound(
  WidgetTester tester,
  FakeBackend backend,
  ChatFound finds,
) async {
  backend.chatFinds.single.finds(finds);
  await tester.pump();
  await settle(tester);
}

/// The row of the chat's Find whose words are [text].
Finder foundRow(String text) => find.ancestor(
  of: find.descendant(
    of: find.byType(ChatFoundList),
    matching: find.text(text),
  ),
  matching: find.byType(Control),
);

/// How the row of the message saying [text] stands in what the chat's Find
/// lists: how far in from its edge its words start, how many faces it has, and
/// what a screen reader hears of when.
({double inset, int faces, String heard}) foundRowIn(
  WidgetTester tester,
  String text, {
  required String when,
}) {
  final row = foundRow(text);
  final words = find.descendant(of: row, matching: find.text(text));
  final hour = find.descendant(of: row, matching: find.textContaining(when));
  return (
    inset: tester.getTopLeft(words).dx - tester.getTopLeft(row).dx,
    faces: find
        .descendant(of: row, matching: find.byType(Avatar))
        .evaluate()
        .length,
    heard: tester.widget<Text>(hour).semanticsLabel ?? when,
  );
}

/// What the chat's Find lists, down it: each day with how many it holds,
/// and each row with who and when, and its words; then its last line.
List<String> foundList(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.byType(ChatFoundList),
      matching: find.byType(Text),
    ),
  ))
    text.data ?? text.textSpan!.toPlainText(),
];

/// What the chat's Find says it found, at its field's end, as `6 so far`;
/// null while it says nothing.
String? foundSaid(WidgetTester tester) {
  final said = find.descendant(
    of: find.byType(ChatFindField),
    matching: find.textContaining(RegExp(r'^\d+ (so far|found|of \d+)$')),
  );
  return said.evaluate().isEmpty ? null : tester.widget<Text>(said).data;
}

/// Whether the chat's Find has the keys, and the words it holds that are
/// selected.
({bool keys, String selected}) chatFindCursor(WidgetTester tester) {
  final field = tester.widget<EditableText>(chatFindWords);
  return (
    keys: field.focusNode.hasFocus,
    selected: field.controller.selection.textInside(field.controller.text),
  );
}

/// The row of the one you're on in the chat's Find's list, by its words;
/// null while you're on none.
String? foundOn(WidgetTester tester) {
  final on = find.descendant(
    of: find.byType(ChatFoundList),
    matching: find.byWidgetPredicate(
      (widget) => widget is Control && (widget.selected ?? false),
    ),
  );
  if (on.evaluate().isEmpty) return null;
  final words = find.descendant(
    of: find.descendant(of: on, matching: find.byType(FoundWords)),
    matching: find.byType(Text),
  );
  return tester.widget<Text>(words).data;
}

/// The stronger word of the open chat's thread, where it's drawn in the
/// window; null while it draws none.
Rect? strongWord(WidgetTester tester) {
  final thread = tester.renderObject<RenderBox>(find.byType(ThreadView));
  return switch (RenderFoundWords.strongIn(thread)) {
    final word? => MatrixUtils.transformRect(thread.getTransformTo(null), word),
    null => null,
  };
}

/// The words lit under [of], each as the characters it lights, those of a line
/// of code that goes on in rows one after another, in the order it draws them.
List<String> litIn(WidgetTester tester, Finder of) => [
  for (final lit in tester.renderObjectList<RenderFoundWords>(
    find.descendant(
      of: of,
      matching: find.byElementPredicate(
        (element) =>
            element is RenderObjectElement &&
            element.renderObject is RenderFoundWords,
      ),
    ),
  ))
    for (final match in lit.matchesIn())
      [
        for (final (:paragraph, :start, :end) in match.pieces)
          paragraph.text
              .toPlainText(includeSemanticsLabels: false)
              .substring(start, end),
      ].join(),
];

/// What page 129 finds of *context* in Design pages: today's two, five in
/// all, and a thread of days before.
abstract final class ContextFound {
  static final question = FoundItem(
    itemId: Threaded.askContext.id,
    kind: FoundKind.yours,
    at: Threaded.askContext.at,
    text: Threaded.askContext.text,
  );

  static final ring = FoundItem(
    itemId: 'ring',
    kind: FoundKind.agent,
    at: Threaded.at(11, 48),
    text: 'The ring beside Send is how full its context is, gold from 80%.',
  );

  static final exact = FoundItem(
    itemId: 'exact',
    kind: FoundKind.agent,
    at: DateTime(2026, 11, 11, 17, 21),
    text: 'Each answer says what it read, so the context is exact.',
  );

  static final ours = FoundItem(
    itemId: 'ours',
    kind: FoundKind.yours,
    at: DateTime(2026, 11, 11, 17, 20),
    text: "Is the context count the model's or ours?",
  );

  static final decision = FoundItem(
    itemId: 'decision',
    kind: FoundKind.decision,
    at: DateTime(2026, 11, 11, 16, 2),
    name: 'P4',
    text: 'Where does the context count stand?',
  );

  static final subscription = FoundItem(
    itemId: 'subscription',
    kind: FoundKind.thread,
    at: DateTime(2026, 11, 2, 10, 31),
    text: "A context the subscription doesn't say",
  );

  /// The six, as it still reads the chat back.
  static final soFar = ChatFound(
    items: [question, ring, exact, ours, decision, subscription],
    readBackTo: DateTime(2026, 10, 28, 9),
  );

  /// The chat's last three, once it has read all of it.
  static final rest = ChatFound(
    items: [
      for (final (at, text) in [
        (DateTime(2026, 10, 27, 18, 5), 'Each context has its own ring.'),
        (DateTime(2026, 10, 27, 9, 12), 'What is a context, in a line?'),
        (DateTime(2026, 10, 20, 15, 40), 'The context comes after the model.'),
      ])
        FoundItem(
          itemId: 'found at $at',
          kind: FoundKind.agent,
          at: at,
          text: text,
        ),
    ],
    done: true,
  );
}
