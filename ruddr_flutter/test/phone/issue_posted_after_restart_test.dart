import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/sends_go_on.dart' show postUnconfirmed;

import '../shell/notes_test.dart' show noteCard, textField;
import '../shell/post_issue_test.dart' show actionIn, postSheet;
import '../support/app.dart' show deliver;
import '../support/cut_off.dart';
import '../support/fixtures.dart' show Projects;
import '../support/folder_named.dart' show noteOnGitHub;
import '../support/issue_posted.dart';
import '../support/motion.dart' show settle;
import '../support/semantics.dart';
import 'note_images_test.dart' show openNotesOnPhone;
import 'projects_test.dart' show tapAndSettle;

// An issue you post from a note on the phone is known once Ruddr, closed in
// the middle of it, starts again (A640), as on the desktop.

void main() {
  readsSemantics();

  group(
    "Given Larch's note Fix it posted on the phone as the issue Fix the third berth, GitHub yet to answer, and Ruddr closed right after,",
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;
      late Completer<void> answer;

      setUp(() {
        backend = noteOnGitHub(
          Projects.larch,
          title: 'Fix it',
          text: 'It stops at the third berth.',
        );
        sends = SendsOnDevice();
      });

      /// Starts Ruddr on the note's Post as an issue.
      Future<void> startsOnPost(WidgetTester tester) async {
        await openNotesOnPhone(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await settle(tester);
        final note = noteCard('Fix it');
        await tapAndSettle(tester, textField(note));
        await tapAndSettle(tester, actionIn(note, 'Post as an issue'));
      }

      Future<void> given(WidgetTester tester) async {
        answer = Completer<void>();
        backend.issuePostHeld = answer.future;
        await startsOnPost(tester);
        await postsAs(
          tester,
          title: 'Fix the third berth',
          text: 'It stops there.',
        );
        await closeWindow(tester);
      }

      testWidgets(
        "when Ruddr starts again, and the note's Post as an issue is opened, "
        'then it holds what you posted, saying that GitHub may have taken it, and nothing went again.',
        (tester) async {
          await given(tester);

          await startsOnPost(tester);

          expect(
            (
              holds: sheetHolds(tester, says: postUnconfirmed),
              asked: backend.noteSendIds.length,
            ),
            (
              holds: (
                title: 'Fix the third berth',
                text: 'It stops there.',
                says: true,
              ),
              asked: 1,
            ),
          );
        },
      );

      testWidgets(
        'when Ruddr starts again, Post is pressed in it, and GitHub answers, '
        'then one issue is made, under one id, and the sheet closes.',
        (tester) async {
          await given(tester);

          await startsOnPost(tester);
          await postsAgain(tester);
          answer.complete();
          await deliver(tester);
          await settle(tester);

          final (:made, :ids) = issuesMade(backend);
          expect(made, ['Fix the third berth']);
          expect(
            (ids: ids, open: postSheet.evaluate().length),
            (ids: 1, open: 0),
          );
        },
      );
    },
  );
}
