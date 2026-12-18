import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/phone/roles_screen.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart'
    show NewChatCard, RunsOnCard;
import 'package:ruddr_flutter/src/shell/chat_name.dart' show NameField;
import 'package:ruddr_flutter/src/shell/roles_view.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../shell/agent_card_test.dart'
    show
        agentValue,
        openCard,
        openRoles,
        roleMenu,
        roleValueOf,
        rolesOf,
        rowsOf,
        tabOf;
import '../shell/agent_card_models_test.dart' show codexAstraPromoted;
import '../shell/team_from_role_test.dart' show moveNewChat;
import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/templates.dart';

// Roles and teams on the phone (A248; design page 68, Roles and teams;
// agents.md, *On the phone*): Roles and teams… in a new chat's Role opens
// it as a screen of its own over the new chat, the desktop's two lists
// with Find; a role or a team opens on its own screen over them, a role's
// instructions full screen over that; Back goes up one level, to the new
// chat, its Role as it was.

/// Roles and teams' screens on the phone: its lists, what they picked, and
/// a role's instructions full screen.
final rolesScreen = find.byType(RolesScreen);
final templateScreen = find.byType(TemplateScreen);
final instructionsScreen = find.byType(RoleInstructionsScreen);

/// Finds what [finder] finds on [screen].
Finder on(Finder screen, Finder finder) =>
    find.descendant(of: screen, matching: finder);

/// Opens Home on the phone with [backend], then a new chat from Chats' +,
/// which opens in pebble_sync, moved to [project] by its project chip
/// unless that's pebble_sync, then the Role of its card, standing in its
/// chat area (A262), letting each come.
Future<void> openNewChatsRoleIn(
  WidgetTester tester,
  FakeBackend backend, {
  required String project,
}) async {
  await showAgentsPageOnPhone(tester, backend);
  await chooseNewChat(tester);
  await settle(tester);
  if (project != Projects.pebbleSync.name) {
    await moveNewChat(tester, from: Projects.pebbleSync.name, project: project);
  }
  await openRoles(tester);
}

/// What Roles and teams' lists say on the phone, in order: Roles' and
/// Teams' headings, their groups' labels, and each row's name and what it
/// runs on or how many agents, a name struck through between ~.
String listedOf(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    on(on(rolesScreen, find.byType(TemplateList)), find.byType(Text)),
  ))
    text.style?.decoration == TextDecoration.lineThrough
        ? '~${text.data}~'
        : text.data,
].join(' · ');

/// Taps Back in [screen]'s app bar, letting what it takes off go.
Future<void> back(WidgetTester tester, Finder screen) async {
  await tester.tap(on(screen, iconButtonSaying('Back')));
  await settle(tester);
}

/// Your reviewer's file, everywhere.
const yourReviewer = '${TemplatesPage.yourRoles}/reviewer.md';

/// The server unable to reach hc, as a read or a write it refuses.
const _hcAway = Refused('hc is unavailable', passes: true);

/// Does [action], the next role's write it asks refused as hc is
/// unavailable, and lets what that brings end; what was reported.
Future<List<Object>> withAWriteRefused(
  WidgetTester tester,
  FakeBackend backend,
  Future<void> Function() action,
) {
  final writing = Completer<void>();
  backend.roleSavesWait.add(writing.future);
  return reportedBy(() async {
    await action();
    await tester.pump();
    if (!backend.roleSavesWait.remove(writing.future)) {
      writing.completeError(_hcAway);
    }
    await settle(tester);
  });
}

