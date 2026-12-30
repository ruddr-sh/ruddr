import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/follows_foot.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'page_docked_test.dart' show n4Docked;
import 'page_margin_test.dart' show n4Card, webWith;
import 'page_pane_test.dart' show sendNote;

// A thread open at its foot follows what comes in, your reply as you send it
// and the agent's as it lands, as the chat's thread does; scrolled up, it
// stays where you are (L69): a page's note in the margin, given the window
// or docked, and a decision's thread in the side panel, docked or expanded.

/// Your talk with n4's agent after your note, longer than n4's card holds:
/// its reply, your one question, all it answered to that, which stands whole
/// (thread-lines/p1 A), and your last words, from 14:14 on.
final n4Talk = [
  for (final (index, words) in const [
    'It could, on its line: who opened it, and when, as the chat names its '
        'agent beside each of its messages, in the same small type, so that '
        "the card reads as one of the chat's own lines.",
    'Would the time be when it opened, or when it last changed? The two '
        'differ by hours on a page that grew all afternoon.',
    'When it opened. The last change shows on the version line under it, '
        'so the card keeps one time of its own and the thread tells the '
        'rest, version by version, each with its own time.',
    'Two agents can open the same page in turn, one after the other, on the '
        'same topic, and it holds for them too.',
    'The first to open it stays on the card; the second shows in the '
        'thread, where its version line names it, as a member of the team '
        'that drew the next version.',
    'So the card holds one line for that, under the title, and no more.',
    'One line under the title, cut at its end when the margin is narrow, '
        'its whole words in the tip as you hover it, as the chat list cuts a '
        "chat's name.",
    'The tip stays short too, and says the agent first.',
    'The agent first, then when it opened, then the version it is at, all '
        'on one line, which the tip shows whole.',
    'The line outlives the page, once that is archived with its chat.',
    'It stays as it was, faded with the card, so that an old page still '
        'tells who drew it when you come back to it from the history.',
    'The phone has it too, where the sheet has no margin for such a line.',
    'On the phone the sheet names the agent over the thread, under the '
        'grab, in the same words, and the tip becomes a long press.',
    'A long press already notes the page there, and the two never clash.',
    'They would on the page, never in the sheet: the long press notes only '
        "on the page's own surface, and the sheet's line is outside it.",
    'Fine. Draw both and I will pick.',
  ].indexed)
    PageEntry(
      kind: index == 1 || index == 15
          ? PageEntryKind.write
          : PageEntryKind.reply,
      at: DateTime(2026, 11, 6, 14, 14 + index),
      id: 'n${5 + index}',
      note: 'n4',
      words: words,
    ),
];

/// v1 seen, P9 open on it, and your two notes, both open: n1, which its
/// agent replied to once, and n4, newer, with [n4Talk] after it.
FakeBackend n4TalkedBackend() => PagesPage.backend(
  row: PagesPage.page.copyWith(seenVersion: 1),
  view: AgentPageView(
    page: PagesPage.id,
    version: 1,
    file: PagesPage.file,
    thread: [...PagesPage.v1TwoNotes.thread, ...n4Talk],
  ),
  questions: [PagesPage.p9],
);

/// The agent's next reply in n4, and yours.
const n4Reply = 'Short it is: the agent, then when.';
const yourReply = 'And the same on the phone.';

/// The scroll a thread's talk is in, in [what].
Finder talkIn(Finder what) => find
    .descendant(
      of: find.descendant(
        of: what,
        matching: find.byType(FollowsFoot),
        matchRoot: true,
      ),
      matching: find.byType(Scrollable),
    )
    .first;

/// Scrolls the talk in [what] to its foot, as a drag up through it does,
/// and lets it settle.
Future<void> scrollToFoot(WidgetTester tester, Finder what) async {
  await tester.drag(talkIn(what), const Offset(0, -4000));
  await settle(tester);
}

/// Scrolls the talk in [what] to its foot and then back up by 120 points,
/// as two drags through it do, and lets it settle.
Future<void> scrollUpFromFoot(WidgetTester tester, Finder what) async {
  await scrollToFoot(tester, what);
  await tester.drag(talkIn(what), const Offset(0, 120));
  await settle(tester);
}

/// Matches a rect whose foot is in sight in [view]: below its top and
/// above its foot.
Matcher endsIn(Rect view) => predicate<Rect>(
  (rect) => rect.bottom > view.top && rect.bottom <= view.bottom + .5,
  'a rect ending in $view',
);

/// A reply of P8's agent at 14:39 longer than the decision's thread
/// holds, ending in [end].
DecisionEntry longP8Reply(String end) => DecisionEntry(
  id: 'n2',
  kind: DecisionEntryKind.reply,
  at: DateTime(2026, 11, 6, 14, 39),
  text: [
    for (var line = 0; line < 12; line++) DecisionsPage.p8Reply.text,
    end,
  ].join('\n\n'),
);

