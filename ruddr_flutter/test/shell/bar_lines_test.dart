import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;
import 'package:ruddr_flutter/src/shell/rail.dart' show Rail;

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/bar_lines.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/mention_fixtures.dart';
import '../support/mentions.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../widgets/quiet_scrollbar_test.dart' show bandOf, thumbOf;
import 'mention_picker_test.dart' show showDesignPages, writeAndSettle;
import 'page_margin_test.dart' show n4Card, webWith;
import 'thread_foot_test.dart' show n4TalkedBackend, scrollUpFromFoot, talkIn;

// Lists show no scrollbar, and the places you read at length keep theirs
// (polish.md, *8*); a list draws a line where its rows go on under a bar,
// and none once nothing does (polish.md, *13*; L251).

void main() {
  readsSemantics();

  testWidgets("Given design page 17's chats in a window 1280 by 480, "
      "when you point at the rail's chats and turn the wheel down over them, "
      'then the rail draws no thumb.', (tester) async {
    await showAgentsPage(
      tester,
      AgentsPage.backend(),
      window: const Size(1280, 480),
    );

    await turnWheel(
      tester,
      tester.getCenter(railRowOf(ChatState.designPages.name)),
      200,
    );
    await settle(tester);

    expect(bandOf(find.byType(Rail)), findsNothing);
  });

  testWidgets(
    'Given v1 given the window, n4 whole in its card, its talk longer than the card holds, '
    'when you scroll its talk up from its foot, '
    "then the talk's thumb shows at its edge.",
    (tester) async {
      await startWithPage(tester, n4TalkedBackend(), webWith());
      await openPageExpanded(tester, shows: const PageNoteShows('n4'));

      await scrollUpFromFoot(tester, n4Card);

      expect(thumbOf(tester, talkIn(n4Card)).shown, 1);
    },
  );

  group(
    "Given Design pages open, every chat the rail lists more than @'s list holds,",
    () {
      testWidgets(
        'when @ is written in its composer, '
        "then the list draws no line at its foot, its rows going on under its own edge, as no bar stands there (A326).",
        (tester) async {
          await showDesignPages(tester, MentionsPage.backend());

          await writeAndSettle(tester, '@');

          expect(barLinesIn(mentionList), findsNothing);
        },
      );

      testWidgets(
        'when @ is written in its composer and the list scrolled partway, '
        "then the list draws no line at its head, its rows going on under its own edge, as no bar stands there (A326).",
        (tester) async {
          await showDesignPages(tester, MentionsPage.backend());
          await writeAndSettle(tester, '@');

          await tester.drag(mentionList, const Offset(0, -60));
          await settle(tester);

          expect(barLinesIn(mentionList), findsNothing);
        },
      );
    },
  );
}
