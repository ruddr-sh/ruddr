import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:ruddr_flutter/src/shell/new_project.dart';

import '../shell/notes_test.dart' as notes;
import '../shell/page_docked_test.dart' show n4Row;
import '../shell/page_margin_test.dart' show webWith;
import '../shell/page_one_margin_test.dart' show marginBackend;
import '../shell/post_issue_test.dart'
    show actionIn, fieldOf, kestrelOnGitHub, kestrelsNotes;
import '../shell/projects_rail_test.dart' show viewLink;
import '../shell/quick_note_test.dart'
    show notesBackend, openNoteDialog, titleField;
import '../support/agents_page_fixtures.dart' show TemplatesPage;
import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pair_with_pc.dart';
import '../support/phone_decision.dart' show decisionField, showPhoneDecision;
import '../support/phone_decision_fixtures.dart';
import '../support/templates.dart';
import '../support/threads.dart' show newThreadBox;
import '../support/phone.dart';
import '../support/semantics.dart' show readsSemantics;
import 'notes_list_test.dart' show openNotesOnPhone;
import 'page_notes_test.dart' show inSheet, n1OnPhone, n4OnPhone;
import 'pair_with_pc_test.dart' show phoneKeepingNothing;
import 'roles_screen_test.dart'
    show openNewChatsRoleIn, rolesScreen, templateScreen, on, yourReviewer;

const _phones = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});
final _android = TargetPlatformVariant.only(TargetPlatform.android);

Future<void> _openChat(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));
  await showChat(tester, ChatState.search.id);
}

Object? _capitalization(WidgetTester tester) =>
    tester.testTextInput.setClientArgs?['textCapitalization'];

Future<void> _openPairingFields(WidgetTester tester) async {
  await showPairingPhone(
    tester,
    phoneKeepingNothing(),
    scanner: StillScanner(),
  );
  await tapAndSlide(tester, find.text('Scan the code'));
  await tapAndSlide(tester, find.text('Type it instead'));
}

