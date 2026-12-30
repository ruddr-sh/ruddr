import 'dart:io';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart' show Project;
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/shell/copy_button.dart' show CopyButton;
import 'package:ruddr_flutter/src/shell/issue_glance.dart';
import 'package:ruddr_flutter/src/shell/review_post.dart' show PostInset;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/review_conversation.dart' show TalkCard;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/app.dart' show deliver;
import '../support/fixtures.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';
import '../support/repository_door.dart' show harborForked, tellHarbor;

// An issue a PR closes, at a glance (A397; github-prs/p4 A; design page
// 98's lane, its glance state): a click on its badge or on its card opens
// it over the lane, grown from the click, as live.md's Glance opens a
// link; ✕, Esc and a click outside fold it back; its post and comments are
// read as a PR's Conversation does (A432), and the review's box keeps
// your reply as a draft until Post sends it through Post's sheet.

/// The network images ask for, stood in for: each address asked, kept,
/// none answered.
final class AvatarAsks implements HttpClient {
  final asked = <String>{};

  @override
  Future<HttpClientRequest> getUrl(Uri url) {
    asked.add(url.path);
    return Future.error(StateError('No avatar in the fixture'));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// What the glance's head reads, then its Closed by: each run of its words
/// in reading order, up to its thread.
List<String> glanceHeadRead(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(inGlance(find.byType(Text))))
    text.data ?? text.textSpan!.toPlainText(),
].take(7).toList();

/// The words of your one reply waiting for Post in the glance; null for
/// none.
String? pendingWords(WidgetTester tester) {
  final waiting = tester.widgetList<IssueReplyCard>(
    inGlance(find.byType(IssueReplyCard)),
  );
  return waiting.isEmpty ? null : waiting.single.reply.words;
}

/// What the glance's box holds.
String glanceBoxWords(WidgetTester tester) => tester
    .widget<EditableText>(inGlance(find.byType(EditableText)))
    .controller
    .text;

/// Writes [words] in the glance's box, or the draft edited there, and presses
/// Enter, which keeps them, and in the box opens Post's sheet.
Future<void> sendInGlance(WidgetTester tester, String words) async {
  await tester.enterText(inGlance(find.byType(EditableText)), words);
  await tester.pump();
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await waitOutMotion(tester);
}

/// Clicks the glance's button that says [label], and waits out what it
/// moves.
Future<void> clickInGlance(WidgetTester tester, String label) async {
  await tester.tap(
    inGlance(
      find.byWidgetPredicate(
        (widget) => widget is IconButtonGhost && widget.label == label,
      ),
    ),
  );
  await waitOutMotion(tester);
}

/// Post's sheet for the reply, while it shows.
Finder get postSheet => find.byType(PostReplySheet);

/// What Post's sheet reads, each run of its words in reading order.
List<String> postSheetRead(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: postSheet, matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
];

/// The words of the reply Post's sheet sends, as they read drawn: each run
/// of the paragraphs under its head, over who it goes as.
String postSheetWords(WidgetTester tester) => [
  for (final paragraph in tester.widgetList<RichText>(
    find.descendant(
      of: find.descendant(of: postSheet, matching: find.byType(PostInset)),
      matching: find.byType(RichText),
    ),
  ))
    paragraph.text.toPlainText(includePlaceholders: false),
].join(' ');

/// Clicks Post reply on the card your reply waits on in the glance, and
/// waits for its sheet.
Future<void> openPostSheet(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: inGlance(find.byType(IssueReplyCard)),
      matching: find.byType(PostReplyButton),
    ),
  );
  await waitOutMotion(tester);
}

/// Clicks Post reply on Post's sheet, and waits out what it moves.
Future<void> postFromSheet(WidgetTester tester) async {
  await tester.tap(
    find.descendant(of: postSheet, matching: find.text(PostReplyButton.label)),
  );
  await waitOutMotion(tester);
}

