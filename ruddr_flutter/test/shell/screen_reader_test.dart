import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/theme_choice.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/chat_filter.dart' show openFilter;
import '../support/chat_menu.dart' hide rightClick;
import '../support/card_comes.dart' show openDesignPages;
import '../support/changes_fixtures.dart' show PageChanges;
import '../support/decision_fixtures.dart';
import '../support/desktop_reader.dart';
import '../support/fixtures.dart';
import '../support/go_to.dart' show pressCtrlK;
import '../support/machine.dart';
import '../support/machine_fixtures.dart' show MachinePage;
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/semantics.dart';
import '../support/reviews.dart';
import '../support/review_fixtures.dart';
import '../support/selection.dart' show dragAcross, rightClick;
import '../support/steps_heard.dart';
import '../support/templates.dart' show iconButtonSaying;
import 'agent_card_test.dart' show agentAvatar;
import 'new_project_test.dart' show nameField;
import 'not_sent_test.dart' show StillStarting, sendAndOpenIn;
import '../support/retry_fix.dart' show openRetryFix;
import 'post_issue_test.dart'
    show fidelityCard, kestrelOnGitHub, kestrelsNotes, openNotes, openPost;
import 'quick_note_test.dart' show openNoteDialog, titleField;
import 'read_selection_test.dart' show firstChange;
import 'theme_choice_test.dart' show pressThemeKey, startDesktopKeeping;
import 'whats_new_test.dart' show startWith;

