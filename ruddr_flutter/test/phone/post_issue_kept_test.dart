import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart' show BoxDraft;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../shell/notes_test.dart' show noteCard, textField;
import '../shell/post_issue_kept_test.dart'
    show isKept, issueAt, issueRead, writeIssue;
import '../shell/post_issue_pictures_test.dart'
    show PostedNotes, openSheetOnPhone;
import '../shell/post_issue_test.dart';
import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/folder_named.dart' show noteOnGitHub;
import '../support/handed_view.dart' show closeRuddr;
import '../support/issue_posted.dart' show closesSheet, opensPost;
import '../support/motion.dart' show settle;
import '../support/semantics.dart';
import 'note_images_test.dart' show openNotesOnPhone;
import 'projects_test.dart' show tapAndSettle;

// What you change in Post as an issue on the phone is kept by its note until
// the issue is posted (A702; the desktop's: test/shell/post_issue_kept_test.dart).

const title = 'Fix the berth';
const text = 'It stops at the third berth, and the fourth.';

void main() {
  readsSemantics();

  group(
    'Given Larch\'s note "Fix it" on the phone, its Post as an issue open, its Title changed to Fix the berth and its Text to It stops at the third berth, and the fourth.,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = noteOnGitHub(
          Projects.larch,
          title: 'Fix it',
          text: 'It stops at the third berth.',
        ),
      );

      Future<void> opens(WidgetTester tester) => tapAndSettle(
        tester,
        actionIn(noteCard('Fix it'), 'Post as an issue'),
      );

      Future<void> given(WidgetTester tester) async {
        await openNotesOnPhone(tester, backend);
        await tapAndSettle(tester, textField(noteCard('Fix it')));
        await opens(tester);
        await writeIssue(tester, title: title, text: text);
      }

      testWidgets('when Cancel is tapped and it is opened again, '
          'then it holds both.', (tester) async {
        await given(tester);

        await closesSheet(tester);
        await tapAndSettle(tester, textField(noteCard('Fix it')));
        await opens(tester);

        expect(issueRead(tester), (title: title, text: text));
      });

      testWidgets(
        'when both are emptied, Cancel is tapped and it is opened again, '
        'then both are empty.',
        (tester) async {
          await given(tester);

          await writeIssue(tester, title: '', text: '');
          await closesSheet(tester);
          await tapAndSettle(tester, textField(noteCard('Fix it')));
          await opens(tester);

          expect(issueRead(tester), (title: '', text: ''));
        },
      );

      testWidgets('when you quit Ruddr and open it again, '
          'then it holds both.', (tester) async {
        await given(tester);

        await closeRuddr(tester);
        await openNotesOnPhone(tester, backend);
        await tapAndSettle(tester, textField(noteCard('Fix it')));
        await opens(tester);

        expect(issueRead(tester), (title: title, text: text));
      });

      testWidgets("when Ctrl+Enter is pressed on its keyboard, "
          'then the issue is posted, and the server keeps nothing of it.', (
        tester,
      ) async {
        await given(tester);
        await isKept(tester);

        await ctrlEnter(tester);
        await isKept(tester);

        expect(
          [
            for (final (_, :title, :body) in backend.postedIssues)
              (title, body),
          ],
          [(title, text)],
        );
        expect(backend.boxDrafts.heldAt(issueAt('n-folder')), isNull);
      });
    },
  );

  group('Given Larch\'s note "Fix it" on the PC, its Post as an issue open,', () {
    late FakeBackend backend;

    setUp(
      () => backend = noteOnGitHub(
        Projects.larch,
        title: 'Fix it',
        text: 'It stops at the third berth.',
      ),
    );

    Future<void> given(WidgetTester tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await showProject(tester, Projects.larch.id, page: ProjectPage.notes);
      await settle(tester);
      await opensPost(tester, noteCard('Fix it'));
    }

    Future<void> opensOnPhone(WidgetTester tester) async {
      await isKept(tester);
      await closeRuddr(tester);
      await openNotesOnPhone(tester, backend);
      await tapAndSettle(tester, textField(noteCard('Fix it')));
      await tapAndSettle(
        tester,
        actionIn(noteCard('Fix it'), 'Post as an issue'),
      );
    }

    testWidgets(
      'when its Title and its Text are changed, and it is opened on the phone, '
      'then it holds both.',
      (tester) async {
        await given(tester);

        await writeIssue(tester, title: title, text: text);
        await opensOnPhone(tester);

        expect(issueRead(tester), (title: title, text: text));
      },
    );

    testWidgets(
      'when its Title and its Text are emptied, and it is opened on the phone, '
      'then both are empty.',
      (tester) async {
        await given(tester);

        await writeIssue(tester, title: '', text: '');
        await opensOnPhone(tester);

        expect(issueRead(tester), (title: '', text: ''));
      },
    );
  });

  group(
    'Given the issue of a note with a picture changed and posted on the phone, GitHub slow to take it, and its sheet closed and opened again,',
    () {
      late PostedNotes backend;
      late Completer<void> answer;

      setUp(
        () => backend = PostedNotes(
          Projects.larch,
          'Its chip [image 1] stays red.',
          pictures: 1,
        ),
      );

      Future<void> given(WidgetTester tester) async {
        // Made in the test's own zone, where its frames run.
        answer = Completer<void>();
        backend.issuePostHeld = answer.future;
        await openSheetOnPhone(tester, backend);
        await writeIssue(tester, title: title, text: text);
        await tester.tap(post);
        await settle(tester);
        await closesSheet(tester);
        await tapAndSettle(tester, textField(noteCard('Retry chip')));
        await tapAndSettle(
          tester,
          actionIn(noteCard('Retry chip'), 'Post as an issue'),
        );
      }

      testWidgets('when Its corners is typed in its Title and in its Text, '
          'then both hold still, reading what went.', (tester) async {
        await given(tester);

        await writeIssue(tester, title: 'Its corners', text: 'Its corners');

        expect(issueRead(tester), (title: title, text: text));
      });

      testWidgets(
        'when GitHub refuses it, Its corners is typed in its Text, and Post is tapped again, '
        'then it goes with that Text, under the Title it had.',
        (tester) async {
          await given(tester);
          backend.issueRefusal = 'Issues are disabled for this repository.';

          answer.complete();
          await deliver(tester);
          await settle(tester);
          backend.issueRefusal = null;
          await tester.enterText(fieldOf('Text'), 'Its corners');
          await settle(tester);
          await tester.tap(post);
          await settle(tester);

          expect(backend.postedIssues, [
            (PostedNotes.noteId, title: title, body: text),
            (PostedNotes.noteId, title: title, body: 'Its corners'),
          ]);
        },
      );

      testWidgets(
        'when Post is tapped in it again, and GitHub takes the first, '
        'then one issue is made, and the sheet closes.',
        (tester) async {
          await given(tester);

          await tester.tap(post);
          await settle(tester);
          answer.complete();
          await deliver(tester);
          await settle(tester);

          expect(backend.postedIssues, [
            (PostedNotes.noteId, title: title, body: text),
          ]);
          expect(postSheet, findsNothing);
        },
      );
    },
  );

  testWidgets(
    'Given Post as an issue open on the phone on a note with a picture, its Title changed to Fix the berth and its Text to It stops at the third berth, and the fourth., '
    'when it is posted from the PC, '
    "then both are the note's again, with nothing of what went.",
    (tester) async {
      final backend = PostedNotes(
        Projects.larch,
        'Its chip [image 1] stays red.',
        pictures: 1,
      );
      await openSheetOnPhone(tester, backend);
      await writeIssue(tester, title: title, text: text);
      await isKept(tester);

      backend.boxDrafts.write(issueAt(PostedNotes.noteId), BoxDraft.none);
      await settle(tester);

      expect(issueRead(tester), (
        title: 'Retry chip',
        text: 'Its chip stays red.',
      ));
    },
  );
}
