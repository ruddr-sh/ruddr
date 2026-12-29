import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart'
    show AgentValue, RunsOnCard;
import 'package:ruddr_flutter/src/shell/new_team.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show OnItsWayFace, WaitFace;
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;
import 'package:ruddr_flutter/src/widgets/chips.dart';

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/bring_in.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/templates.dart';
import '../support/buttons.dart';
import 'agent_card_models_test.dart'
    show claudeBeyondItsTabs, codexAstraPromoted, codexByIds, pickFound;
import 'lists_glide_test.dart' show scrolledAt, shortWindow;

// New team (A90; agents.md, *Templates*; design page 17, A team; agents/p4
// A): a team from a template, the project's own first, then yours
// everywhere, or empty; each agent with its face, name, role and what it
// runs on, ✕ leaving a member out, Add a member; started at once. Its rows
// glide on the wheel (L132).

/// New team's rows.
Finder get sheetRows => inTeamSheet(find.byType(TeamRows));

/// What [finder] finds in the runs-on card a member's chip opened last, over
/// the new chat's own card, which stays open under New team's sheet, the
/// sheet growing from its Role (A234).
Finder inMemberCard(Finder finder) =>
    find.descendant(of: find.byType(RunsOnCard).last, matching: finder);

/// Each agent [backend] was last asked to start a team with: its name, its
/// role, and what it runs on where named, `app-reviewer · reviewer ·
/// codex`.
List<String> startedOf(FakeBackend backend) {
  final (_, team) = backend.teamsStarted.last;
  return [
    for (final agent in [team.coordinator, ...team.members])
      [
        ?agent.name,
        agent.role ?? 'no role',
        ?agent.agent?.name,
        ?agent.model,
        ?agent.effort,
      ].join(' · '),
  ];
}

