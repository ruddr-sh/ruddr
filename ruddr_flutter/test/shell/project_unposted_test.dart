import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/model/unposted.dart';
import 'package:ruddr_flutter/src/shell/project_unposted.dart'
    show UnpostedTile;
import 'package:ruddr_flutter/src/shell/find_field.dart' show FindField;
import 'package:ruddr_flutter/src/shell/github_reach.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show PostReplySheet;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show GitHubThreadCard, PendingReply, PostedComment;
import 'package:ruddr_flutter/src/shell/project_issues.dart';
import 'package:ruddr_flutter/src/shell/project_prs.dart' show PullRequestTile;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/review_post.dart' show PostReviewSheet;

import '../support/app.dart' show deliver;
import '../support/begun.dart' show heldIn;
import '../support/fixtures.dart';
import '../support/issues.dart';
import '../support/motion.dart';
import '../support/post_cards.dart' show commentOn, postLine;
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart' show inPostSheet, postSheet;
import '../support/repository_door.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart'
    show inReviewCode, inReviewList, pressReviewKey, showReviewList;
import '../support/system.dart';
import '../support/thread_cards.dart' show gitHubCardOfNote;
import '../support/unposted.dart';

// What you haven't posted on GitHub, under Unposted in a project's PRs and
// its Issues on the desktop (A398; github.md, *Drafts has a list*; design
// page 122): the tab, there only while something waits; its rows; and Post,
// Delete with its Undo, and a click, from each.

/// Your comment on the lines of PR #5602's review, [words], as another
/// device writes it.
Future<void> commentElsewhere(FakeBackend backend, String words) =>
    backend.commentOnLines(
      HarborAsk.page,
      ReviewPage.note.path!,
      ReviewPage.second,
      words,
    );

/// The words of the toast on show, when it says [head]; none for no such
/// toast.
int toastsOf(String head) => find.text(head).evaluate().length;

/// Whether the field of the Issues' Find stands, rather than its glass.
bool findStands(WidgetTester tester) => find
    .descendant(of: find.byType(IssuesFind), matching: find.byType(FindField))
    .evaluate()
    .isNotEmpty;

/// Types [words] in the Issues' Find, its glass opened first.
Future<void> findIssue(WidgetTester tester, String words) async {
  await tester.tap(find.byType(IssuesFind));
  await settle(tester);
  await tester.enterText(
    find.descendant(
      of: find.byType(IssuesFind),
      matching: find.byType(EditableText),
    ),
    words,
  );
  await settle(tester);
}

/// What the line saying GitHub is out of reach says, once it stands over
/// [number]'s row.
String? reachLineOver(WidgetTester tester, int number) {
  final line = find.descendant(
    of: unpostedList,
    matching: find.byType(GitHubOutOfReach),
  );
  if (tester.getBottomLeft(line).dy >
      tester.getTopLeft(unpostedRow(number)).dy) {
    return null;
  }
  return tester
      .widget<Text>(find.descendant(of: line, matching: find.byType(Text)))
      .data;
}

