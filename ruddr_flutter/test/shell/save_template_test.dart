import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/role.dart';

import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayLine;

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/templates.dart';
import '../support/buttons.dart';

// Save as a template (A97; agents.md, *A chat's menu*): a coordinator's
// menu, from its row, its header and the phone's ⋮, writes its team as a
// team template, the project's own or yours, in a sheet as Delete's.

/// Right-clicks the rail's row of the chat named [name], and lets its menu
/// open.
Future<void> openRowMenu(WidgetTester tester, String name) async {
  await rightClick(tester, railRowOf(name), at: const Offset(200, 20));
  await settle(tester);
}

/// Opens Save as a template's sheet from the row's menu of the chat named
/// [name], and lets it grow in.
Future<void> openSaveFromRow(WidgetTester tester, String name) async {
  await openRowMenu(tester, name);
  await tester.tap(menuItem('Save as a template…'));
  await settle(tester);
}

/// Taps Save in Save as a template's sheet, and lets what it moves end.
Future<void> tapSave(WidgetTester tester) async {
  await tester.tap(inSaveTemplateSheet(buttonSaying('Save')));
  await settle(tester);
}

/// Opens Save as a template's sheet from Design pages' row, and taps Save
/// while [backend] reads the templates its taken names come from, which
/// answers once [read] completes.
Future<void> saveWhileRead(
  WidgetTester tester,
  FakeBackend backend,
  Completer<void> read,
) async {
  await openSaveFromRow(tester, 'Design pages');
  backend.teamListsWait.add(read.future);
  await tester.tap(inSaveTemplateSheet(buttonSaying('Save')));
  await deliver(tester);
}

/// Chooses Everywhere by the place's chip of Save as a template's sheet.
Future<void> chooseEverywhere(WidgetTester tester) async {
  await tester.tap(inSaveTemplateSheet(chipSaying('herdr')));
  await settle(tester);
  await tester.tap(itemSaying('Everywhere'));
  await settle(tester);
}

