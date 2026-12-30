import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/roles_view.dart' show RoleRunsOn;

import '../shell/agent_card_test.dart' show openAgents, openCard, pickRole;
import '../shell/new_team_test.dart' show startedOf;
import '../shell/next_agent_test.dart' show agentRowOf;
import '../shell/one_agent_test.dart' show markedIn, notHereIn, offered, pcWith;
import '../shell/team_from_role_test.dart' show moveNewChat;
import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/chat_menu.dart' show showAgentsPageOnPhone;
import '../support/fixtures.dart';
import '../support/handover_fixtures.dart';
import '../support/motion.dart';
import '../support/new_chat_start.dart' show sendOnPhone;
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/templates.dart';
import 'compaction_test.dart' show openOnPhone;
import 'roles_screen_test.dart' show on, openNewChatsRoleIn, rolesScreen;

// Ruddr on a PC with some of its agents alone (A652; agents.md), from the
// phone: the desktop's cards, with the same agents and words
// (../shell/one_agent_test.dart).

/// Opens a new chat on the phone, on [backend].
Future<void> openNewChat(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await chooseNewChat(tester);
  await settle(tester);
}

void main() {
  group('Given Harbor-PC, with Codex alone, and its phone,', () {
    late FakeBackend backend;

    setUp(
      () =>
          backend = pcWith({AgentKind.codex})
            ..machine = const Machine(name: 'Harbor-PC'),
    );

    testWidgets(
      'when a new chat opens, '
      'then its Agent row reads Codex, with nothing to open, over its models and efforts.',
      (tester) async {
        await openNewChat(tester, backend);

        expect(
          (agent: agentRowOf(tester), marked: markedIn(tester)),
          (agent: 'Codex', marked: 'terra · high'),
        );
      },
    );

    testWidgets("when a new chat's first message goes, "
        'then it starts on Codex.', (tester) async {
      await openNewChat(tester, backend);

      await sendOnPhone(tester);
      await deliver(tester);

      expect(backend.launched.single.$1, AgentKind.codex);
    });

    testWidgets(
      'when Coordinator, on Claude, is picked in a new chat, '
      "then its card stands on Codex, and says under the role that Claude isn't on Harbor-PC.",
      (tester) async {
        await openNewChat(tester, backend);

        await pickRole(tester, 'Coordinator');

        expect(
          (agent: agentRowOf(tester), says: notHereIn(tester)),
          (
            agent: 'Codex',
            says: "Claude, which this role names, isn't on Harbor-PC",
          ),
        );
      },
    );
  });

  group(
    "Given a new chat in kestrel on the phone, on Harbor-PC, with Claude alone, and New team open on Small team, its reviewer on Codex,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TemplatesPage.backend()
          ..described = FakeAgents.on(here: {AgentKind.claude})
          ..machine = const Machine(name: 'Harbor-PC'),
      );

      Future<void> show(WidgetTester tester) async {
        await showAgentsPageOnPhone(tester, backend);
        await chooseNewChat(tester);
        await settle(tester);
        await moveNewChat(
          tester,
          from: Projects.pebbleSync.name,
          project: Projects.kestrel.name,
        );
        await pickRole(tester, 'Small team');
        await settle(tester);
      }

      testWidgets("when its reviewer's row is tapped, "
          "then its card says under the role that Codex isn't on Harbor-PC.", (
        tester,
      ) async {
        await show(tester);

        await tester.tap(teamRowOf('reviewer'));
        await settle(tester);

        expect(
          inMemberCard(
            'reviewer',
            find.text("Codex, which this role names, isn't on Harbor-PC"),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when Start the team is tapped, '
          'then all three start on Claude.', (tester) async {
        await show(tester);

        await tester.tap(inTeamSheet(buttonSaying('Start the team')));
        await deliver(tester);
        await settle(tester);

        expect(
          startedOf(backend).join(' | '),
          'coordinator · coordinator · claude | '
          'implementer · implementer · claude | '
          'reviewer · reviewer · claude',
        );
      });
    },
  );

  testWidgets(
    'Given Roles and teams open on the phone, on Harbor-PC, with Claude alone, '
    'when your reviewer, on Codex, then what it runs on and its Agent row are tapped, '
    "then all four rise, each but Claude saying that it isn't on Harbor-PC.",
    (tester) async {
      await openNewChatsRoleIn(
        tester,
        TemplatesPage.backend()
          ..described = FakeAgents.on(here: {AgentKind.claude})
          ..machine = const Machine(name: 'Harbor-PC'),
        project: Projects.pebbleSync.name,
      );
      await pickInRole(tester, 'Roles and teams…');

      await tester.tap(on(rolesScreen, find.text('reviewer')));
      await settle(tester);
      await tester.tap(find.byType(RoleRunsOn));
      await settle(tester);
      await openAgents(tester);

      expect(
        offered(tester),
        'Claude, Codex Not on Harbor-PC ✓, '
        'Antigravity Not on Harbor-PC, Grok Not on Harbor-PC',
      );
    },
  );

  testWidgets(
    'Given Design pages at rest on Codex, on a PC with Codex and Grok whose server moves a chat to another agent, and its phone, '
    'when its avatar and its Agent row are tapped, '
    'then Codex, checked, and Grok rise.',
    (tester) async {
      await openOnPhone(
        tester,
        HandoverPage.backend(
          HandoverPage.designPagesOn(
            AgentKind.codex,
            version: '0.156.0',
            runsOn: const RunsOn('sol', 'high'),
          ),
          agents: HandoverPage.takingOver(
            FakeAgents.on(here: {AgentKind.codex, FakeAgents.grok.kind}),
          ),
          codexOwn: const RunsOn('sol', 'high'),
        ),
        now: HandoverPage.now,
        row: 'Design pages · kestrel',
      );
      await openCard(tester);

      await openAgents(tester);

      expect(offered(tester), 'Codex ✓, Grok');
    },
  );
}
