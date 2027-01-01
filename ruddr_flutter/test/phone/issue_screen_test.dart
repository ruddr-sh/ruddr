import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewBox;
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show StartIssueSheet;
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/shell/composer_images.dart'
    show AttachButton, ImageChip;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/image_marks.dart'
    show withoutImageMarks;
import 'package:ruddr_flutter/src/shell/draft_in_place.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart';
import 'package:ruddr_flutter/src/shell/issue_phone.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart' show openChatIdProvider;
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/margin.dart' show ResolveButton;
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show DraftedBy;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../shell/review_comment_images_test.dart' show stayedOut;
import '../support/app.dart' show ctrlEnter, deliver, showChat;
import '../support/calls.dart' show containerOf;
import '../support/cut_off.dart' show SendsOnDevice, cutOffStart;
import '../support/drafts_in_place.dart';
import '../support/fixtures.dart';
import '../support/images.dart' show GivenImages, imagesIn, searchScreen;
import '../support/issue_threads.dart';
import '../support/issues.dart';
import '../support/keys.dart' show pressKey;
import '../support/links.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_issues.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart' show buttonIn, inIssue;
import '../support/selection.dart';
import '../support/semantics.dart';
import 'review_comment_images_test.dart' show insertSticker;

// An issue on its own screen on the phone (A473; github.md, *Issues on the
// phone*; design page 120): its app bar, which takes its title as you scroll
// past it, its number, GitHub's door, its foot, Start or its chat beside
// the box at rest, the box and Post's sheet, your notes in the pages'
// sheet, and its agent's draft.

/// What the issue's app bar reads: its title, and what's under it.
(String, String?) issueBarRead(WidgetTester tester) {
  final bar = tester.widget<PagePhoneBar>(find.byType(PagePhoneBar));
  return ([for (final run in bar.title!) run.words].join(), bar.detail);
}

/// What the box at rest shows: its hint, or your words kept in it.
String boxAtRestReads(WidgetTester tester) => tester
    .widget<Text>(find.descendant(of: boxAtRest, matching: find.byType(Text)))
    .data!;

/// The button at the issue's foot that says [label].
Finder inFoot(String label) =>
    find.descendant(of: issueFoot, matching: find.text(label));

/// The words of the box's sheet's box.
Finder get boxWords =>
    find.descendant(of: boxSheet, matching: find.byType(EditableText));

/// Scrolls the issue [by] logical px, as a finger does.
Future<void> scrollIssue(WidgetTester tester, double by) async {
  await tester.drag(inIssue(find.byType(IssueTalk)), Offset(0, -by));
  await waitOutMotion(tester);
}

/// Whether the pages' sheet is up in the issue.
bool sheetUp(WidgetTester tester) => find
    .descendant(
      of: threadsSheet,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is NewNoteCard ||
            widget is SheetThread ||
            widget is PageThreadList,
      ),
    )
    .evaluate()
    .isNotEmpty;

