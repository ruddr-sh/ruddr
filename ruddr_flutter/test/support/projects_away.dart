import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart' show TextField;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/chat_menu.dart';
import 'package:ruddr_flutter/src/shell/project_gone.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import 'fixtures.dart';
import 'motion.dart';

/// A project you're done with, and one whose folder you moved (agents.md;
/// design page 133's `#proj` and `#moved`), in made-up projects:
/// field_notebook with Observações and Contagens, and Cadernos, which you had
/// archived before.
abstract final class ProjectsAway {
  static final cadernosAway = DateTime(2026, 11, 2, 9);

  /// When field_notebook is archived, where it starts so.
  static final away = DateTime(2026, 11, 6, 14, 10);

  static final cadernos = ChatState.cadernos.copyWith(
    pausedAt: cadernosAway,
    archivedAt: cadernosAway,
  );

  static final chats = [
    for (final chat in ChatState.atRest)
      chat.id == cadernos.id ? cadernos : chat,
  ];

  /// field_notebook in use.
  static FakeBackend inUse() =>
      FakeBackend(chats: chats, projects: Projects.all);

  /// field_notebook archived at [away], its two chats with it.
  static FakeBackend archived() => FakeBackend(
    chats: [
      for (final chat in chats)
        chat.projectId == Projects.fieldNotebook.id && !chat.archived
            ? chat.copyWith(pausedAt: away, archivedAt: away)
            : chat,
    ],
    projects: [
      for (final project in Projects.all)
        project.id == Projects.fieldNotebook.id
            ? project.archivedSince(away)
            : project,
    ],
  );

  /// field_notebook with its folder gone, as [gone] says, and [folders] on
  /// the machine.
  static FakeBackend moved(
    FolderGone gone, {
    Set<String> folders = const {'/home/you/Books/field_notebook'},
  }) => FakeBackend(
    chats: chats,
    projects: [
      for (final project in Projects.all)
        project.id == Projects.fieldNotebook.id
            ? project.withGone(gone)
            : project,
    ],
    folders: folders,
  );
}

/// The Archived foot under the projects, at the list's foot.
Finder get projectsArchivedFoot => find.descendant(
  of: find.byType(ProjectList),
  matching: find.byType(ArchivedFoot),
);

/// How many the Archived foot under the projects counts; null while it
/// doesn't stand.
int? projectsArchived(WidgetTester tester) => projectsArchivedFoot
    .evaluate()
    .map((element) => (element.widget as ArchivedFoot).count)
    .firstOrNull;

/// What the menu that shows holds, in its order, and `—` for a line between
/// its items.
String projectMenuShown(WidgetTester tester) => [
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

/// The item of the project's menu that says [label].
Finder projectMenuItem(String label) => find.byWidgetPredicate(
  (widget) => widget is MenuItem && widget.label == label,
);

/// Chooses [label] in the project's menu that shows, and lets what it moves
/// end.
Future<void> chooseInProjectMenu(WidgetTester tester, String label) async {
  await tester.tap(projectMenuItem(label));
  await settle(tester);
}

/// The names of the chats that stand in the Overview's tree, top to bottom:
/// not those under its Archived foot.
List<String> treeChats(WidgetTester tester) => [
  for (final row in tester.widgetList<TreeRow>(find.byType(TreeRow)))
    row.chat.name,
];

/// Reopen in the head of the project that shows.
Finder get reopenInHead => find.descendant(
  of: find.byType(ReopenProject),
  matching: find.byType(Button),
);

/// The card of the project whose folder is gone.
Finder get goneCard => find.byType(ProjectGoneCard);

/// What the card says under its title.
String goneSays(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: goneCard, matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
].elementAt(1);

/// The card's button that says [label].
Finder goneButton(String label) => find.descendant(
  of: goneCard,
  matching: find.byWidgetPredicate(
    (widget) => widget is Button && widget.label == label,
  ),
);

/// Whether the card's Use it can be pressed.
bool useItOn(WidgetTester tester) =>
    tester.widget<Button>(goneButton('Use it')).onPressed != null;

/// The card's field, where it asks where the folder is.
Finder get goneField =>
    find.descendant(of: goneCard, matching: find.byType(TextField));

/// Types [path] in the card's field, and lets what completes it and how it
/// suits the project come.
Future<void> typeWhere(WidgetTester tester, String path) async {
  await tester.enterText(goneField, path);
  await settle(tester);
}

/// The ids of the chats in [backend] archived now.
Set<ChatId> archivedNow(FakeBackend backend) => {
  for (final chat in backend.chats)
    if (chat.archived) chat.id,
};
