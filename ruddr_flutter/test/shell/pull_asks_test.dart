import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart' show EditableText, Offset, RichText;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/model/review.dart' show notesGoLine;
import 'package:ruddr_flutter/src/shell/composer.dart' show MessageBox;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart' show InfoLineRow;

import '../support/app.dart' show showChat;
import '../support/begun.dart' show heldIn;
import '../support/fixtures.dart';
import '../support/images.dart' show imageOf, searchScreen;
import '../support/keys.dart' show findTip, tipSays;
import '../support/links.dart';
import '../support/motion.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/pull_review_fixtures.dart' show PullReview;
import '../support/pull_reviews.dart' show conversation, inConversation;
import '../support/reviews.dart'
    show codeLine, inReviewList, pressReviewKey, showReviewList;
import '../support/threads.dart' show iconNamed, restOn;
import 'review_beside_test.dart' show testLine, testRow;

// A PR's row opens its review, yours alone until Ask an agent gives it to
// one of the project's chats or a new chat, and you stay where you
// were (github-prs/p3 A; github.md, *Pull requests, Collaborators*; page
// 98 v8; A392).

/// harbor's id.
final _harbor = MadeUp.harbor.id;

/// What Ask an agent's box starts from for PR #5602.
const _ask =
    'Review #5602: read its change, then leave your notes on its lines.';

/// PR #5602's address, which the message names after the ask.
const _url = 'https://github.com/harbor-dev/harbor/pull/5602';

/// Which of [names] Ask an agent's sheet lists, from its top.
List<String> sheetRows(WidgetTester tester, List<String> names) {
  final shown = [
    for (final name in names)
      if (inAskSheet(find.text(name)).evaluate().isNotEmpty)
        (name, tester.getTopLeft(inAskSheet(find.text(name))).dy),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final (name, _) in shown) name];
}

/// The rows a sheet can list: New chat, then harbor's chats.
const _rows = ['New chat', 'Docs pass', 'Release notes'];

/// What a new chat's row and its button can read in it, by the role picked.
const _namesOf = [
  'New chat',
  'New reviewer',
  'New coordinator',
  'Start chat',
  'Start reviewer',
  'Start coordinator',
];

/// The name of the chat the list draws at its top.
String topRow(WidgetTester tester) => tester
    .widgetList<ChatRow>(find.byType(ChatRow))
    .map((row) => (row.chat.name, tester.getTopLeft(find.byWidget(row)).dy))
    .reduce((a, b) => a.$2 <= b.$2 ? a : b)
    .$1;

