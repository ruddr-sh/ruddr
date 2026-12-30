import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart' show ChatThread;
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show IssueBox, IssueReplyCard, IssueTalk, PostReplyButton, PostReplySheet;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import '../support/app.dart';
import '../support/decision_read.dart' show paragraphs;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/issue_threads.dart';
import '../support/issues.dart';
import '../support/motion.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/semantics.dart';
import '../support/sent_notes.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show startThreaded;
import '../support/work_fixtures.dart';
import 'files_test.dart' show showKestrelFiles, socketPathRows;
import 'icon_tips_test.dart' show openContextWhole;
import 'thread_foot_test.dart' show talkIn;
import 'thread_stays_test.dart' show reply;

// What you send shows whole at its thread's foot (A579; sent_shows_test.dart),
// in a chat's thread, a file's, an issue, whose foot takes your reply as Post
// sends it to GitHub, and the chat, which rests on its foot by its own list:
// from up the chat, what you send takes the view there too
// (message_order_test.dart).

/// kestrel's Files with your note on socket_path.dart and [replies] of its
/// agent's in its thread.
FakeBackend fileNoteBackend({required int replies}) => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  files: CodeFiles.files,
  notes: <ChatThread>[CodeFiles.macNote],
  said: {
    CodeFiles.macNote.id: [
      CodeFiles.macNoteWords,
      for (var number = 1; number <= replies; number++) reply(number, long: 1),
    ],
  },
);

/// harbor's #6150 with [comments] comments of quayside's, each [long]
/// paragraphs long.
FakeBackend talkedIssue({required int comments, required int long}) {
  final issue = HarborIssues.localDatabaseGlance;
  return backendOn()..tellIssue(
    MadeUp.harbor.id,
    IssueGlance(
      number: issue.number,
      title: issue.title,
      url: issue.url,
      post: issue.post,
      comments: [
        for (var number = 1; number <= comments; number++)
          IssueComment(
            id: 61500 + number,
            login: 'quayside',
            at: issue.comments.single.at.add(Duration(minutes: number)),
            body: paragraphs('Comment $number', long),
          ),
      ],
      login: issue.login,
    ),
  );
}

/// The scrolls of the chat's thread given the panel, of the file's thread's
/// card, of the issue, and of the chat.
Finder get threadView => talkIn(find.byType(ThreadWhole));
Finder get fileView => talkIn(noteCard);
Finder get issueTalkView => talkIn(find.byType(IssueTalk));
Finder get chatView => find
    .descendant(of: find.byType(ThreadView), matching: find.byType(Scrollable))
    .first;

/// The first of the agent's replies in the chat's thread that stands whole in
/// sight, which is what you read there, and where its top stands.
({int reply, double top}) firstRead(WidgetTester tester) {
  final sight = tester.getRect(threadView);
  for (var number = 1; ; number++) {
    final reply = tester.getRect(saidIn(threadView, 'Reply $number, 1:'));
    if (reply.top >= sight.top && reply.bottom <= sight.bottom) {
      return (reply: number, top: reply.top);
    }
  }
}

/// What you read in the chat's thread, and whether To the latest marks what
/// waits under it. The scroll's own count tells neither: what you send takes
/// the dots off the replies before it, which may make those above the view a
/// line shorter each, and the count goes down with them.
({({int reply, double top}) read, bool marked}) readsInThread(
  WidgetTester tester,
) => (
  read: firstRead(tester),
  marked: readsUp(tester, find.byType(ThreadWhole)).marked,
);

/// Writes your message [long] paragraphs long in the box of the chat's
/// thread, and sends it.
Future<void> sendInThread(WidgetTester tester, int long) async {
  final thread = find.byType(ThreadWhole);
  await writeMine(tester, long, box: boxIn(thread), view: threadView);
  await tapSend(tester, sendIn(thread));
}

/// Writes your note [long] paragraphs long in the box of the file's thread's
/// card, and sends it.
Future<void> sendInFiles(WidgetTester tester, int long) async {
  await writeMine(tester, long, box: boxIn(noteCard), view: fileView);
  await tapSend(tester, sendIn(noteCard));
}

