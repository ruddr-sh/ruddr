import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadsFind;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../shell/thread_queue_back_test.dart' show queuedIn;
import '../shell/thread_queue_stays_test.dart'
    show queuedInPause, replyTaken, saidIn;
import '../support/app.dart';
import '../support/motion.dart';
import '../support/pages.dart' show goThrough;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// A reply that waits in a thread for its agent stands there however the thread
// opens, on the phone too (A739).

/// Goes through Design pages' door to its Threads, whose A context with no
/// window shows open.
Future<void> openThreads(WidgetTester tester) async {
  await goThrough(tester, PanelKind.threads);
  await settle(tester);
}

/// Taps Queued under your reply in A context with no window, which takes it
/// back.
Future<void> tapQueued(WidgetTester tester) async {
  // Its first word, clear of Interrupt and send.
  await tester.tapAt(
    tester.getTopLeft(queuedIn(cardOf(Threaded.context))) + const Offset(12, 6),
  );
  await deliver(tester);
  await settle(tester);
}

/// What A context with no window's box holds, and how many replies wait in it.
({String box, int waits}) contextHolds(WidgetTester tester) => (
  box: textIn(tester, contextBoxField),
  waits: queuedIn(cardOf(Threaded.context)).evaluate().length,
);

void main() {
  group(
    'Given your reply And the sheet on the phone? queued in A context with no window before Ruddr starts on the phone, on Design pages,',
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = Threaded.backend()
              ..writeToThread(Threaded.context.id, [queuedReply]),
      );

      testWidgets('when its Threads open, '
          "then the thread's card holds your reply once, queued.", (
        tester,
      ) async {
        await startThreadedPhone(tester, backend);

        await openThreads(tester);

        expect(
          saidIn(cardOf(Threaded.context), 'And the sheet on the phone?'),
          (says: 1, waits: 1),
        );
      });

      testWidgets(
        'when its Threads open and its Queued line is tapped on Queued, '
        "then the thread's box holds your reply, and nothing waits there.",
        (tester) async {
          await startThreadedPhone(tester, backend);

          await openThreads(tester);
          await tapQueued(tester);

          expect(contextHolds(tester), (
            box: 'And the sheet on the phone?',
            waits: 0,
          ));
        },
      );

      testWidgets('when its Threads open and Find looks for sheet on, '
          'then it finds the thread alone.', (tester) async {
        await startThreadedPhone(tester, backend);

        await openThreads(tester);
        await tester.enterText(
          find.descendant(
            of: find.byType(ThreadsFind),
            matching: find.byType(EditableText),
          ),
          'sheet on',
        );
        await settle(tester);

        expect(
          (
            found: cardOf(Threaded.context).evaluate().length,
            other: cardOf(Threaded.pause).evaluate().length,
          ),
          (found: 1, other: 0),
        );
      });
    },
  );

  group(
    'Given Design pages open on the phone, your reply And the sheet on the phone? queued in A context with no window from your PC, '
    'and Sync v2 opened since,',
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend());

      /// Starts on Design pages, where the reply comes, and goes to Sync v2.
      Future<void> leave(WidgetTester tester) async {
        await startThreadedPhone(tester, backend);
        backend.writeToThread(Threaded.context.id, [queuedReply]);
        await deliver(tester);
        await showChat(tester, Threaded.syncV2Id);
      }

      testWidgets('when you come back and its Threads open, '
          "then the thread's card holds your reply once, queued.", (
        tester,
      ) async {
        await leave(tester);

        await showChat(tester, Threaded.chat.id);
        await settle(tester);
        await openThreads(tester);

        expect(
          saidIn(cardOf(Threaded.context), 'And the sheet on the phone?'),
          (says: 1, waits: 1),
        );
      });

      testWidgets(
        'when you come back, its Threads open and its Queued line is tapped on Queued, '
        "then the thread's box holds your reply, and nothing waits there.",
        (tester) async {
          await leave(tester);

          await showChat(tester, Threaded.chat.id);
          await settle(tester);
          await openThreads(tester);
          await tapQueued(tester);

          expect(contextHolds(tester), (
            box: 'And the sheet on the phone?',
            waits: 0,
          ));
        },
      );

      testWidgets(
        'when its agent takes it before you come back and its Threads open, '
        "then the thread's card holds it once, and nothing waits there.",
        (tester) async {
          await leave(tester);

          backend.writeToThread(
            Threaded.context.id,
            [replyTaken],
            gone: [queuedReply.id],
          );
          await deliver(tester);
          await showChat(tester, Threaded.chat.id);
          await settle(tester);
          await openThreads(tester);

          expect(
            saidIn(cardOf(Threaded.context), 'And the sheet on the phone?'),
            (says: 1, waits: 0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given your replies And the sheet on the phone? and Keep it there. queued in two threads of Design pages before Ruddr starts on the phone, '
    "when its Threads open, and each thread's card, "
    'then each holds its own, queued.',
    (tester) async {
      final backend = Threaded.backend()
        ..writeToThread(Threaded.context.id, [queuedReply])
        ..writeToThread(Threaded.pause.id, [queuedInPause]);
      await startThreadedPhone(tester, backend);

      await openThreads(tester);
      final context = saidIn(
        cardOf(Threaded.context),
        'And the sheet on the phone?',
      );
      await tester.ensureVisible(headOfCard(Threaded.pause));
      await tester.tap(headOfCard(Threaded.pause));
      await settle(tester);

      expect(
        (
          context: context,
          pause: saidIn(cardOf(Threaded.pause), 'Keep it there.'),
        ),
        (context: (says: 1, waits: 1), pause: (says: 1, waits: 1)),
      );
    },
  );
}
