import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';

import 'files_fixtures.dart';
import 'threads.dart' show cardOf;
import 'work_fixtures.dart';

// A thread on a file's lines in the chat's Threads (threads.md, *A thread
// on a file's lines says where it is*): Design pages' note on picker.dart's
// lines 92–93, a file long enough that they stand past its first screen,
// and its thread on no file's lines.

/// picker.dart in kestrel, 160 lines long.
const pickerPath = 'lib/src/picker.dart';

/// picker.dart's line [n].
String pickerLine(int n) => 'final pick$n = $n;';

final pickerText =
    '${[for (var n = 1; n <= 160; n++) pickerLine(n)].join('\n')}\n';

/// Your note on picker.dart 92–93, a thread of Design pages', which works
/// in kestrel.
final pickerNote = ChatThread(
  id: const ChatThreadId(61),
  chat: CodeWork.designPages.id,
  number: 3,
  topic: 'Pick the nearest',
  openedAt: DateTime(2026, 11, 19, 15, 41),
  lastAt: DateTime(2026, 11, 19, 15, 41),
  yoursIn: true,
  lines: (folder: CodeFiles.kestrel, path: pickerPath, first: 92, last: 93),
);

/// Design pages' thread on no file's lines.
final plainThread = ChatThread(
  id: const ChatThreadId(62),
  chat: CodeWork.designPages.id,
  number: 4,
  topic: 'Rename the socket',
  openedAt: DateTime(2026, 11, 19, 15, 44),
  lastAt: DateTime(2026, 11, 19, 15, 44),
  yoursIn: true,
);

/// kestrel's Code with picker.dart among its files, and Design pages'
/// [pickerNote] and [plainThread], each with your words.
FakeBackend pickerNoteBackend() => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  files: [...CodeFiles.files, CodeFiles.dart(pickerPath, pickerText)],
  notes: [pickerNote, plainThread],
  said: {
    pickerNote.id: <ThreadItem>[
      YourMessage(
        id: 'thread:61:y1',
        at: DateTime(2026, 11, 19, 15, 41),
        text: 'Pick the nearest one, not the first.',
      ),
    ],
    plainThread.id: <ThreadItem>[
      YourMessage(
        id: 'thread:62:y1',
        at: DateTime(2026, 11, 19, 15, 44),
        text: 'Name the socket after the session.',
      ),
    ],
  },
);

/// The file and lines [thread]'s card in the chat's Threads names.
Finder onFileOf(ChatThread thread) =>
    find.descendant(of: cardOf(thread), matching: find.byType(ThreadOnFile));
