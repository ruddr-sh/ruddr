import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show IssueReplyCard, IssueTalk, PostReplyButton, PostReplySheet;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import '../shell/sent_shows_threads_test.dart'
    show fileNoteBackend, talkedIssue;
import '../shell/thread_foot_test.dart' show talkIn;
import '../shell/thread_stays_test.dart' show reply;
import '../support/app.dart';
import '../support/files_fixtures.dart' show CodeFiles;
import '../support/fixtures.dart';
import '../support/issue_threads.dart' show backendOn;
import '../support/motion.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart';
import '../support/phone_issues.dart';
import '../support/same_threads.dart' show anySheet;
import '../support/semantics.dart';
import '../support/sent_notes.dart';
import '../support/thread_fixtures.dart';
import 'file_threads_test.dart' show openFileThreads, rowOf;
import 'thread_queue_back_test.dart' show openContextWholeOnPhone;

// On the phone, what you send shows whole at its thread's foot, though the
// keyboard and the box you wrote it in took the room (A579;
// sent_shows_test.dart): in a chat's thread, a file's, an issue, whose foot
// takes your reply as Post sends it to GitHub, and the chat, which rests on
// its foot by its own list: from up the chat, what you send takes the view
// there too (test/shell/message_order_test.dart).

/// The scrolls of the chat's thread on its own screen, of the file's thread in
/// its sheet, of the issue, and of the chat.
Finder get threadView => talkIn(find.byType(ThreadWhole));
Finder get fileView => talkIn(anySheet);
Finder get issueTalkView => talkIn(find.byType(IssueTalk));
Finder get chatView => find
    .descendant(of: find.byType(ThreadView), matching: find.byType(Scrollable))
    .first;

/// Writes your message [long] paragraphs long over the keyboard, in the box
/// of the chat's thread, and sends it.
Future<void> sendInThread(WidgetTester tester, int long) => sendOverKeyboard(
  tester,
  long,
  thread: find.byType(ThreadWhole),
  send: sendIn(find.byType(ThreadWhole)),
);

/// The same, in the box of the file's thread, in its sheet.
Future<void> sendInFiles(WidgetTester tester, int long) =>
    sendOverKeyboard(tester, long, thread: anySheet, send: sendIn(anySheet));

/// Writes your reply [long] paragraphs long over the keyboard, in the issue's
/// box, open in its sheet, and taps Post reply there, which keeps it and
/// brings up Post's sheet.
Future<void> keepReply(WidgetTester tester, int long) async {
  await openBox(tester);
  await tester.showKeyboard(boxIn(boxSheet));
  await raiseKeyboard(tester, keyboard);
  await settle(tester);
  await tester.enterText(boxIn(boxSheet), mine(long));
  await settle(tester);
  await tapInBox(tester, PostReplyButton.label);
  await lowerKeyboard(tester, keyboard);
  await settle(tester);
}

/// The same, and sends it to GitHub by Post reply in Post's sheet.
Future<void> postReply(WidgetTester tester, int long) async {
  await keepReply(tester, long);
  await tapSend(
    tester,
    find.descendant(
      of: find.byType(PostReplySheet),
      matching: find.text(PostReplyButton.label),
    ),
  );
  if (find.byType(IssueReplyCard, skipOffstage: false).evaluate().isNotEmpty) {
    throw StateError('Your reply still waits for Post.');
  }
}

/// Writes your message [long] paragraphs long over the keyboard, in the
/// chat's composer, and sends it.
Future<void> sendInChat(WidgetTester tester, int long) async {
  await tester.showKeyboard(composerField);
  await raiseKeyboard(tester, keyboard);
  await settle(tester);
  await writeInComposer(tester, mine(long));
  await settle(tester);
  await tester.tap(sendIn(find.byType(Composer)));
  await deliver(tester);
  await lowerKeyboard(tester, keyboard);
  await settle(tester);
}

