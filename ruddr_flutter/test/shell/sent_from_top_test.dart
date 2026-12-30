import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueTalk;

import '../support/app.dart' show deliver, holdAnswers;
import '../support/code_read.dart' show wheelBy;
import '../support/decision_panel.dart';
import '../support/decision_read.dart';
import '../support/issue_threads.dart' show openLocalDatabase;
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/sent_notes.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show startThreaded;
import 'icon_tips_test.dart' show openContextWhole;
import 'one_card_test.dart' show latestDotShown, latestIn, latestShown;
import 'sent_shows_test.dart' show panelView, sendNote;
import 'sent_shows_threads_test.dart'
    show issueTalkView, postReply, sendInThread, talkedIssue, threadView;
import 'thread_stays_test.dart' show reply;

// What you send takes a thread's view to its foot from its top too, where it
// opened, unless you scrolled it since (A768): then it stays where you read,
// your words under it. Here a decision, an issue and a chat's thread given the
// panel; a view that held all of its thread, or that you scrolled up from its
// foot, in sent_shows_test.dart and sent_shows_threads_test.dart; every way to
// scroll it in follows_foot_test.dart.

/// The decision longer than the side panel holds, its option A in sight from
/// its top.
final _longLamps = lampsView(
  context: 1,
  a: 1,
  b: 4,
  c: 4,
  talk: [lampsReply(2, long: 4)],
);

