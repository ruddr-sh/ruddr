import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../support/fixtures.dart';
import '../support/motion.dart' show midMotion, settle;
import 'formatted_bubble_test.dart' show styleOf;
import 'from_agents_test.dart' show lineOf, openSearch, tapLine;
import 'team_lines_test.dart' show asked, openThread, toReviewer, wordsOf;
import 'your_turns_test.dart' show reviewerMail;

/// The first line of the agent's words on the reviewer's mail.
const formattedFirst = 'Both widths hold B.';

/// The agent's words on the reviewer's mail, after it: a table, bold words
/// and a list.
final formattedWords = AgentMessage(
  id: 'words',
  at: DateTime(2026, 11, 6, 14, 41),
  text:
      '$formattedFirst\n'
      '\n'
      '| Width | Field |\n'
      '| --- | --- |\n'
      '| 390 | under the thumb |\n'
      '| 1280 | under the thumb |\n'
      '\n'
      '- **Recent searches** stay under the field.\n'
      '- The empty state keeps its three suggestions.',
);

/// Each line of words the run draws that holds [words], once a line.
Finder drawnInRun(String words) => find.descendant(
  of: find.byType(InfoRun),
  matching: find.byWidgetPredicate(
    (widget) => widget is RichText && widget.text.toPlainText().contains(words),
  ),
);

/// The agent's words' place in the run, their line or the whole of them.
Finder get wordsPlace => find.byWidgetPredicate(
  (widget) => widget is InfoLine && widget.item.id == 'words',
);

/// Clicks [finder], past a double click's wait, which a click on words
/// waits out before it folds them, and lets what it starts end.
Future<void> clickAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump(kDoubleTapTimeout);
  await settle(tester);
}

void main() {
  group(
    "Given Search open on a turn the reviewer's mail started after the agent's reply to you, which ends on the agent's words with a table, bold words and a list,",
    () {
      const first = formattedFirst;
      final thread = [...ChatState.searchThread, reviewerMail, formattedWords];

      testWidgets("when you open its run and click the words' line, "
          'then their table shows as a table.', (tester) async {
        await openSearch(tester, thread, chats: ChatState.atRest);

        await tapLine(tester, first);
        await tapLine(tester, first);

        expect(
          find.descendant(
            of: find.byType(InfoRun),
            matching: find.byType(Table),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        "when you open its run and click the words' line, "
        'then their bold words are drawn bold and the rest of their item is not.',
        (tester) async {
          await openSearch(tester, thread, chats: ChatState.atRest);

          await tapLine(tester, first);
          await tapLine(tester, first);

          expect(
            [
              styleOf(tester, 'Recent searches').fontWeight,
              styleOf(tester, 'stay under the field.').fontWeight,
            ],
            [FontWeight.w600, FontWeight.w400],
          );
        },
      );

      testWidgets("when you open its run and click the words' line, "
          'then each item of their list has a bullet before it.', (
        tester,
      ) async {
        await openSearch(tester, thread, chats: ChatState.atRest);

        await tapLine(tester, first);
        await tapLine(tester, first);

        expect(
          find.descendant(
            of: find.byType(InfoRun),
            matching: find.byType(ListDisc),
          ),
          findsNWidgets(2),
        );
      });

      testWidgets("when you open its run and click the words' line, "
          'then their words stand upright, not in italics.', (tester) async {
        await openSearch(tester, thread, chats: ChatState.atRest);

        await tapLine(tester, first);
        await tapLine(tester, first);

        expect(
          styleOf(
            tester,
            'The empty state keeps its three suggestions.',
          ).fontStyle,
          isNot(FontStyle.italic),
        );
      });
    },
  );

  // Opened, the agent's words grow into the whole of them from where their
  // line's quote stood, and fold back into the one line (A344).
  group(
    "Given Search open on a turn the reviewer's mail started after the agent's reply to you, which ends on the agent's words, their run open,",
    () {
      const first = formattedFirst;
      final thread = [...ChatState.searchThread, reviewerMail, formattedWords];

      Future<void> openRun(WidgetTester tester) async {
        await openSearch(tester, thread, chats: ChatState.atRest);
        await tapLine(tester, first);
      }

      testWidgets("when the words' line is clicked, "
          'then their first line shows once in the run.', (tester) async {
        await openRun(tester);

        await tapLine(tester, first);

        expect(drawnInRun(first), findsOneWidget);
      });

      testWidgets("when the words' line is clicked, "
          "then their whole words start where its quote stood, on that line.", (
        tester,
      ) async {
        await openRun(tester);
        final quote = tester.getRect(drawnInRun(first));
        final line = tester.getSize(lineOf(first)).height;

        await tapLine(tester, first);

        // The thread may move as it grows: where the line stood is the top
        // of its place in the run.
        final place = tester.getRect(wordsPlace).top;
        final words = tester.getRect(drawnInRun(first));
        expect(
          (
            left: words.left,
            onLine: words.top >= place && words.top < place + line,
          ),
          (left: quote.left, onLine: true),
        );
      });

      testWidgets(
        "when the words' line is clicked, "
        'then midway their place stands taller than the line and shorter than the whole words, growing from one to the other.',
        (tester) async {
          await openRun(tester);
          final words = wordsPlace;
          final line = tester.getSize(words).height;

          await tester.tap(
            find.descendant(of: words, matching: find.text(first)),
          );
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getSize(words).height;
          await settle(tester);
          final whole = tester.getSize(words).height;

          expect(
            (taller: midway > line, shorter: midway < whole),
            (taller: true, shorter: true),
          );
        },
      );

      testWidgets(
        "when the words' line is clicked and their words clicked in turn, "
        "then the line quotes their first line again, none of the rest showing, in the run still open on the reviewer's mail.",
        (tester) async {
          await openRun(tester);
          await tapLine(tester, first);

          await clickAndSettle(tester, drawnInRun(first));

          expect(
            (
              line: lineOf(first).evaluate().length,
              table: find
                  .descendant(
                    of: find.byType(InfoRun),
                    matching: find.byType(Table),
                  )
                  .evaluate()
                  .length,
              mail: lineOf('From reviewer').evaluate().length,
            ),
            (line: 1, table: 0, mail: 1),
          );
        },
      );
    },
  );

  // A line with what happened before its words keeps it as they read whole
  // under it, and no longer quotes them (A344).
  testWidgets(
    "Given Search's run open on its members' reports, "
    "when you click the reviewer's report, "
    "then its line reads From reviewer alone, the report's first line showing once in the run.",
    (tester) async {
      await openSearch(
        tester,
        ChatState.searchThreadWithReports,
        chats: ChatState.atRest,
      );
      await tapLine(tester, 'From reviewer');

      await tapLine(tester, 'From reviewer');

      expect(
        (
          wordsOf(tester, 'From reviewer').join(' | '),
          drawnInRun(
            'B: recent searches sit under the thumb.',
          ).evaluate().length,
        ),
        ('From reviewer', 1),
      );
    },
  );

  testWidgets(
    "Given Search's thread ending in its message to the reviewer, "
    'when its line is tapped, '
    "then the line reads To reviewer alone, the message's first line showing once in the run.",
    (tester) async {
      await openThread(tester, TeamState.search.id, [
        asked,
        toReviewer,
      ], chats: TeamState.atRest);

      await tapLine(tester, 'To reviewer');

      expect(
        (
          wordsOf(tester, 'To reviewer').join(' | '),
          drawnInRun('Compare A and B for one-handed use.').evaluate().length,
        ),
        ('To reviewer', 1),
      );
    },
  );
}
