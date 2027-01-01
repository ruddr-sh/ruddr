import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show PostReplySheet;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxPreview, PendingReply, PreviewToggle;

import '../support/drafts_in_place.dart' show replyDraftedReading;
import '../support/fixtures.dart';
import '../support/github_tags.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone_issues.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart' show inIssue;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart' show conversation, openConversation;
import '../support/reviews.dart' show openReviewOnPhone;
import '../support/semantics.dart' show readsSemantics;
import '../support/thread_cards.dart' show writeIn;
import '../support/unposted.dart';
import 'project_unposted_test.dart' show pressUnpostedLong;
import 'review_github_comment_test.dart' show openSheetOn;
import 'review_github_threads_test.dart' show inSheetThread, sheetGitHubThread;

// GitHub's words with none of their tags on the phone (L772; github.md,
// *GitHub's words*; design page 162's `#phone`): the desktop's own pieces, in
// the phone's width, on an issue's screen, in a pull request's Conversation, and
// in a thread's sheet, whose Preview and draft read as GitHub will show them, as
// does the sheet that asks before a reply goes.

void main() {
  readsSemantics();

  testWidgets(
    'Given #6150 whose post writes each of its words by a tag GitHub draws, '
    'when it opens on the phone, '
    'then each is drawn as the Markdown that says the same.',
    (tester) async {
      final backend = backendOfIssue(
        '<!-- Say what you expected -->\n\n'
        '<h3>Tides</h3>\n\n'
        'H<sub>2</sub>O, 10<sup>3</sup> litres.<br>Press <kbd>K</kbd>.\n\n'
        '<div align="center"><b>bold</b>, <i>italic</i>, <code>code</code>, '
        '<del>struck</del>, <a href="https://example.com/tides">a link</a>'
        '</div>\n\n'
        '<ul><li>A List<String> of <b>stations</li></ul>\n\n'
        'Never `<sup>` in code.',
      );

      await openLocalDatabaseOnPhone(tester, backend);

      expect(postDrawn(tester), [
        '<b>Tides</b>',
        'H2O, 103 litres.\nPress K.',
        '<b>bold</b>, <i>italic</i>, <code>code</code>, <s>struck</s>, '
            '<u>a link</u>',
        '•',
        'A List<String> of <b>stations</b>',
        'Never <code><sup></code> in code.',
      ]);
    },
  );

  group(
    'Given #6150 open on the phone, its post holding a fold, What the log says, with another in it, Its times,',
    () {
      const post =
          '<details><summary>What the log says</summary>\n\n'
          'It waits.\n\n'
          '<details><summary>Its times</summary>\n\n1.8 s\n\n</details>\n\n'
          '</details>';
      late FakeBackend backend;

      setUp(
        () => backend = backendOfIssue(
          post,
          comments: ['Which sync?', 'The first.'],
        ),
      );

      testWidgets('when both are pressed, '
          'then the words of both show.', (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);

        await pressFold(tester, 'What the log says');
        await pressFold(tester, 'Its times');

        expect(postDrawn(tester), [
          'What the log says',
          'It waits.',
          'Its times',
          '1.8 s',
        ]);
      });

      testWidgets('when the outer is pressed, then a comment comes, '
          'then it stays open, its name where it was.', (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);
        await pressFold(tester, 'What the log says');
        final before = tester.getTopLeft(inIssue(drawn('What the log says')));

        await saysNow(
          tester,
          backend,
          post,
          comments: ['Which sync?', 'The first.', 'Same here.'],
        );

        expect(
          (
            at: tester.getTopLeft(inIssue(drawn('What the log says'))),
            open: postDrawn(tester).contains('It waits.'),
          ),
          (at: before, open: true),
        );
      });
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, its description raising a word, and tvaldez's comment on the picker's lines naming a key, "
    'when its Conversation opens, '
    'then none of their tags shows in it.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        backendOfPull(
          description: 'Holds 10<sup>3</sup> models.',
          review: 'Two things.',
          comments: ['Why does <kbd>Esc</kbd> return?'],
        ),
      );

      await openConversation(tester);

      expect(
        readIn(tester, conversation),
        allOf(
          contains('Holds 10 models.'),
          contains('Why does Esc return?'),
          isNot(contains('<')),
        ),
      );
    },
  );

  testWidgets(
    "Given tvaldez's thread on GitHub in its sheet on the phone, its box reading that <kbd>Esc</kbd> returns, "
    'when Preview is tapped, '
    'then the preview draws the key, as GitHub will.',
    (tester) async {
      await openReviewOnPhone(tester, PullReview.backend());
      await openSheetOn(tester, 'Lines 42–43  picker.dart');
      await writeIn(tester, sheetGitHubThread, 'Here <kbd>Esc</kbd> returns.');

      await tester.tap(
        inSheetThread(find.bySemanticsLabel(PreviewToggle.label)),
      );
      await letPageSettle(tester);

      expect(readIn(tester, find.byType(BoxPreview)), 'Here  returns.\nEsc');
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, its agent's draft in tvaldez's thread saying that <kbd>Esc</kbd> returns, "
    "when the thread's sheet opens, "
    'then the draft draws the key, as GitHub will.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        replyDraftedReading('Here <kbd>Esc</kbd> returns.'),
      );

      await openSheetOn(tester, 'Lines 42–43  picker.dart');

      expect(
        readIn(tester, find.byType(PendingReply)),
        allOf(contains('Here  returns.\nEsc'), isNot(contains('<'))),
      );
    },
  );

  testWidgets(
    "Given your reply to #5921 under Unposted on the phone, saying that <kbd>Esc</kbd> returns, "
    "when Post reply… is tapped in its row's menu, "
    'then the sheet that asks draws the key, as GitHub will (L778).',
    (tester) async {
      final backend = HarborUnposted.backend();
      await backend.replyToIssue(
        MadeUp.harbor.id,
        5921,
        'Here <kbd>Esc</kbd> returns.',
      );
      await startOnIssuesPhone(tester, backend);
      await chooseTab(tester, 'Unposted');

      await pressUnpostedLong(tester, 5921);
      await tester.tap(find.text('Post reply…'));
      await waitOutMotion(tester);

      expect(
        readIn(tester, find.byType(PostReplySheet)),
        allOf(contains('Here  returns.\nEsc'), isNot(contains('<'))),
      );
    },
  );
}
