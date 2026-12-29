import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/files.dart' show FilesEntry;
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/mentions.dart' show MentionChip;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxPreview, BoxSwitch, PreviewToggle;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/issue_threads.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/shortcuts.dart';
import 'notes_test.dart' show noteCard;
import 'post_issue_test.dart'
    show fieldOf, kestrelOnGitHub, openNotes, openPost;
import 'review_github_comment_test.dart' show switchTo;
import 'review_github_threads_test.dart'
    show cardBox, gitHubCard, openGitHubThread;
import 'review_notes_test.dart' show ctrlClick, line42, newNote;

// A file picked with # in words for GitHub is drawn as GitHub gets it (L645;
// github.md, *Post shows what leaves*): by its path in its project, as code,
// and never by where it is on your computer, in the box's chip, in Preview
// and in Post's sheets. What the server sends is github_words_test's there.

/// The file harbor and kestrel each hold.
const greeting = 'lib/greeting.dart';

/// The folders outside kestrel that `#` lists by their paths: pebble_sync's
/// top, holding sync.dart, and one of no project, holding plan.md.
const outside = '~/code/pebble_sync/';
const outsideFiles = <FilesEntry>[
  (
    name: 'sync.dart',
    path: '${outside}sync.dart',
    full: '/home/you/code/pebble_sync/sync.dart',
    folder: false,
  ),
];
const loose = '~/notes/';
const looseFiles = <FilesEntry>[
  (
    name: 'plan.md',
    path: '${loose}plan.md',
    full: '/home/you/notes/plan.md',
    folder: false,
  ),
];

/// Clicks Preview on the new note's card, and waits out what that moves.
Future<void> preview(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: newNote,
      matching: find.bySemanticsLabel(PreviewToggle.label),
    ),
  );
  await letPageSettle(tester);
}

/// What Preview reads, its spans' words one after another.
String previewed(WidgetTester tester) => [
  for (final text in tester.widgetList<RichText>(
    find.descendant(
      of: find.byType(BoxPreview),
      matching: find.byType(RichText),
    ),
  ))
    text.text.toPlainText(includePlaceholders: false),
].join();

