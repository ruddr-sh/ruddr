import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show Machine;
import 'package:ruddr_flutter/src/shell/code_layout.dart' show CodeThreadBox;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, CardFoot;
import 'package:ruddr_flutter/src/shell/review_code.dart' show codeFoot;

import '../support/app.dart' show deliver;
import '../support/begun_rows.dart' show bringHere, newNotePlace;
import '../support/cut_off.dart';
import '../support/motion.dart' show settle;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_cards.dart' show gitHubCardOfNote;
import 'review_note_card_test.dart'
    show clickInNewNote, inNewNote, newNoteBox, writeInNewNote;
import 'review_notes_test.dart' show ctrlClick, line42, line44, newNote;

// Add single comment posts on GitHub at once, so it goes by your press alone
// (A517; chat.md, *Your message shows as you send it*: "What posts on GitHub
// never goes by itself"): one that didn't go, or whose answer was lost, is
// back in its box, saying so, and your next press posts it once, however far
// it went before.

/// What Add single comment left: how many comments GitHub was sent, and the
/// new note's box, its words and what stands under it.
({int posted, String box, String? why}) leftOf(
  WidgetTester tester,
  FakeBackend backend,
) => (
  posted: backend.reviewLineComments.length,
  box: tester.widget<EditableText>(newNoteBox).controller.text,
  why: switch (inNewNote(find.textContaining('Not sent · ')).evaluate()) {
    final said when said.isEmpty => null,
    final said => (said.single.widget as Text).data,
  },
);

/// Shows PR #212's review of [backend] on picker.dart, as this device's
/// [sends] start it.
Future<void> openPicker(
  WidgetTester tester,
  FakeBackend backend,
  SendsOnDevice sends,
) async {
  await startWithReview(
    tester,
    backend,
    overrides: cutOffStart(backend, sends: sends),
  );
  await openReviewOnFile(tester, 'picker.dart');
}

/// Writes [words] as a comment in a new note on line 44.
Future<void> writeComment(WidgetTester tester, String words) async {
  await ctrlClick(tester, line44);
  await clickInNewNote(tester, BoxSwitch.commentLabel);
  await writeInNewNote(tester, words);
}

/// Presses Add single comment, and waits out what that moves.
Future<void> addSingle(WidgetTester tester) async {
  await clickInNewNote(tester, 'Add single comment');
  await settle(tester);
}

/// How far the new note's box, in its row of the code, reaches past the pill's
/// room at the view's foot, in whole pixels: none with its foot at that edge.
int pastTheEdge(WidgetTester tester) {
  final row = find.ancestor(of: newNote, matching: find.byType(CodeThreadBox));
  final edge = tester.getRect(reviewCodeView).bottom - codeFoot;
  return (tester.getRect(row).bottom - edge).round();
}

/// Scrolls the code until the new note's box has its foot at the edge of the
/// pill's room.
Future<void> putFootAtTheEdge(WidgetTester tester) async {
  final scroll = codeScrollOf(tester);
  scroll.jumpTo(scroll.pixels + pastTheEdge(tester));
  await settle(tester);
}

/// PR #212's review, on a PC called Studio-PC.
FakeBackend _review() =>
    PullReview.backend()
      ..machine = const Machine(host: 'Studio-PC', name: 'Studio-PC');

