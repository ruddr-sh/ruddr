import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/new_team.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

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
    show claudeBeyondItsTabs, pickFound, searchModels;
import 'agent_card_test.dart' show chooseAgent;
import 'lists_glide_test.dart' show scrolledAt, shortWindow;

// New team (A90; agents.md, *Templates*; design page 17, A team; agents/p4
// A): a team from a template, the project's own first, then yours
// everywhere, or empty; each agent with its face, name, role and what it
// runs on, ✕ leaving a member out, Add a member; started at once. Its rows
// glide on the wheel (L132).

/// New team's rows.
Finder get sheetRows => inTeamSheet(find.byType(TeamRows));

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
    "Given Design pages open in herdr, with page 17's roles and team templates,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend());

      Future<void> show(WidgetTester tester) =>
          showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      testWidgets(
        'when you choose New team… in +, '
        "then its sheet starts from herdr's Build team, its seven agents each in its role, on what it runs on.",
        (tester) async {
          await show(tester);

          await openNewTeam(tester);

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

      testWidgets('when you choose New team… in +, '
          "then its From chip names Build team as herdr's.", (tester) async {
        await show(tester);

        await openNewTeam(tester);

        expect(
          tester
              .widget<HeaderChip>(inTeamSheet(chipSaying('Build team')))
              .detail,
          "herdr's",
        );
      });

      testWidgets(
        'when you choose New team… in + and Small team in its From, '
        'then its rows are Small team’s coordinator, implementer and reviewer.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester);

          await chooseInChip(tester, 'Build team', 'Small team');

          expect(teamRowsOf(tester), [
            'coordinator · coordinator · Claude · Opus · max',
            'implementer · implementer · Claude · Opus · high',
            'reviewer · reviewer · Codex · astra · xhigh',
          ]);
        },
      );

      testWidgets('when you choose New team… in + and Empty in its From, '
          'then its coordinator stands alone.', (tester) async {
        await show(tester);
        await openNewTeam(tester);

        await chooseInChip(tester, 'Build team', 'Empty');

        expect(teamRowsOf(tester), [
          'coordinator · coordinator · Claude · Opus · max',
        ]);
      });

      testWidgets(
        'when you choose New team… in + and Start the team, '
        "then the server starts herdr's seven in herdr's folder, each in its role.",
        (tester) async {
          await show(tester);
          await openNewTeam(tester);

          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          expect(
            (
              folder: backend.teamsStarted.single.$1,
              agents: startedOf(backend).join(' | '),
            ),
            (
              folder: Projects.herdr.folder,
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

      testWidgets('when you choose New team… in + and Start the team, '
          'then each agent goes with the face its row showed.', (tester) async {
        await show(tester);
        await openNewTeam(tester);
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
            for (final agent in [team.coordinator, ...team.members]) agent.seed,
          ].join(' '),
          faces,
        );
      });

      testWidgets('when you choose New team… in + and Start the team, '
          "then the sheet goes and its coordinator's chat opens.", (
        tester,
      ) async {
        await show(tester);
        await openNewTeam(tester);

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
      });

      testWidgets("when you choose New team… in + and app-reviewer's ✕, "
          'then the team it starts leaves app-reviewer out.', (tester) async {
        await show(tester);
        await openNewTeam(tester);

        await tester.tap(iconButtonSaying('Leave app-reviewer out'));
        await settle(tester);
        await tester.tap(inTeamSheet(buttonSaying('Start the team')));
        await settle(tester);

        expect(
          startedOf(backend).any((agent) => agent.startsWith('app-reviewer')),
          isFalse,
        );
      });

      testWidgets(
        'when you choose New team… in + and Add a member, as a reviewer, '
        'then a reviewer named reviewer joins its rows, on Codex.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester);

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
        "when you choose New team… in + and app-implementer's role chip, reviewer, "
        'then it starts as a reviewer, on Codex.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester);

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
        "when you choose New team… in + and Codex in app-implementer's runs-on card, "
        "then it starts on Codex, at Codex's own.",
        (tester) async {
          await show(tester);
          await openNewTeam(tester);

          await tester.tap(
            inTeamRow('app-implementer', chipSaying('Claude · Opus · max')),
          );
          await settle(tester);
          await chooseAgent(tester, 'Codex');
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
        "when you choose New team… in + and rename app-implementer to Builder, "
        'then it starts named builder.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester);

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
        'when you choose New team… in + and "or bring in a session as one", '
        'then the sheet goes, and Bring in shows.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester);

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

      testWidgets('when you choose New team… in +, '
          'then Start the team stands on the ink with round ends, as Send.', (
        tester,
      ) async {
        await show(tester);

        await openNewTeam(tester);

        final start = inTeamSheet(buttonSaying('Start the team'));
        expect(faceOf(tester, start), inkFace(paletteOf(tester, start)));
      });

      testWidgets('when you choose New team… in + and Cancel, '
          'then the sheet goes, and no team starts.', (tester) async {
        await show(tester);
        await openNewTeam(tester);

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
        "when you choose New team… in + and app-reviewer's ✕ and half a short motion passes, "
        "then app-reviewer's row is folding where it stood, part of its height left, and navigator's row stands once.",
        (tester) async {
          await show(tester);
          await openNewTeam(tester);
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
        "when you choose New team… in + and app-reviewer's ✕ and motion.md's limit passes, "
        'then its row is gone, the six others standing once each, in order.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester);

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
        'when you choose New team… in + and add five reviewers by Add a member, '
        'then Start the team stays in sight, under the rows.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester);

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
        "when you choose New team… in + and app-reviewer's runs-on chip, "
        'then its card marks astra, the model its template names, among its models.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester);

          await tester.tap(
            inTeamRow('app-reviewer', chipSaying('Codex · astra · xhigh')),
          );
          await settle(tester);

          final models = tester.widget<Tabs<String?>>(
            find.byType(Tabs<String?>).first,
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
    "Given Design pages open in herdr with page 17's roles and team templates, in a window 480 high,",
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
        'when you choose New team… in + and a notch of the wheel scrolls its rows 50 down, '
        'then midway they have glided part of the way.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester);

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
        'when you choose New team… in + and a notch of the wheel scrolls its rows 50 down, '
        'then within the limit they rest 50 down.',
        (tester) async {
          await show(tester);
          await openNewTeam(tester);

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
    "Given reduced motion, and Design pages open in herdr with page 17's roles and team templates, in a window 480 high, "
    'when you choose New team… in + and a notch of the wheel scrolls its rows 50 down, '
    'then at the next frame they rest 50 down.',
    (tester) async {
      setReducedMotion(tester);
      await showAgentsPage(
        tester,
        TemplatesPage.backend(),
        chat: ChatState.designPages.id,
        window: shortWindow,
      );
      await openNewTeam(tester);

      await turnWheel(tester, tester.getCenter(scrollHolding(sheetRows)), 50);

      expect(scrolledAt(tester, sheetRows), 50);
    },
  );

  testWidgets(
    "Given reduced motion, and Design pages open in herdr with page 17's roles and team templates, "
    "when you choose New team… in + and app-reviewer's ✕, "
    'then the next frame shows its row gone, the six others standing once each, in order.',
    (tester) async {
      setReducedMotion(tester);
      await showAgentsPage(
        tester,
        TemplatesPage.backend(),
        chat: ChatState.designPages.id,
      );
      await openNewTeam(tester);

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

  testWidgets(
    "Given the phone at Home, with page 17's roles and team templates, "
    'when you tap +, '
    'then its sheet holds New chat, Bring in…, New note… and New project…, with no New team… or Roles and teams.',
    (tester) async {
      await showAgentsPageOnPhone(tester, TemplatesPage.backend());

      await tester.tap(plusButton);
      await settle(tester);

      expect(
        [
          for (final item in tester.widgetList<MenuItem>(find.byType(MenuItem)))
            item.label,
        ],
        ['New chat', 'Bring in…', 'New note…', 'New project…'],
      );
    },
  );

  group(
    "Given Design pages open in herdr, with page 17's roles and team templates, the server refusing to read the roles while hc is unavailable,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = TemplatesPage.backend()
              ..rolesFailure = const Refused('hc is unavailable', passes: true),
      );

      testWidgets('when you choose New team… in +, '
          "then From says it couldn't read the roles, and why.", (
        tester,
      ) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

        await openNewTeam(tester);

        expect(
          (
            failed: inTeamSheet(
              find.text("Couldn't read the roles"),
            ).evaluate().length,
            why: inTeamSheet(find.text('hc is unavailable')).evaluate().length,
          ),
          (failed: 1, why: 1),
        );
      });

      testWidgets(
        'when you choose New team… in +, the server reads the roles again, and "Couldn\'t read the roles" is clicked, '
        "then From says it starts herdr's Build team's seven agents.",
        (tester) async {
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openNewTeam(tester);

          backend.rolesFailure = null;
          await tester.tap(inTeamSheet(find.text("Couldn't read the roles")));
          await settle(tester);

          expect(
            inTeamSheet(
              find.text('7 agents, each in its role · or empty, adding each'),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given Design pages open in herdr, with page 17's roles and team templates, Claude listing Haiku 4.5 at none beyond its tabs,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = TemplatesPage.backend()
              ..models = const [claudeBeyondItsTabs],
      );

      testWidgets(
        "when you choose New team… in +, Haiku 4.5 from ⋯ in app-implementer's runs-on card, on Opus · max, and Start the team, "
        'then app-implementer starts on Haiku 4.5 at none.',
        (tester) async {
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openNewTeam(tester);

          await tester.tap(
            inTeamRow('app-implementer', chipSaying('Claude · Opus · max')),
          );
          await settle(tester);
          await searchModels(tester);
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
}