void main() {
  readsSemantics();

  group(
    "Given PR #212's review open on a new note at line 42, its box on Comment, lib/greeting.dart in its project, sync.dart in pebble_sync and plan.md in no project,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PullReview.backend()
          ..machineFolders[outside] = outsideFiles
          ..machineFolders[loose] = looseFiles;
        holdFile(backend, Projects.kestrel, greeting);
        holdFile(backend, Projects.pebbleSync, 'sync.dart');
      });

      Future<Finder> comment(WidgetTester tester) async {
        await startWithReview(tester, backend, frame: FakeFrame());
        await openReviewOnFile(tester, 'picker.dart');
        await ctrlClick(tester, line42);
        await switchTo(tester, newNote, BoxSwitch.commentLabel);
        return find.descendant(
          of: newNote,
          matching: find.byType(EditableText),
        );
      }

      testWidgets('when #greet is written in it and Enter pressed, '
          'then its chip reads the path GitHub gets, with no #.', (
        tester,
      ) async {
        final field = await comment(tester);

        await typeIn(tester, field, '#greet');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, field), [greeting]);
      });

      testWidgets('when #greet is picked in it and the box turned to Note, '
          'then its chip reads as your agent gets it, with its #.', (
        tester,
      ) async {
        final field = await comment(tester);
        await typeIn(tester, field, '#greet');
        await pressIn(tester, LogicalKeyboardKey.enter);

        await switchTo(tester, newNote, BoxSwitch.noteLabel);

        expect(picksIn(tester, field), ['#$greeting']);
      });

      testWidgets('when sync.dart is picked in it by its path, '
          "then its chip reads pebble_sync's name before its path.", (
        tester,
      ) async {
        final field = await comment(tester);

        await typeIn(tester, field, '#${outside}sync');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, field), ['pebble_sync/sync.dart']);
      });

      testWidgets('when plan.md is picked in it by its path, '
          'then its chip reads its name alone.', (tester) async {
        final field = await comment(tester);

        await typeIn(tester, field, '#${loose}plan');
        await pressIn(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, field), ['plan.md']);
      });

      testWidgets('when #greet is picked in it and Preview clicked, '
          'then the preview reads the path GitHub gets.', (tester) async {
        final field = await comment(tester);
        await typeIn(tester, field, '#greet');
        await pressIn(tester, LogicalKeyboardKey.enter);

        await preview(tester);

        expect(previewed(tester).trim(), greeting);
      });

      testWidgets('when @Sear is picked in it and Preview clicked, '
          'then the preview reads Search, with no @ and no number.', (
        tester,
      ) async {
        final field = await comment(tester);
        await typeIn(tester, field, '@Sear');
        await pressIn(tester, LogicalKeyboardKey.enter);

        await preview(tester);

        expect(previewed(tester).trim(), 'Search');
        expect(
          find.descendant(
            of: find.byType(BoxPreview),
            matching: find.byType(MentionChip),
          ),
          findsNothing,
        );
      });
    },
  );

  testWidgets(
    "Given tvaldez's thread on GitHub open in PR #212's review, its box on Comment, and lib/greeting.dart in its project, "
    'when #greet is written in it and Enter pressed, '
    'then its chip reads the path GitHub gets.',
    (tester) async {
      final backend = PullReview.backend();
      holdFile(backend, Projects.kestrel, greeting);
      await startWithReview(tester, backend, frame: FakeFrame());
      await openReviewOnFile(tester, 'picker.dart');
      await openGitHubThread(tester);
      await switchTo(tester, gitHubCard, BoxSwitch.commentLabel);

      await typeIn(tester, cardBox, '#greet');
      await pressIn(tester, LogicalKeyboardKey.enter);

      expect(picksIn(tester, cardBox), [greeting]);
    },
  );

  testWidgets(
    "Given harbor's issue #6150 opened, its box on Comment, and lib/greeting.dart in harbor, "
    'when #greet is written in it and Enter pressed, '
    'then its chip reads the path GitHub gets.',
    (tester) async {
      final backend = backendOn();
      holdFile(backend, MadeUp.harbor, greeting);
      await openLocalDatabase(tester, backend);
      await turnBoxTo(tester, BoxSwitch.commentLabel);

      await typeIn(tester, boxField, '#greet');
      await pressIn(tester, LogicalKeyboardKey.enter);

      expect(picksIn(tester, boxField), [greeting]);
    },
  );

  testWidgets(
    "Given kestrel's note 'Read #/home/you/code/kestrel/lib/greeting.dart' titled 'Fix #/home/you/code/kestrel/lib/greeting.dart', "
    'when its Post as an issue is clicked, '
    "then the sheet's title and text read the paths GitHub gets.",
    (tester) async {
      const path = '/home/you/code/kestrel/$greeting';
      final backend = FakeBackend(
        chats: ChatState.atRest,
        projects: [
          for (final each in ProjectState.projects)
            each.id == kestrelOnGitHub.id ? kestrelOnGitHub : each,
        ],
        notes: {
          Projects.kestrel.id: [
            Note(
              id: 'n-greets',
              project: Projects.kestrel.id,
              title: 'Fix #$path',
              text: 'Read #$path',
            ),
          ],
        },
      );
      holdFile(backend, Projects.kestrel, greeting);
      await openNotes(tester, backend);

      await openPost(tester, noteCard('Fix #$path'));

      expect(
        [
          for (final label in ['Title', 'Text'])
            tester.widget<EditableText>(fieldOf(label)).controller.text,
        ],
        ['Fix `$greeting`', 'Read `$greeting`'],
      );
    },
  );
}