/// Writes your reply [long] paragraphs long in the issue's box, and sends it
/// to GitHub by Post reply, there and in Post's sheet.
Future<void> postReply(WidgetTester tester, int long) async {
  await writeMine(tester, long, box: boxField, view: issueTalkView);
  await tapSend(
    tester,
    find.descendant(
      of: find.byType(IssueBox),
      matching: find.byType(PostReplyButton),
    ),
  );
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

/// Writes your message [long] paragraphs long in the chat's composer, and
/// sends it.
Future<void> sendInChat(WidgetTester tester, int long) async {
  await writeInComposer(tester, mine(long));
  await settle(tester);
  await tapSend(tester, sendIn(find.byType(Composer)));
}

void main() {
  readsSemantics();

  group("Given a chat's thread whole in the panel it's given,", () {
    Future<void> open(WidgetTester tester) async {
      final backend = Threaded.backend()
        ..writeToThread(Threaded.context.id, [reply(1, long: 1)]);
      await startThreaded(tester, backend);
      await openContextWhole(tester);
      await fitWindowTo(tester, threadView);
      holdsAll(tester, threadView);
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

    testWidgets('when you send four paragraphs, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInThread(tester, 4);

      expect(noteStands(tester, 4, view: threadView), (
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

    group("and the pointer at rest on its agent's reply,", () {
      testWidgets('when you send one paragraph, '
          "then it ends at the view's foot, in sight.", (tester) async {
        await open(tester);
        await restOn(tester, saidIn(threadView, 'Reply 1, 1:'));

        await sendInThread(tester, 1);

        expect(noteStands(tester, 1, view: threadView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send four paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);
        await restOn(tester, saidIn(threadView, 'Reply 1, 1:'));

        await sendInThread(tester, 4);

        expect(noteStands(tester, 4, view: threadView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send twelve paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);
        await restOn(tester, saidIn(threadView, 'Reply 1, 1:'));

        await sendInThread(tester, 12);

        expect(noteStands(tester, 12, view: threadView), (
          endInSight: true,
          atFoot: true,
        ));
      });
    });
  });

  group(
    "Given a chat's thread longer than the panel it's given, scrolled up from its foot,",
    () {
      Future<({int reply, double top})> open(WidgetTester tester) async {
        final backend = Threaded.backend()
          ..writeToThread(Threaded.context.id, [
            for (var number = 1; number <= 20; number++) reply(number, long: 1),
          ]);
        await startThreaded(tester, backend);
        await openContextWhole(tester);
        await scrolledUp(tester, find.byType(ThreadWhole));
        return firstRead(tester);
      }

      testWidgets(
        'when you send one paragraph, '
        'then what you read stays where it stood, To the latest marking your words under it.',
        (tester) async {
          final read = await open(tester);

          await sendInThread(tester, 1);

          expect(readsInThread(tester), (read: read, marked: true));
        },
      );

      testWidgets(
        'when you send four paragraphs, '
        'then what you read stays where it stood, To the latest marking your words under it.',
        (tester) async {
          final read = await open(tester);

          await sendInThread(tester, 4);

          expect(readsInThread(tester), (read: read, marked: true));
        },
      );

      testWidgets(
        'when you send twelve paragraphs, '
        'then what you read stays where it stood, To the latest marking your words under it.',
        (tester) async {
          final read = await open(tester);

          await sendInThread(tester, 12);

          expect(readsInThread(tester), (read: read, marked: true));
        },
      );
    },
  );

  group(
    "Given a file's thread, your note and its agent's four replies, whole in its card,",
    () {
      Future<void> open(WidgetTester tester) async {
        await showKestrelFiles(tester, fileNoteBackend(replies: 4));
        await openInTree(tester, socketPathRows);
        await tester.tap(find.text('No XDG_RUNTIME_DIR on a Mac'));
        await letPageSettle(tester);
        holdsAll(tester, fileView);
      }

      testWidgets('when you send one paragraph, '
          "then it ends at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInFiles(tester, 1);

        expect(noteStands(tester, 1, view: fileView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send four paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInFiles(tester, 4);

        expect(noteStands(tester, 4, view: fileView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send twelve paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInFiles(tester, 12);

        expect(noteStands(tester, 12, view: fileView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      group('and the pointer at rest on your note,', () {
        testWidgets('when you send one paragraph, '
            "then it ends at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(fileView, 'On a Mac this throws'));

          await sendInFiles(tester, 1);

          expect(noteStands(tester, 1, view: fileView), (
            endInSight: true,
            atFoot: true,
          ));
        });

        testWidgets('when you send four paragraphs, '
            "then they end at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(fileView, 'On a Mac this throws'));

          await sendInFiles(tester, 4);

          expect(noteStands(tester, 4, view: fileView), (
            endInSight: true,
            atFoot: true,
          ));
        });

        testWidgets('when you send twelve paragraphs, '
            "then they end at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(fileView, 'On a Mac this throws'));

          await sendInFiles(tester, 12);

          expect(noteStands(tester, 12, view: fileView), (
            endInSight: true,
            atFoot: true,
          ));
        });
      });
    },
  );

  group(
    "Given a file's thread longer than its card holds, scrolled up from its foot,",
    () {
      Future<double> open(WidgetTester tester) async {
        await showKestrelFiles(tester, fileNoteBackend(replies: 12));
        await openInTree(tester, socketPathRows);
        await tester.tap(find.text('No XDG_RUNTIME_DIR on a Mac'));
        await letPageSettle(tester);
        return scrolledUp(tester, noteCard);
      }

      testWidgets(
        'when you send one paragraph, '
        'then the view stays where you scrolled it, To the latest marking your words under it.',
        (tester) async {
          final stood = await open(tester);

          await sendInFiles(tester, 1);

          expect(readsUp(tester, noteCard), (at: stood, marked: true));
        },
      );

      testWidgets(
        'when you send four paragraphs, '
        'then the view stays where you scrolled it, To the latest marking your words under it.',
        (tester) async {
          final stood = await open(tester);

          await sendInFiles(tester, 4);

          expect(readsUp(tester, noteCard), (at: stood, marked: true));
        },
      );

      testWidgets(
        'when you send twelve paragraphs, '
        'then the view stays where you scrolled it, To the latest marking your words under it.',
        (tester) async {
          final stood = await open(tester);

          await sendInFiles(tester, 12);

          expect(readsUp(tester, noteCard), (at: stood, marked: true));
        },
      );
    },
  );

  group(
    "Given harbor's #6150 opened, its post and two comments whole in view,",
    () {
      Future<void> open(WidgetTester tester) async {
        await openLocalDatabase(tester, talkedIssue(comments: 2, long: 2));
        holdsAll(tester, issueTalkView);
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

      testWidgets('when you send four paragraphs to GitHub by Post reply, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await postReply(tester, 4);

        expect(noteStands(tester, 4, view: issueTalkView), (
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

      group('and the pointer at rest on its first comment,', () {
        testWidgets('when you send one paragraph to GitHub by Post reply, '
            "then it ends at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(issueTalkView, 'Comment 1, 1:'));

          await postReply(tester, 1);

          expect(noteStands(tester, 1, view: issueTalkView), (
            endInSight: true,
            atFoot: true,
          ));
        });

        testWidgets('when you send four paragraphs to GitHub by Post reply, '
            "then they end at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(issueTalkView, 'Comment 1, 1:'));

          await postReply(tester, 4);

          expect(noteStands(tester, 4, view: issueTalkView), (
            endInSight: true,
            atFoot: true,
          ));
        });

        testWidgets('when you send twelve paragraphs to GitHub by Post reply, '
            "then they end at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(issueTalkView, 'Comment 1, 1:'));

          await postReply(tester, 12);

          expect(noteStands(tester, 12, view: issueTalkView), (
            endInSight: true,
            atFoot: true,
          ));
        });
      });

      testWidgets(
        'when you write four paragraphs and press Enter, which keeps them for GitHub, '
        "then they end at the view's foot, in sight.",
        (tester) async {
          await open(tester);

          await writeMine(tester, 4, box: boxField, view: issueTalkView);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await deliver(tester);
          await settle(tester);

          expect(noteStands(tester, 4, view: issueTalkView), (
            endInSight: true,
            atFoot: true,
          ));
        },
      );
    },
  );

  group(
    "Given harbor's #6150 opened, longer than its view, scrolled up from its foot,",
    () {
      Future<double> open(WidgetTester tester) async {
        await openLocalDatabase(tester, talkedIssue(comments: 8, long: 3));
        return scrolledUp(tester, find.byType(IssueTalk));
      }

      testWidgets('when you send one paragraph to GitHub by Post reply, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await postReply(tester, 1);

        expect(readsAt(tester, issueTalkView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send four paragraphs to GitHub by Post reply, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await postReply(tester, 4);

        expect(readsAt(tester, issueTalkView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send twelve paragraphs to GitHub by Post reply, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await postReply(tester, 12);

        expect(readsAt(tester, issueTalkView), (at: stood, noteUnder: true));
      });
    },
  );

  group('Given a chat whole in view,', () {
    Future<void> open(WidgetTester tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      holdsAll(tester, chatView);
    }

    testWidgets('when you send one paragraph, '
        "then it ends at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInChat(tester, 1);

      expect(
        noteStands(tester, 1, view: chatView, over: find.byType(Composer)),
        (endInSight: true, atFoot: true),
      );
    });

    testWidgets('when you send four paragraphs, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInChat(tester, 4);

      expect(
        noteStands(tester, 4, view: chatView, over: find.byType(Composer)),
        (endInSight: true, atFoot: true),
      );
    });

    testWidgets('when you send twelve paragraphs, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendInChat(tester, 12);

      expect(
        noteStands(tester, 12, view: chatView, over: find.byType(Composer)),
        (endInSight: true, atFoot: true),
      );
    });

    group('and the pointer at rest on its first message,', () {
      testWidgets('when you send one paragraph, '
          "then it ends at the view's foot, in sight.", (tester) async {
        await open(tester);
        await restOn(tester, saidIn(chatView, 'Next: the empty state'));

        await sendInChat(tester, 1);

        expect(
          noteStands(tester, 1, view: chatView, over: find.byType(Composer)),
          (endInSight: true, atFoot: true),
        );
      });

      testWidgets('when you send four paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);
        await restOn(tester, saidIn(chatView, 'Next: the empty state'));

        await sendInChat(tester, 4);

        expect(
          noteStands(tester, 4, view: chatView, over: find.byType(Composer)),
          (endInSight: true, atFoot: true),
        );
      });

      testWidgets('when you send twelve paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);
        await restOn(tester, saidIn(chatView, 'Next: the empty state'));

        await sendInChat(tester, 12);

        expect(
          noteStands(tester, 12, view: chatView, over: find.byType(Composer)),
          (endInSight: true, atFoot: true),
        );
      });
    });
  });
}
