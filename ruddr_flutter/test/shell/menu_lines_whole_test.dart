import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/agents_page_fixtures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/goals.dart';
import '../support/lines_whole.dart';
import '../support/motion.dart';
import '../support/page_field.dart';
import '../support/page_typing.dart';
import '../support/pull_requests.dart';
import '../support/templates.dart';
import 'goal_captures_test.dart' show showDesktop;

// The second line of a menu's item is never cut at the app's own size (L776).
// The phone's are in test/phone/menu_lines_whole_test.dart.

void main() {
  testWidgets('Given Search at rest on the desktop, '
      "when its box's ◎ is clicked, "
      "then the goal's and the loop's second lines are painted whole.", (
    tester,
  ) async {
    await showDesktop(tester, searchWith(const []));

    await tester.tap(goalButton);
    await settle(tester);

    expect(
      [
        paintedLine(tester, 'Works until your goal is met'),
        paintedLine(tester, 'Sends your message at an interval'),
      ],
      ['Works until your goal is met', 'Sends your message at an interval'],
    );
  });

  testWidgets("Given harbor's PRs on the desktop, "
      'when its Collaborators list is clicked, '
      "then the lines beside From GitHub and Added by you are painted whole.", (
    tester,
  ) async {
    await startOnHarbor(
      tester,
      HarborPulls.backend(HarborPulls.all, collaborators: HarborPulls.listed),
    );

    await openCollaborators(tester);

    expect(
      [
        paintedLine(tester, 'Members and collaborators with open PRs'),
        paintedLine(tester, 'dependabot starts here'),
      ],
      ['Members and collaborators with open PRs', 'dependabot starts here'],
    );
  });

  testWidgets('Given Design pages open on the desktop, with team templates, '
      "when a new chat's Role is opened, "
      "then Empty's second line is painted whole.", (tester) async {
    await showAgentsPage(
      tester,
      TemplatesPage.backend(),
      chat: ChatState.designPages.id,
    );

    await openNewChatsRole(tester);
    await tester.ensureVisible(itemSaying('Empty'));
    await settle(tester);

    expect(
      paintedLine(tester, 'Starts with the coordinator alone'),
      'Starts with the coordinator alone',
    );
  });

  testWidgets("Given New team's sheet open on Build team on the desktop, "
      'when its From is clicked, '
      "then Empty's second line is painted whole.", (tester) async {
    await showAgentsPage(
      tester,
      TemplatesPage.backend(),
      chat: ChatState.designPages.id,
    );
    await openNewTeam(tester, 'Build team');

    await tester.tap(chipSaying('Build team'));
    await settle(tester);

    expect(
      paintedLine(tester, 'Starts with the coordinator alone'),
      'Starts with the coordinator alone',
    );
  });

  testWidgets('Given a page with a block of dart, typed in on the desktop, '
      'when its language is clicked and one with no colours is typed, '
      "then that language's second line is painted whole.", (tester) async {
    await showPageField(
      tester,
      typingIn('on¦e\n\n```dart\nfinal day = 1;\n```'),
    );

    await clickOn(tester, tester.getCenter(find.text('dart')));
    await settle(tester);
    await tester.enterText(find.byType(EditableText), 'brainwave');
    await settle(tester);

    expect(paintedLine(tester, 'No colours'), 'No colours');
  });
}
