import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart' show NameField;
import 'package:ruddr_flutter/src/shell/roles_view.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/agents_page_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/templates.dart';
import 'roles_screen_test.dart'
    show
        back,
        instructionsScreen,
        on,
        openNewChatsRoleIn,
        rolesScreen,
        templateScreen,
        yourReviewer;

// Roles and teams follows its files on the phone too (A569): a role's screen
// and its instructions full screen show what an agent writes, and what you
// type is made on it, or waits, Done with it, until you choose.

const _first = 'You review a patch against its brief.';
const _last = 'Say what repeats.';
const _body = '$_first\nFindings, not rewrites.\n$_last';

/// Your reviewer, as its file has it.
final _reviewer = TemplatesPage.yours.firstWhere(
  (role) => role.name == 'reviewer',
);

/// What the instructions full screen hold.
String _boxOf(WidgetTester tester) => tester
    .widget<EditableText>(on(instructionsScreen, find.byType(EditableText)))
    .controller
    .text;

/// Whether Done can be tapped.
bool _done(WidgetTester tester) =>
    tester
        .widget<Button>(on(instructionsScreen, buttonSaying('Done')))
        .onPressed !=
    null;

void main() {
  group(
    "Given the phone on your reviewer's screen, from Roles and teams in a new chat in pebble_sync, its instructions three lines,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = TemplatesPage.backend(bodies: {yourReviewer: _body}),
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

      /// Has an agent write your reviewer's file with [body], and lets the app
      /// hear of it.
      Future<void> agentWrites(WidgetTester tester, String body) async {
        backend.agentWritesRole(RoleFile(role: _reviewer, body: body));
        await settle(tester);
      }

      /// Opens its instructions full screen and types [text] over them.
      Future<void> type(WidgetTester tester, String text) async {
        await tester.tap(on(templateScreen, find.text('Edit')));
        await settle(tester);
        await tester.enterText(
          on(instructionsScreen, find.byType(EditableText)),
          text,
        );
      }

      Future<String> fileNow() async =>
          (await backend.roleFile('reviewer', TemplatePlace.yours)).body;

      testWidgets('when an agent writes its file, '
          'then its screen shows what it wrote.', (tester) async {
        await show(tester);

        await agentWrites(tester, 'You walk the app.');

        expect(
          on(templateScreen, find.text('You walk the app.')),
          findsOneWidget,
        );
      });

      testWidgets(
        'when their first line is changed full screen, an agent changes their last and Done is tapped, '
        'then its file holds both.',
        (tester) async {
          await show(tester);

          await type(
            tester,
            'You review slowly.\nFindings, not rewrites.\n$_last',
          );
          await agentWrites(
            tester,
            '$_first\nFindings, not rewrites.\nCite the line.',
          );
          await tester.tap(on(instructionsScreen, buttonSaying('Done')));
          await settle(tester);

          expect(
            await fileNow(),
            'You review slowly.\nFindings, not rewrites.\nCite the line.',
          );
        },
      );

      testWidgets(
        'when a line is changed full screen and an agent changes their last, and Back is pressed, '
        "then its screen shows the agent's, and nothing of yours is written.",
        (tester) async {
          const theirs = '$_first\nFindings, not rewrites.\nCite the line.';
          await show(tester);

          await type(
            tester,
            'You review slowly.\nFindings, not rewrites.\n$_last',
          );
          await agentWrites(tester, theirs);
          await back(tester, instructionsScreen);

          expect(
            (
              shown: on(templateScreen, find.text(theirs)).evaluate().length,
              saved: backend.rolesSaved.length,
            ),
            (shown: 1, saved: 0),
          );
        },
      );

      group(
        'and "Be brief." typed over them full screen as an agent wrote "Be exact.",',
        () {
          Future<void> showBoth(WidgetTester tester) async {
            await show(tester);
            await type(tester, 'Be brief.');
            await agentWrites(tester, 'Be exact.');
          }

          testWidgets(
            'when a second passes, '
            'then yours stays, the line under it says when its file changed, and Done waits.',
            (tester) async {
              await showBoth(tester);

              await tester.pump(RolesView.saveAfter);
              await settle(tester);

              expect(
                (
                  box: _boxOf(tester),
                  says: unsavedIn(tester, instructionsScreen),
                  done: _done(tester),
                  file: await fileNow(),
                ),
                (
                  box: 'Be brief.',
                  says:
                      "Its file changed at 14:31. Your changes aren't saved.\nSave my changes · Use the file's version",
                  done: false,
                  file: 'Be exact.',
                ),
              );
            },
          );

          testWidgets('when Save my changes is tapped, '
              'then its file holds yours, and its screen shows it.', (
            tester,
          ) async {
            await showBoth(tester);

            await tester.tap(
              on(instructionsScreen, find.text('Save my changes')),
            );
            await settle(tester);

            expect(
              (
                file: await fileNow(),
                shown: on(
                  templateScreen,
                  find.text('Be brief.'),
                ).evaluate().length,
                editing: instructionsScreen.evaluate().length,
                says: unsavedIn(tester, templateScreen),
              ),
              (file: 'Be brief.', shown: 1, editing: 0, says: null),
            );
          });

          testWidgets("when Use the file's version is tapped, "
              "then the agent's is there to change, and Done waits no more.", (
            tester,
          ) async {
            await showBoth(tester);

            await tester.tap(
              on(instructionsScreen, find.text("Use the file's version")),
            );
            await settle(tester);

            expect(
              (
                box: _boxOf(tester),
                says: unsavedIn(tester, instructionsScreen),
                done: _done(tester),
              ),
              (box: 'Be exact.', says: null, done: true),
            );
          });
        },
      );

      testWidgets('when an agent deletes its file, '
          'then its screen goes, its lists showing without it.', (
        tester,
      ) async {
        await show(tester);

        backend.agentDeletesRole('reviewer', TemplatePlace.yours);
        await settle(tester);

        expect(
          (
            screen: templateScreen.evaluate().length,
            row: on(rolesScreen, find.text('reviewer')).evaluate().length,
          ),
          (screen: 0, row: 0),
        );
      });

      group(
        'and "Be brief." typed over them full screen as an agent deleted its file,',
        () {
          Future<void> showGone(WidgetTester tester) async {
            await show(tester);
            await type(tester, 'Be brief.');
            backend.agentDeletesRole('reviewer', TemplatePlace.yours);
            await settle(tester);
          }

          testWidgets('when Save my changes is tapped, '
              'then its file is there again, holding yours.', (tester) async {
            await showGone(tester);

            await tester.tap(
              on(instructionsScreen, find.text('Save my changes')),
            );
            await settle(tester);

            expect(await fileNow(), 'Be brief.');
          });

          testWidgets('when Back is pressed, '
              'then the lists show, without it, and nothing is written.', (
            tester,
          ) async {
            await showGone(tester);

            await back(tester, instructionsScreen);

            expect(
              (
                editing: instructionsScreen.evaluate().length,
                screen: templateScreen.evaluate().length,
                row: on(rolesScreen, find.text('reviewer')).evaluate().length,
                saved: backend.rolesSaved.length,
              ),
              (editing: 0, screen: 0, row: 0, saved: 0),
            );
          });
        },
      );

      testWidgets(
        'when "Be brief." is written with Done and, while that is on its way, an agent deletes its file, Back is pressed and it is tapped in the lists, '
        "then its screen shows yours, and says that the role's file is missing and that your changes aren't saved.",
        (tester) async {
          final saving = Completer<void>();
          await show(tester);

          backend.roleSavesWait.add(saving.future);
          await type(tester, 'Be brief.');
          await tester.tap(on(instructionsScreen, buttonSaying('Done')));
          await tester.pump();
          backend.agentDeletesRole('reviewer', TemplatePlace.yours);
          saving.complete();
          await settle(tester);
          await back(tester, templateScreen);
          await tester.tap(on(rolesScreen, find.text('reviewer')));
          await settle(tester);

          expect(
            (
              shown: on(
                templateScreen,
                find.text('Be brief.'),
              ).evaluate().length,
              says: unsavedIn(tester, templateScreen),
            ),
            (
              shown: 1,
              says:
                  "The role's file is missing. Your changes aren't saved.\nSave my changes",
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the phone on Roles and teams from a new chat in kestrel, with page 17's roles and team templates, a new role's name's field open, "
    "when reviewer is given, as kestrel's own is, "
    'then its field stays, with the keys, and says why under it.',
    (tester) async {
      await openNewChatsRoleIn(
        tester,
        TemplatesPage.backend(),
        project: Projects.kestrel.name,
      );
      await pickInRole(tester, 'Roles and teams…');
      await tester.tap(on(rolesScreen, iconButtonSaying('New role')));
      await settle(tester);

      await tester.enterText(find.byType(NameField), 'reviewer');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);

      expect(
        (
          says: on(
            rolesScreen,
            find.text('kestrel has a role by that name'),
          ).evaluate().length,
          typing: tester
              .widget<EditableText>(
                on(find.byType(NameField), find.byType(EditableText)),
              )
              .focusNode
              .hasFocus,
        ),
        (says: 1, typing: true),
      );
    },
  );

  testWidgets(
    "Given the phone, and New team open on your Dock crew, whose dock-tester's role was deleted, from a new chat in pebble_sync, "
    "when dock-tester's row is tapped and reviewer picked in its card's Role, "
    "then its row, which said its role is gone, says what it runs on, and Start the team waits no more.",
    (tester) async {
      final backend = TemplatesPage.backend();
      backend.teamFiles.add(
        const TeamTemplate(
          name: 'dock-crew',
          coordinator: TeamAgent(role: 'coordinator'),
          members: [TeamAgent(name: 'dock-tester', role: 'dock-tester')],
          place: TemplatePlace.yours,
        ),
      );
      await openNewChatsRoleIn(
        tester,
        backend,
        project: Projects.pebbleSync.name,
      );
      await pickInRole(tester, 'Dock crew');
      bool starts() =>
          tester
              .widget<Button>(inTeamSheet(buttonSaying('Start the team')))
              .onPressed !=
          null;
      final before = (row: phoneTeamRowsOf(tester).last, starts: starts());

      await tester.tap(teamRowOf('dock-tester'));
      await settle(tester);
      await tester.tap(inMemberCard('dock-tester', find.text('Dock-tester')));
      await settle(tester);
      await tester.tap(itemSaying('Reviewer'));
      await settle(tester);

      expect(
        (before: before, row: phoneTeamRowsOf(tester).last, starts: starts()),
        (
          before: (
            row: "dock-tester · This role is gone. Choose another.",
            starts: false,
          ),
          row: 'dock-tester · reviewer · Codex · sol · high',
          starts: true,
        ),
      );
    },
  );
}