void main() {
  group(
    "Given Design pages open in kestrel, with page 17's roles and team templates,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend());

      Future<void> show(WidgetTester tester) =>
          showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      testWidgets(
        "when you pick Build team in a new chat's Role, "
        "then its sheet starts from kestrel's Build team, its seven agents each in its role, on what it runs on.",
        (tester) async {
          await show(tester);

          await openNewTeam(tester, 'Build team');

          expect(teamRowsOf(tester), [
            'coordinator · coordinator · Claude · Opus · max',
            'app-implementer · implementer · Claude · Opus · max',
            'server-implementer · implementer · Claude · Opus · xhigh',
            'app-reviewer · reviewer · Codex · astra · xhigh',
            'server-reviewer · reviewer · Codex · astra · xhigh',
            'light-implementer · implementer · Claude · Opus · high',
            'navigator · navigator · Codex · terra · high',
          ]);
        },
      );

      testWidgets("when you pick Build team in a new chat's Role, "
          "then its From chip names Build team as kestrel's.", (tester) async {
        await show(tester);

        await openNewTeam(tester, 'Build team');

        expect(
          tester
              .widget<HeaderChip>(inTeamSheet(chipSaying('Build team')))
              .detail,
          "kestrel's",
        );
      });

      testWidgets(
        "when you pick Build team in a new chat's Role and Small team in its From, "
        'then its rows are Small team’s coordinator, implementer and reviewer.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');

          await chooseInChip(tester, 'Build team', 'Small team');

          expect(teamRowsOf(tester), [
            'coordinator · coordinator · Claude · Opus · max',
            'implementer · implementer · Claude · Opus · high',
            'reviewer · reviewer · Codex · astra · xhigh',
          ]);
        },
      );

      testWidgets(
        "when you pick Build team in a new chat's Role and Empty in its From, "
        'then its coordinator stands alone.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');

          await chooseInChip(tester, 'Build team', 'Empty');

          expect(teamRowsOf(tester), [
            'coordinator · coordinator · Claude · Opus · max',
          ]);
        },
      );

      testWidgets(
        "when you pick Empty in a new chat's Role and add a navigator by Add a member, "
        'then From says it starts 2 agents, each in its role.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Empty');

          await addMember(tester, 'navigator');

          expect(
            inTeamSheet(find.text('2 agents, each in its role')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when you pick Build team in a new chat's Role and Start the team, "
        "then the server starts kestrel's seven in kestrel's folder, each in its role.",
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');

          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          expect(
            (
              folder: backend.teamsStarted.single.$1,
              agents: startedOf(backend).join(' | '),
            ),
            (
              folder: Projects.kestrel.folder,
              agents:
                  'coordinator · coordinator · claude | '
                  'app-implementer · implementer · claude · Opus · max | '
                  'server-implementer · implementer · claude · Opus · xhigh | '
                  'app-reviewer · reviewer · codex | '
                  'server-reviewer · reviewer · codex | '
                  'light-implementer · implementer · claude | '
                  'navigator · navigator · codex',
            ),
          );
        },
      );

      testWidgets(
        "when you pick Build team in a new chat's Role and Start the team, "
        'then each agent goes with the face its row showed.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');
          final faces = [
            for (final avatar in tester.widgetList<Avatar>(
              inTeamSheet(find.byType(Avatar)),
            ))
              avatar.seed,
          ].join(' ');

          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          final (_, team) = backend.teamsStarted.single;
          expect(
            [
              for (final agent in [team.coordinator, ...team.members])
                agent.seed,
            ].join(' '),
            faces,
          );
        },
      );

      testWidgets(
        "when you pick Build team in a new chat's Role and Start the team, "
        "then the sheet goes and its coordinator's chat opens.",
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');

          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          expect(
            (sheet: teamSheet.evaluate().length, open: openChatOf(tester)),
            (
              sheet: 0,
              open: backend.chats
                  .firstWhere((chat) => chat.name == 'coordinator')
                  .id,
            ),
          );
        },
      );

      testWidgets("when you pick Empty in a new chat's Role, "
          'then From says it starts with the coordinator alone (L700).', (
        tester,
      ) async {
        await show(tester);

        await openNewTeam(tester, 'Empty');

        expect(
          inTeamSheet(find.text('starts with the coordinator alone')),
          findsOneWidget,
        );
      });

      testWidgets(
        "when you pick Build team in a new chat's Role and every member's ✕, "
        'then From says it starts with the coordinator alone, never 1 agents (L700).',
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');

          final out = inTeamSheet(
            find.byWidgetPredicate(
              (widget) =>
                  widget is IconButtonGhost &&
                  widget.label.startsWith('Leave '),
            ),
          );
          while (out.evaluate().isNotEmpty) {
            await tester.ensureVisible(out.first);
            await settle(tester);
            await tester.tap(out.first);
            await settle(tester);
          }

          expect(
            inTeamSheet(find.text('starts with the coordinator alone')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when you pick Build team in a new chat's Role and app-reviewer's ✕, "
        'then the team it starts leaves app-reviewer out.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');

          await tester.tap(iconButtonSaying('Leave app-reviewer out'));
          await settle(tester);
          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          expect(
            startedOf(backend).any((agent) => agent.startsWith('app-reviewer')),
            isFalse,
          );
        },
      );

      testWidgets(
        "when you pick Build team in a new chat's Role and Add a member, as a reviewer, "
        'then a reviewer named reviewer joins its rows, on Codex.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');

          await tester.tap(inTeamSheet(find.text('Add a member')));
          await settle(tester);
          await tester.tap(itemSaying('reviewer'));
          await settle(tester);

          expect(
            teamRowsOf(tester).last,
            'reviewer · reviewer · Codex · astra · xhigh',
          );
        },
      );

      testWidgets(
        "when you pick Build team in a new chat's Role and app-implementer's role chip, reviewer, "
        'then it starts as a reviewer, on Codex.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');

          await tester.tap(
            inTeamRow('app-implementer', chipSaying('implementer')),
          );
          await settle(tester);
          await tester.tap(itemSaying('reviewer'));
          await settle(tester);
          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          expect(startedOf(backend)[1], 'app-implementer · reviewer · codex');
        },
      );

      testWidgets(
        "when you pick Build team in a new chat's Role and Codex in app-implementer's runs-on card, "
        "then it starts on Codex, at Codex's own.",
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');

          await tester.tap(
            inTeamRow('app-implementer', chipSaying('Claude · Opus · max')),
          );
          await settle(tester);
          await tester.tap(inMemberCard(find.byType(AgentValue)));
          await settle(tester);
          await tester.tap(itemSaying('Codex'));
          await settle(tester);
          await tester.tap(inTeamSheet(find.text('New team')));
          await settle(tester);
          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          expect(
            startedOf(backend)[1],
            'app-implementer · implementer · codex',
          );
        },
      );

      testWidgets(
        "when you pick Build team in a new chat's Role and rename app-implementer to Builder, "
        'then it starts named builder.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');

          await tester.tap(
            inTeamRow('app-implementer', find.text('app-implementer')),
          );
          await tester.pump();
          await tester.enterText(
            inTeamRow('app-implementer', find.byType(EditableText)),
            'Builder',
          );
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await settle(tester);
          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          expect(startedOf(backend)[1], startsWith('builder · implementer'));
        },
      );

      testWidgets(
        'when you pick Build team in a new chat\'s Role and "or bring in a session as one", '
        'then the sheet goes, and Bring in shows.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');

          await tester.tap(
            inTeamSheet(find.text('or bring in a session as one ›')),
          );
          await letBringInCome(tester);

          expect(
            (
              sheet: teamSheet.evaluate().length,
              bringIn: bringInShown.evaluate().length,
            ),
            (sheet: 0, bringIn: 1),
          );
        },
      );

      testWidgets("when you pick Build team in a new chat's Role, "
          'then Start the team stands on the ink with round ends, as Send.', (
        tester,
      ) async {
        await show(tester);

        await openNewTeam(tester, 'Build team');

        final start = inTeamSheet(buttonSaying('Start the team'));
        expect(faceOf(tester, start), inkFace(paletteOf(tester, start)));
      });

      testWidgets("when you pick Build team in a new chat's Role and Cancel, "
          'then the sheet goes, and no team starts.', (tester) async {
        await show(tester);
        await openNewTeam(tester, 'Build team');

        await tester.tap(inTeamSheet(buttonSaying('Cancel')));
        await settle(tester);

        expect(
          (
            sheet: teamSheet.evaluate().length,
            started: backend.teamsStarted.length,
          ),
          (sheet: 0, started: 0),
        );
      });

      testWidgets(
        "when you pick Build team in a new chat's Role and app-reviewer's ✕ and half a short motion passes, "
        "then app-reviewer's row is folding where it stood, part of its height left, and navigator's row stands once.",
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');
          final whole = tester.getSize(teamRowOf('app-reviewer')).height;

          await tester.tap(iconButtonSaying('Leave app-reviewer out'));
          await tester.pump();
          await tester.pump(midMotion);
          final folding = uncutOf(tester, teamRowOf('app-reviewer')).height;
          final navigators = teamRowOf('navigator').evaluate().length;

          expect(
            (folding: folding > 0 && folding < whole, navigators: navigators),
            (folding: true, navigators: 1),
          );
        },
      );

      testWidgets(
        "when you pick Build team in a new chat's Role and app-reviewer's ✕ and motion.md's limit passes, "
        'then its row is gone, the six others standing once each, in order.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');

          await tester.tap(iconButtonSaying('Leave app-reviewer out'));
          await tester.pump();
          await tester.pump(motionLimit);
          await tester.pump();

          expect(teamRowsOf(tester), [
            'coordinator · coordinator · Claude · Opus · max',
            'app-implementer · implementer · Claude · Opus · max',
            'server-implementer · implementer · Claude · Opus · xhigh',
            'server-reviewer · reviewer · Codex · astra · xhigh',
            'light-implementer · implementer · Claude · Opus · high',
            'navigator · navigator · Codex · terra · high',
          ]);
        },
      );

      testWidgets(
        "when you pick Build team in a new chat's Role and add five reviewers by Add a member, "
        'then Start the team stays in sight, under the rows.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');

          for (var added = 0; added < 5; added++) {
            await addMember(tester, 'reviewer');
          }

          expect(
            inTeamSheet(buttonSaying('Start the team')).hitTestable(),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when you pick Build team in a new chat's Role and app-reviewer's runs-on chip, "
        'then its card marks astra, the model its template names, among its models.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');

          await tester.tap(
            inTeamRow('app-reviewer', chipSaying('Codex · astra · xhigh')),
          );
          await settle(tester);

          final models = tester.widget<Tabs<String?>>(
            inMemberCard(find.byType(Tabs<String?>)),
          );
          expect(
            (chosen: models.chosen, listed: models.values.contains('astra')),
            (chosen: 'astra', listed: true),
          );
        },
      );
    },
  );

  group(
    "Given Design pages open in kestrel with page 17's roles and team templates, in a window 480 high,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend());

      Future<void> show(WidgetTester tester) => showAgentsPage(
        tester,
        backend,
        chat: ChatState.designPages.id,
        window: shortWindow,
      );

      testWidgets(
        "when you pick Build team in a new chat's Role and a notch of the wheel scrolls its rows 50 down, "
        'then midway they have glided part of the way.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');

          await turnWheel(
            tester,
            tester.getCenter(scrollHolding(sheetRows)),
            50,
          );
          await tester.pump(midMotion);

          expect(scrolledAt(tester, sheetRows), inExclusiveRange(0, 50));
        },
      );

      testWidgets(
        "when you pick Build team in a new chat's Role and a notch of the wheel scrolls its rows 50 down, "
        'then within the limit they rest 50 down.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester, 'Build team');

          await turnWheel(
            tester,
            tester.getCenter(scrollHolding(sheetRows)),
            50,
          );
          await tester.pump(motionLimit);

          expect(scrolledAt(tester, sheetRows), 50);
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion, and Design pages open in kestrel with page 17's roles and team templates, in a window 480 high, "
    "when you pick Build team in a new chat's Role and a notch of the wheel scrolls its rows 50 down, "
    'then at the next frame they rest 50 down.',
    (tester) async {
      setReducedMotion(tester);
      await showAgentsPage(
        tester,
        TemplatesPage.backend(),
        chat: ChatState.designPages.id,
        window: shortWindow,
      );
      await openNewTeam(tester, 'Build team');

      await turnWheel(tester, tester.getCenter(scrollHolding(sheetRows)), 50);

      expect(scrolledAt(tester, sheetRows), 50);
    },
  );

  testWidgets(
    "Given reduced motion, and Design pages open in kestrel with page 17's roles and team templates, "
    "when you pick Build team in a new chat's Role and app-reviewer's ✕, "
    'then the next frame shows its row gone, the six others standing once each, in order.',
    (tester) async {
      setReducedMotion(tester);
      await showAgentsPage(
        tester,
        TemplatesPage.backend(),
        chat: ChatState.designPages.id,
      );
      await openNewTeam(tester, 'Build team');

      await tester.tap(iconButtonSaying('Leave app-reviewer out'));
      await tester.pump();

      expect(teamRowsOf(tester), [
        'coordinator · coordinator · Claude · Opus · max',
        'app-implementer · implementer · Claude · Opus · max',
        'server-implementer · implementer · Claude · Opus · xhigh',
        'server-reviewer · reviewer · Codex · astra · xhigh',
        'light-implementer · implementer · Claude · Opus · high',
        'navigator · navigator · Codex · terra · high',
      ]);
    },
  );

  group(
    "Given Design pages open in kestrel, with page 17's roles and team templates, a new chat's Role open, and the server then refusing to read the roles while hc is unavailable,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend());

      /// Opens the new chat's Role while the roles can be read, then has
      /// the server refuse them, as hc goes.
      Future<void> showRoleThenFail(WidgetTester tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await openNewChatsRole(tester);
        backend.rolesFailure = const Refused('hc is unavailable', passes: true);
      }

      testWidgets(
        'when you pick Build team there, '
        "then where its rows will come Ruddr's face stands still over \"Couldn't read the roles\", and why under that, From saying it starts Build team's seven agents.",
        (tester) async {
          await showRoleThenFail(tester);

          await pickInRole(tester, 'Build team');

          final face = inTeamSheet(find.byType(OnItsWayFace));
          Finder says(String text) =>
              find.descendant(of: face, matching: find.text(text));
          expect(
            (
              working: tester
                  .widget<WaitFace>(
                    find.descendant(of: face, matching: find.byType(WaitFace)),
                  )
                  .working,
              why:
                  tester.getTopLeft(says('hc is unavailable')).dy >=
                  tester.getBottomLeft(says("Couldn't read the roles")).dy,
              from: inTeamSheet(
                find.text('7 agents, each in its role · or start empty'),
              ).evaluate().length,
            ),
            (working: false, why: true, from: 1),
          );
        },
      );

      testWidgets(
        'when you pick Build team there, the server reads the roles again, and "Couldn\'t read the roles" is clicked, '
        "then New team's rows are kestrel's Build team's seven agents, and no face stands in its sheet.",
        (tester) async {
          await showRoleThenFail(tester);
          await pickInRole(tester, 'Build team');

          backend.rolesFailure = null;
          await tester.tap(inTeamSheet(find.text("Couldn't read the roles")));
          await settle(tester);

          expect(
            (
              rows: teamRowsOf(tester).length,
              faces: inTeamSheet(find.byType(OnItsWayFace)).evaluate().length,
            ),
            (rows: 7, faces: 0),
          );
        },
      );
    },
  );

  group(
    "Given Design pages open in kestrel, with page 17's roles and team templates, Claude listing Haiku 4.5 at none beyond its tabs,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = TemplatesPage.backend()
              ..models = const [claudeBeyondItsTabs],
      );

      testWidgets(
        "when you pick Build team in a new chat's Role, Haiku 4.5 from ⋯ in app-implementer's runs-on card, on Opus · max, and Start the team, "
        'then app-implementer starts on Haiku 4.5 at none.',
        (tester) async {
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openNewTeam(tester, 'Build team');

          await tester.tap(
            inTeamRow('app-implementer', chipSaying('Claude · Opus · max')),
          );
          await settle(tester);
          await tester.tap(inMemberCard(iconButtonSaying('More models')));
          await tester.pump();
          await tester.pump();
          await tester.pump(motionLimit);
          await tester.pump();
          await pickFound(tester, 'Haiku 4.5');
          await tester.tap(inTeamSheet(find.text('New team')));
          await settle(tester);
          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          final (_, team) = backend.teamsStarted.last;
          final member = team.members.singleWhere(
            (member) => member.name == 'app-implementer',
          );
          expect((member.model, member.effort), ('Haiku 4.5', ''));
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open in kestrel, with page 17's roles and team templates, Codex's lists naming astra gpt-6.2-astra by its id, "
    "when you pick Build team in a new chat's Role, astra in navigator's runs-on card, on Codex · terra · high, and Start the team, "
    "then navigator starts on gpt-6.2-astra, the id astra's tab showed.",
    (tester) async {
      final backend = TemplatesPage.backend()..models = const [codexByIds];
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
      await openNewTeam(tester, 'Build team');

      await tester.tap(
        inTeamRow('navigator', chipSaying('Codex · terra · high')),
      );
      await settle(tester);
      await tester.tap(inMemberCard(find.text('astra')));
      await settle(tester);
      await tester.tap(inTeamSheet(find.text('New team')));
      await settle(tester);
      await tester.tap(inTeamSheet(buttonSaying('Start the team')));
      await settle(tester);

      final (_, team) = backend.teamsStarted.last;
      final member = team.members.singleWhere(
        (member) => member.name == 'navigator',
      );
      expect(member.model, 'gpt-6.2-astra');
    },
  );

  group(
    "Given Design pages open in kestrel, with page 17's roles and kestrel's Audit team, its auditor a reviewer on gpt-6.2-astra, by its id, at xhigh, "
    "and Codex's lists naming astra gpt-6.3-astra and GPT-6.2-Astra beyond its tabs, each by its id,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = TemplatesPage.backend(
          kestrelTeams: [
            TeamTemplate(
              name: 'audit',
              coordinator: const TeamAgent(role: 'coordinator'),
              members: const [
                TeamAgent(
                  name: 'auditor',
                  role: 'reviewer',
                  model: 'gpt-6.2-astra',
                  effort: 'xhigh',
                ),
              ],
              place: TemplatePlace.project,
              path: '${Projects.kestrel.folder}/.agents/teams/audit.md',
            ),
          ],
        )..models = const [codexAstraPromoted];
      });

      testWidgets(
        "when you pick Audit in a new chat's Role, "
        "then auditor's row says it runs on GPT-6.2-Astra, its id's name in Codex's lists now.",
        (tester) async {
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

          await openNewTeam(tester, 'Audit');

          expect(
            teamRowsOf(tester).last,
            'auditor · reviewer · Codex · GPT-6.2-Astra · xhigh',
          );
        },
      );

      testWidgets(
        "when you pick Audit in a new chat's Role, astra in auditor's runs-on card and Start the team, "
        "then auditor starts on gpt-6.3-astra, the id astra's tab shows now.",
        (tester) async {
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openNewTeam(tester, 'Audit');

          await tester.tap(
            inTeamRow('auditor', chipSaying('Codex · GPT-6.2-Astra · xhigh')),
          );
          await settle(tester);
          await tester.tap(inMemberCard(find.text('astra')));
          await settle(tester);
          await tester.tap(inTeamSheet(find.text('New team')));
          await settle(tester);
          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          final (_, team) = backend.teamsStarted.last;
          final member = team.members.singleWhere(
            (member) => member.name == 'auditor',
          );
          expect(member.model, 'gpt-6.3-astra');
        },
      );
    },
  );

  group("Given Design pages open in kestrel, Claude on Opus · high by itself, and kestrel's Audit team, its auditor a scout the template names Sonnet for, with no effort, and its helper a scout it names nothing for, "
      "and scout's file naming Claude alone,", () {
    late FakeBackend backend;

    setUp(
      () => backend = TemplatesPage.backend(
        kestrelRoles: const [Role(name: 'scout', agent: AgentKind.claude)],
        kestrelTeams: [
          TeamTemplate(
            name: 'audit',
            coordinator: const TeamAgent(role: 'coordinator'),
            members: const [
              TeamAgent(name: 'auditor', role: 'scout', model: 'Sonnet'),
              TeamAgent(name: 'helper', role: 'scout'),
            ],
            place: TemplatePlace.project,
            path: '${Projects.kestrel.folder}/.agents/teams/audit.md',
          ),
        ],
      ),
    );

    testWidgets(
      "when you pick Audit in a new chat's Role and Start the team, "
      "then auditor starts on Sonnet · high, as its row shows it, and the coordinator and helper with neither named, on its role's and Claude's own.",
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await openNewTeam(tester, 'Audit');
        final shown = teamRowsOf(tester);

        await tester.tap(inTeamSheet(buttonSaying('Start the team')));
        await settle(tester);

        expect(
          [shown[1], startedOf(backend)],
          [
            'auditor · scout · Claude · Sonnet · high',
            [
              'coordinator · coordinator · claude',
              'auditor · scout · claude · Sonnet · high',
              'helper · scout · claude',
            ],
          ],
        );
      },
    );

    testWidgets(
      "when you pick Audit in a new chat's Role, Haiku in helper's runs-on card and Start the team, "
      'then helper starts on Haiku · high, as its card shows it.',
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await openNewTeam(tester, 'Audit');
        await tester.tap(
          inTeamRow('helper', chipSaying('Claude · Opus · high')),
        );
        await settle(tester);
        await tester.tap(inMemberCard(find.text('Haiku')));
        await settle(tester);
        await tester.tap(inTeamSheet(find.text('New team')));
        await settle(tester);

        await tester.tap(inTeamSheet(buttonSaying('Start the team')));
        await settle(tester);

        expect(
          startedOf(backend).last,
          'helper · scout · claude · Haiku · high',
        );
      },
    );
  });
}
