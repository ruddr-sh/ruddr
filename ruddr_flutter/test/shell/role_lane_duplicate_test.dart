import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/role.dart';

import '../support/agents_page_fixtures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/templates.dart';

/// A role's members' lane and reviewer (agents-cli/p1 2; SPEC §19,
/// Units): Roles and teams shows them nowhere, and carries them into what
/// it writes, a duplicate's too.
void main() {
  group(
    "Given Design pages open in kestrel, whose reviewer's file names the light lane and the app-reviewer,",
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
            lane: 'light',
            reviewer: 'app-reviewer',
          ),
        ];
      });

      testWidgets(
        'when you click Duplicate and keep the name it offers, '
        'then reviewer-copy is written with the light lane and the app-reviewer.',
        (tester) async {
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openRolesAndTeams(tester);

          await tester.tap(inRolesView(buttonSaying('Duplicate')));
          await tester.pump();
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await settle(tester);

          final (file, _) = backend.rolesSaved.single;
          expect(
            [file.role.name, file.role.lane, file.role.reviewer],
            ['reviewer-copy', 'light', 'app-reviewer'],
          );
        },
      );
    },
  );
}
