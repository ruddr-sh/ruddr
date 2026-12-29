import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/draft_in_place.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show IssueBox, IssueReplyCard, PostReplyButton;
import 'package:ruddr_flutter/src/shell/kept_sends.dart' show keptAfter;

import '../support/cut_off.dart';
import '../support/drafts_in_place.dart';
import '../support/issue_threads.dart';
import '../support/issues.dart';
import '../support/motion.dart';
import '../support/pull_requests.dart' show inIssue;

// Your reply to an issue, sent as the connection hangs, comes back to its box
// after a restart of the app (A635): the server could join it to the one that
// waits for Post twice, so it never goes by itself. The phone's:
// `test/phone/issue_reply_kept_test.dart`.

void main() {
  late SendsOnDevice sends;

  setUp(() => sends = SendsOnDevice());

  Future<void> opens(WidgetTester tester, FakeBackend backend) =>
      openLocalDatabase(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );

  Future<void> postsReply(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: inIssue(find.byType(IssueBox)),
        matching: find.text(PostReplyButton.label),
      ),
    );
    await settle(tester);
  }

  String box(WidgetTester tester) =>
      tester.widget<EditableText>(boxField).controller.text;

  group(
    "Given A fix is on its way. written on harbor's #6150, and Post reply clicked as the connection hangs,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = HarborIssues.backend()
          ..issueRepliesWait.add(Completer<void>().future);
      });

      Future<void> given(WidgetTester tester) async {
        await opens(tester, backend);
        await writeInBox(tester, 'A fix is on its way.');
        await postsReply(tester);
        await tester.pump(keptAfter);
      }

      testWidgets('when you quit Ruddr, and open the issue again, '
          'then its box holds your words.', (tester) async {
        await given(tester);

        await closeWindow(tester);
        await opens(tester, backend);

        expect(box(tester), 'A fix is on its way.');
      });

      testWidgets('when you quit Ruddr, and open the issue again, '
          'then its box says that your PC may have them.', (tester) async {
        await given(tester);

        await closeWindow(tester);
        await opens(tester, backend);

        expect(
          inIssue(
            find.textContaining(
              "hadn't answered before Ruddr closed, so it may have it.",
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
      });
    },
  );

  testWidgets(
    "Given your reply First answer. to harbor's #6150 edited to First answer, checked., and Save clicked as the connection hangs, "
    'when you quit Ruddr, open the issue again and save what its card holds, '
    'then the one reply that waits is First answer, checked.',
    (tester) async {
      final backend = backendReplied('First answer.')
        ..issueRepliesWait.add(Completer<void>().future);
      await opens(tester, backend);
      await editReply(tester);
      final card = inIssue(find.byType(IssueReplyCard));
      await writeInDraft(tester, card, 'First answer, checked.');
      await pressInDraft(tester, card, DraftInPlace.saveLabel);
      await tester.pump(keptAfter);

      await closeWindow(tester);
      await opens(tester, backend);
      await pressInDraft(tester, card, DraftInPlace.saveLabel);
      await settle(tester);

      expect(repliesWaiting(tester), ['First answer, checked.']);
    },
  );
}