void main() {
  readsSemantics();

  group("Given harbor's #6150 on the phone, no chat on it,", () {
    late FakeBackend backend;

    setUp(() => backend = backendOn());

    testWidgets(
      'when it opens, '
      "then its bar reads Issues over harbor and its repository, its head holding its title.",
      (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);

        expect(
          {
            'bar': issueBarRead(tester),
            'head': tester
                .widget<IssueHeadline>(inIssue(find.byType(IssueHeadline)))
                .issue
                ?.title,
          },
          {
            'bar': ('Issues', 'harbor · harbor-dev/harbor'),
            'head': 'harbor could not create the local berth database',
          },
        );
      },
    );

    testWidgets('when you tap #6150 in its head, '
        'then its page on GitHub opens in the browser.', (tester) async {
      final links = OpenedLinks();
      await openLocalDatabaseOnPhone(
        tester,
        backend,
        overrides: [links.override],
      );

      await tester.tap(
        find.descendant(
          of: inIssue(find.byType(IssueHeadline)),
          matching: find.bySemanticsLabel(IssueGlanceOver.gitHubLabel),
        ),
      );
      await waitOutMotion(tester);

      expect(links.opened, [
        (
          Uri.parse('https://github.com/harbor-dev/harbor/issues/6150'),
          LaunchMode.externalApplication,
        ),
      ]);
    });

    testWidgets(
      'when it opens, '
      'then Start stands at its foot beside the box at rest, Write a comment for GitHub on its one line.',
      (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);

        final start = tester.getRect(inFoot(StartIssueSheet.head));
        final box = tester.getRect(boxAtRest);
        expect(
          {
            'beside': start.right < box.left,
            'level': (start.center.dy - box.center.dy).abs() < 1,
            'reads': boxAtRestReads(tester),
          },
          {
            'beside': true,
            'level': true,
            'reads': 'Write a comment for GitHub',
          },
        );
      },
    );

    testWidgets(
      'when you tap Start at its foot, and Release notes in its sheet, '
      "then Release notes has it, its face in Start's place, the box at rest for a note to it.",
      (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);

        await tester.tap(inFoot(StartIssueSheet.head));
        await waitOutMotion(tester);
        await tester.tap(inStartSheet(find.text('Release notes')));
        await waitOutMotion(tester);

        expect(
          {
            'given': [
              for (final (_, number, chat, _) in backend.issuesGiven)
                (number, chat),
            ],
            'start': inFoot(StartIssueSheet.head).evaluate().length,
            'face': find
                .bySemanticsLabel('Open Release notes')
                .evaluate()
                .length,
            'reads': boxAtRestReads(tester),
          },
          {
            'given': [(6150, HarborAsk.releaseNotes.id)],
            'start': 0,
            'face': 1,
            'reads': 'Write a note for Release notes',
          },
        );
      },
    );

    testWidgets(
      'when Release notes takes the issue, '
      "then halfway Start has given the box part of its room, and within motion.md's limit all that Release notes' face leaves.",
      (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);
        double boxWidth() => tester.getRect(boxAtRest).width;
        final before = boxWidth();

        await backend.giveIssue(
          MadeUp.harbor.id,
          6150,
          HarborAsk.releaseNotes.id,
          'Work on it.',
        );
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);
        final halfway = boxWidth();
        await tester.pump(motionLimit);
        final after = boxWidth();

        expect(
          {
            'grows': before < halfway && halfway < after,
            'start': inFoot(StartIssueSheet.head).evaluate().length,
          },
          {'grows': true, 'start': 0},
        );
      },
    );

    testWidgets('when you tap the box at rest, '
        'then it opens in a sheet on Comment, the keyboard up.', (
      tester,
    ) async {
      await openLocalDatabaseOnPhone(tester, backend);

      await openBox(tester);

      expect(
        {
          'writes': tester.widget<BoxSwitch>(find.byType(BoxSwitch)).chosen,
          'post': find
              .descendant(
                of: boxSheet,
                matching: find.text(PostReplyButton.label),
              )
              .evaluate()
              .length,
          'keyboard': tester.testTextInput.isVisible,
        },
        {'writes': ReviewBox.comment, 'post': 1, 'keyboard': true},
      );
    });

    testWidgets('when you write a comment, go back, and tap the box again, '
        'then your words stand in it at rest, and in its sheet.', (
      tester,
    ) async {
      await openLocalDatabaseOnPhone(tester, backend);
      await openBox(tester);
      await tester.enterText(boxWords, 'A fix is on its way.');
      await tester.pump();

      await goBack(tester);
      final atRest = boxAtRestReads(tester);
      await openBox(tester);

      expect(
        (
          atRest: atRest,
          open: tester.widget<EditableText>(boxWords).controller.text,
        ),
        (atRest: 'A fix is on its way.', open: 'A fix is on its way.'),
      );
    });

    testWidgets(
      'when you write a comment, go back, and Release notes takes the issue, '
      'then the box opens on Comment, the side you wrote your words for.',
      (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);
        await openBox(tester);
        await tester.enterText(boxWords, 'A fix is on its way.');
        // The server keeps them, and their side, as you pause.
        await tester.pump(draftPause);
        await goBack(tester);
        await backend.giveIssue(
          MadeUp.harbor.id,
          6150,
          HarborAsk.releaseNotes.id,
          'Work on it.',
        );
        await waitOutMotion(tester);

        await openBox(tester);

        expect(
          tester.widget<BoxSwitch>(find.byType(BoxSwitch)).chosen,
          ReviewBox.comment,
        );
      },
    );

    testWidgets('when you write a comment and tap Cancel, '
        'then the sheet goes, your words in the box at rest (A701).', (
      tester,
    ) async {
      await openLocalDatabaseOnPhone(tester, backend);
      await openBox(tester);
      await tester.enterText(boxWords, 'A fix is on its way.');
      await tester.pump();

      await tapInBox(tester, IssueBox.cancelLabel);

      expect(
        (sheet: boxSheet.evaluate().length, reads: boxAtRestReads(tester)),
        (sheet: 0, reads: 'A fix is on its way.'),
      );
    });

    testWidgets(
      'when you write a comment, tap Cancel, Release notes drafts your reply, and you tap the box again, '
      'then your words stand in its sheet, on Comment (A701).',
      (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);
        await openBox(tester);
        await tester.enterText(boxWords, 'A fix is on its way.');
        await tester.pump();
        await tapInBox(tester, IssueBox.cancelLabel);
        backend.draftIssueReply(
          MadeUp.harbor.id,
          number,
          'Fixed in the next release.',
          by: HarborAsk.releaseNotes.id,
        );
        await waitOutMotion(tester);

        await openBox(tester);

        expect(
          (
            on: tester.widget<BoxSwitch>(find.byType(BoxSwitch)).chosen,
            words: tester.widget<EditableText>(boxWords).controller.text,
          ),
          (on: ReviewBox.comment, words: 'A fix is on its way.'),
        );
      },
    );

    testWidgets('when you turn the box to Note, write in it and tap Cancel, '
        'then the sheet goes, your words in the box at rest (A701).', (
      tester,
    ) async {
      await openLocalDatabaseOnPhone(tester, backend);
      await openBox(tester);
      await tapInBox(tester, BoxSwitch.noteLabel);
      await tester.enterText(boxWords, 'Say it needs a test of its own.');
      await tester.pump();

      await tapInBox(tester, IssueBox.cancelLabel);

      expect(
        (sheet: boxSheet.evaluate().length, reads: boxAtRestReads(tester)),
        (sheet: 0, reads: 'Say it needs a test of its own.'),
      );
    });

    testWidgets(
      'when you write a comment and press Ctrl+Enter, '
      "then Post's sheet takes the box's place, nothing on GitHub yet (A701).",
      (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);
        await openBox(tester);
        await tester.enterText(boxWords, 'A fix is on its way.');
        await tester.pump();

        await ctrlEnter(tester);
        await waitOutMotion(tester);

        expect(
          (
            box: boxSheet.evaluate().length,
            sheet: find.byType(PostReplySheet).evaluate().length,
            posted: backend.issueRepliesPosted.length,
          ),
          (box: 0, sheet: 1, posted: 0),
        );
      },
    );

    testWidgets(
      "when you write a comment, press Ctrl+Enter and go back from Post's sheet, "
      'then it waits on its card, nothing on GitHub (A701).',
      (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);
        await openBox(tester);
        await tester.enterText(boxWords, 'A fix is on its way.');
        await tester.pump();
        await ctrlEnter(tester);
        await waitOutMotion(tester);

        await goBack(tester);

        expect(
          (
            sheet: find.byType(PostReplySheet).evaluate().length,
            waits: repliesWaiting(tester).join('|'),
            posted: backend.issueRepliesPosted.length,
          ),
          (sheet: 0, waits: 'A fix is on its way.', posted: 0),
        );
      },
    );

    testWidgets(
      'when you write a comment and tap Post reply, '
      "then Post's sheet takes the box's place on your words, nothing on GitHub yet.",
      (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);
        await openBox(tester);
        await tester.enterText(boxWords, 'A fix is on its way.');
        await tester.pump();

        await tapInBox(tester, PostReplyButton.label);
        await waitOutMotion(tester);

        expect(
          {
            'box': boxSheet.evaluate().length,
            'sheet': find
                .descendant(
                  of: find.byType(PostReplySheet),
                  matching: find.text(
                    'A fix is on its way.',
                    findRichText: true,
                  ),
                )
                .evaluate()
                .length,
            'posted': backend.issueRepliesPosted.length,
          },
          {'box': 0, 'sheet': 1, 'posted': 0},
        );
      },
    );

    testWidgets(
      "when you write a comment, tap Post reply, and Post reply in Post's sheet, "
      'then GitHub gets your words, once, and the box stands empty.',
      (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);
        await openBox(tester);
        await tester.enterText(boxWords, 'A fix is on its way.');
        await tester.pump();
        await tapInBox(tester, PostReplyButton.label);
        await waitOutMotion(tester);

        await tester.tap(
          find.descendant(
            of: find.byType(PostReplySheet),
            matching: find.text(PostReplyButton.label),
          ),
        );
        await waitOutMotion(tester);

        expect(
          {
            'posted': backend.issueRepliesPosted,
            'sheet': find.byType(PostReplySheet).evaluate().length,
            'reads': boxAtRestReads(tester),
          },
          {
            'posted': [(MadeUp.harbor.id, 6150, 'A fix is on its way.')],
            'sheet': 0,
            'reads': 'Write a comment for GitHub',
          },
        );
      },
    );

    testWidgets('when you turn the box to Note, write and tap Send note, '
        "then Start's sheet asks who answers it, its ask your words.", (
      tester,
    ) async {
      await openLocalDatabaseOnPhone(tester, backend);
      await openBox(tester);
      await tapInBox(tester, BoxSwitch.noteLabel);
      await tester.enterText(boxWords, 'Which berth hits it?');
      await tester.pump();

      await tapInBox(tester, IssueBox.sendNoteLabel);
      await waitOutMotion(tester);

      expect(
        (box: boxSheet.evaluate().length, ask: askInStart(tester)),
        (box: 0, ask: 'Which berth hits it?'),
      );
    });

    testWidgets(
      'when you turn the box to Note, write, tap Send note, and tap New chat and Start chat in its Start, '
      'then a chat with no role starts with the note (A429; A806).',
      (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);
        await openBox(tester);
        await tapInBox(tester, BoxSwitch.noteLabel);
        await tester.enterText(boxWords, 'Which berth hits it?');
        await tester.pump();
        await tapInBox(tester, IssueBox.sendNoteLabel);
        await waitOutMotion(tester);
        await clickInStart(tester, 'New chat');

        await clickInStart(tester, 'Start chat');

        expect(
          (
            note: backend.issueStartNotes.single.$3.words,
            role: backend.launched.single.$5,
          ),
          (note: 'Which berth hits it?', role: null),
        );
      },
    );

    testWidgets('when you tap Threads with none on it, '
        "then the sheet says how to note its words.", (tester) async {
      await openLocalDatabaseOnPhone(tester, backend);

      await tester.tap(inIssueBar('Threads'));
      await waitOutMotion(tester);

      expect(
        find.descendant(
          of: threadsSheet,
          matching: find.text(
            'Hold a word to note it, or tap + and then a paragraph.',
          ),
        ),
        findsOneWidget,
      );
    });
  });

  group(
    "Given harbor's #6150 on the phone, Release notes on it, ten comments after quayside's,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborIssues.backend()
          ..tellIssue(
            MadeUp.harbor.id,
            longLocalDatabase(10).answeredBy(HarborAsk.releaseNotes.id),
          ),
      );

      testWidgets('when you scroll past its head, '
          'then its bar takes its title, over harbor and #6150.', (
        tester,
      ) async {
        await openLocalDatabaseOnPhone(tester, backend);

        await scrollIssue(tester, 400);

        expect(issueBarRead(tester), (
          'harbor could not create the local berth database',
          'harbor · #6150',
        ));
      });

      testWidgets('when you scroll past its head and back, '
          'then its bar reads Issues again.', (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);
        await scrollIssue(tester, 400);

        await scrollIssue(tester, -400);

        expect(issueBarRead(tester).$1, IssuePhoneBar.issuesLabel);
      });

      testWidgets("when you tap Release notes' face at its foot, "
          'then Release notes opens, over the issue.', (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);

        await tester.tap(find.bySemanticsLabel('Open Release notes'));
        await waitOutMotion(tester);

        expect(
          {
            'open': containerOf(tester).read(openChatIdProvider),
            'stack': phoneStack(tester),
          },
          {
            'open': HarborAsk.releaseNotes.id,
            'stack': ['Home', 'ProjectScreen', 'IssueScreen', 'ChatScreen'],
          },
        );
      });

      testWidgets('when you tap the box at rest, '
          'then it opens on Note.', (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);

        await openBox(tester);

        expect(
          tester.widget<BoxSwitch>(find.byType(BoxSwitch)).chosen,
          ReviewBox.note,
        );
      });

      testWidgets(
        'when you write a note in its box and tap Send note, '
        "then Release notes gets it on the whole issue, and its thread stands in the box's place.",
        (tester) async {
          await openLocalDatabaseOnPhone(tester, backend);
          await openBox(tester);
          await tester.enterText(boxWords, 'Say it needs a test of its own.');
          await tester.pump();

          await tapInBox(tester, IssueBox.sendNoteLabel);

          final note = threadOf(backend).single;
          expect(
            (
              path: note.path,
              words: note.words,
              box: boxSheet.evaluate().length,
              thread: find
                  .descendant(
                    of: threadsSheet,
                    matching: find.byType(SheetThread),
                  )
                  .evaluate()
                  .length,
            ),
            (
              path: issueNotePath,
              words: 'Say it needs a test of its own.',
              box: 0,
              thread: 1,
            ),
          );
        },
      );

      testWidgets(
        "when you hold socket path is too long in quayside's comment, "
        'then the toolbar offers Note first, then Copy.',
        (tester) async {
          await openLocalDatabaseOnPhone(tester, backend);

          await holdWords(tester, 'socket path is too long');

          expect(toolbarItems(tester).all.take(2), ['Note', 'Copy']);
        },
      );

      testWidgets(
        "when you hold socket path is too long in quayside's comment and tap Note, "
        'then the sheet comes up for your note, those words in sight above it.',
        (tester) async {
          await openLocalDatabaseOnPhone(tester, backend);

          await noteOnPhone(tester, 'socket path is too long');

          final words = wordsRectIn(
            tester,
            commentText,
            'socket path is too long',
          );
          final sheet = tester.getRect(
            find.descendant(
              of: threadsSheet,
              matching: find.byType(NewNoteCard),
            ),
          );
          expect(
            {
              'names them': find
                  .descendant(
                    of: threadsSheet,
                    matching: find.textContaining('socket path is too long'),
                  )
                  .evaluate()
                  .isNotEmpty,
              'above it': words.bottom <= sheet.top,
              'in sight':
                  words.top >= tester.getRect(find.byType(PagePhoneBar)).bottom,
            },
            {'names them': true, 'above it': true, 'in sight': true},
          );
        },
      );

      testWidgets(
        "when you send a note on socket path is too long, "
        'then Release notes gets it on those words, and its thread stands in the sheet.',
        (tester) async {
          await openLocalDatabaseOnPhone(tester, backend);
          await noteOnPhone(tester, 'socket path is too long');

          await sendInSheet(tester, 'Which berth hits it?');

          final note = threadOf(backend).single;
          expect(
            (
              path: note.path,
              words: note.words,
              quoted: note.quoted?.text,
              thread: find
                  .descendant(
                    of: threadsSheet,
                    matching: find.byType(SheetThread),
                  )
                  .evaluate()
                  .length,
            ),
            (
              path: commentPath,
              words: 'Which berth hits it?',
              quoted: 'socket path is too long',
              thread: 1,
            ),
          );
        },
      );

      testWidgets('when you tap + and then the paragraph of quayside, '
          'then the sheet comes up for a note on that paragraph whole.', (
        tester,
      ) async {
        await openLocalDatabaseOnPhone(tester, backend);

        await tester.tap(inIssueBar('Note'));
        await waitOutMotion(tester);
        await tester.tapAt(
          wordsLinesIn(tester, commentText, comment).first.center,
        );
        await waitOutMotion(tester);

        expect(
          tester
              .widget<NewNoteCard>(
                find.descendant(
                  of: threadsSheet,
                  matching: find.byType(NewNoteCard),
                ),
              )
              .element,
          comment,
        );
      });
    },
  );

  group(
    "Given harbor's #6150 on the phone, your note on quayside's words answered by Release notes,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborIssues.backend()
          ..tellIssue(
            MadeUp.harbor.id,
            longLocalDatabase(10).answeredBy(HarborAsk.releaseNotes.id),
          ),
      );

      /// Opens #6150 and notes the words, which Release notes answers, the
      /// thread standing in the sheet.
      Future<void> openThread(WidgetTester tester) async {
        await openLocalDatabaseOnPhone(tester, backend);
        await noteOnPhone(tester, 'socket path is too long');
        await sendInSheet(tester, 'Which berth hits it?');
        backend.replyInPageNote(
          FakeBackend.issuePageOf(number),
          'n1',
          'The one under a long user name.',
        );
        await waitOutMotion(tester);
      }

      testWidgets('when its thread stands in the sheet, '
          'then the words it is on stand marked above it, its answer in it.', (
        tester,
      ) async {
        await openThread(tester);

        final words = wordsRectIn(
          tester,
          commentText,
          'socket path is too long',
        );
        final thread = tester.getRect(find.byType(SheetThread));
        expect(
          {
            'above it': words.bottom <= thread.top,
            'answer': find
                .descendant(
                  of: threadsSheet,
                  matching: find.text(
                    'The one under a long user name.',
                    findRichText: true,
                  ),
                )
                .evaluate()
                .length,
          },
          {'above it': true, 'answer': 1},
        );
      });

      testWidgets('when you go back, '
          'then the sheet lists its threads.', (tester) async {
        await openThread(tester);

        await goBack(tester);

        expect(
          (
            list: find.byType(PageThreadList).evaluate().length,
            screen: phoneStack(tester).last,
          ),
          (list: 1, screen: 'IssueScreen'),
        );
      });

      testWidgets('when you go back twice, '
          'then the sheet is down, the issue still there.', (tester) async {
        await openThread(tester);

        await goBack(tester);
        await goBack(tester);

        expect(
          (up: sheetUp(tester), screen: phoneStack(tester).last),
          (up: false, screen: 'IssueScreen'),
        );
      });

      testWidgets('when you press Escape twice, '
          'then the sheet is down, the issue still there.', (tester) async {
        await openThread(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await waitOutMotion(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await waitOutMotion(tester);

        expect(
          (up: sheetUp(tester), screen: phoneStack(tester).last),
          (up: false, screen: 'IssueScreen'),
        );
      });

      testWidgets(
        'when Release notes opens over it and you press Escape, '
        'then the issue shows again, its thread still up in its sheet (A660).',
        (tester) async {
          await openThread(tester);
          await showChat(tester, HarborAsk.releaseNotes.id);
          final over = phoneStack(tester).last;

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await waitOutMotion(tester);

          expect(
            (
              over: over,
              screen: phoneStack(tester).last,
              thread: find.byType(SheetThread).evaluate().length,
            ),
            (over: 'ChatScreen', screen: 'IssueScreen', thread: 1),
          );
        },
      );

      testWidgets(
        'when Release notes opens over it and you press Alt+←, '
        'then the issue shows again, its thread still up in its sheet (A660).',
        (tester) async {
          await openThread(tester);
          await showChat(tester, HarborAsk.releaseNotes.id);
          final over = phoneStack(tester).last;

          await pressKey(tester, LogicalKeyboardKey.arrowLeft, alt: true);
          await waitOutMotion(tester);

          expect(
            (
              over: over,
              screen: phoneStack(tester).last,
              thread: find.byType(SheetThread).evaluate().length,
            ),
            (over: 'ChatScreen', screen: 'IssueScreen', thread: 1),
          );
        },
      );

      testWidgets('when you go back three times, '
          'then the list of issues stands again.', (tester) async {
        await openThread(tester);

        await goBack(tester);
        await goBack(tester);
        await goBack(tester);

        expect(phoneStack(tester), ['Home', 'ProjectScreen']);
      });

      testWidgets('when you tap Resolve, '
          'then the sheet goes back to its threads, none open.', (
        tester,
      ) async {
        await openThread(tester);

        await tester.tap(
          find.descendant(
            of: threadsSheet,
            matching: find.byType(ResolveButton),
          ),
        );
        await waitOutMotion(tester);

        expect(
          (
            list: find.byType(PageThreadList).evaluate().length,
            thread: find.byType(SheetThread).evaluate().length,
          ),
          (list: 1, thread: 0),
        );
      });
    },
  );

  group(
    "Given Release notes' draft of your reply to harbor's #6150 on the phone,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborIssues.backend()
          ..tellIssue(
            MadeUp.harbor.id,
            HarborIssues.localDatabaseGlance
                .answeredBy(HarborAsk.releaseNotes.id)
                .replied(
                  IssueReply(
                    words: 'A shorter berth path is on its way.',
                    at: HarborIssues.drawnAt,
                    byChat: HarborAsk.releaseNotes.id,
                  ),
                ),
          ),
      );

      testWidgets(
        'when the issue opens, '
        'then the draft stands on its card after its comments, drafted by Release notes.',
        (tester) async {
          await openLocalDatabaseOnPhone(tester, backend);

          final card = inIssue(find.byType(IssueReplyCard));
          expect(
            {
              'under':
                  tester.getRect(card).top >=
                  tester.getRect(commentText).bottom,
              'by': find
                  .descendant(
                    of: find.descendant(
                      of: card,
                      matching: find.byType(DraftedBy),
                    ),
                    matching: find.text('Release notes'),
                  )
                  .evaluate()
                  .length,
            },
            {'under': true, 'by': 1},
          );
        },
      );

      testWidgets("when you tap Post reply on its card, and in Post's sheet, "
          'then GitHub gets its words, once.', (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);

        await tester.tap(
          find.descendant(
            of: inIssue(find.byType(IssueReplyCard)),
            matching: find.text(PostReplyButton.label),
          ),
        );
        await waitOutMotion(tester);
        await tester.tap(
          find.descendant(
            of: find.byType(PostReplySheet),
            matching: find.text(PostReplyButton.label),
          ),
        );
        await waitOutMotion(tester);

        expect(backend.issueRepliesPosted, [
          (MadeUp.harbor.id, 6150, 'A shorter berth path is on its way.'),
        ]);
      });

      testWidgets(
        'when you tap ✎ on its card, '
        "then its words stand in its card's box where they stood, and nothing else to write in is drawn (L727).",
        (tester) async {
          await openLocalDatabaseOnPhone(tester, backend);
          final card = inIssue(find.byType(IssueReplyCard));
          final stood = wordsAt(tester, card, 'A shorter');

          await tester.tap(buttonIn(card, 'Edit'));
          await waitOutMotion(tester);

          expect(
            (
              holds: draftHolds(tester, card),
              stand: wordsAt(tester, card, 'A shorter'),
              foot: issueFoot.evaluate().length,
              sheet: boxSheet.evaluate().length,
            ),
            (
              holds: 'A shorter berth path is on its way.',
              stand: stood,
              foot: 0,
              sheet: 0,
            ),
          );
        },
      );

      testWidgets('when you tap ✎ on its card, change its words and tap Save, '
          'then your reply reads them, and its foot is back (L727).', (
        tester,
      ) async {
        await openLocalDatabaseOnPhone(tester, backend);
        final card = inIssue(find.byType(IssueReplyCard));
        await tester.tap(buttonIn(card, 'Edit'));
        await waitOutMotion(tester);
        await writeInDraft(tester, card, 'It is on its way.');

        await pressInDraft(tester, card, DraftInPlace.saveLabel);
        await waitOutMotion(tester);

        expect(
          (
            reply: tester.widget<IssueReplyCard>(card).reply.words,
            foot: issueFoot.evaluate().length,
          ),
          (reply: 'It is on its way.', foot: 1),
        );
      });
    },
  );

  testWidgets("Given harbor's #6150 opened on the phone, its read on its way, "
      'when the read comes, '
      'then Start and the box stand at its foot where they stay, at once.', (
    tester,
  ) async {
    final backend = backendOn()..holdIssue(MadeUp.harbor.id, 6150);
    await openLocalDatabaseOnPhone(tester, backend);
    final before = inFoot(StartIssueSheet.head).evaluate().length;

    backend.tellIssue(MadeUp.harbor.id, HarborIssues.localDatabaseGlance);
    await tester.pump();
    await tester.pump();
    final first = tester.getRect(boxAtRest);
    await waitOutMotion(tester);

    expect(
      {'before': before, 'box': tester.getRect(boxAtRest)},
      {'before': 0, 'box': first},
    );
  });

  testWidgets(
    "Given harbor's #6150 with Release notes' draft on it, opened on the desktop, "
    'when it opens on the phone, '
    "then its head, its comments and its draft say the desktop's words.",
    (tester) async {
      FakeBackend drafted() => HarborIssues.backend()
        ..tellIssue(
          MadeUp.harbor.id,
          HarborIssues.localDatabaseGlance
              .answeredBy(HarborAsk.releaseNotes.id)
              .replied(
                IssueReply(
                  words: 'A shorter berth path is on its way.',
                  at: HarborIssues.drawnAt,
                  byChat: HarborAsk.releaseNotes.id,
                ),
              ),
        );
      await openLocalDatabase(tester, drafted());
      final desktop = wordsOf(tester, inIssue(find.byType(IssueTalk)));
      await tester.pumpWidget(const SizedBox.shrink());

      await openLocalDatabaseOnPhone(tester, drafted());

      expect(wordsOf(tester, inIssue(find.byType(IssueTalk))), desktop);
    },
  );

  testWidgets(
    "Given harbor's #6150 on a phone on its side, "
    'when you hold words and tap Note, '
    'then the sheet comes up within the screen, its foot and its bar where they stood.',
    (tester) async {
      await openLocalDatabaseOnPhone(
        tester,
        backendOn(chat: HarborAsk.releaseNotes.id),
        size: phoneSideways,
      );

      await noteOnPhone(tester, 'socket path is too long');

      final sheet = tester.getRect(
        find.descendant(of: threadsSheet, matching: find.byType(NewNoteCard)),
      );
      expect(
        {
          'within':
              sheet.top >= tester.getRect(find.byType(PagePhoneBar)).bottom &&
              sheet.bottom <= phoneSideways.height,
          'overflowed': tester.takeException(),
        },
        {'within': true, 'overflowed': null},
      );
    },
  );

  group(
    "Given harbor's #6150 on a phone on its side, a note begun on its words,",
    () {
      Future<void> begin(WidgetTester tester) async {
        await openLocalDatabaseOnPhone(
          tester,
          backendOn(chat: HarborAsk.releaseNotes.id),
          size: phoneSideways,
        );
        await noteOnPhone(tester, 'socket path is too long');
      }

      testWidgets(
        'when the keyboard comes up and you write twenty lines, '
        "then the issue's bar is out of sight, and your words and their Send stand over the keyboard (A418).",
        (tester) async {
          await begin(tester);
          final before = find.byType(PagePhoneBar).evaluate().length;

          await raiseKeyboard(tester, 240);
          await waitOutMotion(tester);
          await tester.enterText(
            sheetWords,
            [for (var line = 1; line <= 20; line++) 'Line $line.'].join('\n'),
          );
          await waitOutMotion(tester);
          await waitOutMotion(tester);

          final over = phoneSideways.height - 240;
          expect(
            {
              'bar': (before, find.byType(PagePhoneBar).evaluate().length),
              'words': tester.getRect(sheetWords).bottom <= over,
              'send':
                  tester
                      .getRect(
                        find.descendant(
                          of: threadsSheet,
                          matching: find.byType(SendButton),
                        ),
                      )
                      .bottom <=
                  over,
              'overflowed': tester.takeException(),
            },
            {'bar': (1, 0), 'words': true, 'send': true, 'overflowed': null},
          );
        },
      );

      testWidgets('when you write twenty lines over the keyboard, and it goes, '
          "then the issue's bar stands again.", (tester) async {
        await begin(tester);
        await raiseKeyboard(tester, 240);
        await waitOutMotion(tester);
        await tester.enterText(
          sheetWords,
          [for (var line = 1; line <= 20; line++) 'Line $line.'].join('\n'),
        );
        await waitOutMotion(tester);
        await waitOutMotion(tester);
        final meanwhile = find.byType(PagePhoneBar).evaluate().length;

        await lowerKeyboard(tester, 240);
        await waitOutMotion(tester);

        expect(
          (meanwhile, find.byType(PagePhoneBar).evaluate().length),
          (0, 1),
        );
      });
    },
  );

  testWidgets(
    "Given harbor's #6150, which no chat works on, on a phone on its side, its box opened from its foot, "
    'when the keyboard comes up and you write twenty lines, '
    'then your words and Post reply stand over the keyboard (A418).',
    (tester) async {
      await openLocalDatabaseOnPhone(tester, backendOn(), size: phoneSideways);
      await openBox(tester);
      final words = find.descendant(
        of: boxSheet,
        matching: find.byType(EditableText),
      );

      await raiseKeyboard(tester, 200);
      await waitOutMotion(tester);
      await tester.enterText(
        words,
        [for (var line = 1; line <= 20; line++) 'Line $line.'].join('\n'),
      );
      await waitOutMotion(tester);

      final over = phoneSideways.height - 200;
      expect(
        {
          'words': tester.getRect(words).bottom <= over,
          'post':
              tester
                  .getRect(
                    find.descendant(
                      of: boxSheet,
                      matching: find.text(PostReplyButton.label),
                    ),
                  )
                  .bottom <=
              over,
          'overflowed': tester.takeException(),
        },
        {'words': true, 'post': true, 'overflowed': null},
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, a comment written in its box, the server slow to keep it, "
    'when you tap Post reply and go back to the list before it answers, '
    'then the list stands, with no sheet over it and nothing failing.',
    (tester) async {
      final backend = backendOn();
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      backend.issueRepliesWait.add(held.future);
      await openLocalDatabaseOnPhone(tester, backend);
      await openBox(tester);
      await tester.enterText(boxWords, 'A fix is on its way.');
      await tester.pump();
      await tapInBox(tester, PostReplyButton.label);

      await goBack(tester);
      await goBack(tester);
      held.complete();
      await waitOutMotion(tester);

      expect(
        {
          'stack': phoneStack(tester).last,
          'sheets': find.byType(PostReplySheet).evaluate().length,
          'failed': tester.takeException(),
        },
        {'stack': 'ProjectScreen', 'sheets': 0, 'failed': null},
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 on a phone 360 wide with its text at 130 %, "
    'when it opens, '
    'then its foot stands inside the screen, Start beside the box, nothing overflowing.',
    (tester) async {
      setTextScale(tester, largestBefore14);

      await openLocalDatabaseOnPhone(tester, backendOn(), size: narrowPhone);

      final start = tester.getRect(inFoot(StartIssueSheet.head));
      final box = tester.getRect(boxAtRest);
      expect(
        {
          'beside': start.right < box.left,
          'inside': start.left >= 0 && box.right <= narrowPhone.width,
          'room for the box': box.width > start.width / 2,
          'overflowed': tester.takeException(),
        },
        {
          'beside': true,
          'inside': true,
          'room for the box': true,
          'overflowed': null,
        },
      );
    },
  );

  group(
    "Given harbor's #6150 on its own screen on the phone, your reply First answer. waiting on it (A620),",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendReplied('First answer.');
      });

      testWidgets(
        'when Second thought. is written in its box and Post reply tapped, '
        'then one reply waits, Second thought. under First answer., a blank line between.',
        (tester) async {
          await openLocalDatabaseOnPhone(tester, backend);
          await openBox(tester);

          await tester.enterText(boxWords, 'Second thought.');
          await tester.pump();
          await tapInBox(tester, PostReplyButton.label);
          await waitOutMotion(tester);

          expect(repliesWaiting(tester), ['First answer.\n\nSecond thought.']);
        },
      );

      testWidgets(
        'when Half a comment is kept in its box, ✎ tapped on the reply, and it is saved as First answer, shorter., '
        'then one reply waits, as changed, and its box still holds Half a comment (L727).',
        (tester) async {
          await backend.setIssueDraft(
            MadeUp.harbor.id,
            number,
            'Half a comment',
          );
          await openLocalDatabaseOnPhone(tester, backend);
          final card = inIssue(find.byType(IssueReplyCard));

          await editReply(tester);
          await waitOutMotion(tester);
          await writeInDraft(tester, card, 'First answer, shorter.');
          await pressInDraft(tester, card, DraftInPlace.saveLabel);
          await waitOutMotion(tester);
          final waits = repliesWaiting(tester).join('|');
          await openBox(tester);

          expect(
            (
              waits: waits,
              box: tester.widget<EditableText>(boxWords).controller.text,
            ),
            (waits: 'First answer, shorter.', box: 'Half a comment'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 on its own screen on the phone, Release notes on it, and See this with a picture in its box, on Note, "
    'when its box is turned to Comment, Post reply tapped, and it is turned back to Note, '
    'then none waits, and its box stays up, both still in it (S516; A620).',
    (tester) async {
      await openLocalDatabaseOnPhone(
        tester,
        backendOn(chat: HarborAsk.releaseNotes.id),
        overrides: [
          GivenImages(
            files: [
              YourImage(
                name: 'gauge.png',
                bytes: searchScreen(width: 320, height: 160),
              ),
            ],
          ).override,
        ],
      );
      await openBox(tester);
      await tester.enterText(boxWords, 'See this');
      await tester.pump();
      await tester.tap(
        find.descendant(of: boxSheet, matching: find.byType(AttachButton)),
      );
      await deliver(tester);
      await waitOutMotion(tester);

      await turnBoxTo(tester, BoxSwitch.commentLabel);
      await tapInBox(tester, PostReplyButton.label);
      await waitOutMotion(tester);
      await turnBoxTo(tester, BoxSwitch.noteLabel);
      await waitOutMotion(tester);

      expect(
        (
          waiting: repliesWaiting(tester).length,
          words: withoutImageMarks(
            tester.widget<EditableText>(boxWords).controller.text,
          ).trim(),
          pictures: tester
              .widgetList<ImageChip>(
                find.descendant(of: boxSheet, matching: find.byType(ImageChip)),
              )
              .map((chip) => chip.image.name)
              .join(', '),
        ),
        (waiting: 0, words: 'See this', pictures: 'gauge.png'),
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 on its own screen on the phone, Release notes on it, and See this with gauge.png in its box, on Note, "
    'when its box is turned to Comment and the keyboard inserts a sticker, '
    'then gauge.png still shows in it, and the box says that GitHub takes no images (L735).',
    (tester) async {
      await openLocalDatabaseOnPhone(
        tester,
        backendOn(chat: HarborAsk.releaseNotes.id),
        overrides: [
          GivenImages(
            files: [
              YourImage(
                name: 'gauge.png',
                bytes: searchScreen(width: 320, height: 160),
              ),
            ],
          ).override,
        ],
      );
      await openBox(tester);
      await tester.enterText(boxWords, 'See this');
      await tester.pump();
      await tester.tap(
        find.descendant(of: boxSheet, matching: find.byType(AttachButton)),
      );
      await deliver(tester);
      await waitOutMotion(tester);

      await turnBoxTo(tester, BoxSwitch.commentLabel);
      await tester.showKeyboard(boxWords);
      await insertSticker(tester);

      expect(imagesIn(tester, boxSheet), (
        waiting: 'gauge.png',
        said: stayedOut,
      ));
    },
  );

  testWidgets(
    "Given harbor's #6150 opened on the phone as its connection went, "
    "when the connection is back, socket path is too long is held in quayside's comment and Note tapped, "
    'then the sheet comes up for your note (A620).',
    (tester) async {
      final backend = cutOffHarbor();
      await startOnIssuesPhone(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: SendsOnDevice()),
      );
      await showIssueTab(tester, IssueTab.community);
      backend.goAway();
      await tester.pump(const Duration(seconds: 5));
      await tapIssueRow(tester, number);

      backend.comeBack();
      await deliver(tester);
      await noteOnPhone(tester, 'socket path is too long');

      expect(
        find.descendant(of: threadsSheet, matching: find.byType(NewNoteCard)),
        findsOneWidget,
      );
    },
  );
}
