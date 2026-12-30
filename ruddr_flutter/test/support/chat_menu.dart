import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/chat_menu.dart';
import 'package:ruddr_flutter/src/shell/delete_sheet.dart';
import 'package:ruddr_flutter/src/shell/menu_toast.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/widgets/control.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/toast.dart';

import 'agents_page_fixtures.dart';
import 'app.dart';
import 'captures.dart';
import 'descendant.dart';
import 'motion.dart';
import 'phone.dart';

/// Starts the app on [backend] in a desktop window the size of a drawing,
/// or [window], at one pixel a point, at the time design page 17's rows
/// were drawn, or [at], and opens [chat] when given, letting what comes in
/// come.
Future<void> showAgentsPage(
  WidgetTester tester,
  FakeBackend backend, {
  ChatId? chat,
  Size window = desktopDrawing,
  DateTime? at,
  List<Override> overrides = const [],
}) async {
  setWindowSize(tester, window);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(at ?? AgentsPage.drawnAt),
    overrides: overrides,
  );
  await readDecisions(tester);
  if (chat != null) await showChat(tester, chat);
  await letItEnd(tester);
}

/// Starts the app on [backend] at the phone drawing's size, at the time
/// design page 17's rows were drawn, or [at], and pushes [chat] over Home
/// when given, letting it slide in.
Future<void> showAgentsPageOnPhone(
  WidgetTester tester,
  FakeBackend backend, {
  ChatId? chat,
  DateTime? at,
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(at ?? AgentsPage.drawnAt),
  );
  await readDecisions(tester);
  if (chat != null) await showChat(tester, chat);
  await letItEnd(tester);
}

/// Pumps the frames that let what started end: the one that moves it past
/// motion.md's limit, and the one after.
Future<void> letItEnd(WidgetTester tester) async {
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Opens [chat]'s agent's screen in its chat's place, as Open its terminal on its
/// card does, and lets it come in.
Future<void> showAgentScreen(WidgetTester tester, ChatId chat) async {
  ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(openScreenProvider.notifier).open(chat);
  await tester.pump();
  await letItEnd(tester);
}

/// The rail's row of the chat named [name].
Finder railRowOf(String name) => find.descendant(
  of: find.byType(Rail),
  matching: find.byWidgetPredicate(
    (widget) => widget is ChatRow && widget.chat.name == name,
  ),
);

/// Right-clicks what [finder] finds at [at] in it, its centre unless given,
/// with a mouse, as a menu is asked for, and lets the frame that opens it
/// come.
Future<void> rightClick(
  WidgetTester tester,
  Finder finder, {
  Offset? at,
}) async {
  await rightClickAlone(tester, finder, at: at);
  await tester.pump();
  await tester.pump();
}

/// Right-clicks what [finder] finds at [at] in it, as [rightClick] does,
/// with no frame after it.
Future<void> rightClickAlone(
  WidgetTester tester,
  Finder finder, {
  Offset? at,
}) async {
  final where = at == null
      ? tester.getCenter(finder)
      : tester.getTopLeft(finder) + at;
  final mouse = await tester.startGesture(
    where,
    kind: PointerDeviceKind.mouse,
    buttons: kSecondaryMouseButton,
  );
  await mouse.up();
  await mouse.removePointer();
}

/// The open chat's ⋯, at its header's end.
Finder get headerMenu => find.descendant(
  of: find.byType(ChatMenuButton),
  matching: find.bySemanticsLabel('More'),
);

/// The menu that shows.
Finder get chatMenu => find.byType(ChatMenuPanel);

/// What the menu that shows holds, in its order: each item's words, a row
/// of buttons as its word and its buttons' names, `New: New thread · New
/// page · New terminal`, and `—` for a line between them.
String menuOf(WidgetTester tester) => [
  for (final widget in tester.widgetList<Widget>(
    find.descendant(
      of: chatMenu,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is MenuItem ||
            widget is MenuDivider ||
            widget is MenuButtonsRow,
      ),
    ),
  ))
    switch (widget) {
      MenuItem(:final label) => label,
      MenuButtonsRow(:final label, :final buttons) =>
        '$label: ${buttons.map((button) => button.label).join(' · ')}',
      _ => '—',
    },
].join(', ');

