import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/post_issue.dart' show noAnswerToPost;
import 'package:ruddr_flutter/src/shell/sends_go_on.dart' show postUnconfirmed;

import '../support/app.dart' show deliver;
import '../support/cut_off.dart';
import '../support/fixtures.dart' show NotesState;
import '../support/issue_posted.dart';
import '../support/motion.dart' show settle;
import '../support/semantics.dart';
import 'notes_test.dart' show noteCard;
import 'post_issue_test.dart'
    show kestrelOnGitHub, kestrelsNotes, openNotes, postSheet;

// An issue you post from a note is known by the id this device keeps of it
// from your Post until GitHub answers (A640), so that Ruddr closed in the
// middle of it makes no second one: its note's Post as an issue holds what you
// posted, and says so, and nothing goes again by itself.

const title = 'Show the emulator';
const text = 'Its own screen stream.';

void main() {
  readsSemantics();

  late FakeBackend backend;
  late SendsOnDevice sends;

  setUp(() {
    backend = kestrelsNotes(kestrelOnGitHub);
    sends = SendsOnDevice();
  });

  final first = noteCard(NotesState.emulator.title);

  /// Starts Ruddr with what this device kept, on kestrel's Notes.
  Future<void> starts(WidgetTester tester) async {
    await openNotes(
      tester,
      backend,
      overrides: cutOffStart(backend, sends: sends),
    );
    await settle(tester);
  }

  group(
    'Given your first note posted as the issue Show the emulator, GitHub yet to answer, and Ruddr closed right after,',
    () {
      late Completer<void> answer;

      Future<void> given(WidgetTester tester) async {
        answer = Completer<void>();
        backend.issuePostHeld = answer.future;
        await starts(tester);
        await opensPost(tester, first);
        await postsAs(tester, title: title, text: text);
        await closeWindow(tester);
      }

      testWidgets(
        "when Ruddr starts again, and the note's Post as an issue is opened, "
        'then it holds what you posted, saying that GitHub may have taken it, and nothing went again.',
        (tester) async {
          await given(tester);

          await starts(tester);
          await opensPost(tester, first);

          expect(
            (
              holds: sheetHolds(tester, says: postUnconfirmed),
              asked: backend.noteSendIds.length,
            ),
            (holds: (title: title, text: text, says: true), asked: 1),
          );
        },
      );

      testWidgets(
        'when Ruddr starts again, Post is pressed in it, and GitHub answers, '
        'then one issue is made, under one id, and the sheet closes.',
        (tester) async {
          await given(tester);

          await starts(tester);
          await opensPost(tester, first);
          await postsAgain(tester);
          answer.complete();
          await deliver(tester);
          await settle(tester);

          final (:made, :ids) = issuesMade(backend);
          expect(made, [title]);
          expect(
            (ids: ids, open: postSheet.evaluate().length),
            (ids: 1, open: 0),
          );
        },
      );

      testWidgets(
        'when Ruddr starts again, and Post is pressed with another Title, '
        'then it goes as another issue, under an id of its own.',
        (tester) async {
          await given(tester);

          await starts(tester);
          await opensPost(tester, first);
          await postsAs(tester, title: 'Show the simulator', text: text);
          await deliver(tester);

          final (:made, :ids) = issuesMade(backend);
          expect(made, [title, 'Show the simulator']);
          expect(ids, 2);
        },
      );

      testWidgets(
        'when GitHub takes it while Ruddr is closed, and Ruddr starts again, '
        'then the note is gone, and this device keeps nothing of the issue.',
        (tester) async {
          await given(tester);

          answer.complete();
          await tester.pump();
          await starts(tester);

          expect(
            (notes: first.evaluate().length, kept: sends.holds),
            (notes: 0, kept: null),
          );
        },
      );

      testWidgets(
        "when another device writes in the note, Ruddr starts again, and the note's Post as an issue is opened, "
        'then it starts as the note reads now, saying still that GitHub may have taken the one before.',
        (tester) async {
          await given(tester);

          await backend.setNoteTitle(
            NotesState.emulator.id,
            kestrelOnGitHub.id,
            'The emulator, live',
          );
          await starts(tester);
          await opensPost(tester, noteCard('The emulator, live'));

          expect(sheetHolds(tester, says: postUnconfirmed), (
            title: 'The emulator, live',
            text: NotesState.emulator.text,
            says: true,
          ));
        },
      );
    },
  );

  testWidgets(
    'Given your first note posted as the issue Show the emulator with the server out of reach, which never got it, and Ruddr closed, '
    'when the server is back, Ruddr starts again, and Post is pressed, '
    'then one issue is made, under the id it had.',
    (tester) async {
      await starts(tester);
      await opensPost(tester, first);
      cutOff(backend);
      await postsAs(tester, title: title, text: text);
      await deliver(tester);
      tester.takeException();
      await closeWindow(tester);

      reachAgain(backend);
      await starts(tester);
      await opensPost(tester, first);
      await postsAgain(tester);

      final (:made, :ids) = issuesMade(backend);
      expect(made, [title]);
      expect(ids, 1);
    },
  );

  testWidgets(
    'Given your first two notes posted as the issues Show the emulator and Drop the reviews page, GitHub yet to answer either, and Ruddr closed, '
    "when Ruddr starts again, and each one's Post as an issue is opened, "
    'then each holds its own.',
    (tester) async {
      final second = noteCard(NotesState.reviews.title);
      backend.issuePostHeld = Completer<void>().future;
      await starts(tester);
      await opensPost(tester, first);
      await postsAs(tester, title: title, text: text);
      await closesSheet(tester);
      await opensPost(tester, second);
      await postsAs(
        tester,
        title: 'Drop the reviews page',
        text: 'Chats show them.',
      );
      await closeWindow(tester);

      await starts(tester);
      await opensPost(tester, first);
      final one = sheetHolds(tester, says: postUnconfirmed);
      await closesSheet(tester);
      await opensPost(tester, second);
      final other = sheetHolds(tester, says: postUnconfirmed);

      expect(
        [one, other],
        [
          (title: title, text: text, says: true),
          (
            title: 'Drop the reviews page',
            text: 'Chats show them.',
            says: true,
          ),
        ],
      );
    },
  );

  testWidgets(
    'Given your first note posted as the issue Show the emulator, its answer lost, and its sheet closed, '
    "when the note's Post as an issue is opened again, "
    'then it holds what you posted, saying that posting again never makes a second issue.',
    (tester) async {
      await starts(tester);
      await opensPost(tester, first);
      backend.answersLost.add(Completer<void>().future);
      await postsAs(tester, title: title, text: text);
      await deliver(tester);
      tester.takeException();
      await closesSheet(tester);

      await opensPost(tester, first);

      expect(sheetHolds(tester, says: noAnswerToPost), (
        title: title,
        text: text,
        says: true,
      ));
    },
  );
}
