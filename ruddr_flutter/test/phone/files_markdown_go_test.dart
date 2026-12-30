import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/files.dart' show FilesFile;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/files_view.dart'
    show FilesPageView, FilesRow;
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewPhoneCode;

import '../support/app.dart' show showChat;
import '../support/files_fixtures.dart';
import '../support/keys.dart' show findTip;
import '../support/pages.dart';
import '../support/reviews.dart' show lineTextReading;
import '../support/thread_on_file.dart' show onFileOf;
import '../support/threads.dart' show tapThenSettle;
import '../support/work_fixtures.dart';
import 'files_test.dart' show inFileScreen, showFilesOnPhone;

// A thread's go on the phone to a Markdown file Files reads drawn (A340):
// from the chat's Threads, or a pick of its row in the file's sheet, its
// page goes to the block that holds the thread's lines, ringed, as the
// desktop's Files takes it there (A301). A file read as code takes a go
// from the chat's Threads to its lines, as before, and a pick in the sheet
// leaves the code where it is (A340's answer). Where no block holds them
// any more, the page's script lands before them
// (page_lines_script_test.dart). The page itself is the stand-in's.

/// README.md's paragraph on its lines 12 to 14, its first line, and the
/// line 81 that Find goes to, far below them.
const readmeParagraph = [
  'Each session keeps its own socket,',
  'named after the session,',
  'so two never meet.',
];
const sessionsEnd = 'Sessions end with their last pane.';

/// kestrel's README.md: its title, a paragraph on lines 3 to 10, the
/// paragraph on lines 12 to 14, and lines of its own to line 81.
final readme = CodeFiles.markdown(
  'README.md',
  [
    '# kestrel',
    '',
    for (var line = 3; line <= 10; line++) 'Line $line of the first part.',
    '',
    ...readmeParagraph,
    '',
    for (var line = 16; line <= 80; line++) 'Line $line of the README.',
    sessionsEnd,
  ].join('\n'),
);

/// Your note on README.md's lines 12 to 14, a thread of Design pages',
/// which works in kestrel.
final readmeNote = ChatThread(
  id: const ChatThreadId(71),
  chat: CodeWork.designPages.id,
  number: 6,
  topic: 'Say where the socket lives',
  openedAt: DateTime(2026, 11, 19, 15, 41),
  lastAt: DateTime(2026, 11, 19, 15, 41),
  yoursIn: true,
  lines: (folder: CodeFiles.kestrel, path: 'README.md', first: 12, last: 14),
);

/// lib/src/session_socket.dart, a Dart file, its lines 12 to 14 a
/// function, among lines of its own to line 40.
const socketOf = 'String socketOf(String session) =>';
final sessionSocket = CodeFiles.dart(
  'lib/src/session_socket.dart',
  [
    for (var line = 1; line <= 11; line++) '// Line $line of the socket.',
    socketOf,
    '    sessionFolder(session);',
    '// So two never meet.',
    for (var line = 15; line <= 40; line++) '// Line $line of the socket.',
  ].join('\n'),
);

/// Your note on session_socket.dart's lines 12 to 14, a thread of Design
/// pages', which works in kestrel.
final socketNote = ChatThread(
  id: const ChatThreadId(72),
  chat: CodeWork.designPages.id,
  number: 7,
  topic: 'Name the socket after the session',
  openedAt: DateTime(2026, 11, 19, 15, 44),
  lastAt: DateTime(2026, 11, 19, 15, 44),
  yoursIn: true,
  lines: (
    folder: CodeFiles.kestrel,
    path: 'lib/src/session_socket.dart',
    first: 12,
    last: 14,
  ),
);

/// kestrel's Code with [file] among its files, and [note] on it with your
/// words.
FakeBackend notedBackend(FilesFile file, ChatThread note) => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  files: [...CodeFiles.files, file],
  notes: [note],
  said: {
    note.id: <ThreadItem>[
      YourMessage(
        id: 'thread:${note.id.value}:y1',
        at: note.openedAt,
        text: 'Say the socket lives in the session folder.',
      ),
    ],
  },
);

/// Opens Design pages on the phone, its Threads sheet, and taps [note]'s
/// file and lines, [named] as its card names them.
Future<void> goFromThreads(
  WidgetTester tester,
  ChatThread note,
  String named,
) async {
  await showChat(tester, CodeWork.designPages.id);
  await letPageSettle(tester);
  await tester.tap(doorTo(PanelKind.threads));
  await letPageSettle(tester);
  await goFromCard(tester, note, named);
}

/// Taps [note]'s file and lines in the chat's Threads that show, [named] as
/// its card names them.
Future<void> goFromCard(
  WidgetTester tester,
  ChatThread note,
  String named,
) async {
  await tester.tap(
    find.descendant(of: onFileOf(note), matching: find.text(named)),
  );
  await letPageSettle(tester);
  await letPageSettle(tester);
}

