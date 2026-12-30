import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_find.dart';
import 'package:ruddr_flutter/src/shell/chat_find.dart' show FoundInMessages;
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/list_groups.dart' show ListSection;
import 'package:ruddr_flutter/src/widgets/count_pill.dart' show CountBadge;

// What a Find among your chats found in their messages (A630; design page
// 133), as its tests tell it and read it, on both devices.

/// [chat]'s newest message that says what Find looks for: [text], [by] you
/// or its agent, at [at], one of [count], the chat's item [itemId], or in the
/// thread [inThread] when given.
MessagesIn saysIn(
  Chat chat,
  String text, {
  FoundKind by = FoundKind.agent,
  required DateTime at,
  int count = 1,
  String? itemId,
  FoundItem? inThread,
}) => MessagesIn(
  chat: chat.id,
  newest:
      inThread ??
      FoundItem(
        itemId: itemId ?? 'said-in-${chat.id.value}',
        kind: by,
        at: at,
        text: text,
      ),
  at: at,
  by: by,
  count: count,
);

/// The row under Messages of the chat named [name].
Finder messageRowOf(String name) => find.descendant(
  of: find.byType(FoundInMessages),
  matching: find.byWidgetPredicate(
    (widget) => widget is ChatRow && widget.chat.name == name,
  ),
);

/// The rows under Messages, down it: each chat's name, the message on its
/// line, the day it says, and how many it counts, none where it counts none.
List<({String chat, String line, String day, int? count})> messageRows(
  WidgetTester tester,
) => [
  for (final element
      in find
          .descendant(
            of: find.byType(FoundInMessages),
            matching: find.byType(ChatRow),
          )
          .evaluate())
    _rowOf(tester, element.widget as ChatRow),
];

({String chat, String line, String day, int? count}) _rowOf(
  WidgetTester tester,
  ChatRow row,
) {
  final of = find.byWidget(row);
  final texts = [
    for (final text in tester.widgetList<Text>(
      find.descendant(of: of, matching: find.byType(Text)),
    ))
      text.data ?? text.textSpan!.toPlainText(),
  ];
  final badge = find.descendant(of: of, matching: find.byType(CountBadge));
  return (
    chat: row.chat.name,
    // Its name and project, its day, then its message.
    line: texts[2],
    day: texts[1],
    count: badge.evaluate().isEmpty
        ? null
        : tester.widget<CountBadge>(badge).count,
  );
}

/// The heading over them, with how many it says; null while none stands.
(String, int?)? messagesHeading(WidgetTester tester) {
  final heading = find.descendant(
    of: find.byType(FoundInMessages),
    matching: find.byType(ListSection),
  );
  if (heading.evaluate().isEmpty) return null;
  final ListSection(:name, :count) = tester.widget<ListSection>(heading);
  return (name, count);
}

/// The chats named under Messages, down it.
List<String> messageChats(WidgetTester tester) => [
  for (final row in messageRows(tester)) row.chat,
];
