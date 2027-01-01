import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/page.dart' show PageEntry;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueBox;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show BoxSwitch;
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import '../support/app.dart';
import '../support/ask_fields.dart' show askFieldIn;
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' hide wordsIn;
import '../support/fixtures.dart';
import '../support/issue_threads.dart';
import '../support/mentions.dart' show linesListed, mentionList, namesListed;
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart' show issueGlance, startOnHarbor;
import '../support/pull_review_fixtures.dart' show PullReview;
import '../support/pull_reviews.dart' show inPostSheet, openPostSheet;
import '../support/quiet_fixtures.dart' show QuietPage;
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/shortcuts.dart';
import '../support/state_strip.dart' show inState;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'answer_lost_test.dart' show openS25;
import 'decision_field_test.dart' show takenBy;
import 'feedback_test.dart'
    show openSendFeedback, quoteField, sendIt, wordsField;
import 'notes_test.dart' show kestrelsNotes, noteCard, textField;
import 'page_pane_test.dart' show pageWords, ruleClicked;
import 'quick_note_test.dart' show noteBox, notesOn, openNoteDialog, startWith;
import 'review_notes_test.dart' show ctrlClick, line42;

// Every box is the one composer, and lists by where it stands (L640;
// shortcuts.md, *Whose lists*): `$` the skills of the agent its words are
// for, `#` its project's files and `@` the agents, whichever box it is.
// Enter picks from the list and sends nothing; Escape closes the list, and
// Enter then sends what you typed. A chat's own box is box_lists_test's, and
// a file's note, which picks who answers it, box_lists_notes_test's.

/// The file each scenario's project holds.
const greeting = 'lib/greeting.dart';

/// Starts on Design pages' page v1, and clicks its rule to note it.
Future<void> composeOnTheRule(WidgetTester tester, FakeBackend backend) async {
  final web = FakePageWeb();
  await startWithPage(tester, backend, web, frame: FakeFrame());
  await openPageIn(tester);
  web.shown.tell(ruleClicked());
  await letPageSettle(tester);
}

/// What the notes and writes the server took on pages say.
List<String?> notesTaken(FakeBackend backend) => [
  for (final (_, PageEntry(:words)) in backend.pageNotes) words,
];

