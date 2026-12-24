import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show StartIssueButton;
import 'package:ruddr_flutter/src/shell/chat_avatar.dart' show ChatAvatar;
import 'package:ruddr_flutter/src/shell/decision_view.dart'
    show BackButtonGhost;
import 'package:ruddr_flutter/src/shell/issue_glance.dart';
import 'package:ruddr_flutter/src/shell/issue_view.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show IssuePageTools;

import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show DraftedBy, TalkCard;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/fixtures.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';
import 'project_prs_test.dart' show pr;

// An issue opened in its list's place (A432; github.md, *An issue,
// opened*; design page 106's `#issue`): ⤢ on its glance gives it the PRs'
// place, and ‹ brings them back as you left them; it reads as a PR's
// Conversation does, opens at its top the first time and then at the
// first words new to you, and keeps your place as you read; your reply,
// or your agent's draft of it, waits on the card your review waits on,
// and only Post's sheet sends it.

/// Clicks ‹ on the issue's bar, and waits out what it moves.
Future<void> clickBack(WidgetTester tester) async {
  await tester.tap(inIssue(find.byType(BackButtonGhost)));
  await waitOutMotion(tester);
}

/// What the issue's bar names after its ‹, each run of its words: its name
/// and what follows it, before Start and its page's tools (A429).
List<String> barRead(WidgetTester tester) => [
  for (final element
      in find
          .descendant(of: find.byType(IssueBar), matching: find.byType(Text))
          .evaluate())
    if (element.findAncestorWidgetOfExactType<StartIssueButton>() == null &&
        element.findAncestorWidgetOfExactType<IssueChatButton>() == null &&
        element.findAncestorWidgetOfExactType<IssuePageTools>() == null)
      switch (element.widget) {
        final Text text => text.data ?? text.textSpan!.toPlainText(),
        _ => '',
      },
];

/// What the issue opened's Conversation reads ([talkRead]).
List<(String?, String?)> issueTalkRead(WidgetTester tester) =>
    talkRead(tester, issueView);

/// The issue opened's scroll, where what it says scrolls.
ScrollableState issueScroll(WidgetTester tester) =>
    tester.state<ScrollableState>(inIssue(find.byType(Scrollable)).first);

/// Where the issue opened's scroll shows what it says, in the window.
Rect viewOf(WidgetTester tester) =>
    tester.getRect(inIssue(find.byType(Scrollable)).first);

/// Harbor's #3410 with [count] comments by ferrylane after its post, a day
/// apart, the n-th reading "A thought on the schema draft, number n." and
/// numbered 78000 + n on GitHub.
IssueGlance withComments(int count, {String? title}) {
  final base = HarborPulls.glances[3410]!;
  return IssueGlance(
    number: base.number,
    title: title ?? base.title,
    labels: base.labels,
    url: base.url,
    post: base.post,
    comments: [
      for (var index = 1; index <= count; index++)
        IssueComment(
          id: 78000 + index,
          login: 'ferrylane',
          at: base.post.at.add(Duration(days: index)),
          body: 'A thought on the schema draft, number $index.',
        ),
    ],
    login: base.login,
  );
}

/// The card of comment [index] of [withComments], in the issue opened.
Finder commentCard(int index) => find.ancestor(
  of: inIssue(
    find.text(
      'A thought on the schema draft, number $index.',
      findRichText: true,
    ),
  ),
  matching: find.byType(TalkCard),
);

/// Whether [finder]'s whole box stands inside [view].
bool wholeIn(WidgetTester tester, Finder finder, Rect view) {
  final box = tester.getRect(finder);
  return box.top >= view.top - .5 && box.bottom <= view.bottom + .5;
}

/// Which of [withComments]'s comments is the first whose card reaches into
/// [view], by its number; none for none.
int? firstCommentIn(WidgetTester tester, Rect view, {required int count}) {
  for (var index = 1; index <= count; index++) {
    final card = commentCard(index);
    if (card.evaluate().isEmpty) continue;
    if (tester.getRect(card).bottom > view.top + .5) return index;
  }
  return null;
}