void main() {
  const source = 'harbor-dev/harbor';
  const fork = 'harbor-owner/harbor';

  group(
    "Given harbor's PRs on Community, nothing of yours waiting for Post,",
    () {
      late FakeBackend backend;

      setUp(() => backend = HarborUnposted.backend());

      testWidgets('when they show, '
          'then their tabs are Collaborators and Community alone.', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);
        await chooseTab(tester, 'Community');

        expect(viewTabsRead(tester), ['Collaborators 27', 'Community 48']);
      });

      testWidgets(
        "when you comment on #5602's lines on another device, "
        'then Unposted 1 stands after the others, and Community still shows.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await chooseTab(tester, 'Community');

          await commentElsewhere(backend, 'Return before keeping it.');
          await settle(tester);

          expect(
            (
              tabs: viewTabsRead(tester).join(', '),
              listed: unpostedList.evaluate().length,
            ),
            (tabs: 'Collaborators 27, Community 48, Unposted 1', listed: 0),
          );
        },
      );

      testWidgets("when you comment on #5602's lines on another device, "
          'then midway the tab stands partly open in its place.', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);
        final before = tester.getSize(viewTabs).width;

        await commentElsewhere(backend, 'Return before keeping it.');
        await deliver(tester);
        await tester.pump(midMotion);
        final midway = tester.getSize(viewTabs).width;
        await settle(tester);
        final whole = tester.getSize(viewTabs).width;

        expect(
          (opens: midway > before, stillOpening: midway < whole),
          (opens: true, stillOpening: true),
        );
      });

      testWidgets(
        "when you comment on #5602's lines on another device, in reduced motion, "
        'then the tab stands whole in one frame.',
        (tester) async {
          setReducedMotion(tester);
          await startOnHarbor(tester, backend);

          await commentElsewhere(backend, 'Return before keeping it.');
          await deliver(tester);
          final first = tester.getSize(viewTabs).width;
          await settle(tester);

          expect(first, tester.getSize(viewTabs).width);
        },
      );
    },
  );

  group(
    'Given your reviews of #5007, kept here, of #5690, begun on GitHub, and of #5603, which merged since, listed under Unposted,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborUnposted.backend(waits: HarborUnposted.reviews),
      );

      Future<void> show(WidgetTester tester) async {
        await startOnHarbor(tester, backend);
        await chooseTab(tester, 'Unposted');
      }

      testWidgets(
        'when GitHub goes out of reach, last read 2 h before, '
        'then the line that says so stands over them, and each of them stays.',
        (tester) async {
          await show(tester);

          backend.pullRequestsOutOfReach(
            MadeUp.harbor.id,
            readAt: HarborPulls.drawnAt.subtract(const Duration(hours: 2)),
          );
          await deliver(tester);
          await settle(tester);

          expect(
            (
              line: reachLineOver(tester, 5007),
              rows: unpostedListed(tester).join(' '),
            ),
            (line: GitHubOutOfReach.labelOf('2 h'), rows: '5007 5690 5603'),
          );
        },
      );

      testWidgets('when they show, '
          'then those Post would take stand first, #5603 after them.', (
        tester,
      ) async {
        await show(tester);

        expect(unpostedListed(tester), [5007, 5690, 5603]);
      });

      testWidgets(
        'when they show, '
        "then #5007's row says what waits, its newest words' first line and that it was written 3 hours ago (L719).",
        (tester) async {
          await show(tester);

          expect(unpostedRead(tester, 5007), [
            'test: Berths no longer open as their tests are declared',
            '#5007 · nielsen',
            '6 comments, 2 replies, a summary',
            '“The declare phase still opens the pool, so a file that holds none of these pays for it too.”',
            '3 h',
          ]);
        },
      );

      testWidgets(
        'when they show, '
        "then #5690's row says your review was begun on GitHub, with no time.",
        (tester) async {
          await show(tester);

          expect(unpostedRead(tester, 5690), [
            'feat: Tide tables and their references name their schema',
            '#5690 · fxharbor',
            'Your review',
            'Begun on GitHub',
          ]);
        },
      );

      testWidgets(
        'when they show, '
        "then #5603's row says it merged before you posted them, 12 days ago.",
        (tester) async {
          await show(tester);

          expect(unpostedRead(tester, 5603), [
            'refactor(cli): Remove the hardcoded berth in relations',
            '#5603 · isakdock',
            '2 comments',
            'Merged before you posted them',
            '12 d',
          ]);
        },
      );

      testWidgets("when you rest on #5007's row, "
          'then its hover holds Post review… and Delete.', (tester) async {
        await show(tester);

        await restOnUnposted(tester, 5007);

        expect(unpostedHoverRead(tester, 5007), ['Post review…', 'Delete']);
      });

      testWidgets(
        "when you rest on #5690's row, "
        'then its hover holds Post review… alone, its review being on GitHub.',
        (tester) async {
          await show(tester);

          await restOnUnposted(tester, 5690);

          expect(unpostedHoverRead(tester, 5690), ['Post review…']);
        },
      );

      testWidgets("when you rest on #5603's row, "
          'then its hover holds Delete alone, its PR taking no review.', (
        tester,
      ) async {
        await show(tester);

        await restOnUnposted(tester, 5603);

        expect(unpostedHoverRead(tester, 5603), ['Delete']);
      });

      testWidgets(
        "when #5690's Post review… is clicked and GitHub can't give its review, "
        'then no sheet opens, and the toast says why.',
        (tester) async {
          await show(tester);

          await clickInHover(tester, 5690, 'Post review…');
          final reported = tester.takeException();

          expect(
            (
              sheets: find.byType(PostReviewSheet).evaluate().length,
              said: toastsOf('no review of #5690'),
              reported: reported is Refused,
            ),
            (sheets: 0, said: 1, reported: true),
          );
        },
      );

      testWidgets("when #5007's Delete is clicked and the server refuses it, "
          'then its row stays, and the toast says why.', (tester) async {
        backend.unpostedRefusal = 'the review is being posted';
        await show(tester);

        await clickInHover(tester, 5007, 'Delete');
        final reported = tester.takeException();

        expect(
          (
            listed: unpostedListed(tester).contains(5007),
            said: toastsOf('the review is being posted'),
            reported: reported is Refused,
          ),
          (listed: true, said: 1, reported: true),
        );
      });

      testWidgets('when the window is narrowed to 900, '
          "then no row's what waits stands over its title.", (tester) async {
        await startOnHarbor(tester, backend, window: const Size(900, 800));
        await chooseTab(tester, 'Unposted');

        expect(
          tester
              .getRect(inUnpostedRow(5007, find.textContaining('test: Berths')))
              .right,
          lessThan(
            tester
                .getRect(inUnpostedRow(5007, find.textContaining('6 comments')))
                .left,
          ),
        );
      });
    },
  );

  group(
    "Given a comment of yours on #5602's lines, and a review of it begun on GitHub, under Unposted,",
    () {
      late FakeBackend backend;

      setUp(() async {
        backend = HarborUnposted.backend(
          waits: [
            Unposted(
              key: 'review/2/5602',
              kind: UnpostedKind.review,
              repository: source,
              number: HarborAsk.pull.number,
              title: HarborAsk.pull.title,
              author: HarborAsk.pull.author,
              page: HarborAsk.page,
              begun: true,
            ),
          ],
        );
        await commentElsewhere(backend, 'Return before keeping it.');
      });

      testWidgets('when they show, '
          'then one row holds them, saying what waits here.', (tester) async {
        await startOnHarbor(tester, backend);
        await chooseTab(tester, 'Unposted');

        expect(
          (
            rows: unpostedListed(tester).join(', '),
            says: unpostedRead(tester, 5602).skip(2).take(2).join(' / '),
          ),
          (rows: '5602', says: '1 comment / “Return before keeping it.”'),
        );
      });

      testWidgets('when its Delete is clicked, '
          'then the row stays as your review begun on GitHub.', (tester) async {
        await startOnHarbor(tester, backend);
        await chooseTab(tester, 'Unposted');

        await clickInHover(tester, 5602, 'Delete');

        expect(
          unpostedRead(tester, 5602).skip(2).join(' / '),
          'Your review / Begun on GitHub',
        );
      });
    },
  );

  group(
    "Given a comment of yours on #5602's lines alone under Unposted, Community the tab before it,",
    () {
      late FakeBackend backend;

      setUp(() async {
        backend = HarborUnposted.backend();
        backend.reviewPostSheets[HarborAsk.page] = PullReview.sheetOf(
          comments: const [PullReview.firstComment],
          replies: const [],
          summary: null,
        );
        await commentElsewhere(backend, 'Return before keeping it.');
      });

      Future<void> show(WidgetTester tester) async {
        await startOnHarbor(tester, backend);
        await chooseTab(tester, 'Community');
        await chooseTab(tester, 'Unposted');
      }

      testWidgets('when it is discarded on another device, '
          'then the tab goes and Community shows again.', (tester) async {
        await show(tester);

        await backend.dropDraft(HarborAsk.page, 'n1');
        await settle(tester);

        expect(
          (
            tabs: viewTabsRead(tester).join(', '),
            listed: unpostedList.evaluate().length,
            lanes: {
              for (final row in tester.widgetList<PullRequestTile>(
                find.byType(PullRequestTile),
              ))
                row.row.lane.label,
            }.join(', '),
          ),
          (
            tabs: 'Collaborators 27, Community 48',
            listed: 0,
            lanes: 'Community',
          ),
        );
      });

      testWidgets(
        'when it is discarded on another device and another is written, '
        'then the tab comes back and Community still shows.',
        (tester) async {
          await show(tester);

          await backend.dropDraft(HarborAsk.page, 'n1');
          await settle(tester);
          await commentElsewhere(backend, 'One more.');
          await settle(tester);

          expect(
            (
              tabs: viewTabsRead(tester).last,
              listed: unpostedList.evaluate().length,
            ),
            (tabs: 'Unposted 1', listed: 0),
          );
        },
      );

      testWidgets('when its row is clicked, '
          'then its review opens beside the list, its row marked (A659).', (
        tester,
      ) async {
        await show(tester);

        await tester.tap(unpostedRow(5602));
        await settle(tester);

        expect(
          (
            review: pullReview.evaluate().length,
            marked: tester.widget<UnpostedTile>(unpostedRow(5602)).selected,
          ),
          (review: 1, marked: true),
        );
      });

      testWidgets('when its Post review… is clicked, '
          "then Post's own sheet opens over the list.", (tester) async {
        await show(tester);

        await clickInHover(tester, 5602, 'Post review…');

        expect(
          (
            sheets: find.byType(PostReviewSheet).evaluate().length,
            posted: backend.reviewsPosted.length,
          ),
          (sheets: 1, posted: 0),
        );
      });

      testWidgets(
        'when its Post review… is clicked, '
        "then Post's card stands under that button, its end on the button's (post-review/p1 A).",
        (tester) async {
          await show(tester);
          final mouse = await restOnUnposted(tester, 5602);
          final post = inUnpostedRow(5602, unpostedAct('Post review…'));
          final button = tester.getRect(post);

          await tester.tap(post);
          await mouse.removePointer();
          await settle(tester);

          final card = tester.getRect(postSheet);
          expect(
            (
              under: card.top >= button.bottom,
              onItsEnd: (card.right - button.right).abs() < .5,
            ),
            (under: true, onItsEnd: true),
          );
        },
      );

      testWidgets(
        "when its Post review… is clicked, Ready to land. written on its card, and its comment's line clicked there, "
        'then its review opens at that comment, you in its thread, and the card stays with your words (post-review/p1 A).',
        (tester) async {
          backend.reviewPostSheets[HarborAsk.page] = PullReview.sheetOf(
            comments: [
              commentOn(
                ReviewPage.picker,
                42,
                43,
                'Return before keeping it.',
                note: 'n1',
              ),
            ],
            replies: const [],
            summary: null,
          );
          await show(tester);
          await clickInHover(tester, 5602, 'Post review…');
          await tester.enterText(
            inPostSheet(find.byType(EditableText)),
            'Ready to land.',
          );
          await tester.pump();

          await tester.tap(postLine('Return before keeping it.'));
          await settle(tester);

          expect(
            (
              review: pullReview.evaluate().length,
              inIt: tester
                  .widget<GitHubThreadCard>(gitHubCardOfNote('n1'))
                  .focused,
              words: heldIn(tester, inPostSheet(find.byType(EditableText))),
            ),
            (review: 1, inIt: true, words: 'Ready to land.'),
          );
        },
      );

      testWidgets("when it is posted from its row's Post review…, "
          'then it goes once, and Community shows again with no tab.', (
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

        expect(
          (
            posted: backend.reviewsPosted.length,
            sheets: find.byType(PostReviewSheet).evaluate().length,
            tabs: viewTabsRead(tester).join(', '),
          ),
          (posted: 1, sheets: 0, tabs: 'Collaborators 27, Community 48'),
        );
      });

      testWidgets(
        "when it is posted from its row's Post review…, its review not opened yet and GitHub slow to answer, and its review is opened on its file meanwhile, "
        'then your comment stands in its thread there as posted, once, and no draft (A724).',
        (tester) async {
          final never = Completer<void>();
          addTearDown(never.complete);
          backend.reviewPostHeld = never.future;
          await show(tester);
          await clickInHover(tester, 5602, 'Post review…');
          await tester.tap(
            find.descendant(
              of: find.byType(PostReviewSheet),
              matching: find.text(PostReviewSheet.title),
            ),
          );
          await settle(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await settle(tester);

          await tester.tap(unpostedRow(5602));
          await settle(tester);
          await showReviewList(tester);
          await pressReviewKey(tester, 'Files');
          await tester.tap(inReviewList(find.text('picker.dart')).first);
          await settle(tester);

          expect(
            (
              posted: inReviewCode(
                find.byType(PostedComment),
              ).evaluate().length,
              drafts: inReviewCode(find.byType(PendingReply)).evaluate().length,
            ),
            (posted: 1, drafts: 0),
          );
        },
      );

      testWidgets(
        'when its Delete is clicked, '
        'then its draft is gone from its review, and the toast says so over its title.',
        (tester) async {
          await show(tester);

          await clickInHover(tester, 5602, 'Delete');

          expect(
            (
              dropped: backend.unpostedDropped.length,
              tabs: viewTabsRead(tester).join(', '),
              toast: toastsOf('Review deleted'),
            ),
            (dropped: 1, tabs: 'Collaborators 27, Community 48', toast: 1),
          );
        },
      );

      testWidgets("when its Delete is clicked, then its toast's Undo, "
          'then the tab is back with it, and Community still shows.', (
        tester,
      ) async {
        await show(tester);
        await clickInHover(tester, 5602, 'Delete');

        await tester.tap(find.text('Undo'));
        await settle(tester);

        expect(
          (
            tab: viewTabsRead(tester).last,
            listed: unpostedList.evaluate().length,
            toast: toastsOf('Review deleted'),
          ),
          (tab: 'Unposted 1', listed: 0, toast: 0),
        );
      });
    },
  );

  testWidgets(
    'Given your review of #5602 begun on GitHub alone, with no page here yet, under Unposted, '
    'when its Post review… is clicked, '
    "then its review's page is made and Post's sheet opens on it.",
    (tester) async {
      final backend = HarborUnposted.backend(
        waits: [
          Unposted(
            key: 'review/2/5602',
            kind: UnpostedKind.review,
            repository: source,
            number: HarborAsk.pull.number,
            title: HarborAsk.pull.title,
            author: HarborAsk.pull.author,
            begun: true,
          ),
        ],
      );
      await startOnHarbor(tester, backend);
      await chooseTab(tester, 'Unposted');

      await clickInHover(tester, 5602, 'Post review…');

      expect(
        (
          opened: backend.pullsOpened.length,
          on: tester
              .widgetList<PostReviewSheet>(find.byType(PostReviewSheet))
              .map((sheet) => sheet.page)
              .firstOrNull,
        ),
        (opened: 1, on: HarborAsk.page),
      );
    },
  );

  group(
    'Given harbor reading its source, a review of yours written for it and one for your fork,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborUnposted.backend(
          harbor: harborForked(
            source: source,
            fork: fork,
            ghDefault: fork,
            reads: source,
          ),
          waits: [
            HarborUnposted.review,
            const Unposted(
              key: 'review/2/fork/12',
              kind: UnpostedKind.review,
              repository: fork,
              number: 12,
              title: 'Tide tables of my own',
              author: 'harbor-owner',
              byYou: true,
              page: PageId(612),
              comments: 1,
              words: 'Keep this one here.',
            ),
          ],
        ),
      );

      testWidgets('when its Unposted shows, '
          "then it lists the source's alone.", (tester) async {
        await startOnHarbor(tester, backend);
        await chooseTab(tester, 'Unposted');

        expect(
          (tab: viewTabsRead(tester).last, rows: unpostedListed(tester).join()),
          (tab: 'Unposted 1', rows: '5007'),
        );
      });

      testWidgets('when your fork is picked, '
          "then it lists your fork's alone.", (tester) async {
        await startOnHarbor(tester, backend);
        await chooseTab(tester, 'Unposted');

        backend.pickedGitHub(MadeUp.harbor.id, fork);
        await settle(tester);

        expect(
          (tab: viewTabsRead(tester).last, rows: unpostedListed(tester).join()),
          (tab: 'Unposted 1', rows: '12'),
        );
      });
    },
  );

  testWidgets(
    "Given your review of #12, kept for Harbor-Dev/Harbor, as GitHub writes harbor's repository's name, "
    "when harbor's PRs show, "
    'then Unposted 1 stands after the others.',
    (tester) async {
      final backend = HarborUnposted.backend(
        waits: [
          const Unposted(
            key: 'review/2/12',
            kind: UnpostedKind.review,
            repository: 'Harbor-Dev/Harbor',
            number: 12,
            title: 'Tide tables',
            author: 'nielsen',
            page: PageId(612),
            comments: 1,
            words: 'Keep this one here.',
          ),
        ],
      );

      await startOnHarbor(tester, backend);

      expect(viewTabsRead(tester).last, 'Unposted 1');
    },
  );

  group("Given harbor's Issues, nothing of yours waiting for Post,", () {
    late FakeBackend backend;

    setUp(() => backend = HarborUnposted.backend());

    testWidgets(
      "when you leave words on the Reply side of #5921's box on another device, "
      'then Unposted 1 stands after the others.',
      (tester) async {
        await startOnIssues(tester, backend);

        await backend.setIssueDraft(
          MadeUp.harbor.id,
          5921,
          'Still in the box.',
        );
        await deliver(tester);
        await settle(tester);

        expect(viewTabsRead(tester).last, 'Unposted 1');
      },
    );

    testWidgets(
      "when you leave words on the Note side of #5921's box on another device, "
      'then no Unposted stands: they are for its agent.',
      (tester) async {
        await startOnIssues(tester, backend);

        await backend.setIssueDraft(
          MadeUp.harbor.id,
          5921,
          'Ask for a log.',
          note: true,
        );
        await deliver(tester);
        await settle(tester);

        expect(viewTabsRead(tester).join(' '), isNot(contains('Unposted')));
      },
    );

    testWidgets('when you reply to #5921 on another device, '
        'then Unposted 1 stands after the others.', (tester) async {
      await startOnIssues(tester, backend);

      await backend.replyToIssue(
        MadeUp.harbor.id,
        5921,
        'It happens once in ten.',
      );
      await settle(tester);

      expect(viewTabsRead(tester).last, 'Unposted 1');
    });

    testWidgets(
      "when Find's field shows and you reply to #5921 on another device, "
      'then Find rests as its glass.',
      (tester) async {
        await startOnIssues(tester, backend);
        final before = findStands(tester);

        await backend.replyToIssue(
          MadeUp.harbor.id,
          5921,
          'It happens once in ten.',
        );
        await settle(tester);

        expect(
          (before: before, after: findStands(tester)),
          (before: true, after: false),
        );
      },
    );

    testWidgets("when the head has no room for Find's field, "
        'then Find is its glass there, not gone.', (tester) async {
      await startOnHarbor(
        tester,
        backend,
        page: ProjectPage.issues,
        window: const Size(840, 700),
      );

      expect(
        (
          field: findStands(tester),
          glass: find
              .descendant(
                of: find.byType(IssuesFind),
                matching: unpostedAct(IssuesFind.hint),
              )
              .hitTestable()
              .evaluate()
              .length,
        ),
        (field: false, glass: 1),
      );
    });
  });

  group(
    'Given your reply to #6153, drafted by Docs pass, and yours to #5921, an issue of your own, listed under Unposted,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborUnposted.backend(waits: HarborUnposted.replies),
      );

      Future<void> show(WidgetTester tester) async {
        await startOnIssues(tester, backend);
        await chooseTab(tester, 'Unposted');
      }

      testWidgets(
        'when GitHub goes out of reach, last read 2 h before, '
        'then the line that says so stands over them, and each of them stays.',
        (tester) async {
          await show(tester);

          backend.issuesOutOfReach(
            MadeUp.harbor.id,
            readAt: HarborIssues.ago(const Duration(hours: 2)),
          );
          await deliver(tester);
          await settle(tester);

          expect(
            (
              line: reachLineOver(tester, 6153),
              rows: unpostedListed(tester).join(' '),
            ),
            (line: GitHubOutOfReach.labelOf('2 h'), rows: '6153 5921'),
          );
        },
      );

      testWidgets('when they show, '
          "then #6153's row says Docs pass drafted it, with its face.", (
        tester,
      ) async {
        await show(tester);

        expect(
          (says: unpostedRead(tester, 6153)[2], faces: facesIn(6153)),
          (says: 'Your reply, drafted by Docs pass', faces: 1),
        );
      });

      testWidgets(
        'when they show, '
        "then #5921's row says Your reply, by you, two days ago, with no agent's face.",
        (tester) async {
          await show(tester);

          expect(
            (
              says: unpostedRead(tester, 5921).skip(1).join(' / '),
              faces: facesIn(5921),
            ),
            (
              says:
                  "#5921 · you / Your reply / “It also happens with the analyzer's own runs, once in ten.” / 2 d",
              faces: 0,
            ),
          );
        },
      );

      testWidgets("when Find's glass is clicked, "
          'then its field stands with the keys in it.', (tester) async {
        await show(tester);

        await tester.tap(find.byType(IssuesFind));
        await settle(tester);

        expect(
          (
            field: findStands(tester),
            typing: tester
                .widget<EditableText>(
                  find.descendant(
                    of: find.byType(IssuesFind),
                    matching: find.byType(EditableText),
                  ),
                )
                .focusNode
                .hasFocus,
          ),
          (field: true, typing: true),
        );
      });

      testWidgets("when Find's glass is clicked, "
          'then midway its field stands partly open.', (tester) async {
        await show(tester);
        final glass = tester.getSize(find.byType(IssuesFind)).width;

        await tester.tap(find.byType(IssuesFind));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getSize(find.byType(IssuesFind)).width;
        await settle(tester);

        expect(
          (
            opens: midway > glass,
            stillOpening:
                midway < tester.getSize(find.byType(IssuesFind)).width,
          ),
          (opens: true, stillOpening: true),
        );
      });

      testWidgets('when dump is typed in Find, '
          'then #6153 alone is listed, whose words hold it.', (tester) async {
        await show(tester);

        await findIssue(tester, 'dump');

        expect(unpostedListed(tester), [6153]);
      });

      testWidgets('when a word none holds is typed in Find, '
          'then the list says No results.', (tester) async {
        await show(tester);

        await findIssue(tester, 'lighthouse');

        expect(
          (
            rows: unpostedListed(tester).length,
            says: find
                .descendant(of: unpostedList, matching: find.text('No results'))
                .evaluate()
                .length,
          ),
          (rows: 0, says: 1),
        );
      });

      testWidgets(
        'when dump is typed in Find, then Escape pressed and the keys leave it, '
        'then every row is back and Find is its glass again.',
        (tester) async {
          await show(tester);
          await findIssue(tester, 'dump');

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          FocusManager.instance.primaryFocus?.unfocus();
          await settle(tester);

          expect(
            (
              rows: unpostedListed(tester).join(', '),
              field: findStands(tester),
            ),
            (rows: '6153, 5921', field: false),
          );
        },
      );
    },
  );

  group('Given your reply to #5921, kept on its card, under Unposted,', () {
    late FakeBackend backend;

    setUp(() async {
      backend = HarborUnposted.backend();
      await backend.replyToIssue(
        MadeUp.harbor.id,
        5921,
        'It happens once in ten.',
      );
    });

    Future<void> show(WidgetTester tester) async {
      await startOnIssues(tester, backend);
      await chooseTab(tester, 'Unposted');
    }

    testWidgets('when its row is clicked, '
        "then #5921 opens in the list's place, your reply on its card.", (
      tester,
    ) async {
      await show(tester);

      await tester.tap(unpostedRow(5921));
      await settle(tester);

      expect(inIssue(find.text('It happens once in ten.')), findsOneWidget);
    });

    testWidgets('when its row is clicked, PR #5602 closing it, '
        'then its head says Closed by #5602 (A473).', (tester) async {
      backend.tellPullRequests(
        MadeUp.harbor.id,
        HarborIssues.pullsClosing(HarborIssues.testBerths),
      );
      await show(tester);

      await tester.tap(unpostedRow(5921));
      await settle(tester);

      expect(
        inIssue(find.text('Closed by #5602', findRichText: true)),
        findsOneWidget,
      );
    });

    testWidgets('when its row is clicked, then ‹, '
        'then Unposted shows again as you left it.', (tester) async {
      await show(tester);
      await tester.tap(unpostedRow(5921));
      await settle(tester);

      await tester.tap(buttonIn(issueView, 'Back to Issues'));
      await settle(tester);

      expect(unpostedListed(tester), [5921]);
    });

    testWidgets("when it is posted from its row's Post reply…, "
        'then GitHub has its words once, and the tab goes.', (tester) async {
      await show(tester);
      await clickInHover(tester, 5921, 'Post reply…');

      await tester.tap(
        find.descendant(
          of: find.byType(PostReplySheet),
          matching: find.text('Post reply'),
        ),
      );
      await settle(tester);

      expect(
        (
          posted: backend.issueRepliesPosted.map((each) => each.$3).join(', '),
          tabs: viewTabsRead(tester).length,
        ),
        (posted: 'It happens once in ten.', tabs: 3),
      );
    });

    testWidgets('when its Delete is clicked, '
        'then its card is gone from the issue, and the toast says so.', (
      tester,
    ) async {
      await show(tester);

      await clickInHover(tester, 5921, 'Delete');

      expect(
        (tabs: viewTabsRead(tester).length, toast: toastsOf('Reply deleted')),
        (tabs: 3, toast: 1),
      );
    });

    testWidgets('when #5921 closes on GitHub, '
        'then its row stays, saying it closed before you posted it.', (
      tester,
    ) async {
      await show(tester);

      backend.tellIssue(
        MadeUp.harbor.id,
        HarborUnposted.issue(
          open: false,
          reply: HarborUnposted.replyOf('It happens once in ten.'),
        ),
      );
      await settle(tester);

      expect(
        unpostedRead(tester, 5921).skip(2).take(2).join(' / '),
        'Your reply / Closed before you posted it',
      );
    });

    testWidgets(
      'when #5921 closes on GitHub and you rest on its row, '
      'then its hover still holds Post reply…, which GitHub takes, and Delete.',
      (tester) async {
        await show(tester);
        backend.tellIssue(
          MadeUp.harbor.id,
          HarborUnposted.issue(
            open: false,
            reply: HarborUnposted.replyOf('It happens once in ten.'),
          ),
        );
        await settle(tester);

        await restOnUnposted(tester, 5921);

        expect(unpostedHoverRead(tester, 5921), ['Post reply…', 'Delete']);
      },
    );
  });

  testWidgets(
    "Given your reply It happens once in ten. to #5921, and Still in the box. left in its box, under Unposted, "
    'when its Post reply… is clicked, '
    "then Post's sheet reads the two, a blank line between (A620).",
    (tester) async {
      final backend = HarborUnposted.backend()
        ..tellIssue(
          MadeUp.harbor.id,
          HarborUnposted.issue(
            reply: HarborUnposted.replyOf('It happens once in ten.'),
          ),
        );
      await backend.setIssueDraft(MadeUp.harbor.id, 5921, 'Still in the box.');
      await startOnIssues(tester, backend);
      await chooseTab(tester, 'Unposted');

      await clickInHover(tester, 5921, 'Post reply…');

      expect(
        (await backend.issuePostSheet(MadeUp.harbor.id, 5921)).words,
        'It happens once in ten.\n\nStill in the box.',
      );
    },
  );

  testWidgets("Given words of yours left in #5921's box, under Unposted, "
      'when its Post reply… is clicked, '
      "then they're kept as your reply, and Post's sheet reads them.", (
    tester,
  ) async {
    final backend = HarborUnposted.backend();
    await backend.setIssueDraft(MadeUp.harbor.id, 5921, 'Still in the box.');
    await startOnIssues(tester, backend);
    await chooseTab(tester, 'Unposted');

    await clickInHover(tester, 5921, 'Post reply…');

    expect(
      (
        kept: backend.issueBoxesKept.length,
        reads: find
            .descendant(
              of: find.byType(PostReplySheet),
              matching: find.text('Still in the box.'),
            )
            .evaluate()
            .length,
      ),
      (kept: 1, reads: 1),
    );
  });
}