/// The last words of [longP8Reply].
const p8ReplyEnd = 'Collapse docks it again, where it was.';

void main() {
  readsSemantics();

  group('Given v1 given the window, n4 whole in its card, its talk longer '
      'than the card holds, scrolled to its foot,', () {
    late FakeBackend backend;

    setUp(() => backend = n4TalkedBackend());

    Future<void> show(WidgetTester tester) async {
      await startWithPage(tester, backend, webWith());
      await openPageExpanded(tester, shows: const PageNoteShows('n4'));
      await scrollToFoot(tester, n4Card);
    }

    Finder words(String words) => find.descendant(
      of: n4Card,
      matching: find.text(words, findRichText: true),
    );

    testWidgets('when its agent replies, '
        "then the reply ends at the card's foot, in sight.", (tester) async {
      await show(tester);

      backend.replyInPageNote(PagesPage.id, 'n4', n4Reply);
      await deliver(tester);
      await settle(tester);

      expect(
        tester.getRect(words(n4Reply)),
        endsIn(tester.getRect(talkIn(n4Card))),
      );
    });

    testWidgets('when you send a reply, '
        "then yours ends at the card's foot, in sight.", (tester) async {
      await show(tester);

      await sendNote(tester, yourReply);
      await settle(tester);

      expect(
        tester.getRect(words(yourReply).first),
        endsIn(tester.getRect(talkIn(n4Card))),
      );
    });

    testWidgets('when its agent replies, '
        "then halfway the reply shows in part as it opens in at the card's "
        'foot.', (tester) async {
      await show(tester);

      backend.replyInPageNote(PagesPage.id, 'n4', n4Reply);
      await deliver(tester);
      await tester.pump(midMotion);
      final halfway = foldShown(tester, words(n4Reply));
      // The fold the reply opens in, as much of it as is open.
      final shown = tester.getRect(
        find
            .ancestor(
              of: words(n4Reply),
              matching: find.bySubtype<SizeTransition>(),
            )
            .first,
      );
      await settle(tester);
      final opened = foldShown(tester, words(n4Reply));

      expect(halfway, inExclusiveRange(0, opened));
      expect(shown, endsIn(tester.getRect(talkIn(n4Card))));
    });

    testWidgets('when its agent replies, '
        "then the reply has opened in within motion.md's limit.", (
      tester,
    ) async {
      await show(tester);

      backend.replyInPageNote(PagesPage.id, 'n4', n4Reply);
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
    });
  });

  testWidgets('Given reduced motion, v1 given the window, n4 whole in its '
      'card, its talk longer than the card holds, scrolled to its foot, '
      'when its agent replies, '
      "then one frame shows the reply whole at the card's foot.", (
    tester,
  ) async {
    setReducedMotion(tester);
    final backend = n4TalkedBackend();
    await startWithPage(tester, backend, webWith());
    await openPageExpanded(tester, shows: const PageNoteShows('n4'));
    await scrollToFoot(tester, n4Card);

    backend.replyInPageNote(PagesPage.id, 'n4', n4Reply);
    await deliver(tester);

    expect(
      tester.getRect(
        find.descendant(
          of: n4Card,
          matching: find.text(n4Reply, findRichText: true),
        ),
      ),
      endsIn(tester.getRect(talkIn(n4Card))),
    );
  });

  group('Given v1 given the window, n4 whole in its card, its talk longer '
      'than the card holds, scrolled up from its foot,', () {
    late FakeBackend backend;

    setUp(() => backend = n4TalkedBackend());

    Future<void> show(WidgetTester tester) async {
      await startWithPage(tester, backend, webWith());
      await openPageExpanded(tester, shows: const PageNoteShows('n4'));
      await scrollUpFromFoot(tester, n4Card);
    }

    /// Where your last words before the new ones stand.
    Rect lastWordsOf(WidgetTester tester) => tester.getRect(
      find.descendant(
        of: n4Card,
        matching: find.text(n4Talk.last.words!, findRichText: true),
      ),
    );

    testWidgets('when its agent replies, '
        'then what you read stays where it was.', (tester) async {
      await show(tester);
      final before = lastWordsOf(tester);

      backend.replyInPageNote(PagesPage.id, 'n4', n4Reply);
      await deliver(tester);
      await settle(tester);

      expect(lastWordsOf(tester), before);
    });

    testWidgets('when you send a reply, '
        'then what you read stays where it was.', (tester) async {
      await show(tester);
      final before = lastWordsOf(tester);

      await sendNote(tester, yourReply);
      await settle(tester);

      expect(lastWordsOf(tester), before);
    });
  });

  testWidgets('Given v1 given the window, n4 whole in its card with no '
      'reply, the card holding all of it, '
      'when its agent replies at more length than the card holds, '
      "then the reply ends at the card's foot, in sight.", (tester) async {
    final backend = PagesPage.backend(
      row: PagesPage.page.copyWith(seenVersion: 1),
      view: PagesPage.v1TwoNotes,
      questions: [PagesPage.p9],
    );
    await startWithPage(tester, backend, webWith());
    await openPageExpanded(tester, shows: const PageNoteShows('n4'));

    backend.replyInPageNote(
      PagesPage.id,
      'n4',
      [for (final entry in n4Talk) entry.words!, n4Reply].join(' '),
    );
    await deliver(tester);
    await settle(tester);

    expect(
      tester.getRect(
        find.descendant(
          of: n4Card,
          matching: find.textContaining(n4Reply, findRichText: true),
        ),
      ),
      endsIn(tester.getRect(talkIn(n4Card))),
    );
  });

  testWidgets(
    "Given v1 docked beside the chat in a window wide enough for its margin, n4's card clicked in Threads, its talk longer than its card holds, scrolled to its foot, "
    'when its agent replies, '
    "then the reply ends at the card's foot, in sight.",
    (tester) async {
      final backend = n4TalkedBackend();
      await startWithPage(
        tester,
        backend,
        webWith(n4: n4Docked),
        size: wideWindow,
      );
      await openPageIn(tester);
      await openThreads(tester);
      await tester.tap(n4Card);
      await letPageSettle(tester);
      await scrollToFoot(tester, n4Card);

      backend.replyInPageNote(PagesPage.id, 'n4', n4Reply);
      await deliver(tester);
      await settle(tester);

      expect(
        tester.getRect(
          find.descendant(
            of: n4Card,
            matching: find.text(n4Reply, findRichText: true),
          ),
        ),
        endsIn(tester.getRect(talkIn(n4Card))),
      );
    },
  );

  group('Given P8 at v2 in the side panel, with your note on A and the '
      'patch it brought, scrolled to its foot,', () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
      ),
    );

    Future<void> show(WidgetTester tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await scrollToFoot(tester, find.byType(DecisionPane));
    }

    testWidgets('when its agent replies, '
        "then the reply ends at the panel's foot, in sight.", (tester) async {
      await show(tester);

      backend.tellView(DecisionsPage.p8.id, DecisionsPage.p8Thread);
      await deliver(tester);
      await settle(tester);

      expect(
        tester.getRect(
          inThread(find.text(DecisionsPage.p8Reply.text!, findRichText: true)),
        ),
        endsIn(tester.getRect(talkIn(find.byType(DecisionPane)))),
      );
    });

    testWidgets('when you send a note, '
        "then yours ends at the panel's foot, in sight.", (tester) async {
      await show(tester);

      await writeInDecision(tester, yourReply);
      await clickFoot(tester, 'Send');
      await settle(tester);

      expect(
        tester.getRect(
          inThread(find.text(yourReply, findRichText: true)).first,
        ),
        endsIn(tester.getRect(talkIn(find.byType(DecisionPane)))),
      );
    });
  });

  group('Given P8 at v2 in the side panel, with your note on A and the '
      'patch it brought, scrolled up from its foot,', () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
      ),
    );

    Future<void> show(WidgetTester tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await scrollUpFromFoot(tester, find.byType(DecisionPane));
    }

    /// Where the thread's heading stands.
    Rect headingOf(WidgetTester tester) =>
        tester.getRect(inThread(find.text('THREAD')));

    testWidgets('when its agent replies, '
        'then what you read stays where it was.', (tester) async {
      await show(tester);
      final before = headingOf(tester);

      backend.tellView(DecisionsPage.p8.id, DecisionsPage.p8Thread);
      await deliver(tester);
      await settle(tester);

      expect(headingOf(tester), before);
    });

    testWidgets('when you send a note, '
        'then what you read stays where it was.', (tester) async {
      await show(tester);
      final before = headingOf(tester);

      await writeInDecision(tester, yourReply);
      await clickFoot(tester, 'Send');
      await settle(tester);

      expect(headingOf(tester), before);
    });
  });

  testWidgets('Given P8 at v2 expanded, its thread open with your note on A '
      'and the patch it brought, the column holding all of it, '
      'when its agent replies at more length than the column holds, '
      "then the reply ends at the column's foot, in sight.", (tester) async {
    final backend = DecisionsPage.backend(
      views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
    );
    await showDecision(tester, backend, DecisionsPage.p8.id, expanded: true);
    await tester.tap(inPanel(find.widgetWithText(Button, 'Thread · 1')));
    await settle(tester);

    backend.tellView(
      DecisionsPage.p8.id,
      DecisionsPage.p8Patched.copyWith(
        thread: [...DecisionsPage.p8Patched.thread, longP8Reply(p8ReplyEnd)],
      ),
    );
    await deliver(tester);
    await settle(tester);

    expect(
      tester.getRect(inThread(find.text(p8ReplyEnd, findRichText: true))),
      endsIn(
        tester.getRect(
          talkIn(
            find.ancestor(
              of: find.byType(DecisionThread),
              matching: find.byType(FollowsFoot),
            ),
          ),
        ),
      ),
    );
  });
}