/// The box of your reply to the issue opened.
Finder get issueBoxWords => inIssue(find.byType(EditableText));

/// The box's Post reply in the issue opened.
Finder get postReplyInBox => find.descendant(
  of: inIssue(find.byType(IssueBox)),
  matching: find.byType(PostReplyButton),
);

/// Holds [backend]'s next keeping of a reply until the completer it gives
/// completes, or the test ends: made in the test's own zone, so that its
/// completing runs as the tester pumps.
Completer<void> holdReply(FakeBackend backend) {
  final held = Completer<void>();
  addTearDown(() {
    if (!held.isCompleted) held.complete();
  });
  backend.issueRepliesWait.add(held.future);
  return held;
}

/// Your reply in waiting, as the issue opened's card reads it.
String? waitingWords(WidgetTester tester) {
  final cards = tester.widgetList<IssueReplyCard>(
    inIssue(find.byType(IssueReplyCard)),
  );
  return cards.isEmpty ? null : cards.single.reply.words;
}

void main() {
  group(
    "Given harbor's PRs on GitHub, #5690 closing #3410, and #3410 at a glance from its badge,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendWith([HarborPulls.glances[3410]!]);
      });

      testWidgets(
        'when its ⤢ is clicked, '
        "then #3410 stands in the PRs' place, the glance gone and the lane out of sight (github.md, *An issue, opened*).",
        (tester) async {
          await startOnHarbor(tester, backend);
          await clickBadge(tester, 3410);

          await clickInPlace(tester);

          expect(
            (
              issue: issueView.evaluate().length,
              glance: issueGlance.evaluate().length,
              lane: prsLane.hitTestable().evaluate().length,
            ),
            (issue: 1, glance: 0, lane: 0),
          );
        },
      );

      testWidgets(
        'when its ⤢ is clicked, '
        'then its bar reads Issues and harbor-dev/harbor after its ‹, and its head the title, then Closed by #5690.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await clickBadge(tester, 3410);

          await clickInPlace(tester);

          expect(
            (
              bar: barRead(tester).join(' / '),
              title: inIssue(
                find.text('Configure a database schema for each harbor'),
              ).evaluate().length,
              closedBy: inIssue(
                find.text('Closed by #5690', findRichText: true),
              ).evaluate().length,
            ),
            (bar: 'Issues / harbor-dev/harbor', title: 1, closedBy: 1),
          );
        },
      );

      testWidgets(
        'when its ⤢ is clicked in a window tall enough to hold #3410 whole, '
        'then its Conversation reads its post by quayside, Member, then ferrylane, quayside, Member, and driftnet.',
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);

          await clickInPlace(tester);

          expect(issueTalkRead(tester), [
            ('quayside', 'Member'),
            ('ferrylane', null),
            ('quayside', 'Member'),
            ('driftnet', null),
          ]);
        },
      );

      testWidgets('when its ⤢ is clicked, '
          'then midway the issue rises from below as it fades in.', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);
        await clickBadge(tester, 3410);

        await tester.tap(buttonIn(issueGlance, IssueGlanceOver.placeLabel));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = (
          top: tester.getTopLeft(issueView).dy,
          opacity: opacityOf(tester, issueView),
        );
        await settle(tester);

        expect(
          (
            below: midway.top > tester.getTopLeft(issueView).dy,
            fading: midway.opacity > 0 && midway.opacity < 1,
          ),
          (below: true, fading: true),
        );
      });
    },
  );

  group("Given #3410 opened in the PRs' place from its glance,", () {
    late FakeBackend backend;

    setUp(() {
      backend = backendWith([HarborPulls.glances[3410]!]);
    });

    testWidgets('when its ‹ is clicked, '
        'then the PRs come back with no glance over them.', (tester) async {
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);
      await clickInPlace(tester);

      await clickBack(tester);

      expect(
        (
          issue: issueView.evaluate().length,
          glance: issueGlance.evaluate().length,
          lane: prsLane.hitTestable().evaluate().length,
        ),
        (issue: 0, glance: 0, lane: 1),
      );
    });

    testWidgets('when its ‹ is clicked, '
        'then midway the PRs come down from above as they fade in.', (
      tester,
    ) async {
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);
      await clickInPlace(tester);

      await tester.tap(inIssue(find.byType(BackButtonGhost)));
      await tester.pump();
      await tester.pump(midMotion);
      final midway = (
        top: tester.getTopLeft(prsLane).dy,
        opacity: opacityOf(tester, prsLane),
      );
      await settle(tester);

      expect(
        (
          above: midway.top < tester.getTopLeft(prsLane).dy,
          fading: midway.opacity > 0 && midway.opacity < 1,
        ),
        (above: true, fading: true),
      );
    });

    testWidgets('when Escape is pressed, '
        'then the PRs come back.', (tester) async {
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);
      await clickInPlace(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await waitOutMotion(tester);

      expect(
        (
          issue: issueView.evaluate().length,
          lane: prsLane.hitTestable().evaluate().length,
        ),
        (issue: 0, lane: 1),
      );
    });

    testWidgets('when its box is clicked and Escape is pressed, '
        'then the box lets go of the keys and the issue stays.', (
      tester,
    ) async {
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);
      await clickInPlace(tester);
      await tester.tap(issueBoxWords);
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await waitOutMotion(tester);

      expect(
        (
          typing: tester.widget<EditableText>(issueBoxWords).focusNode.hasFocus,
          issue: issueView.evaluate().length,
        ),
        (typing: false, issue: 1),
      );
    });

    testWidgets('when its box is clicked and Escape is pressed twice, '
        'then the PRs come back.', (tester) async {
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);
      await clickInPlace(tester);
      await tester.tap(issueBoxWords);
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await waitOutMotion(tester);

      expect(
        (
          issue: issueView.evaluate().length,
          lane: prsLane.hitTestable().evaluate().length,
        ),
        (issue: 0, lane: 1),
      );
    });
  });

  testWidgets(
    "Given #3410 opened in the PRs' place from its glance, and the browser to open links in, "
    "when its bar's GitHub's door is clicked, "
    "then #3410's page on GitHub opens in the browser.",
    (tester) async {
      final links = OpenedLinks();
      await startOnHarbor(
        tester,
        backendWith([HarborPulls.glances[3410]!]),
        overrides: [links.override],
      );
      await clickBadge(tester, 3410);
      await clickInPlace(tester);

      await tester.tap(
        buttonIn(find.byType(IssueBar), IssueGlanceOver.gitHubLabel),
      );
      await waitOutMotion(tester);

      expect(links.opened, [
        (
          Uri.parse('https://github.com/harbor-dev/harbor/issues/3410'),
          LaunchMode.externalApplication,
        ),
      ]);
    },
  );

  testWidgets(
    "Given harbor's Collaborators scrolled down by a row, #5690 closing #3410, "
    "when #3410 opens in the PRs' place from its glance and its ‹ is clicked, "
    'then the lane stands scrolled as you left it.',
    (tester) async {
      await startOnHarbor(
        tester,
        HarborPulls.backend(
          HarborPulls.all,
          issues: [HarborPulls.glances[3410]!],
        ),
      );
      final lane = tester.state<ScrollableState>(
        find.descendant(of: prsLane, matching: find.byType(Scrollable)).first,
      );
      final row = tester.getSize(prRow(HarborPulls.collaborators.first.number));
      lane.position.jumpTo(row.height);
      await waitOutMotion(tester);
      final left = lane.position.pixels;

      await clickBadge(tester, 3410);
      await clickInPlace(tester);
      await clickBack(tester);

      expect(
        tester
            .state<ScrollableState>(
              find
                  .descendant(of: prsLane, matching: find.byType(Scrollable))
                  .first,
            )
            .position
            .pixels,
        left,
      );
    },
  );

  testWidgets('Given a Community lane, #24 closing #4007, '
      "when #4007 opens in the PRs' place from its glance and its ‹ is clicked, "
      "then the Community lane shows again, #24's row in it.", (tester) async {
    await startOnHarbor(
      tester,
      HarborPulls.backend(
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
    await showLane(tester, PullRequestLane.community);
    await waitOutMotion(tester);

    await clickBadge(tester, 4007);
    await clickInPlace(tester);
    await clickBack(tester);

    expect(prRow(24).hitTestable(), findsOneWidget);
  });

  group("Given #3410 with twenty comments, opened in the PRs' place,", () {
    late FakeBackend backend;

    setUp(() {
      backend = backendWith([withComments(20)]);
    });

    testWidgets('when nothing scrolls, '
        'then its bar reads Issues and harbor-dev/harbor.', (tester) async {
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);

      await clickInPlace(tester);

      expect(barRead(tester), ['Issues', 'harbor-dev/harbor']);
    });

    testWidgets('when it scrolls past its head, '
        'then its bar reads its title and #3410 (mine).', (tester) async {
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);
      await clickInPlace(tester);

      await tester.drag(issueView, const Offset(0, -400));
      await waitOutMotion(tester);

      expect(barRead(tester), [
        'Configure a database schema for each harbor',
        '#3410',
      ]);
    });

    testWidgets('when it opens, the first time, '
        'then it stands at its top, its head in view.', (tester) async {
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);

      await clickInPlace(tester);

      expect(
        (
          top: issueScroll(tester).position.pixels,
          head: wholeIn(
            tester,
            inIssue(find.byType(IssueHeadline)),
            viewOf(tester),
          ),
        ),
        (top: 0.0, head: true),
      );
    });

    testWidgets(
      'when it scrolls to its foot, '
      'then another device following #3410 is told your place, its last comment.',
      (tester) async {
        final told = <int?>[];
        final other = backend
            .watchIssue(MadeUp.harbor.id, 3410)
            .listen((issue) => told.add(issue.seenUpTo));
        addTearDown(other.cancel);
        await startOnHarbor(tester, backend);
        await clickBadge(tester, 3410);
        await clickInPlace(tester);

        final scroll = issueScroll(tester);
        scroll.position.jumpTo(scroll.position.maxScrollExtent);
        await waitOutMotion(tester);

        expect(told.last, 78020);
      },
    );
  });

  testWidgets(
    'Given #3410 with twenty comments, your place at its tenth, '
    "when it opens in the PRs' place, "
    'then the eleventh, the first new to you, stands whole at its top, the first of its comments in view (mine).',
    (tester) async {
      final seen = withComments(20);
      final backend = backendWith([seen.seenTo(seen.comments[9])]);
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);

      await clickInPlace(tester);

      final view = viewOf(tester);
      expect(
        (
          first: firstCommentIn(tester, view, count: 20),
          whole: wholeIn(tester, commentCard(11), view),
        ),
        (first: 11, whole: true),
      );
    },
  );

  testWidgets(
    'Given #3410 with twenty comments, your place at its eighteenth, two new since, '
    "when it opens in the PRs' place, "
    'then the nineteenth, the first of them, stands whole in view, the view at its foot, as near its top as the issue lets it stand (mine).',
    (tester) async {
      final seen = withComments(20);
      final backend = backendWith([seen.seenTo(seen.comments[17])]);
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);

      await clickInPlace(tester);

      final view = viewOf(tester);
      final scroll = issueScroll(tester).position;
      expect(
        (
          nineteenth: wholeIn(tester, commentCard(19), view),
          foot: scroll.pixels == scroll.maxScrollExtent,
        ),
        (nineteenth: true, foot: true),
      );
    },
  );

  test(
    'Given #3410 with three comments, your place at its second, which GitHub deleted since, '
    'when a device says it saw the first, '
    'then your place stays at the second, before which the first stands (S591).',
    () async {
      final three = withComments(3);
      final deleted = three.comments[1];
      final backend = backendWith([
        IssueGlance(
          number: three.number,
          title: three.title,
          open: three.open,
          labels: three.labels,
          url: three.url,
          post: three.post,
          comments: [three.comments.first, three.comments.last],
          login: three.login,
          seenUpTo: deleted.id,
          seenAt: deleted.at,
        ),
      ]);

      await backend.seenIssue(MadeUp.harbor.id, 3410, three.comments.first.id);
      final told = await backend
          .watchIssue(MadeUp.harbor.id, 3410)
          .first
          .timeout(const Duration(seconds: 5));

      expect(told.seenUpTo, deleted.id);
    },
  );

  testWidgets('Given #3410 with twenty comments, your place at its last, '
      "when it opens in the PRs' place, "
      'then it stands at its foot, its last comment in view.', (tester) async {
    final seen = withComments(20);
    final backend = backendWith([seen.seenTo(seen.comments.last)]);
    await startOnHarbor(tester, backend);
    await clickBadge(tester, 3410);

    await clickInPlace(tester);

    final scroll = issueScroll(tester).position;
    expect(
      (
        foot: scroll.pixels == scroll.maxScrollExtent,
        last: wholeIn(tester, commentCard(20), viewOf(tester)),
      ),
      (foot: true, last: true),
    );
  });

  testWidgets(
    'Given #3410 with twenty comments, your place at its last, '
    "when it opens in the PRs' place, at its foot, "
    'then its bar reads its title and #3410 from its first frames, nothing scrolled.',
    (tester) async {
      final seen = withComments(20);
      final backend = backendWith([seen.seenTo(seen.comments.last)]);
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);

      await clickInPlace(tester);

      expect(
        barRead(tester).join(' / '),
        'Configure a database schema for each harbor / #3410',
      );
    },
  );

  testWidgets(
    'Given #3410 titled Run `db migrate` for each harbor, with twenty comments, your place at its last, '
    "when it opens in the PRs' place, at its foot, "
    'then its bar names it with its code as code, without the backticks, as its card does (L583).',
    (tester) async {
      final seen = withComments(20, title: 'Run `db migrate` for each harbor');
      final backend = backendWith([seen.seenTo(seen.comments.last)]);
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);

      await clickInPlace(tester);

      expect(
        barRead(tester).join(' / '),
        'Run db migrate for each harbor / #3410',
      );
    },
  );

  testWidgets(
    'Given #3410 with twenty comments, your place at its last, '
    "when it opens in the PRs' place, at its foot, "
    'then its title stands whole in its bar, with the room the bar has for it.',
    (tester) async {
      final seen = withComments(20);
      final backend = backendWith([seen.seenTo(seen.comments.last)]);
      await startOnHarbor(tester, backend);
      await clickBadge(tester, 3410);

      await clickInPlace(tester);

      expect(
        tester
            .renderObject<RenderParagraph>(
              find.descendant(
                of: find.byType(IssueBar),
                matching: find.text(
                  'Configure a database schema for each harbor',
                  findRichText: true,
                ),
              ),
            )
            .didExceedMaxLines,
        isFalse,
      );
    },
  );

  testWidgets(
    'Given #3410 with twenty comments, your place at its tenth, and that comment deleted on GitHub, '
    "when it opens in the PRs' place, "
    'then the eleventh, the first written after it, stands at its top (S591).',
    (tester) async {
      final seen = withComments(20);
      final at = seen.seenTo(seen.comments[9]);
      final deleted = IssueGlance(
        number: at.number,
        title: at.title,
        labels: at.labels,
        url: at.url,
        post: at.post,
        comments: [
          for (final comment in at.comments)
            if (comment.id != 78010) comment,
        ],
        login: at.login,
        seenUpTo: at.seenUpTo,
        seenAt: at.seenAt,
      );
      await startOnHarbor(tester, backendWith([deleted]));
      await clickBadge(tester, 3410);

      await clickInPlace(tester);

      final view = viewOf(tester);
      expect(
        (
          first: firstCommentIn(tester, view, count: 20),
          whole: wholeIn(tester, commentCard(11), view),
        ),
        (first: 11, whole: true),
      );
    },
  );

  group(
    "Given Docs pass's draft of your reply to #3410 waiting for Post, in a window tall enough to hold #3410 whole,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendWith([
          HarborPulls.glances[3410]!.replied(docsPassDraft),
        ]);
      });

      testWidgets("when #3410 opens in the PRs' place, "
          'then Your reply stands under its comments, Draft.', (tester) async {
        await startOnHarbor(tester, backend, window: tallWindow);
        await clickBadge(tester, 3410);

        await clickInPlace(tester);

        expect(issueTalkRead(tester).last, (IssueReplyCard.title, 'Draft'));
      });

      testWidgets(
        "when #3410 opens in the PRs' place, "
        "then its card says drafted by Docs pass, with Docs pass's face (n33).",
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);

          await clickInPlace(tester);

          final by = inIssue(find.byType(DraftedBy));
          expect(
            (
              name: find
                  .descendant(of: by, matching: find.text('Docs pass'))
                  .evaluate()
                  .length,
              face: tester
                  .widget<ChatAvatar>(
                    find.descendant(of: by, matching: find.byType(ChatAvatar)),
                  )
                  .chat
                  .id,
            ),
            (name: 1, face: MadeUp.docsPass.id),
          );
        },
      );

      testWidgets(
        "when its card's ✎ is clicked, its words changed, and Post reply clicked in the box and on its sheet, "
        'then GitHub gets your words, once.',
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);
          await clickInPlace(tester);

          await tester.tap(
            buttonIn(inIssue(find.byType(IssueReplyCard)), 'Edit'),
          );
          await waitOutMotion(tester);
          await tester.enterText(
            issueBoxWords,
            'The schema lands with #5690, under database.',
          );
          await waitOutMotion(tester);
          await tester.tap(postReplyInBox);
          await waitOutMotion(tester);
          await tester.tap(
            find.descendant(
              of: find.byType(PostReplySheet),
              matching: find.text(PostReplyButton.label),
            ),
          );
          await waitOutMotion(tester);

          expect(backend.issueRepliesPosted, [
            (
              MadeUp.harbor.id,
              3410,
              'The schema lands with #5690, under database.',
            ),
          ]);
        },
      );

      testWidgets(
        "when its card's ✎ is clicked, its words changed, and Docs pass drafts it again, "
        'then your words stay in the box, and it says Docs pass changed the draft.',
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);
          await clickInPlace(tester);

          await tester.tap(
            buttonIn(inIssue(find.byType(IssueReplyCard)), 'Edit'),
          );
          await waitOutMotion(tester);
          await tester.enterText(issueBoxWords, 'Mine, under database.');
          await tester.pump();
          backend.draftIssueReply(
            MadeUp.harbor.id,
            3410,
            'Thanks: the schema lands with #5690, today.',
            by: MadeUp.docsPass.id,
          );
          await waitOutMotion(tester);

          expect(
            (
              box: tester.widget<EditableText>(issueBoxWords).controller.text,
              said: inIssue(
                find.text(IssueBox.changedLabel('Docs pass')),
              ).evaluate().length,
            ),
            (box: 'Mine, under database.', said: 1),
          );
        },
      );

      testWidgets(
        "when its card's ✎ is clicked in its glance, its words changed, ⤢ clicked, and Docs pass drafts it again, "
        'then your words stay in the box of the issue opened, and it says Docs pass changed the draft.',
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);

          await tester.tap(
            buttonIn(inGlance(find.byType(IssueReplyCard)), 'Edit'),
          );
          await waitOutMotion(tester);
          await tester.enterText(
            inGlance(find.byType(EditableText)),
            'Mine, under database.',
          );
          await waitOutMotion(tester);
          await clickInPlace(tester);
          backend.draftIssueReply(
            MadeUp.harbor.id,
            3410,
            'Thanks: the schema lands with #5690, today.',
            by: MadeUp.docsPass.id,
          );
          await waitOutMotion(tester);

          expect(
            (
              box: tester.widget<EditableText>(issueBoxWords).controller.text,
              said: inIssue(
                find.text(IssueBox.changedLabel('Docs pass')),
              ).evaluate().length,
            ),
            (box: 'Mine, under database.', said: 1),
          );
        },
      );
    },
  );

  group(
    "Given #3410 opened in the PRs' place, in a window tall enough to hold it whole, no reply of yours on it,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = backendWith([HarborPulls.glances[3410]!]);
      });

      testWidgets('when you write in its box and press Enter, '
          'then your words wait as Your reply, nothing reaching GitHub.', (
        tester,
      ) async {
        await startOnHarbor(tester, backend, window: tallWindow);
        await clickBadge(tester, 3410);
        await clickInPlace(tester);

        await tester.enterText(issueBoxWords, 'A first cut is in #5690.');
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await waitOutMotion(tester);

        expect(
          (
            waiting: waitingWords(tester),
            posted: backend.issueRepliesPosted.length,
          ),
          (waiting: 'A first cut is in #5690.', posted: 0),
        );
      });

      testWidgets(
        'when you write in its box and click Post reply, '
        "then Post's sheet opens on your words, nothing reaching GitHub yet.",
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);
          await clickInPlace(tester);

          await tester.enterText(issueBoxWords, 'A first cut is in #5690.');
          await waitOutMotion(tester);
          await tester.tap(postReplyInBox);
          await waitOutMotion(tester);

          expect(
            (
              sheet: find.byType(PostReplySheet).evaluate().length,
              posted: backend.issueRepliesPosted.length,
            ),
            (sheet: 1, posted: 0),
          );
        },
      );

      testWidgets(
        'when you write in its box, click Post reply, and write again before the server keeps your first words, '
        'then your newer words stay in the box.',
        (tester) async {
          final held = holdReply(backend);
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);
          await clickInPlace(tester);

          await tester.enterText(issueBoxWords, 'A first cut is in #5690.');
          await waitOutMotion(tester);
          await tester.tap(postReplyInBox);
          await tester.pump();
          await tester.enterText(issueBoxWords, 'The whole cut is in #5690.');
          held.complete();
          await waitOutMotion(tester);

          expect(
            tester.widget<EditableText>(issueBoxWords).controller.text,
            'The whole cut is in #5690.',
          );
        },
      );

      testWidgets(
        'when you write in its box, click Post reply, go back to the PRs before the server keeps your words, and open #3410 again, '
        'then your words wait as Your reply, and its box is empty.',
        (tester) async {
          final held = holdReply(backend);
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);
          await clickInPlace(tester);

          await tester.enterText(issueBoxWords, 'A first cut is in #5690.');
          await waitOutMotion(tester);
          await tester.tap(postReplyInBox);
          await tester.pump();
          await clickBack(tester);
          held.complete();
          await waitOutMotion(tester);
          await clickBadge(tester, 3410);
          await clickInPlace(tester);

          expect(
            (
              waiting: waitingWords(tester),
              box: tester.widget<EditableText>(issueBoxWords).controller.text,
            ),
            (waiting: 'A first cut is in #5690.', box: ''),
          );
        },
      );

      testWidgets(
        'when you write in its box, press Escape, and click Post reply, '
        "then Post's sheet stands open on your words.",
        (tester) async {
          await startOnHarbor(tester, backend, window: tallWindow);
          await clickBadge(tester, 3410);
          await clickInPlace(tester);

          await tester.enterText(issueBoxWords, 'A first cut is in #5690.');
          await waitOutMotion(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await waitOutMotion(tester);
          await tester.tap(postReplyInBox.hitTestable());
          await waitOutMotion(tester);

          expect(find.byType(PostReplySheet), findsOneWidget);
        },
      );
    },
  );
}
