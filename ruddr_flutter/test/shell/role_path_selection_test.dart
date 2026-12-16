import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';

import '../support/agents_page_fixtures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/selection.dart';
import '../support/templates.dart';
import 'copy_test.dart' show pressCopy;
import 'team_lines_test.dart' show clipboardOf;

// A role's path, and a team template's, selected and copied as what you
// read (the owner, 2026-11-19: "Role paths must be selectable"; L179).

/// kestrel's planner, in folders nested deep enough that its line cuts its
/// path short.
final deepPlanner = Role(
  name: 'planner',
  agent: AgentKind.claude,
  place: TemplatePlace.project,
  path:
      '${Projects.kestrel.folder}/.agents/roles/planning/for/the/releases/of/'
      'every/package/in/the/repository/with/their/changelogs/and/notes/'
      'planner.md',
);

/// kestrel's planner's path as its line shows it, whole.
const deepPlannerShown =
    '~/code/kestrel/.agents/roles/planning/for/the/releases/of/'
    'every/package/in/the/repository/with/their/changelogs/and/notes/'
    'planner.md';

/// [text] in Roles and teams.
Finder inView(String text) => inRolesView(find.text(text));

void main() {
  testWidgets("Given kestrel's reviewer picked in Roles and teams, "
      'when a drag runs across its path and Ctrl+C is pressed, '
      'then the clipboard holds its path.', (tester) async {
    await showAgentsPage(
      tester,
      TemplatesPage.backend(),
      chat: ChatState.designPages.id,
    );
    await openRolesAndTeams(tester);
    final copied = clipboardOf(tester);
    final path = inView('~/code/kestrel/.agents/roles/reviewer.md');

    await dragAcross(tester, from: path, to: path);
    await pressCopy(tester);

    expect(copied, ['~/code/kestrel/.agents/roles/reviewer.md']);
  });

  testWidgets(
    "Given kestrel's planner picked in Roles and teams, its path cut short, "
    'when a drag runs across its path and Ctrl+C is pressed, '
    'then the clipboard holds its whole path.',
    (tester) async {
      await showAgentsPage(
        tester,
        TemplatesPage.backend(kestrelRoles: [deepPlanner]),
        chat: ChatState.designPages.id,
      );
      await openRolesAndTeams(tester);
      await tester.tap(listRowSaying('planner'));
      await settle(tester);
      final copied = clipboardOf(tester);
      final path = inView(deepPlannerShown);

      await dragAcross(tester, from: path, to: path);
      await pressCopy(tester);

      expect(copied, [deepPlannerShown]);
    },
  );

  testWidgets("Given kestrel's planner in Roles and teams' list, "
      'when you pick it, '
      'then its line cuts its path short.', (tester) async {
    await showAgentsPage(
      tester,
      TemplatesPage.backend(kestrelRoles: [deepPlanner]),
      chat: ChatState.designPages.id,
    );
    await openRolesAndTeams(tester);

    await tester.tap(listRowSaying('planner'));
    await settle(tester);

    expect(
      paragraphOf(tester, inView(deepPlannerShown)).didExceedMaxLines,
      isTrue,
    );
  });

  testWidgets("Given kestrel's Build team picked in Roles and teams, "
      'when a drag runs across its path and Ctrl+C is pressed, '
      'then the clipboard holds its path.', (tester) async {
    await showAgentsPage(
      tester,
      TemplatesPage.backend(),
      chat: ChatState.designPages.id,
    );
    await openRolesAndTeams(tester);
    await tester.tap(listRowSaying('Build team'));
    await settle(tester);
    final copied = clipboardOf(tester);
    final path = inView('~/code/kestrel/.agents/teams/build-team.md');

    await dragAcross(tester, from: path, to: path);
    await pressCopy(tester);

    expect(copied, ['~/code/kestrel/.agents/teams/build-team.md']);
  });

  testWidgets("Given kestrel's reviewer picked in Roles and teams, "
      'when a drag runs from its path across its name and Ctrl+C is pressed, '
      'then the clipboard holds its path and its name.', (tester) async {
    await showAgentsPage(
      tester,
      TemplatesPage.backend(),
      chat: ChatState.designPages.id,
    );
    await openRolesAndTeams(tester);
    final copied = clipboardOf(tester);
    final path = inView('~/code/kestrel/.agents/roles/reviewer.md');
    // Its name heads it, as large as a view's heading.
    final name = inRolesView(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            widget.data == 'reviewer' &&
            widget.style?.fontSize == 20,
      ),
    );

    await dragAcross(tester, from: path, to: name);
    await pressCopy(tester);

    expect(copied, [
      // A line break after it, as after what a selection runs past.
      '~/code/kestrel/.agents/roles/reviewer.md\nreviewer\n',
    ]);
  });

  testWidgets("Given navigator picked in Roles and teams, its path selected, "
      "when you move it to kestrel by its place's chip, "
      'then it moves.', (tester) async {
    final backend = TemplatesPage.backend();
    await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
    await openRolesAndTeams(tester);
    await tester.tap(inView('navigator'));
    await settle(tester);
    final path = inView('~/.local/share/ruddr/roles/navigator.md');
    await dragAcross(tester, from: path, to: path);

    await chooseInChip(tester, 'Everywhere', 'kestrel');

    expect(backend.moved.single, (
      'role',
      'navigator',
      TemplatePlace.yours,
      TemplatePlace.project,
    ));
  });
}