void main() {
  readsSemantics();

  testWidgets('Given a chat on a phone, '
      'when you put the caret in its empty message box, '
      'then the keyboard is asked to capitalize sentences.', (tester) async {
    await _openChat(tester);

    await tester.showKeyboard(composerField);

    expect(_capitalization(tester), 'TextCapitalization.sentences');
  }, variant: _phones);

  testWidgets(
    'Given a phone chat with its message keyboard open, '
    'when you type /review, '
    'then the keyboard keeps the same input connection and sentence capitalization.',
    (tester) async {
      await _openChat(tester);
      await tester.showKeyboard(composerField);
      tester.testTextInput.log.clear();

      tester.testTextInput.enterText('/review');
      await tester.pump();

      expect(
        tester.testTextInput.log.map((call) => call.method),
        isNot(
          contains(
            anyOf(
              'TextInput.setClient',
              'TextInput.clearClient',
              'TextInput.hide',
            ),
          ),
        ),
      );
      expect(_capitalization(tester), 'TextCapitalization.sentences');
      expect(tester.testTextInput.isVisible, isTrue);
      expect(
        tester.widget<EditableText>(composerField).controller.text,
        '/review',
      );
    },
    variant: _phones,
  );

  testWidgets('Given a chat open on a phone, '
      'when you choose New thread and focus its title, '
      'then the keyboard is asked to capitalize sentences.', (tester) async {
    await _openChat(tester);

    await chooseInChatMenu(tester, 'New thread');
    await tester.showKeyboard(
      find
          .descendant(of: newThreadBox, matching: find.byType(EditableText))
          .first,
    );

    expect(_capitalization(tester), 'TextCapitalization.sentences');
  }, variant: _phones);

  testWidgets("Given kestrel's Notes open on a phone, "
      'when you add a note, '
      'then the keyboard is asked to capitalize sentences.', (tester) async {
    await openNotesOnPhone(tester, notesBackend());

    await tester.tap(notesPlus);
    await settle(tester);

    expect(_capitalization(tester), 'TextCapitalization.sentences');
  }, variant: _phones);

  testWidgets('Given the desktop app on a chat, '
      'when you open the New note dialog and focus its title, '
      'then the keyboard is asked for no sentence capitalization.', (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: notesBackend(), frame: FakeFrame());
    await showChat(tester, ChatState.search.id);

    await openNoteDialog(tester);
    await tester.showKeyboard(titleField);

    expect(_capitalization(tester), 'TextCapitalization.none');
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  group(
    "Given kestrel's first note open on a phone to post as a GitHub issue,",
    () {
      Future<void> openIssue(WidgetTester tester) async {
        await openNotesOnPhone(tester, kestrelsNotes(kestrelOnGitHub));
        final card = notes.noteCard(NotesState.notes.first.title);
        await tester.tap(notes.textField(card));
        await settle(tester);
        await tester.tap(actionIn(card, 'Post as an issue'));
        await settle(tester);
      }

      testWidgets('when you focus the issue title, '
          'then the keyboard is asked to capitalize sentences.', (
        tester,
      ) async {
        await openIssue(tester);

        await tester.showKeyboard(fieldOf('Title'));

        expect(_capitalization(tester), 'TextCapitalization.sentences');
      }, variant: _phones);

      testWidgets('when you focus the issue text, '
          'then the keyboard is asked to capitalize sentences.', (
        tester,
      ) async {
        await openIssue(tester);

        await tester.showKeyboard(fieldOf('Text'));

        expect(_capitalization(tester), 'TextCapitalization.sentences');
      }, variant: _phones);
    },
  );

  testWidgets('Given the reviewer role on a phone with instructions, '
      'when you open its instructions for editing, '
      'then the keyboard is asked to capitalize sentences.', (tester) async {
    await openNewChatsRoleIn(
      tester,
      TemplatesPage.backend(bodies: {yourReviewer: TemplatesPage.reviewerBody}),
      project: Projects.pebbleSync.name,
    );
    await pickInRole(tester, 'Roles and teams…');
    await tester.tap(on(rolesScreen, find.text('reviewer')));
    await settle(tester);

    await tester.tap(on(templateScreen, find.text('Edit')));
    await settle(tester);

    expect(_capitalization(tester), 'TextCapitalization.sentences');
  }, variant: _phones);

  testWidgets('Given decision P13 waiting on you on a phone, '
      'when you focus its message box, '
      'then the keyboard is asked to capitalize sentences.', (tester) async {
    await showPhoneDecision(
      tester,
      PhoneDecisionPage.backend(decisions: PhoneDecisionPage.p13Alone),
      PhoneDecisionPage.p13.id,
    );

    await tester.showKeyboard(decisionField);

    expect(_capitalization(tester), 'TextCapitalization.sentences');
  }, variant: _phones);

  testWidgets("Given the decisions page's note n4 open on a phone, "
      'when you focus its reply box, '
      'then the keyboard is asked to capitalize sentences.', (tester) async {
    await startPhoneWithPage(
      tester,
      marginBackend(),
      webWith(n4: n4OnPhone, n1: n1OnPhone),
    );
    await showChat(tester, PagesPage.chat.id);
    await tester.tap(find.text('Open page'));
    await letPageSettle(tester);
    await backToTheList(tester);
    await tester.tap(n4Row);
    await letPageSettle(tester);

    await tester.showKeyboard(inSheet(find.byType(EditableText)));

    expect(_capitalization(tester), 'TextCapitalization.sentences');
  }, variant: _phones);

  testWidgets('Given a chat open on a phone, '
      'when you open Rename, '
      'then its name field asks for no sentence capitalization.', (
    tester,
  ) async {
    await _openChat(tester);

    await chooseInChatMenu(tester, 'Rename');
    final name = find.descendant(
      of: find.byType(NameField),
      matching: find.byType(EditableText),
    );
    await tester.showKeyboard(name);

    expect(_capitalization(tester), 'TextCapitalization.none');
  }, variant: _android);

  testWidgets('Given the phone on Projects with no folders to offer, '
      'when you open New project and focus its path, '
      'then the folder field asks for no sentence capitalization.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: ProjectOfYourOwn.backend(folders: const []));
    await tester.tap(viewLink('Projects'));
    await settle(tester);

    await tester.tap(plusButton);
    await settle(tester);
    final path = find.descendant(
      of: find.byType(NewProjectSheet),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is EditableText &&
            widget.focusNode.debugLabel == 'Folder path',
      ),
    );
    await tester.showKeyboard(path);

    expect(_capitalization(tester), 'TextCapitalization.none');
  }, variant: _android);

  testWidgets('Given a phone pairing by hand, '
      'when you focus Address, '
      'then the address keyboard asks for no sentence capitalization.', (
    tester,
  ) async {
    await _openPairingFields(tester);

    await tester.showKeyboard(typedField('Address'));

    expect(_capitalization(tester), 'TextCapitalization.none');
  }, variant: _android);

  testWidgets('Given a phone pairing by hand, '
      'when you focus Code, '
      'then the code keyboard asks for capitals for each character.', (
    tester,
  ) async {
    await _openPairingFields(tester);

    await tester.showKeyboard(typedField('Code'));

    expect(_capitalization(tester), 'TextCapitalization.characters');
  }, variant: _android);
}
