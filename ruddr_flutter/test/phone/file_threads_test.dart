import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';

import '../shell/files_test.dart' show socketPathRows;
import '../support/files_fixtures.dart';
import '../support/motion.dart';
import '../support/threads.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show inFileScreen, showFilesOnPhone;
import '../support/keys.dart' show findTip;

// Threads in the phone's file bar lists the file's notes, each its card,
// and a tap on one opens it whole, Back going back to the list (A118's
// sheet; L393: the list threw on its unkeyed cards since 2026-11-26).

/// Your second note on socket_path.dart, on lines 20–22, after
/// [CodeFiles.macNote].
final secondNote = ChatThread(
  id: const ChatThreadId(52),
  chat: CodeWork.designPages.id,
  number: 4,
  topic: 'Name the socket after the session',
  openedAt: DateTime(2026, 11, 19, 15, 44),
  lastAt: DateTime(2026, 11, 19, 15, 44),
  yoursIn: true,
  lines: (
    folder: CodeFiles.kestrel,
    path: CodeFiles.socketPath,
    first: 20,
    last: 22,
  ),
);

/// Whether [thread]'s card shows whole.
bool showsWhole(WidgetTester tester, ChatThread thread) =>
    tester.widget<ThreadCard>(cardOf(thread)).look == ThreadCardLook.whole;

void main() {
  group(
    "Given socket_path.dart open in kestrel's Files on the phone, with your two notes on it, on lines 7–13 and 20–22,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
          notes: [CodeFiles.macNote, secondNote],
          said: {
            CodeFiles.macNote.id: <ThreadItem>[CodeFiles.macNoteWords],
            secondNote.id: <ThreadItem>[
              YourMessage(
                id: 'thread:52:y1',
                at: DateTime(2026, 11, 19, 15, 44),
                text: 'Name the socket after the session.',
              ),
            ],
          },
        ),
      );

      testWidgets('when Threads in the file bar is tapped, '
          "then the sheet lists both notes' cards.", (tester) async {
        await showFilesOnPhone(tester, backend);
        await openInTree(tester, socketPathRows);

        await tapThenSettle(tester, inFileScreen(findTip('Threads')));

        expect(
          (
            first: inFileScreen(cardOf(CodeFiles.macNote)).evaluate().length,
            second: inFileScreen(cardOf(secondNote)).evaluate().length,
          ),
          (first: 1, second: 1),
        );
      });

      testWidgets("when the first note's card is tapped in Threads' list, "
          'then it opens whole, alone in the sheet.', (tester) async {
        await showFilesOnPhone(tester, backend);
        await openInTree(tester, socketPathRows);

        await tapThenSettle(tester, inFileScreen(findTip('Threads')));
        await tapThenSettle(tester, headOfCard(CodeFiles.macNote));

        expect(
          (
            whole: showsWhole(tester, CodeFiles.macNote),
            second: inFileScreen(cardOf(secondNote)).evaluate().length,
          ),
          (whole: true, second: 0),
        );
      });

      testWidgets(
        "when the first note's card is opened from Threads and Back is pressed, "
        "then the sheet lists both notes' cards again.",
        (tester) async {
          await showFilesOnPhone(tester, backend);
          await openInTree(tester, socketPathRows);
          await tapThenSettle(tester, inFileScreen(findTip('Threads')));
          await tapThenSettle(tester, headOfCard(CodeFiles.macNote));

          await tester.binding.handlePopRoute();
          await settle(tester);

          expect(
            (
              first: showsWhole(tester, CodeFiles.macNote),
              second: inFileScreen(cardOf(secondNote)).evaluate().length,
            ),
            (first: false, second: 1),
          );
        },
      );
    },
  );
}