/// The item of the menu that shows that says [label], or the button of its
/// row of buttons that [label] names, as New's New page.
Finder menuItem(String label) => find.descendant(
  of: chatMenu,
  matching: find.byWidgetPredicate(
    (widget) =>
        (widget is MenuItem && widget.label == label) ||
        (widget is Control && widget.label == label),
  ),
);

/// Opens the open chat's ⋯, or the phone's ⋮, and chooses its [item], and
/// lets what that moves end.
Future<void> chooseInChatMenu(WidgetTester tester, String item) async {
  await tester.tap(headerMenu);
  await settle(tester);
  await tester.tap(menuItem(item));
  await settle(tester);
}

/// Delete's sheet, while it shows.
Finder get deleteSheet => find.byType(DeleteSheet);

/// Finds what [finder] finds in Delete's sheet.
Finder inDeleteSheet(Finder finder) =>
    descendant(of: deleteSheet, matching: finder);

/// The archived chats' foot at the list's end.
Finder get archivedFoot => find.descendant(
  of: find.byType(ArchivedChats),
  matching: find.byType(ArchivedFoot),
);

/// The archived chats' foot in a project's Overview.
Finder get overviewArchivedFoot => find.descendant(
  of: find.byType(ProjectOverview),
  matching: find.byType(ArchivedFoot),
);

/// The archived chats' row of the chat named [name].
Finder archivedRowOf(String name) => find.descendant(
  of: find.byType(ArchivedChats),
  matching: find.byWidgetPredicate(
    (widget) => widget is ChatRow && widget.chat.name == name,
  ),
);

/// The archived chats' rows, in their order down the list.
List<String> archivedRows(WidgetTester tester) {
  final rows = tester
      .widgetList<ChatRow>(
        find.descendant(
          of: find.byType(ArchivedChats),
          matching: find.byType(ChatRow),
        ),
      )
      .toList();
  rows.sort(
    (a, b) => tester
        .getTopLeft(find.byWidget(a))
        .dy
        .compareTo(tester.getTopLeft(find.byWidget(b)).dy),
  );
  return [for (final row in rows) row.chat.name];
}

/// The toast of a chat started fresh, while it shows.
Finder get freshToast => find.descendant(
  of: find.byType(FreshToastLayer),
  matching: find.byType(ToastBody),
);

/// Finds what [finder] finds in the toast of a chat started fresh.
Finder inFreshToast(Finder finder) =>
    descendant(of: freshToast, matching: finder);

/// The toast of words a chat's menu leaves, as a refusal's, while it
/// shows.
Finder get menuToast => find.descendant(
  of: find.byType(MenuToastLayer),
  matching: find.byType(ToastBody),
);

/// Finds what [finder] finds in the toast of words a chat's menu leaves.
Finder inMenuToast(Finder finder) =>
    descendant(of: menuToast, matching: finder);

/// The Overview's row of the chat named [name].
Finder overviewRowOf(String name) => find.byWidgetPredicate(
  (widget) => widget is TreeRowFrame && widget.chat?.name == name,
);

/// The menu button of the Overview's row of the chat named [name].
Finder overviewMenuOf(String name) => find.descendant(
  of: overviewRowOf(name),
  matching: find.bySemanticsLabel('More'),
);

/// The archived chat's bar at its foot.
Finder get archivedBar => find.byType(ArchivedBar);

/// Whether a phone's sheet shows the menu, rather than a menu under its
/// control.
bool menuInSheet(WidgetTester tester) =>
    Popover.inSheet(tester.element(chatMenu));
