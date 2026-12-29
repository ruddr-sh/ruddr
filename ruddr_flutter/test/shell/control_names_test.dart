import 'dart:ui' show CheckedState;

import 'package:flutter/semantics.dart' show SemanticsAction, SemanticsData;
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_pages.dart' show PagesFind;
import 'package:ruddr_flutter/src/shell/find_field.dart' show FindField;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../support/agents_page_fixtures.dart';
import '../support/chat_menu.dart' show showAgentsPage;
import '../support/chat_terminals.dart' show openTerminals, startOnTerminals;
import '../support/fixtures.dart' show ChatState;
import '../support/machine.dart' show showDesktop;
import '../support/motion.dart' show settle;
import '../support/pages.dart' show letPageSettle;
import '../support/project_terminals.dart' show FieldNotebookTerminals;
import '../support/rail_find.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/templates.dart' show openNewTeam;
import '../support/thread_fixtures.dart' show Threaded;
import '../support/threads.dart' show showThreads;
import 'view_header_find_test.dart' show openViewIn, wordsIn;

// What a button says to a screen reader is its own, wherever it stands: the ×
// of a search is heard by its name beside the field it clears, and what its
// tip or its choice adds to a control is heard with it (A595), wherever the
// tip stands round it, and never with what's beside it (A629).

/// What a screen reader hears of the one thing whose name begins with
/// [name], all that's joined to it included.
SemanticsData heardAs(String name) => screenReaderNodes()
    .map((node) => node.getSemanticsData())
    .singleWhere((heard) => heard.label.startsWith(name));

/// The name of each thing a screen reader hears the tip [words] of.
List<String> heardWithTip(String words) => [
  for (final node in screenReaderNodes())
    if (node.getSemanticsData() case final heard
        when heard.tooltip.startsWith(words))
      heard.label,
];

void main() {
  readsSemantics();

  testWidgets(
    'Given Search in the rail on the desktop, '
    'when the window shows, '
    'then a screen reader hears how long to hold Pause all with Pause all, and of nothing beside it (A629).',
    (tester) async {
      await showDesktop(tester, FakeBackend(chats: [ChatState.search]));
      await settle(tester);

      expect(heardWithTip('Hold for a second to pause every agent'), [
        'Pause all',
      ]);
    },
  );

  testWidgets(
    "Given bash running beside Field notebook's chat on the desktop, "
    "when the chat's Terminals open, "
    "then a screen reader hears Send's key with Send, and of nothing beside it (A629).",
    (tester) async {
      await startOnTerminals(
        tester,
        FieldNotebookTerminals.backend([FieldNotebookTerminals.bash]),
        chat: FieldNotebookTerminals.bash.chat,
      );

      await openTerminals(tester);

      expect(heardWithTip('Send · a right-click stages it'), ['Send']);
    },
  );

  testWidgets('Given the template Small team, yours, on the desktop, '
      'when New team opens on it, '
      'then a screen reader hears its chip by its own words alone (A629).', (
    tester,
  ) async {
    await showDesktop(tester, TemplatesPage.backend());

    await openNewTeam(tester, 'Small team');

    expect(heardAs('Small team').label, 'Small team\nyours');
  });

  testWidgets(
    'Given a chat with threads on the desktop, '
    'when its Threads open, '
    "then a screen reader hears a new thread's title by its own words alone (A629).",
    (tester) async {
      await showThreads(tester, Threaded.backend());

      expect(heardAs('Title').label, 'Title (optional)');
    },
  );

  testWidgets("Given 'sync' typed in the rail's Find on the desktop, "
      'when a screen reader taps Close Find by its name, '
      'then Find is gone (A595).', (tester) async {
    await showAgentsPage(
      tester,
      AgentsPage.backend(),
      chat: ChatState.designPages.id,
    );
    await clickRailGlass(tester);
    await typeInRailFind(tester, 'sync');

    await doByName(tester, FindField.closeLabel);

    expect(railFind, findsNothing);
  });

  testWidgets(
    "Given 'state' typed in Find over kestrel's Pages on the desktop, "
    'when a screen reader taps Clear by its name, '
    'then Find is empty (A595).',
    (tester) async {
      await openViewIn(tester, ProjectPage.pages, width: 1280);
      final words = wordsIn(find.byType(PagesFind));
      await tester.enterText(words, 'state');
      await letPageSettle(tester);

      await doByName(tester, FindField.clearLabel);

      expect(tester.widget<EditableText>(words).controller.text, isEmpty);
    },
  );

  testWidgets(
    "Given the picker's review given the window on the desktop, a commit in it since your last review, "
    'when Commits is clicked, '
    'then a screen reader hears All changes as the choice made, and taps it there (A595).',
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(
              seenHead: ReviewPage.first,
              since: [ReviewPage.second],
              seenAt: ReviewPage.seenAt,
              seen: [ReviewPage.seenAfterFirst],
            ),
          ),
        ),
      );
      await openReviewExpanded(tester);

      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);

      final choice = heardAs('All changes');
      expect(
        (checked: choice.flagsCollection.isChecked, taps: _taps(choice)),
        (checked: CheckedState.isTrue, taps: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review on the desktop, "
    'when it opens given the window, '
    "then a screen reader hears Mark and go to the next's key with its name, on what it taps (A595).",
    (tester) async {
      await startWithReview(tester, ReviewPage.backend());

      await openReviewExpanded(tester);

      final mark = heardAs('Mark and go to the next');
      expect(
        (key: mark.tooltip.contains('Space'), taps: _taps(mark)),
        (key: true, taps: true),
      );
    },
  );
}

bool _taps(SemanticsData data) => data.hasAction(SemanticsAction.tap);
