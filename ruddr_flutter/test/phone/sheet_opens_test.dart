import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/file_screen.dart' show FilesFileScreen;
import 'package:ruddr_flutter/src/shell/file_threads.dart' show AnswersLine;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;
import 'package:ruddr_flutter/src/widgets/tip.dart' show TipBox;

import '../shell/files_test.dart' show socketPathRows;
import '../shell/lists_in_every_box_test.dart' show greeting;
import '../shell/page_one_margin_test.dart' show marginBackend;
import '../shell/review_notes_test.dart' show line42;
import '../shell/team_lines_test.dart' show clipboardOf;
import '../shell/thread_fold_test.dart' show longN4Reply;
import '../support/files_fixtures.dart' show openInTree;
import '../support/fixtures.dart';
import '../support/issue_threads.dart' show backendOn;
import '../support/keys.dart' show findTip;
import '../support/mentions.dart' show mentionList;
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneSideways;
import '../support/phone_issues.dart'
    show noteOnPhone, openLocalDatabaseOnPhone, sheetWords, threadsSheet;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_review_fixtures.dart' show PullReview;
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';
import '../support/same_threads.dart' show fileWith;
import '../support/selection.dart' show inMenu, longPressAt;
import '../support/semantics.dart';
import '../support/shortcuts.dart';
import '../support/thread_cards.dart' show askDesignPages, fieldOf, talkCardIn;
import 'box_grows_test.dart' show n4Field, openN4, raiseKeyboard;
import 'files_test.dart' show inFileScreen, inFileSheet, showFilesOnPhone;
import 'icon_tips_test.dart' show pressLongAt;
import 'page_notes_test.dart' show inSheet;
import 'page_sheet_test.dart' show sheetGrab;
import 'review_github_threads_test.dart' show sheetGitHubThread;
import 'sheet_pulls_up_test.dart' show pullAndLet, sheetTopOf, toTheTop;

// What a page's sheet on the phone opened is part of it: the list of a box in
// it, a menu, what you do with words you selected (A577). They stand over the
// window, past the sheet's own bounds, so a tap on one was taken for one on
// the page above, which closes the sheet (L97): what you picked was left in a
// box out of sight.

/// Writes [typed] after what the box [field] holds, and taps [row] in the
/// list it opens, as a thumb picks.
Future<void> tapRow(
  WidgetTester tester,
  Finder field,
  String typed,
  String row,
) async {
  await writeAfter(tester, field, typed);
  await tester.tap(
    find.descendant(
      of: mentionList,
      matching: find.text(row, findRichText: true),
    ),
  );
  await settle(tester);
}

/// How many threads stand open in the page's sheet with n4's box, and what
/// that box holds as chips.
({int threads, String picked}) n4Holds(WidgetTester tester) => (
  threads: n4Field.evaluate().length,
  picked: [
    if (n4Field.evaluate().isNotEmpty) ...[
      ...picksIn(tester, n4Field),
      ...mentionsIn(tester, n4Field),
    ],
  ].join(' '),
);

/// The same of your talk in tvaldez's thread in the review's sheet.
({int threads, String picked}) githubHolds(WidgetTester tester) {
  final box = fieldOf(talkCardIn(sheetGitHubThread));
  return (
    threads: sheetGitHubThread.evaluate().length,
    picked: [
      if (box.evaluate().isNotEmpty) ...[
        ...picksIn(tester, box),
        ...mentionsIn(tester, box),
      ],
    ].join(' '),
  );
}

