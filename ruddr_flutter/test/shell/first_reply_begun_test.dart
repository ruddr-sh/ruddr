import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_doors.dart' show ChatDoor;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;

import '../support/app.dart';
import '../support/begun.dart' show heldIn;
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/first_reply.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart' show doorTo, goThrough;
import '../support/system.dart' show setReducedMotion;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'chat_head_rows_test.dart' show resizeWindow, twoRows;
import 'not_sent_in_every_box_test.dart' show replyFields;

// A chat's first thread, begun on your phone, is behind the chat's Threads on
// your PC, though the chat has no thread yet (A632; navigation.md, *One door
// per kind*; chat.md, *Your draft follows you*).

/// What the chat's door to Threads counts; null for no door.
int? threadsDoor(WidgetTester tester) =>
    tester.widgetList<ChatDoor>(doorTo(PanelKind.threads)).firstOrNull?.waiting;

/// Starts your PC on [backend], with Design pages open.
Future<void> openOnPc(WidgetTester tester, FakeBackend backend) async {
  await startThreaded(tester, backend);
  await settle(tester);
}

/// Clicks Reply in thread on Design pages' message that asks for the threads
/// page, whose card opens with you in its box.
Future<void> openReply(WidgetTester tester) async {
  final message = Threaded.askThreads.text;
  await restOn(tester, find.text(message, findRichText: true));
  await tapThenSettle(tester, replyInThreadOn(message));
}

/// Lets what your phone wrote reach your PC, and what that moves end.
Future<void> hear(WidgetTester tester) async {
  await deliver(tester);
  await settle(tester);
}

