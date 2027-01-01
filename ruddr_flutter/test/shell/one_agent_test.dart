import 'package:flutter/widgets.dart' show Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show Machine;
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:ruddr_flutter/src/shell/out_of_reach.dart'
    show serverAddressProvider;
import 'package:ruddr_flutter/src/shell/roles_view.dart' show RoleRunsOn;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/bring_in.dart';
import '../support/chat_menu.dart' show showAgentsPage;
import '../support/fixtures.dart';
import '../support/handover_fixtures.dart';
import '../support/motion.dart';
import '../support/new_chat_start.dart' show chatsWith;
import '../support/pull_asks.dart';
import '../support/pull_requests.dart' show startOnHarbor;
import '../support/pages.dart' show pagesTime;
import '../support/templates.dart' hide inMemberCard;
import 'agent_card_test.dart'
    show
        inCard,
        openAgents,
        openCard,
        openRoles,
        pickRole,
        roleMenu,
        rowsOf,
        tabOf;
import 'new_team_test.dart' show inMemberCard, startedOf;
import 'next_agent_test.dart' show agentRowOf, footOf, openDesignPages;

// Ruddr on a PC with some of its agents alone (A652; agents.md): each list of
// agents to run on holds those that are there, what nobody chose runs on the
// first of them, and what names one that isn't there runs on that one, on its
// own model and effort, its card saying so. The phone's is in
// ../phone/one_agent_test.dart.

/// The shell page's chats at rest, on a PC with [here] alone, [signedOut]
/// those of them whose login isn't in.
FakeBackend pcWith(
  Set<AgentKind> here, {
  Set<AgentKind> signedOut = const {},
}) =>
    FakeBackend(chats: chatsWith(atWork: {}))
      ..described = FakeAgents.on(here: here, signedOut: signedOut);

/// The server a computer's build names, harbor-desk's on the tailnet, as a
/// Mac's names its PC's (A123).
final _onHarborDesk = serverAddressProvider.overrideWithValue(
  Uri.parse('http://harbor-desk.tail1234.ts.net:8740/'),
);

/// Opens a new chat from Search.
Future<void> openNewChat(WidgetTester tester) async {
  await showChat(tester, ChatState.search.id);
  await tapPlus(tester);
  await settle(tester);
}

/// Opens a new chat from Search and sends [text] from it, letting its agent
/// start.
Future<void> startSaying(WidgetTester tester, String text) async {
  await openNewChat(tester);
  await writeInComposer(tester, text);
  await ctrlEnter(tester);
  await deliver(tester);
  await settle(tester);
}

/// The agents [backend] started its chats on, in order.
String startedOn(FakeBackend backend) =>
    backend.launched.map((start) => start.$1.name).join(', ');

/// What the card's agents dropped down read: each one's name and what it says
/// under it, ✓ after the one checked.
String offered(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(find.byType(MenuItem)))
    [item.label, ?item.detail, if (item.chosen) '✓'].join(' '),
].join(', ');

/// The card's line on an agent that isn't there; empty with none.
String notHereIn(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    inCard(find.textContaining("isn't on ")),
  ))
    ?text.data,
].join(' ');

/// The model and the effort the card marks: `terra · high`.
String markedIn(WidgetTester tester) =>
    rowsOf(tester).map((row) => row.chosen).join(' · ');