void main() {
  testWidgets(
    "Given the phone at Home, with page 17's roles and team templates, and a new chat from Chats' + moved to kestrel, its card's Role open, "
    'when Roles and teams… is picked in it, '
    "then its screen lists Roles then Teams, each kestrel's then yours, each row what it runs on or how many agents it starts, yours' reviewer, which kestrel's replaces, struck through (plus/p1 B, doors/p2 A).",
    (tester) async {
      await openNewChatsRoleIn(
        tester,
        TemplatesPage.backend(),
        project: Projects.kestrel.name,
      );

      await pickInRole(tester, 'Roles and teams…');

      expect(
        listedOf(tester),
        'ROLES · kestrel · reviewer · astra · xhigh · '
        'Everywhere · coordinator · Opus · max · implementer · Opus · high · '
        'navigator · terra · high · ~reviewer~ · replaced in kestrel · '
        'TEAMS · kestrel · Build team · 7 · Everywhere · Small team · 3',
      );
    },
  );

  testWidgets(
    "Given the phone at Home, with page 17's roles and team templates, and kestrel's app-reviewer open, in kestrel's reviewer, "
    "when its card's Role is opened, "
    'then it lists the roles alone, with no Roles and teams…, which a new chat offers.',
    (tester) async {
      await showAgentsPageOnPhone(
        tester,
        TemplatesPage.backend(),
        chat: TemplatesPage.appReviewer.id,
      );

      await openCard(tester);
      await openRoles(tester);

      expect(
        rolesOf(tester),
        'No role, Reviewer ✓, Coordinator, Implementer, Navigator',
      );
    },
  );

  group(
    "Given the phone at Home, with page 17's roles and team templates, your reviewer with page 68's instructions, and Roles and teams opened by Roles and teams… in the Role of a new chat from Chats' + in pebble_sync,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TemplatesPage.backend(
          bodies: {yourReviewer: TemplatesPage.reviewerBody},
        ),
      );

      Future<void> show(WidgetTester tester) async {
        await openNewChatsRoleIn(
          tester,
          backend,
          project: Projects.pebbleSync.name,
        );
        await pickInRole(tester, 'Roles and teams…');
      }

      testWidgets(
        'when "rev" is typed in its Find, '
        "then its lists hold your reviewer alone, under Roles, Teams' heading staying with no group under it.",
        (tester) async {
          await show(tester);

          await tester.enterText(
            on(find.byType(TemplatesFind), find.byType(EditableText)),
            'rev',
          );
          await settle(tester);

          expect(
            listedOf(tester),
            'ROLES · Everywhere · reviewer · sol · high · TEAMS',
          );
        },
      );

      testWidgets(
        "when + by Roles is tapped, critic typed in the name's field that opens, and Enter pressed, "
        "then critic is written as pebble_sync's own and its screen shows over the lists.",
        (tester) async {
          await show(tester);

          await tester.tap(on(rolesScreen, iconButtonSaying('New role')));
          await settle(tester);
          await tester.enterText(find.byType(NameField), 'critic');
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await settle(tester);

          final (file, project) = backend.rolesSaved.single;
          expect(
            (
              name: file.role.name,
              place: file.role.place,
              project: project,
              shows: on(templateScreen, find.text('critic')).evaluate().length,
            ),
            (
              name: 'critic',
              place: TemplatePlace.project,
              project: Projects.pebbleSync.id,
              shows: 1,
            ),
          );
        },
      );

      testWidgets("when + by Roles is tapped and Back pressed, "
          'then the name\'s field goes, its lists staying.', (tester) async {
        await show(tester);

        await tester.tap(on(rolesScreen, iconButtonSaying('New role')));
        await settle(tester);
        await back(tester, rolesScreen);

        expect(
          (
            field: find.byType(NameField).evaluate().length,
            lists: rolesScreen.hitTestable().evaluate().length,
          ),
          (field: 0, lists: 1),
        );
      });

      testWidgets(
        'when your reviewer is tapped, '
        'then midway its screen stands partway in from the right, over the lists.',
        (tester) async {
          await show(tester);
          final width = tester.getSize(rolesScreen).width;

          await tester.tap(on(rolesScreen, find.text('reviewer')));
          await tester.pump();
          await tester.pump(Motion.full.long ~/ 2);

          final left = tester.getRect(templateScreen).left;
          expect(
            (past: left > 0, before: left < width),
            (past: true, before: true),
          );
        },
      );

      testWidgets(
        'when your reviewer is tapped, '
        'then its screen says where it lives, Everywhere, then what it runs on, its instructions with Edit, and who runs in it.',
        (tester) async {
          await show(tester);

          await tester.tap(on(rolesScreen, find.text('reviewer')));
          await settle(tester);

          expect(
            [
              for (final words in [
                'Everywhere',
                'Runs on',
                'Codex · sol · high',
                'Its instructions',
                TemplatesPage.reviewerBody,
                'Edit',
                'In use by',
              ])
                on(templateScreen, find.text(words)).evaluate().length,
            ],
            [1, 1, 1, 1, 1, 1, 1],
          );
        },
      );

      testWidgets(
        "when your reviewer is tapped while its file can't be read, "
        'then its screen says "Couldn\'t read its file" where its instructions would be, which reports it.',
        (tester) async {
          final reading = Completer<void>();
          await show(tester);
          backend.roleFilesWait.add(reading.future);

          final reported = await reportedBy(() async {
            await tester.tap(on(rolesScreen, find.text('reviewer')));
            await settle(tester);
            reading.completeError(_hcAway);
            await settle(tester);
          });

          expect(
            (
              reported: reported.single,
              says: on(
                templateScreen,
                find.text("Couldn't read its file"),
              ).evaluate().length,
              instructions: on(
                templateScreen,
                find.text('Its instructions'),
              ).evaluate().length,
            ),
            (reported: _hcAway, says: 1, instructions: 0),
          );
        },
      );

      testWidgets(
        "when your reviewer is tapped while its file can't be read, and \"Couldn't read its file\" tapped once it can, "
        "then its screen shows page 68's instructions.",
        (tester) async {
          final reading = Completer<void>();
          await show(tester);
          backend.roleFilesWait.add(reading.future);
          await reportedBy(() async {
            await tester.tap(on(rolesScreen, find.text('reviewer')));
            await settle(tester);
            reading.completeError(_hcAway);
            await settle(tester);
          });

          await tester.tap(
            on(templateScreen, find.text("Couldn't read its file")),
          );
          await settle(tester);

          expect(
            on(templateScreen, find.text(TemplatesPage.reviewerBody)),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when your reviewer is tapped and, before its file comes, moved to pebble_sync by its place\'s chip, '
        "then its screen shows page 68's instructions as the move lands.",
        (tester) async {
          final reading = Completer<void>();
          await show(tester);
          backend.roleFilesWait.add(reading.future);
          await tester.tap(on(rolesScreen, find.text('reviewer')));
          await settle(tester);

          await chooseInChip(tester, 'Everywhere', Projects.pebbleSync.name);
          reading.complete();
          await settle(tester);

          expect(
            (
              moved: backend.moved.single,
              instructions: on(
                templateScreen,
                find.text(TemplatesPage.reviewerBody),
              ).evaluate().length,
            ),
            (
              moved: (
                'role',
                'reviewer',
                TemplatePlace.yours,
                TemplatePlace.project,
              ),
              instructions: 1,
            ),
          );
        },
      );

      testWidgets(
        "when Small team is tapped and its implementer's ✕ tapped, "
        "then Small team's file is written at once, its coordinator and its reviewer alone.",
        (tester) async {
          await show(tester);

          await tester.tap(on(rolesScreen, find.text('Small team')));
          await settle(tester);
          await tester.tap(iconButtonSaying('Leave implementer out'));
          await tester.pump();

          final (team, _) = backend.teamsSaved.single;
          expect(
            (
              name: team.name,
              roles: [
                team.coordinator.role,
                for (final member in team.members) member.role,
              ].join(', '),
            ),
            (name: 'small-team', roles: 'coordinator, reviewer'),
          );
        },
      );

      testWidgets(
        'when Back is pressed, '
        'then the new chat shows again, its card standing in it, its Role closed (A262).',
        (tester) async {
          await show(tester);

          await back(tester, rolesScreen);

          expect(
            (
              screen: rolesScreen.evaluate().length,
              card: find.byType(NewChatCard).hitTestable().evaluate().length,
              role: roleMenu.evaluate().length,
            ),
            (screen: 0, card: 1, role: 0),
          );
        },
      );
    },
  );

  group(
    "Given the phone at Home, with page 17's roles and team templates, your reviewer with page 68's instructions, and its screen open from Roles and teams, opened by Roles and teams… in the Role of a new chat from Chats' + in pebble_sync,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TemplatesPage.backend(
          bodies: {yourReviewer: TemplatesPage.reviewerBody},
        ),
      );

      Future<void> show(WidgetTester tester) async {
        await openNewChatsRoleIn(
          tester,
          backend,
          project: Projects.pebbleSync.name,
        );
        await pickInRole(tester, 'Roles and teams…');
        await tester.tap(on(rolesScreen, find.text('reviewer')));
        await settle(tester);
      }

      Finder field() => on(instructionsScreen, find.byType(EditableText));

      testWidgets(
        'when Edit is tapped, '
        'then its instructions stand full screen, the cursor at their end and the keyboard up.',
        (tester) async {
          await show(tester);

          await tester.tap(on(templateScreen, find.text('Edit')));
          await settle(tester);

          final editing = tester.widget<EditableText>(field());
          expect(
            (
              text: editing.controller.text,
              cursor: editing.controller.selection,
              focused: editing.focusNode.hasFocus,
              keyboard: tester.testTextInput.isVisible,
            ),
            (
              text: TemplatesPage.reviewerBody,
              cursor: TextSelection.collapsed(
                offset: TemplatesPage.reviewerBody.length,
              ),
              focused: true,
              keyboard: true,
            ),
          );
        },
      );

      testWidgets(
        'when Edit is tapped, "Be brief." written there and Done tapped, '
        'then your reviewer\'s file holds "Be brief." at once.',
        (tester) async {
          await show(tester);

          await tester.tap(on(templateScreen, find.text('Edit')));
          await settle(tester);
          await tester.enterText(field(), 'Be brief.');
          await tester.tap(on(instructionsScreen, buttonSaying('Done')));
          await tester.pump();

          final (file, _) = backend.rolesSaved.single;
          expect(
            (path: file.role.path, body: file.body),
            (path: yourReviewer, body: 'Be brief.'),
          );
        },
      );

      testWidgets(
        'when Edit is tapped, "Be brief." written there, Back pressed and a save\'s wait passes, '
        'then nothing is written, its screen showing its instructions as they were.',
        (tester) async {
          await show(tester);

          await tester.tap(on(templateScreen, find.text('Edit')));
          await settle(tester);
          await tester.enterText(field(), 'Be brief.');
          await back(tester, instructionsScreen);
          await tester.pump(RolesView.saveAfter);

          expect(
            (
              saved: backend.rolesSaved.length,
              shown: on(
                templateScreen,
                find.text(TemplatesPage.reviewerBody),
              ).evaluate().length,
            ),
            (saved: 0, shown: 1),
          );
        },
      );

      testWidgets(
        'when Edit is tapped, "Be brief." written there and Done tapped while hc is unavailable, and Edit and Done tapped again once it is back, '
        'then "Be brief." is written again, its first write having failed.',
        (tester) async {
          await show(tester);
          await tester.tap(on(templateScreen, find.text('Edit')));
          await settle(tester);
          await tester.enterText(field(), 'Be brief.');
          final writing = Completer<void>();
          backend.roleSavesWait.add(writing.future);

          final reported = await reportedBy(() async {
            await tester.tap(on(instructionsScreen, buttonSaying('Done')));
            await tester.pump();
            writing.completeError(_hcAway);
            await settle(tester);
          });
          await tester.tap(on(templateScreen, find.text('Edit')));
          await settle(tester);
          await tester.tap(on(instructionsScreen, buttonSaying('Done')));
          await settle(tester);

          expect(
            (
              reported: reported.single,
              written: [
                for (final (file, _) in backend.rolesSaved) file.body,
              ].join(' · '),
            ),
            (reported: _hcAway, written: 'Be brief. · Be brief.'),
          );
        },
      );

      testWidgets(
        'when Duplicate is tapped, '
        "then its lists show again, a name's field reading reviewer-copy at the head of your roles.",
        (tester) async {
          await show(tester);

          await tester.tap(on(templateScreen, iconButtonSaying('Duplicate')));
          await settle(tester);

          final named = tester.getRect(find.byType(NameField));
          expect(
            (
              screen: templateScreen.evaluate().length,
              field: tester
                  .widget<EditableText>(
                    on(find.byType(NameField), find.byType(EditableText)),
                  )
                  .controller
                  .text,
              under:
                  named.top > tester.getRect(find.text('Everywhere').first).top,
              over:
                  named.bottom <= tester.getRect(find.text('coordinator')).top,
            ),
            (screen: 0, field: 'reviewer-copy', under: true, over: true),
          );
        },
      );

      testWidgets(
        'when "Be brief." is written in its instructions and Done tapped while hc is unavailable, then Runs on set to Claude, which is written, and Back pressed, '
        'then the last write of your reviewer runs on Claude with "Be brief.", nothing older written over it.',
        (tester) async {
          await show(tester);
          await tester.tap(on(templateScreen, find.text('Edit')));
          await settle(tester);
          await tester.enterText(field(), 'Be brief.');

          await withAWriteRefused(tester, backend, () async {
            await tester.tap(on(instructionsScreen, buttonSaying('Done')));
            await settle(tester);
          });
          await tester.tap(on(templateScreen, find.byType(RoleRunsOn)));
          await settle(tester);
          await tester.tap(agentValue);
          await settle(tester);
          await withAWriteRefused(tester, backend, () async {
            await tester.tap(itemSaying('Claude'));
            await settle(tester);
          });
          await tester.binding.handlePopRoute();
          await settle(tester);
          await back(tester, templateScreen);

          final (file, _) = backend.rolesSaved.last;
          expect(
            (agent: file.role.agent, body: file.body),
            (agent: AgentKind.claude, body: 'Be brief.'),
          );
        },
      );

      testWidgets(
        'when Duplicate is tapped and the name it offers kept with Enter, '
        "then reviewer-copy is written everywhere, beside your reviewer, with page 68's instructions, and its screen shows over the lists.",
        (tester) async {
          await show(tester);

          await tester.tap(on(templateScreen, iconButtonSaying('Duplicate')));
          await settle(tester);
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await settle(tester);

          final (file, _) = backend.rolesSaved.single;
          expect(
            (
              name: file.role.name,
              place: file.role.place,
              body: file.body,
              shows: on(
                templateScreen,
                find.text('reviewer-copy'),
              ).evaluate().length,
            ),
            (
              name: 'reviewer-copy',
              place: TemplatePlace.yours,
              body: TemplatesPage.reviewerBody,
              shows: 1,
            ),
          );
        },
      );

      testWidgets(
        'when its Runs on line is tapped and luna picked in the card that rises, '
        "then your reviewer's file runs on luna.",
        (tester) async {
          await show(tester);

          await tester.tap(on(templateScreen, find.byType(RoleRunsOn)));
          await settle(tester);
          await tester.tap(tabOf('luna'));
          await tester.pump();

          final (file, _) = backend.rolesSaved.single;
          expect(
            (path: file.role.path, model: file.role.model),
            (path: yourReviewer, model: 'luna'),
          );
        },
      );
    },
  );

  group(
    "Given the phone at Home, with page 17's roles and team templates, and a new chat from Chats' + in pebble_sync given Navigator in its card's Role, its Role open again,",
    () {
      Future<void> show(WidgetTester tester) async {
        await openNewChatsRoleIn(
          tester,
          TemplatesPage.backend(),
          project: Projects.pebbleSync.name,
        );
        await pickInRole(tester, 'Navigator');
        await openRoles(tester);
      }

      testWidgets(
        'when Roles and teams… is picked and Back pressed, '
        'then the new chat stands in navigator still, on Codex, terra and high, as its card says (A262).',
        (tester) async {
          await show(tester);

          await pickInRole(tester, 'Roles and teams…');
          await back(tester, rolesScreen);

          expect(
            (
              role: roleValueOf(tester),
              agent: find
                  .descendant(of: agentValue, matching: find.text('Codex'))
                  .evaluate()
                  .length,
              runsOn: [
                for (final row in rowsOf(tester)) row.chosen,
              ].join(' · '),
            ),
            (role: 'Navigator', agent: 1, runsOn: 'terra · high'),
          );
        },
      );

      testWidgets(
        "when Roles and teams… is picked, critic made by + by Roles, Back pressed twice and the new chat's card's Role opened again, "
        'then it lists Critic among its roles, Navigator checked still.',
        (tester) async {
          await show(tester);

          await pickInRole(tester, 'Roles and teams…');
          await tester.tap(on(rolesScreen, iconButtonSaying('New role')));
          await settle(tester);
          await tester.enterText(find.byType(NameField), 'critic');
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await settle(tester);
          await back(tester, templateScreen);
          await back(tester, rolesScreen);
          await openRoles(tester);

          expect(
            rolesOf(tester),
            'No role, Critic, Coordinator, Implementer, Navigator ✓, Reviewer, '
            'Small team, Empty, Roles and teams…',
          );
        },
      );
    },
  );

  testWidgets(
    "Given the phone at Home, with page 17's roles and team templates, pebble_sync's own reviewer, and kestrel's reviewer open from Roles and teams in a new chat's Role in kestrel, "
    'when "Be brief." is written in its instructions and Done tapped while hc is unavailable, Back pressed twice while it still is, and pebble_sync\'s reviewer opened from Roles and teams once the new chat moves there, '
    "then nothing is written in pebble_sync, kestrel's reviewer's writes going to kestrel alone.",
    (tester) async {
      final ownPath = '${Projects.pebbleSync.folder}/.agents/roles/reviewer.md';
      final backend = TemplatesPage.backend(
        bodies: {ownPath: 'Check data migrations before approving.'},
      );
      backend.projectRoles[Projects.pebbleSync.id] = [
        Role(
          name: 'reviewer',
          agent: AgentKind.codex,
          place: TemplatePlace.project,
          path: ownPath,
        ),
      ];
      await openNewChatsRoleIn(tester, backend, project: Projects.kestrel.name);
      await pickInRole(tester, 'Roles and teams…');
      await tester.tap(on(rolesScreen, find.text('reviewer')).first);
      await settle(tester);
      await tester.tap(on(templateScreen, find.text('Edit')));
      await settle(tester);
      await tester.enterText(
        on(instructionsScreen, find.byType(EditableText)),
        'Be brief.',
      );

      await withAWriteRefused(tester, backend, () async {
        await tester.tap(on(instructionsScreen, buttonSaying('Done')));
        await settle(tester);
      });
      await withAWriteRefused(
        tester,
        backend,
        () => back(tester, templateScreen),
      );
      await withAWriteRefused(tester, backend, () => back(tester, rolesScreen));
      await moveNewChat(
        tester,
        from: Projects.kestrel.name,
        project: Projects.pebbleSync.name,
      );
      await openRoles(tester);
      await pickInRole(tester, 'Roles and teams…');
      await tester.tap(on(rolesScreen, find.text('reviewer')).first);
      await settle(tester);

      expect(
        {for (final (_, project) in backend.rolesSaved) project},
        {Projects.kestrel.id},
      );
    },
  );

  testWidgets(
    "Given the phone at Home, with page 17's roles and team templates, a new chat's card's Role open in pebble_sync, and the server then unable to list the roles while hc is unavailable, "
    'when Roles and teams… is picked there, and "Couldn\'t read the roles" tapped once the server lists them again, '
    'then its lists show, with no role\'s screen over them.',
    (tester) async {
      final backend = TemplatesPage.backend();
      await openNewChatsRoleIn(
        tester,
        backend,
        project: Projects.pebbleSync.name,
      );
      backend.rolesFailure = _hcAway;

      await reportedBy(() => pickInRole(tester, 'Roles and teams…'));
      backend.rolesFailure = null;
      await tester.tap(on(rolesScreen, find.text("Couldn't read the roles")));
      await settle(tester);

      expect(
        (
          lists: on(rolesScreen, find.byType(TemplateList)).evaluate().length,
          picked: templateScreen.evaluate().length,
        ),
        (lists: 1, picked: 0),
      );
    },
  );

  testWidgets(
    "Given the phone at Home, with page 17's roles and team templates, and a new chat from Chats' + in pebble_sync given Reviewer in its card's Role, "
    'when your reviewer is moved to Claude by its Runs on in Roles and teams…, Back pressed to the new chat and its first message sent while that write is held, '
    'then the new chat starts on Claude once the write lands.',
    (tester) async {
      final writing = Completer<void>();
      final backend = TemplatesPage.backend();
      await openNewChatsRoleIn(
        tester,
        backend,
        project: Projects.pebbleSync.name,
      );
      await pickInRole(tester, 'Reviewer');

      await openRoles(tester);
      await pickInRole(tester, 'Roles and teams…');
      await tester.tap(on(rolesScreen, find.text('reviewer')));
      await settle(tester);
      await tester.tap(on(templateScreen, find.byType(RoleRunsOn)));
      await settle(tester);
      await tester.tap(agentValue);
      await settle(tester);
      backend.roleSavesWait.add(writing.future);
      await tester.tap(itemSaying('Claude'));
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      await back(tester, templateScreen);
      await back(tester, rolesScreen);
      await sendFromComposer(tester, 'Review this change.');
      await tester.pump();
      writing.complete();
      await settle(tester);

      expect(backend.launched.single.$1, AgentKind.claude);
    },
  );

  testWidgets(
    "Given the phone at Home, with page 17's roles and team templates, Codex's lists naming astra gpt-6.3-astra by its id, and Roles and teams opened by Roles and teams… in the Role of a new chat from Chats' + in pebble_sync, "
    "when Small team is tapped, its reviewer's row tapped, and astra tapped in the card it raises, "
    "then Small team's file is written with reviewer on astra, by its name, as a file keeps it (A350).",
    (tester) async {
      final backend = TemplatesPage.backend()
        ..models = const [codexAstraPromoted];
      await openNewChatsRoleIn(
        tester,
        backend,
        project: Projects.pebbleSync.name,
      );
      await pickInRole(tester, 'Roles and teams…');

      await tester.tap(on(rolesScreen, find.text('Small team')));
      await settle(tester);
      await tester.tap(teamRowOf('reviewer'));
      await settle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(RunsOnCard).last,
          matching: find.text('astra'),
        ),
      );
      await settle(tester);

      final (team, _) = backend.teamsSaved.last;
      final reviewer = team.members.singleWhere(
        (member) => member.name == 'reviewer',
      );
      expect(reviewer.model, 'astra');
    },
  );
}
