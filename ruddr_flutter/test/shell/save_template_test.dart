import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart' show ChatAvatar;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayLine;

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/templates.dart';
import '../support/buttons.dart';

// Save as a template (A97; agents.md, *A chat's menu*; small-r4/p2 A): a
// running team, picked by its coordinator's face and name in Teams' + in
// Roles and teams, on the desktop and the phone, is written as a team
// template, the project's own or yours, in a sheet as Delete's.

/// Taps Save in Save as a template's sheet, and lets what it moves end.
Future<void> tapSave(WidgetTester tester) async {
  await tester.tap(inSaveTemplateSheet(buttonSaying('Save')));
  await settle(tester);
}

/// Opens Save as a template's sheet from Design pages in Teams' +, and taps Save
/// while [backend] reads the templates its taken names come from, which
/// answers once [read] completes.
Future<void> saveWhileRead(
  WidgetTester tester,
  FakeBackend backend,
  Completer<void> read,
) async {
  await openSaveFromTeams(tester, 'Design pages');
  backend.teamListsWait.add(read.future);
  await tester.tap(inSaveTemplateSheet(buttonSaying('Save')));
  await deliver(tester);
}

/// Chooses Everywhere by the place's chip of Save as a template's sheet.
Future<void> chooseEverywhere(WidgetTester tester) async {
  await tester.tap(inSaveTemplateSheet(chipSaying('kestrel')));
  await settle(tester);
  await tester.tap(itemSaying('Everywhere'));
  await settle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given Design pages open in kestrel, with its two reviewers and page 17's roles and team templates,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend());

      Future<void> show(WidgetTester tester) =>
          showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      testWidgets("when you pick Design pages in Teams' +, "
          'then its Save stands on the ink with round ends, as Send.', (
        tester,
      ) async {
        await show(tester);

        await openSaveFromTeams(tester, 'Design pages');

        final save = inSaveTemplateSheet(buttonSaying('Save'));
        expect(faceOf(tester, save), inkFace(paletteOf(tester, save)));
      });

      testWidgets(
        "when you open Roles and teams from a new chat's Role and click Teams' +, "
        'then its menu holds Empty team, a line, and Design pages, its one running team: no member, as app-reviewer, nor Triage, a chat with no members (small-r4/p2 A).',
        (tester) async {
          await show(tester);

          await openTeamsPlus(tester);

          expect(teamsPlusMenuOf(tester), 'Empty team, —, Design pages');
        },
      );

      testWidgets(
        "when you open Roles and teams from a new chat's Role and click Teams' +, "
        "then Design pages stands by its coordinator's face (small-r4/p2 A).",
        (tester) async {
          await show(tester);

          await openTeamsPlus(tester);

          expect(
            find.descendant(
              of: itemSaying('Design pages'),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is ChatAvatar &&
                    widget.chat.id == ChatState.designPages.id,
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when you open Roles and teams from a new chat's Role, click Teams' + and choose Empty team, "
        "then a new team's name field opens among Teams, with no sheet (small-r4/p2 A).",
        (tester) async {
          await show(tester);
          await openTeamsPlus(tester);

          await tester.tap(itemSaying('Empty team'));
          await settle(tester);

          expect(
            (
              fields: find
                  .descendant(
                    of: templateList,
                    matching: find.byType(EditableText),
                  )
                  .evaluate()
                  .length,
              sheets: saveTemplateSheet.evaluate().length,
            ),
            (fields: 1, sheets: 0),
          );
        },
      );

      testWidgets(
        "when you pick Design pages in Teams' +, "
        "then its sheet asks for kestrel's own, the team's name in its field, selected.",
        (tester) async {
          await show(tester);

          await openSaveFromTeams(tester, 'Design pages');

          final field = tester.widget<EditableText>(templateNameField);
          expect(
            (
              place: inSaveTemplateSheet(
                chipSaying('kestrel'),
              ).evaluate().length,
              name: field.controller.text,
              selected: field.controller.selection,
            ),
            (
              place: 1,
              name: 'Design pages',
              selected: const TextSelection(baseOffset: 0, extentOffset: 12),
            ),
          );
        },
      );

      testWidgets(
        "when you pick Design pages in Teams' + and Save, "
        "then its team is written as kestrel's design-pages, and the sheet closes.",
        (tester) async {
          await show(tester);
          await openSaveFromTeams(tester, 'Design pages');

          await tapSave(tester);

          expect(
            (
              saved: backend.teamsSavedFrom.single,
              sheets: saveTemplateSheet.evaluate().length,
            ),
            (
              saved: (
                ChatState.designPages.id,
                'design-pages',
                TemplatePlace.project,
              ),
              sheets: 0,
            ),
          );
        },
      );

      testWidgets("when you pick it in Teams' + and press Enter, "
          "then its team is written as kestrel's design-pages.", (
        tester,
      ) async {
        await show(tester);
        await openSaveFromTeams(tester, 'Design pages');

        await tester.testTextInput.receiveAction(TextInputAction.done);
        await settle(tester);

        expect(backend.teamsSavedFrom.single, (
          ChatState.designPages.id,
          'design-pages',
          TemplatePlace.project,
        ));
      });

      testWidgets(
        "when you pick it in Teams' +, Everywhere by its place's chip, and Save, "
        'then its team is written as yours, design-pages.',
        (tester) async {
          await show(tester);
          await openSaveFromTeams(tester, 'Design pages');

          await tester.tap(inSaveTemplateSheet(chipSaying('kestrel')));
          await settle(tester);
          await tester.tap(itemSaying('Everywhere'));
          await settle(tester);
          await tapSave(tester);

          expect(backend.teamsSavedFrom.single, (
            ChatState.designPages.id,
            'design-pages',
            TemplatePlace.yours,
          ));
        },
      );

      testWidgets("when you pick it in Teams' + and Save, "
          "then Roles and teams lists Design pages among kestrel's teams.", (
        tester,
      ) async {
        await show(tester);

        await openSaveFromTeams(tester, 'Design pages');
        await tapSave(tester);

        expect(
          rolesListOf(
            tester,
          ).skipWhile((words) => words != 'TEAMS').join(' | '),
          'TEAMS | kestrel | Build team | 7 | Design pages | 3 | '
          'Everywhere | Small team | 3',
        );
      });

      testWidgets(
        "when you save Design pages as a template from Teams' + and then pick Build team in a new chat's Role and New team's From chip, "
        "then its menu offers Design pages beside kestrel's Build team.",
        (tester) async {
          await show(tester);
          await openSaveFromTeams(tester, 'Design pages');
          await tapSave(tester);

          await openNewTeam(tester, 'Build team');
          await tester.tap(inTeamSheet(chipSaying('Build team')));
          await settle(tester);

          expect(menuItemsOf(tester), [
            'Build team',
            'Design pages',
            'Small team',
            'Empty',
          ]);
        },
      );

      testWidgets(
        "when you pick it in Teams' +, write Design/pages and Save, "
        'then the sheet stays, saying what a name holds, with nothing written.',
        (tester) async {
          await show(tester);
          await openSaveFromTeams(tester, 'Design pages');

          await tester.enterText(templateNameField, 'Design/pages');
          await tapSave(tester);

          expect(
            (
              words: inSaveTemplateSheet(
                find.text('Up to 32 letters, digits, - or _'),
              ).evaluate().length,
              saved: backend.teamsSavedFrom.length,
            ),
            (words: 1, saved: 0),
          );
        },
      );

      testWidgets("when you pick it in Teams' + and Cancel, "
          'then the sheet closes with nothing written.', (tester) async {
        await show(tester);
        await openSaveFromTeams(tester, 'Design pages');

        await tester.tap(inSaveTemplateSheet(buttonSaying('Cancel')));
        await settle(tester);

        expect(
          (
            sheets: saveTemplateSheet.evaluate().length,
            saved: backend.teamsSavedFrom.length,
          ),
          (sheets: 0, saved: 0),
        );
      });

      testWidgets(
        "when you pick it in Teams' +, Save while its templates are read, and 600 ms pass, "
        'then the line under its name says it reads the roles.',
        (tester) async {
          await show(tester);
          final read = Completer<void>();
          addTearDown(() => read.isCompleted ? null : read.complete());
          await saveWhileRead(tester, backend, read);

          await tester.pump(const Duration(milliseconds: 600));

          expect(
            inSaveTemplateSheet(
              find.descendant(
                of: find.byType(OnItsWayLine),
                matching: find.text('Reading the roles…'),
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when you pick it in Teams' +, Save while its templates are read, Cancel, and the read answers as the sheet folds, "
        'then nothing is written.',
        (tester) async {
          await show(tester);
          final read = Completer<void>();
          await saveWhileRead(tester, backend, read);

          await tester.tap(inSaveTemplateSheet(buttonSaying('Cancel')));
          await tester.pump();
          read.complete();
          await settle(tester);

          expect(backend.teamsSavedFrom, isEmpty);
        },
      );

      testWidgets(
        "when you pick it in Teams' +, Save while its templates are read, press Escape, and the read answers as the sheet folds, "
        'then nothing is written.',
        (tester) async {
          await show(tester);
          final read = Completer<void>();
          await saveWhileRead(tester, backend, read);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          read.complete();
          await settle(tester);

          expect(backend.teamsSavedFrom, isEmpty);
        },
      );

      testWidgets(
        "when you pick it in Teams' +, Save while its templates are read, write Another team, choose Everywhere, and the read answers, "
        'then nothing is written, and the sheet stays.',
        (tester) async {
          await show(tester);
          final read = Completer<void>();
          await saveWhileRead(tester, backend, read);

          await tester.enterText(templateNameField, 'Another team');
          await chooseEverywhere(tester);
          read.complete();
          await settle(tester);

          expect(
            (
              saved: backend.teamsSavedFrom.length,
              sheets: saveTemplateSheet.evaluate().length,
            ),
            (saved: 0, sheets: 1),
          );
        },
      );

      testWidgets(
        "when you pick it in Teams' +, Save while its templates are read, write Another team, choose Everywhere, Save again, and the first read answers, "
        'then only yours, another-team, is written.',
        (tester) async {
          await show(tester);
          final read = Completer<void>();
          await saveWhileRead(tester, backend, read);

          await tester.enterText(templateNameField, 'Another team');
          await chooseEverywhere(tester);
          await tapSave(tester);
          read.complete();
          await settle(tester);

          expect(backend.teamsSavedFrom, [
            (ChatState.designPages.id, 'another-team', TemplatePlace.yours),
          ]);
        },
      );

      testWidgets(
        "when you pick Design pages in Teams' + and motion.md's limit passes, "
        'then its sheet stands whole.',
        (tester) async {
          await show(tester);
          await openTeamsPlus(tester);

          await tester.tap(itemSaying('Design pages'));
          await tester.pump();
          await tester.pump();
          await letItEnd(tester);
          final atLimit = grownOf(tester, saveTemplateSheet);
          await settle(tester);
          final whole = grownOf(tester, saveTemplateSheet);

          expect(atLimit, whole);
        },
      );
    },
  );

  group(
    "Given Design pages open in kestrel, whose own team templates hold design-pages already,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = TemplatesPage.backend();
        backend.projectTeams[Projects.kestrel.id]!.add(
          TemplatesPage.smallTeam.copyWith(
            name: 'design-pages',
            place: TemplatePlace.project,
            path: '${Projects.kestrel.folder}/.agents/teams/design-pages.md',
          ),
        );
      });

      Future<void> show(WidgetTester tester) =>
          showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      testWidgets(
        "when you pick Design pages in Teams' + and Save, "
        'then the sheet stays, saying kestrel has a team template by that name, with nothing written.',
        (tester) async {
          await show(tester);
          await openSaveFromTeams(tester, 'Design pages');

          await tapSave(tester);

          expect(
            (
              words: inSaveTemplateSheet(
                find.text('kestrel has a team template by that name'),
              ).evaluate().length,
              saved: backend.teamsSavedFrom.length,
            ),
            (words: 1, saved: 0),
          );
        },
      );

      testWidgets(
        "when you pick Design pages in Teams' +, and click Save with a name kestrel has, "
        'then the cursor is still in the name (L726).',
        (tester) async {
          await show(tester);
          await openSaveFromTeams(tester, 'Design pages');

          await tapSave(tester);

          expect(
            tester.widget<EditableText>(templateNameField).focusNode.hasFocus,
            isTrue,
          );
        },
      );

      testWidgets(
        "when you pick Design pages in Teams' +, Save, and then write design-pages-2, "
        'then what the sheet said is gone.',
        (tester) async {
          await show(tester);
          await openSaveFromTeams(tester, 'Design pages');
          await tapSave(tester);

          await tester.enterText(templateNameField, 'design-pages-2');
          await settle(tester);

          expect(
            inSaveTemplateSheet(
              find.text('kestrel has a team template by that name'),
            ),
            findsNothing,
          );
        },
      );

      testWidgets(
        "when you pick Design pages in Teams' +, Everywhere by its place's chip, and Save, "
        'then its team is written as yours, design-pages, which only kestrel had.',
        (tester) async {
          await show(tester);
          await openSaveFromTeams(tester, 'Design pages');

          await tester.tap(inSaveTemplateSheet(chipSaying('kestrel')));
          await settle(tester);
          await tester.tap(itemSaying('Everywhere'));
          await settle(tester);
          await tapSave(tester);

          expect(backend.teamsSavedFrom.single, (
            ChatState.designPages.id,
            'design-pages',
            TemplatePlace.yours,
          ));
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open in kestrel, both its reviewers' chats ended, "
    "when you open Roles and teams from a new chat's Role and click Teams' +, "
    "then a new team's name field opens at once, with no menu, as no team runs (small-r4/p2 A).",
    (tester) async {
      final backend = TemplatesPage.backend(
        chats: [
          for (final chat in TemplatesPage.chats)
            chat.coordinator == ChatState.designPages.id
                ? chat.copyWith(hadTerminal: true)
                : chat,
        ],
      );
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      await openTeamsPlus(tester);

      expect(
        (
          fields: find
              .descendant(of: templateList, matching: find.byType(EditableText))
              .evaluate()
              .length,
          menus: itemSaying('Empty team').evaluate().length,
        ),
        (fields: 1, menus: 0),
      );
    },
  );

  testWidgets(
    "Given reduced motion, and Design pages open in kestrel with its two reviewers, "
    "when you pick it in Teams' +, "
    'then the frame its sheet opens in shows it whole.',
    (tester) async {
      setReducedMotion(tester);
      await showAgentsPage(
        tester,
        TemplatesPage.backend(),
        chat: ChatState.designPages.id,
      );
      await openTeamsPlus(tester);

      await tester.tap(itemSaying('Design pages'));
      await tester.pump();
      await tester.pump();
      final opened = grownOf(tester, saveTemplateSheet);
      await settle(tester);
      final whole = grownOf(tester, saveTemplateSheet);

      expect(opened, whole);
    },
  );

  testWidgets(
    'Given the phone at Home, with Design pages and its two reviewers, '
    "when you open Roles and teams from a new chat's Role, tap Teams' +, Design pages and Save, "
    "then its team is written as kestrel's design-pages (small-r4/p2 A).",
    (tester) async {
      final backend = TemplatesPage.backend();
      await showAgentsPageOnPhone(tester, backend);

      await openSaveFromTeams(tester, 'Design pages');
      await tapSave(tester);

      expect(backend.teamsSavedFrom.single, (
        ChatState.designPages.id,
        'design-pages',
        TemplatePlace.project,
      ));
    },
  );
}