void main() {
  group('Given a PC with Codex alone, on the desktop,', () {
    late FakeBackend backend;

    setUp(() => backend = pcWith({AgentKind.codex}));

    testWidgets('when three new chats start, one after another, '
        'then each runs on Codex.', (tester) async {
      await pumpApp(tester, backend: backend);

      await startSaying(tester, 'Count the berths.');
      await startSaying(tester, 'List the tides.');
      await startSaying(tester, 'Check the lights.');

      expect(startedOn(backend), 'codex, codex, codex');
    });

    testWidgets(
      'when a new chat opens, '
      'then its Agent row reads Codex, with nothing to open, over its models and efforts.',
      (tester) async {
        await pumpApp(tester, backend: backend);

        await openNewChat(tester);

        expect(
          (
            agent: agentRowOf(tester),
            models: rowsOf(tester).first.values.join(' '),
            marked: markedIn(tester),
          ),
          (
            agent: 'Codex',
            models: 'luna terra sol astra',
            marked: 'terra · high',
          ),
        );
      },
    );

    testWidgets(
      'when Coordinator, on Claude with Opus and max, is picked in a new chat, '
      "then its card stands on Codex's own terra and high, and says under the role that Claude isn't on this PC.",
      (tester) async {
        await pumpApp(tester, backend: backend);
        await openNewChat(tester);

        await pickRole(tester, 'Coordinator');

        expect(
          (
            agent: agentRowOf(tester),
            marked: markedIn(tester),
            says: notHereIn(tester),
          ),
          (
            agent: 'Codex',
            marked: 'terra · high',
            says: "Claude, which this role names, isn't on this PC",
          ),
        );
      },
    );

    testWidgets(
      "when Coordinator is picked in a new chat and its first message goes, "
      "then it starts in the role on Codex, on Codex's own model and effort.",
      (tester) async {
        await pumpApp(tester, backend: backend);
        await openNewChat(tester);
        await pickRole(tester, 'Coordinator');

        await writeInComposer(tester, 'Plan the week.');
        await ctrlEnter(tester);
        await deliver(tester);

        final (kind, _, _, _, role) = backend.launched.single;
        final (model, effort) = backend.launchedOn.single;
        expect(
          (kind: kind.name, role: role, model: model, effort: effort),
          (kind: 'codex', role: 'coordinator', model: null, effort: null),
        );
      },
    );

    testWidgets(
      'when Coordinator and then sol are picked in a new chat and its first message goes, '
      'then it starts in the role on Codex and sol.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await openNewChat(tester);
        await pickRole(tester, 'Coordinator');
        await tester.tap(tabOf('sol'));
        await settle(tester);

        await writeInComposer(tester, 'Plan the week.');
        await ctrlEnter(tester);
        await deliver(tester);

        final (kind, _, _, _, role) = backend.launched.single;
        expect(
          (kind: kind.name, role: role, model: backend.launchedOn.single.$1),
          (kind: 'codex', role: 'coordinator', model: 'sol'),
        );
      },
    );

    testWidgets(
      'when Coordinator is picked in a new chat and sol after it, '
      "then the card goes on saying that Claude isn't on this PC, its Model row where it stood.",
      (tester) async {
        await pumpApp(tester, backend: backend);
        await openNewChat(tester);
        await pickRole(tester, 'Coordinator');
        final before = tester.getTopLeft(tabOf('sol'));

        await tester.tap(tabOf('sol'));
        await settle(tester);

        expect(
          (says: notHereIn(tester), at: tester.getTopLeft(tabOf('sol'))),
          (says: "Claude, which this role names, isn't on this PC", at: before),
        );
      },
    );

    testWidgets('when Coordinator is picked in a new chat, '
        'then the line opens in place, the Agent row gliding down.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await openNewChat(tester);
      double top() => tester.getTopLeft(inCard(find.byType(AgentValue))).dy;
      final before = top();

      await openRoles(tester);
      await tester.tap(
        find.descendant(
          of: roleMenu,
          matching: find.widgetWithText(MenuItem, 'Coordinator'),
        ),
      );
      final tops = await eachFrame(tester, motionLimit, top);

      expect(tops.last, greaterThan(before));
      expect(tops, contains(inExclusiveRange(before, tops.last)));
    });

    testWidgets(
      'when Coordinator is picked in a new chat and Claude is then on the PC, '
      "then the role runs on Claude with Opus and max again, and the card says nothing of it.",
      (tester) async {
        await pumpApp(tester, backend: backend);
        await openNewChat(tester);
        await pickRole(tester, 'Coordinator');

        backend.describe(
          FakeAgents.on(here: {AgentKind.claude, AgentKind.codex}),
        );
        await deliver(tester);
        await settle(tester);

        expect(
          (
            agent: agentRowOf(tester),
            marked: markedIn(tester),
            says: notHereIn(tester),
          ),
          (agent: 'Claude ▾', marked: 'Opus · max', says: ''),
        );
      },
    );
  });

  testWidgets('Given a Mac with Codex alone, '
      'when Coordinator, on Claude, is picked in a new chat, '
      "then its card says that Claude isn't on this Mac.", (tester) async {
    await pumpApp(
      tester,
      backend: pcWith({AgentKind.codex})
        ..machine = const Machine(os: 'macOS 27'),
    );
    await openNewChat(tester);

    await pickRole(tester, 'Coordinator');

    expect(
      notHereIn(tester),
      "Claude, which this role names, isn't on this Mac",
    );
  });

  testWidgets(
    "Given Ruddr on a computer whose build names another's server on the tailnet, harbor-desk's, with Codex alone, "
    'when Coordinator, on Claude, is picked in a new chat, '
    "then its card says that Claude isn't on harbor-desk, never on this PC.",
    (tester) async {
      await pumpApp(
        tester,
        backend: pcWith({AgentKind.codex})
          ..machine = const Machine(vm: 'WSL', name: 'harbor-desk'),
        overrides: [_onHarborDesk],
      );
      await openNewChat(tester);

      await pickRole(tester, 'Coordinator');

      expect(
        notHereIn(tester),
        "Claude, which this role names, isn't on harbor-desk",
      );
    },
  );

  testWidgets('Given a PC with Claude alone, on the desktop, '
      'when two new chats start, the second as Reviewer, on Codex, '
      'then both run on Claude.', (tester) async {
    final backend = pcWith({AgentKind.claude});
    await pumpApp(tester, backend: backend);
    await startSaying(tester, 'Count the berths.');
    await openNewChat(tester);
    await pickRole(tester, 'Reviewer');

    await writeInComposer(tester, 'Read the change.');
    await ctrlEnter(tester);
    await deliver(tester);

    expect(startedOn(backend), 'claude, claude');
  });

  testWidgets('Given a PC with Antigravity alone, on the desktop, '
      'when two new chats start, the second as Coordinator, on Claude, '
      'then both run on Antigravity.', (tester) async {
    final backend = pcWith({FakeAgents.antigravity.kind});
    await pumpApp(tester, backend: backend);
    await startSaying(tester, 'Count the berths.');
    await openNewChat(tester);
    await pickRole(tester, 'Coordinator');

    await writeInComposer(tester, 'Plan the week.');
    await ctrlEnter(tester);
    await deliver(tester);

    expect(startedOn(backend), 'antigravity, antigravity');
  });

  testWidgets('Given a PC with Grok alone, on the desktop, '
      'when two new chats start, the second as Coordinator, on Claude, '
      'then both run on Grok.', (tester) async {
    final backend = pcWith({FakeAgents.grok.kind});
    await pumpApp(tester, backend: backend);
    await startSaying(tester, 'Count the berths.');
    await openNewChat(tester);
    await pickRole(tester, 'Coordinator');

    await writeInComposer(tester, 'Plan the week.');
    await ctrlEnter(tester);
    await deliver(tester);

    expect(startedOn(backend), 'grok, grok');
  });

  group('Given a PC with Codex, signed out, and Grok, on the desktop,', () {
    late FakeBackend backend;

    setUp(
      () => backend = pcWith(
        {AgentKind.codex, FakeAgents.grok.kind},
        signedOut: {AgentKind.codex},
      ),
    );

    testWidgets('when a new chat starts, '
        'then it runs on Grok.', (tester) async {
      await pumpApp(tester, backend: backend);

      await startSaying(tester, 'Count the berths.');

      expect(startedOn(backend), 'grok');
    });

    testWidgets("when a new chat's Agent row is clicked, "
        'then Codex and Grok drop down, Grok checked.', (tester) async {
      await pumpApp(tester, backend: backend);
      await openNewChat(tester);

      await openAgents(tester);

      expect(offered(tester), 'Codex, Grok ✓');
    });
  });

  group('Given a PC with all four agents, on the desktop,', () {
    late FakeBackend backend;

    setUp(
      () => backend = pcWith({
        AgentKind.claude,
        AgentKind.codex,
        FakeAgents.antigravity.kind,
        FakeAgents.grok.kind,
      }),
    );

    testWidgets("when a new chat's Agent row is clicked, "
        'then all four drop down, Claude checked.', (tester) async {
      await pumpApp(tester, backend: backend);
      await openNewChat(tester);

      await openAgents(tester);

      expect(offered(tester), 'Claude ✓, Codex, Antigravity, Grok');
    });

    testWidgets('when Coordinator, on Claude, is picked in a new chat, '
        "then it stands on Claude's Opus and max, nothing said under it.", (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await openNewChat(tester);

      await pickRole(tester, 'Coordinator');

      expect(
        (
          agent: agentRowOf(tester),
          marked: markedIn(tester),
          says: notHereIn(tester),
        ),
        (agent: 'Claude ▾', marked: 'Opus · max', says: ''),
      );
    });
  });

  group(
    "Given Design pages open in kestrel on a PC with Claude alone, and New team open on Small team, its reviewer on Codex,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = TemplatesPage.backend()
              ..described = FakeAgents.on(here: {AgentKind.claude}),
      );

      Future<void> show(WidgetTester tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await openNewTeam(tester, 'Small team');
      }

      testWidgets("when it opens, "
          "then its reviewer's row stands on Claude's own Opus and high.", (
        tester,
      ) async {
        await show(tester);

        expect(
          teamRowsOf(tester).last,
          'reviewer · reviewer · Claude · Opus · high',
        );
      });

      testWidgets(
        "when what its reviewer runs on is clicked, "
        "then its card says that Codex isn't on this PC, its agent with nothing to open.",
        (tester) async {
          await show(tester);

          await tester.tap(
            inTeamRow('reviewer', chipSaying('Claude · Opus · high')),
          );
          await settle(tester);

          expect(
            (
              says: inMemberCard(
                find.text("Codex, which this role names, isn't on this PC"),
              ).evaluate().length,
              agent: agentRowOf(
                tester,
                row: inMemberCard(find.byType(AgentValue)),
              ),
            ),
            (says: 1, agent: 'Claude'),
          );
        },
      );

      testWidgets('when Start the team is clicked, '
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
    "Given Design pages open in kestrel on a PC with Codex alone, and New team open on Build team, its app-implementer on Claude's Opus and max by the template, "
    'when Start the team is clicked, '
    "then app-implementer starts on Codex's own model and effort.",
    (tester) async {
      final backend = TemplatesPage.backend()
        ..described = FakeAgents.on(here: {AgentKind.codex});
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
      await openNewTeam(tester, 'Build team');

      await tester.tap(inTeamSheet(buttonSaying('Start the team')));
      await deliver(tester);
      await settle(tester);

      expect(startedOf(backend)[1], 'app-implementer · implementer · codex');
    },
  );

  testWidgets(
    "Given Design pages at rest on Codex, on a PC with Codex alone whose server moves a chat to another agent, "
    'when its avatar is clicked, '
    'then its Agent row reads Codex 0.156.0, with nothing to open.',
    (tester) async {
      await openDesignPages(
        tester,
        HandoverPage.backend(
          HandoverPage.designPagesOn(
            AgentKind.codex,
            version: '0.156.0',
            runsOn: const RunsOn('sol', 'high'),
          ),
          agents: HandoverPage.takingOver(
            FakeAgents.on(here: {AgentKind.codex}),
          ),
          codexOwn: const RunsOn('sol', 'high'),
        ),
      );

      await openCard(tester);

      expect(agentRowOf(tester), 'Codex 0.156.0');
    },
  );

  group(
    "Given Design pages at rest on Codex, on a PC with Codex and Grok whose server moves a chat to another agent,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HandoverPage.backend(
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
      );

      testWidgets('when its avatar is clicked and its Agent row is clicked, '
          'then Codex, checked, and Grok drop down.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await openAgents(tester);

        expect(offered(tester), 'Codex ✓, Grok');
      });

      testWidgets('when Coordinator, on Claude, is picked on its card, '
          'then it takes the role on Codex, no other agent taking it over.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await pickRole(tester, 'Coordinator');

        expect(
          (agent: agentRowOf(tester), moves: footOf(tester).contains('takes')),
          (agent: 'Codex 0.156.0 ▾', moves: false),
        );
      });
    },
  );

  group(
    "Given Roles and teams open in kestrel on its reviewer, on Codex, on a PC with Claude alone,",
    () {
      Future<void> show(WidgetTester tester) async {
        await showAgentsPage(
          tester,
          TemplatesPage.backend()
            ..described = FakeAgents.on(here: {AgentKind.claude}),
          chat: ChatState.designPages.id,
        );
        await openRolesAndTeams(tester);
        await tester.tap(listRowSaying('reviewer').first);
        await settle(tester);
      }

      testWidgets(
        'when what it runs on is clicked, '
        "then its Agent row reads Codex still, and says that it isn't on this PC.",
        (tester) async {
          await show(tester);

          await tester.tap(find.byType(RoleRunsOn));
          await settle(tester);

          expect(agentRowOf(tester), 'Codex Not on this PC ▾');
        },
      );

      testWidgets(
        'when what it runs on and then its Agent row are clicked, '
        "then all four drop down, each but Claude saying that it isn't on this PC.",
        (tester) async {
          await show(tester);
          await tester.tap(find.byType(RoleRunsOn));
          await settle(tester);

          await openAgents(tester);

          expect(
            offered(tester),
            'Claude, Codex Not on this PC ✓, '
            'Antigravity Not on this PC, Grok Not on this PC',
          );
        },
      );
    },
  );

  testWidgets(
    "Given Roles and teams open on the reviewer, on Codex, on a computer whose build names another's server on the tailnet, harbor-desk's, with Claude alone, "
    'when what it runs on and then its Agent row are clicked, '
    "then all four drop down, each but Claude saying that it isn't on harbor-desk.",
    (tester) async {
      await showAgentsPage(
        tester,
        TemplatesPage.backend()
          ..described = FakeAgents.on(here: {AgentKind.claude})
          ..machine = const Machine(vm: 'WSL', name: 'harbor-desk'),
        chat: ChatState.designPages.id,
        overrides: [_onHarborDesk],
      );
      await openRolesAndTeams(tester);
      await tester.tap(listRowSaying('reviewer').first);
      await settle(tester);
      await tester.tap(find.byType(RoleRunsOn));
      await settle(tester);

      await openAgents(tester);

      expect(
        offered(tester),
        'Claude, Codex Not on harbor-desk ✓, '
        'Antigravity Not on harbor-desk, Grok Not on harbor-desk',
      );
    },
  );

  group(
    "Given harbor's PR #5602, its review no chat's, on a PC with Claude alone, the reviewer's role on Codex,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = HarborAsk.backend()
              ..described = FakeAgents.on(here: {AgentKind.claude}),
      );

      testWidgets('when Ask an agent is clicked on its review, '
          'then New chat says that it starts on Claude.', (tester) async {
        await startOnHarbor(tester, backend, at: pagesTime);
        await openPullFromRow(tester, 5602);

        await askFromReview(tester);

        expect(inAskSheet(find.text('Claude')), findsOneWidget);
      });

      testWidgets(
        'when Ask an agent and New chat are clicked, Reviewer is picked and Start reviewer is clicked, '
        'then the reviewer starts on Claude.',
        (tester) async {
          await startOnHarbor(tester, backend, at: pagesTime);
          await openPullFromRow(tester, 5602);
          await askFromReview(tester);
          await clickInSheet(tester, 'New chat');
          await pickRoleInAsk(tester, 'Reviewer');

          await clickInSheet(tester, 'Start reviewer');

          final (kind, _, _, _, role) = backend.launched.single;
          expect((kind.name, role), ('claude', 'reviewer'));
        },
      );
    },
  );

  testWidgets(
    "Given a PC with all four agents and no chat yet, and Bring in's list holding sessions of Claude's alone, "
    'when the app starts, '
    "then beside the list it says they stay Claude's, which resumes them anywhere.",
    (tester) async {
      await showBringInPage(
        tester,
        BringInPage.backend(found: [BringInPage.pebbleSync])
          ..described = FakeAgents.on(
            here: {
              AgentKind.claude,
              AgentKind.codex,
              FakeAgents.antigravity.kind,
              FakeAgents.grok.kind,
            },
          ),
      );

      expect(
        (
          head: find.text("STILL CLAUDE'S").evaluate().length,
          plain: find
              .textContaining(
                'Claude resumes them anywhere, as before.',
                findRichText: true,
              )
              .evaluate()
              .length,
        ),
        (head: 1, plain: 1),
      );
    },
  );

  testWidgets(
    "Given a PC with Codex alone, and Bring in's list holding sessions of Claude's, whose program is gone, "
    'when the app starts, '
    "then beside the list it says they stay Claude's.",
    (tester) async {
      await showBringInPage(
        tester,
        BringInPage.backend(found: [BringInPage.pebbleSync])
          ..described = FakeAgents.on(here: {AgentKind.codex}),
      );

      expect(find.text("STILL CLAUDE'S"), findsOneWidget);
    },
  );
}
