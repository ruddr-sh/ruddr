import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';

import '../support/calls.dart' show containerOf;
import '../support/chat_number_fixtures.dart';
import '../support/mention_fixtures.dart';
import '../support/mentions.dart';
import '../support/motion.dart';
import 'chat_by_number_test.dart' show showDesignPages;
import 'mention_test.dart' show chipsInThread;

// A run's line and an information line draw a chat written by its number
// as its chip, as a message does (mentions.md, *A chat written by its
// number is its chip too*; L248): a tool's summary, words as written, and
// a message's quote alike, each chip as tall as its line, a click away
// from its chat.

/// Design pages' agent's call of [tool] at 19:20, its summary [summary].
ToolCall calls(String tool, String summary) => ToolCall(
  id: 'call',
  at: MentionsPage.at(19, 20),
  name: tool,
  summary: summary,
);

/// The information line Payments' chip stands on.
final paymentsLine = find.ancestor(
  of: chipNamed('Payments'),
  matching: find.byType(InfoLineRow),
);

void main() {
  testWidgets(
    "Given Design pages' thread ending with a run whose Bash line reads Reading the last machine moves of chats 25 and 26, "
    'when Design pages opens, '
    "then the line draws Marketing's chip, then Payments', in place of the chats' numbers.",
    (tester) async {
      await showDesignPages(tester, [
        calls('Bash', 'Reading the last machine moves of chats 25 and 26'),
      ]);

      expect(chipsInThread(tester), [
        ChatNumbers.marketing.id,
        ChatNumbers.payments.id,
      ]);
      expect(find.textContaining('chats 25'), findsNothing);
    },
  );

  testWidgets(
    "Given Design pages' thread ending with Marketing's message Ask chat:26 for the plans., "
    'when Design pages opens, '
    "then its line From Marketing draws Payments' chip in place of chat:26.",
    (tester) async {
      await showDesignPages(tester, [
        FromAgent(
          id: 'from',
          at: MentionsPage.at(19, 20),
          terminal: 't7',
          chat: ChatNumbers.marketing.id,
          text: 'Ask chat:26 for the plans.',
        ),
      ]);

      expect(chipsInThread(tester), [ChatNumbers.payments.id]);
      expect(find.textContaining('chat:26'), findsNothing);
    },
  );

  testWidgets(
    "Given Design pages' thread ending with a run whose Bash line reads Reading the last machine moves of chat 26, "
    'when Design pages opens, '
    "then Payments' chip stands whole inside its line.",
    (tester) async {
      await showDesignPages(tester, [
        calls('Bash', 'Reading the last machine moves of chat 26'),
      ]);

      // Its box, to the half pixel the line's type may set it off by.
      final chip = tester.getRect(chipNamed('Payments')).deflate(0.5);

      expect(
        (
          inLine: tester.getRect(paymentsLine).intersect(chip) == chip,
          uncut: uncutOf(tester, chipNamed('Payments')).intersect(chip) == chip,
        ),
        (inLine: true, uncut: true),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with a run whose Bash line reads Reading the last machine moves of chat 26, "
    "when Payments' chip on the line is clicked, "
    'then Payments opens.',
    (tester) async {
      await showDesignPages(tester, [
        calls('Bash', 'Reading the last machine moves of chat 26'),
      ]);

      await tester.tap(chipNamed('Payments'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        containerOf(tester).read(openChatIdProvider),
        ChatNumbers.payments.id,
      );
    },
  );
}