/// Where [rect] stands off where it would, grown about [from] to
/// [whole]'s size from it: none for a box growing from that point.
double offAbout(Rect rect, Rect whole, Offset from) {
  final scale = rect.width / whole.width;
  return (rect.topLeft - (from + (whole.topLeft - from) * scale)).distance;
}

void main() {
  group(
    "Given harbor's PRs on GitHub, #5690 closing #3410, and #3410 read with its post and three comments,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendWith([HarborPulls.glances[3410]!]);
      });

      testWidgets(
        "when #5690's badge of #3410 is clicked, "
        "then #3410 shows at a glance, its head reading its title, #3410 · open · who opened it when · 3 comments and its labels, then Closed by #5690, its title and jbollard (github-prs/p4 A).",
        (tester) async {
          await startOnHarbor(tester, backend);

          await clickBadge(tester, 3410);

          expect(glanceHeadRead(tester), [
            'Configure a database schema for each harbor',
            '#3410 · open · quayside opened it on Nov 15, 2025 · 3 comments',
            'enhancement',
            'area: models',
            'area: database',
            'Closed by #5690',
            'feat: Generate schema-qualified tables and migrations · jbollard',
          ]);
        },
      );

      testWidgets("when you rest on #5690's badge of #3410 and click its card, "
          'then its card goes and #3410 shows at a glance (github-prs/p4 A).', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);
        await restOnBadge(tester, 3410);

        await tester.tap(issueCard);
        await waitOutMotion(tester);

        expect(
          (
            card: issueCard.evaluate().length,
            glance: issueGlance.evaluate().length,
          ),
          (card: 0, glance: 1),
        );
      });

      testWidgets(
        "when #5690's badge of #3410 is clicked in a window tall enough to hold its thread whole, "
        'then its thread reads its post by quayside, Member, then ferrylane, quayside, Member, and driftnet, a contributor, untagged (A397, its answer 3).',
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);

          await clickBadge(tester, 3410);

          expect(glanceThreadRead(tester), [
            ('quayside', 'Member'),
            ('ferrylane', null),
            ('quayside', 'Member'),
            ('driftnet', null),
          ]);
        },
      );

      testWidgets(
        "when #5690's badge of #3410 is clicked, "
        "then its post's Markdown is drawn as a message's, no mark of it showing, and its block of yaml as a code block with its Copy.",
        (tester) async {
          await startOnHarbor(tester, backend);

          await clickBadge(tester, 3410);

          expect(
            (
              heading: inGlance(
                find.text('Problem to solve', findRichText: true),
              ).evaluate().length,
              marks: inGlance(
                find.textContaining('###', findRichText: true),
              ).evaluate().length,
              codeCopies: inGlance(
                find.byWidgetPredicate(
                  (widget) =>
                      widget is CopyButton && widget.label == 'Copy the code',
                ),
              ).evaluate().length,
            ),
            (heading: 1, marks: 0, codeCopies: 1),
          );
        },
      );

      testWidgets(
        "when #5690's badge of #3410 is clicked, "
        'then the glance grows from where it was clicked, partly midway and whole by motion.md\'s limit.',
        (tester) async {
          await startOnHarbor(tester, backend);
          final from = tester.getCenter(issueBadge(3410));

          await tester.tapAt(from);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getRect(issueGlance);
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getRect(issueGlance);
          await settle(tester);
          final whole = tester.getRect(issueGlance);

          expect(
            (
              smaller: midway.width < whole.width,
              aboutTheClick: offAbout(midway, whole, from) < 1,
              atLimit: atLimit == whole,
            ),
            (smaller: true, aboutTheClick: true, atLimit: true),
          );
        },
      );
    },
  );

  group("Given #3410 at a glance, opened from #5690's badge,", () {
    late FakeBackend backend;

    setUp(() {
      backend = backendWith([HarborPulls.glances[3410]!]);
    });

    testWidgets(
      'when Escape is pressed, '
      'then it folds back, partly midway and gone by motion.md\'s limit, the lane under it.',
      (tester) async {
        await startOnHarbor(tester, backend);
        await clickBadge(tester, 3410);
        final whole = tester.getRect(issueGlance);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getRect(issueGlance);
        await tester.pump(motionLimit - midMotion);
        await tester.pump();

        expect(
          (
            midway: midway.width < whole.width && midway.width > 0,
            gone: issueGlance.evaluate().length,
            lane: prsLane.hitTestable().evaluate().length,
          ),
          (midway: true, gone: 0, lane: 1),
        );
      },
    );

    testWidgets('when its ✕ is clicked, '
        'then it folds away.', (tester) async {
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);

      await clickInGlance(tester, IssueGlanceOver.closeLabel);

      expect(issueGlance.evaluate(), isEmpty);
    });

    testWidgets('when the dimmed lane beside it is clicked, '
        'then it folds away.', (tester) async {
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);
      final lane = tester.getRect(prsLane);

      final shown = issueGlance.evaluate().length;
      await tester.tapAt(Offset(lane.right - 20, lane.center.dy));
      await waitOutMotion(tester);

      expect(
        (shown: shown, after: issueGlance.evaluate().length),
        (shown: 1, after: 0),
      );
    });

    testWidgets('when a click lands in the window outside the lane, '
        'then it folds away.', (tester) async {
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);
      final lane = tester.getRect(prsLane);

      final shown = issueGlance.evaluate().length;
      await tester.tapAt(Offset(lane.left - 20, lane.center.dy));
      await waitOutMotion(tester);

      expect(
        (shown: shown, after: issueGlance.evaluate().length),
        (shown: 1, after: 0),
      );
    });

    testWidgets('when a click lands on its own post, '
        'then it stays open.', (tester) async {
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);

      await tester.tap(
        inGlance(find.text('Problem to solve', findRichText: true)),
      );
      await waitOutMotion(tester);

      expect(issueGlance.evaluate(), hasLength(1));
    });
  });

  testWidgets(
    "Given #3410 at a glance, opened from #5690's badge, and the browser to open links in, "
    "when its GitHub's door is clicked, "
    "then #3410's page on GitHub opens in the browser.",
    (tester) async {
      final links = OpenedLinks();
      await startOnHarbor(
        tester,
        backendWith([HarborPulls.glances[3410]!]),
        overrides: [links.override],
      );
      await clickBadge(tester, 3410);

      await clickInGlance(tester, IssueGlanceOver.gitHubLabel);

      expect(links.opened, [
        (
          Uri.parse('https://github.com/harbor-dev/harbor/issues/3410'),
          LaunchMode.externalApplication,
        ),
      ]);
    },
  );

  group(
    'Given #3410 at a glance in a window tall enough to hold it whole, with no reply of yours,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendWith([HarborPulls.glances[3410]!]);
      });

      testWidgets(
        'when you write a reply in its box and press Enter, '
        "then Post's sheet opens on it, and it stands under its comments as Your reply, Draft, nothing reaching GitHub (A397, its answer 1; A432; A701).",
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);

          await sendInGlance(tester, 'Thanks, a first cut is in #5690.');

          expect(
            (
              sheet: postSheet.evaluate().length,
              thread: glanceThreadRead(tester).last,
              words: pendingWords(tester),
              posted: backend.issueRepliesPosted.length,
            ),
            (
              sheet: 1,
              thread: (IssueReplyCard.title, 'Draft'),
              words: 'Thanks, a first cut is in #5690.',
              posted: 0,
            ),
          );
        },
      );

      testWidgets(
        'when its box is clicked, nothing written, and its Post reply, '
        'then no sheet opens.',
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);

          await tester.tap(inGlance(find.byType(EditableText)));
          await waitOutMotion(tester);
          await tester.tap(
            inGlance(find.byType(PostReplyButton)).hitTestable(),
          );
          await waitOutMotion(tester);

          expect(postSheet.evaluate(), isEmpty);
        },
      );
    },
  );

  group(
    'Given #3410 at a glance in a window tall enough to hold it whole, your reply to it waiting for Post,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendWith([HarborPulls.glances[3410]!.replied(yourReply)]);
      });

      testWidgets(
        'when Post reply is clicked, '
        "then Post's sheet reads your reply's words and who it goes as, and no more (post-review/p1 A).",
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);

          await openPostSheet(tester);

          expect(
            (
              head: postSheetRead(tester).first,
              words: postSheetWords(tester),
              as: postSheetRead(
                tester,
              ).where((words) => words.startsWith('As ')).join(' / '),
            ),
            (
              head: 'Post your reply to #3410',
              words: 'A first cut is in #5690: default_schema under database.',
              as: 'As harbor-owner',
            ),
          );
        },
      );

      testWidgets(
        "when Post reply is clicked, and its sheet's Post reply, "
        'then your reply goes to GitHub once, the sheet closes, and the glance reads it among its comments as You, Member, none waiting (L719).',
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);

          await openPostSheet(tester);
          await postFromSheet(tester);

          expect(
            (
              posts: backend.issueRepliesPosted.length,
              posted: backend.issueRepliesPosted.last,
              sheet: postSheet.evaluate().length,
              thread: glanceThreadRead(tester).last,
              waiting: pendingWords(tester),
            ),
            (
              posts: 1,
              posted: (MadeUp.harbor.id, 3410, yourReply.words),
              sheet: 0,
              thread: ('You', 'Member'),
              waiting: null,
            ),
          );
        },
      );

      testWidgets(
        "when Post reply is clicked and a click lands on its sheet's words, "
        'then the sheet and the glance both stay.',
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);

          await openPostSheet(tester);
          await tester.tap(
            find.descendant(
              of: postSheet,
              matching: find.text('Post your reply to #3410'),
            ),
          );
          await waitOutMotion(tester);

          expect(
            (
              sheet: postSheet.evaluate().length,
              glance: issueGlance.evaluate().length,
            ),
            (sheet: 1, glance: 1),
          );
        },
      );

      testWidgets(
        'when Post reply is clicked, '
        "then Post's card stands beside that button, its end on the button's (post-review/p1 A).",
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);
          final button = tester.getRect(
            inGlance(
              find.descendant(
                of: find.byType(IssueReplyCard),
                matching: find.byType(PostReplyButton),
              ),
            ),
          );

          await openPostSheet(tester);

          final card = tester.getRect(postSheet);
          expect(
            (
              beside: card.top >= button.bottom || card.bottom <= button.top,
              onItsEnd: (card.right - button.right).abs() < .5,
            ),
            (beside: true, onItsEnd: true),
          );
        },
      );

      testWidgets(
        "when Post reply is clicked and a click lands on the glance's title, "
        'then the card goes and the glance stays, nothing posted (post-review/p1 A).',
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);
          await openPostSheet(tester);

          await tester.tapAt(
            tester.getTopLeft(issueGlance) + const Offset(24, 24),
          );
          await waitOutMotion(tester);

          expect(
            (
              card: postSheet.evaluate().length,
              glance: issueGlance.evaluate().length,
              posted: backend.issueRepliesPosted.length,
            ),
            (card: 0, glance: 1, posted: 0),
          );
        },
      );

      testWidgets('when Post reply is clicked and Escape is pressed, '
          'then the sheet closes and the glance stays.', (tester) async {
        await startOnHarbor(tester, backend, window: tallWindow);
        await clickBadge(tester, 3410);

        await openPostSheet(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await waitOutMotion(tester);

        expect(
          (
            sheet: postSheet.evaluate().length,
            glance: issueGlance.evaluate().length,
          ),
          (sheet: 0, glance: 1),
        );
      });

      testWidgets(
        'when Edit is clicked on your reply, and its words changed and saved by Enter, '
        'then your one reply waiting reads them.',
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);

          await clickInGlance(tester, 'Edit');
          await sendInGlance(tester, 'A first cut is in #5690.');

          expect(pendingWords(tester), 'A first cut is in #5690.');
        },
      );

      testWidgets('when Delete is clicked on your reply, '
          'then it goes, nothing reaching GitHub.', (tester) async {
        await startOnHarbor(tester, backend, window: tallWindow);
        await clickBadge(tester, 3410);

        await clickInGlance(tester, 'Delete');

        expect(
          (
            waiting: pendingWords(tester),
            posted: backend.issueRepliesPosted.length,
          ),
          (waiting: null, posted: 0),
        );
      });
    },
  );

  group(
    'Given #3410 at a glance in a window tall enough to hold it whole, your reply to it waiting for Post, and GitHub refusing it,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendWith([HarborPulls.glances[3410]!.replied(yourReply)])
          ..issuePostRefusal = 'Validation Failed: the issue is locked';
      });

      testWidgets(
        "when Post reply is clicked, and its sheet's Post reply, "
        "then the sheet stays open saying why in GitHub's words, and your reply stays waiting.",
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);

          await openPostSheet(tester);
          await postFromSheet(tester);

          expect(
            (
              why: find
                  .descendant(
                    of: postSheet,
                    matching: find.text(
                      'Validation Failed: the issue is locked',
                    ),
                  )
                  .evaluate()
                  .length,
              waiting: pendingWords(tester),
              posted: backend.issueRepliesPosted.length,
            ),
            (why: 1, waiting: yourReply.words, posted: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given harbor's PRs on GitHub, #5690 closing #3410, and #3410's read not come yet, "
    "when #5690's badge of #3410 is clicked, "
    "then the glance shows #3410 in its head and its wait in its thread's place.",
    (tester) async {
      final backend = backendWith([HarborPulls.glances[3410]!])
        ..holdIssue(MadeUp.harbor.id, 3410);
      await startOnHarbor(tester, backend);

      await tester.tap(issueBadge(3410));
      await tester.pump();
      await tester.pump(onItsWayAfter);
      await waitOutMotion(tester);

      expect(
        (
          head: glanceHeadRead(tester).first,
          wait: inGlance(find.text('Reading #3410…')).evaluate().length,
          thread: glanceThreadRead(tester).length,
        ),
        (head: '#3410', wait: 1, thread: 0),
      );
    },
  );

  testWidgets(
    "Given #3410 at a glance with twenty comments, scrolled to its foot, "
    "when you write a reply in its box, press Enter and cancel Post's sheet, "
    'then the thread keeps its foot in view, your reply in sight (motion.md, *The thread*).',
    (tester) async {
      final base = HarborPulls.glances[3410]!;
      final busy = IssueGlance(
        number: base.number,
        title: base.title,
        labels: base.labels,
        url: base.url,
        post: base.post,
        comments: [
          for (var index = 1; index <= 20; index++)
            IssueComment(
              id: 78000 + index,
              login: 'ferrylane',
              at: base.post.at.add(Duration(days: index)),
              body: 'A thought on the schema draft, number $index.',
            ),
        ],
        login: base.login,
      );
      final backend = backendWith([busy]);
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);
      await scrollGlanceToFoot(tester);
      final atFoot = inGlance(
        find.text(
          'A thought on the schema draft, number 20.',
          findRichText: true,
        ),
      ).hitTestable().evaluate().length;

      await sendInGlance(tester, 'Thanks, a first cut is in #5690.');
      await tester.tap(buttonIn(postSheet, 'Close'));
      await waitOutMotion(tester);

      expect(
        (
          atFoot: atFoot,
          reply: inGlance(
            find.text('Thanks, a first cut is in #5690.', findRichText: true),
          ).hitTestable().evaluate().length,
        ),
        (atFoot: 1, reply: 1),
      );
    },
  );

  testWidgets(
    'Given #3410 at a glance at 23:59 on New Year\'s Eve in a window tall enough to hold it whole, a comment of 23:58 in it, '
    'when the clock passes midnight, '
    'then that comment\'s card, which read its hour, reads Yesterday (L719).',
    (tester) async {
      final base = HarborPulls.glances[3410]!;
      final late = IssueGlance(
        number: base.number,
        title: base.title,
        url: base.url,
        post: base.post,
        comments: [
          IssueComment(
            id: 78101,
            login: 'ferrylane',
            at: DateTime(2026, 12, 31, 23, 58),
            body: 'The schema draft reads well.',
          ),
        ],
        login: base.login,
      );
      await startOnHarbor(
        tester,
        backendWith([late]),
        at: DateTime(2026, 12, 31, 23, 59),
        window: tallWindow,
      );
      await clickBadge(tester, 3410);
      final before = [
        inGlance(find.textContaining('commented · 23:58')).evaluate().length,
        inGlance(
          find.textContaining('commented · Yesterday'),
        ).evaluate().length,
      ];

      await tester.pump(const Duration(minutes: 2));
      await tester.pump();

      expect(
        [
          ...before,
          inGlance(find.textContaining('commented · 23:58')).evaluate().length,
          inGlance(
            find.textContaining('commented · Yesterday'),
          ).evaluate().length,
        ],
        [1, 0, 0, 1],
      );
    },
  );

  testWidgets(
    "Given an issue at a glance in a window tall enough to hold it whole, whose post and a comment share GitHub's number, "
    "when #5690's badge of #3410 is clicked, "
    'then its thread draws both.',
    (tester) async {
      final base = HarborPulls.glances[3410]!;
      final shared = IssueGlance(
        number: base.number,
        title: base.title,
        url: base.url,
        post: base.post,
        comments: [
          IssueComment(
            id: base.post.id,
            login: 'ferrylane',
            at: base.post.at.add(const Duration(days: 1)),
            body: 'Same number as the post.',
          ),
        ],
        login: base.login,
      );
      await startOnHarbor(tester, backendWith([shared]), window: tallWindow);

      await clickBadge(tester, 3410);

      expect(glanceThreadRead(tester), [
        ('quayside', 'Member'),
        ('ferrylane', null),
      ]);
    },
  );

  group(
    'Given a Community lane, #24 closing #4007, and #4007 read with its post and its comment,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborPulls.backend(
          [
            pr(
              24,
              days: 20,
              lane: PullRequestLane.community,
              closes: [HarborPulls.issues[4007]!],
            ),
          ],
          issues: [HarborPulls.glances[4007]!],
        ),
      );

      testWidgets(
        "when you click Community, then #24's badge of #4007, "
        "then #4007 shows at a glance, its title, then Closed by #24 (github-prs/p4 A).",
        (tester) async {
          await startOnHarbor(tester, backend);
          await showLane(tester, PullRequestLane.community);
          await waitOutMotion(tester);

          await clickBadge(tester, 4007);

          expect(
            (
              title: glanceHeadRead(tester).first,
              closedBy: inGlance(
                find.text('Closed by #24', findRichText: true),
              ).evaluate().length,
            ),
            (
              title: 'Tide tables read differently in the CLI and the server',
              closedBy: 1,
            ),
          );
        },
      );

      testWidgets(
        "when you click Community, rest on #24's badge of #4007 and click its card, "
        'then its card goes and #4007 shows at a glance (github-prs/p4 A).',
        (tester) async {
          await startOnHarbor(tester, backend);
          await showLane(tester, PullRequestLane.community);
          await waitOutMotion(tester);
          await restOnBadge(tester, 4007);

          await tester.tap(issueCard);
          await waitOutMotion(tester);

          expect(
            (
              card: issueCard.evaluate().length,
              glance: glanceHeadRead(tester).first,
            ),
            (
              card: 0,
              glance: 'Tide tables read differently in the CLI and the server',
            ),
          );
        },
      );
    },
  );

  testWidgets(
    'Given #3410 with eighty comments, each by its own login with its own avatar on GitHub, '
    "when #5690's badge of #3410 is clicked, "
    "then the first comment's avatar is asked for, and the last's, out of view, isn't.",
    (tester) async {
      final asks = AvatarAsks();
      final base = HarborPulls.glances[3410]!;
      final long = IssueGlance(
        number: base.number,
        title: base.title,
        url: base.url,
        post: base.post,
        comments: [
          for (var number = 1; number <= 80; number++)
            IssueComment(
              id: 79000 + number,
              login: 'harbor-hand-$number',
              avatarUrl: 'https://avatars.invalid/$number.png',
              at: base.post.at.add(Duration(days: number)),
              body: 'On the schema names, a thought numbered $number.',
            ),
        ],
        login: base.login,
      );
      // The images' network is the stand-in's while the test runs alone,
      // as flutter_test checks it's put back before the test ends.
      final network = debugNetworkImageHttpClientProvider;
      debugNetworkImageHttpClientProvider = () => asks;
      try {
        await startOnHarbor(tester, backendWith([long]));

        await clickBadge(tester, 3410);
      } finally {
        debugNetworkImageHttpClientProvider = network;
      }

      expect(
        (
          first: asks.asked.contains('/1.png'),
          last: asks.asked.contains('/80.png'),
        ),
        (first: true, last: false),
      );
    },
  );

  group(
    "Given harbor reading harbor-dev/harbor, the source of your fork harbor-owner/harbor, and #3410 at a glance, opened from #5690's badge, with \"On it.\" typed in its box,",
    () {
      const source = 'harbor-dev/harbor';
      const fork = 'harbor-owner/harbor';
      late FakeBackend backend;

      Project harborOn(String reads) => harborForked(
        source: source,
        fork: fork,
        ghDefault: fork,
        reads: reads,
      );

      setUp(() {
        backend = backendWith([HarborPulls.glances[3410]!]);
        tellHarbor(backend, harborOn(source));
      });

      Future<void> typeInGlance(WidgetTester tester) async {
        await startOnHarbor(tester, backend);
        await clickBadge(tester, 3410);
        await tester.enterText(inGlance(find.byType(EditableText)), 'On it.');
        await tester.pump();
      }

      testWidgets(
        'when harbor is told to read harbor-owner/harbor, its own #3410 still being read from GitHub, '
        "then the glance waits on it, with none of harbor-dev/harbor's words, and its box is empty (S673).",
        (tester) async {
          await typeInGlance(tester);
          backend.holdIssue(MadeUp.harbor.id, 3410);

          tellHarbor(backend, harborOn(fork));
          await deliver(tester);
          await tester.pump(onItsWayAfter);
          await waitOutMotion(tester);

          expect(
            (
              waits: inGlance(find.text('Reading #3410…')).evaluate().length,
              cards: inGlance(find.byType(TalkCard)).evaluate().length,
              box: glanceBoxWords(tester),
            ),
            (waits: 1, cards: 0, box: ''),
          );
        },
      );

      testWidgets(
        'when harbor is told to read harbor-owner/harbor, and then harbor-dev/harbor again, '
        'then the box holds "On it." again (S673).',
        (tester) async {
          await typeInGlance(tester);

          tellHarbor(backend, harborOn(fork));
          await deliver(tester);
          await waitOutMotion(tester);
          tellHarbor(backend, harborOn(source));
          await deliver(tester);
          await waitOutMotion(tester);

          expect(glanceBoxWords(tester), 'On it.');
        },
      );
    },
  );
}
