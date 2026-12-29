import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart'
    show RoleValue, RunsOnCard;
import 'package:ruddr_flutter/src/shell/new_team.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/role_menu.dart' show RoleMenuPanel;
import 'package:ruddr_flutter/src/shell/roles_view.dart';
import 'package:ruddr_flutter/src/shell/save_template.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import 'app.dart';
import 'descendant.dart';
import 'motion.dart';

// Starting from templates (A90): New team's sheet and its rows, and Roles
// and teams, as the tests find and drive them.

/// What the app reports failing while [action] runs, as a call to the
/// server that fails is reported, kept from failing the test.
Future<List<Object>> reportedBy(Future<void> Function() action) async {
  final errors = <Object>[];
  final report = FlutterError.onError;
  FlutterError.onError = (details) => errors.add(details.exception);
  try {
    await action();
  } finally {
    FlutterError.onError = report;
  }
  return errors;
}

/// The chat open in the window, if any.
ChatId? openChatOf(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(RuddrApp)),
).read(openChatIdProvider);

/// New team's sheet, while it shows.
Finder get teamSheet => find.byType(NewTeamSheet);

/// Finds what [finder] finds in New team's sheet.
Finder inTeamSheet(Finder finder) =>
    descendant(of: teamSheet, matching: finder);

/// The row of the team's agent named [name].
Finder teamRowOf(String name) => find.byWidgetPredicate(
  (widget) => widget is TeamRowView && widget.row.agent.name == name,
);

/// Finds what [finder] finds in the row of the agent named [name].
Finder inTeamRow(String name, Finder finder) =>
    find.descendant(of: teamRowOf(name), matching: finder);

/// Each agent of the team as its row shows it, in order: its name, its
/// role's chip and what it runs on, `app-reviewer · reviewer · Codex ·
/// astra · xhigh`.
List<String> teamRowsOf(WidgetTester tester) => [
  for (final row in tester.widgetList<TeamRowView>(find.byType(TeamRowView)))
    [
      row.row.agent.name,
      for (final chip in tester.widgetList<HeaderChip>(
        inTeamRow(row.row.agent.name!, find.byType(HeaderChip)),
      ))
        chip.label,
    ].join(' · '),
];

/// Each agent of the team as its row says it on the phone, in order: its
/// name, then its role and what it runs on, on the line under it,
/// `reviewer · reviewer · Codex · sol · high`.
List<String> phoneTeamRowsOf(WidgetTester tester) => [
  for (final row in find.byType(TeamRowView).evaluate())
    [
      for (final text
          in find
              .descendant(
                of: find.byWidget(row.widget),
                matching: find.byType(Text),
              )
              .evaluate())
        ?(text.widget as Text).data,
    ].join(' · '),
];

/// The card of the team's agent named [name], raised from its row on the
/// phone.
Finder cardOfMember(String name) => find.byWidgetPredicate(
  (widget) => widget is RunsOnCard && widget.title?.name == name,
);

/// Finds what [finder] finds in the card of the team's agent named
/// [name].
Finder inMemberCard(String name, Finder finder) =>
    find.descendant(of: cardOfMember(name), matching: finder);

/// The chip saying [label], outlined, wherever it shows.
Finder chipSaying(String label) => find.byWidgetPredicate(
  (widget) => widget is HeaderChip && widget.label == label,
);

/// The menu's item saying [label], in whatever menu shows.
Finder itemSaying(String label) => find.byWidgetPredicate(
  (widget) => widget is MenuItem && widget.label == label,
);

/// The button saying [label], wherever it shows.
Finder buttonSaying(String label) => find.byWidgetPredicate(
  (widget) => widget is Button && widget.label == label,
);

/// The icon button whose label is [label], wherever it shows.
Finder iconButtonSaying(String label) => find.byWidgetPredicate(
  (widget) => widget is IconButtonGhost && widget.label == label,
);

/// Opens a new chat by Chats' +, unless one is open, and the Role of its
/// card, standing in its chat area, letting each come.
Future<void> openNewChatsRole(WidgetTester tester) async {
  await tapPlus(tester);
  await settle(tester);
  await tester.tap(
    find.descendant(
      of: find.byType(RunsOnCard),
      matching: find.byType(RoleValue),
    ),
  );
  await settle(tester);
}

/// Picks what reads [label] in the open Role, scrolled into sight, letting
/// what it opens come.
Future<void> pickInRole(WidgetTester tester, String label) async {
  final item = find.descendant(
    of: find.byType(RoleMenuPanel),
    matching: itemSaying(label),
  );
  await tester.ensureVisible(item);
  await settle(tester);
  await tester.tap(item);
  await settle(tester);
}