/// What [field] holds.
String heldBy(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(field).controller.text;

/// The box's field of harbor's #6150 at a glance.
Finder get glanceField => find.descendant(
  of: find.descendant(of: issueGlance, matching: find.byType(IssueBox)),
  matching: find.byType(EditableText),
);

/// Ask an agent's box's field.
Finder get askField => askFieldIn(askSheet);

void main() {
  readsSemantics();

  group(
    "Given P8 of Design pages open in the side panel, whose agent lists simplify, and lib/greeting.dart in its project,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = DecisionsPage.backend()
          ..shortcuts = {DecisionsPage.p8.chat: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.kestrel, greeting);
      });

      testWidgets('when #greet is written in its box and Enter pressed, '
          'then the file is picked and no note goes.', (tester) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          frame: FakeFrame(),
        );

        await typeIn(tester, decisionWords, '#greet');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, decisionWords), ['#$greeting']);
        expect(takenBy(backend), isEmpty);
      });

      testWidgets(r'when $simp is written in its box and Enter pressed, '
          'then the skill is picked and no note goes.', (tester) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          frame: FakeFrame(),
        );

        await typeIn(tester, decisionWords, r'$simp');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, decisionWords), [r'$simplify']);
        expect(takenBy(backend), isEmpty);
      });

      testWidgets('when @Sear is written in its box and Enter pressed, '
          'then Search is mentioned and no note goes.', (tester) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          frame: FakeFrame(),
        );

        await typeIn(tester, decisionWords, '@Sear');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(mentionsIn(tester, decisionWords), ['Search']);
        expect(takenBy(backend), isEmpty);
      });

      testWidgets(
        'when #greet is written in its box, and Escape then Enter pressed, '
        'then the note goes as it was typed.',
        (tester) async {
          await showDecision(
            tester,
            backend,
            DecisionsPage.p8.id,
            frame: FakeFrame(),
          );

          await typeIn(tester, decisionWords, '#greet');
          await pressIn(tester, LogicalKeyboardKey.escape);
          await pressIn(tester, LogicalKeyboardKey.enter);

          expect([for (final each in takenBy(backend)) each.last], ['#greet']);
        },
      );

      testWidgets(
        'when Docked, with Pop out is picked, #greet written in its box and Enter pressed, '
        'then the file is picked and no answer goes.',
        (tester) async {
          await showDecision(
            tester,
            backend,
            DecisionsPage.p8.id,
            frame: FakeFrame(),
          );
          await tester.tap(inPanel(find.text('Docked, with Pop out')));
          await settle(tester);

          await typeIn(tester, decisionWords, '#greet');
          await pressIn(tester, LogicalKeyboardKey.enter);

          expect(picksIn(tester, decisionWords), ['#$greeting']);
          expect(takenBy(backend), isEmpty);
        },
      );
    },
  );

  group(
    "Given Round 2's state open, its S25 unfolded, whose agent lists simplify, and lib/greeting.dart in its project,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = QuietPage.backend(
          chats: QuietPage.alone(QuietPage.chatsAtRest),
        )..shortcuts = {QuietPage.round2.id: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.kestrel, greeting);
      });

      testWidgets(
        "when #greet is written in the block's box and Enter pressed, "
        'then the file is picked and no question goes.',
        (tester) async {
          await openS25(tester, backend, overrides: const []);
          final field = inState(find.byType(EditableText));

          await typeIn(tester, field, '#greet');
          await pressIn(tester, LogicalKeyboardKey.enter);

          expect(picksIn(tester, field), ['#$greeting']);
          expect(backend.questions, isEmpty);
        },
      );

      testWidgets(
        r"when $simp is written in the block's box and Enter pressed, "
        'then the skill is picked and no question goes.',
        (tester) async {
          await openS25(tester, backend, overrides: const []);
          final field = inState(find.byType(EditableText));

          await typeIn(tester, field, r'$simp');
          await pressIn(tester, LogicalKeyboardKey.enter);

          expect(picksIn(tester, field), [r'$simplify']);
          expect(backend.questions, isEmpty);
        },
      );

      testWidgets("when @Sear is written in the block's box and Enter pressed, "
          'then Search is mentioned and no question goes.', (tester) async {
        await openS25(tester, backend, overrides: const []);
        final field = inState(find.byType(EditableText));

        await typeIn(tester, field, '@Sear');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(mentionsIn(tester, field), ['Search']);
        expect(backend.questions, isEmpty);
      });

      testWidgets(
        "when #greet is written in the block's box, and Escape then Enter pressed, "
        'then the question goes as it was typed.',
        (tester) async {
          await openS25(tester, backend, overrides: const []);

          await typeIn(tester, inState(find.byType(EditableText)), '#greet');
          await pressIn(tester, LogicalKeyboardKey.escape);
          await pressIn(tester, LogicalKeyboardKey.enter);

          expect(
            [for (final (_, _, asked) in backend.questions) asked.text],
            ['#greet'],
          );
        },
      );
    },
  );

  group(
    "Given a new note open on the rule of Design pages' page, whose agent lists simplify, and lib/greeting.dart in its project,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend()
          ..shortcuts = {PagesPage.chat.id: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.kestrel, greeting);
      });

      testWidgets('when #greet is written in it and Enter pressed, '
          'then the file is picked and no note goes.', (tester) async {
        await composeOnTheRule(tester, backend);

        await typeIn(tester, pageWords, '#greet');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, pageWords), ['#$greeting']);
        expect(notesTaken(backend), isEmpty);
      });

      testWidgets(r'when $simp is written in it and Enter pressed, '
          'then the skill is picked and no note goes.', (tester) async {
        await composeOnTheRule(tester, backend);

        await typeIn(tester, pageWords, r'$simp');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, pageWords), [r'$simplify']);
        expect(notesTaken(backend), isEmpty);
      });

      testWidgets('when @Sear is written in it and Enter pressed, '
          'then Search is mentioned and no note goes.', (tester) async {
        await composeOnTheRule(tester, backend);

        await typeIn(tester, pageWords, '@Sear');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(mentionsIn(tester, pageWords), ['Search']);
        expect(notesTaken(backend), isEmpty);
      });

      testWidgets(
        'when #greet is written in it, and Escape then Enter pressed, '
        'then the note goes as it was typed.',
        (tester) async {
          await composeOnTheRule(tester, backend);

          await typeIn(tester, pageWords, '#greet');
          await pressIn(tester, LogicalKeyboardKey.escape);
          await pressIn(tester, LogicalKeyboardKey.enter);

          expect(notesTaken(backend), ['#greet']);
        },
      );
    },
  );

  group(
    "Given your answered note's thread open beside Design pages' page, whose agent lists simplify, and lib/greeting.dart in its project,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p9],
        )..shortcuts = {PagesPage.chat.id: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.kestrel, greeting);
      });

      testWidgets('when #greet is written in its box and Enter pressed, '
          'then the file is picked and no reply goes.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb(), frame: FakeFrame());
        await openPageIn(tester, shows: const PageNoteShows('n1'));

        await typeIn(tester, pageWords, '#greet');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, pageWords), ['#$greeting']);
        expect(notesTaken(backend), isEmpty);
      });

      testWidgets(r'when $simp is written in its box and Enter pressed, '
          'then the skill is picked and no reply goes.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb(), frame: FakeFrame());
        await openPageIn(tester, shows: const PageNoteShows('n1'));

        await typeIn(tester, pageWords, r'$simp');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, pageWords), [r'$simplify']);
        expect(notesTaken(backend), isEmpty);
      });

      testWidgets('when @Sear is written in its box and Enter pressed, '
          'then Search is mentioned and no reply goes.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb(), frame: FakeFrame());
        await openPageIn(tester, shows: const PageNoteShows('n1'));

        await typeIn(tester, pageWords, '@Sear');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(mentionsIn(tester, pageWords), ['Search']);
        expect(notesTaken(backend), isEmpty);
      });

      testWidgets(
        'when #greet is written in its box, and Escape then Enter pressed, '
        'then the reply goes as it was typed.',
        (tester) async {
          await startWithPage(
            tester,
            backend,
            FakePageWeb(),
            frame: FakeFrame(),
          );
          await openPageIn(tester, shows: const PageNoteShows('n1'));

          await typeIn(tester, pageWords, '#greet');
          await pressIn(tester, LogicalKeyboardKey.escape);
          await pressIn(tester, LogicalKeyboardKey.enter);

          expect(notesTaken(backend), ['#greet']);
        },
      );
    },
  );

  group(
    "Given A context with no window's thread open in its card, whose agent lists simplify, and lib/greeting.dart in its project,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = Threaded.backend()
          ..shortcuts = {Threaded.chat.id: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.kestrel, greeting);
      });

      testWidgets('when #greet is written in its box and Enter pressed, '
          'then the file is picked and no reply goes.', (tester) async {
        await startThreaded(tester, backend, frame: FakeFrame());
        await openContextCard(tester);

        await typeIn(tester, contextBoxField, '#greet');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, contextBoxField), ['#$greeting']);
        expect(backend.threadWrites, isEmpty);
      });

      testWidgets(r'when $simp is written in its box and Enter pressed, '
          'then the skill is picked and no reply goes.', (tester) async {
        await startThreaded(tester, backend, frame: FakeFrame());
        await openContextCard(tester);

        await typeIn(tester, contextBoxField, r'$simp');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, contextBoxField), [r'$simplify']);
        expect(backend.threadWrites, isEmpty);
      });

      testWidgets('when @Sync is written in its box and Enter pressed, '
          'then Sync v2 is mentioned and no reply goes.', (tester) async {
        await startThreaded(tester, backend, frame: FakeFrame());
        await openContextCard(tester);

        await typeIn(tester, contextBoxField, '@Sync');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(mentionsIn(tester, contextBoxField), ['Sync v2']);
        expect(backend.threadWrites, isEmpty);
      });

      testWidgets(
        'when #greet is written in its box, and Escape then Enter pressed, '
        'then the reply goes as it was typed.',
        (tester) async {
          await startThreaded(tester, backend, frame: FakeFrame());
          await openContextCard(tester);

          await typeIn(tester, contextBoxField, '#greet');
          await pressIn(tester, LogicalKeyboardKey.escape);
          await pressIn(tester, LogicalKeyboardKey.enter);

          expect(
            [for (final (_, text) in backend.threadWrites) text],
            ['#greet'],
          );
        },
      );
    },
  );

  group(
    "Given a new note open on line 42 of Design pages' review, whose agent lists simplify, and lib/greeting.dart in its project,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = ReviewPage.backend()
          ..shortcuts = {ReviewPage.chat.id: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.kestrel, greeting);
      });

      testWidgets('when #greet is written in it and Enter pressed, '
          'then the file is picked and no note goes.', (tester) async {
        await startWithReview(tester, backend, frame: FakeFrame());
        await openReviewExpanded(tester);
        await ctrlClick(tester, line42);
        final field = inReview(find.byType(EditableText));

        await typeIn(tester, field, '#greet');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, field), ['#$greeting']);
        expect(notesTaken(backend), isEmpty);
      });

      testWidgets(r'when $simp is written in it and Enter pressed, '
          'then the skill is picked and no note goes.', (tester) async {
        await startWithReview(tester, backend, frame: FakeFrame());
        await openReviewExpanded(tester);
        await ctrlClick(tester, line42);
        final field = inReview(find.byType(EditableText));

        await typeIn(tester, field, r'$simp');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, field), [r'$simplify']);
        expect(notesTaken(backend), isEmpty);
      });

      testWidgets('when @Sear is written in it and Enter pressed, '
          'then Search is mentioned and no note goes.', (tester) async {
        await startWithReview(tester, backend, frame: FakeFrame());
        await openReviewExpanded(tester);
        await ctrlClick(tester, line42);
        final field = inReview(find.byType(EditableText));

        await typeIn(tester, field, '@Sear');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(mentionsIn(tester, field), ['Search']);
        expect(notesTaken(backend), isEmpty);
      });

      testWidgets(
        'when #greet is written in it, and Escape then Enter pressed, '
        'then the note goes as it was typed.',
        (tester) async {
          await startWithReview(tester, backend, frame: FakeFrame());
          await openReviewExpanded(tester);
          await ctrlClick(tester, line42);

          await typeIn(tester, inReview(find.byType(EditableText)), '#greet');
          await pressIn(tester, LogicalKeyboardKey.escape);
          await pressIn(tester, LogicalKeyboardKey.enter);

          expect(notesTaken(backend), ['#greet']);
        },
      );
    },
  );

  group(
    "Given harbor's issue #6150 opened, its box on Note, Docs pass working on it, whose agent lists simplify, and lib/greeting.dart in harbor,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendOn(chat: MadeUp.docsPass.id)
          ..shortcuts = {MadeUp.docsPass.id: ShortcutsPage.claudeLists};
        holdFile(backend, MadeUp.harbor, greeting);
      });

      testWidgets('when #greet is written in its box and Enter pressed, '
          'then the file is picked and no note goes.', (tester) async {
        await openLocalDatabase(tester, backend);
        await turnBoxTo(tester, BoxSwitch.noteLabel);

        await typeIn(tester, boxField, '#greet');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, boxField), ['#$greeting']);
        expect(threadOf(backend), isEmpty);
      });

      testWidgets(r'when $simp is written in its box and Enter pressed, '
          'then the skill is picked and no note goes.', (tester) async {
        await openLocalDatabase(tester, backend);
        await turnBoxTo(tester, BoxSwitch.noteLabel);

        await typeIn(tester, boxField, r'$simp');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, boxField), [r'$simplify']);
        expect(threadOf(backend), isEmpty);
      });

      testWidgets('when @Docs is written in its box and Enter pressed, '
          'then Docs pass is mentioned and no note goes.', (tester) async {
        await openLocalDatabase(tester, backend);
        await turnBoxTo(tester, BoxSwitch.noteLabel);

        await typeIn(tester, boxField, '@Docs');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(mentionsIn(tester, boxField), ['Docs pass']);
        expect(threadOf(backend), isEmpty);
      });

      testWidgets(
        'when #greet is written in its box, and Escape then Enter pressed, '
        'then the note goes as it was typed.',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await turnBoxTo(tester, BoxSwitch.noteLabel);

          await typeIn(tester, boxField, '#greet');
          await pressIn(tester, LogicalKeyboardKey.escape);
          await pressIn(tester, LogicalKeyboardKey.enter);

          expect(notesTaken(backend), ['#greet']);
        },
      );

      testWidgets(
        'when the issue is opened at a glance, its box turned to Note, #greet written in it and Enter pressed, '
        'then the file is picked and no note goes.',
        (tester) async {
          await glanceLocalDatabase(tester, backend);
          await turnBoxTo(tester, BoxSwitch.noteLabel);

          await typeIn(tester, glanceField, '#greet');
          await pressIn(tester, LogicalKeyboardKey.enter);

          expect(picksIn(tester, glanceField), ['#$greeting']);
          expect(threadOf(backend), isEmpty);
        },
      );
    },
  );

  group(
    "Given harbor's issue #6150 opened, its box on Note, no chat working on it, and lib/greeting.dart in harbor,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendOn();
        holdFile(backend, MadeUp.harbor, greeting);
      });

      testWidgets('when #greet is written in its box and Enter pressed, '
          "then harbor's file is picked.", (tester) async {
        await openLocalDatabase(tester, backend);
        await turnBoxTo(tester, BoxSwitch.noteLabel);

        await typeIn(tester, boxField, '#greet');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, boxField), ['#$greeting']);
      });

      testWidgets(r'when $ is written in its box, '
          'then its list says the skills come with the chat that answers.', (
        tester,
      ) async {
        await openLocalDatabase(tester, backend);
        await turnBoxTo(tester, BoxSwitch.noteLabel);

        await typeIn(tester, boxField, r'$');

        expect(linesListed(tester), [
          'SKILLS',
          r'$',
          'They come with the chat that answers',
          '# and @ work now.',
        ]);
      });
    },
  );

  group(
    "Given Ask an agent's sheet open on the row of harbor's PR #5602, lib/greeting.dart in harbor, and a reviewer to start on Codex, which lists skill-creator,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = HarborAsk.backend()
          ..shortcutsFor = {AgentKind.codex: ShortcutsPage.codexLists};
        holdFile(backend, MadeUp.harbor, greeting);
      });

      testWidgets('when Read #greet is written in its box and Enter pressed, '
          'then the file is picked and no ask goes.', (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);

        await typeIn(tester, askField, 'Read #greet');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, askField), ['#$greeting']);
        expect(backend.reviewsGiven, isEmpty);
      });

      testWidgets('when @Docs is written in its box and Enter pressed, '
          'then Docs pass is mentioned and no ask goes.', (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);

        await typeIn(tester, askField, '@Docs');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(mentionsIn(tester, askField), ['Docs pass']);
        expect(backend.reviewsGiven, isEmpty);
      });

      testWidgets(r'when $ is written in its box, '
          'then its list says the skills come with the chat picked below.', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);

        await typeIn(tester, askField, r'$');

        expect(linesListed(tester), [
          'SKILLS',
          r'$',
          'They come with the chat that answers',
          'Pick it below. # and @ work now.',
        ]);
      });

      testWidgets(
        r"when New chat's card is opened, Reviewer picked in it, $skill written in the box and Enter pressed, "
        'then the skill is picked and no reviewer starts.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await clickInSheet(tester, 'New chat');
          await pickRoleInAsk(tester, 'Reviewer');

          await typeIn(tester, askField, r'$skill');
          await pressIn(tester, LogicalKeyboardKey.enter);

          expect(picksIn(tester, askField), [r'$skill-creator']);
          expect(backend.reviewersStarted, isEmpty);
        },
      );

      testWidgets(
        "when New chat's card is opened, Reviewer picked in it, #greet written in the box, and Escape then Enter pressed, "
        'then the reviewer starts.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await clickInSheet(tester, 'New chat');
          await pickRoleInAsk(tester, 'Reviewer');

          await typeIn(tester, askField, '#greet');
          await pressIn(tester, LogicalKeyboardKey.escape);
          await pressIn(tester, LogicalKeyboardKey.enter);

          expect(backend.reviewersStarted, hasLength(1));
        },
      );
    },
  );

  group(
    'Given a quick note open over Search, for kestrel, and lib/greeting.dart in kestrel,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = kestrelsNotes();
        holdFile(backend, Projects.kestrel, greeting);
      });

      testWidgets('when #greet is written in it and Enter pressed, '
          'then the file is picked.', (tester) async {
        await startWith(tester, backend, chat: DecisionsPage.designPages.id);
        await openNoteDialog(tester);

        await typeIn(tester, noteBox, '#greet');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, noteBox), ['#$greeting']);
      });

      testWidgets('when @Sear is written in it and Enter pressed, '
          'then Search is mentioned.', (tester) async {
        await startWith(tester, backend, chat: DecisionsPage.designPages.id);
        await openNoteDialog(tester);

        await typeIn(tester, noteBox, '@Sear');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(mentionsIn(tester, noteBox), ['Search']);
      });

      testWidgets(r'when $ is written in it, '
          'then its list says the skills come with the chat that answers.', (
        tester,
      ) async {
        await startWith(tester, backend, chat: DecisionsPage.designPages.id);
        await openNoteDialog(tester);

        await typeIn(tester, noteBox, r'$');

        expect(linesListed(tester), [
          'SKILLS',
          r'$',
          'They come with the chat that answers',
          '# and @ work now.',
        ]);
      });

      testWidgets(
        'when #greet is written in it, and Escape then Ctrl+Enter pressed, '
        'then the note is kept as it was typed.',
        (tester) async {
          await startWith(tester, backend, chat: DecisionsPage.designPages.id);
          await openNoteDialog(tester);

          await typeIn(tester, noteBox, '#greet');
          await pressIn(tester, LogicalKeyboardKey.escape);
          await ctrlEnter(tester);
          await pressIn(tester, LogicalKeyboardKey.shiftLeft);
          final kept = await notesOn(backend, Projects.kestrel);

          expect(kept, contains(('', '#greet')));
        },
      );
    },
  );

  group(
    "Given kestrel's Notes open, its note on the emulator opened at its words, and lib/greeting.dart in kestrel,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = kestrelsNotes();
        holdFile(backend, Projects.kestrel, greeting);
      });

      testWidgets('when #greet is written in it and Enter pressed, '
          'then the file is picked.', (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
        final field = textField(noteCard(NotesState.emulator.title));

        await typeIn(tester, field, '#greet');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, field), ['#$greeting']);
      });

      testWidgets('when @Sear is written in it and Enter pressed, '
          'then Search is mentioned.', (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
        final field = textField(noteCard(NotesState.emulator.title));

        await typeIn(tester, field, '@Sear');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(mentionsIn(tester, field), ['Search']);
      });

      testWidgets(r'when $ is written in it, '
          'then its list says the skills come with the chat that answers.', (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);

        await typeIn(
          tester,
          textField(noteCard(NotesState.emulator.title)),
          r'$',
        );

        expect(linesListed(tester), [
          'SKILLS',
          r'$',
          'They come with the chat that answers',
          '# and @ work now.',
        ]);
      });

      testWidgets('when #greet is written in it and Escape pressed, '
          'then the list closes, the cursor still in the note.', (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
        final field = textField(noteCard(NotesState.emulator.title));

        await typeIn(tester, field, '#greet');
        await pressIn(tester, LogicalKeyboardKey.escape);

        expect(
          (
            lists: mentionList.evaluate().length,
            holds: heldBy(tester, field),
            cursor: tester.widget<EditableText>(field).focusNode.hasFocus,
          ),
          (lists: 0, holds: '#greet', cursor: true),
        );
      });
    },
  );

  group(
    "Given Post review's sheet open on a PR's review, whose agent lists simplify, and lib/greeting.dart in its project,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PullReview.backend(
          thread: [
            PullReview.summaryAsked,
            PullReview.summaryDrafted,
            PullReview.lineDrafted,
          ],
          sheet: PullReview.sheetOf(),
        )..shortcuts = {ReviewPage.chat.id: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.kestrel, greeting);
      });

      testWidgets(
        'when #greet is written in its summary and Enter pressed, '
        'then the file is picked, by the path GitHub gets, and no review goes.',
        (tester) async {
          await startWithReview(tester, backend, frame: FakeFrame());
          await openReviewExpanded(tester);
          await openPostSheet(tester);
          final field = inPostSheet(find.byType(EditableText));

          await typeIn(tester, field, '#greet');
          await pressIn(tester, LogicalKeyboardKey.enter);

          expect(picksIn(tester, field), [greeting]);
          expect(backend.reviewsPosted, isEmpty);
        },
      );

      testWidgets('when @Sear is written in its summary, '
          'then its list shows Search.', (tester) async {
        await startWithReview(tester, backend, frame: FakeFrame());
        await openReviewExpanded(tester);
        await openPostSheet(tester);

        await typeIn(tester, inPostSheet(find.byType(EditableText)), '@Sear');

        expect(namesListed(tester), ['Search']);
      });
    },
  );

  // Its words go to Ruddr's makers, and to no agent.
  group(
    'Given Send feedback open over Search and its reply, its agent listing simplify, and lib/greeting.dart in its project,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        )..shortcuts = {ChatState.search.id: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.larch, greeting);
      });

      testWidgets(r'when $simp is written in its box, '
          'then no list opens.', (tester) async {
        await startWith(tester, backend, chat: ChatState.search.id);
        await openSendFeedback(tester);

        await typeIn(tester, wordsField, r'$simp');

        expect(mentionList, findsNothing);
      });

      testWidgets('when #greet is written in its box, '
          'then no list opens.', (tester) async {
        await startWith(tester, backend, chat: ChatState.search.id);
        await openSendFeedback(tester);

        await typeIn(tester, wordsField, '#greet');

        expect(mentionList, findsNothing);
      });

      testWidgets('when /comp is written in its box, '
          'then no list opens.', (tester) async {
        await startWith(tester, backend, chat: ChatState.search.id);
        await openSendFeedback(tester);

        await typeIn(tester, wordsField, '/comp');

        expect(mentionList, findsNothing);
      });

      testWidgets('when @Sear is written in its box, '
          'then no list opens.', (tester) async {
        await startWith(tester, backend, chat: ChatState.search.id);
        await openSendFeedback(tester);

        await typeIn(tester, wordsField, '@Sear');

        expect(mentionList, findsNothing);
      });

      testWidgets('when @Sear is written over the reply it quotes, '
          'then no list opens.', (tester) async {
        await startWith(tester, backend, chat: ChatState.search.id);
        await openSendFeedback(tester);

        await typeIn(tester, quoteField, '@Sear');

        expect(mentionList, findsNothing);
      });

      testWidgets(
        'when an address and @Sear are written in its box, and Send it clicked, '
        'then they go as they were typed.',
        (tester) async {
          await startWith(tester, backend, chat: ChatState.search.id);
          await openSendFeedback(tester);

          await typeIn(tester, wordsField, 'Ask ada@example.com or @Sear');
          await tester.tap(sendIt);
          await settle(tester);

          expect(
            backend.answersReported.single.words,
            'Ask ada@example.com or @Sear',
          );
        },
      );
    },
  );
}
