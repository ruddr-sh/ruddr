import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';
import 'formatted_bubble_test.dart' show styleOf;
import 'from_agents_test.dart' show openSearch, tapLine;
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
}