/// Opens New team on the template named [from], or on Empty, as a new
/// chat's Role offers them, its one way in (navigation.md, *One + per
/// page*), and lets its sheet grow in.
Future<void> openNewTeam(WidgetTester tester, String from) async {
  await openNewChatsRole(tester);
  await pickInRole(tester, from);
}

/// Opens the chip saying [chip] and chooses [item] in its menu, letting
/// what moves end.
Future<void> chooseInChip(WidgetTester tester, String chip, String item) async {
  await tester.tap(chipSaying(chip));
  await settle(tester);
  await tester.tap(itemSaying(item));
  await settle(tester);
}

/// Roles and teams, while it shows.
Finder get rolesView => find.byType(RolesTeamsView);

/// Finds what [finder] finds in Roles and teams.
Finder inRolesView(Finder finder) =>
    descendant(of: rolesView, matching: finder);

/// Opens Roles and teams by Roles and teams… at a new chat's Role's foot,
/// its one way in (navigation.md, *One + per page*), and lets it come.
Future<void> openRolesAndTeams(WidgetTester tester) async {
  await openNewChatsRole(tester);
  await pickInRole(tester, 'Roles and teams…');
}

/// Roles and teams' list, while it shows.
Finder get templateList => inRolesView(find.byType(TemplateList));

/// What says [text] in Roles and teams' list.
Finder listRowSaying(String text) =>
    find.descendant(of: templateList, matching: find.text(text));

/// The scroll that holds what [finder] finds, the nearest.
Finder scrollHolding(Finder finder) =>
    find.ancestor(of: finder, matching: find.byType(Scrollable)).first;

/// What the open menu's items say, in order.
List<String> menuItemsOf(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(find.byType(MenuItem)))
    item.label,
];

/// Adds a member in [role] by New team's Add a member, brought into sight
/// first as the sheet's rows scroll, letting what moves end.
Future<void> addMember(WidgetTester tester, String role) async {
  final add = inTeamSheet(find.text('Add a member'));
  await tester.ensureVisible(add);
  await settle(tester);
  await tester.tap(add);
  await settle(tester);
  await tester.tap(itemSaying(role));
  await settle(tester);
}

/// Teams' + in Roles and teams, on the desktop or the phone, which names
/// a new team, or, while a team runs, opens a menu of Empty team and the
/// running teams, which Save as a template (small-r4/p2 A).
Finder get teamsPlus => descendant(
  of: find.byType(TemplateList),
  matching: iconButtonSaying('New team template'),
);

/// Opens Roles and teams from a new chat's Role, then clicks Teams' +, and
/// lets what it opens come.
Future<void> openTeamsPlus(WidgetTester tester) async {
  await openRolesAndTeams(tester);
  await tester.tap(teamsPlus);
  await settle(tester);
}

/// What the menu Teams' + opens holds, in its order: each item's words,
/// and `—` for a line between them.
String teamsPlusMenuOf(WidgetTester tester) => [
  for (final widget in tester.widgetList<Widget>(
    find.descendant(
      of: find.byType(MenuPanel),
      matching: find.byWidgetPredicate(
        (widget) => widget is MenuItem || widget is MenuDivider,
      ),
    ),
  ))
    widget is MenuItem ? widget.label : '—',
].join(', ');

/// Opens Save as a template's sheet for the team of the chat named [name],
/// picked in Teams' +, and lets it grow in.
Future<void> openSaveFromTeams(WidgetTester tester, String name) async {
  await openTeamsPlus(tester);
  await tester.tap(itemSaying(name));
  await settle(tester);
}

/// Save as a template's sheet, while it shows.
Finder get saveTemplateSheet => find.byType(SaveTemplateSheet);

/// Finds what [finder] finds in Save as a template's sheet.
Finder inSaveTemplateSheet(Finder finder) =>
    descendant(of: saveTemplateSheet, matching: finder);

/// Save as a template's name field.
Finder get templateNameField => inSaveTemplateSheet(find.byType(EditableText));

/// The words Roles and teams' list shows, in order.
List<String> rolesListOf(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: templateList, matching: find.byType(Text)),
  ))
    ?text.data,
];

/// Why what you wrote isn't saved, as the line under it in [place] says it,
/// with what it offers (A569): "Its file changed at 14:31. Your changes
/// aren't saved. · Save my changes · Use the file's version", on the phone in
/// two lines; null while no line shows.
String? unsavedIn(WidgetTester tester, Finder place) {
  final lines = <String>[];
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: descendant(of: place, matching: find.byType(UnsavedLine)),
      matching: find.byType(Text),
    ),
  )) {
    // Each act stands in the last line's words.
    switch (text.data) {
      case final act? when lines.lastOrNull?.contains('\uFFFC') ?? false:
        lines.last = lines.last.replaceFirst('\uFFFC', act);
      case final data:
        lines.add(data ?? text.textSpan!.toPlainText());
    }
  }
  return lines.isEmpty ? null : lines.join('\n');
}
