import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/github_alerts.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/alert_head.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';

import '../support/alerts.dart';
import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/issue_threads.dart';
import '../support/marks.dart';
import '../support/motion.dart' show settle;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart' show inIssue;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'copy_test.dart' show aMouse, click, copyOf;
import 'formatted_bubble_test.dart' show answer, searchWith, styleOf, wordsOf;
import 'team_lines_test.dart' show clipboardOf;

// GitHub's alerts, `> [!NOTE]`, drawn wherever a message's Markdown is (A714;
// docs.md, *You type into the page*): the quote, its kind's icon and name over
// its words.

/// Opens Search's chat, which ends on an answer that says [markdown].
Future<void> showAnswer(WidgetTester tester, String markdown) async {
  await pumpApp(tester, backend: searchWith([answer(markdown)]));
  await showChat(tester, ChatState.search.id);
}

void main() {
  readsSemantics();

  testWidgets('Given an answer with each of the five alerts, '
      'when its chat opens, '
      'then each alert has its name over its words, and no marker shows.', (
    tester,
  ) async {
    await showAnswer(tester, fiveAlerts);

    expect(alertNames(tester, find.byType(ThreadView)), [
      'Note',
      'Tip',
      'Important',
      'Warning',
      'Caution',
    ]);
    expect(wordsOf('[!'), findsNothing);
  });

  testWidgets(
    'Given an answer with each of the five alerts, in the light theme, '
    'when its chat opens, '
    "then a tip's name and bar are positive, a caution's negative, and the others' ink.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAnswer(tester, fiveAlerts);

      expect(
        {
          for (final (name, words) in [
            ('Note', 'The tide turns at four.'),
            ('Tip', 'Go at slack water.'),
            ('Important', 'Tie up twice.'),
            ('Warning', 'The pier is wet.'),
            ('Caution', 'Never moor at berth 5.'),
          ])
            name: (
              styleOf(tester, name).color,
              barBeside(tester, wordsOf(words)),
            ),
        },
        {
          'Note': (Palette.light.ink, Palette.light.ink),
          'Tip': (Palette.light.positive, Palette.light.positive),
          'Important': (Palette.light.ink, Palette.light.ink),
          'Warning': (Palette.light.ink, Palette.light.ink),
          'Caution': (Palette.light.negative, Palette.light.negative),
        },
      );
    },
  );

  testWidgets(
    'Given an answer with a tip that holds a list and code, '
    'when its chat opens, '
    'then its name, its list and its code stand in that order, one under another.',
    (tester) async {
      await showAnswer(
        tester,
        '> [!TIP]\n> - Shut the hatch\n>\n> ```\n> tide stop\n> ```',
      );

      final tops = [
        for (final words in ['Tip', 'Shut the hatch', 'tide stop'])
          tester.getRect(wordsOf(words)).top,
      ];
      expect(tops, [...tops]..sort());
      expect(tops.toSet(), hasLength(tops.length));
      expect(alertNames(tester, find.byType(ThreadView)), ['Tip']);
    },
  );

  testWidgets(
    "Given an answer with a quote whose marker has words after it on its line, in the light theme, "
    'when its chat opens, '
    'then it is a plain quote, its marker as written.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAnswer(tester, '> [!NOTE] Mind this.\n> The tide turns.');

      expect(find.byType(AlertHead), findsNothing);
      expect(
        barBeside(tester, wordsOf('[!NOTE] Mind this.')),
        Palette.light.line2,
      );
    },
  );

  testWidgets('Given an answer that is a note, '
      'when a screen reader reads its chat, '
      'then it says the name, then the words.', (tester) async {
    await showAnswer(tester, '> [!NOTE]\n> The tide turns at four.');

    expect(
      screenReaderLabels().join('\n'),
      contains('Note\nThe tide turns at four.'),
    );
  });

  testWidgets(
    'Given an answer that is a note, '
    'when you click its Copy, '
    'then the clipboard holds its Markdown as it was written, its marker too.',
    (tester) async {
      const written = '> [!NOTE]\n> The tide **turns** at four.';
      await showAnswer(tester, written);
      final copied = clipboardOf(tester);
      final mouse = await aMouse(tester);
      await mouse.moveTo(tester.getCenter(wordsOf('The tide')));
      await settle(tester);

      await click(tester, mouse, copyOf('The tide'));
      await settle(tester);

      expect(copied, [written]);
    },
  );

  testWidgets(
    "Given a pull request whose description is a warning and whose comment is a tip, "
    'when its Conversation is opened, '
    'then each has its name over its words, and no marker shows.',
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(
          github: ReviewGitHub(
            talk: [
              ReviewTalk(
                kind: ReviewTalkKind.description,
                who: 'fxschwartz',
                at: DateTime.utc(2026, 11, 22, 14),
                body: '> [!WARNING]\n> It drops the old picker.',
              ),
              ReviewTalk(
                kind: ReviewTalkKind.comment,
                who: 'tvaldez',
                at: DateTime.utc(2026, 11, 23, 9),
                body: '> [!TIP]\n> Read the picker first.',
              ),
            ],
          ),
        ),
      );
      await openReviewExpanded(tester);

      await openConversation(tester);

      expect(alertNames(tester, conversation), ['Warning', 'Tip']);
      expect(
        inConversation(find.textContaining('[!', findRichText: true)),
        findsNothing,
      );
    },
  );

  testWidgets('Given words that open with a warning, '
      'when they are drawn on one line, '
      "then the line draws the warning's name, a colon and its words.", (
    tester,
  ) async {
    await showLine(
      tester,
      const MessageLine(
        '> [!WARNING]\n> The pier is **wet**.\n\nGo.',
        maxLines: 1,
      ),
    );

    expect(drawnMarks(tester, find.byType(MessageLine)), [
      'Warning: The pier is <b>wet</b>.',
    ]);
  });

  testWidgets('Given P10, its context a warning, '
      'when it shows in the side panel, '
      "then the warning's name stands over its words.", (tester) async {
    await showDecision(
      tester,
      DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(DecisionsPage.p10),
        views: {
          DecisionsPage.p10.id: DecisionView(
            version: 1,
            blocks: const [
              DecisionBlock(id: 'q', text: DecisionsPage.p10Question),
              DecisionBlock(
                id: 'ctx',
                text: '> [!WARNING]\n> The bar holds three figures.',
              ),
              DecisionBlock(id: 'A', title: 'Three', text: 'As now.'),
              DecisionBlock(id: 'B', title: 'Four', text: 'One more.'),
            ],
          ),
        },
      ),
      DecisionsPage.p10.id,
    );

    final head = tester.getRect(inPanel(find.byType(AlertHead)));
    final words = tester.getRect(
      inPanel(find.text('The bar holds three figures.', findRichText: true)),
    );
    expect(head.bottom, lessThanOrEqualTo(words.top));
    expect(head.left, words.left);
  });

  group(
    "Given harbor's #6150 with Release notes on it, quayside's comment a note that says Note twice,",
    () {
      const body = '> [!NOTE]\n> Note the tide. Note the wind.';

      testWidgets('when the issue opens, '
          "then the comment draws its name, and no marker.", (tester) async {
        await openLocalDatabase(
          tester,
          backendSaying(body, chat: HarborAsk.releaseNotes.id),
        );

        expect(inIssue(find.byType(AlertHead)), findsOneWidget);
        expect(
          inIssue(find.textContaining('[!NOTE]', findRichText: true)),
          findsNothing,
        );
      });

      testWidgets(
        'when a note on the first Note of its words is sent, '
        "then the server takes it on that one, where the comment's Markdown has it.",
        (tester) async {
          final backend = backendSaying(body, chat: HarborAsk.releaseNotes.id);
          await openLocalDatabase(tester, backend);
          await noteOnWords(
            tester,
            'Note',
            text: inIssue(
              find.textContaining('Note the tide', findRichText: true),
            ),
          );

          await sendInMargin(tester, 'Which tide?');

          final quoted = threadOf(backend).single.quoted!;
          expect(body.substring(quoted.start), 'Note the tide. Note the wind.');
        },
      );
    },
  );

  testWidgets(
    "Given an important alert's name over words, the text twice as large, "
    'when it is drawn in a wide room and in one narrower than its name, '
    'then it is as tall in both as its height was told before.',
    (tester) async {
      const words = TextStyle(fontSize: FontSizes.m, height: Fonts.height);
      const scaler = TextScaler.linear(2);
      Widget headIn(double width) => MediaQuery(
        data: const MediaQueryData(textScaler: scaler),
        child: DefaultTextStyle(
          style: words,
          child: SizedBox(
            width: width,
            child: const Align(
              alignment: Alignment.topLeft,
              heightFactor: 1,
              child: AlertHead(AlertKind.important),
            ),
          ),
        ),
      );
      final heights = <double>[];

      for (final width in [400.0, 60.0]) {
        await showLine(tester, headIn(width));
        heights.add(tester.getSize(find.byType(AlertHead)).height);
      }

      final told = AlertHead.heightOf(words, scaler);
      expect(heights, [told, told]);
    },
  );
}
