import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/agents_page_fixtures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/templates.dart';
import 'new_team_test.dart' show startedOf;

// A team one of whose roles has no file any more (A569): its member's row
// says so before you start it, and Start waits for another role, or for it
// to be left out.

/// kestrel's Harbour crew: an implementer, and dock-tester, whose role
/// dock-tester has no file.
const _crew = TeamTemplate(
  name: 'harbour-crew',
  coordinator: TeamAgent(role: 'coordinator'),
  members: [
    TeamAgent(role: 'implementer'),
    TeamAgent(name: 'dock-tester', role: 'dock-tester'),
  ],
  place: TemplatePlace.project,
);

/// kestrel's dock-tester.
const _dockTester = Role(
  name: 'dock-tester',
  agent: AgentKind.claude,
  model: 'Opus',
  effort: 'high',
  place: TemplatePlace.project,
);

/// Whether Start the team can be pressed.
bool _starts(WidgetTester tester) =>
    tester
        .widget<Button>(inTeamSheet(buttonSaying('Start the team')))
        .onPressed !=
    null;

void main() {
  group(
    "Given Design pages open in kestrel, and New team open on kestrel's Harbour crew, whose dock-tester's role was deleted,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend(kestrelTeams: [_crew]));

      Future<void> show(WidgetTester tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await openNewTeam(tester, 'Harbour crew');
      }

      testWidgets(
        'when its sheet has come, '
        "then dock-tester's row says its role is gone, each other row what it runs on, and Start the team waits.",
        (tester) async {
          await show(tester);

          expect(
            (
              says: inTeamRow(
                'dock-tester',
                find.text('This role is gone. Choose another.'),
              ).evaluate().length,
              rows: teamRowsOf(tester).join(' | '),
              starts: _starts(tester),
            ),
            (
              says: 1,
              rows:
                  'coordinator · coordinator · Claude · Opus · max | '
                  'implementer · implementer · Claude · Opus · high | '
                  'dock-tester · dock-tester',
              starts: false,
            ),
          );
        },
      );

      testWidgets(
        "when reviewer is picked as dock-tester's role and Start the team clicked, "
        'then the server starts the three, dock-tester a reviewer.',
        (tester) async {
          await show(tester);

          await tester.tap(inTeamRow('dock-tester', chipSaying('dock-tester')));
          await settle(tester);
          await tester.tap(itemSaying('reviewer'));
          await settle(tester);
          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          expect(
            startedOf(backend).last,
            startsWith('dock-tester · reviewer · codex'),
          );
        },
      );

      testWidgets(
        'when dock-tester is left out by its ✕ and Start the team clicked, '
        'then the server starts the other two.',
        (tester) async {
          await show(tester);

          await tester.tap(iconButtonSaying('Leave dock-tester out'));
          await settle(tester);
          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          expect(startedOf(backend), hasLength(2));
        },
      );

      testWidgets(
        'when an agent writes the role again, '
        "then dock-tester's row says what it runs on, and Start the team waits no more.",
        (tester) async {
          await show(tester);

          backend.agentWritesRole(
            const RoleFile(role: _dockTester, body: 'You test the dock.'),
            project: Projects.kestrel.id,
          );
          await settle(tester);

          expect(
            (row: teamRowsOf(tester).last, starts: _starts(tester)),
            (
              row: 'dock-tester · dock-tester · Claude · Opus · high',
              starts: true,
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open in kestrel, and New team open on kestrel's Harbour crew, its dock-tester's role there, "
    'when an agent deletes that role, '
    "then dock-tester's row says its role is gone, and Start the team waits.",
    (tester) async {
      final backend = TemplatesPage.backend(
        kestrelRoles: [_dockTester],
        kestrelTeams: [_crew],
      );
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
      await openNewTeam(tester, 'Harbour crew');

      backend.agentDeletesRole(
        'dock-tester',
        TemplatePlace.project,
        project: Projects.kestrel.id,
      );
      await settle(tester);

      expect(
        (
          says: inTeamSheet(
            find.text('This role is gone. Choose another.'),
          ).evaluate().length,
          starts: _starts(tester),
        ),
        (says: 1, starts: false),
      );
    },
  );

  testWidgets(
    "Given kestrel's Harbour crew, whose dock-tester's role was deleted, and Roles and teams open from Design pages, "
    'when Harbour crew is picked, '
    "then dock-tester's row there says its role is gone.",
    (tester) async {
      final backend = TemplatesPage.backend(kestrelTeams: [_crew]);
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
      await openRolesAndTeams(tester);

      await tester.tap(listRowSaying('Harbour crew'));
      await settle(tester);

      expect(
        inRolesView(find.text('This role is gone. Choose another.')),
        findsOneWidget,
      );
    },
  );
}
