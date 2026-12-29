import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/find_field.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/rail_find.dart';

import 'app.dart' show composerField, mouseIn;
import 'keys.dart' show pressKey;
import 'list_find.dart' show typeInFind;
import 'motion.dart';
import 'threads.dart' show iconNamed;

// The rail's Find (design page 129, state go; L646), as its tests open it,
// type in it and read what it found.

/// The rail's Find's field, while it's open.
Finder get railFind =>
    find.descendant(of: find.byType(Rail), matching: find.byType(FindField));

/// The magnifier in the rail's head, in Chats or in Projects.
Finder get railGlass => find.descendant(
  of: find.byType(Rail),
  matching: find.byType(RailFindGlass),
);

/// Its ×.
Finder get closeRailFind =>
    find.descendant(of: railFind, matching: iconNamed(FindField.closeLabel));

/// Clicks the magnifier in the rail's head with a mouse, which goes off it
/// then, so that no tip of what takes its place shows.
Future<void> pressRailGlass(WidgetTester tester) async {
  final mouse = await mouseIn(tester);
  await mouse.moveTo(tester.getCenter(railGlass));
  await mouse.down(tester.getCenter(railGlass));
  await mouse.up();
  await mouse.moveTo(Offset.zero);
}

/// Clicks it so, and lets Find come to rest.
Future<void> clickRailGlass(WidgetTester tester) async {
  await pressRailGlass(tester);
  await settle(tester);
}

/// Presses Ctrl+K, and lets what it opens come to rest.
Future<void> pressFindChat(WidgetTester tester) async {
  await pressKey(tester, LogicalKeyboardKey.keyK, ctrl: true);
  await settle(tester);
}

/// Presses [key] where the keys are, and lets what it does come to rest.
Future<void> pressAndSettle(WidgetTester tester, LogicalKeyboardKey key) async {
  await pressKey(tester, key);
  await settle(tester);
}

/// Types [words] in the rail's Find.
Future<void> typeInRailFind(WidgetTester tester, String words) =>
    typeInFind(tester, find.byType(Rail), words);

/// The chats the rail's Find found, down the list, those under Archived last.
List<String> railFound(WidgetTester tester) => [
  for (final row in tester.widgetList<ChatRow>(_foundRows)) row.chat.name,
];

/// The one Enter opens, the row that's selected; null with none.
String? railReady(WidgetTester tester) => tester
    .widgetList<ChatRow>(_foundRows)
    .where((row) => row.selected)
    .map((row) => row.chat.name)
    .firstOrNull;

/// The row of the chat named [name] among those it found.
Finder foundRowOf(String name) => find.descendant(
  of: find.byType(FoundChats),
  matching: find.byWidgetPredicate(
    (widget) => widget is ChatRow && widget.chat.name == name,
  ),
);

Finder get _foundRows => find.descendant(
  of: find.byType(FoundChats),
  matching: find.byType(ChatRow),
);

/// What the open chat's box holds: its words, where its cursor is, and
/// whether it has the keys.
({String words, int cursor, bool keys}) boxStands(WidgetTester tester) {
  final box = tester.widget<EditableText>(composerField);
  return (
    words: box.controller.text,
    cursor: box.controller.selection.baseOffset,
    keys: box.focusNode.hasFocus,
  );
}
