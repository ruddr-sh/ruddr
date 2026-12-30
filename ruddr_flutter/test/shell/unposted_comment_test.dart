import 'package:flutter/widgets.dart' show Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/unposted.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show PostReplyButton, PostReplySheet;
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show ReviewConversation;
import 'package:ruddr_flutter/src/shell/review_post.dart' show PostReviewSheet;

import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/unposted.dart';

// Your comment in a pull request's Conversation, under Unposted (A784; design
// page 153): its row says a comment with the rest, Post review… first while
// something of the review waits, then Post reply…, Delete taking all of it.

const _repository = HarborUnposted.repository;
const _words = 'Both do. It goes to 3.2.';

/// Your comment on PR #5602, [_words], kept on its card from another device.
Future<void> _answersElsewhere(FakeBackend backend) => backend.replyToIssue(
  MadeUp.harbor.id,
  HarborAsk.pull.number,
  _words,
  repository: _repository,
);

/// What the toast on show says of what was deleted.
String? _deletedSays(WidgetTester tester) => tester
    .widgetList<Text>(find.textContaining(' deleted'))
    .map((text) => text.data)
    .firstOrNull;

void main() {
  group("Given your comment on PR #5602 alone under Unposted,", () {
    late FakeBackend backend;

    setUp(() async {
      backend = HarborUnposted.backend();
      await _answersElsewhere(backend);
    });

    Future<void> show(WidgetTester tester) async {
      await startOnHarbor(tester, backend);
      await chooseTab(tester, 'Unposted');
    }

    testWidgets('when it shows, '
        'then its row says A comment and its words, with Post reply….', (
      tester,
    ) async {
      await show(tester);
      final says = unpostedRead(tester, 5602).skip(2).take(2).join(' / ');

      final mouse = await restOnUnposted(tester, 5602);

      expect(
        (says: says, acts: unpostedHoverRead(tester, 5602).join(', ')),
        (says: 'A comment / “$_words”', acts: 'Post reply…, Delete'),
      );
      await mouse.removePointer();
    });

    testWidgets(
      'when its Post reply… is clicked, and Post reply on the card, '
      "then GitHub gets it as #5602's comment, no review with it, and the tab goes.",
      (tester) async {
        await show(tester);
        await clickInHover(tester, 5602, 'Post reply…');

        await tester.tap(
          find.descendant(
            of: find.byType(PostReplySheet),
            matching: find.text(PostReplyButton.label),
          ),
        );
        await settle(tester);

        expect(
          (
            comments: [
              for (final (_, number, words) in backend.issueRepliesPosted)
                '#$number $words',
            ].join(' / '),
            reviews: backend.reviewsPosted.length,
            tabs: viewTabsRead(tester).length,
          ),
          (comments: '#5602 $_words', reviews: 0, tabs: 2),
        );
      },
    );

    testWidgets('when its row is clicked, '
        'then its review opens beside the list on its Conversation.', (
      tester,
    ) async {
      await show(tester);

      await tester.tap(unpostedRow(5602));
      await settle(tester);

      expect(find.byType(ReviewConversation), findsOneWidget);
    });

    testWidgets('when its Delete is clicked, '
        'then its row goes, the toast saying Reply deleted.', (tester) async {
      await show(tester);

      await clickInHover(tester, 5602, 'Delete');

      expect(
        (tabs: viewTabsRead(tester).length, says: _deletedSays(tester)),
        (tabs: 2, says: UnpostedKind.reply.deletedLabel),
      );
    });
  });

  group(
    "Given a comment on PR #5602's lines and your comment in its Conversation under Unposted,",
    () {
      late FakeBackend backend;

      setUp(() async {
        backend = HarborUnposted.backend();
        backend.reviewPostSheets[HarborAsk.page] = PullReview.sheetOf(
          comments: const [PullReview.firstComment],
          replies: const [],
          summary: null,
        );
        await backend.commentOnLines(
          HarborAsk.page,
          ReviewPage.note.path!,
          ReviewPage.second,
          'Return before keeping it.',
        );
        await _answersElsewhere(backend);
      });

      Future<void> show(WidgetTester tester) async {
        await startOnHarbor(tester, backend);
        await chooseTab(tester, 'Unposted');
      }

      testWidgets('when it shows, '
          'then one row says both, with Post review….', (tester) async {
        await show(tester);
        final says = unpostedRead(tester, 5602)[2];

        final mouse = await restOnUnposted(tester, 5602);

        expect(
          (
            rows: unpostedListed(tester).join(', '),
            says: says,
            acts: unpostedHoverRead(tester, 5602).join(', '),
          ),
          (
            rows: '5602',
            says: '1 comment, a comment',
            acts: 'Post review…, Delete',
          ),
        );
        await mouse.removePointer();
      });

      testWidgets('when its review is posted from its Post review…, '
          'then the row stays for your comment, with Post reply….', (
        tester,
      ) async {
        await show(tester);
        await clickInHover(tester, 5602, 'Post review…');
        await tester.tap(
          find.descendant(
            of: find.byType(PostReviewSheet),
            matching: find.text(PostReviewSheet.title),
          ),
        );
        await settle(tester);
        final says = unpostedRead(tester, 5602)[2];

        final mouse = await restOnUnposted(tester, 5602);

        expect(
          (says: says, acts: unpostedHoverRead(tester, 5602).join(', ')),
          (says: 'A comment', acts: 'Post reply…, Delete'),
        );
        await mouse.removePointer();
      });

      testWidgets("when its Delete is clicked, then its toast's Undo, "
          'then its row is back with both.', (tester) async {
        await show(tester);
        await clickInHover(tester, 5602, 'Delete');
        final after = viewTabsRead(tester).length;

        await tester.tap(find.text('Undo'));
        await settle(tester);
        await chooseTab(tester, 'Unposted');

        expect(
          (after: after, says: unpostedRead(tester, 5602)[2]),
          (after: 2, says: '1 comment, a comment'),
        );
      });
    },
  );

  testWidgets(
    'Given your comment on PR #5603, which merged before you posted it, under Unposted, '
    'when a mouse rests on its row, '
    'then its Post reply… stands there still, GitHub taking comments on it.',
    (tester) async {
      final merged = HarborUnposted.merged;
      final backend = HarborUnposted.backend(
        waits: [
          Unposted(
            key: merged.key,
            kind: UnpostedKind.review,
            repository: _repository,
            number: merged.number,
            title: merged.title,
            author: merged.author,
            state: UnpostedState.merged,
            page: merged.page,
            comment: true,
            words: _words,
            writtenAt: merged.writtenAt,
          ),
        ],
      );
      await startOnHarbor(tester, backend);
      await chooseTab(tester, 'Unposted');
      final says = unpostedRead(tester, 5603)[2];

      final mouse = await restOnUnposted(tester, 5603);

      expect(
        (says: says, acts: unpostedHoverRead(tester, 5603).join(', ')),
        (says: 'A comment', acts: 'Post reply…, Delete'),
      );
      await mouse.removePointer();
    },
  );
}