void main() {
  group(
    "Given Design pages open in herdr, with its two reviewers and page 17's roles and team templates,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TemplatesPage.backend());

      Future<void> show(WidgetTester tester) =>
          showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      testWidgets(
        "when you choose Save as a template… in Design pages' row's menu, "
        'then its Save stands on the ink with round ends, as Send.',
        (tester) async {
          await show(tester);

          await openSaveFromRow(tester, 'Design pages');

          final save = inSaveTemplateSheet(buttonSaying('Save'));
          expect(faceOf(tester, save), inkFace(paletteOf(tester, save)));
        },
      );

      testWidgets("when you right-click Design pages' row, "
          'then its menu holds Save as a template… right after Rename.', (
        tester,
      ) async {
        await show(tester);

        await openRowMenu(tester, 'Design pages');

        expect(
          menuOf(tester),
          'New thread, New page, Rename, Save as a template…, Start fresh, Review its work, —, Archive, Delete…',
        );
      });

      testWidgets(
        "when you choose Save as a template… in Design pages' row's menu, "
        "then its sheet asks for herdr's own, the team's name in its field, selected.",
        (tester) async {
          await show(tester);

          await openSaveFromRow(tester, 'Design pages');

          final field = tester.widget<EditableText>(templateNameField);
          expect(
            (
              place: inSaveTemplateSheet(chipSaying('herdr')).evaluate().length,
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
        "when you choose Save as a template… in Design pages' row's menu and Save, "
        "then its team is written as herdr's design-pages, and the sheet closes.",
        (tester) async {
          await show(tester);
          await openSaveFromRow(tester, 'Design pages');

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

      testWidgets(
        "when you choose Save as a template… in its header's menu and press Enter, "
        "then its team is written as herdr's design-pages.",
        (tester) async {
          await show(tester);
          await chooseInChatMenu(tester, 'Save as a template…');

          await tester.testTextInput.receiveAction(TextInputAction.done);
          await settle(tester);

          expect(backend.teamsSavedFrom.single, (
            ChatState.designPages.id,
            'design-pages',
            TemplatePlace.project,
          ));
        },
      );

      testWidgets(
        "when you choose Save as a template… in its header's menu, Everywhere by its place's chip, and Save, "
        'then its team is written as yours, design-pages.',
        (tester) async {
          await show(tester);
          await chooseInChatMenu(tester, 'Save as a template…');

          await tester.tap(inSaveTemplateSheet(chipSaying('herdr')));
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

      testWidgets(
        "when you open Roles and teams from a new chat's Role, choose Save as a template… in Design pages' row's menu and Save, "
        "then Roles and teams lists Design pages among herdr's teams.",
        (tester) async {
          await show(tester);
          await openRolesAndTeams(tester);

          await openSaveFromRow(tester, 'Design pages');
          await tapSave(tester);

          expect(
            rolesListOf(
              tester,
            ).skipWhile((words) => words != 'TEAMS').join(' | '),
            'TEAMS | herdr | Build team | 7 | Design pages | 3 | '
            'Everywhere | Small team | 3',
          );
        },
      );

      testWidgets(
        "when you save Design pages as a template from its row's menu and then pick Build team in a new chat's Role and New team's From chip, "
        "then its menu offers Design pages beside herdr's Build team.",
        (tester) async {
          await show(tester);
          await openSaveFromRow(tester, 'Design pages');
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
        "when you choose Save as a template… in its row's menu, write Design/pages and Save, "
        'then the sheet stays, saying what a name holds, with nothing written.',
        (tester) async {
          await show(tester);
          await openSaveFromRow(tester, 'Design pages');

          await tester.enterText(templateNameField, 'Design/pages');
          await tapSave(tester);

          expect(
            (
              words: inSaveTemplateSheet(
                find.text('Letters, digits, - and _, up to 32'),
              ).evaluate().length,
              saved: backend.teamsSavedFrom.length,
            ),
            (words: 1, saved: 0),
          );
        },
      );

      testWidgets(
        "when you choose Save as a template… in its row's menu and Cancel, "
        'then the sheet closes with nothing written.',
        (tester) async {
          await show(tester);
          await openSaveFromRow(tester, 'Design pages');

          await tester.tap(inSaveTemplateSheet(buttonSaying('Cancel')));
          await settle(tester);

          expect(
            (
              sheets: saveTemplateSheet.evaluate().length,
              saved: backend.teamsSavedFrom.length,
            ),
            (sheets: 0, saved: 0),
          );
        },
      );

      testWidgets(
        "when you choose Save as a template… in its row's menu, Save while its templates are read, and 600 ms pass, "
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
        "when you choose Save as a template… in its row's menu, Save while its templates are read, Cancel, and the read answers as the sheet folds, "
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
        "when you choose Save as a template… in its row's menu, Save while its templates are read, press Escape, and the read answers as the sheet folds, "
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
        "when you choose Save as a template… in its row's menu, Save while its templates are read, write Another team, choose Everywhere, and the read answers, "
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
        "when you choose Save as a template… in its row's menu, Save while its templates are read, write Another team, choose Everywhere, Save again, and the first read answers, "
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
        "when you open app-reviewer, its member, and its header's menu, "
        'then the menu holds no Save as a template….',
        (tester) async {
          await show(tester);
          await showChat(tester, TemplatesPage.appReviewer.id);

          await tester.tap(headerMenu);
          await settle(tester);

          expect(menuItem('Save as a template…'), findsNothing);
        },
      );

      testWidgets("when you right-click Triage's row, a chat with no members, "
          'then its menu holds no Save as a template….', (tester) async {
        await show(tester);

        await openRowMenu(tester, 'Triage');

        expect(
          menuOf(tester),
          'New thread, New page, Rename, Start fresh, Review its work, —, Archive, Delete…',
        );
      });

      testWidgets(
        "when you choose Save as a template… in Design pages' row's menu and half a short motion passes, "
        'then its sheet is growing in, part of it drawn.',
        (tester) async {
          await show(tester);
          await openRowMenu(tester, 'Design pages');

          await tester.tap(menuItem('Save as a template…'));
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final growing = grownOf(tester, saveTemplateSheet);
          await settle(tester);
          final whole = grownOf(tester, saveTemplateSheet);

          expect(growing > 0 && growing < whole, isTrue);
        },
      );

      testWidgets(
        "when you choose Save as a template… in Design pages' row's menu and motion.md's limit passes, "
        'then its sheet stands whole.',
        (tester) async {
          await show(tester);
          await openRowMenu(tester, 'Design pages');

          await tester.tap(menuItem('Save as a template…'));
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
    "Given Design pages open in herdr, whose own team templates hold design-pages already,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = TemplatesPage.backend();
        backend.projectTeams[Projects.herdr.id]!.add(
          TemplatesPage.smallTeam.copyWith(
            name: 'design-pages',
            place: TemplatePlace.project,
            path: '${Projects.herdr.folder}/.agents/teams/design-pages.md',
          ),
        );
      });

      Future<void> show(WidgetTester tester) =>
          showAgentsPage(tester, backend, chat: ChatState.designPages.id);

      testWidgets(
        "when you choose Save as a template… in Design pages' row's menu and Save, "
        'then the sheet stays, saying herdr has a team template by that name, with nothing written.',
        (tester) async {
          await show(tester);
          await openSaveFromRow(tester, 'Design pages');

          await tapSave(tester);

          expect(
            (
              words: inSaveTemplateSheet(
                find.text('herdr has a team template by that name'),
              ).evaluate().length,
              saved: backend.teamsSavedFrom.length,
            ),
            (words: 1, saved: 0),
          );
        },
      );

      testWidgets(
        "when you choose Save as a template… in Design pages' row's menu, Save, and then write design-pages-2, "
        'then what the sheet said is gone.',
        (tester) async {
          await show(tester);
          await openSaveFromRow(tester, 'Design pages');
          await tapSave(tester);

          await tester.enterText(templateNameField, 'design-pages-2');
          await settle(tester);

          expect(
            inSaveTemplateSheet(
              find.text('herdr has a team template by that name'),
            ),
            findsNothing,
          );
        },
      );

      testWidgets(
        "when you choose Save as a template… in Design pages' row's menu, Everywhere by its place's chip, and Save, "
        'then its team is written as yours, design-pages, which only herdr had.',
        (tester) async {
          await show(tester);
          await openSaveFromRow(tester, 'Design pages');

          await tester.tap(inSaveTemplateSheet(chipSaying('herdr')));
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
    "Given Design pages open in herdr, both its reviewers' chats ended, "
    "when you right-click Design pages' row, "
    'then its menu holds no Save as a template….',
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

      await openRowMenu(tester, 'Design pages');

      expect(menuItem('Save as a template…'), findsNothing);
    },
  );

  testWidgets(
    "Given reduced motion, and Design pages open in herdr with its two reviewers, "
    "when you choose Save as a template… in its row's menu, "
    'then the frame its sheet opens in shows it whole.',
    (tester) async {
      setReducedMotion(tester);
      await showAgentsPage(
        tester,
        TemplatesPage.backend(),
        chat: ChatState.designPages.id,
      );
      await openRowMenu(tester, 'Design pages');

      await tester.tap(menuItem('Save as a template…'));
      await tester.pump();
      await tester.pump();
      final opened = grownOf(tester, saveTemplateSheet);
      await settle(tester);
      final whole = grownOf(tester, saveTemplateSheet);

      expect(opened, whole);
    },
  );

  testWidgets('Given Design pages open on the phone, with its two reviewers, '
      'when you tap ⋮, Save as a template… and Save, '
      "then its team is written as herdr's design-pages.", (tester) async {
    final backend = TemplatesPage.backend();
    await showAgentsPageOnPhone(
      tester,
      backend,
      chat: ChatState.designPages.id,
    );

    await chooseInChatMenu(tester, 'Save as a template…');
    await tapSave(tester);

    expect(backend.teamsSavedFrom.single, (
      ChatState.designPages.id,
      'design-pages',
      TemplatePlace.project,
    ));
  });
}