void main() {
  readsSemantics();

  group(
    "Given your note n4 open in its page's sheet on the phone, whose agent lists simplify, and lib/greeting.dart in its project,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = marginBackend()
          ..shortcuts = {PagesPage.chat.id: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.kestrel, greeting);
      });

      testWidgets(
        r"when $simp is written in its box and simplify tapped in the box's list, "
        'then the sheet stays on n4, the skill in its box.',
        (tester) async {
          await openN4(tester, backend);

          await tapRow(tester, n4Field, r'Say $simp', 'simplify');

          expect(n4Holds(tester), (threads: 1, picked: r'$simplify'));
        },
      );

      testWidgets(
        "when #greet is written in its box and the file tapped in the box's list, "
        'then the sheet stays on n4, the file in its box.',
        (tester) async {
          await openN4(tester, backend);

          await tapRow(tester, n4Field, 'Say #greet', greeting);

          expect(n4Holds(tester), (threads: 1, picked: '#$greeting'));
        },
      );

      testWidgets(
        "when @Sear is written in its box and Search tapped in the box's list, "
        'then the sheet stays on n4, Search mentioned in its box.',
        (tester) async {
          await openN4(tester, backend);

          await tapRow(tester, n4Field, 'Ask @Sear', 'Search');

          expect(n4Holds(tester), (threads: 1, picked: 'Search'));
        },
      );

      testWidgets(
        r"when $simp is written in its box and the page above tapped, clear of the box's list, "
        'then the sheet goes.',
        (tester) async {
          await openN4(tester, backend);
          await writeAfter(tester, n4Field, r'Say $simp');
          final page = tester.getRect(thePage);

          await tester.tapAt(page.topCenter + const Offset(0, 12));
          await letPageSettle(tester);

          expect(theSheet, findsNothing);
        },
      );
    },
  );

  group(
    "Given your note n4 open in its page's sheet on the phone, the keyboard up, whose agent lists simplify, and lib/greeting.dart in its project,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = marginBackend()
          ..shortcuts = {PagesPage.chat.id: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.kestrel, greeting);
      });

      testWidgets(
        r"when $simp is written in its box and simplify tapped in the box's list, "
        'then the sheet stays on n4, the skill in its box.',
        (tester) async {
          await openN4(tester, backend);
          raiseKeyboard(tester, 300);
          await tester.pump();

          await tapRow(tester, n4Field, r'Say $simp', 'simplify');

          expect(n4Holds(tester), (threads: 1, picked: r'$simplify'));
        },
      );

      testWidgets(
        "when #greet is written in its box and the file tapped in the box's list, "
        'then the sheet stays on n4, the file in its box.',
        (tester) async {
          await openN4(tester, backend);
          raiseKeyboard(tester, 300);
          await tester.pump();

          await tapRow(tester, n4Field, 'Say #greet', greeting);

          expect(n4Holds(tester), (threads: 1, picked: '#$greeting'));
        },
      );

      testWidgets(
        "when @Sear is written in its box and Search tapped in the box's list, "
        'then the sheet stays on n4, Search mentioned in its box.',
        (tester) async {
          await openN4(tester, backend);
          raiseKeyboard(tester, 300);
          await tester.pump();

          await tapRow(tester, n4Field, 'Ask @Sear', 'Search');

          expect(n4Holds(tester), (threads: 1, picked: 'Search'));
        },
      );
    },
  );

  testWidgets(
    "Given your note n4 with a reply of forty lines open in its page's sheet on the phone, whose agent lists simplify, "
    r"when $simp is written in its box, the sheet pulled up by its grab under the box's list, and simplify tapped in the list, "
    'then the sheet stays pulled up on n4, the skill in its box.',
    (tester) async {
      await openN4(
        tester,
        marginBackend(also: [longN4Reply])
          ..shortcuts = {PagesPage.chat.id: ShortcutsPage.claudeLists},
      );
      final top = sheetTopOf(tester) + toTheTop(tester);

      await writeAfter(tester, n4Field, r'Say $simp');
      await pullAndLet(tester, sheetGrab, toTheTop(tester));
      await settle(tester);
      await tester.tap(
        find.descendant(
          of: mentionList,
          matching: find.text('simplify', findRichText: true),
        ),
      );
      await settle(tester);

      expect(sheetTopOf(tester), moreOrLessEquals(top));
      expect(n4Holds(tester), (threads: 1, picked: r'$simplify'));
    },
  );

  testWidgets(
    "Given your note n4 open in its page's sheet on the phone, "
    'when its first word, Should, is pressed long and Copy tapped in the menu that opens, '
    'then the clipboard holds the word, and the sheet stays on n4.',
    (tester) async {
      await openN4(tester, marginBackend());
      final copied = clipboardOf(tester);
      final words = inSheet(
        find.text(PagesPage.n4.words!, findRichText: true),
      ).first;

      final touch = await longPressAt(
        tester,
        tester.getRect(words).topLeft + const Offset(8, 8),
      );
      await touch.up();
      await settle(tester);
      await tester.tap(inMenu('Copy'));
      await settle(tester);

      expect(
        (copied: copied.join(', '), threads: n4Field.evaluate().length),
        (copied: 'Should', threads: 1),
      );
    },
  );

  group(
    "Given your talk in tvaldez's thread on GitHub opened by Ask in its PR's review's sheet on the phone, whose agent lists simplify, and lib/greeting.dart in its project,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PullReview.backend()
          ..shortcuts = {ReviewPage.chat.id: ShortcutsPage.claudeLists};
        holdFile(backend, Projects.kestrel, greeting);
      });

      Future<Finder> openThread(WidgetTester tester) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'picker.dart');
        await tester.tap(phoneLine(line42.trimLeft()));
        await letPageSettle(tester);
        await askDesignPages(tester, sheetGitHubThread);
        return fieldOf(talkCardIn(sheetGitHubThread));
      }

      testWidgets(
        r"when $simp is written in its box and simplify tapped in the box's list, "
        'then the sheet stays on the thread, the skill in its box.',
        (tester) async {
          final box = await openThread(tester);

          await tapRow(tester, box, r'Say $simp', 'simplify');

          expect(githubHolds(tester), (threads: 1, picked: r'$simplify'));
        },
      );

      testWidgets(
        "when #greet is written in its box and the file tapped in the box's list, "
        'then the sheet stays on the thread, the file in its box.',
        (tester) async {
          final box = await openThread(tester);

          await tapRow(tester, box, 'Say #greet', greeting);

          expect(githubHolds(tester), (threads: 1, picked: '#$greeting'));
        },
      );

      testWidgets(
        "when @Sear is written in its box and Search tapped in the box's list, "
        'then the sheet stays on the thread, Search mentioned in its box.',
        (tester) async {
          final box = await openThread(tester);

          await tapRow(tester, box, 'Ask @Sear', 'Search');

          expect(githubHolds(tester), (threads: 1, picked: 'Search'));
        },
      );

      testWidgets(
        r"when the keyboard rises, $simp is written in its box and simplify tapped in the box's list, "
        'then the sheet stays on the thread, the skill in its box.',
        (tester) async {
          final box = await openThread(tester);

          raiseKeyboard(tester, 300);
          await tester.pump();
          await tapRow(tester, box, r'Say $simp', 'simplify');

          expect(githubHolds(tester), (threads: 1, picked: r'$simplify'));
        },
      );

      testWidgets(
        "when the keyboard rises, #greet is written in its box and the file tapped in the box's list, "
        'then the sheet stays on the thread, the file in its box.',
        (tester) async {
          final box = await openThread(tester);

          raiseKeyboard(tester, 300);
          await tester.pump();
          await tapRow(tester, box, 'Say #greet', greeting);

          expect(githubHolds(tester), (threads: 1, picked: '#$greeting'));
        },
      );

      testWidgets(
        "when the keyboard rises, @Sear is written in its box and Search tapped in the box's list, "
        'then the sheet stays on the thread, Search mentioned in its box.',
        (tester) async {
          final box = await openThread(tester);

          raiseKeyboard(tester, 300);
          await tester.pump();
          await tapRow(tester, box, 'Ask @Sear', 'Search');

          expect(githubHolds(tester), (threads: 1, picked: 'Search'));
        },
      );
    },
  );

  group(
    "Given a new note open on a line of kestrel's socket_path.dart, in its file's sheet on the phone,",
    () {
      Future<void> openNote(WidgetTester tester) async {
        await showFilesOnPhone(tester, fileWith(const []));
        await openInTree(tester, socketPathRows);
        await tester.longPress(
          inFileScreen(
            lineTextReading(
              'String hcSocketPath(Map<String, String> environment) {',
            ),
          ),
        );
        await settle(tester);
      }

      testWidgets(
        'when who answers it is tapped and the Optimizer picked in the menu that opens, '
        'then the sheet stays on the note, the Optimizer answering it.',
        (tester) async {
          await openNote(tester);

          await tester.tap(inFileSheet(find.byType(AnswersLine)));
          await settle(tester);
          await tester.tap(find.widgetWithText(MenuItem, 'Optimizer'));
          await settle(tester);

          expect(
            inFileSheet(
              find.descendant(
                of: find.byType(AnswersLine),
                matching: find.text('Optimizer'),
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when who answers it is tapped, and then the page above the menu that opens, '
        'then the menu goes and the sheet stays on the note.',
        (tester) async {
          await openNote(tester);

          await tester.tap(inFileSheet(find.byType(AnswersLine)));
          await settle(tester);
          await tester.tapAt(
            tester.getRect(find.byType(FilesFileScreen)).topCenter +
                const Offset(0, 120),
          );
          await settle(tester);

          expect(
            (
              menus: find.byType(MenuItem).evaluate().length,
              notes: inFileSheet(find.byType(AnswersLine)).evaluate().length,
            ),
            (menus: 0, notes: 1),
          );
        },
      );

      testWidgets(
        'when its Attach an image is pressed long and the tip that shows is tapped, '
        'then the tip goes and the sheet stays on the note.',
        (tester) async {
          await openNote(tester);

          await pressLongAt(
            tester,
            tester.getCenter(inFileSheet(findTip('Attach an image'))),
          );
          await tester.tapAt(tester.getCenter(find.byType(TipBox)));
          await settle(tester);

          expect(
            (
              tips: find.byType(TipBox).evaluate().length,
              notes: inFileSheet(find.byType(AnswersLine)).evaluate().length,
            ),
            (tips: 0, notes: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given your new note on words of harbor's issue, in its sheet on the phone, and lib/greeting.dart in harbor, "
    "when #greet is written in its box and the file tapped in the box's list, "
    'then the sheet stays on the note, the file in its box.',
    (tester) async {
      final backend = backendOn(chat: HarborAsk.releaseNotes.id);
      holdFile(backend, MadeUp.harbor, greeting);
      await openLocalDatabaseOnPhone(tester, backend);
      await noteOnPhone(tester, 'socket path is too long');

      await tapRow(tester, sheetWords, 'See #greet', greeting);

      expect(
        (
          notes: sheetWords.evaluate().length,
          picked: [
            if (sheetWords.evaluate().isNotEmpty)
              ...picksIn(tester, sheetWords),
          ].join(' '),
        ),
        (notes: 1, picked: '#$greeting'),
      );
    },
  );

  testWidgets(
    "Given your new note on words of harbor's issue, in its sheet on the phone on its side, the keyboard up, "
    'when its Attach an image is pressed long and the tip that shows is tapped, '
    'then the tip goes and the sheet stays on the note.',
    (tester) async {
      await openLocalDatabaseOnPhone(
        tester,
        backendOn(chat: HarborAsk.releaseNotes.id),
        size: phoneSideways,
      );
      await noteOnPhone(tester, 'socket path is too long');
      await tester.showKeyboard(sheetWords);
      raiseKeyboard(tester, 240);
      await settle(tester);

      await pressLongAt(
        tester,
        tester.getCenter(
          find.descendant(
            of: threadsSheet,
            matching: findTip('Attach an image'),
          ),
        ),
      );
      await tester.tapAt(tester.getCenter(find.byType(TipBox)));
      await settle(tester);

      expect(
        (
          tips: find.byType(TipBox).evaluate().length,
          notes: sheetWords.evaluate().length,
        ),
        (tips: 0, notes: 1),
      );
    },
  );
}
