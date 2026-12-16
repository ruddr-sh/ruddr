import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/role.dart';

import '../support/agents_page_fixtures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/templates.dart';

/// When a role's agents start fresh (S125, SPEC §19): Roles and teams
/// shows it nowhere yet, and carries it into what it writes, a duplicate's
/// too.
void main() {
  group(
    "Given Design pages open in kestrel, whose reviewer's file starts its agents fresh between units,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = TemplatesPage.backend();
        final reviewer = TemplatesPage.reviewer;
        backend.projectRoles[Projects.kestrel.id] = [
          Role(
            name: reviewer.name,
            agent: reviewer.agent,
            model: reviewer.model,
            effort: reviewer.effort,
            place: reviewer.place,
            path: reviewer.path,
            startsFresh: StartsFresh.betweenUnits,
          ),
        ];
      });

      testWidgets(
        'when you click Duplicate and keep the name it offers, '
        'then reviewer-copy is written starting its agents fresh between units.',
        (tester) async {
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openRolesAndTeams(tester);

          await tester.tap(inRolesView(buttonSaying('Duplicate')));
          await tester.pump();
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await settle(tester);

          final (file, _) = backend.rolesSaved.single;
          expect(
            [file.role.name, file.role.startsFresh],
            ['reviewer-copy', StartsFresh.betweenUnits],
          );
        },
      );
    },
  );
}