void main() {
  testWidgets("Given PR #6128's row at the foot of its lane, "
      "when Ask an agent on it is clicked, "
      'then its sheet stands whole over the button.', (tester) async {
    await startOnHarbor(tester, HarborAsk.backend(alsoFrom: 6128));

    await askFromRow(tester, 6128);

    final sheet = tester.getRect(askSheet);
    final row = tester.getRect(prRow(6128));
    expect(
      (over: sheet.bottom < row.center.dy, inWindow: sheet.top >= 0),
      (over: true, inWindow: true),
    );
  });

  testWidgets(
    "Given Ask an agent's sheet open from PR #4882's row, halfway down its lane, "
    'when New chat is clicked, '
    "then the sheet's foot stays where it stood.",
    (tester) async {
      await startOnHarbor(tester, HarborAsk.backend(alsoFrom: 4882));
      await askFromRow(tester, 4882);
      final stood = tester.getRect(askSheet).bottom;

      await clickInSheet(tester, 'New chat');

      expect(tester.getRect(askSheet).bottom, moreOrLessEquals(stood));
    },
  );

  testWidgets("Given Ask an agent's sheet open on PR #5602, "
      'when its box is emptied, '
      'then it asks what the agent should do (L732).', (tester) async {
    await startOnHarbor(tester, HarborAsk.backend());
    await askFromRow(tester, 5602);

    await tester.enterText(inAskSheet(find.byType(EditableText)), '');
    await tester.pump();

    expect(inAskSheet(find.text('What should it do?')), findsOneWidget);
  });

  testWidgets("Given Ask an agent's sheet open on PR #5602, "
      'when its box is emptied and Docs pass clicked, '
      'then Docs pass is given the review with no ask.', (tester) async {
    final backend = HarborAsk.backend();
    await startOnHarbor(tester, backend);
    await askFromRow(tester, 5602);

    await tester.enterText(inAskSheet(find.byType(EditableText)), '');
    await tester.pump();
    await clickInSheet(tester, 'Docs pass');

    expect([for (final (_, _, ask) in backend.reviewsGiven) ask], ['']);
  });

  group("Given harbor's PRs, PR #5602's review yet to open, on the desktop,", () {
    late FakeBackend backend;

    setUp(() => backend = HarborAsk.backend());

    testWidgets(
      "when PR #5602's row is clicked, "
      'then its review stands beside the lane, no chat holding it (github-prs/p3 A; A659).',
      (tester) async {
        await startOnHarbor(tester, backend);

        await openPullFromRow(tester, 5602);

        expect(
          {
            'review': pullReview.evaluate().length,
            'lane': prsLane.hitTestable().evaluate().length,
            'opened': backend.pullsOpened,
            'chat': backend.agentPages
                .firstWhere((page) => page.id == HarborAsk.page)
                .chat,
          },
          {
            'review': 1,
            'lane': 1,
            'opened': [(_harbor, 5602)],
            'chat': null,
          },
        );
      },
    );

    testWidgets(
      "when PR #5602's row is clicked, "
      'then its review shows its Conversation, what the PR says first (github-prs/p3 A).',
      (tester) async {
        await startOnHarbor(tester, backend);

        await openPullFromRow(tester, 5602);

        expect(
          inConversation(
            find.textContaining(
              PullReview.description.body!,
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "when PR #5602's row is clicked, picker_test.dart is clicked in its review's list, its ‹ is clicked and the row is clicked again, "
      'then its review shows picker_test.dart, where you left it.',
      (tester) async {
        await startOnHarbor(tester, backend);
        await openPullFromRow(tester, 5602);
        await showReviewList(tester);
        await pressReviewKey(tester, 'Files');
        await tester.tap(testRow);
        await settle(tester);
        await tester.tap(findTip('Back to PRs'));
        await settle(tester);

        await openPullFromRow(tester, 5602);

        expect(
          (
            test: codeLine(testLine).evaluate().length,
            conversation: conversation.evaluate().length,
          ),
          (test: 1, conversation: 0),
        );
      },
    );

    testWidgets(
      "when PR #5602's row is clicked, and its review given the window, "
      "then the window's head names harbor's PRs where a chat's name stands once an agent holds it (github-prs/p3 A).",
      (tester) async {
        await startOnHarbor(tester, backend);

        await openPullFromRow(tester, 5602);
        await tester.tap(iconNamed('Expand'));
        await settle(tester);

        expect(find.text('harbor · PRs'), findsOneWidget);
      },
    );

    testWidgets(
      "when the lane is scrolled down, PR #5602's row clicked and its review's ‹ clicked, "
      'then the lane stands as you left it, at the same scroll (github-prs/p3 A).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await tester.drag(prsLane, const Offset(0, -40));
        await settle(tester);
        final before = laneScrolled(tester);

        await openPullFromRow(tester, 5602);
        await tester.tap(findTip('Back to PRs'));
        await settle(tester);

        expect(
          (
            review: pullReview.evaluate().length,
            scrolled: laneScrolled(tester),
          ),
          (review: 0, scrolled: before),
        );
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, "
      "then its sheet lists New chat, then harbor's chats as the rail lists them, Docs pass and Release notes (A392).",
      (tester) async {
        await startOnHarbor(tester, backend);

        await askFromRow(tester, 5602);

        expect(sheetRows(tester, _rows), [
          'New chat',
          'Docs pass',
          'Release notes',
        ]);
      },
    );

    testWidgets(
      "when PR #5602's row is clicked and Ask an agent in its review's head is clicked, "
      "then its sheet lists New chat, then harbor's chats, Docs pass and Release notes (A392).",
      (tester) async {
        await startOnHarbor(tester, backend);
        await openPullFromRow(tester, 5602);

        await askFromReview(tester);

        expect(sheetRows(tester, _rows), [
          'New chat',
          'Docs pass',
          'Release notes',
        ]);
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, "
      'then its box holds Review #5602: read its change, then leave your notes on its lines. (A392)',
      (tester) async {
        await startOnHarbor(tester, backend);

        await askFromRow(tester, 5602);

        expect(inAskSheet(find.text(_ask)), findsOneWidget);
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, "
      'then its box has no line on what to do with your notes, as none goes with the ask.',
      (tester) async {
        await startOnHarbor(tester, backend);

        await askFromRow(tester, 5602);

        expect(inAskSheet(find.text(notesGoLine)), findsNothing);
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, its box's words changed to Read the tide parser., the sheet closed with Esc and Ask an agent clicked again, "
      'then its box holds Read the tide parser. (A392)',
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);

        await tester.enterText(
          inAskSheet(find.byType(EditableText)),
          'Read the tide parser.',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        await askFromRow(tester, 5602);

        expect(
          {
            'kept': backend.reviewAsksSet,
            'box': inAskSheet(
              find.text('Read the tide parser.'),
            ).evaluate().length,
          },
          {
            'kept': [(HarborAsk.page, 'Read the tide parser.')],
            'box': 1,
          },
        );
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked and Docs pass is clicked, "
      "then Docs pass is sent the ask and PR #5602's address, and you stay on the lane (A392).",
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);

        await clickInSheet(tester, 'Docs pass');

        expect(
          (
            sent: backend.sent.lastOrNull,
            lane: prsLane.evaluate().length,
            review: pullReview.evaluate().length,
          ),
          (sent: (MadeUp.docsPass.id, '$_ask\n\n$_url'), lane: 1, review: 0),
        );
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked and Docs pass is clicked, "
      'then the toast reads Sent to Docs pass, with Undo (A392).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);

        await clickInSheet(tester, 'Docs pass');

        expect(
          (
            head: find.text('Sent to Docs pass').evaluate().length,
            undo: find.text('Undo').evaluate().length,
          ),
          (head: 1, undo: 1),
        );
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, Docs pass is clicked and Undo on its toast is clicked, "
      'then the review is no chat\'s again (A392).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'Docs pass');

        await tester.tap(find.text('Undo'));
        await settle(tester);

        expect(
          {
            'back': backend.reviewsTakenBack,
            'chat': backend.agentPages
                .firstWhere((page) => page.id == HarborAsk.page)
                .chat,
          },
          {
            'back': [HarborAsk.page],
            'chat': null,
          },
        );
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, Docs pass is clicked, Undo on its toast is clicked and Docs pass is opened, "
      'then its thread reads Pr harbor dev harbor 5602 is with you again (A392).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'Docs pass');
        await tester.tap(find.text('Undo'));
        await settle(tester);

        await showChat(tester, MadeUp.docsPass.id);

        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is InfoLineRow &&
                widget.what == 'Pr harbor dev harbor 5602 is with you again',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "when PR #5602's row is clicked, Ask an agent in its review's head is clicked and Docs pass is clicked, "
      'then you stay on its review, Docs pass holding it (A392).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await openPullFromRow(tester, 5602);
        await askFromReview(tester);

        await clickInSheet(tester, 'Docs pass');

        expect(
          (
            review: pullReview.evaluate().length,
            chat: backend.agentPages
                .firstWhere((page) => page.id == HarborAsk.page)
                .chat,
          ),
          (review: 1, chat: MadeUp.docsPass.id),
        );
      },
    );

    testWidgets(
      "when PR #5602's row is clicked, Ask an agent in its review's head is clicked and Docs pass is clicked, "
      "then the window's head names harbor's Docs pass, which holds it (A392).",
      (tester) async {
        await startOnHarbor(tester, backend);
        await openPullFromRow(tester, 5602);
        await askFromReview(tester);

        await clickInSheet(tester, 'Docs pass');

        expect(find.text('harbor · Docs pass'), findsOneWidget);
      },
    );

    testWidgets(
      "when the lane is scrolled down, Ask an agent on PR #5602's row is clicked and Docs pass is clicked, "
      'then the lane stands as you left it, at the same scroll (A392).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await tester.drag(prsLane, const Offset(0, -40));
        await settle(tester);
        final before = laneScrolled(tester);
        await askFromRow(tester, 5602);

        await clickInSheet(tester, 'Docs pass');

        expect(
          {'lane': prsLane.evaluate().length, 'scrolled': laneScrolled(tester)},
          {'lane': 1, 'scrolled': before},
        );
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked and New chat is clicked, "
      "then its card opens in the sheet with No role, harbor's chats stepping aside (A392; A806).",
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);

        await clickInSheet(tester, 'New chat');

        expect(
          {
            'role': inAskSheet(find.text('Add a role')).evaluate().length,
            'start': inAskSheet(find.text('Start chat')).evaluate().length,
            'rows': sheetRows(tester, _rows),
          },
          {
            'role': 1,
            'start': 1,
            'rows': ['New chat'],
          },
        );
      },
    );

    testWidgets("when Ask an agent on PR #5602's row is clicked, "
        "then one line parts New chat from harbor's chats.", (tester) async {
      await startOnHarbor(tester, backend);

      await askFromRow(tester, 5602);

      expect(sheetLinesUnder(tester, 'New chat'), 1);
    });

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked and New chat is clicked, "
      'then no line stands under Start chat (github-prs/p5 n35).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);

        await clickInSheet(tester, 'New chat');

        expect(sheetLinesUnder(tester, 'Start chat'), 0);
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, New chat is clicked and clicked again, "
      "then the line comes back with harbor's chats.",
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'New chat');

        await clickInSheet(tester, 'New chat');

        expect(
          {
            'lines': sheetLinesUnder(tester, 'New chat'),
            'rows': sheetRows(tester, _rows),
          },
          {'lines': 1, 'rows': _rows},
        );
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, New chat is clicked and its ⌃ is clicked, "
      "then its card folds, and harbor's chats come back (A392).",
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'New chat');

        await clickInSheet(tester, 'New chat');

        expect(
          {
            'start': inAskSheet(find.text('Start chat')).evaluate().length,
            'rows': sheetRows(tester, _rows),
          },
          {
            'start': 0,
            'rows': ['New chat', 'Docs pass', 'Release notes'],
          },
        );
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, New chat is clicked and Esc is pressed, "
      "then its card folds, the sheet staying open with harbor's chats (A392).",
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'New chat');

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(
          {
            'start': inAskSheet(find.text('Start chat')).evaluate().length,
            'rows': sheetRows(tester, _rows),
          },
          {
            'start': 0,
            'rows': ['New chat', 'Docs pass', 'Release notes'],
          },
        );
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, New chat is clicked and Esc is pressed twice, "
      'then the sheet closes (A392).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'New chat');

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(askSheet, findsNothing);
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, New chat is clicked and Start chat is clicked, "
      "then a chat starts in harbor with no role, the ask and PR #5602's address its first message, and you stay on the lane (A392; A806).",
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'New chat');

        await clickInSheet(tester, 'Start chat');

        final started = backend.launched.lastOrNull;
        expect(
          (
            folder: started?.$2,
            task: started?.$3,
            role: started?.$5,
            lane: prsLane.evaluate().length,
          ),
          (
            folder: MadeUp.harbor.folder,
            task: '$_ask\n\n$_url',
            role: null,
            lane: 1,
          ),
        );
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, New chat is clicked, Reviewer and then sol are picked in its card, the role on Codex · terra · high, and Start reviewer is clicked, "
      'then the new chat starts on sol · high, as its card shows it.',
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'New chat');
        await pickRoleInAsk(tester, 'Reviewer');
        await clickInSheet(tester, 'sol');

        await clickInSheet(tester, 'Start reviewer');

        expect(backend.launchedOn, [('sol', 'high')]);
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, New chat is clicked and Start chat is clicked, "
      "then the new chat, named after PR #5602, tops your list (A392).",
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'New chat');

        await clickInSheet(tester, 'Start chat');

        expect(topRow(tester), HarborAsk.pull.title);
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, New chat is clicked and Enter is pressed in its box, "
      "then a chat starts with no role, the ask and PR #5602's address its first message (A392; A806).",
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'New chat');

        await tester.showKeyboard(inAskSheet(find.byType(EditableText)));
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await settle(tester);

        final started = backend.launched.lastOrNull;
        expect(
          (task: started?.$3, role: started?.$5),
          (task: '$_ask\n\n$_url', role: null),
        );
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, New chat is clicked and Reviewer is picked in its card, "
      'then its row reads New reviewer and its button Start reviewer (A806).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'New chat');

        await pickRoleInAsk(tester, 'Reviewer');

        expect(sheetRows(tester, _namesOf), ['New reviewer', 'Start reviewer']);
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, New chat is clicked, Reviewer is picked in its card and No role after it, "
      'then its row reads New chat and its button Start chat (A806).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'New chat');
        await pickRoleInAsk(tester, 'Reviewer');

        await pickRoleInAsk(tester, 'No role');

        expect(sheetRows(tester, _namesOf), ['New chat', 'Start chat']);
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, New chat is clicked, Reviewer is picked in its card and Coordinator after it, "
      'then its row reads New coordinator and its button Start coordinator (A806).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'New chat');
        await pickRoleInAsk(tester, 'Reviewer');

        await pickRoleInAsk(tester, 'Coordinator');

        expect(sheetRows(tester, _namesOf), [
          'New coordinator',
          'Start coordinator',
        ]);
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, New chat is clicked, Reviewer is picked in its card and Coordinator after it, whose file names Claude on Opus · max, and Start coordinator is clicked, "
      'then a chat starts as a coordinator, on Claude, Opus · max (A806).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'New chat');
        await pickRoleInAsk(tester, 'Reviewer');
        await pickRoleInAsk(tester, 'Coordinator');

        await clickInSheet(tester, 'Start coordinator');

        expect(startedOn(backend, backend.reviewersStarted.single.$2), (
          role: 'coordinator',
          agent: AgentKind.claude,
          runsOn: 'Opus · max',
        ));
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, New chat is clicked, Reviewer is picked in its card, whose file names Codex on sol · xhigh, and Start reviewer is clicked, "
      'then a chat starts in that role, on Codex, sol · xhigh (A806).',
      (tester) async {
        backend.roleFiles = const [
          Role(
            name: 'reviewer',
            agent: AgentKind.codex,
            model: 'sol',
            effort: 'xhigh',
          ),
        ];
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'New chat');
        await pickRoleInAsk(tester, 'Reviewer');

        await clickInSheet(tester, 'Start reviewer');

        expect(startedOn(backend, backend.reviewersStarted.single.$2), (
          role: 'reviewer',
          agent: AgentKind.codex,
          runsOn: 'sol · xhigh',
        ));
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, New chat is clicked, Reviewer is picked in its card, whose file names Codex on sol · xhigh, and No role after it, and Start chat is clicked, "
      "then a chat starts with no role, still on Codex, on its own terra · high, as New chat's does (A806).",
      (tester) async {
        backend.roleFiles = const [
          Role(
            name: 'reviewer',
            agent: AgentKind.codex,
            model: 'sol',
            effort: 'xhigh',
          ),
        ];
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'New chat');
        await pickRoleInAsk(tester, 'Reviewer');
        await pickRoleInAsk(tester, 'No role');

        await clickInSheet(tester, 'Start chat');

        expect(startedOn(backend, backend.reviewersStarted.single.$2), (
          role: null,
          agent: AgentKind.codex,
          runsOn: 'terra · high',
        ));
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, New chat is clicked, a role with a name longer than its button has room for is picked, and the pointer rests on the button, "
      'then the button is cut inside the sheet, and its tip says the name whole (A806).',
      (tester) async {
        const name = 'keeper-of-the-tide-tables-and-the-moorings-of-harbor';
        backend.roleFiles = const [Role(name: name, agent: AgentKind.claude)];
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'New chat');

        await pickRoleInAsk(tester, Role.labelOf(name));
        final start = inAskSheet(find.text('Start $name'));

        await restOn(tester, start);

        final sheet = tester.getRect(askSheet);
        final button = tester.getRect(inAskSheet(findTip('Start $name')));
        expect(tipSays(start, 'Start $name'), findsOneWidget);
        expect(
          tester
              .renderObject<RenderParagraph>(
                find.descendant(of: start, matching: find.byType(RichText)),
              )
              .didExceedMaxLines,
          isTrue,
        );
        expect(sheet.expandToInclude(button), sheet);
      },
    );

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, New chat is clicked, Start chat is clicked and Undo on its toast is clicked, "
      'then the new chat is stopped and gone, and the review is no chat\'s again (A392).',
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, 5602);
        await clickInSheet(tester, 'New chat');
        await clickInSheet(tester, 'Start chat');
        final started = backend.reviewersStarted.single.$2;

        await tester.tap(find.text('Undo'));
        await settle(tester);

        expect(
          {
            'deleted': backend.deletes,
            'listed': backend.chats.any((chat) => chat.id == started),
            'chat': backend.agentPages
                .firstWhere((page) => page.id == HarborAsk.page)
                .chat,
          },
          {
            'deleted': [started],
            'listed': false,
            'chat': null,
          },
        );
      },
    );
  });

  group(
    "Given harbor's PRs, PR #5602's review with your note on the picker's lines 42 to 43 waiting, no chat holding it, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() => backend = HarborAsk.backend(thread: [HarborAsk.note]));

      testWidgets(
        "when Ask an agent on PR #5602's row is clicked, "
        'then its box shows the line on what to do with your notes under the ask (A392).',
        (tester) async {
          await startOnHarbor(tester, backend);

          await askFromRow(tester, 5602);

          expect(
            inAskSheet(
              find.text(
                'Where a note explicitly asks for a change, make it. '
                'Otherwise, discuss it with me before changing anything.',
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets("when Ask an agent on PR #5602's row is clicked, "
          'then the line on what to do with your notes reads whole.', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        await askFromRow(tester, 5602);

        expect(readsWhole(tester, notesGoLine), isTrue);
      });

      testWidgets(
        "when PR #5602's row is clicked and Ask an agent in its review's head is clicked, "
        'then the line on what to do with your notes reads whole.',
        (tester) async {
          await startOnHarbor(tester, backend);
          await openPullFromRow(tester, 5602);

          await askFromReview(tester);

          expect(readsWhole(tester, notesGoLine), isTrue);
        },
      );

      testWidgets(
        "when Ask an agent on PR #5602's row is clicked and Docs pass is clicked, "
        'then Docs pass is sent the ask, the PR, your note and the line on what to do with it (A392).',
        (tester) async {
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);

          await clickInSheet(tester, 'Docs pass');

          expect(backend.sent.lastOrNull, (
            MadeUp.docsPass.id,
            '$_ask\n\n$_url\n\n${HarborAsk.note.words}\n\n'
                '$notesGoLine',
          ));
        },
      );
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review held by Docs pass, your note on its lines waiting to go, on the desktop, "
    "when PR #5602's row is clicked, and its review given the window, "
    'then Send notes stands in its head, no Ask an agent (A392).',
    (tester) async {
      final backend = HarborAsk.backend(
        thread: [HarborAsk.note],
        heldBy: MadeUp.docsPass.id,
      );
      await startOnHarbor(tester, backend);

      await openPullFromRow(tester, 5602);
      await tester.tap(iconNamed('Expand'));
      await settle(tester);

      expect(
        (
          review: pullReview.evaluate().length,
          send: find
              .descendant(of: pullReview, matching: find.text('Send notes'))
              .evaluate()
              .length,
          ask: askInHead.evaluate().length,
        ),
        (review: 1, send: 1, ask: 0),
      );
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review held by Docs pass, on the desktop, "
    "when Ask an agent on PR #5602's row is clicked, "
    'then its sheet offers Docs pass alone, with no New chat, as the server gives the review to no other chat.',
    (tester) async {
      final backend = HarborAsk.backend(heldBy: MadeUp.docsPass.id);
      await startOnHarbor(tester, backend);

      await askFromRow(tester, 5602);

      expect(sheetRows(tester, _rows), ['Docs pass']);
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review held by Docs pass, which you archived, on the desktop, "
    "when Ask an agent on PR #5602's row is clicked, "
    'then its sheet says its chat is archived, and to bring it back, with no chat to pick (L706).',
    (tester) async {
      final backend = HarborAsk.backend(
        heldBy: MadeUp.docsPass.id,
        archived: MadeUp.docsPass.id,
      );
      await startOnHarbor(tester, backend);

      await askFromRow(tester, 5602);

      expect(sheetRows(tester, _rows), isEmpty);
      expect(
        inAskSheet(
          find.text(
            'The chat it belongs to is archived. Bring it back, then send it.',
          ),
        ),
        findsOneWidget,
      );
    },
  );

  group(
    "Given harbor's PRs, PR #5602's review no chat holds, your note on the picker's lines 42 to 43 carrying a screenshot, on the desktop,",
    () {
      late FakeBackend backend;
      final screenshot = searchScreen();

      setUp(() async {
        backend = HarborAsk.backend()..agentPages = [HarborAsk.row];
        await backend.noteOnPage(
          HarborAsk.page,
          version: 0,
          path: HarborAsk.note.path!,
          text: HarborAsk.note.text!,
          address: HarborAsk.note.address!,
          words: 'Like this [image 1]',
          images: [YourImage(name: 'screen.png', bytes: screenshot)],
        );
      });

      testWidgets(
        "when PR #5602's row is clicked and picker.dart is clicked in its review's list, "
        "then your note's screenshot shows under its words in the review, read from the review's page.",
        (tester) async {
          await startOnHarbor(tester, backend);

          await openPullFromRow(tester, 5602);
          await showReviewList(tester);
          await pressReviewKey(tester, 'Files');
          await tester.tap(inReviewList(find.text('picker.dart')));
          await settle(tester);

          expect(imageOf(screenshot, within: pullReview), findsOneWidget);
        },
      );

      testWidgets(
        "when PR #5602's row is clicked, then picker.dart in its review's list, then Ask an agent in its head, then Docs pass, "
        "then your note's screenshot still shows under its words, Docs pass holding the review (A392).",
        (tester) async {
          await startOnHarbor(tester, backend);
          await openPullFromRow(tester, 5602);
          await showReviewList(tester);
          await pressReviewKey(tester, 'Files');
          await tester.tap(inReviewList(find.text('picker.dart')));
          await settle(tester);

          await askFromReview(tester);
          await clickInSheet(tester, 'Docs pass');

          expect(
            (
              holder: backend.agentPages
                  .firstWhere((page) => page.id == HarborAsk.page)
                  .chat,
              shot: imageOf(screenshot, within: pullReview).evaluate().length,
            ),
            (holder: MadeUp.docsPass.id, shot: 1),
          );
        },
      );
    },
  );

  group(
    "Given harbor's PRs, PR #5602's review keeping the ask Read the tide parser., its reading held, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() async {
        backend = HarborAsk.backend();
        await backend.setReviewAsk(HarborAsk.page, 'Read the tide parser.');
      });

      /// Holds the review's reading until what it returns completes, made
      /// in the test's own clock, where its completion is heard.
      Completer<void> holdReading() {
        final reading = Completer<void>();
        backend.reviewsHeld = reading.future;
        addTearDown(() {
          if (!reading.isCompleted) reading.complete();
        });
        return reading;
      }

      testWidgets(
        "when Ask an agent on PR #5602's row is clicked, "
        "then its sheet says it's opening #5602's review, with no ask in a box and no chat to give it to.",
        (tester) async {
          holdReading();
          await startOnHarbor(tester, backend);

          await askFromRow(tester, 5602);
          await tester.pump(onItsWayAfter);
          await tester.pump();

          expect(
            (
              opening: inAskSheet(
                find.text("Opening #5602's review…", findRichText: true),
              ).evaluate().length,
              box: inAskSheet(find.byType(EditableText)).evaluate().length,
              chat: inAskSheet(find.text('Docs pass')).evaluate().length,
            ),
            (opening: 1, box: 0, chat: 0),
          );
        },
      );

      testWidgets(
        "when Ask an agent on PR #5602's row is clicked, its reading comes and Docs pass is clicked, "
        'then Docs pass is given the review with Read the tide parser., the ask you kept.',
        (tester) async {
          final reading = holdReading();
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);

          reading.complete();
          await settle(tester);
          await clickInSheet(tester, 'Docs pass');

          expect(backend.reviewsGiven.lastOrNull, (
            HarborAsk.page,
            MadeUp.docsPass.id,
            'Read the tide parser.',
          ));
        },
      );
    },
  );

  group(
    "Given harbor's PRs, PR #5602's review yet to open, the server slow to take a give, on the desktop,",
    () {
      testWidgets(
        "when Ask an agent on PR #5602's row is clicked and Docs pass is clicked twice before the server answers, "
        'then the server is asked for one give (A392).',
        (tester) async {
          final takes = Completer<void>();
          final backend = HarborAsk.backend()..givesAfter = takes.future;
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);

          await clickInSheet(tester, 'Docs pass');
          await clickInSheet(tester, 'Docs pass');
          takes.complete();
          await settle(tester);

          expect(backend.reviewsGiven.length, 1);
        },
      );

      testWidgets(
        "when Docs pass is clicked in Ask an agent's sheet, the sheet closed and opened again, Read the lexer too. written in it, and the server then answers, "
        'then its box holds Read the lexer too.',
        (tester) async {
          final takes = Completer<void>();
          final backend = HarborAsk.backend()..givesAfter = takes.future;
          await startOnHarbor(tester, backend);
          await askFromRow(tester, 5602);
          await clickInSheet(tester, 'Docs pass');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await settle(tester);
          await askFromRow(tester, 5602);
          await tester.enterText(
            inAskSheet(find.byType(EditableText)),
            'Read the lexer too.',
          );
          await tester.pump();

          takes.complete();
          await settle(tester);

          expect(
            heldIn(tester, inAskSheet(find.byType(EditableText))),
            'Read the lexer too.',
          );
        },
      );

      testWidgets(
        "when PR #5602's review is given the window, Ask an agent in its head is clicked, Docs pass is clicked, the server tells it given and then answers, "
        'then the toast reads Sent to Docs pass, with Undo, as the head gave way to Send notes (A392).',
        (tester) async {
          final answers = Completer<void>();
          final backend = HarborAsk.backend()
            ..givenAnswerAfter = answers.future;
          await startOnHarbor(tester, backend);
          await openPullFromRow(tester, 5602);
          await tester.tap(iconNamed('Expand'));
          await settle(tester);
          await askFromReview(tester);

          await clickInSheet(tester, 'Docs pass');
          final headAsks = askInHead.evaluate().length;
          answers.complete();
          await settle(tester);

          expect(
            (
              headAsks: headAsks,
              head: find.text('Sent to Docs pass').evaluate().length,
              undo: find.text('Undo').evaluate().length,
            ),
            (headAsks: 0, head: 1, undo: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review yet to open, the server refusing a give as Release notes holds it, on the desktop, "
    "when Ask an agent on PR #5602's row is clicked and Docs pass is clicked, "
    'then the sheet stays, its box saying why the ask was not sent (A392).',
    (tester) async {
      final backend = HarborAsk.backend()
        ..reviewGiveRefusal = const Refused('Release notes holds it');
      await startOnHarbor(tester, backend);
      await askFromRow(tester, 5602);

      await clickInSheet(tester, 'Docs pass');

      expect(
        inAskSheet(find.text('Not sent · Release notes holds it')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review yet to open, the server slow to open it, on the desktop, "
    "when Ask an agent on PR #5602's row is clicked, "
    "then its sheet says under its head that it's opening #5602's review (A392).",
    (tester) async {
      final opens = Completer<void>();
      final backend = HarborAsk.backend()..pullOpensAfter = opens.future;
      await startOnHarbor(tester, backend);

      await askFromRow(tester, 5602);
      await tester.pump(onItsWayAfter);
      await tester.pump();

      expect(
        find.text("Opening #5602's review…", findRichText: true),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given harbor's PRs, the server refusing to open PR #5602's review, on the desktop, "
    "when Ask an agent on PR #5602's row is clicked, "
    "then its sheet says under its head that it couldn't open #5602's review, and why (A392).",
    (tester) async {
      final backend = FakeBackend(
        chats: MadeUp.chats,
        projects: [MadeUp.atlas, MadeUp.harborOnGitHub, MadeUp.tide],
        pullRequests: {MadeUp.harbor.id: HarborPulls.all},
      );
      await startOnHarbor(tester, backend);

      await askFromRow(tester, 5602);

      expect(
        find.textContaining("Couldn't open #5602's review", findRichText: true),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review opening before the list of pages holds it, on the desktop, "
    "when Ask an agent on PR #5602's row is clicked, the list then holds the review and New chat is clicked, "
    'then Start chat stands in the sheet (A392).',
    (tester) async {
      final backend = HarborAsk.backend()..pullOpensUnlisted = true;
      await startOnHarbor(tester, backend);
      await askFromRow(tester, 5602);

      backend.agentPages = [...backend.agentPages, HarborAsk.row];
      await settle(tester);
      await clickInSheet(tester, 'New chat');

      expect(inAskSheet(find.text('Start chat')), findsOneWidget);
    },
  );

  testWidgets(
    "Given harbor's PRs, PR #5602's review yet to open, the Coordinator role on Codex, its roles slow to read, on the desktop, "
    "when Ask an agent on PR #5602's row is clicked, New chat is clicked, Coordinator is picked and Start coordinator is clicked before the roles are read, "
    'then the new chat starts on Codex once they are (A392).',
    (tester) async {
      final roles = Completer<void>();
      final backend = HarborAsk.backend()
        ..roleFiles = const [Role(name: 'coordinator', agent: AgentKind.codex)];
      await startOnHarbor(tester, backend);
      backend.rolesWait.add(roles.future);
      await askFromRow(tester, 5602);
      await clickInSheet(tester, 'New chat');
      await pickRoleInAsk(tester, 'Coordinator');

      await clickInSheet(tester, 'Start coordinator');
      roles.complete();
      await settle(tester);

      expect(backend.launched.single.$1, AgentKind.codex);
    },
  );

  group("Given harbor's PRs, PR #5602's review yet to open, on the desktop,", () {
    late FakeBackend backend;

    setUp(() => backend = HarborAsk.backend());

    testWidgets("when Ask an agent on PR #5602's row is clicked, "
        'then its sheet stands under the button, over its width (A392).', (
      tester,
    ) async {
      await startOnHarbor(tester, backend);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(prRow(5602)));
      await settle(tester);
      final button = askOnRow(5602);
      final under = tester.getRect(button);

      await tester.tap(button);
      await settle(tester);

      final sheet = tester.getRect(askSheet);
      expect(
        (
          under: sheet.top >= under.bottom,
          over: sheet.left < under.right && sheet.right > under.left,
        ),
        (under: true, over: true),
      );
    });

    testWidgets(
      "when Ask an agent on PR #5602's row is clicked, "
      'then the ask is written in the app\'s one message box (the owner, on the issues\' page).',
      (tester) async {
        await startOnHarbor(tester, backend);

        await askFromRow(tester, 5602);

        expect(inAskSheet(find.byType(MessageBox)), findsOneWidget);
      },
    );

    testWidgets(
      "when the pointer rests on PR #5602's row and Open on GitHub in its hover is clicked, "
      "then PR #5602's page on GitHub opens in the browser (A392).",
      (tester) async {
        final links = OpenedLinks();
        await startOnHarbor(tester, backend, overrides: [links.override]);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(prRow(5602)));
        await settle(tester);

        await tester.tap(
          find.descendant(of: prRow(5602), matching: findTip('Open on GitHub')),
        );
        await tester.pump();

        expect(links.opened, [
          (Uri.parse(_url), LaunchMode.externalApplication),
        ]);
      },
    );
  });

  testWidgets(
    "Given harbor's PRs, PR #5602 titled \"Parse `tides` once\", its review yet to open, on the desktop, "
    "when Ask an agent on PR #5602's row is clicked, New chat is clicked and Start chat is clicked, "
    'then the new chat in your list and the toast both say Parse tides once, without the backticks.',
    (tester) async {
      final backend = HarborAsk.backend(title: 'Parse `tides` once');
      await startOnHarbor(tester, backend);
      await askFromRow(tester, 5602);
      await clickInSheet(tester, 'New chat');

      await clickInSheet(tester, 'Start chat');

      expect(
        (
          chat: topRow(tester),
          toast: find.text('Sent to Parse tides once').evaluate().length,
        ),
        (chat: 'Parse tides once', toast: 1),
      );
    },
  );
}