void main() {
  readsSemantics();

  testWidgets('Given the desktop views with their normal controls, '
      'when each view is opened on its own, '
      'then each has readable content and its controls have names and roles.', (
    tester,
  ) async {
    final views = [
      ...desktopReaderViews,
      ...projectReaderViews.values,
      ...panelReaderViews.values,
    ];
    final issues = <String>[];

    for (final view in views) {
      await tester.pumpWidget(const SizedBox.shrink());
      await view.open(tester);
      final nodes = screenReaderNodes()
          .map((node) => node.getSemanticsData())
          .toList();
      if (view.finder().evaluate().isEmpty ||
          !nodes.any((node) => node.label.isNotEmpty)) {
        issues.add('${view.name} has no readable content');
      }
      for (final node in unnamedScreenControls(nodes)) {
        issues.add('${view.name}: $node');
      }
    }

    expect(projectReaderViews.keys, unorderedEquals(ProjectPage.values));
    expect(panelReaderViews.keys, unorderedEquals(PanelKind.values));
    expect(issues, isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets(
    "Given six steps at the foot of Search's chat, folded into the last one, "
    'when a screen reader opens them, '
    'then it hears an open button that says 6 steps, one for the first two, and one for each step that opens something.',
    (tester) async {
      await showDesktop(
        tester,
        searchAfter([
          readsFile('results.dart', minute: 11),
          readsFile('field.dart', minute: 12),
          readsFile('empty.dart', minute: 13),
          startsAgent(ChatState.retryFix.id, minute: 14),
          readsFile('history.dart', minute: 15),
          readsFile('rows.dart', minute: 16),
        ]),
      );
      await showChat(tester, ChatState.search.id);
      await settle(tester);

      await pressHeard(tester, 'rows.dart\nlib/src/search');

      expect(
        heardAs([
          '6 steps',
          '2 more',
          'empty.dart',
          'Started Retry fix',
          'history.dart',
          'rows.dart',
        ]),
        [
          ('6 steps', button: true, open: true),
          ('2 more', button: true, open: null),
          ('empty.dart', button: true, open: null),
          ('Started Retry fix', button: true, open: null),
          ('history.dart', button: true, open: null),
          ('rows.dart', button: true, open: null),
        ],
      );
    },
  );

  testWidgets(
    "Given its agent's words on the reviewer's mail open among the steps of Search's chat, "
    'when a screen reader folds them, '
    'then it hears a folded button by their first line, and none of the rest.',
    (tester) async {
      await showDesktop(
        tester,
        searchAfter([
          saysThere('reply', 'B, at both widths.', minute: 11),
          reviewerSays('approved: B.', minute: 12),
          saysThere(
            'words',
            'Both widths hold B.\n\nThe three suggestions stay.',
            minute: 13,
          ),
        ]),
      );
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await pressHeard(tester, 'Both widths hold B.');
      await pressHeard(tester, 'Both widths hold B.');

      await pressHeard(tester, 'Both widths hold B.');

      expect(heardAs(['Both widths hold B.']), [
        ('Both widths hold B.', button: true, open: false),
      ]);
      expect(
        screenReaderLabels(),
        isNot(contains('The three suggestions stay.')),
      );
    },
  );

  testWidgets('Given Search is in the desktop rail, '
      'when a screen reader opens the chat by its row, '
      'then the named row is a button and reports that it is selected.', (
    tester,
  ) async {
    await readerChat(tester, open: false);
    SemanticsNode row() => screenReaderNodes().singleWhere(
      (node) =>
          node.flagsCollection.isButton &&
          node.label.startsWith('Search, Larch'),
    );
    final before = row().getSemanticsData();
    final control = row();
    control.owner!.performAction(control.id, SemanticsAction.tap);
    await settle(tester);
    final after = row().getSemanticsData();

    expect(before.flagsCollection.isSelected, Tristate.isFalse);
    expect(before.label, startsWith('Search, Larch'));
    expect(after.flagsCollection.isSelected, Tristate.isTrue);
  });

  testWidgets(
    'Given the rail Find is open, '
    'when you enter Search and then close Find, '
    'then the field keeps its name while you type and stops being reachable as it closes.',
    (tester) async {
      await openReaderRailFind(tester);
      final field = find.byType(EditableText);

      await tester.enterText(field, 'Search');
      await settle(tester);
      final writing = screenReaderNodes()
          .singleWhere((node) => node.flagsCollection.isTextField)
          .getSemanticsData();
      await tester.tap(iconButtonSaying('Close Find'));
      await tester.pump();
      final closed = screenReaderNodes()
          .where((node) => node.flagsCollection.isTextField)
          .length;
      await settle(tester);

      expect(writing.label, 'Find');
      expect(writing.value, 'Search');
      expect(closed, 0);
    },
  );

  testWidgets('Given New project is open with a folder to name, '
      'when you enter Harbor tools in the name field, '
      'then the field still reads Name and gives the value Harbor tools.', (
    tester,
  ) async {
    await showDesktop(tester, ProjectOfYourOwn.backend());
    await openNewProject(tester);

    await tester.enterText(nameField, 'Harbor tools');
    await settle(tester);
    final field = screenReaderNodes().singleWhere(
      (node) =>
          node.flagsCollection.isTextField && node.value == 'Harbor tools',
    );

    expect(field.label, 'Name');
  });

  testWidgets('Given the desktop with a machine that says its figures, '
      'when Providers opens from the status bar, '
      'then a screen reader hears its title.', (tester) async {
    await showDesktop(tester, FakeBackend(machine: MachinePage.drawn));

    await openProvidersPanel(tester, claudeMark);

    expect(routeHeard(), 'Providers');
  });

  testWidgets('Given the desktop with a machine that says its figures, '
      'when Machine opens from the status bar, '
      'then a screen reader hears its title.', (tester) async {
    await showDesktop(tester, FakeBackend(machine: MachinePage.drawn));

    await openMachinePanel(tester, findGlyph(Glyphs.cpu));

    expect(routeHeard(), 'Machine');
  });

  testWidgets('Given Search is open, '
      "when its agent's card opens from its avatar, "
      'then a screen reader hears whose card it is.', (tester) async {
    await readerChat(tester, open: true);

    await tester.tap(agentAvatar);
    await settle(tester);

    expect(routeHeard(), startsWith('Search'));
  });

  testWidgets("Given the picker's review is open, "
      'when Go to opens on Ctrl K, '
      'then a screen reader hears Go to.', (tester) async {
    await startWithReview(tester, ReviewPage.backend());
    await openReviewDocked(tester);

    await pressCtrlK(tester);

    expect(routeHeard(), 'Go to');
  });

  testWidgets("Given the desktop's chats, "
      'when their filter opens, '
      'then a screen reader hears its title.', (tester) async {
    await showDesktop(tester, FakeBackend(chats: ChatState.atRest));

    await openFilter(tester);

    expect(routeHeard(), 'Projects');
  });

  testWidgets('Given Search is open with its More button, '
      'when its menu opens, which has no title, '
      'then a screen reader hears Menu.', (tester) async {
    await readerChat(tester, open: true);

    await tester.tap(headerMenu);
    await settle(tester);

    expect(routeHeard(), 'Menu');
  });

  testWidgets(
    'Given Providers is open, '
    'when Add a subscription opens in it, '
    'then a screen reader finds two fields to write in, Its name and Its token.',
    (tester) async {
      await openAddSubscription(tester);

      final fields = readerFields();

      expect(fields, hasLength(2));
      expect(fields.first.name, startsWith('Its name'));
      expect(fields.last.name, startsWith('Its token'));
      expect(fields.every((field) => field.tap), isTrue);
    },
  );

  testWidgets("Given a note in kestrel's Notes, its repository on GitHub, "
      'when Post as an issue opens on it, '
      'then a screen reader finds two fields to write in, Title and Text.', (
    tester,
  ) async {
    await openNotes(tester, kestrelsNotes(kestrelOnGitHub));

    await openPost(tester, fidelityCard);

    expect(readerFields(), [
      (name: 'Title', tap: true),
      (name: 'Text', tap: true),
    ]);
  });

  testWidgets('Given Search is open with its More button, '
      'when a screen reader activates More and then closes the menu, '
      'then only the menu is read while open and the chat returns afterward.', (
    tester,
  ) async {
    await readerChat(tester, open: true);

    final button = tester.getSemantics(headerMenu);
    button.owner!.performAction(button.id, SemanticsAction.tap);
    await settle(tester);
    final menu = screenReaderLabels();
    final namedRoute = screenReaderNodes().any(
      (node) => node.flagsCollection.scopesRoute && node.label == 'Menu',
    );
    await dismissReaderMenu(tester);
    final returned = screenReaderLabels();

    expect(button.flagsCollection.isButton, isTrue);
    expect(namedRoute, isTrue);
    expect(menu, readsScreen('Archive', hiding: ['Chats', 'Projects', 'More']));
    expect(returned, readsScreen('More', hiding: ['Archive']));
  });

  testWidgets('Given Search is in the rail with a context menu, '
      'when a screen reader invokes Open menu on the row, '
      'then the menu is reachable and the rail is silent.', (tester) async {
    await readerChat(tester, open: false);
    final row = screenReaderNodes().singleWhere(
      (node) =>
          node.flagsCollection.isButton &&
          node.label.startsWith('Search, Larch'),
    );

    final action = CustomSemanticsAction.getIdentifier(
      const CustomSemanticsAction(label: 'Open menu'),
    );
    row.owner!.performAction(row.id, SemanticsAction.customAction, action);
    await settle(tester);
    final labels = screenReaderLabels();

    expect(labels, readsScreen('Archive', hiding: ['Chats', 'Projects']));
  });

  testWidgets(
    'Given Search is open with its More menu, '
    'when you choose Delete…, '
    'then the dialog announces Delete Search? and the chat and menu are silent.',
    (tester) async {
      await readerChat(tester, open: true);

      await chooseInChatMenu(tester, 'Delete…');
      final nodes = screenReaderNodes().toList();

      expect(
        nodes
            .where((node) => node.flagsCollection.namesRoute)
            .map((node) => node.label),
        containsOnce('Delete Search?'),
      );
      expect(
        nodes.where((node) => node.role == SemanticsRole.dialog),
        hasLength(1),
      );
      expect(
        nodes.map((node) => node.label),
        readsScreen('Cancel', hiding: ['Archive', 'Chats', 'More']),
      );
    },
  );

  testWidgets(
    'Given Search is open on the desktop, '
    'when you open the quick-note dialog and type Tide tables as its title, '
    'then the reader hears New note and its title field while the chat is silent.',
    (tester) async {
      await readerChat(tester, open: true);

      await openNoteDialog(tester);
      await tester.enterText(titleField, 'Tide tables');
      await settle(tester);
      final nodes = screenReaderNodes().toList();

      expect(
        nodes.where((node) => node.role == SemanticsRole.dialog),
        hasLength(1),
      );
      expect(
        nodes
            .where((node) => node.flagsCollection.namesRoute)
            .map((node) => node.label),
        containsOnce('New note'),
      );
      expect(
        nodes.map((node) => node.label),
        readsScreen('Title (optional)', hiding: ['Chats', 'More']),
      );
      expect(
        nodes.singleWhere((node) => node.label == 'Title (optional)').value,
        'Tide tables',
      );
    },
  );

  testWidgets('Given the first change in What’s new is visible on the desktop, '
      'when you select its words and right-click them, '
      'then the reader hears Copy while the sheet underneath is silent.', (
    tester,
  ) async {
    await startWith(tester, PageChanges.afterReopen);

    await dragAcross(tester, from: firstChange, to: firstChange);
    await rightClick(tester, firstChange);
    final labels = screenReaderLabels();

    expect(
      labels,
      readsScreen(
        'Copy\nCtrl+C',
        hiding: ['All changes', PageChanges.bold.text],
      ),
    );
  });

  testWidgets('Given Retry fix is open with a normal message, '
      'when its agent asks for permission, '
      'then Allow? is live and the agent message is quiet.', (tester) async {
    final before = ChatState.retryFix.copyWith(approvals: const []);
    final backend = FakeBackend(
      chats: [before],
      threads: {before.id: FailedState.thread},
    );
    await showDesktop(tester, backend);
    await showChat(tester, before.id);

    await changeChat(tester, backend, before.id, (_) => FailedState.asking);
    await settle(tester);
    final live = screenReaderNodes()
        .where((node) => node.flagsCollection.isLiveRegion)
        .map((node) => node.label);

    expect(live, ['Allow?']);
  });

  testWidgets('Given Retry fix is open with its agent still starting, '
      'when the server refuses Both widths, please., '
      'then the reason is spoken as Not sent by the composer.', (tester) async {
    await openRetryFix(tester, StillStarting());

    await sendAndOpenIn(tester, 'Both widths, please.');
    final spoken = screenReaderNodes()
        .where((node) => node.flagsCollection.isLiveRegion)
        .map((node) => node.label);

    expect(
      spoken,
      containsOnce('Not sent · Still starting… nothing was typed.'),
    );
  });

  testWidgets('Given Design pages has decision P8 waiting on you, '
      'when its agent’s decision card is read in the chat, '
      'then the decision topic is announced as a live update.', (tester) async {
    await openDesignPages(
      tester,
      DecisionsPage.backend(
        threads: {
          DecisionsPage.designPages.id: [DecisionsPage.p8Card],
        },
      ),
    );
    final live = screenReaderNodes()
        .where((node) => node.flagsCollection.isLiveRegion)
        .map((node) => node.label);

    expect(live, containsOnce(startsWith('topic: Shell')));
  });

  testWidgets('Given the review of picker.dart with changed lines only, '
      'when a screen reader switches to the whole file, '
      'then the icon button reports its new toggle state and its tip.', (
    tester,
  ) async {
    await startWithReview(tester, ReviewPage.backend());
    await openReviewOnFile(tester, 'picker.dart');

    SemanticsNode wholeFile() => screenReaderNodes().singleWhere(
      (node) => node.flagsCollection.isButton && node.label == 'Whole file',
    );
    final button = wholeFile();
    final before = button.flagsCollection.isToggled;
    button.owner!.performAction(button.id, SemanticsAction.tap);
    await settle(tester);
    final after = wholeFile().getSemanticsData();

    expect(
      (before, after.flagsCollection.isToggled),
      (Tristate.isFalse, Tristate.isTrue),
    );
    expect(after.flagsCollection.isButton, isTrue);
    expect(after.tooltip, startsWith('Show only the changes'));
  });

  testWidgets('Given the desktop theme follows the system, '
      'when its keyboard control changes the theme, '
      'then the reader can hear Light theme once.', (tester) async {
    await startDesktopKeeping(tester, kept: ThemeChoice.auto);

    await pressThemeKey(tester, times: 1);
    final labels = screenReaderLabels();

    expect(labels, containsOnce('Light theme'));
  });
}
