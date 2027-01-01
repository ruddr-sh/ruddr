import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart' show RunsOnCard;
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:ruddr_flutter/src/shell/new_team.dart';
import 'package:ruddr_flutter/src/shell/roles_view.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/templates.dart';
import 'agent_card_models_test.dart'
    show
        claudeBeyondItsTabs,
        codexAstraPromoted,
        modelMenu,
        modelSearch,
        pickFound,
        searchModels;
import 'agent_card_test.dart' show openRoles, tabOf;
import 'lists_glide_test.dart' show scrolledAt, scrolledIn, shortWindow;

// Roles and teams (A90; agents.md, *Templates*, *A role*; design page 17,
// Roles and teams): the two places in the list, the replaced struck; a
// role's path headed by its place, a chip that moves it; what it runs on
// in one line, opening the picker; its instructions edited in place; who
// runs in it. Its list and a team's rows glide on the wheel (L132).

/// The instructions' field of the role picked.
Finder get instructions => inRolesView(find.byType(TextField));

/// The server unable to reach hc, as a read it refuses.
const _hcAway = Refused('hc is unavailable', passes: true);

/// kestrel's twelve helpers, roles of its own, each on Claude.
final twelveHelpers = [
  for (var n = 1; n <= 12; n++)
    Role(
      name: 'helper-$n',
      agent: AgentKind.claude,
      place: TemplatePlace.project,
      path: '${TemplatesPage.kestrelRoles}/helper-$n.md',
    ),
];

/// kestrel's Crew: its coordinator and twelve implementers, crew-1 to
/// crew-12.
final crewOfTwelve = TeamTemplate(
  name: 'crew',
  coordinator: const TeamAgent(role: 'coordinator'),
  members: [
    for (var n = 1; n <= 12; n++)
      TeamAgent(name: 'crew-$n', role: 'implementer'),
  ],
  place: TemplatePlace.project,
  path: '${Projects.kestrel.folder}/.agents/teams/crew.md',
);

/// Basalt upkeep's own reviewer, of the same name as kestrel's, on what
/// kestrel's isn't.
final basaltReviewer = Role(
  name: 'reviewer',
  agent: AgentKind.claude,
  model: 'Opus',
  effort: 'high',
  place: TemplatePlace.project,
  path: '${Projects.basalt.folder}/.agents/roles/reviewer.md',
);

/// Its instructions.
const basaltReviewerBody =
    '# Reviewer\n'
    '\n'
    'You review the pull requests on basalt.';

