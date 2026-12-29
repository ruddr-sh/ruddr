import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart'
    show NewChatCard, RoleValue;
import 'package:ruddr_flutter/src/shell/role_menu.dart' show RoleMenuPanel;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';

import '../shell/agent_card_test.dart' show openRoles, roleValueOf, rolesOf;
import '../shell/agent_card_models_test.dart' show codexByIds;
import '../shell/new_team_test.dart' show startedOf;
import '../shell/team_from_role_test.dart' show moveNewChat;
import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/buttons.dart' show paletteOf;
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show phoneDrawing, raiseKeyboard, setWindowSize;
import '../support/semantics.dart' show heardOf;
import '../support/templates.dart';

// New team on the phone (A247; design page 68, `#ph-team`; agents.md, *On
// the phone*, *New team is a sheet*, phone-teams/p1 A): a template picked
// in a new chat's Role opens New team as the phone's sheet over the card,
// as tall as its members need, at the phone's sizes. A member is a row
// whose tap raises its card, ✕ takes a member out, and Start the team
// starts it as the desktop's does; Cancel or a swipe down leaves the chat
// as it was.

/// How far the raised hover's ground shows under the team's agent's row
/// named [name], from none, 0, to whole, 1.
double raisedOf(WidgetTester tester, String name) {
  final ground = tester.widget<ColoredBox>(
    find.descendant(of: teamRowOf(name), matching: find.byType(ColoredBox)),
  );
  final raised = paletteOf(tester, teamRowOf(name)).hoverRaised;
  return ground.color.a / raised.a;
}

/// Opens Home on the phone at [size] with page 17's roles and team
/// templates, then a new chat from Chats' +, moved to kestrel by its project
/// chip, and the Role of its card, standing in its chat area (A262),
/// letting each come.
Future<void> showBuildTeamsChat(WidgetTester tester, Size size) async {
  await showAgentsPageOnPhone(tester, TemplatesPage.backend());
  setWindowSize(tester, size);
  await tester.pump();
  await chooseNewChat(tester);
  await settle(tester);
  await moveNewChat(
    tester,
    from: Projects.pebbleSync.name,
    project: Projects.kestrel.name,
  );
  await openRoles(tester);
}

