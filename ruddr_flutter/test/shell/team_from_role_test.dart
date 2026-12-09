import 'dart:async';

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show FaceLeaves, OnItsWayFace, WaitFace, historyRise, onItsWayAfter;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/templates.dart';
import 'agent_card_test.dart' as card show openCard, openRoles;
import 'agent_card_test.dart' show roleMenu, rolesOf;
import 'new_chat_roles_test.dart' show openRoles, opened;
import 'new_chat_test.dart' as fresh show chip, item;
import 'new_team_test.dart' show startedOf;
import 'save_template_test.dart' show openSaveFromRow, tapSave;

// A team starts from a new chat's Role (A234; navigation.md, *One + per
// page*; design page 63, rules 7 and 8): the Role on a new chat's card lists
// your team templates under the roles, each with how many agents it starts,
// and one picked opens New team's sheet on it, in the chat's project,
// growing from it. Roles and teams… stays at its foot. The phone's lists
// them too (A247; doors/p2 A), its Roles and teams… waiting for its screen
// (A248).

/// The team, or the role, that reads [label] in the open Role.
Finder inRole(String label) =>
    find.descendant(of: roleMenu, matching: itemSaying(label));

/// Opens a new chat from the chat open, letting it come.
Future<void> openNewChat(WidgetTester tester) async {
  await tapPlus(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Opens a new chat from the chat open, then its card from its avatar and
/// the card's roles, letting each come.
Future<void> openNewChatsRoles(WidgetTester tester) async {
  await openNewChat(tester);
  await openRoles(tester);
}

/// Moves the new chat from [from] to [project] by its project chip, letting
/// what it reads there come.
Future<void> moveNewChat(
  WidgetTester tester, {
  required String from,
  required String project,
}) async {
  await tester.tap(fresh.chip(from));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.tap(fresh.item(project));
  await settle(tester);
}

/// Picks [team] in the open Role, and lets New team's sheet grow in.
Future<void> pickTeam(WidgetTester tester, String team) async {
  await tester.tap(inRole(team));
  await settle(tester);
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
        "when the roles on a new chat's card open, "
        "then they list No role, checked, herdr's Reviewer and your roles, herdr's Build team, your Small team and Empty under them, and Roles and teams… at their foot.",
        (tester) async {
          await show(tester);

          await openNewChatsRoles(tester);

          expect(
            rolesOf(tester),
            'No role ✓, Reviewer, Coordinator, Implementer, Navigator, '
            'Build team, Small team, Empty, Roles and teams…',
          );
        },
      );

      testWidgets("when the roles on a new chat's card open, "
          'then Build team says it starts 7 agents, and Small team 3.', (
        tester,
      ) async {
        await show(tester);

        await openNewChatsRoles(tester);

        expect(
          (
            build: find
                .descendant(
                  of: inRole('Build team'),
                  matching: find.text('7 agents'),
                )
                .evaluate()
                .length,
            small: find
                .descendant(
                  of: inRole('Small team'),
                  matching: find.text('3 agents'),
                )
                .evaluate()
                .length,
          ),
          (build: 1, small: 1),
        );
      });

      testWidgets(
        "when Design pages is saved as a team template from its row with a new chat's card open, and the roles on that card open, "
        "then they list Design pages among herdr's templates, before your Small team.",
        (tester) async {
          await show(tester);
          await openNewChat(tester);
          await openRunsOn(tester);

          await openSaveFromRow(tester, 'Design pages');
          await tapSave(tester);
          await openRoles(tester);

          expect(
            rolesOf(tester),
            'No role ✓, Reviewer, Coordinator, Implementer, Navigator, '
            'Build team, Design pages, Small team, Empty, Roles and teams…',
          );
        },
      );

      testWidgets(
        "when the roles on its agent's card open, "
        "then they list No role, checked, herdr's Reviewer and your roles, and Roles and teams… at their foot, with no team template, which a new chat alone offers.",
        (tester) async {
          await show(tester);

          await card.openCard(tester);
          await card.openRoles(tester);

          expect(
            rolesOf(tester),
            'No role ✓, Reviewer, Coordinator, Implementer, Navigator, '
            'Roles and teams…',
          );
        },
      );

      testWidgets(
        "when Small team, under herdr's Build team, is picked in the roles on a new chat's card, "
        "then New team's sheet opens on Small team, as yours.",
        (tester) async {
          await show(tester);
          await openNewChatsRoles(tester);

          await pickTeam(tester, 'Small team');

          expect(
            tester
                .widget<HeaderChip>(inTeamSheet(chipSaying('Small team')))
                .detail,
            'yours',
          );
        },
      );

      testWidgets(
        "when Small team, under herdr's Build team, is picked in the roles on a new chat's card, "
        "then New team's rows are Small team's three agents, each in its role, on what it runs on in herdr.",
        (tester) async {
          await show(tester);
          await openNewChatsRoles(tester);

          await pickTeam(tester, 'Small team');

          expect(teamRowsOf(tester), [
            'coordinator · coordinator · Claude · Opus · max',
            'implementer · implementer · Claude · Opus · high',
            'reviewer · reviewer · Codex · astra · xhigh',
          ]);
        },
      );

      testWidgets(
        "when Small team is picked in the roles on a new chat's card and the first frame after draws, "
        "then New team's sheet stands at its full size above the window's top (corners/p2 A).",
        (tester) async {
          await show(tester);
          await openNewChatsRoles(tester);

          await tester.tap(inRole('Small team'));
          await tester.pump();
          final first = tester.getRect(teamSheet);
          await tester.pump(motionLimit);
          final rest = tester.getRect(teamSheet);

          expect(
            first.size,
            within(distance: precisionErrorTolerance, from: rest.size),
          );
          expect(first.bottom, lessThanOrEqualTo(precisionErrorTolerance));
        },
      );

      testWidgets(
        "when Small team is picked in the roles on a new chat's card and Cancel is clicked, "
        "then New team's sheet goes back up at its full size each frame until it has gone (corners/p2 A).",
        (tester) async {
          await show(tester);
          await openNewChatsRoles(tester);
          await pickTeam(tester, 'Small team');
          final rest = tester.getRect(teamSheet);

          await tester.tap(inTeamSheet(buttonSaying('Cancel')));
          final going = await eachFrame(
            tester,
            motionLimit,
            () =>
                teamSheet.evaluate().isEmpty ? null : tester.getRect(teamSheet),
          );

          // Seen going back up, frame by frame, before it goes.
          expect(going.nonNulls, hasLength(greaterThan(1)));
          expect([
            for (final rect in going.nonNulls) rect.height,
          ], everyElement(moreOrLessEquals(rest.height)));
        },
      );

      testWidgets(
        "when Small team is picked in the roles on a new chat's card and Start the team is double-clicked while the server is slow to start it, "
        'then the server is asked to start one team (A241, round 5).',
        (tester) async {
          final started = Completer<void>();
          addTearDown(started.complete);
          backend.teamStartHeld = started.future;
          await show(tester);
          await openNewChatsRoles(tester);
          await pickTeam(tester, 'Small team');

          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await tester.tap(
            inTeamSheet(buttonSaying('Start the team')),
            warnIfMissed: false,
          );
          await settle(tester);

          expect(backend.teamsStarted, hasLength(1));
        },
      );

      testWidgets(
        "when Small team is picked in the roles on a new chat's card and Start the team is clicked, "
        "then New team's sheet goes back up at its full size each frame until it has gone (corners/p2 A).",
        (tester) async {
          await show(tester);
          await openNewChatsRoles(tester);
          await pickTeam(tester, 'Small team');
          final rest = tester.getRect(teamSheet);

          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          final going = await eachFrame(
            tester,
            motionLimit,
            () =>
                teamSheet.evaluate().isEmpty ? null : tester.getRect(teamSheet),
          );

          // Seen going back up, frame by frame, before it goes.
          expect(going.nonNulls, hasLength(greaterThan(1)));
          expect([
            for (final rect in going.nonNulls) rect.height,
          ], everyElement(moreOrLessEquals(rest.height)));
        },
      );
    },
  );

  group(
    "Given Design pages open in herdr, with page 17's roles and no team template,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TemplatesPage.backend()
          ..teamFiles.clear()
          ..projectTeams.clear(),
      );

      Future<void> show(WidgetTester tester) =>
          showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      testWidgets(
        "when the roles on a new chat's card open, "
        'then they list No role, checked, the roles, Empty alone under them, and Roles and teams… at their foot.',
        (tester) async {
          await show(tester);

          await openNewChatsRoles(tester);

          expect(
            rolesOf(tester),
            'No role ✓, Reviewer, Coordinator, Implementer, Navigator, '
            'Empty, Roles and teams…',
          );
        },
      );

      testWidgets("when Empty is picked in the roles on a new chat's card, "
          "then New team's sheet opens on Empty, its coordinator alone.", (
        tester,
      ) async {
        await show(tester);
        await openNewChatsRoles(tester);

        await pickTeam(tester, 'Empty');

        expect(
          (
            from: inTeamSheet(chipSaying('Empty')).evaluate().length,
            rows: teamRowsOf(tester).join(' | '),
          ),
          (from: 1, rows: 'coordinator · coordinator · Claude · Opus · max'),
        );
      });

      testWidgets(
        "when Empty is picked in the roles on a new chat's card and Start the team is clicked, "
        "then the server starts its coordinator alone in herdr's folder.",
        (tester) async {
          await show(tester);
          await openNewChatsRoles(tester);

          await pickTeam(tester, 'Empty');
          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          expect(
            (
              folder: backend.teamsStarted.single.$1,
              agents: startedOf(backend).join(' | '),
            ),
            (
              folder: Projects.herdr.folder,
              agents: 'coordinator · coordinator · claude',
            ),
          );
        },
      );
    },
  );

  group(
    "Given Design pages open in herdr, with page 17's roles and team templates, and a new chat from it moved to Basalt upkeep by its project chip,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend());

      Future<void> show(WidgetTester tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await openNewChat(tester);
        await moveNewChat(
          tester,
          from: Projects.herdr.name,
          project: Projects.serverpod.name,
        );
      }

      testWidgets(
        'when the roles on its card open, '
        'then they list No role, checked, your roles, your Small team alone and Empty under them, and Roles and teams… at their foot.',
        (tester) async {
          await show(tester);

          await openRoles(tester);

          expect(
            rolesOf(tester),
            'No role ✓, Coordinator, Implementer, Navigator, Reviewer, '
            'Small team, Empty, Roles and teams…',
          );
        },
      );

      testWidgets(
        'when Small team is picked in the roles on its card and Start the team is clicked, '
        "then the server starts Small team's three in Basalt upkeep's folder, each in its role.",
        (tester) async {
          await show(tester);
          await openRoles(tester);

          await pickTeam(tester, 'Small team');
          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          expect(
            (
              folder: backend.teamsStarted.single.$1,
              agents: startedOf(backend).join(' | '),
            ),
            (
              folder: Projects.serverpod.folder,
              agents:
                  'coordinator · coordinator · claude | '
                  'implementer · implementer · claude | '
                  'reviewer · reviewer · codex',
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open in herdr, with page 17's roles and team templates, Basalt upkeep's own reviewer on Claude, and a new chat from Design pages moved to Basalt upkeep, its roles there yet to come, "
    'when Small team is picked in the roles on its card, its roles come, and Start the team is clicked, '
    "then the server starts Small team's reviewer on Claude, as Basalt upkeep's reviewer names it.",
    (tester) async {
      final backend = TemplatesPage.backend(
        serverpodRoles: const [
          Role(
            name: 'reviewer',
            agent: AgentKind.claude,
            place: TemplatePlace.project,
          ),
        ],
      );
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
      await openNewChat(tester);
      final roles = Completer<void>();
      backend.rolesWait.add(roles.future);
      await moveNewChat(
        tester,
        from: Projects.herdr.name,
        project: Projects.serverpod.name,
      );

      await openRoles(tester);
      await pickTeam(tester, 'Small team');
      roles.complete();
      await settle(tester);
      await tester.tap(inTeamSheet(buttonSaying('Start the team')));
      await settle(tester);

      expect(
        startedOf(backend).join(' | '),
        'coordinator · coordinator · claude | '
        'implementer · implementer · claude | '
        'reviewer · reviewer · claude',
      );
    },
  );

  group(
    "Given Design pages open in herdr, with page 17's roles and team templates, a new chat's Role open, and the roles New team reads yet to come,",
    () {
      // Each test holds the roles in its own zone, the test's, whose frames
      // let them come.
      testWidgets(
        'when Small team is picked, '
        "then New team's sheet holds no agent's row yet, none to change before its roles come.",
        (tester) async {
          final backend = TemplatesPage.backend();
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openNewChatsRoles(tester);
          final roles = Completer<void>();
          backend.rolesWait.add(roles.future);

          await pickTeam(tester, 'Small team');

          expect(teamRowsOf(tester), isEmpty);
        },
      );

      testWidgets(
        'when Small team is picked and the roles have been on their way a while, '
        "then Ruddr's face stands at its size where New team's rows will come, over \"Reading the roles…\", above Add a member, as From says it starts Small team's three agents.",
        (tester) async {
          final backend = TemplatesPage.backend();
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openNewChatsRoles(tester);
          final roles = Completer<void>();
          backend.rolesWait.add(roles.future);

          await pickTeam(tester, 'Small team');
          await tester.pump(onItsWayAfter);

          final face = inTeamSheet(find.byType(OnItsWayFace));
          final avatar = tester.widget<WaitFace>(
            find.descendant(of: face, matching: find.byType(WaitFace)),
          );
          expect(
            (
              chat: avatar.chat,
              size: avatar.size,
              says: find
                  .descendant(
                    of: face,
                    matching: find.text('Reading the roles…'),
                  )
                  .evaluate()
                  .length,
              aboveAdd:
                  tester.getBottomLeft(face).dy <=
                  tester.getTopLeft(inTeamSheet(find.text('Add a member'))).dy,
              from: inTeamSheet(
                find.text('3 agents, each in its role · or empty, adding each'),
              ).evaluate().length,
            ),
            (
              chat: null,
              size: OnItsWayFace.sizeOn(phone: false),
              says: 1,
              aboveAdd: true,
              from: 1,
            ),
          );
        },
      );

      testWidgets(
        'when Small team is picked, the roles have been on their way a while, and then they come and half the rise passes, '
        "then Ruddr's face has risen from where it stood, fading, as the coordinator's row rises in under it, part shown, less than its rise below its place.",
        (tester) async {
          final backend = TemplatesPage.backend();
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openNewChatsRoles(tester);
          final roles = Completer<void>();
          backend.rolesWait.add(roles.future);
          await pickTeam(tester, 'Small team');
          await tester.pump(onItsWayAfter);
          final stood = tester.getCenter(
            inTeamSheet(find.byType(OnItsWayFace)),
          );

          roles.complete();
          await tester.pump();
          await tester.pump();
          await tester.pump(Motion.full.long ~/ 2);

          final leaving = inTeamSheet(
            find.descendant(
              of: find.byType(FaceLeaves),
              matching: find.byType(OnItsWayFace),
            ),
          );
          final face = (
            shows: opacityOf(tester, leaving),
            at: tester.getCenter(leaving),
          );
          final coordinator = (
            shows: opacityOf(tester, teamRowOf('coordinator')),
            top: tester.getTopLeft(teamRowOf('coordinator')).dy,
          );
          await tester.pump(Motion.full.long);
          final rests = tester.getTopLeft(teamRowOf('coordinator')).dy;

          expect(
            (
              risen: face.at.dy < stood.dy,
              fading: face.shows > 0 && face.shows < 1,
              coordinator: coordinator.shows > 0 && coordinator.shows < 1,
              below:
                  coordinator.top > rests &&
                  coordinator.top - rests < historyRise,
            ),
            (risen: true, fading: true, coordinator: true, below: true),
          );
        },
      );

      testWidgets('when Small team is picked and Start the team is clicked, '
          'then no team starts.', (tester) async {
        final backend = TemplatesPage.backend();
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await openNewChatsRoles(tester);
        final roles = Completer<void>();
        backend.rolesWait.add(roles.future);

        await pickTeam(tester, 'Small team');
        await tester.tap(
          inTeamSheet(buttonSaying('Start the team')),
          warnIfMissed: false,
        );
        await settle(tester);

        expect(backend.teamsStarted, isEmpty);
      });

      testWidgets(
        'when Small team is picked and the roles come, '
        "then New team's rows are Small team's three agents, each on its role's agent in herdr.",
        (tester) async {
          final backend = TemplatesPage.backend();
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openNewChatsRoles(tester);
          final roles = Completer<void>();
          backend.rolesWait.add(roles.future);

          await pickTeam(tester, 'Small team');
          roles.complete();
          await settle(tester);

          expect(teamRowsOf(tester), [
            'coordinator · coordinator · Claude · Opus · max',
            'implementer · implementer · Claude · Opus · high',
            'reviewer · reviewer · Codex · astra · xhigh',
          ]);
        },
      );

      testWidgets(
        'when Small team is picked, the roles come and Start the team is clicked, '
        "then the server starts Small team's reviewer on Codex, as herdr's reviewer names it.",
        (tester) async {
          final backend = TemplatesPage.backend();
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openNewChatsRoles(tester);
          final roles = Completer<void>();
          backend.rolesWait.add(roles.future);

          await pickTeam(tester, 'Small team');
          roles.complete();
          await settle(tester);
          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          expect(
            startedOf(backend).join(' | '),
            'coordinator · coordinator · claude | '
            'implementer · implementer · claude | '
            'reviewer · reviewer · codex',
          );
        },
      );
    },
  );

  testWidgets(
    "Given no chat yet, with page 17's roles and your Small team, "
    "when the roles on a new chat's card open, in no project, "
    'then they list No role, checked, and your roles, with no team template, as a team runs in a project.',
    (tester) async {
      await showAgentsPage(
        tester,
        FakeBackend(
          roleFiles: TemplatesPage.yours,
          teamFiles: [
            TemplatesPage.smallTeam.copyWith(place: TemplatePlace.yours),
          ],
        ),
      );

      await chooseNewChat(tester);
      await settle(tester);
      await openRunsOn(tester);
      await card.openRoles(tester);

      expect(
        rolesOf(tester),
        'No role ✓, Coordinator, Implementer, Navigator, Reviewer, '
        'Roles and teams…',
      );
    },
  );

  group(
    "Given Design pages open in herdr, with page 17's roles, and its team templates yet to come,",
    () {
      // Each test holds its templates in its own zone, the test's, whose
      // frames let them come.
      testWidgets(
        "when the roles on a new chat's card are open and the templates come, "
        'then midway Build team has opened part of the way in place.',
        (tester) async {
          final templates = Completer<void>();
          final backend = TemplatesPage.backend()
            ..teamListsWait.add(templates.future);
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openNewChatsRoles(tester);

          templates.complete();
          await deliver(tester);
          await tester.pump(midMotion);

          expect(opened(tester, 'Build team'), inExclusiveRange(0, 1));
        },
      );

      testWidgets(
        "when the roles on a new chat's card are open and the templates come, "
        'then within the motion limit Build team, Small team and Empty stand under the roles, whole.',
        (tester) async {
          final templates = Completer<void>();
          final backend = TemplatesPage.backend()
            ..teamListsWait.add(templates.future);
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openNewChatsRoles(tester);

          templates.complete();
          await deliver(tester);
          final moved = await settle(tester);

          expect(
            (
              moved: moved <= motionLimit,
              roles: rolesOf(tester),
              build: opened(tester, 'Build team'),
            ),
            (
              moved: true,
              roles:
                  'No role ✓, Reviewer, Coordinator, Implementer, Navigator, '
                  'Build team, Small team, Empty, Roles and teams…',
              build: 1.0,
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the phone at Home, with page 17's roles and team templates, "
    "when the roles on a new chat's card in pebble_sync open, "
    "then they list No role, checked, your roles, then your Small team, saying it starts 3 agents, and Empty, with no Roles and teams…, which waits for its screen (plus/p1 B, doors/p2 A).",
    (tester) async {
      await showAgentsPageOnPhone(tester, TemplatesPage.backend());
      await chooseNewChat(tester);
      await settle(tester);

      await openRunsOn(tester);
      await card.openRoles(tester);

      expect(
        (
          roles: rolesOf(tester),
          small: find
              .descendant(
                of: inRole('Small team'),
                matching: find.text('3 agents'),
              )
              .evaluate()
              .length,
        ),
        (
          roles:
              'No role ✓, Coordinator, Implementer, Navigator, Reviewer, '
              'Small team, Empty',
          small: 1,
        ),
      );
    },
  );
}
