import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show IssueReplyCard, PostReplyButton;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show BoxSwitch;

import '../shell/notes_test.dart' show noteCard, textField;
import '../shell/post_issue_test.dart' show actionIn, fieldOf;
import '../shell/review_notes_test.dart' show line44;
import '../support/fixtures.dart';
import '../support/folder_named.dart';
import '../support/issue_threads.dart' show backendOn, number;
import '../support/keys.dart' show shownTip;
import '../support/motion.dart' show settle;
import '../support/pages.dart' show letPageSettle;
import '../support/phone_issues.dart';
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart' show inIssue;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'note_images_test.dart' show openNotesOnPhone;
import 'projects_test.dart' show tapAndSettle;
import 'review_github_comment_test.dart' show openSheetOn;
import 'review_github_threads_test.dart' show inSheetThread;
import 'review_note_card_test.dart' show inSheetNote;
import 'review_pull_test.dart' show postAtFoot;

// On the phone, each place that posts on GitHub says when its words name a
// folder on your computer, as on the desktop (L649;
// test/shell/folder_named_test.dart), and a tap on the line shows the path
// whole.

const says = 'This names a folder on your PC:';

void main() {
  readsSemantics();

  group(
    "Given PR #212's review on the phone, its agent's comment on lines naming /home/you/code/harbor/logs/today/a.log,",
    () {
      const path = '/home/you/code/harbor/logs/today/a.log';

      Future<void> openPostSheetHere(WidgetTester tester) async {
        await openReviewOnPhone(
          tester,
          reviewSending(comment: 'It fails in $path.'),
        );
        await tester.tap(postAtFoot);
        await letPageSettle(tester);
      }

      testWidgets("when Post review at its list's foot is tapped, "
          'then its sheet says so, over Post review.', (tester) async {
        await openPostSheetHere(tester);

        expect(
          (
            read: folderLinesRead(tester).join(),
            over:
                tester.getBottomLeft(folderLine).dy <=
                tester.getTopLeft(postOnSheet).dy,
          ),
          (read: '$says $path', over: true),
        );
      });

      testWidgets('when Post review is tapped, and then the line, '
          'then its tip reads the path whole.', (tester) async {
        await openPostSheetHere(tester);

        await tester.tap(folderLine);
        await tester.pump();

        expect(
          find.descendant(
            of: shownTip,
            matching: find.text(path, findRichText: true),
          ),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given PR #212's review on the phone, no words of Post's sheet naming a folder,",
    () {
      Future<void> writeSummary(WidgetTester tester, String words) async {
        await tester.enterText(inPostSheet(find.byType(EditableText)), words);
        await letPageSettle(tester);
      }

      testWidgets(
        'when Post review is tapped and /home/you/a written in its summary, '
        'then its sheet says so.',
        (tester) async {
          await openReviewOnPhone(tester, reviewSending());
          await tester.tap(postAtFoot);
          await letPageSettle(tester);

          await writeSummary(tester, 'It runs in /home/you/a');

          expect(folderLinesRead(tester), ['$says /home/you/a']);
        },
      );

      testWidgets('when /home/you/a is written in its summary, then mended, '
          'then no line stands.', (tester) async {
        await openReviewOnPhone(tester, reviewSending());
        await tester.tap(postAtFoot);
        await letPageSettle(tester);
        await writeSummary(tester, 'It runs in /home/you/a');

        await writeSummary(tester, 'It runs in ~/a');

        expect(folderLinesRead(tester), isEmpty);
      });
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, a new note on the picker's line 44, its box on Comment, "
    'when /home/you/a is written in it, '
    'then a line says so.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(github: PullReview.githubOf(threads: const [])),
      );
      await openOnPhone(tester, 'picker.dart');
      await tester.longPress(phoneText(line44.trimLeft()));
      await letPageSettle(tester);
      await tester.tap(inSheetNote(find.text(BoxSwitch.commentLabel)));
      await letPageSettle(tester);

      await tester.enterText(
        inSheetNote(find.byType(EditableText)),
        'As /home/you/a says',
      );
      await letFootOpen(tester);

      expect(folderLinesRead(tester), ['$says /home/you/a']);
    },
  );

  testWidgets("Given tvaldez's thread on GitHub on the phone's sheet, "
      'when /home/you/a is written in its box, '
      'then a line says so.', (tester) async {
    await openReviewOnPhone(tester, PullReview.backend());
    await openSheetOn(tester, 'Lines 42–43  picker.dart');

    await tester.enterText(
      inSheetThread(find.byType(EditableText)),
      'As /home/you/a says',
    );
    await letFootOpen(tester);

    expect(folderLinesRead(tester), ['$says /home/you/a']);
  });

  testWidgets("Given harbor's #6150 on the phone, its box opened on Comment, "
      'when /home/you/a is written in it, '
      'then a line says so over Post reply.', (tester) async {
    await openLocalDatabaseOnPhone(tester, backendOn());
    await openBox(tester);

    await tester.enterText(
      find.descendant(of: boxSheet, matching: find.byType(EditableText)),
      'As /home/you/a says',
    );
    await letFootOpen(tester);

    expect(
      (
        read: folderLinesRead(tester).join(),
        over:
            tester.getBottomLeft(folderLine).dy <=
            tester
                .getTopLeft(
                  find.descendant(
                    of: boxSheet,
                    matching: find.text(PostReplyButton.label),
                  ),
                )
                .dy,
      ),
      (read: '$says /home/you/a', over: true),
    );
  });

  testWidgets(
    "Given harbor's #6150 on the phone, Release notes' draft of your reply naming /home/you/a, "
    'when it opens, '
    'then its card says so over Post reply (A804).',
    (tester) async {
      final backend = backendOn(chat: HarborAsk.releaseNotes.id)
        ..draftIssueReply(
          MadeUp.harbor.id,
          number,
          'As /home/you/a says.',
          by: HarborAsk.releaseNotes.id,
        );

      await openLocalDatabaseOnPhone(tester, backend);
      await letFootOpen(tester);

      expect(
        (
          read: folderLinesRead(tester).join(),
          over:
              tester.getBottomLeft(folderLine).dy <=
              tester
                  .getTopLeft(
                    find.descendant(
                      of: inIssue(find.byType(IssueReplyCard)),
                      matching: find.text(PostReplyButton.label),
                    ),
                  )
                  .dy,
        ),
        (read: '$says /home/you/a', over: true),
      );
    },
  );

  group(
    "Given Larch's note 'Fix it' on the phone, saying where it logs, /home/you/a.log,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = noteOnGitHub(
          Projects.larch,
          title: 'Fix it',
          text: 'It logs to /home/you/a.log.',
        ),
      );

      Future<void> openPostHere(WidgetTester tester) async {
        final card = noteCard('Fix it');
        await openNotesOnPhone(tester, backend);
        await tapAndSettle(tester, textField(card));
        await tapAndSettle(tester, actionIn(card, 'Post as an issue'));
      }

      testWidgets('when its Post as an issue is tapped, '
          'then the sheet says so.', (tester) async {
        await openPostHere(tester);

        expect(folderLinesRead(tester), ['$says /home/you/a.log']);
      });

      testWidgets(
        "when its Post as an issue is tapped and the sheet's text mended, "
        'then no line stands.',
        (tester) async {
          await openPostHere(tester);

          await tester.enterText(fieldOf('Text'), 'It logs to a.log.');
          await settle(tester);

          expect(folderLinesRead(tester), isEmpty);
        },
      );
    },
  );
}