void main() {
  group(
    "Given Design pages open in kestrel, with page 17's roles and team templates,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend());

      Future<void> show(WidgetTester tester) =>
          showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      testWidgets(
        "when you open Roles and teams from a new chat's Role, "
        "then its list holds kestrel's own first and yours everywhere after, yours replaced in kestrel struck, roles above teams.",
        (tester) async {
          await show(tester);

          await openRolesAndTeams(tester);

          expect(rolesListOf(tester), [
            'ROLES',
            'kestrel',
            'reviewer',
            'astra · xhigh',
            'Everywhere',
            'coordinator',
            'Opus · max',
            'implementer',
            'Opus · high',
            'navigator',
            'terra · high',
            'reviewer',
            'replaced in kestrel',
            'TEAMS',
            'kestrel',
            'Build team',
            '7',
            'Everywhere',
            'Small team',
            '3',
          ]);
        },
      );

      testWidgets(
        "when you open Roles and teams from a new chat's Role while kestrel's reviewer's file can't be read, "
        'then its pane says "Couldn\'t read its file" where its instructions would be, which reports it.',
        (tester) async {
          final reading = Completer<void>();
          await show(tester);
          backend.roleFilesWait.add(reading.future);

          final reported = await reportedBy(() async {
            await openRolesAndTeams(tester);
            await settle(tester);
            reading.completeError(_hcAway);
            await settle(tester);
          });

          expect(
            (
              reported: reported.single,
              says: inRolesView(
                find.text("Couldn't read its file"),
              ).evaluate().length,
              instructions: instructions.evaluate().length,
            ),
            (reported: _hcAway, says: 1, instructions: 0),
          );
        },
      );

      testWidgets(
        "when you open Roles and teams from a new chat's Role while kestrel's reviewer's file can't be read, and \"Couldn't read its file\" is clicked once it can, "
        "then its pane shows kestrel's reviewer's instructions.",
        (tester) async {
          final reading = Completer<void>();
          await show(tester);
          backend.roleFilesWait.add(reading.future);
          await reportedBy(() async {
            await openRolesAndTeams(tester);
            await settle(tester);
            reading.completeError(_hcAway);
            await settle(tester);
          });

          await tester.tap(inRolesView(find.text("Couldn't read its file")));
          await settle(tester);

          expect(
            tester.widget<TextField>(instructions).controller!.text,
            TemplatesPage.reviewerBody,
          );
        },
      );

      testWidgets("when you open Roles and teams from a new chat's Role, "
          'then yours replaced in kestrel has its name struck.', (
        tester,
      ) async {
        await show(tester);

        await openRolesAndTeams(tester);

        expect(
          [
            for (final text in tester.widgetList<Text>(
              find.descendant(
                of: templateList,
                matching: find.text('reviewer'),
              ),
            ))
              text.style?.decoration,
          ],
          [null, TextDecoration.lineThrough],
        );
      });

      testWidgets(
        "when you open Roles and teams from a new chat's Role, "
        "then kestrel's reviewer shows: its place, its path, its name, what it runs on and its instructions.",
        (tester) async {
          await show(tester);

          await openRolesAndTeams(tester);

          expect(
            (
              place: tester
                  .widget<HeaderChip>(inRolesView(find.byType(HeaderChip)))
                  .label,
              path: inRolesView(
                find.text('~/code/kestrel/.agents/roles/reviewer.md'),
              ).evaluate().length,
              runsOn: inRolesView(
                find.text('Codex · astra · xhigh'),
              ).evaluate().length,
              instructions: tester
                  .widget<TextField>(instructions)
                  .controller!
                  .text,
            ),
            (
              place: 'kestrel',
              path: 1,
              runsOn: 1,
              instructions: TemplatesPage.reviewerBody,
            ),
          );
        },
      );

      testWidgets("when you open Roles and teams from a new chat's Role, "
          "then kestrel's reviewer is in use by Design pages' two reviewers.", (
        tester,
      ) async {
        await show(tester);

        await openRolesAndTeams(tester);

        expect(
          (
            app: inRolesView(find.text('app-reviewer')).evaluate().length,
            server: inRolesView(find.text('server-reviewer')).evaluate().length,
          ),
          (app: 1, server: 1),
        );
      });

      testWidgets('when you write in its instructions and a second passes, '
          "then kestrel's reviewer's file holds what you wrote.", (
        tester,
      ) async {
        await show(tester);
        await openRolesAndTeams(tester);

        await tester.enterText(instructions, '# Reviewer\n\nBe brief.');
        await tester.pump(RolesView.saveAfter);
        await tester.pump();

        final (file, project) = backend.rolesSaved.single;
        expect(
          (
            name: file.role.name,
            place: file.role.place,
            project: project,
            body: file.body,
          ),
          (
            name: 'reviewer',
            place: TemplatePlace.project,
            project: Projects.kestrel.id,
            body: '# Reviewer\n\nBe brief.',
          ),
        );
      });

      testWidgets(
        'when you write in its instructions and half a second passes, '
        'then nothing is written yet.',
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);

          await tester.enterText(instructions, '# Reviewer\n\nBe brief.');
          await tester.pump(RolesView.saveAfter ~/ 2);

          expect(backend.rolesSaved, isEmpty);
        },
      );

      testWidgets('when you click what it runs on and pick high, '
          "then kestrel's reviewer's file runs it on astra at high.", (
        tester,
      ) async {
        await show(tester);
        await openRolesAndTeams(tester);

        await tester.tap(inRolesView(find.text('Codex · astra · xhigh')));
        await settle(tester);
        await tester.tap(find.text('high'));
        await settle(tester);

        final (file, _) = backend.rolesSaved.single;
        expect(
          (
            agent: file.role.agent,
            model: file.role.model,
            effort: file.role.effort,
            body: file.body,
          ),
          (
            agent: TemplatesPage.reviewer.agent,
            model: 'astra',
            effort: 'high',
            body: TemplatesPage.reviewerBody,
          ),
        );
      });

      testWidgets(
        "when you pick navigator and move it to kestrel by its place's chip, "
        'then it moves, and the list shows it under kestrel.',
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.tap(inRolesView(find.text('navigator')));
          await settle(tester);

          await chooseInChip(tester, 'Everywhere', 'kestrel');

          expect(
            (
              moved: backend.moved.single,
              list: rolesListOf(tester).sublist(0, 6).join(' | '),
            ),
            (
              moved: (
                'role',
                'navigator',
                TemplatePlace.yours,
                TemplatePlace.project,
              ),
              list:
                  'ROLES | kestrel | navigator | terra · high | reviewer | '
                  'astra · xhigh',
            ),
          );
        },
      );

      testWidgets('when you click + by Roles and give the name planner, '
          'then a role planner, on Claude, is written in kestrel and shows.', (
        tester,
      ) async {
        await show(tester);
        await openRolesAndTeams(tester);

        await tester.tap(iconButtonSaying('New role'));
        await tester.pump();
        await tester.enterText(
          inRolesView(find.byType(EditableText)).first,
          'planner',
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await settle(tester);

        final (file, project) = backend.rolesSaved.single;
        expect(
          (
            name: file.role.name,
            agent: file.role.agent,
            place: file.role.place,
            project: project,
            heading: inRolesView(find.text('planner')).evaluate().length,
          ),
          (
            name: 'planner',
            agent: AgentKind.claude,
            place: TemplatePlace.project,
            project: Projects.kestrel.id,
            heading: 2,
          ),
        );
      });

      testWidgets(
        'when you click Duplicate and keep the name it offers, '
        "then reviewer-copy is written in kestrel with reviewer's instructions.",
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);

          await tester.tap(inRolesView(buttonSaying('Duplicate')));
          await tester.pump();
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await settle(tester);

          final (file, _) = backend.rolesSaved.single;
          expect(
            (
              name: file.role.name,
              model: file.role.model,
              place: file.role.place,
              body: file.body,
            ),
            (
              name: 'reviewer-copy',
              model: 'astra',
              place: TemplatePlace.project,
              body: TemplatesPage.reviewerBody,
            ),
          );
        },
      );

      testWidgets(
        'when you write in its instructions and at once click Duplicate and keep the name it offers, '
        'then reviewer-copy is written with what you wrote.',
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);

          await tester.enterText(instructions, '# Reviewer\n\nBe brief.');
          await tester.tap(inRolesView(buttonSaying('Duplicate')));
          await settle(tester);
          await tester.tap(inRolesView(find.byType(NameField)));
          await tester.pump();
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await settle(tester);

          final (file, _) = backend.rolesSaved.last;
          expect(
            (name: file.role.name, body: file.body),
            (name: 'reviewer-copy', body: '# Reviewer\n\nBe brief.'),
          );
        },
      );

      testWidgets(
        'when you write in its instructions, pick high while their save is held, and the save then lands, '
        "then kestrel's reviewer's file holds what you wrote, at high.",
        (tester) async {
          final held = Completer<void>();
          await show(tester);
          await openRolesAndTeams(tester);

          backend.roleSavesWait.add(held.future);
          await tester.enterText(instructions, '# Reviewer\n\nBe brief.');
          await tester.pump(RolesView.saveAfter);
          await tester.tap(inRolesView(find.text('Codex · astra · xhigh')));
          await settle(tester);
          await tester.tap(find.text('high'));
          await settle(tester);
          held.complete();
          await settle(tester);
          final file = await backend.roleFile(
            'reviewer',
            TemplatePlace.project,
            project: Projects.kestrel.id,
          );

          expect(
            (body: file.body, effort: file.role.effort),
            (body: '# Reviewer\n\nBe brief.', effort: 'high'),
          );
        },
      );

      testWidgets(
        "when you pick navigator, write in its instructions and at once move it to kestrel by its place's chip, its save landing after, "
        "then kestrel's navigator holds what you wrote, and none is left everywhere.",
        (tester) async {
          final held = Completer<void>();
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.tap(listRowSaying('navigator'));
          await settle(tester);

          backend.roleSavesWait.add(held.future);
          await tester.enterText(instructions, 'Walk the code first.');
          await chooseInChip(tester, 'Everywhere', 'kestrel');
          held.complete();
          await settle(tester);
          final file = await backend.roleFile(
            'navigator',
            TemplatePlace.project,
            project: Projects.kestrel.id,
          );

          expect(
            (
              body: file.body,
              everywhere: backend.roleFiles
                  .where((role) => role.name == 'navigator')
                  .length,
            ),
            (body: 'Walk the code first.', everywhere: 0),
          );
        },
      );

      testWidgets(
        "when you pick navigator and move it to kestrel by its place's chip, "
        "then its row glides up to kestrel's group, partway there half a short motion in.",
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.tap(listRowSaying('navigator'));
          await settle(tester);
          final start = tester.getRect(listRowSaying('navigator')).top;
          await tester.tap(chipSaying('Everywhere'));
          await settle(tester);

          await tester.tap(itemSaying('kestrel'));
          await tester.pump();
          await tester.pump(midMotion);
          final middle = tester.getRect(listRowSaying('navigator')).top;
          await settle(tester);
          final end = tester.getRect(listRowSaying('navigator')).top;

          expect(
            (rising: middle < start, partway: middle > end),
            (rising: true, partway: true),
          );
        },
      );

      testWidgets(
        "when you pick navigator, move it to kestrel by its place's chip and motion.md's limit passes, "
        "then its row stands in kestrel's group, where it rests.",
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.tap(listRowSaying('navigator'));
          await settle(tester);
          await tester.tap(chipSaying('Everywhere'));
          await settle(tester);

          await tester.tap(itemSaying('kestrel'));
          await tester.pump();
          await tester.pump(motionLimit);
          await tester.pump();
          final atLimit = tester.getRect(listRowSaying('navigator')).top;
          await settle(tester);
          final resting = tester.getRect(listRowSaying('navigator')).top;

          expect(atLimit, resting);
        },
      );

      testWidgets(
        'when you pick navigator after reviewer and half a short motion passes, '
        "then reviewer's pane is fading out as navigator's fades in.",
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);

          await tester.tap(listRowSaying('navigator'));
          await tester.pump();
          await tester.pump(midMotion);
          final going = opacityOf(
            tester,
            inRolesView(find.text('Codex · astra · xhigh')),
          );
          final coming = opacityOf(
            tester,
            inRolesView(find.text('Codex · terra · high')),
          );

          expect(
            (going: going > 0 && going < 1, coming: coming > 0 && coming < 1),
            (going: true, coming: true),
          );
        },
      );

      testWidgets(
        "when you pick navigator after reviewer and motion.md's limit passes, "
        "then navigator's pane alone shows, whole.",
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);

          await tester.tap(listRowSaying('navigator'));
          await tester.pump();
          await tester.pump(motionLimit);
          await tester.pump();

          expect(
            (
              going: inRolesView(
                find.text('Codex · astra · xhigh'),
              ).evaluate().length,
              coming: opacityOf(
                tester,
                inRolesView(find.text('Codex · terra · high')),
              ),
            ),
            (going: 0, coming: 1.0),
          );
        },
      );

      testWidgets(
        'when you pick Build team, leave server-reviewer out and half a short motion passes, '
        "then server-reviewer's row is folding where it stood, part of its height left, and navigator's row stands once.",
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.tap(listRowSaying('Build team'));
          await settle(tester);
          final whole = tester.getSize(teamRowOf('server-reviewer')).height;

          await tester.tap(iconButtonSaying('Leave server-reviewer out'));
          await tester.pump();
          await tester.pump(midMotion);
          final folding = uncutOf(tester, teamRowOf('server-reviewer')).height;
          final navigators = teamRowOf('navigator').evaluate().length;

          expect(
            (folding: folding > 0 && folding < whole, navigators: navigators),
            (folding: true, navigators: 1),
          );
        },
      );

      testWidgets(
        "when you give a new role planner by + by Roles and then click Chats' + and the roles on its card, "
        "then they offer kestrel's planner and reviewer before yours kestrel's don't replace, the team templates and Empty under them.",
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.tap(iconButtonSaying('New role'));
          await tester.pump();
          await tester.enterText(
            inRolesView(find.byType(EditableText)).first,
            'planner',
          );
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await settle(tester);

          await chooseNewChat(tester);
          await settle(tester);
          await openRoles(tester);

          expect(menuItemsOf(tester), [
            'No role',
            'Planner',
            'Reviewer',
            'Coordinator',
            'Implementer',
            'Navigator',
            'Build team',
            'Small team',
            'Empty',
            'Roles and teams…',
          ]);
        },
      );

      testWidgets(
        "when you write in its instructions and click Chats' + before a second passes, "
        "then kestrel's reviewer's file holds what you wrote.",
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);

          await tester.enterText(instructions, '# Reviewer\n\nBe brief.');
          await chooseNewChat(tester);
          await settle(tester);
          final file = await backend.roleFile(
            'reviewer',
            TemplatePlace.project,
            project: Projects.kestrel.id,
          );

          expect(file.body, '# Reviewer\n\nBe brief.');
        },
      );

      testWidgets(
        "when you write in its instructions, open Design pages and open Roles and teams from a new chat's Role again with that save held, and let it land, "
        "then kestrel's reviewer shows picked, holding what you wrote.",
        (tester) async {
          final save = Completer<void>();
          await show(tester);
          await openRolesAndTeams(tester);

          backend.roleSavesWait.add(save.future);
          await tester.enterText(instructions, '# Reviewer\n\nBe brief.');
          await showChat(tester, ChatState.designPages.id);
          await settle(tester);
          await openRolesAndTeams(tester);
          save.complete();
          await settle(tester);

          expect(
            tester.widget<TextField>(instructions).controller?.text,
            '# Reviewer\n\nBe brief.',
          );
        },
      );

      testWidgets(
        'when you pick Build team, leave server-reviewer and navigator out with their saves held, let the first land, leave app-reviewer out and let every save land, '
        "then kestrel's Build team is written without the three.",
        (tester) async {
          final first = Completer<void>();
          final second = Completer<void>();
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.tap(listRowSaying('Build team'));
          await settle(tester);

          backend.teamSavesWait.addAll([first.future, second.future]);
          await tester.tap(iconButtonSaying('Leave server-reviewer out'));
          await settle(tester);
          await tester.tap(iconButtonSaying('Leave navigator out'));
          await settle(tester);
          first.complete();
          await settle(tester);
          await tester.tap(iconButtonSaying('Leave app-reviewer out'));
          await settle(tester);
          second.complete();
          await settle(tester);
          final saved = (await backend.teams(
            project: Projects.kestrel.id,
          )).firstWhere((team) => team.name == 'build-team');

          expect(
            [for (final member in saved.members) member.name].join(' '),
            'app-implementer server-implementer light-implementer',
          );
        },
      );

      testWidgets(
        "when you pick Build team, leave server-reviewer and navigator out with their saves held and let both land, the first one's reading of the teams coming after the second's, "
        "then navigator's row stays out.",
        (tester) async {
          final first = Completer<void>();
          final second = Completer<void>();
          final older = Completer<void>();
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.tap(listRowSaying('Build team'));
          await settle(tester);

          backend.teamSavesWait.addAll([first.future, second.future]);
          await tester.tap(iconButtonSaying('Leave server-reviewer out'));
          await settle(tester);
          await tester.tap(iconButtonSaying('Leave navigator out'));
          await settle(tester);
          backend.teamListsWait.add(older.future);
          first.complete();
          await settle(tester);
          second.complete();
          await settle(tester);
          older.complete();
          await settle(tester);

          expect(teamRowOf('navigator'), findsNothing);
        },
      );

      testWidgets(
        "when you pick Build team, leave server-reviewer and navigator out with their saves held, let both land, the first one's reading of the teams coming after the second's, and leave app-reviewer out, "
        "then kestrel's Build team is written without the three.",
        (tester) async {
          final first = Completer<void>();
          final second = Completer<void>();
          final older = Completer<void>();
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.tap(listRowSaying('Build team'));
          await settle(tester);

          backend.teamSavesWait.addAll([first.future, second.future]);
          await tester.tap(iconButtonSaying('Leave server-reviewer out'));
          await settle(tester);
          await tester.tap(iconButtonSaying('Leave navigator out'));
          await settle(tester);
          backend.teamListsWait.add(older.future);
          first.complete();
          await settle(tester);
          second.complete();
          await settle(tester);
          older.complete();
          await settle(tester);
          await tester.tap(iconButtonSaying('Leave app-reviewer out'));
          await settle(tester);
          final saved = (await backend.teams(
            project: Projects.kestrel.id,
          )).firstWhere((team) => team.name == 'build-team');

          expect(
            [for (final member in saved.members) member.name].join(' '),
            'app-implementer server-implementer light-implementer',
          );
        },
      );

      testWidgets(
        "when you pick navigator and kestrel's reviewer again, its first reading of its file held, write in its instructions and let them save, let that reading come and pick high, "
        "then kestrel's reviewer's file holds what you wrote, at high.",
        (tester) async {
          final older = Completer<void>();
          await show(tester);
          backend.roleFilesWait.add(older.future);
          await openRolesAndTeams(tester);

          await tester.tap(listRowSaying('navigator'));
          await settle(tester);
          await tester.tap(listRowSaying('reviewer').first);
          await settle(tester);
          await tester.enterText(instructions, '# Reviewer\n\nBe brief.');
          await tester.pump(RolesView.saveAfter);
          await settle(tester);
          older.complete();
          await settle(tester);
          await tester.tap(inRolesView(find.text('Codex · astra · xhigh')));
          await settle(tester);
          await tester.tap(find.text('high'));
          await settle(tester);
          final file = await backend.roleFile(
            'reviewer',
            TemplatePlace.project,
            project: Projects.kestrel.id,
          );

          expect(
            (body: file.body, effort: file.role.effort),
            (body: '# Reviewer\n\nBe brief.', effort: 'high'),
          );
        },
      );

      testWidgets(
        "when you write in its instructions, pick navigator and kestrel's reviewer again with their save held, and let it land, "
        'then its instructions hold what you wrote.',
        (tester) async {
          final held = Completer<void>();
          await show(tester);
          await openRolesAndTeams(tester);

          backend.roleSavesWait.add(held.future);
          await tester.enterText(instructions, '# Reviewer\n\nBe brief.');
          await tester.tap(listRowSaying('navigator'));
          await settle(tester);
          await tester.tap(listRowSaying('reviewer').first);
          await settle(tester);
          held.complete();
          await settle(tester);

          expect(
            tester.widget<TextField>(instructions).controller?.text,
            '# Reviewer\n\nBe brief.',
          );
        },
      );

      testWidgets(
        "when you pick Build team, leave navigator out with its save held, open a new chat's Role, let the save land and pick Build team there, "
        "then New team's rows from Build team hold app-reviewer and leave navigator out.",
        (tester) async {
          final held = Completer<void>();
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.tap(listRowSaying('Build team'));
          await settle(tester);

          backend.teamSavesWait.add(held.future);
          await tester.tap(iconButtonSaying('Leave navigator out'));
          await settle(tester);
          await openNewChatsRole(tester);
          held.complete();
          await settle(tester);
          await pickInRole(tester, 'Build team');

          expect(
            (
              appReviewer: inTeamSheet(
                teamRowOf('app-reviewer'),
              ).evaluate().length,
              navigator: inTeamSheet(teamRowOf('navigator')).evaluate().length,
            ),
            (appReviewer: 1, navigator: 0),
          );
        },
      );

      testWidgets(
        "when you give a new role planner by + by Roles with its save held, click Chats' +, let the save land and open the roles on its card, "
        "then they offer kestrel's planner and reviewer before yours kestrel's don't replace, the team templates and Empty under them.",
        (tester) async {
          final held = Completer<void>();
          await show(tester);
          await openRolesAndTeams(tester);

          backend.roleSavesWait.add(held.future);
          await tester.tap(iconButtonSaying('New role'));
          await tester.pump();
          await tester.enterText(
            inRolesView(find.byType(EditableText)).first,
            'planner',
          );
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await settle(tester);
          await chooseNewChat(tester);
          await settle(tester);
          held.complete();
          await settle(tester);
          await openRoles(tester);

          expect(menuItemsOf(tester), [
            'No role',
            'Planner',
            'Reviewer',
            'Coordinator',
            'Implementer',
            'Navigator',
            'Build team',
            'Small team',
            'Empty',
            'Roles and teams…',
          ]);
        },
      );

      testWidgets(
        "when you move kestrel's reviewer to Everywhere by its place's chip, where yours stands, its refusal coming a moment later, "
        'then the refusal is reported and the list still holds both reviewers.',
        (tester) async {
          final refusal = Completer<void>();
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.tap(chipSaying('kestrel'));
          await settle(tester);

          backend.movesWait.add(refusal.future);
          final errors = <Object>[];
          final report = FlutterError.onError;
          FlutterError.onError = (details) => errors.add(details.exception);
          try {
            await tester.tap(itemSaying('Everywhere'));
            await tester.pump();
            await tester.pump(midMotion);
            refusal.complete();
            await settle(tester);
          } finally {
            FlutterError.onError = report;
          }

          expect(
            (
              refused: errors.whereType<Refused>().length,
              errors: errors.length,
              reviewers: listRowSaying('reviewer').evaluate().length,
            ),
            (refused: 1, errors: 1, reviewers: 2),
          );
        },
      );

      testWidgets("when you pick Build team and leave server-reviewer out, "
          "then kestrel's Build team is written without it.", (tester) async {
        await show(tester);
        await openRolesAndTeams(tester);
        await tester.tap(inRolesView(find.text('Build team')));
        await settle(tester);

        await tester.tap(iconButtonSaying('Leave server-reviewer out'));
        await settle(tester);

        final (team, _) = backend.teamsSaved.single;
        expect(
          [for (final member in team.members) member.name].join(' '),
          'app-implementer server-implementer app-reviewer '
          'light-implementer navigator',
        );
      });

      testWidgets('when you pick Build team, '
          'then its agents show as New team draws them.', (tester) async {
        await show(tester);
        await openRolesAndTeams(tester);

        await tester.tap(inRolesView(find.text('Build team')));
        await settle(tester);

        expect(teamRowsOf(tester), [
          'coordinator · coordinator · Claude · Opus · max',
          'app-implementer · implementer · Claude · Opus · max',
          'server-implementer · implementer · Claude · Opus · xhigh',
          'app-reviewer · reviewer · Codex · astra · xhigh',
          'server-reviewer · reviewer · Codex · astra · xhigh',
          'light-implementer · implementer · Claude · Opus · high',
          'navigator · navigator · Codex · terra · high',
        ]);
      });

      testWidgets(
        "when you open Roles and teams from a new chat's Role and then Retry fix in the rail, "
        'then Roles and teams leaves, and Retry fix shows.',
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);

          await tester.tap(railRowOf('Retry fix'));
          await settle(tester);

          expect(
            (roles: rolesView.evaluate().length, chat: openChatOf(tester)),
            (roles: 0, chat: ChatState.retryFix.id),
          );
        },
      );
    },
  );

  group(
    "Given Design pages open in kestrel, with page 17's roles and team templates, and Basalt upkeep's own reviewer,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TemplatesPage.backend(
          basaltRoles: [basaltReviewer],
          bodies: {basaltReviewer.path!: basaltReviewerBody},
        ),
      );

      Future<void> show(WidgetTester tester) =>
          showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      testWidgets(
        "when you open Roles and teams from a new chat's Role, open Triage and open it there again, both projects' team templates held, and let kestrel's come after Basalt upkeep's, "
        "then its list holds no Build team, kestrel's own.",
        (tester) async {
          final kestrels = Completer<void>();
          final basalts = Completer<void>();
          await show(tester);
          backend.teamListsWait.addAll([kestrels.future, basalts.future]);

          await openRolesAndTeams(tester);
          await showChat(tester, ChatState.triage.id);
          await openRolesAndTeams(tester);
          basalts.complete();
          await settle(tester);
          kestrels.complete();
          await settle(tester);

          expect(listRowSaying('Build team'), findsNothing);
        },
      );

      testWidgets(
        "when you open Roles and teams from a new chat's Role, open Triage and open it there again, both reviewers' files held, and let kestrel's come before Basalt upkeep's, "
        "then its instructions hold Basalt upkeep's reviewer's.",
        (tester) async {
          final kestrels = Completer<void>();
          final basalts = Completer<void>();
          await show(tester);
          backend.roleFilesWait.addAll([kestrels.future, basalts.future]);

          await openRolesAndTeams(tester);
          await showChat(tester, ChatState.triage.id);
          await openRolesAndTeams(tester);
          kestrels.complete();
          await settle(tester);
          basalts.complete();
          await settle(tester);

          expect(
            tester.widget<TextField>(instructions).controller?.text,
            basaltReviewerBody,
          );
        },
      );

      testWidgets(
        "when you open Roles and teams from a new chat's Role, open Triage and open it there again, both reviewers' files held, let kestrel's come before Basalt upkeep's, and add a line at the end of its instructions, "
        "then Basalt upkeep's reviewer's file holds its own with that line.",
        (tester) async {
          final kestrels = Completer<void>();
          final basalts = Completer<void>();
          await show(tester);
          backend.roleFilesWait.addAll([kestrels.future, basalts.future]);

          await openRolesAndTeams(tester);
          await showChat(tester, ChatState.triage.id);
          await openRolesAndTeams(tester);
          kestrels.complete();
          await settle(tester);
          basalts.complete();
          await settle(tester);
          final shown = tester.widget<TextField>(instructions).controller!.text;
          await tester.enterText(instructions, '$shown\n\nBe brief.');
          await tester.pump(RolesView.saveAfter);
          await settle(tester);
          final file = await backend.roleFile(
            'reviewer',
            TemplatePlace.project,
            project: Projects.basalt.id,
          );

          expect(file.body, '$basaltReviewerBody\n\nBe brief.');
        },
      );
    },
  );

  group(
    "Given Design pages open in kestrel, with page 17's roles and team templates and kestrel's twelve helpers, in a window 480 high,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend(kestrelRoles: twelveHelpers));

      Future<void> show(WidgetTester tester) => showAgentsPage(
        tester,
        backend,
        chat: ChatState.designPages.id,
        window: shortWindow,
      );

      testWidgets(
        "when you open Roles and teams from a new chat's Role and a notch of the wheel scrolls its list 100 down, "
        'then midway the list has glided part of the way.',
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);

          await turnWheel(tester, tester.getCenter(templateList), 100);
          await tester.pump(midMotion);

          expect(scrolledIn(tester, templateList), inExclusiveRange(0, 100));
        },
      );

      testWidgets(
        "when you open Roles and teams from a new chat's Role and a notch of the wheel scrolls its list 100 down, "
        'then within the limit the list rests 100 down.',
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);

          await turnWheel(tester, tester.getCenter(templateList), 100);
          await tester.pump(motionLimit);

          expect(scrolledIn(tester, templateList), 100);
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion, and Design pages open in kestrel with page 17's roles and team templates and kestrel's twelve helpers, in a window 480 high, "
    "when you open Roles and teams from a new chat's Role and a notch of the wheel scrolls its list 100 down, "
    'then at the next frame the list rests 100 down.',
    (tester) async {
      setReducedMotion(tester);
      await showAgentsPage(
        tester,
        TemplatesPage.backend(kestrelRoles: twelveHelpers),
        chat: ChatState.designPages.id,
        window: shortWindow,
      );
      await openRolesAndTeams(tester);

      await turnWheel(tester, tester.getCenter(templateList), 100);

      expect(scrolledIn(tester, templateList), 100);
    },
  );

  group(
    "Given Design pages open in kestrel, with page 17's roles and team templates and kestrel's Crew of twelve, in a window 480 high,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TemplatesPage.backend(kestrelTeams: [crewOfTwelve]),
      );

      Future<void> show(WidgetTester tester) => showAgentsPage(
        tester,
        backend,
        chat: ChatState.designPages.id,
        window: shortWindow,
      );

      // Crew's rows in its pane.
      final crewRows = inRolesView(find.byType(TeamRows));

      testWidgets(
        'when you pick Crew in Roles and teams and a notch of the wheel scrolls its rows 100 down, '
        'then midway the rows have glided part of the way.',
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.tap(listRowSaying('Crew'));
          await settle(tester);

          await turnWheel(
            tester,
            tester.getCenter(scrollHolding(crewRows)),
            100,
          );
          await tester.pump(midMotion);

          expect(scrolledAt(tester, crewRows), inExclusiveRange(0, 100));
        },
      );

      testWidgets(
        'when you pick Crew in Roles and teams and a notch of the wheel scrolls its rows 100 down, '
        'then within the limit the rows rest 100 down.',
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.tap(listRowSaying('Crew'));
          await settle(tester);

          await turnWheel(
            tester,
            tester.getCenter(scrollHolding(crewRows)),
            100,
          );
          await tester.pump(motionLimit);

          expect(scrolledAt(tester, crewRows), 100);
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion, and Design pages open in kestrel with page 17's roles and team templates and kestrel's Crew of twelve, in a window 480 high, "
    'when you pick Crew in Roles and teams and a notch of the wheel scrolls its rows 100 down, '
    'then at the next frame the rows rest 100 down.',
    (tester) async {
      setReducedMotion(tester);
      await showAgentsPage(
        tester,
        TemplatesPage.backend(kestrelTeams: [crewOfTwelve]),
        chat: ChatState.designPages.id,
        window: shortWindow,
      );
      await openRolesAndTeams(tester);
      await tester.tap(listRowSaying('Crew'));
      await settle(tester);
      final crewRows = inRolesView(find.byType(TeamRows));

      await turnWheel(tester, tester.getCenter(scrollHolding(crewRows)), 100);

      expect(scrolledAt(tester, crewRows), 100);
    },
  );

  group(
    "Given reduced motion, and Design pages open in kestrel with page 17's roles and team templates,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend());

      Future<void> show(WidgetTester tester) async {
        setReducedMotion(tester);
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
      }

      testWidgets('when you pick navigator after reviewer, '
          "then the next frame shows navigator's pane alone, whole.", (
        tester,
      ) async {
        await show(tester);
        await openRolesAndTeams(tester);

        await tester.tap(listRowSaying('navigator'));
        await tester.pump();

        expect(
          (
            going: inRolesView(
              find.text('Codex · astra · xhigh'),
            ).evaluate().length,
            coming: opacityOf(
              tester,
              inRolesView(find.text('Codex · terra · high')),
            ),
          ),
          (going: 0, coming: 1.0),
        );
      });

      testWidgets(
        "when you pick navigator and move it to kestrel by its place's chip, "
        "then the next frame shows its row in kestrel's group, where it rests.",
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);
          await tester.tap(listRowSaying('navigator'));
          await settle(tester);
          await tester.tap(chipSaying('Everywhere'));
          await settle(tester);

          await tester.tap(itemSaying('kestrel'));
          await tester.pump();
          final next = tester.getRect(listRowSaying('navigator')).top;
          await settle(tester);
          final resting = tester.getRect(listRowSaying('navigator')).top;

          expect(next, resting);
        },
      );
    },
  );

  group(
    "Given Design pages open in kestrel, with page 17's roles and team templates, Claude listing Opus 4.8 at low, medium and high and Haiku 4.5 at none beyond its tabs,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = TemplatesPage.backend()
              ..models = const [claudeBeyondItsTabs],
      );

      testWidgets(
        "when you pick Build team, click app-implementer's Claude · Opus · max, search its models for 4.8 and pick Opus 4.8, "
        "then kestrel's Build team is written with app-implementer on Opus 4.8 at high, the highest it takes below max.",
        (tester) async {
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openRolesAndTeams(tester);
          await tester.tap(listRowSaying('Build team'));
          await settle(tester);

          await tester.tap(
            inTeamRow('app-implementer', chipSaying('Claude · Opus · max')),
          );
          await settle(tester);
          await searchModels(tester);
          await tester.enterText(modelSearch, '4.8');
          await settle(tester);
          await pickFound(tester, 'Opus 4.8');
          await settle(tester);

          final (team, _) = backend.teamsSaved.last;
          final member = team.members.singleWhere(
            (member) => member.name == 'app-implementer',
          );
          expect((member.model, member.effort), ('Opus 4.8', 'high'));
        },
      );

      testWidgets(
        "when you pick Build team in a window 640 tall, click light-implementer's Claude · Opus · high, whose card's search stands lower in it than its models are tall, and ⋯, "
        'then its models drop under the search, as on the desktop they always do.',
        (tester) async {
          await showAgentsPage(
            tester,
            backend,
            chat: ChatState.designPages.id,
            window: const Size(1280, 640),
          );
          await openRolesAndTeams(tester);
          await tester.tap(listRowSaying('Build team'));
          await settle(tester);

          await tester.tap(
            inTeamRow('light-implementer', chipSaying('Claude · Opus · high')),
          );
          await settle(tester);
          await searchModels(tester);

          expect(
            tester.getRect(modelMenu).top >= tester.getRect(modelSearch).bottom,
            isTrue,
          );
        },
      );

      testWidgets(
        "when you pick Build team, click app-implementer's Claude · Opus · max and pick Haiku 4.5 from ⋯, "
        "then app-implementer's chip reads Claude · Haiku 4.5, with no effort.",
        (tester) async {
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openRolesAndTeams(tester);
          await tester.tap(listRowSaying('Build team'));
          await settle(tester);

          await tester.tap(
            inTeamRow('app-implementer', chipSaying('Claude · Opus · max')),
          );
          await settle(tester);
          await searchModels(tester);
          await pickFound(tester, 'Haiku 4.5');
          await settle(tester);

          expect(
            inTeamRow(
              'app-implementer',
              chipSaying('Claude · Haiku 4.5'),
            ).evaluate().length,
            1,
          );
        },
      );

      testWidgets(
        'when you pick implementer, click its Claude · Opus · high and pick Haiku 4.5 from ⋯, '
        "then your implementer's file runs it on Haiku 4.5, its effort unwritten.",
        (tester) async {
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openRolesAndTeams(tester);
          await tester.tap(listRowSaying('implementer'));
          await settle(tester);

          await tester.tap(inRolesView(find.text('Claude · Opus · high')));
          await settle(tester);
          await searchModels(tester);
          await pickFound(tester, 'Haiku 4.5');
          await settle(tester);

          final (file, _) = backend.rolesSaved.last;
          expect(
            (
              name: file.role.name,
              model: file.role.model,
              effort: file.role.effort,
            ),
            (name: 'implementer', model: 'Haiku 4.5', effort: null),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open in kestrel, with page 17's roles and team templates, Claude listing Opus 4.8 and Haiku 4.5 beyond its tabs, its own Opus · high, and your implementer on Haiku 4.5 picked from its card, its effort unwritten, "
    'when its card is opened again and Opus picked, '
    "then your implementer's file runs it on Opus at low, the lowest it takes, as Haiku 4.5 took none.",
    (tester) async {
      final backend = TemplatesPage.backend()
        ..models = [
          AgentModels(
            agent: claudeBeyondItsTabs.agent,
            models: claudeBeyondItsTabs.models,
            efforts: claudeBeyondItsTabs.efforts,
            listed: claudeBeyondItsTabs.listed,
            own: const RunsOn('Opus', 'high'),
          ),
        ];
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
      await openRolesAndTeams(tester);
      await tester.tap(listRowSaying('implementer'));
      await settle(tester);
      await tester.tap(inRolesView(find.text('Claude · Opus · high')));
      await settle(tester);
      await searchModels(tester);
      await pickFound(tester, 'Haiku 4.5');
      await settle(tester);
      // Its card closes, from its line.
      await tester.tap(inRolesView(find.text('Claude · Haiku 4.5')));
      await settle(tester);

      await tester.tap(inRolesView(find.text('Claude · Haiku 4.5')));
      await settle(tester);
      await tester.tap(tabOf('Opus'));
      await settle(tester);

      final (file, _) = backend.rolesSaved.last;
      expect((file.role.model, file.role.effort), ('Opus', 'low'));
    },
  );

  testWidgets(
    "Given Design pages open in kestrel, with page 17's roles and kestrel's Pair team, its builder an implementer on Haiku 4.5, at the high your implementer's file names, Claude listing Opus 4.8 and Haiku 4.5 beyond its tabs, "
    "when you pick Pair, click builder's Claude · Haiku 4.5 and pick Opus, "
    'then kestrel\'s Pair is written with builder on Opus at low, its lowest, as Haiku 4.5 takes none.',
    (tester) async {
      final backend = TemplatesPage.backend(
        kestrelTeams: [
          TeamTemplate(
            name: 'pair',
            coordinator: const TeamAgent(role: 'coordinator'),
            members: const [
              TeamAgent(
                name: 'builder',
                role: 'implementer',
                model: 'Haiku 4.5',
              ),
            ],
            place: TemplatePlace.project,
            path: '${Projects.kestrel.folder}/.agents/teams/pair.md',
          ),
        ],
      )..models = const [claudeBeyondItsTabs];
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
      await openRolesAndTeams(tester);
      await tester.tap(listRowSaying('Pair'));
      await settle(tester);

      await tester.tap(inTeamRow('builder', chipSaying('Claude · Haiku 4.5')));
      await settle(tester);
      await tester.tap(tabOf('Opus'));
      await settle(tester);

      final (team, _) = backend.teamsSaved.last;
      final builder = team.members.singleWhere(
        (member) => member.name == 'builder',
      );
      expect((builder.model, builder.effort), ('Opus', 'low'));
    },
  );

  testWidgets(
    "Given Design pages open in kestrel, with page 17's roles and team templates, Claude listing Opus 4.8 and Haiku 4.5 beyond its tabs, its own not known yet, and your implementer on Haiku 4.5 picked from its card, its effort unwritten, "
    'when its card is opened again and Opus picked, '
    "then your implementer's file runs it on Opus at low, the lowest it takes, as Haiku 4.5 took none.",
    (tester) async {
      final backend = TemplatesPage.backend()
        ..models = const [claudeBeyondItsTabs];
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
      await openRolesAndTeams(tester);
      await tester.tap(listRowSaying('implementer'));
      await settle(tester);
      await tester.tap(inRolesView(find.text('Claude · Opus · high')));
      await settle(tester);
      await searchModels(tester);
      await pickFound(tester, 'Haiku 4.5');
      await settle(tester);
      // Its card closes, from its line.
      await tester.tap(inRolesView(find.text('Claude · Haiku 4.5')));
      await settle(tester);

      await tester.tap(inRolesView(find.text('Claude · Haiku 4.5')));
      await settle(tester);
      await tester.tap(tabOf('Opus'));
      await settle(tester);

      final (file, _) = backend.rolesSaved.last;
      expect((file.role.model, file.role.effort), ('Opus', 'low'));
    },
  );

  testWidgets(
    "Given Design pages open in kestrel, with page 17's roles and team templates, and Codex's lists naming astra gpt-6.3-astra by its id, "
    "when you pick Build team and astra in its navigator's card, on Codex · terra · high, "
    "then kestrel's Build team is written with navigator on astra, by its name, as a file keeps it (A350).",
    (tester) async {
      final backend = TemplatesPage.backend()
        ..models = const [codexAstraPromoted];
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
      await openRolesAndTeams(tester);
      await tester.tap(listRowSaying('Build team'));
      await settle(tester);

      await tester.tap(
        inTeamRow('navigator', chipSaying('Codex · terra · high')),
      );
      await settle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(RunsOnCard).last,
          matching: find.text('astra'),
        ),
      );
      await settle(tester);

      final (team, _) = backend.teamsSaved.last;
      final navigator = team.members.singleWhere(
        (member) => member.name == 'navigator',
      );
      expect(navigator.model, 'astra');
    },
  );
}
