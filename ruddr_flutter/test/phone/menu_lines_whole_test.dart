import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/agent_card_test.dart' show openRoles;
import '../shell/goal_captures_test.dart' show showPhone;
import '../support/agents_page_fixtures.dart';
import '../support/app.dart' show chooseNewChat;
import '../support/chat_menu.dart';
import '../support/goals.dart';
import '../support/lines_whole.dart';
import '../support/motion.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone_typing.dart';
import '../support/pull_requests.dart';
import '../support/semantics.dart' show readsSemantics;
import '../support/templates.dart';

// The second line of a menu's item is never cut at the app's own size, in the
// phone's sheets (L776). The desktop's are in
// test/shell/menu_lines_whole_test.dart.

void main() {
  readsSemantics();

  testWidgets('Given Search at rest on the phone, '
      "when its box's ◎ is tapped, "
      "then the goal's and the loop's second lines are painted whole.", (
    tester,
  ) async {
    await showPhone(tester, searchWith(const []));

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

  testWidgets("Given harbor's PRs on a phone 360 points wide, "
      'when its Collaborators list is tapped, '
      "then the lines beside From GitHub and Added by you are painted whole.", (
    tester,
  ) async {
    await startOnHarborPhone(
      tester,
      HarborPulls.backend(HarborPulls.all, collaborators: HarborPulls.listed),
      size: const Size(360, 740),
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

  testWidgets(
    'Given a new chat on the phone, its card open, with team templates, '
    'when its Role is opened, '
    "then Empty's second line is painted whole.",
    (tester) async {
      await showAgentsPageOnPhone(tester, TemplatesPage.backend());
      await chooseNewChat(tester);
      await settle(tester);

      await openRoles(tester);
      await tester.ensureVisible(itemSaying('Empty'));
      await settle(tester);

      expect(
        paintedLine(tester, 'Starts with the coordinator alone'),
        'Starts with the coordinator alone',
      );
    },
  );

  testWidgets("Given New team's sheet open on Empty on the phone, "
      'when its From is tapped, '
      "then Empty's second line is painted whole.", (tester) async {
    await showAgentsPageOnPhone(tester, TemplatesPage.backend());
    await chooseNewChat(tester);
    await settle(tester);
    await openRoles(tester);
    await pickInRole(tester, 'Empty');

    await tester.tap(chipSaying('Empty'));
    await settle(tester);

    expect(
      paintedLine(tester, 'Starts with the coordinator alone'),
      'Starts with the coordinator alone',
    );
  });

  testWidgets('Given a page with a block of dart, typed in on the phone, '
      'when its language is tapped and one with no colours is typed, '
      "then that language's second line is painted whole.", (tester) async {
    await readOnPhone(tester, 'one\n\n```dart\nfinal day = 1;\n```');
    await tapInHead(tester, 'Edit');

    await tester.tap(find.text('dart'));
    await letPageSettle(tester);
    await tester.enterText(find.byType(EditableText).last, 'brainwave');
    await letPageSettle(tester);

    expect(paintedLine(tester, 'No colours'), 'No colours');
  });
}