void main() {
  group(
    "Given the phone at Home, with page 17's roles and team templates, and a new chat from Chats' + in pebble_sync, its card open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend());

      Future<void> show(WidgetTester tester) async {
        await showAgentsPageOnPhone(tester, backend);
        await chooseNewChat(tester);
        await settle(tester);
      }

      testWidgets(
        'when Small team is picked in its Role, '
        "then New team's sheet stands over the card, From on Small team, yours, its rows Small team's three, each its name, then its role and what it runs on (phone-teams/p1 A).",
        (tester) async {
          await show(tester);
          await openRoles(tester);

          await pickInRole(tester, 'Small team');

          expect(
            (
              card: find.byType(NewChatCard).evaluate().length,
              from: tester
                  .widget<HeaderChip>(inTeamSheet(chipSaying('Small team')))
                  .detail,
              rows: phoneTeamRowsOf(tester).join(' | '),
            ),
            (
              card: 1,
              from: 'yours',
              rows:
                  'coordinator · coordinator · Claude · Opus · max | '
                  'implementer · implementer · Claude · Opus · high | '
                  'reviewer · reviewer · Codex · sol · high',
            ),
          );
        },
      );

      testWidgets(
        'when Small team is picked in its Role, '
        "then a screen reader hears its implementer's row by its name once, then its role and what it runs on (A629).",
        (tester) async {
          final reader = tester.ensureSemantics();
          await show(tester);
          await openRoles(tester);

          await pickInRole(tester, 'Small team');

          expect(
            heardOf(
              tester,
              inTeamRow('implementer', find.text('implementer')),
            ).name,
            'implementer\nimplementer · Claude · Opus · high',
          );
          reader.dispose();
        },
      );

      testWidgets(
        'when Small team is picked in its Role and Start the team is tapped, '
        "then the server starts Small team's three in pebble_sync's folder, each in its role, and the coordinator's chat opens in the new chat's place.",
        (tester) async {
          await show(tester);
          await openRoles(tester);
          await pickInRole(tester, 'Small team');

          await tester.tap(inTeamSheet(buttonSaying('Start the team')));
          await settle(tester);

          expect(
            (
              folder: backend.teamsStarted.single.$1,
              agents: startedOf(backend).join(' | '),
              open: openChatOf(tester),
              newChat: find.byType(NewChatCard).evaluate().length,
            ),
            (
              folder: Projects.pebbleSync.folder,
              agents:
                  'coordinator · coordinator · claude | '
                  'implementer · implementer · claude | '
                  'reviewer · reviewer · codex',
              open: backend.chats
                  .firstWhere((chat) => chat.name == 'coordinator')
                  .id,
              newChat: 0,
            ),
          );
        },
      );

      testWidgets('when Small team is picked in its Role, '
          "then each member's row has its ✕, and the coordinator's none.", (
        tester,
      ) async {
        await show(tester);
        await openRoles(tester);

        await pickInRole(tester, 'Small team');

        expect(
          (
            coordinator: iconButtonSaying(
              'Leave coordinator out',
            ).evaluate().length,
            implementer: iconButtonSaying(
              'Leave implementer out',
            ).evaluate().length,
            reviewer: iconButtonSaying('Leave reviewer out').evaluate().length,
          ),
          (coordinator: 0, implementer: 1, reviewer: 1),
        );
      });

      testWidgets(
        "when Small team is picked in its Role and its implementer's ✕ is tapped, "
        "then its rows are the coordinator's and the reviewer's.",
        (tester) async {
          await show(tester);
          await openRoles(tester);
          await pickInRole(tester, 'Small team');

          await tester.tap(iconButtonSaying('Leave implementer out'));
          await settle(tester);

          expect(phoneTeamRowsOf(tester), [
            'coordinator · coordinator · Claude · Opus · max',
            'reviewer · reviewer · Codex · sol · high',
          ]);
        },
      );

      testWidgets(
        "when Small team is picked in its Role and its reviewer's row is tapped, "
        'then its card rises, reviewer in Small team, on Codex, its role Reviewer.',
        (tester) async {
          await show(tester);
          await openRoles(tester);
          await pickInRole(tester, 'Small team');

          await tester.tap(teamRowOf('reviewer'));
          await settle(tester);

          expect(
            (
              inside: inMemberCard(
                'reviewer',
                find.text('in Small team'),
              ).evaluate().length,
              agent: inMemberCard(
                'reviewer',
                find.text('Codex'),
              ).evaluate().length,
              role: inMemberCard(
                'reviewer',
                find.descendant(
                  of: find.byType(RoleValue),
                  matching: find.text('Reviewer'),
                ),
              ).evaluate().length,
            ),
            (inside: 1, agent: 1, role: 1),
          );
        },
      );

      testWidgets(
        "when Small team is picked in its Role and its reviewer's row is tapped, "
        "then its card's rows read Role, Agent, Model and Effort from the top (A345).",
        (tester) async {
          await show(tester);
          await openRoles(tester);
          await pickInRole(tester, 'Small team');

          await tester.tap(teamRowOf('reviewer'));
          await settle(tester);

          final tops = [
            for (final label in ['Role', 'Agent', 'Model', 'Effort'])
              tester.getRect(inMemberCard('reviewer', find.text(label))).top,
          ];
          expect(
            tops.indexed.every(
              (each) => each.$1 == 0 || tops[each.$1 - 1] < each.$2,
            ),
            isTrue,
          );
        },
      );

      testWidgets(
        "when Small team is picked in its Role, its reviewer's row is tapped and its card's Role is opened, "
        'then it lists your roles, Reviewer checked, with no No role, as a member runs in a role.',
        (tester) async {
          await show(tester);
          await openRoles(tester);
          await pickInRole(tester, 'Small team');
          await tester.tap(teamRowOf('reviewer'));
          await settle(tester);

          await tester.tap(inMemberCard('reviewer', find.byType(RoleValue)));
          await settle(tester);

          expect(
            rolesOf(tester),
            'Coordinator, Implementer, Navigator, Reviewer ✓',
          );
        },
      );

      testWidgets(
        "when Small team is picked in its Role, its reviewer's row is tapped, and Navigator is picked in its card's Role, "
        'then its row says it runs in navigator, on Codex at terra, high.',
        (tester) async {
          await show(tester);
          await openRoles(tester);
          await pickInRole(tester, 'Small team');
          await tester.tap(teamRowOf('reviewer'));
          await settle(tester);

          await tester.tap(inMemberCard('reviewer', find.byType(RoleValue)));
          await settle(tester);
          await pickInRole(tester, 'Navigator');

          expect(
            phoneTeamRowsOf(tester).last,
            'reviewer · navigator · Codex · terra · high',
          );
        },
      );

      testWidgets(
        "when Small team is picked in its Role, its reviewer's row is tapped, and its name in its card is tapped and given critic, "
        'then its row is named critic.',
        (tester) async {
          await show(tester);
          await openRoles(tester);
          await pickInRole(tester, 'Small team');
          await tester.tap(teamRowOf('reviewer'));
          await settle(tester);

          await tester.tap(inMemberCard('reviewer', find.text('reviewer')));
          await tester.pump();
          await tester.enterText(
            inMemberCard('reviewer', find.byType(EditableText)),
            'critic',
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await settle(tester);

          expect(
            phoneTeamRowsOf(tester).last,
            'critic · reviewer · Codex · sol · high',
          );
        },
      );

      testWidgets(
        'when Small team is picked in its Role, Add a member is tapped and navigator picked in its sheet, '
        'then a fourth row comes, navigator, in its role, on Codex at terra, high.',
        (tester) async {
          await show(tester);
          await openRoles(tester);
          await pickInRole(tester, 'Small team');

          await addMember(tester, 'navigator');

          expect(
            phoneTeamRowsOf(tester).last,
            'navigator · navigator · Codex · terra · high',
          );
        },
      );

      testWidgets(
        "when Small team is picked in its Role, its coordinator's row is tapped, and No role is picked in its card's Role, "
        "then its row says No role, as the desktop's does, then that it runs on Claude at Opus, high, as no role names.",
        (tester) async {
          await show(tester);
          await openRoles(tester);
          await pickInRole(tester, 'Small team');
          await tester.tap(teamRowOf('coordinator'));
          await settle(tester);

          await tester.tap(inMemberCard('coordinator', find.byType(RoleValue)));
          await settle(tester);
          await pickInRole(tester, 'No role');

          expect(
            phoneTeamRowsOf(tester).first,
            'coordinator · No role · Claude · Opus · high',
          );
        },
      );

      testWidgets(
        'when Empty is picked in its Role, Add a member is tapped and navigator picked in its sheet, '
        'then the line under From says it starts 2 agents, each in its role.',
        (tester) async {
          await show(tester);
          await openRoles(tester);
          await pickInRole(tester, 'Empty');

          await addMember(tester, 'navigator');

          expect(
            inTeamSheet(find.text('2 agents, each in its role')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when Small team is picked in its Role, its reviewer's row is tapped and half a change of state passes, "
        "then its row stands part of the way onto the raised hover's ground.",
        (tester) async {
          await show(tester);
          await openRoles(tester);
          await pickInRole(tester, 'Small team');

          await tester.tap(teamRowOf('reviewer'));
          await tester.pump();
          await tester.pump(Motion.full.short ~/ 2);

          final raised = raisedOf(tester, 'reviewer');
          expect(raised > 0 && raised < 1, isTrue);
        },
      );

      testWidgets(
        "when Small team is picked in its Role and its reviewer's row is tapped, "
        "then within the motion limit its row stands on the raised hover's ground, and the others on none.",
        (tester) async {
          await show(tester);
          await openRoles(tester);
          await pickInRole(tester, 'Small team');

          await tester.tap(teamRowOf('reviewer'));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(
            (
              reviewer: raisedOf(tester, 'reviewer'),
              implementer: raisedOf(tester, 'implementer'),
            ),
            (reviewer: 1.0, implementer: 0.0),
          );
        },
      );
    },
  );

  group(
    "Given the phone at Home, with page 17's roles and team templates, and a new chat from Chats' + in pebble_sync given Navigator in its card's Role, its Role open again,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend());

      testWidgets(
        'when Small team is picked in it and Cancel is tapped, '
        'then its sheet goes, the card stays on Navigator, and no team starts.',
        (tester) async {
          await showAgentsPageOnPhone(tester, backend);
          await chooseNewChat(tester);
          await settle(tester);
          await openRoles(tester);
          await pickInRole(tester, 'Navigator');
          await openRoles(tester);
          await pickInRole(tester, 'Small team');

          await tester.tap(inTeamSheet(buttonSaying('Cancel')));
          await settle(tester);

          expect(
            (
              sheet: teamSheet.evaluate().length,
              role: roleValueOf(tester),
              started: backend.teamsStarted.length,
            ),
            (sheet: 0, role: 'Navigator', started: 0),
          );
        },
      );

      testWidgets(
        'when Small team is picked in it and its sheet is swiped down, '
        'then its sheet goes, the card stays on Navigator, and no team starts.',
        (tester) async {
          await showAgentsPageOnPhone(tester, backend);
          await chooseNewChat(tester);
          await settle(tester);
          await openRoles(tester);
          await pickInRole(tester, 'Navigator');
          await openRoles(tester);
          await pickInRole(tester, 'Small team');

          await tester.fling(
            inTeamSheet(find.text('New team')),
            const Offset(0, 400),
            1500,
          );
          await settle(tester);

          expect(
            (
              sheet: teamSheet.evaluate().length,
              role: roleValueOf(tester),
              started: backend.teamsStarted.length,
            ),
            (sheet: 0, role: 'Navigator', started: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the phone at Home, as page 68 draws it, with page 17's roles and team templates, and New team's sheet open on Small team from the Role of a new chat from Chats' + in pebble_sync, its reviewer's card raised, "
    'when its name in its card is tapped and the keyboard rises, '
    "then New team's sheet stands where it stood, the card alone rising above the keyboard.",
    (tester) async {
      await showAgentsPageOnPhone(tester, TemplatesPage.backend());
      await chooseNewChat(tester);
      await settle(tester);
      await openRoles(tester);
      await pickInRole(tester, 'Small team');
      await tester.tap(teamRowOf('reviewer'));
      await settle(tester);
      final stood = tester.getRect(teamSheet);
      const keyboard = 300.0;

      await tester.tap(inMemberCard('reviewer', find.text('reviewer')));
      await tester.pump();
      await raiseKeyboard(tester, keyboard);
      await settle(tester);

      expect(
        (
          sheet: tester.getRect(teamSheet),
          cardAbove:
              tester.getRect(cardOfMember('reviewer')).bottom <=
              tester.view.physicalSize.height / tester.view.devicePixelRatio -
                  keyboard,
        ),
        (sheet: stood, cardAbove: true),
      );
    },
  );

  testWidgets(
    "Given the phone at Home, 360 wide and 800 tall, with no system's bar, with page 17's roles and team templates, and a new chat from Chats' + moved to kestrel by its project chip, its card open, "
    "when kestrel's Build team is picked in its Role, "
    "then its sheet stands as tall as its seven rows need, short of the screen's top, with nothing to scroll.",
    (tester) async {
      await showBuildTeamsChat(tester, const Size(360, 800));

      await pickInRole(tester, 'Build team');

      expect(
        (
          shortOfTop:
              tester.getRect(teamSheet).top >
              tester.view.padding.top / tester.view.devicePixelRatio,
          rows: phoneTeamRowsOf(tester).length,
          lastWhole:
              tester.getRect(teamRowOf('navigator')).bottom <=
              tester.getRect(scrollHolding(teamRowOf('navigator'))).bottom,
        ),
        (shortOfTop: true, rows: 7, lastWhole: true),
      );
    },
  );

  testWidgets(
    "Given the phone at Home, 360 wide and 640 tall, with page 17's roles and team templates, and a new chat from Chats' + moved to kestrel by its project chip, its card open, "
    "when kestrel's Build team is picked in its Role, "
    "then its sheet has grown to the screen's top, its seven rows in it, the last below their foot.",
    (tester) async {
      await showBuildTeamsChat(tester, const Size(360, 640));

      await pickInRole(tester, 'Build team');

      expect(
        (
          top: tester.getRect(teamSheet).top,
          rows: phoneTeamRowsOf(tester).length,
          lastBelow:
              tester.getRect(teamRowOf('navigator')).bottom >
              tester.getRect(scrollHolding(teamRowOf('navigator'))).bottom,
        ),
        (
          top: tester.view.padding.top / tester.view.devicePixelRatio,
          rows: 7,
          lastBelow: true,
        ),
      );
    },
  );

  testWidgets(
    "Given the phone at Home, 360 wide and 640 tall, with page 17's roles and team templates, and a new chat from Chats' + moved to kestrel by its project chip, its card open, "
    "when kestrel's Build team is picked in its Role and its rows are swiped up, "
    "then its navigator's row comes whole into their view, and Start the team stands where it stood.",
    (tester) async {
      await showBuildTeamsChat(tester, const Size(360, 640));
      await pickInRole(tester, 'Build team');
      final start = inTeamSheet(buttonSaying('Start the team'));
      final stood = tester.getRect(start);

      await tester.drag(
        scrollHolding(teamRowOf('navigator')),
        const Offset(0, -200),
      );
      await settle(tester);

      expect(
        (
          navigatorWhole:
              tester.getRect(teamRowOf('navigator')).bottom <=
              tester.getRect(scrollHolding(teamRowOf('navigator'))).bottom,
          start: tester.getRect(start),
        ),
        (navigatorWhole: true, start: stood),
      );
    },
  );

  group(
    "Given the phone at Home, 360 wide and 640 tall, with page 17's roles and team templates, and New team's sheet opened on Empty from the Role of a new chat from Chats' + moved to kestrel by its project chip,",
    () {
      testWidgets(
        "when From is changed to kestrel's Build team, which grows it to the screen's top, then back to Empty, "
        'then its sheet stands where it stood on Empty before, as tall as its one row needs.',
        (tester) async {
          await showBuildTeamsChat(tester, const Size(360, 640));
          await pickInRole(tester, 'Empty');
          final empty = tester.getRect(teamSheet);

          await chooseInChip(tester, 'Empty', 'Build team');
          await chooseInChip(tester, 'Build team', 'Empty');

          expect(tester.getRect(teamSheet), empty);
        },
      );

      testWidgets(
        "when From is changed to kestrel's Build team, then back to Empty, and the phone is turned on its side, "
        "then its sheet has grown to the screen's top, as Empty's rows need there.",
        (tester) async {
          await showBuildTeamsChat(tester, const Size(360, 640));
          await pickInRole(tester, 'Empty');

          await chooseInChip(tester, 'Empty', 'Build team');
          await chooseInChip(tester, 'Build team', 'Empty');
          setWindowSize(tester, const Size(640, 360));
          await settle(tester);

          expect(
            tester.getRect(teamSheet).top,
            tester.view.padding.top / tester.view.devicePixelRatio,
          );
        },
      );

      testWidgets(
        "when From is changed to kestrel's Build team, then back to Empty, and half its rows' motion passes from its top's first move, "
        "then its sheet stands partway down, under the screen's top and above where it stood on Empty before.",
        (tester) async {
          await showBuildTeamsChat(tester, const Size(360, 640));
          await pickInRole(tester, 'Empty');
          final empty = tester.getRect(teamSheet).top;
          final bar = tester.view.padding.top / tester.view.devicePixelRatio;

          await chooseInChip(tester, 'Empty', 'Build team');
          await tester.tap(chipSaying('Build team'));
          await settle(tester);
          await tester.tap(itemSaying('Empty'));
          // It starts back as Empty's rows come, once the menu has gone.
          for (
            var frame = 0;
            frame < 120 && tester.getRect(teamSheet).top <= bar;
            frame++
          ) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          await tester.pump(Motion.full.medium ~/ 2);
          final top = tester.getRect(teamSheet).top;

          expect(top > bar && top < empty, isTrue);
        },
      );

      testWidgets(
        "when From is changed to kestrel's Build team, then back to Empty, and its rows' motion passes from its top's first move, "
        'then its sheet stands where it stood on Empty before, its top moved within the motion of what it holds, with none of its own after.',
        (tester) async {
          await showBuildTeamsChat(tester, const Size(360, 640));
          await pickInRole(tester, 'Empty');
          final empty = tester.getRect(teamSheet);
          final bar = tester.view.padding.top / tester.view.devicePixelRatio;

          await chooseInChip(tester, 'Empty', 'Build team');
          await tester.tap(chipSaying('Build team'));
          await settle(tester);
          await tester.tap(itemSaying('Empty'));
          // It starts back as Empty's rows come, once the menu has gone.
          for (
            var frame = 0;
            frame < 120 && tester.getRect(teamSheet).top <= bar;
            frame++
          ) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          await tester.pump(Motion.full.medium);

          expect(tester.getRect(teamSheet), empty);
        },
      );
    },
  );

  testWidgets(
    "Given the phone at Home turned on its side, 640 wide and 360 tall, with page 17's roles and team templates, and a new chat from Chats' + moved to kestrel by its project chip, its card open, "
    'when its Role is opened, '
    "then its sheet, longer than the room it has, rests short of the screen's top, more of it below its foot, as a sheet that pulls up does (L183).",
    (tester) async {
      await showAgentsPageOnPhone(tester, TemplatesPage.backend());
      setWindowSize(tester, const Size(640, 360));
      await tester.pump();
      await chooseNewChat(tester);
      await settle(tester);
      await moveNewChat(
        tester,
        from: Projects.pebbleSync.name,
        project: Projects.kestrel.name,
      );

      await openRoles(tester);

      final empty = find.descendant(
        of: find.byType(RoleMenuPanel),
        matching: itemSaying('Empty'),
      );
      expect(
        (
          shortOfTop:
              tester.getRect(find.byType(RoleMenuPanel)).top >
              tester.view.padding.top / tester.view.devicePixelRatio,
          moreBelow:
              tester.getRect(empty).bottom >
              tester.getRect(scrollHolding(empty)).bottom,
        ),
        (shortOfTop: true, moreBelow: true),
      );
    },
  );

  group(
    "Given the phone at Home, as page 68 draws it, with page 17's roles and team templates, and New team's sheet open on kestrel's Build team from the Role of a new chat from Chats' + moved to kestrel by its project chip,",
    () {
      testWidgets(
        'when the phone is turned on its side, '
        "then its sheet has grown to the screen's top, the last of its rows below their foot.",
        (tester) async {
          await showBuildTeamsChat(tester, phoneDrawing);
          await pickInRole(tester, 'Build team');

          setWindowSize(tester, Size(phoneDrawing.height, phoneDrawing.width));
          await settle(tester);

          expect(
            (
              top: tester.getRect(teamSheet).top,
              lastBelow:
                  tester.getRect(teamRowOf('navigator')).bottom >
                  tester.getRect(scrollHolding(teamRowOf('navigator'))).bottom,
            ),
            (
              top: tester.view.padding.top / tester.view.devicePixelRatio,
              lastBelow: true,
            ),
          );
        },
      );

      testWidgets(
        'when the phone is turned on its side, then upright again, '
        "then its sheet stands where it stood before it turned, short of the screen's top.",
        (tester) async {
          await showBuildTeamsChat(tester, phoneDrawing);
          await pickInRole(tester, 'Build team');
          final upright = tester.getRect(teamSheet);

          setWindowSize(tester, Size(phoneDrawing.height, phoneDrawing.width));
          await settle(tester);
          setWindowSize(tester, phoneDrawing);
          await settle(tester);

          expect(tester.getRect(teamSheet), upright);
        },
      );
    },
  );

  testWidgets(
    "Given the phone at Home, as page 68 draws it, with page 17's roles and team templates, and a new chat from Chats' + moved to kestrel by its project chip, its card open, "
    "when kestrel's Build team is picked in its Role, "
    "then its sheet stands short of the screen's top, its seven rows whole in it, with nothing to scroll.",
    (tester) async {
      await showBuildTeamsChat(tester, phoneDrawing);

      await pickInRole(tester, 'Build team');

      expect(
        (
          shortOfTop:
              tester.getRect(teamSheet).top >
              tester.view.padding.top / tester.view.devicePixelRatio,
          rows: phoneTeamRowsOf(tester).length,
          lastWhole:
              tester.getRect(teamRowOf('navigator')).bottom <=
              tester.getRect(scrollHolding(teamRowOf('navigator'))).bottom,
        ),
        (shortOfTop: true, rows: 7, lastWhole: true),
      );
    },
  );

  testWidgets(
    "Given the phone at Home, with page 17's roles and team templates, Codex's lists naming astra gpt-6.2-astra by its id, and a new chat from Chats' + in pebble_sync, its card open, "
    "when Small team is picked in its Role, astra in its reviewer's card, on Codex · sol · high, Android's Back lowers the card, and Start the team is tapped, "
    "then reviewer starts on gpt-6.2-astra, the id astra's tab showed (A350).",
    (tester) async {
      final backend = TemplatesPage.backend()..models = const [codexByIds];
      await showAgentsPageOnPhone(tester, backend);
      await chooseNewChat(tester);
      await settle(tester);

      await openRoles(tester);
      await pickInRole(tester, 'Small team');
      await tester.tap(teamRowOf('reviewer'));
      await settle(tester);
      await tester.tap(inMemberCard('reviewer', find.text('astra')));
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.tap(inTeamSheet(buttonSaying('Start the team')));
      await settle(tester);

      final (_, team) = backend.teamsStarted.last;
      final reviewer = team.members.singleWhere(
        (member) => member.name == 'reviewer',
      );
      expect(reviewer.model, 'gpt-6.2-astra');
    },
  );
}