void main() {
  group(
    "Given kestrel's Files on the phone holding README.md, a Markdown file, and your note on its lines 12 to 14, a thread of Design pages',",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = notedBackend(readme, readmeNote);
        web = FakePageWeb();
      });

      testWidgets(
        "when the note's README.md:12-14 is tapped in Design pages' Threads, "
        'then README.md reads drawn, its page taken to the block of lines 12 to 14 and that block ringed (A340).',
        (tester) async {
          await startOnKestrelPhone(tester, backend, web: web);

          await goFromThreads(tester, readmeNote, 'README.md:12-14');

          expect(
            (
              drawn: inFileScreen(find.byType(FilesPageView)).evaluate().length,
              went: web.shown.wentToLines.lastOrNull,
              ringed: web.shown.layers.lastOrNull?.ringLines,
            ),
            (
              drawn: 1,
              went: (first: 12, last: 14),
              ringed: (first: 12, last: 14),
            ),
          );
        },
      );

      testWidgets(
        "when README.md is tapped in the tree, Threads in its bar, and the note's row in the sheet's list, "
        'then its page is taken to the block of lines 12 to 14 in the room above the sheet, with room as tall as the sheet under its end, and that block ringed (A340).',
        (tester) async {
          await showFilesOnPhone(tester, backend, web: web);
          await openInTree(tester, ['README.md']);
          await tapThenSettle(tester, inFileScreen(findTip('Threads')));

          await tapThenSettle(tester, fileThreadRow(readmeNote.topic));
          await letPageSettle(tester);

          // What the page's script does with them, the block above the
          // sheet near the page's end too: page_lines_script_test.dart.
          final sheet = web.shown.wentTo.lastOrNull?.covered ?? 0;
          expect(
            (
              went: web.shown.wentToLines.lastOrNull,
              aboveSheet: sheet > 0,
              underEnd: web.shown.layers.lastOrNull?.under,
              ringed: web.shown.layers.lastOrNull?.ringLines,
            ),
            (
              went: (first: 12, last: 14),
              aboveSheet: true,
              underEnd: sheet,
              ringed: (first: 12, last: 14),
            ),
          );
        },
      );

      testWidgets(
        'when README.md is tapped in the tree, Threads in its bar, and Threads again, '
        'then its page keeps no room under its end, the sheet gone (A340).',
        (tester) async {
          await showFilesOnPhone(tester, backend, web: web);
          await openInTree(tester, ['README.md']);
          await tapThenSettle(tester, inFileScreen(findTip('Threads')));
          await letPageSettle(tester);

          await tapThenSettle(tester, inFileScreen(findTip('Threads')));
          await letPageSettle(tester);

          expect(web.shown.layers.lastOrNull?.under, 0);
        },
      );

      testWidgets('when README.md is tapped in the tree, '
          'then its page goes nowhere and rings no block (A340).', (
        tester,
      ) async {
        await showFilesOnPhone(tester, backend, web: web);

        await openInTree(tester, ['README.md']);

        expect(
          (
            went: web.shown.wentToLines.length,
            ringed: web.shown.layers.lastOrNull?.ringLines,
          ),
          (went: 0, ringed: null),
        );
      });
    },
  );

  testWidgets(
    "Given kestrel's Files on the phone holding README.md, a Markdown file, your note on its lines 12 to 14, a thread of Design pages', "
    "and README.md's lines shown at its line 81, as a found line's go shows them, Threads in its bar tapped, "
    "when the note's row is picked in the sheet's list, "
    'then its line 81 stands where it stood, and no page loads (A340).',
    (tester) async {
      final web = FakePageWeb();
      await showFilesOnPhone(
        tester,
        notedBackend(readme, readmeNote),
        web: web,
      );
      await findInFiles(tester, sessionsEnd);
      await tester.tap(find.widgetWithText(FilesRow, sessionsEnd));
      await letPageSettle(tester);
      await tapThenSettle(tester, inFileScreen(findTip('Threads')));

      final stood = tester.getTopLeft(
        inFileScreen(lineTextReading(sessionsEnd)),
      );

      await tapThenSettle(tester, fileThreadRow(readmeNote.topic));

      expect(
        (
          line81: tester.getTopLeft(inFileScreen(lineTextReading(sessionsEnd))),
          pages: web.surfaces.length,
        ),
        (line81: stood, pages: 0),
      );
    },
  );

  testWidgets(
    "Given kestrel's Files on the phone holding lib/src/session_socket.dart, a Dart file, and your note on its lines 12 to 14, a thread of Design pages', "
    "when the note's lib/src/session_socket.dart:12-14 is tapped in Design pages' Threads, "
    'then the file reads as code, its line 12 in view, and no page loads (A340).',
    (tester) async {
      final web = FakePageWeb();
      await startOnKestrelPhone(
        tester,
        notedBackend(sessionSocket, socketNote),
        web: web,
      );

      await goFromThreads(
        tester,
        socketNote,
        'lib/src/session_socket.dart:12-14',
      );

      expect(
        (
          code: inFileScreen(find.byType(ReviewPhoneCode)).evaluate().length,
          line12: inFileScreen(
            lineTextReading(socketOf),
          ).hitTestable().evaluate().length,
          pages: web.surfaces.length,
        ),
        (code: 1, line12: 1, pages: 0),
      );
    },
  );
}
