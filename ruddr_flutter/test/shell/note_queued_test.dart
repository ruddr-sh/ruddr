import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/widgets/pending_dim.dart';

import '../support/app.dart';
import '../support/asleep.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_margin_test.dart' show n1Card, n4Card, webWith;
import 'page_notes_test.dart' show drawnAt, noteTheRule, threadWordsIn;
import 'page_pane_test.dart' show sendNote;

// A note says it reached its agent (L96; the owner, 2026-11-12: "I need a
// way to know that a comment was delivered to the agent"): a note, a write
// in a page's thread or a decision's note that went stays dimmed over
// Queued until its agent is given it, as the server marks it, then comes up
// to full as the line folds. A paused agent wakes for it (S462), so its line
// says Queued too; an archived one's says it waits for the agent to be back.

/// Design pages, whose agent draws the page and asks P8, live in t3.
final designPagesLive = PagesPage.chat.copyWith(agentId: 't3');

/// Design pages paused at 14:00, with no terminal.
final designPagesPaused = PagesPage.chat.copyWith(
  agentId: null,
  pausedAt: DateTime(2026, 11, 6, 14),
);

/// Design pages archived since, which your note doesn't bring back.
final designPagesArchived = designPagesPaused.copyWith(
  archivedAt: DateTime(2026, 11, 6, 15),
);

/// Design pages at rest with no process, which starts for your note (S783).
final designPagesAsleep = asleep(PagesPage.chat);

/// The card state's chats with Design pages as [designPages].
List<Chat> chatsWith(Chat designPages) => [
  for (final chat in DecisionsPage.chats)
    chat.id == designPages.id ? designPages : chat,
];

/// The [line] under your words in a thread of the page's pane, where they
/// can wait or be Queued.
Finder queuedInPage(String line) => inPage(
  find.descendant(of: find.byType(WaitingToSend), matching: find.text(line)),
);