void main() {
  readsSemantics();

  group("Given a chat's thread whole on its own screen,", () {
    Future<void> open(WidgetTester tester) async {
      final backend = Threaded.backend()
        ..writeToThread(Threaded.context.id, [reply(1, long: 1)]);
      await openContextWholeOnPhone(tester, backend);
      holdsAll(tester, threadView);
    }

    testWidgets('when you send one paragraph over the keyboard, '
        "then it ends at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInThread(tester, 1);

      expect(noteStands(tester, 1, view: threadView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    testWidgets('when you send four paragraphs over the keyboard, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInThread(tester, 4);

      expect(noteStands(tester, 4, view: threadView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    testWidgets('when you send twelve paragraphs over the keyboard, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInThread(tester, 12);

      expect(noteStands(tester, 12, view: threadView), (
        endInSight: true,
        atFoot: true,
      ));
    });
  });

  group(
    "Given a chat's thread longer than its own screen, scrolled up from its foot,",
    () {
      Future<double> open(WidgetTester tester) async {
        final backend = Threaded.backend()
          ..writeToThread(Threaded.context.id, [
            for (var number = 1; number <= 20; number++) reply(number, long: 1),
          ]);
        await openContextWholeOnPhone(tester, backend);
        return scrolledUp(tester, find.byType(ThreadWhole));
      }

      testWidgets(
        'when you send one paragraph over the keyboard, '
        'then the view stays where you scrolled it, To the latest marking your words under it.',
        (tester) async {
          final stood = await open(tester);

          await sendInThread(tester, 1);

          expect(readsUp(tester, find.byType(ThreadWhole)), (
            at: stood,
            marked: true,
          ));
        },
      );

      testWidgets(
        'when you send four paragraphs over the keyboard, '
        'then the view stays where you scrolled it, To the latest marking your words under it.',
        (tester) async {
          final stood = await open(tester);

          await sendInThread(tester, 4);

          expect(readsUp(tester, find.byType(ThreadWhole)), (
            at: stood,
            marked: true,
          ));
        },
      );

      testWidgets(
        'when you send twelve paragraphs over the keyboard, '
        'then the view stays where you scrolled it, To the latest marking your words under it.',
        (tester) async {
          final stood = await open(tester);

          await sendInThread(tester, 12);

          expect(readsUp(tester, find.byType(ThreadWhole)), (
            at: stood,
            marked: true,
          ));
        },
      );
    },
  );

  group(
    "Given a file's thread, your note and its agent's reply, whole in the sheet,",
    () {
      Future<void> open(WidgetTester tester) async {
        await openFileThreads(tester, fileNoteBackend(replies: 1));
        await tester.tap(rowOf(CodeFiles.macNote));
        await letPageSettle(tester);
        holdsAll(tester, fileView);
      }

      testWidgets('when you send one paragraph over the keyboard, '
          "then it ends at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInFiles(tester, 1);

        expect(noteStands(tester, 1, view: fileView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send four paragraphs over the keyboard, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInFiles(tester, 4);

        expect(noteStands(tester, 4, view: fileView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send twelve paragraphs over the keyboard, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInFiles(tester, 12);

        expect(noteStands(tester, 12, view: fileView), (
          endInSight: true,
          atFoot: true,
        ));
      });
    },
  );

  group(
    "Given a file's thread longer than the sheet holds, scrolled up from its foot,",
    () {
      Future<double> open(WidgetTester tester) async {
        await openFileThreads(tester, fileNoteBackend(replies: 12));
        await tester.tap(rowOf(CodeFiles.macNote));
        await letPageSettle(tester);
        return scrolledUp(tester, anySheet);
      }

      testWidgets(
        'when you send one paragraph over the keyboard, '
        'then the view stays where you scrolled it, To the latest marking your words under it.',
        (tester) async {
          final stood = await open(tester);

          await sendInFiles(tester, 1);

          expect(readsUp(tester, anySheet), (at: stood, marked: true));
        },
      );

      testWidgets(
        'when you send four paragraphs over the keyboard, '
        'then the view stays where you scrolled it, To the latest marking your words under it.',
        (tester) async {
          final stood = await open(tester);

          await sendInFiles(tester, 4);

          expect(readsUp(tester, anySheet), (at: stood, marked: true));
        },
      );

      testWidgets(
        'when you send twelve paragraphs over the keyboard, '
        'then the view stays where you scrolled it, To the latest marking your words under it.',
        (tester) async {
          final stood = await open(tester);

          await sendInFiles(tester, 12);

          expect(readsUp(tester, anySheet), (at: stood, marked: true));
        },
      );
    },
  );

  group("Given harbor's #6150 whole on its screen,", () {
    Future<void> open(WidgetTester tester) async {
      await openLocalDatabaseOnPhone(tester, backendOn());
      holdsAll(tester, issueTalkView);
    }

    testWidgets(
      'when you send one paragraph over the keyboard to GitHub by Post reply, '
      "then it ends at the view's foot, in sight.",
      (tester) async {
        await open(tester);

        await postReply(tester, 1);

        expect(noteStands(tester, 1, view: issueTalkView), (
          endInSight: true,
          atFoot: true,
        ));
      },
    );

    testWidgets(
      'when you send four paragraphs over the keyboard to GitHub by Post reply, '
      "then they end at the view's foot, in sight.",
      (tester) async {
        await open(tester);

        await postReply(tester, 4);

        expect(noteStands(tester, 4, view: issueTalkView), (
          endInSight: true,
          atFoot: true,
        ));
      },
    );

    testWidgets(
      'when you send twelve paragraphs over the keyboard to GitHub by Post reply, '
      "then they end at the view's foot, in sight.",
      (tester) async {
        await open(tester);

        await postReply(tester, 12);

        expect(noteStands(tester, 12, view: issueTalkView), (
          endInSight: true,
          atFoot: true,
        ));
      },
    );

    testWidgets(
      "when you write twelve paragraphs over the keyboard, tap Post reply and go back from Post's sheet, "
      "then they end at the view's foot, in sight.",
      (tester) async {
        await open(tester);

        await keepReply(tester, 12);
        await goBack(tester);

        expect(noteStands(tester, 12, view: issueTalkView), (
          endInSight: true,
          atFoot: true,
        ));
      },
    );
  });

  group(
    "Given harbor's #6150 longer than its screen, scrolled up from its foot,",
    () {
      Future<double> open(WidgetTester tester) async {
        await openLocalDatabaseOnPhone(
          tester,
          talkedIssue(comments: 8, long: 3),
        );
        return scrolledUp(tester, find.byType(IssueTalk));
      }

      testWidgets(
        'when you send one paragraph over the keyboard to GitHub by Post reply, '
        'then the view stays where you scrolled it, your words under it.',
        (tester) async {
          final stood = await open(tester);

          await postReply(tester, 1);

          expect(readsAt(tester, issueTalkView), (at: stood, noteUnder: true));
        },
      );

      testWidgets(
        'when you send four paragraphs over the keyboard to GitHub by Post reply, '
        'then the view stays where you scrolled it, your words under it.',
        (tester) async {
          final stood = await open(tester);

          await postReply(tester, 4);

          expect(readsAt(tester, issueTalkView), (at: stood, noteUnder: true));
        },
      );

      testWidgets(
        'when you send twelve paragraphs over the keyboard to GitHub by Post reply, '
        'then the view stays where you scrolled it, your words under it.',
        (tester) async {
          final stood = await open(tester);

          await postReply(tester, 12);

          expect(readsAt(tester, issueTalkView), (at: stood, noteUnder: true));
        },
      );
    },
  );

  group('Given a chat whole in view,', () {
    Future<void> open(WidgetTester tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread.take(1).toList()},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      holdsAll(tester, chatView);
    }

    testWidgets('when you send one paragraph over the keyboard, '
        "then it ends at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInChat(tester, 1);

      expect(
        noteStands(tester, 1, view: chatView, over: find.byType(Composer)),
        (endInSight: true, atFoot: true),
      );
    });

    testWidgets('when you send four paragraphs over the keyboard, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInChat(tester, 4);

      expect(
        noteStands(tester, 4, view: chatView, over: find.byType(Composer)),
        (endInSight: true, atFoot: true),
      );
    });

    testWidgets('when you send twelve paragraphs over the keyboard, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInChat(tester, 12);

      expect(
        noteStands(tester, 12, view: chatView, over: find.byType(Composer)),
        (endInSight: true, atFoot: true),
      );
    });
  });
}