void main() {
  late FakeBackend backend;

  setUp(() => backend = withNoThread());

  group('Given Design pages open on your PC, with no thread yet,', () {
    testWidgets('when your phone begins a reply on one of its messages, '
        'then its head has Threads, counting nothing.', (tester) async {
      await openOnPc(tester, backend);

      replyBegunElsewhere(
        backend,
        Threaded.chat.id,
        Threaded.askThreads,
        'Which level first?',
      );
      await hear(tester);

      expect(threadsDoor(tester), 0);
    });

    testWidgets(
      'when your phone begins a reply on one of its messages and empties it, '
      'then its head has no Threads.',
      (tester) async {
        await openOnPc(tester, backend);
        final seen = <int?>[];

        replyBegunElsewhere(
          backend,
          Threaded.chat.id,
          Threaded.askThreads,
          'Which level first?',
        );
        await hear(tester);
        seen.add(threadsDoor(tester));
        replyBegunElsewhere(backend, Threaded.chat.id, Threaded.askThreads, '');
        await hear(tester);
        seen.add(threadsDoor(tester));

        expect(seen, [0, null]);
      },
    );

    testWidgets('when your phone begins a thread from nothing in it, '
        'then its head has Threads, counting nothing.', (tester) async {
      await openOnPc(tester, backend);

      threadBegunElsewhere(
        backend,
        Threaded.chat.id,
        'What waits for round 5?',
      );
      await hear(tester);

      expect(threadsDoor(tester), 0);
    });

    testWidgets('when your phone begins a thread in Search, '
        'then its head has no Threads.', (tester) async {
      await openOnPc(tester, backend);

      threadBegunElsewhere(
        backend,
        ChatState.search.id,
        'What waits for round 5?',
      );
      await hear(tester);

      expect(threadsDoor(tester), isNull);
    });
  });

  group(
    'Given a reply "Which level first?" begun on your phone on a message of Design pages, which has no thread yet,',
    () {
      setUp(
        () => replyBegunElsewhere(
          backend,
          Threaded.chat.id,
          Threaded.askThreads,
          'Which level first?',
        ),
      );

      testWidgets('when Threads is clicked on your PC, '
          'then your words stand in a card under that message.', (
        tester,
      ) async {
        await openOnPc(tester, backend);

        await goThrough(tester, PanelKind.threads);
        await settle(tester);

        expect(
          (
            message: find
                .descendant(
                  of: replyCard,
                  matching: find.text(
                    Threaded.askThreads.text,
                    findRichText: true,
                  ),
                )
                .evaluate()
                .length,
            words: heldIn(tester, replyFields.last),
          ),
          (message: 1, words: 'Which level first?'),
        );
      });

      testWidgets(
        'when you send it from your PC, and the server takes a second to answer, '
        'then Threads stands in the head at every frame.',
        (tester) async {
          final answer = Completer<void>();
          backend.threadsAfter = answer.future;
          await openOnPc(tester, backend);
          await goThrough(tester, PanelKind.threads);
          await settle(tester);

          await tester.tap(replyFields.last);
          await ctrlEnter(tester);
          final waiting = await eachFrame(
            tester,
            const Duration(seconds: 1),
            () => threadsDoor(tester),
          );
          answer.complete();
          final answered = await eachFrame(
            tester,
            motionLimit,
            () => threadsDoor(tester),
          );

          expect([...waiting, ...answered], everyElement(0));
        },
      );
    },
  );

  group(
    'Given a reply on a message of Design pages open on your PC, which has no thread yet,',
    () {
      testWidgets('when you type "Which level first?" in it, '
          'then no door comes into the head.', (tester) async {
        await openOnPc(tester, backend);
        await openReply(tester);

        await tester.enterText(replyFields.last, 'Which level first?');
        final seen = await eachFrame(
          tester,
          draftPause + motionLimit,
          () => threadsDoor(tester),
        );

        expect(seen, everyElement(isNull));
      });

      testWidgets(
        'when you type "Which level first?" in it and close its panel, '
        'then the head has Threads.',
        (tester) async {
          await openOnPc(tester, backend);
          await openReply(tester);

          await tester.enterText(replyFields.last, 'Which level first?');
          await tester.pump(draftPause);
          await tapThenSettle(tester, iconNamed('Close the panel'));

          expect(
            (door: threadsDoor(tester), cards: replyCard.evaluate().length),
            (door: 0, cards: 0),
          );
        },
      );

      testWidgets(
        'when you type "Which level first?" in it, click in the chat\'s own box and go on in the reply, '
        'then the head has Threads at every frame from there.',
        (tester) async {
          await openOnPc(tester, backend);
          await openReply(tester);
          await tester.enterText(replyFields.last, 'Which level first?');
          await tester.pump(draftPause);

          await tapThenSettle(tester, composerField);
          await tester.tap(replyFields.last);
          await tester.pump();
          await tester.enterText(replyFields.last, 'Which level comes first?');
          final seen = await eachFrame(
            tester,
            draftPause + motionLimit,
            () => threadsDoor(tester),
          );

          expect(seen, everyElement(0));
        },
      );
    },
  );

  group(
    'Given Design pages open on your PC with no thread yet, and its Decisions,',
    () {
      setUp(() => backend.decisions = [DecisionsPage.p8]);

      testWidgets(
        'when your phone begins a reply on one of its messages, '
        'then Threads opens in its place as Decisions glides aside, within the motion limit.',
        (tester) async {
          await openOnPc(tester, backend);
          final decisions = tester.getRect(doorTo(PanelKind.decisions)).left;

          replyBegunElsewhere(
            backend,
            Threaded.chat.id,
            Threaded.askThreads,
            'Which level first?',
          );
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = (
            fades: opacityOf(tester, doorTo(PanelKind.threads)),
            aside: decisions - tester.getRect(doorTo(PanelKind.decisions)).left,
          );
          final took = await settle(tester);
          final aside =
              decisions - tester.getRect(doorTo(PanelKind.decisions)).left;

          expect(
            (
              fadesIn: midway.fades > 0 && midway.fades < 1,
              glides: midway.aside > 0 && midway.aside < aside,
              inTime: midMotion + took <= motionLimit,
            ),
            (fadesIn: true, glides: true, inTime: true),
          );
        },
      );

      testWidgets(
        'when your phone begins a reply on one of its messages and empties it, '
        'then Threads folds away in its place, and Decisions glides back to where it stood.',
        (tester) async {
          await openOnPc(tester, backend);
          final decisions = tester.getRect(doorTo(PanelKind.decisions)).left;
          replyBegunElsewhere(
            backend,
            Threaded.chat.id,
            Threaded.askThreads,
            'Which level first?',
          );
          await hear(tester);

          replyBegunElsewhere(
            backend,
            Threaded.chat.id,
            Threaded.askThreads,
            '',
          );
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = opacityOf(tester, doorTo(PanelKind.threads));
          await settle(tester);

          expect(
            (
              fadesOut: midway > 0 && midway < 1,
              threads: threadsDoor(tester),
              decisions: tester.getRect(doorTo(PanelKind.decisions)).left,
            ),
            (fadesOut: true, threads: null, decisions: decisions),
          );
        },
      );

      testWidgets(
        'when your phone begins a reply on one of its messages under reduced motion, '
        'then one frame shows Threads whole.',
        (tester) async {
          setReducedMotion(tester);
          await openOnPc(tester, backend);

          replyBegunElsewhere(
            backend,
            Threaded.chat.id,
            Threaded.askThreads,
            'Which level first?',
          );
          await deliver(tester);

          expect(
            (
              shown: opacityOf(tester, doorTo(PanelKind.threads)),
              moves: tester.hasRunningAnimations,
            ),
            (shown: 1.0, moves: false),
          );
        },
      );
    },
  );

  group(
    'Given Conflict resolution of the threads page open on your PC in a window 700 wide, with no thread nor any other door yet,',
    () {
      setUp(
        () => backend = withNoThread(
          name: 'Conflict resolution of the threads page',
        ),
      );

      testWidgets(
        'when your phone begins a reply on one of its messages, '
        'then its head takes two rows, and Threads opens in the second one, within the motion limit.',
        (tester) async {
          await openOnPc(tester, backend);
          resizeWindow(tester, 700);
          await settle(tester);
          final oneLine = !twoRows();

          replyBegunElsewhere(
            backend,
            Threaded.chat.id,
            Threaded.askThreads,
            'Which level first?',
          );
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = (
            two: twoRows(),
            shown: opacityOf(tester, doorTo(PanelKind.threads)),
          );
          final took = await settle(tester);

          expect(
            (
              oneLine: oneLine,
              two: midway.two,
              fadesIn: midway.shown > 0 && midway.shown < 1,
              inTime: midMotion + took <= motionLimit,
              shown: opacityOf(tester, doorTo(PanelKind.threads)),
            ),
            (oneLine: true, two: true, fadesIn: true, inTime: true, shown: 1.0),
          );
        },
      );

      testWidgets(
        'when your phone begins a reply on one of its messages and empties it, '
        'then its head takes one line, and Threads folds away on it.',
        (tester) async {
          await openOnPc(tester, backend);
          resizeWindow(tester, 700);
          replyBegunElsewhere(
            backend,
            Threaded.chat.id,
            Threaded.askThreads,
            'Which level first?',
          );
          await hear(tester);

          replyBegunElsewhere(
            backend,
            Threaded.chat.id,
            Threaded.askThreads,
            '',
          );
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = (
            two: twoRows(),
            shown: opacityOf(tester, doorTo(PanelKind.threads)),
          );
          await settle(tester);

          expect(
            (
              two: midway.two,
              fadesOut: midway.shown > 0 && midway.shown < 1,
              threads: threadsDoor(tester),
            ),
            (two: false, fadesOut: true, threads: null),
          );
        },
      );
    },
  );
}