void main() {
  readsSemantics();

  group(
    "Given the decisions page going at once, Design pages' agent live in t3 "
    'and taking no notes yet,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.atOnce,
          view: PagesPage.v1Talked,
        );
        backend.chats = chatsWith(designPagesLive);
        backend.notesHeldFor.add(PagesPage.chat.id);
      });

      testWidgets(
        'when a note is written on the rule and sent given the window, '
        'then its words are dimmed over Queued.',
        (tester) async {
          final web = webWith();
          await startWithPage(tester, backend, web);
          await openPageExpanded(tester);
          await noteTheRule(tester, web);

          await sendNote(tester, 'Shorter?');

          expect(drawnAt(tester, threadWordsIn('Shorter?')), PendingDim.dim);
          expect(queuedInPage('Queued'), findsOneWidget);
        },
      );

      testWidgets(
        'when its agent is given the note sent on the rule given the window, '
        'then its words come up to full, Queued folded away.',
        (tester) async {
          final web = webWith();
          await startWithPage(tester, backend, web);
          await openPageExpanded(tester);
          await noteTheRule(tester, web);
          await sendNote(tester, 'Shorter?');
          final before = queuedInPage('Queued').evaluate().length;

          backend.giveNotes(PagesPage.chat.id);
          await letPageSettle(tester);

          expect(before, 1);
          expect(drawnAt(tester, threadWordsIn('Shorter?')), 1);
          expect(queuedInPage('Queued'), findsNothing);
        },
      );

      testWidgets(
        'when its agent is given the note sent on the rule given the window, '
        'then its dim lifts within the motion limit, partway halfway.',
        (tester) async {
          final web = webWith();
          await startWithPage(tester, backend, web);
          await openPageExpanded(tester);
          await noteTheRule(tester, web);
          await sendNote(tester, 'Shorter?');

          backend.giveNotes(PagesPage.chat.id);
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final halfway = drawnAt(tester, threadWordsIn('Shorter?'));
          await tester.pump(motionLimit);

          expect(halfway, inExclusiveRange(PendingDim.dim, 1));
          expect(drawnAt(tester, threadWordsIn('Shorter?')), 1);
        },
      );
    },
  );

  group(
    "Given the decisions page going at once, Design pages' agent paused,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.atOnce,
          view: PagesPage.v1Talked,
        );
        backend.chats = chatsWith(designPagesPaused);
      });

      testWidgets(
        'when a note is written on the rule and sent given the window, '
        'then its words are dimmed over Queued, as it wakes the agent.',
        (tester) async {
          final web = webWith();
          await startWithPage(tester, backend, web);
          await openPageExpanded(tester);
          await noteTheRule(tester, web);

          await sendNote(tester, 'Shorter?');

          expect(drawnAt(tester, threadWordsIn('Shorter?')), PendingDim.dim);
          expect(queuedInPage('Queued'), findsOneWidget);
        },
      );

      testWidgets(
        'when Design pages resumes after the note sent on the rule given the '
        'window, '
        'then its words come up to full, its line folded away.',
        (tester) async {
          final web = webWith();
          await startWithPage(tester, backend, web);
          await openPageExpanded(tester);
          await noteTheRule(tester, web);
          await sendNote(tester, 'Shorter?');
          final before = queuedInPage('Queued').evaluate().length;

          await backend.resume(PagesPage.chat.id);
          await letPageSettle(tester);

          expect(before, 1);
          expect(drawnAt(tester, threadWordsIn('Shorter?')), 1);
          expect(queuedInPage('Queued'), findsNothing);
        },
      );
    },
  );

  group("Given P8 in the side panel, Design pages' agent live in t3 and taking "
      'no notes yet,', () {
    late FakeBackend backend;

    setUp(() {
      backend = DecisionsPage.backend();
      backend.chats = chatsWith(designPagesLive);
      backend.notesHeldFor.add(DecisionsPage.p8.chat);
    });

    testWidgets('when a note is written and sent, '
        'then its words are dimmed over Queued in its thread.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await writeInDecision(tester, 'Which screen is primary?');
      await clickFoot(tester, 'Send');

      expect(
        drawnAt(tester, inThread(find.text('Which screen is primary?'))),
        PendingDim.dim,
      );
      expect(inThread(find.text('Queued')), findsOneWidget);
    });

    testWidgets('when its agent is given a note written and sent, '
        'then its words come up to full, Queued folded away.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await writeInDecision(tester, 'Which screen is primary?');
      await clickFoot(tester, 'Send');
      final before = inThread(find.text('Queued')).evaluate().length;

      backend.giveNotes(DecisionsPage.p8.chat);
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(before, 1);
      expect(
        drawnAt(tester, inThread(find.text('Which screen is primary?'))),
        1,
      );
      expect(inThread(find.text('Queued')), findsNothing);
    });

    testWidgets('when a note is written and sent, '
        'then the foot says it is Queued for Design pages.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await writeInDecision(tester, 'Which screen is primary?');
      await clickFoot(tester, 'Send');
      await tester.pump(motionLimit);

      expect(inFoot(find.text('Queued for Design pages')), findsOneWidget);
      expect(inFoot(find.text('Design pages has your note')), findsNothing);
    });

    testWidgets('when its agent is given a note written and sent, '
        'then the foot says Design pages has your note.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await writeInDecision(tester, 'Which screen is primary?');
      await clickFoot(tester, 'Send');

      backend.giveNotes(DecisionsPage.p8.chat);
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(inFoot(find.text('Design pages has your note')), findsOneWidget);
      expect(inFoot(find.text('Queued for Design pages')), findsNothing);
    });

    testWidgets('when two notes are written and sent one after the other, '
        'then each is dimmed, over one Queued line under the second.', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await writeInDecision(tester, 'Which screen is primary?');
      await clickFoot(tester, 'Send');
      await writeInDecision(tester, 'And the secondary?');
      await clickFoot(tester, 'Send');
      await tester.pump(motionLimit);

      final first = inThread(find.text('Which screen is primary?'));
      final second = inThread(find.text('And the secondary?'));
      final queued = inThread(find.text('Queued'));
      expect(
        [drawnAt(tester, first), drawnAt(tester, second)],
        [PendingDim.dim, PendingDim.dim],
      );
      expect(queued, findsOneWidget);
      expect(
        tester.getTopLeft(queued).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(second).dy),
      );
    });
  });

  testWidgets(
    'Given the decisions page going at once, Design pages at rest with no process and given no notes yet, '
    'when a note is written on the rule and sent given the window, '
    'then its line says Queued, as for any chat at rest, never till it is back.',
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.atOnce,
        view: PagesPage.v1Talked,
      );
      backend.chats = chatsWith(designPagesAsleep);
      backend.notesHeldFor.add(PagesPage.chat.id);
      final web = webWith();
      await startWithPage(tester, backend, web);
      await openPageExpanded(tester);
      await noteTheRule(tester, web);

      await sendNote(tester, 'Shorter?');

      expect(queuedInPage('Queued'), findsOneWidget);
    },
  );

  group("Given P8 in the side panel, Design pages' agent paused,", () {
    late FakeBackend backend;

    setUp(() {
      backend = DecisionsPage.backend();
      backend.chats = chatsWith(designPagesPaused);
    });

    testWidgets('when a note is written and sent, '
        'then the foot says it is Queued for Design pages, whom it wakes.', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await writeInDecision(tester, 'Which screen is primary?');
      await clickFoot(tester, 'Send');
      await tester.pump(motionLimit);

      expect(inFoot(find.text('Queued for Design pages')), findsOneWidget);
    });
  });

  testWidgets(
    'Given P8 in the side panel, Design pages archived, '
    'when a note is written and sent, '
    'then its thread and the foot say it is Queued until Design pages is back.',
    (tester) async {
      final backend = DecisionsPage.backend();
      backend.chats = chatsWith(designPagesArchived);
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await writeInDecision(tester, 'Which screen is primary?');
      await clickFoot(tester, 'Send');
      await tester.pump(motionLimit);

      final waits = find.text('Queued until Design pages is back');
      expect(inThread(waits), findsOneWidget);
      expect(inFoot(waits), findsOneWidget);
    },
  );

  group('Given the decisions page going at once, n4 and your write in it, n5, '
      "sent and not given yet, Design pages' agent live in t3,", () {
    late FakeBackend backend;

    setUp(() {
      backend = PagesPage.backend(
        row: PagesPage.atOnce,
        view: PagesPage.v1Waiting,
      );
      backend
        ..chats = chatsWith(designPagesLive)
        ..agentPages = [PagesPage.atOnce];
    });

    testWidgets('when it shows given the window, n4 whole in the margin, '
        'then n4 and your write in it are each dimmed, over one Queued line '
        'under your write.', (tester) async {
      await startWithPage(tester, backend, webWith());

      await openPageExpanded(tester, shows: const PageNoteShows('n4'));

      final note = threadWordsIn(PagesPage.n4.words!);
      final write = threadWordsIn(PagesPage.n4More.words!);
      final queued = queuedInPage('Queued');
      expect(
        [drawnAt(tester, note), drawnAt(tester, write)],
        [PendingDim.dim, PendingDim.dim],
      );
      expect(queued, findsOneWidget);
      expect(
        tester.getTopLeft(queued).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(write).dy),
      );
    });

    testWidgets('when Threads is clicked docked, '
        "then n4's folded card says it is Queued, and n1's says its reply.", (
      tester,
    ) async {
      await startWithPage(tester, backend, webWith(), size: wideWindow);
      await openPageIn(tester);

      await openThreads(tester);

      expect(
        find.descendant(of: n4Card, matching: find.text('Queued')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: n1Card, matching: find.text('1 reply')),
        findsOneWidget,
      );
    });
  });
}