void main() {
  readsSemantics();

  group(
    "Given PR #212's review open on picker.dart, no note on its line 44, and the server out of reach,",
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = _review();
        sends = SendsOnDevice();
      });

      testWidgets(
        'when "Keep it once." is added on line 44 as a single comment and the server is back, '
        "then nothing goes to GitHub: its words are in its box, which says that the PC can't be reached.",
        (tester) async {
          await openPicker(tester, backend, sends);
          cutOff(backend);
          await deliver(tester);
          await writeComment(tester, 'Keep it once.');
          await addSingle(tester);

          reachAgain(backend);
          await deliver(tester);
          await settle(tester);

          expect(leftOf(tester, backend), (
            posted: 0,
            box: 'Keep it once.',
            why: "Not sent · Studio-PC can't be reached",
          ));
        },
      );

      testWidgets(
        'when "Keep it once." is added on line 44 as a single comment, the server is back and it is added again, '
        'then GitHub gets it once.',
        (tester) async {
          await openPicker(tester, backend, sends);
          cutOff(backend);
          await deliver(tester);
          await writeComment(tester, 'Keep it once.');
          await addSingle(tester);
          reachAgain(backend);
          await deliver(tester);

          await addSingle(tester);

          expect(
            [
              for (final (_, _, _, words, :now) in backend.reviewLineComments)
                (words, now),
            ],
            [('Keep it once.', true)],
          );
        },
      );

      testWidgets(
        'when "Keep it once." is added on line 44 as a single comment, and Ruddr closed and started again with the server there, '
        'then nothing goes to GitHub, and its words are in its box.',
        (tester) async {
          await openPicker(tester, backend, sends);
          cutOff(backend);
          await deliver(tester);
          await writeComment(tester, 'Keep it once.');
          await addSingle(tester);
          await tester.pump(draftPause);
          await closeWindow(tester);
          reachAgain(backend);

          await openPicker(tester, backend, sends);
          await settle(tester);

          final left = leftOf(tester, backend);
          expect(
            (posted: left.posted, box: left.box),
            (posted: 0, box: 'Keep it once.'),
          );
        },
      );
    },
  );

  testWidgets(
    'Given "Keep it once." written as a comment on line 44, its draft\'s save hanging as the connection dropped, '
    'when Add single comment is pressed and the connection is back a moment later, '
    "then nothing goes to GitHub: its words are in its box, which says that the PC can't be reached.",
    (tester) async {
      final backend = _review();
      await openPicker(tester, backend, SendsOnDevice());
      backend.boxDrafts.setsWait.addAll([
        Completer<void>().future,
        Completer<void>().future,
      ]);
      await writeComment(tester, 'Keep it once.');
      await tester.pump(draftPause);
      dropsBriefly(backend);

      await addSingle(tester);
      hearsAtItsFirstTry(backend);
      await deliver(tester);
      await settle(tester);

      expect(leftOf(tester, backend), (
        posted: 0,
        box: 'Keep it once.',
        why: "Not sent · Studio-PC can't be reached",
      ));
    },
  );

  testWidgets(
    'Given "Keep it once." written as a comment on line 44, its draft\'s save hanging as the connection dropped, '
    'when Add single comment is pressed, and a stream opened since hears the server before the one that dropped, '
    "then nothing goes to GitHub: its words are in its box, which says that the PC can't be reached.",
    (tester) async {
      final backend = _review();
      await openPicker(tester, backend, SendsOnDevice());
      backend.boxDrafts.setsWait.addAll([
        Completer<void>().future,
        Completer<void>().future,
      ]);
      await writeComment(tester, 'Keep it once.');
      await tester.pump(draftPause);
      dropsBriefly(backend);

      await addSingle(tester);
      backend.reach.answered(Object());
      await deliver(tester);
      hearsAtItsFirstTry(backend);
      await deliver(tester);
      await settle(tester);

      expect(leftOf(tester, backend), (
        posted: 0,
        box: 'Keep it once.',
        why: "Not sent · Studio-PC can't be reached",
      ));
    },
  );

  group(
    'Given "Keep it once." added on line 44 as a single comment, which GitHub took, its answer lost on the way,',
    () {
      late FakeBackend backend;

      setUp(() => backend = _review());

      Future<void> addAndLose(WidgetTester tester) async {
        await openPicker(tester, backend, SendsOnDevice());
        await writeComment(tester, 'Keep it once.');
        backend.answersLost.add(Future.value());
        await addSingle(tester);
      }

      testWidgets(
        'when a minute passes, '
        'then it went once, and its box holds its words, saying that it may have been posted.',
        (tester) async {
          await addAndLose(tester);

          await tester.pump(const Duration(minutes: 1));
          await settle(tester);

          expect(leftOf(tester, backend), (
            posted: 1,
            box: 'Keep it once.',
            why:
                "Not sent · Studio-PC didn't answer, so it may have posted it.",
          ));
        },
      );

      testWidgets(
        "when the comment's own thread opens over its box, "
        "then the box stands whole in the code's view, saying why, its line above it.",
        (tester) async {
          await addAndLose(tester);

          await tester.pump(const Duration(seconds: 1));

          final view = tester.getRect(reviewCodeView);
          final box = tester.getRect(newNote);
          final line = tester.getRect(codeLine(line44));
          expect(
            (
              threads: gitHubCardOfNote('n1').evaluate().length,
              boxInside: view.top <= box.top && box.bottom <= view.bottom,
              lineAbove: view.top <= line.top && line.bottom <= box.top,
            ),
            (threads: 1, boxInside: true, lineAbove: true),
          );
        },
      );

      testWidgets('when Add single comment is pressed again, '
          'then GitHub still has the one, and the box is gone.', (
        tester,
      ) async {
        await addAndLose(tester);

        await addSingle(tester);

        expect(
          (
            posted: backend.reviewLineComments.length,
            boxes: newNoteBox.evaluate().length,
          ),
          (posted: 1, boxes: 0),
        );
      });
    },
  );

  testWidgets(
    'Given "Keep it once." on line 42, refused as a single comment, and "Read it once." written as one on line 44, its box\'s foot at the edge of the pill\'s room, '
    'when Add single comment is pressed on line 44 and refused for the same reason, '
    'then its box says why, its foot at that edge still.',
    (tester) async {
      final backend = _review()
        ..pageRefusals[ReviewPage.id] = 'The review takes no comment now';
      await openPicker(tester, backend, SendsOnDevice());
      await ctrlClick(tester, line42);
      await clickInNewNote(tester, BoxSwitch.commentLabel);
      await writeInNewNote(tester, 'Keep it once.');
      await addSingle(tester);
      await writeComment(tester, 'Read it once.');
      await settle(tester);
      await putFootAtTheEdge(tester);
      final before = pastTheEdge(tester);

      await addSingle(tester);

      expect(
        (
          why: leftOf(tester, backend).why,
          before: before,
          after: pastTheEdge(tester),
        ),
        (
          why: 'Not sent · The review takes no comment now',
          before: 0,
          after: 0,
        ),
      );
    },
  );

  testWidgets(
    'Given "Keep it once." added on line 44 as a single comment, which GitHub took, its answer lost on the way, and Ruddr closed two seconds later, '
    'when Ruddr starts again and Add single comment is pressed, '
    'then GitHub still has the one, and the server holds nothing in its box.',
    (tester) async {
      final backend = _review();
      final sends = SendsOnDevice();
      await openPicker(tester, backend, sends);
      await writeComment(tester, 'Keep it once.');
      final box = newNotePlace(tester);
      backend.answersLost.add(Future.value());
      await addSingle(tester);
      await tester.pump(const Duration(seconds: 2));
      await closeWindow(tester);

      await openPicker(tester, backend, sends);
      await settle(tester);
      await tester.ensureVisible(inNewNote(find.text('Add single comment')));
      await settle(tester);
      await addSingle(tester);

      expect(
        (
          posted: backend.reviewLineComments.length,
          held: backend.boxDrafts.heldAt(box)?.text,
        ),
        (posted: 1, held: null),
      );
    },
  );

  testWidgets(
    'Given "Keep it once." added on line 44 as a single comment, still on its way to GitHub as Ruddr closed, and Ruddr started again and closed two seconds later, '
    'when it starts once more, Add review comment, which the card says while the server\'s draft stands, is pressed, and GitHub answers, '
    'then GitHub has the one comment, and the server holds nothing in its box.',
    (tester) async {
      final backend = _review();
      final sends = SendsOnDevice();
      final gitHub = Completer<void>();
      backend.singleCommentAnsweredAfter = gitHub.future;
      await openPicker(tester, backend, sends);
      await writeComment(tester, 'Keep it once.');
      final box = newNotePlace(tester);
      await tester.pump(draftPause);
      await addSingle(tester);
      await tester.pump(const Duration(seconds: 2));
      await closeWindow(tester);
      await openPicker(tester, backend, sends);
      await settle(tester);
      await tester.pump(const Duration(seconds: 2));
      await closeWindow(tester);

      await openPicker(tester, backend, sends);
      await settle(tester);
      await tester.ensureVisible(inNewNote(find.text(CardFoot.addLabel)));
      await settle(tester);
      await clickInNewNote(tester, CardFoot.addLabel);
      gitHub.complete();
      await deliver(tester);
      await settle(tester);

      expect(
        (
          sent: backend.reviewLineComments.length,
          held: backend.boxDrafts.heldAt(box)?.text,
        ),
        (sent: 1, held: null),
      );
    },
  );

  testWidgets(
    'Given "Keep it once." added on line 44 as a single comment, still on its way to the server as Ruddr closed, '
    'when it starts again with the server there, '
    "then it doesn't go: the new note's card is open on its words, saying that they weren't posted.",
    (tester) async {
      final backend = _review();
      final sends = SendsOnDevice();
      await openPicker(tester, backend, sends);
      backend.sendsWait.add(Completer<void>().future);
      await writeComment(tester, 'Keep it once.');
      await addSingle(tester);
      await tester.pump(const Duration(seconds: 2));
      await closeWindow(tester);

      await openPicker(tester, backend, sends);
      await settle(tester);

      expect(leftOf(tester, backend), (
        posted: 0,
        box: 'Keep it once.',
        why: "Not sent · It wasn't posted before Ruddr closed.",
      ));
    },
  );

  group(
    'Given "Keep it once." added on line 44 as a single comment, drafted by the server and still on its way to GitHub as Ruddr closed,',
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = _review();
        sends = SendsOnDevice();
      });

      // [gitHub] is made in the test's body: one made in setUp completes
      // outside the test's own time.
      Future<void> closeOnIt(
        WidgetTester tester,
        Completer<void> gitHub,
      ) async {
        backend.singleCommentAnsweredAfter = gitHub.future;
        await openPicker(tester, backend, sends);
        await writeComment(tester, 'Keep it once.');
        await addSingle(tester);
        await tester.pump(const Duration(seconds: 2));
        await closeWindow(tester);
      }

      testWidgets(
        'when Ruddr starts again, '
        "then the new note's card is open on its words, saying that GitHub may have taken them.",
        (tester) async {
          final gitHub = Completer<void>();
          await closeOnIt(tester, gitHub);

          await openPicker(tester, backend, sends);
          await settle(tester);

          expect(leftOf(tester, backend), (
            posted: 1,
            box: 'Keep it once.',
            why:
                "Not sent · Ruddr closed before GitHub answered. Check GitHub before you send it again.",
          ));
        },
      );

      testWidgets(
        'when Ruddr starts again, Add review comment, which the card says while that draft stands, is pressed, and GitHub answers, '
        'then GitHub has the one comment, nothing more is drafted, and the box is gone.',
        (tester) async {
          final gitHub = Completer<void>();
          await closeOnIt(tester, gitHub);
          await openPicker(tester, backend, sends);
          await settle(tester);

          await tester.ensureVisible(inNewNote(find.text(CardFoot.addLabel)));
          await settle(tester);
          await clickInNewNote(tester, CardFoot.addLabel);
          gitHub.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              sent: backend.reviewLineComments.length,
              boxes: newNoteBox.evaluate().length,
            ),
            (sent: 1, boxes: 0),
          );
        },
      );

      testWidgets(
        'when Ruddr starts again and GitHub answers two seconds later that it took it, '
        "then the new note's box is empty, saying nothing.",
        (tester) async {
          final gitHub = Completer<void>();
          await closeOnIt(tester, gitHub);
          await openPicker(tester, backend, sends);
          await settle(tester);

          await tester.pump(const Duration(seconds: 2));
          gitHub.complete();
          await deliver(tester);
          await settle(tester);

          expect(leftOf(tester, backend), (posted: 1, box: '', why: null));
        },
      );

      testWidgets(
        'when Ruddr starts again, "Keep it once, please." is written in its place and GitHub answers that it took it, '
        'then the box keeps what you wrote, saying nothing of what went before.',
        (tester) async {
          final gitHub = Completer<void>();
          await closeOnIt(tester, gitHub);
          await openPicker(tester, backend, sends);
          await settle(tester);

          await writeInNewNote(tester, 'Keep it once, please.');
          await tester.pump(const Duration(seconds: 2));
          gitHub.complete();
          await deliver(tester);
          await settle(tester);

          expect(leftOf(tester, backend), (
            posted: 1,
            box: 'Keep it once, please.',
            why: null,
          ));
        },
      );

      testWidgets(
        'when Ruddr starts again, its words are taken to line 42 and GitHub answers that it took it, '
        "then line 42's box keeps them, saying nothing of what went before.",
        (tester) async {
          final gitHub = Completer<void>();
          await closeOnIt(tester, gitHub);
          await openPicker(tester, backend, sends);
          await settle(tester);

          await ctrlClick(tester, line42);
          await bringHere(tester, newNote);
          await tester.pump(const Duration(seconds: 2));
          gitHub.complete();
          await deliver(tester);
          await settle(tester);

          expect(leftOf(tester, backend), (
            posted: 1,
            box: 'Keep it once.',
            why: null,
          ));
        },
      );
    },
  );

  testWidgets(
    'Given "Keep it once." added on line 44 as a single comment, which the server posted, its answer lost, and Ruddr closed on it, '
    'when it starts again with the server there, '
    "then the new note's box is empty, and GitHub has the one comment.",
    (tester) async {
      final backend = _review();
      final sends = SendsOnDevice();
      await openPicker(tester, backend, sends);
      backend.answersHeld.add(Completer<void>().future);
      await writeComment(tester, 'Keep it once.');
      await addSingle(tester);
      await tester.pump(const Duration(seconds: 2));
      final kept = sends.holds != null;
      await closeWindow(tester);

      await openPicker(tester, backend, sends);
      await settle(tester);
      await ctrlClick(tester, line44);

      expect(
        (kept: kept, left: leftOf(tester, backend), held: sends.holds),
        (kept: true, left: (posted: 1, box: '', why: null), held: null),
      );
    },
  );
}