void main() {
  readsSemantics();

  group('Given a decision longer than the side panel holds, opened at its top,', () {
    late FakeBackend backend;

    setUp(() => backend = lampsBackend(_longLamps));

    Future<void> open(WidgetTester tester) async {
      await showDecision(tester, backend, lamps.id);
      standsAtTop(tester, panelView);
    }

    testWidgets('when you send one paragraph, '
        "then it ends at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendNote(tester, 1);

      expect(noteStands(tester, 1, view: panelView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    testWidgets('when you send twelve paragraphs, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendNote(tester, 12);

      expect(noteStands(tester, 12, view: panelView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    // With none left to go on to, the panel closes once the server takes it.
    testWidgets(
      'when you pick By size and click Answer A, the server yet to take it, '
      'then By size stays where it stood, marked as your answer.',
      (tester) async {
        holdAnswers(backend);
        await open(tester);

        await tester.tap(inPanel(find.text(bySize)));
        await settle(tester);
        final option = optionOf('A. $bySize');
        final stood = tester.getTopLeft(option).dy;
        await clickFoot(tester, 'Answer A');
        await settle(tester);

        expect(
          (
            at: tester.getTopLeft(option).dy,
            marked: inOption('A. $bySize', 'Your answer').evaluate().length,
          ),
          (at: stood, marked: 1),
        );
      },
    );

    testWidgets(
      'when a note you sent from your phone comes in, '
      'then the view stays at its top, To the latest showing at its foot with no dot.',
      (tester) async {
        await open(tester);

        backend.tellView(
          lamps.id,
          _longLamps.copyWith(
            thread: [
              ..._longLamps.thread,
              DecisionEntry(
                id: 'n3',
                kind: DecisionEntryKind.note,
                at: DateTime(2026, 11, 6, 14, 35),
                text: 'By quay, on the phone too?',
                sendId: 'from the phone',
              ),
            ],
          ),
        );
        await deliver(tester);
        await settle(tester);

        final pane = find.byType(DecisionPane);
        expect(
          (
            at: standsAt(tester, panelView).pixels,
            latest: latestShown(tester, pane),
            dot: latestDotShown(tester, pane),
          ),
          (at: 0, latest: 1, dot: 0),
        );
      },
    );

    testWidgets(
      'when you turn the wheel down it and send one paragraph, '
      'then the view stays where you scrolled it, To the latest over your words under it.',
      (tester) async {
        await open(tester);

        await wheelBy(tester, panelView, 160);
        final stood = standsBetween(tester, panelView);
        await sendNote(tester, 1);

        expect(readsOver(tester, find.byType(DecisionPane)), (
          at: stood,
          noteUnder: true,
          latest: true,
        ));
      },
    );

    testWidgets(
      'when you turn the wheel down it and send twelve paragraphs, '
      'then the view stays where you scrolled it, To the latest over your words under it.',
      (tester) async {
        await open(tester);

        await wheelBy(tester, panelView, 160);
        final stood = standsBetween(tester, panelView);
        await sendNote(tester, 12);

        expect(readsOver(tester, find.byType(DecisionPane)), (
          at: stood,
          noteUnder: true,
          latest: true,
        ));
      },
    );
  });

  testWidgets(
    'Given a decision longer than the side panel holds, opened at its top, and its server refusing what you send as the chat is archived, '
    'when you turn the wheel down it and send one paragraph, '
    'then To the latest is gone with it.',
    (tester) async {
      final backend = lampsBackend(_longLamps)
        ..refusals[lamps.id] = 'the chat is archived';
      await showDecision(tester, backend, lamps.id);
      standsAtTop(tester, panelView);

      await wheelBy(tester, panelView, 160);
      standsBetween(tester, panelView);
      await sendNote(tester, 1);

      expect(latestIn(find.byType(DecisionPane)).hitTestable(), findsNothing);
    },
  );

  group("Given harbor's #6150 longer than its view, opened at its top,", () {
    Future<void> open(WidgetTester tester) async {
      await openLocalDatabase(tester, talkedIssue(comments: 8, long: 3));
      standsAtTop(tester, issueTalkView);
    }

    testWidgets('when you send one paragraph to GitHub by Post reply, '
        "then it ends at the view's foot, in sight.", (tester) async {
      await open(tester);

      await postReply(tester, 1);

      expect(noteStands(tester, 1, view: issueTalkView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    testWidgets('when you send twelve paragraphs to GitHub by Post reply, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await postReply(tester, 12);

      expect(noteStands(tester, 12, view: issueTalkView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    testWidgets(
      'when you turn the wheel down it and send one paragraph to GitHub by Post reply, '
      'then the view stays where you scrolled it, To the latest showing at its foot.',
      (tester) async {
        await open(tester);

        await wheelBy(tester, issueTalkView, 160);
        final stood = standsBetween(tester, issueTalkView);
        await postReply(tester, 1);

        expect(
          (
            at: standsAt(tester, issueTalkView).pixels,
            latest: latestShown(tester, find.byType(IssueTalk)),
          ),
          (at: stood, latest: 1),
        );
      },
    );

    testWidgets(
      'when you turn the wheel down it and send twelve paragraphs to GitHub by Post reply, '
      'then the view stays where you scrolled it, To the latest showing at its foot.',
      (tester) async {
        await open(tester);

        await wheelBy(tester, issueTalkView, 160);
        final stood = standsBetween(tester, issueTalkView);
        await postReply(tester, 12);

        expect(
          (
            at: standsAt(tester, issueTalkView).pixels,
            latest: latestShown(tester, find.byType(IssueTalk)),
          ),
          (at: stood, latest: 1),
        );
      },
    );
  });

  group(
    "Given a chat's thread longer than the panel it's given, opened at its top,",
    () {
      Future<void> open(WidgetTester tester) async {
        final backend = Threaded.backend()
          ..writeToThread(Threaded.context.id, [
            for (var number = 1; number <= 20; number++) reply(number, long: 1),
          ]);
        await startThreaded(tester, backend);
        await openContextWhole(tester);
        standsAtTop(tester, threadView);
      }

      testWidgets('when you send one paragraph, '
          "then it ends at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInThread(tester, 1);

        expect(noteStands(tester, 1, view: threadView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send twelve paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInThread(tester, 12);

        expect(noteStands(tester, 12, view: threadView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets(
        'when you turn the wheel down it and send one paragraph, '
        'then the view stays where you scrolled it, To the latest marking your words under it.',
        (tester) async {
          await open(tester);

          await wheelBy(tester, threadView, 160);
          final stood = standsBetween(tester, threadView);
          await sendInThread(tester, 1);

          expect(readsUp(tester, find.byType(ThreadWhole)), (
            at: stood,
            marked: true,
          ));
        },
      );

      testWidgets(
        'when you turn the wheel down it and send twelve paragraphs, '
        'then the view stays where you scrolled it, To the latest marking your words under it.',
        (tester) async {
          await open(tester);

          await wheelBy(tester, threadView, 160);
          final stood = standsBetween(tester, threadView);
          await sendInThread(tester, 12);

          expect(readsUp(tester, find.byType(ThreadWhole)), (
            at: stood,
            marked: true,
          ));
        },
      );
    },
  );
}
