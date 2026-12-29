import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart' show NameField;

import '../support/agents_page_fixtures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/templates.dart';

// A new role's or team's name, or a copy's (A569): one that can't be given
// says why under its field, in Save as a template's words, and one left for
// something else is given where it can be, or makes nothing.

/// The words of the name's field.
Finder get _words => find.descendant(
  of: find.byType(NameField),
  matching: find.byType(EditableText),
);

/// What stands beside the list, which takes no keys.
Finder get _beside => inRolesView(find.text('Its instructions'));

/// Gives the name in the field with Enter, and lets what comes of it come.
Future<void> _enter(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await settle(tester);
}

void main() {
  group(
    "Given Roles and teams open from Design pages in kestrel, with page 17's roles and team templates,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend());

      Future<void> show(WidgetTester tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await openRolesAndTeams(tester);
      }

      /// Clicks + by Roles and types [name] in the field it opens.
      Future<void> nameNew(WidgetTester tester, String name) async {
        await tester.tap(iconButtonSaying('New role'));
        await settle(tester);
        await tester.enterText(_words, name);
      }

      testWidgets(
        "when a new role is named reviewer, as kestrel's own is, and Enter pressed, "
        'then its field stays, with the keys, and says why under it.',
        (tester) async {
          await show(tester);

          await nameNew(tester, 'reviewer');
          await _enter(tester);

          expect(
            (
              says: listRowSaying(
                'kestrel has a role by that name',
              ).evaluate().length,
              typing: tester.widget<EditableText>(_words).focusNode.hasFocus,
              saved: backend.rolesSaved.length,
            ),
            (says: 1, typing: true, saved: 0),
          );
        },
      );

      testWidgets(
        "when a new team is named build-team, as kestrel's own is, and Enter pressed, "
        'then its field stays, and says why under it.',
        (tester) async {
          await show(tester);

          await tester.tap(teamsPlus);
          await settle(tester);
          await tester.tap(itemSaying('Empty team'));
          await settle(tester);
          await tester.enterText(_words, 'build-team');
          await _enter(tester);

          expect(
            (
              field: _words.evaluate().length,
              says: listRowSaying(
                'kestrel has a team template by that name',
              ).evaluate().length,
            ),
            (field: 1, says: 1),
          );
        },
      );

      testWidgets(
        "when a copy of your navigator is named coordinator, as yours is, and Enter pressed, "
        'then its field says you have one.',
        (tester) async {
          await show(tester);
          await tester.tap(listRowSaying('navigator'));
          await settle(tester);

          await tester.tap(inRolesView(find.text('Duplicate')));
          await settle(tester);
          await tester.enterText(_words, 'coordinator');
          await _enter(tester);

          expect(listRowSaying('You have a role by that name'), findsOneWidget);
        },
      );

      testWidgets('when a new role is named "q&a" and Enter pressed, '
          "then its field says what a name can hold.", (tester) async {
        await show(tester);

        await nameNew(tester, 'q&a');
        await _enter(tester);

        expect(
          listRowSaying('Letters, digits, - and _, up to 32'),
          findsOneWidget,
        );
      });

      testWidgets('when a name taken is changed after Enter, '
          'then why it stayed goes, and Enter gives the new one.', (
        tester,
      ) async {
        await show(tester);
        await nameNew(tester, 'reviewer');
        await _enter(tester);

        await tester.enterText(_words, 'planner');
        await settle(tester);
        final says = listRowSaying(
          'kestrel has a role by that name',
        ).evaluate().length;
        await _enter(tester);

        expect(
          (says: says, saved: backend.rolesSaved.single.$1.role.name),
          (says: 0, saved: 'planner'),
        );
      });

      testWidgets(
        'when a name taken is given and half a short motion passes, '
        'then why it stays is opening in under its field, part of its height there.',
        (tester) async {
          await show(tester);
          await nameNew(tester, 'reviewer');
          final row = listRowSaying('kestrel').first;
          final under = listRowSaying('astra · xhigh');
          final before = tester.getTopLeft(under).dy;

          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
          await tester.pump(midMotion);
          final middle = tester.getTopLeft(under).dy;
          await settle(tester);

          expect(
            (
              stays: tester.getTopLeft(row).dy < before,
              opening: middle > before,
              partway: middle < tester.getTopLeft(under).dy,
            ),
            (stays: true, opening: true, partway: true),
          );
        },
      );

      testWidgets(
        'when a new role is named planner and what stands beside its list clicked, '
        'then planner is written, and shows.',
        (tester) async {
          await show(tester);

          await nameNew(tester, 'planner');
          await tester.tap(_beside);
          await settle(tester);

          expect(
            (
              saved: backend.rolesSaved.single.$1.role.name,
              field: _words.evaluate().length,
              row: listRowSaying('planner').evaluate().length,
            ),
            (saved: 'planner', field: 0, row: 1),
          );
        },
      );

      testWidgets(
        'when a new role is named reviewer, taken, and what stands beside its list clicked, '
        'then its field goes, and nothing is written.',
        (tester) async {
          await show(tester);

          await nameNew(tester, 'reviewer');
          await tester.tap(_beside);
          await settle(tester);

          expect(
            (field: _words.evaluate().length, saved: backend.rolesSaved.length),
            (field: 0, saved: 0),
          );
        },
      );

      testWidgets(
        "when Duplicate is clicked and then what stands beside the list, the name it offers as it was, "
        'then its field goes, and nothing is written.',
        (tester) async {
          await show(tester);

          await tester.tap(inRolesView(find.text('Duplicate')));
          await settle(tester);
          await tester.tap(_beside);
          await settle(tester);

          expect(
            (field: _words.evaluate().length, saved: backend.rolesSaved.length),
            (field: 0, saved: 0),
          );
        },
      );

      testWidgets('when + by Roles is clicked, and again with nothing typed, '
          'then a name can be typed at once: its field has the keys.', (
        tester,
      ) async {
        await show(tester);

        await tester.tap(iconButtonSaying('New role'));
        await settle(tester);
        await tester.tap(iconButtonSaying('New role'));
        await settle(tester);

        expect(tester.widget<EditableText>(_words).focusNode.hasFocus, isTrue);
      });

      testWidgets(
        'when a new role is named planner and + by Roles clicked for another, its write landing after, '
        "then planner is written, and the other's field stays, with the keys.",
        (tester) async {
          final saving = Completer<void>();
          await show(tester);

          backend.roleSavesWait.add(saving.future);
          await nameNew(tester, 'planner');
          await tester.tap(iconButtonSaying('New role'));
          await settle(tester);
          saving.complete();
          await settle(tester);

          expect(
            (
              row: listRowSaying('planner').evaluate().length,
              field: tester.widget<EditableText>(_words).controller.text,
              typing: tester.widget<EditableText>(_words).focusNode.hasFocus,
            ),
            (row: 1, field: '', typing: true),
          );
        },
      );

      testWidgets(
        'when a new role is named planner and an agent writes a planner of its own as yours goes, '
        "then the agent's stays, and the field comes back with planner, saying why.",
        (tester) async {
          final saving = Completer<void>();
          await show(tester);

          backend.roleSavesWait.add(saving.future);
          await nameNew(tester, 'planner');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
          backend.agentWritesRole(
            const RoleFile(
              role: Role(
                name: 'planner',
                agent: AgentKind.codex,
                place: TemplatePlace.project,
              ),
              body: 'You plan.',
            ),
            project: Projects.kestrel.id,
          );
          saving.complete();
          await settle(tester);

          final planner = await backend.roleFile(
            'planner',
            TemplatePlace.project,
            project: Projects.kestrel.id,
          );
          expect(
            (
              file: planner.body,
              field: tester.widget<EditableText>(_words).controller.text,
              says: listRowSaying(
                'kestrel has a role by that name',
              ).evaluate().length,
            ),
            (file: 'You plan.', field: 'planner', says: 1),
          );
        },
      );
    },
  );
}
