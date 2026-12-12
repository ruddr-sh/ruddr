import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_terminals.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart' show KeyedTerminal;
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import 'app.dart';
import 'captures.dart' show desktopDrawing;
import 'motion.dart';
import 'pages.dart' show doorTo;
import 'phone.dart' show setPhoneDrawingSize;

// A chat's own terminals (A257; terminal.md, *A chat's own terminals*): its
// door, the side panel's tabs and the phone's sheet, as the tests find them.

/// Starts the app on [backend] in a desktop window [size] wide and tall,
/// the page's 1280 × 800 unless given, zoomed as a window's is, with [chat]
/// open, and lets its terminals' list come.
Future<void> startOnTerminals(
  WidgetTester tester,
  FakeBackend backend, {
  required ChatId chat,
  Size size = desktopDrawing,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  await showChat(tester, chat);
  await deliver(tester);
}

/// Starts the app on the phone on [backend], at the page's phone's size,
/// with [chat] open, and lets its doors row open as its terminals come.
Future<void> startPhoneOnTerminals(
  WidgetTester tester,
  FakeBackend backend, {
  required ChatId chat,
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend, onPhone: true);
  await showChat(tester, chat);
  await deliver(tester);
  await settle(tester);
}

/// The chat's door to its terminals, in its head or the phone's doors row.
Finder get terminalsDoor => doorTo(PanelKind.terminals);

/// The terminals' tabs, in the side panel's head or the phone's sheet.
Finder get terminalTabs => find.byType(TerminalTabs);

/// The names the terminals' tabs read, in their order.
List<String> tabsRead(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: terminalTabs, matching: find.byType(Text)),
  ))
    ?text.data,
];

/// The tab of the terminal named [name].
Finder tabOf(String name) =>
    find.descendant(of: terminalTabs, matching: find.text(name));

/// + in the terminals' head, which starts another.
Finder get newTerminalButton => find.descendant(
  of: terminalTabs,
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == 'New terminal',
  ),
);

/// The × of the tab of the terminal named [name].
Finder endOf(String name) => find.descendant(
  of: find.ancestor(of: tabOf(name), matching: find.byType(Row)).first,
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == 'End the terminal',
  ),
);

/// The terminal of yours that shows, its view in the side panel.
Finder get yourTerminal => find.byType(KeyedTerminal);

/// The phone's sheet of the chat's terminals.
Finder get terminalsSheet => find.byType(TerminalsSheet);

/// Clicks the chat's Terminals, and waits out the panel or the sheet
/// opening.
Future<void> openTerminals(WidgetTester tester) async {
  await tester.tap(terminalsDoor);
  await tester.pump();
  await settle(tester);
}
