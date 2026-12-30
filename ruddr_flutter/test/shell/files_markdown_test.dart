import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/rendering.dart' show RenderBox, RenderParagraph;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/files.dart';
import 'package:ruddr_flutter/src/model/markdown_edits.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show AgentMessage;
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadCard;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PanelKind, sidePanelProvider;
import 'package:ruddr_flutter/src/shell/files_state.dart'
    show FilesOf, FilesPlaces, filesPlaceProvider;
import 'package:ruddr_flutter/src/shell/page_edit.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show ThreadsToggle, marginHead;
import 'package:ruddr_flutter/src/shell/rail_state.dart'
    show ProjectPage, openPageProvider;
import 'package:ruddr_flutter/src/shell/read_selection.dart'
    show noteWordsLabel;
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;
import 'package:ruddr_flutter/src/widgets/chips.dart' show Tabs;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart'
    show QuietScrollbar;

import '../support/app.dart' show FakeFrame, deliver, mouseIn, showChat;
import '../support/calls.dart' show containerOf;
import '../support/descendant.dart';
import '../support/files_fixtures.dart';
import '../support/fixtures.dart' show Projects;
import '../support/noted_lines.dart' show notToldYet;
import '../support/pages.dart';
import '../support/read_page.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/selection.dart' show inBar;
import '../support/semantics.dart';
import '../support/thread_on_file.dart' show onFileOf;
import '../support/threads.dart' show iconNamed;
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor, showDoorsFiles;
import 'margin_rules_test.dart' show clickAt;
import 'page_one_margin_test.dart' show turnWheelOver;

// A Markdown file in Files (docs.md, *A Markdown file in Files*; design
// page 73's #files-b to #files-d; A269): it opens as its page draws it, its
// lines in Markdown, edited and saved as a page is, written in the folder
// picked; and code shows no switch (BRIEF §3). The app draws it as it reads
// (A756); the page it's edited in is the stand-in's, as A268's tests have it.

/// Where Files shows threads.md's first and second texts, as the server
/// draws them.
final firstDrawn = Uri.parse(
  'http://page.test/f0/v1/docs/features/threads.md.html',
);
final secondDrawn = Uri.parse(
  'http://page.test/f0/v2/docs/features/threads.md.html',
);

/// threads.md's title, line 1, and its paragraph, line 3, as they stand,
/// and the paragraph as you write it.
const title = "# A chat's threads";
const paragraph = 'A thread starts from a message, or from nothing.';
const firstItem = '- The chat shows its line alone.';
const yourParagraph =
    'A thread starts from a message, or from nothing, its title optional.';

/// threads.md, as kestrel holds it.
final threadsDoc = CodeFiles.markdown(
  CodeFiles.threadsDoc,
  CodeFiles.threadsDocText,
);

/// threads.md as kestrel-optimizer holds it: titled apart, its paragraph
/// at line 3 as in kestrel.
const optimizerDocText =
    "# A chat's threads, measured\n"
    '\n'
    'A thread starts from a message, or from nothing.\n';
final optimizerDoc = CodeFiles.markdown(
  CodeFiles.threadsDoc,
  optimizerDocText,
  worktree: CodeFiles.optimizer,
);

/// threads.md as a short draft, its First and Second paragraphs at lines 3
/// and 5; and as its agent writes it, a New paragraph before them.
final draftDoc = CodeFiles.markdown(
  CodeFiles.threadsDoc,
  '# Draft\n\nFirst paragraph.\n\nSecond paragraph.\n',
);
final writtenDraftDoc = CodeFiles.markdown(
  CodeFiles.threadsDoc,
  '# Draft\n\nNew paragraph.\n\nFirst paragraph.\n\nSecond paragraph.\n',
);

/// The server's drawing of [file] as its page, as the stand-in draws it.
Future<String> drawingOf(FilesFile file) => FakeBackend(
  files: [file],
).filesPage(Projects.kestrel.id, file.worktree, file.path);

/// Your note on threads.md's line 3, a thread of Design pages', which
/// works in kestrel.
final docNote = ChatThread(
  id: const ChatThreadId(61),
  chat: CodeWork.designPages.id,
  number: 4,
  topic: 'Say the title is optional',
  openedAt: DateTime(2026, 11, 19, 15, 41),
  lastAt: DateTime(2026, 11, 19, 15, 41),
  yoursIn: true,
  lines: (
    folder: CodeFiles.kestrel,
    path: CodeFiles.threadsDoc,
    first: 3,
    last: 3,
  ),
);

/// Your note on threads.md's line 6, its list's second item, a thread of
/// Design pages', as one made in Markdown is.
final itemNote = ChatThread(
  id: const ChatThreadId(62),
  chat: CodeWork.designPages.id,
  number: 5,
  topic: 'Say where the answer lands',
  openedAt: DateTime(2026, 11, 19, 15, 52),
  lastAt: DateTime(2026, 11, 19, 15, 52),
  yoursIn: true,
  lines: (
    folder: CodeFiles.kestrel,
    path: CodeFiles.threadsDoc,
    first: 6,
    last: 6,
  ),
);

/// Design pages' answer in your note on threads.md's line 3, longer than
/// its card stands folded, and the one that comes after it.
final longDocAnswer = AgentMessage(
  id: 'long-doc-answer',
  at: DateTime(2026, 11, 19, 15, 42),
  text: [
    for (var line = 1; line <= 35; line++) 'Paragraph $line of the answer.',
  ].join('\n\n'),
);
final docAnswer = AgentMessage(
  id: 'doc-answer',
  at: DateTime(2026, 11, 19, 15, 43),
  text: 'I said the title is optional.',
);

/// threads.md's words under a name so long that a docked panel, at its drawn
/// width, holds it beside ⋯ alone, and at its least cuts it; your note on
/// its line 3; and its second drawing.
const longName = 'how-a-thread-starts-and-where-its-answers-land.md';
final longNamedDoc = CodeFiles.markdown(
  'docs/features/$longName',
  CodeFiles.threadsDocText,
);
final longNamedNote = ChatThread(
  id: docNote.id,
  chat: docNote.chat,
  number: docNote.number,
  topic: docNote.topic,
  openedAt: docNote.openedAt,
  lastAt: docNote.lastAt,
  yoursIn: true,
  lines: (
    folder: CodeFiles.kestrel,
    path: longNamedDoc.path,
    first: 3,
    last: 3,
  ),
);
final longNamedSecondDrawn = Uri.parse(
  'http://page.test/f0/v2/${longNamedDoc.path}.html',
);

/// Its list's two items, as its page reads them.
const firstItemReads = 'The chat shows its line alone.';
const secondItemReads = "The agent's answer lands in the thread.";

/// threads.md as a page of 120 berths, far more than a window shows, and as its
/// agent writes a New paragraph over the first of them.
final berthsDoc = CodeFiles.markdown(CodeFiles.threadsDoc, berthsTo(120));
final writtenBerthsDoc = CodeFiles.markdown(
  CodeFiles.threadsDoc,
  'New paragraph.\n\n${berthsTo(120)}',
);

/// Your note on the [n]th berth of it, a thread of Design pages'.
ChatThread berthNote(int n) => ChatThread(
  id: ChatThreadId(600 + n),
  chat: CodeWork.designPages.id,
  number: n,
  topic: 'Say when berth $n is free',
  openedAt: DateTime(2026, 11, 19, 15, 41),
  lastAt: DateTime(2026, 11, 19, 15, 41),
  yoursIn: true,
  lines: (
    folder: CodeFiles.kestrel,
    path: CodeFiles.threadsDoc,
    first: 2 * n - 1,
    last: 2 * n - 1,
  ),
);

/// Where threads.md's list's second item stands in the window of the page it's
/// edited in, as that page tells it.
const itemBlock = Rect.fromLTWH(48, 214, 684, 23);

/// Where the page Files' file is edited in stands in the window, under its file's
/// head: its top, in the window's points, whatever the app's zoom, as the page
/// draws at 100% outside it.
double pageTopIn(WidgetTester tester) => tester
    .renderObject<RenderBox>(inFilesCode(find.bySemanticsLabel('The page')))
    .localToGlobal(Offset.zero)
    .dy;

/// Threads in Files' head, over a Markdown file and its margin.
Finder get threadsToggle => inFilesCode(find.byType(ThreadsToggle));

/// kestrel's Code's Files' place.
FilesPlaces kestrelFilesPlace(WidgetTester tester) => containerOf(
  tester,
).read(filesPlaceProvider(FilesOf(Projects.kestrel.id)).notifier);

/// The card of the thread [note] in Files' margin.
Finder cardOf(ChatThread note) => find.byWidgetPredicate(
  (widget) => widget is ThreadCard && widget.thread.id == note.id,
);

/// Brief's Code door's Files' place, in kestrel, where Brief works.
final doorsFilesPlace = filesPlaceProvider(
  FilesOf(Projects.kestrel.id, chat: CodeWork.brief.id),
);

/// Opens [longNamedDoc] in Brief's Code door's Files, docked, [panel] wide,
/// in a window [window] wide, on [backend], its pages drawn on [web].
Future<void> openInDocked(
  WidgetTester tester,
  FakeBackend backend,
  FakePageWeb web, {
  required Size window,
  required double panel,
}) async {
  await startOnKestrel(
    tester,
    backend,
    web: web,
    frame: FakeFrame(sideWidths: SideWidths(panel: panel)),
  );
  setWindowSize(tester, window);
  await openCodeDoor(tester, CodeWork.brief.id);
  await showDoorsFiles(tester);
  containerOf(
    tester,
  ).read(doorsFilesPlace.notifier).openFile(longNamedDoc.path);
  await letPageSettle(tester);
}

/// ⋯ in Files' file's head.
Finder get headMore => inFilesCode(iconNamed('More'));

/// What a screen reader hears of the dot ⋯ carries while your changes
/// wait in it.
const changesWaitInMore = 'Your changes wait in More';

/// Chooses Edit from the file's head's ⋯, where its switch folded, clicks
/// the block of lines [first] to [last], types [words] in it and presses
/// Esc, and waits out what each moves.
Future<void> changeBlockFromMore(
  WidgetTester tester,
  FakePageWeb web,
  int first,
  int last,
  String words,
) async {
  await tester.tap(headMore);
  await letPageSettle(tester);
  await tester.tap(find.text('Edit'));
  await letPageSettle(tester);
  web.shown.clickBlock(first, last);
  await letPageSettle(tester);
  web.shown
    ..typeInBlock(words)
    ..escapeBlock();
  await letPageSettle(tester);
}

/// Writes [words] in the new note's box and sends them, and lets it
/// settle.
Future<void> sendNote(WidgetTester tester, String words) async {
  await tester.enterText(newNoteBox, words);
  await tester.pump();
  await tester.tap(
    find.descendant(of: newNoteCard, matching: find.bySemanticsLabel('Send')),
  );
  await letPageSettle(tester);
}

/// [text] in Files' file's head, as its switch and its changes say it.
Finder inHead(String text) => inFilesCode(find.text(text));

/// Where Files' file's head stands, over its code, or a Markdown file's
/// page and its margin.
Rect fileHeadIn(WidgetTester tester) {
  final code = tester.getRect(filesCode);
  return Rect.fromLTWH(code.left, code.top, code.width, marginHead);
}

/// The tab the file's switch has raised.
PageMode raisedMode(WidgetTester tester) => tester
    .widget<Tabs<PageMode>>(inFilesCode(find.byType(Tabs<PageMode>)))
    .chosen;

/// In Edit, the block at lines [first] to [last] clicked open on [web]'s
/// page, [words] typed in it and Esc pressed.
Future<void> changeBlock(
  WidgetTester tester,
  FakePageWeb web,
  int first,
  int last,
  String words,
) async {
  await chooseMode(tester, 'Edit');
  web.shown.clickBlock(first, last);
  await letPageSettle(tester);
  web.shown
    ..typeInBlock(words)
    ..escapeBlock();
  await letPageSettle(tester);
}

/// Shows [chat]'s Threads and clicks the file link [link] on [note]'s card
/// there, as you follow it from the chat.
Future<void> followFromThreads(
  WidgetTester tester, {
  required ChatId chat,
  required ChatThread note,
  required String link,
}) async {
  await showChat(tester, chat);
  await tester.tap(doorTo(PanelKind.threads));
  await letPageSettle(tester);
  await tester.tap(
    find.descendant(of: onFileOf(note), matching: find.text(link)),
  );
  await letPageSettle(tester);
  await letPageSettle(tester);
}

/// Presses Save and lets frames come until its toast shows.
Future<void> saveUntilToast(WidgetTester tester) async {
  await tester.tap(inHead('Save'));
  for (var frame = 0; find.text('Saved').evaluate().isEmpty; frame++) {
    if (frame == 6) throw StateError('no toast after Save');
    await tester.pump();
  }
}

/// kestrel's Files holding [files] beside its code, with [notes] on their
/// lines.
FakeBackend filesBackend(
  List<FilesFile> files, {
  List<ChatThread> notes = const [],
}) => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  files: [...CodeFiles.files, ...files],
  notes: notes,
);

void main() {
  readsSemantics();

  group('Given kestrel\'s Files holding docs/features/threads.md, a Markdown file,', () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = filesBackend([threadsDoc]);
      web = FakePageWeb();
    });

    testWidgets(
      'when it opens, '
      'then the app draws its page from its text, with no web view (A269; #files-b; A756).',
      (tester) async {
        await showFilesOn(tester, backend, web);

        await openFileInFiles(tester, CodeFiles.threadsDoc);

        expect(
          (
            paragraph: readBlock(paragraph).evaluate().length,
            webViews: web.surfaces.length,
          ),
          (paragraph: 1, webViews: 0),
        );
      },
    );

    testWidgets(
      'when it opens, '
      'then its switch has Read raised, and its lines stand in no code view (A269; #files-b).',
      (tester) async {
        await showFilesOn(tester, backend, web);

        await openFileInFiles(tester, CodeFiles.threadsDoc);

        expect(
          (raisedMode(tester), filesLineText(title).evaluate().length),
          (PageMode.read, 0),
        );
      },
    );

    testWidgets('when Markdown is chosen, '
        'then its lines show in the code view (A269; #files-c).', (
      tester,
    ) async {
      await showFilesOn(tester, backend, web);
      await openFileInFiles(tester, CodeFiles.threadsDoc);

      await chooseMode(tester, 'Markdown');

      expect(
        [title, paragraph].map((line) => filesLineText(line).evaluate().length),
        [1, 1],
      );
    });

    testWidgets(
      'when its paragraph, line 3, is clicked in Edit, your words typed in it and Esc pressed, '
      'then its head counts 1 change, with Discard and Save (A269; #files-d).',
      (tester) async {
        await showFilesOn(tester, backend, web);
        await openFileInFiles(tester, CodeFiles.threadsDoc);

        await changeBlock(tester, web, 3, 3, yourParagraph);

        expect(
          [
            '1 change',
            'Discard',
            'Save',
          ].map((text) => inHead(text).evaluate().length),
          [1, 1, 1],
        );
      },
    );

    testWidgets(
      'when its paragraph is changed in Edit and Save pressed, '
      "then a toast says Saved, and that Design pages' agent, the one working in kestrel, is told what changed (A269's answer 1).",
      (tester) async {
        await showFilesOn(tester, backend, web);
        await openFileInFiles(tester, CodeFiles.threadsDoc);
        await changeBlock(tester, web, 3, 3, yourParagraph);

        await saveUntilToast(tester);

        expect(
          find.text("· Design pages's agent is told what changed"),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when its paragraph is changed in Edit and Save pressed, '
      'then Files reads it again, and its view loads the text written as its next version, the head counting no change (A269; #files-d).',
      (tester) async {
        await showFilesOn(tester, backend, web);
        await openFileInFiles(tester, CodeFiles.threadsDoc);
        await changeBlock(tester, web, 3, 3, yourParagraph);

        await saveUntilToast(tester);
        await letPageSettle(tester);

        expect(
          [web.shown.loads, inHead('1 change').evaluate().length],
          [
            [secondDrawn],
            0,
          ],
        );
      },
    );

    testWidgets(
      'when its paragraph is changed in Edit, another file opened, then threads.md again, '
      'then its head still counts 1 change, your words kept with its page (A269; A268).',
      (tester) async {
        await showFilesOn(tester, backend, web);
        await openFileInFiles(tester, CodeFiles.threadsDoc);
        await changeBlock(tester, web, 3, 3, yourParagraph);

        await openFileInFiles(tester, CodeFiles.gateway);
        await openFileInFiles(tester, CodeFiles.threadsDoc);

        expect(inHead('1 change'), findsOneWidget);
      },
    );

    testWidgets(
      'when its paragraph is changed in Edit, then Markdown chosen, '
      "then the code view shows line 3 as it stands, and the head keeps 1 change, with Discard and Save (A269's answer 3).",
      (tester) async {
        await showFilesOn(tester, backend, web);
        await openFileInFiles(tester, CodeFiles.threadsDoc);
        await changeBlock(tester, web, 3, 3, yourParagraph);

        await chooseMode(tester, 'Markdown');

        expect(
          [
            filesLineText(paragraph),
            inHead('1 change'),
            inHead('Discard'),
            inHead('Save'),
          ].map((found) => found.evaluate().length),
          [1, 1, 1, 1],
        );
      },
    );
  });

  group(
    "Given threads.md in kestrel's Files, its agent having changed its line 3 since you opened it,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = filesBackend([threadsDoc])..refusesSaves = {(from: 3, to: 3)};
        web = FakePageWeb()..blocks[3] = (first: 3, last: 3);
      });

      testWidgets(
        'when its paragraph, line 3, is changed in Edit and Save pressed, '
        "then its head says it changed since you opened it (A269's answer 2).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          await openFileInFiles(tester, CodeFiles.threadsDoc);
          await changeBlock(tester, web, 3, 3, yourParagraph);

          await tester.tap(inHead('Save'));
          await letPageSettle(tester);

          expect(inHead('Changed since you opened it'), findsOneWidget);
        },
      );

      testWidgets(
        'when its paragraph, line 3, is changed in Edit and Save pressed, '
        "then line 3 opens again with your words (A269's answer 2; docs.md, Build notes).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          await openFileInFiles(tester, CodeFiles.threadsDoc);
          await changeBlock(tester, web, 3, 3, yourParagraph);

          await tester.tap(inHead('Save'));
          await letPageSettle(tester);

          expect(web.shown.open?.text, yourParagraph);
        },
      );

      testWidgets(
        'when its paragraph, line 3, is changed in Edit, then Markdown chosen and Save pressed, '
        "then Edit is raised again, line 3 open with your words (A269's answers 2 and 3; round 1's finding 2).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          await openFileInFiles(tester, CodeFiles.threadsDoc);
          await changeBlock(tester, web, 3, 3, yourParagraph);
          await chooseMode(tester, 'Markdown');

          await tester.tap(inHead('Save'));
          await letPageSettle(tester);

          expect(
            (raisedMode(tester), web.shown.open?.text),
            (PageMode.edit, yourParagraph),
          );
        },
      );
    },
  );

  testWidgets(
    "Given threads.md in kestrel and in kestrel-optimizer, titled apart, in kestrel's Files, "
    'when kestrel-optimizer is picked, its threads.md opened, its paragraph changed in Edit and Save pressed, '
    "then kestrel-optimizer's file is saved, the folder picked, on its text as it opened, with your line 3 (A269; round 1's finding 4).",
    (tester) async {
      final web = FakePageWeb();
      final backend = filesBackend([threadsDoc, optimizerDoc]);
      await showFilesOn(tester, backend, web);

      await tester.tap(worktreeChip);
      await letPageSettle(tester);
      await tester.tap(find.text('kestrel-optimizer'));
      await letPageSettle(tester);
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await changeBlock(tester, web, 3, 3, yourParagraph);
      await saveUntilToast(tester);

      expect(
        [
          for (final (:worktree, :path, :opened, :changes)
              in backend.filesSaves)
            [worktree, path, opened, changes],
        ],
        [
          [
            CodeFiles.optimizer,
            CodeFiles.threadsDoc,
            optimizerDocText,
            const [
              MarkdownEdit(from: 3, to: 3, lines: [yourParagraph]),
            ],
          ],
        ],
      );
    },
  );

  testWidgets(
    "Given threads.md in kestrel's Files, Design pages working in kestrel as it opens, "
    'when Brief writes in kestrel, then its paragraph is changed in Edit and Save pressed, '
    "then the toast names Brief's agent, the one working there as the save writes it, which the server tells (A269's answer 1; round 1's finding 3).",
    (tester) async {
      final web = FakePageWeb();
      final backend = filesBackend([threadsDoc]);
      await showFilesOn(tester, backend, web);
      await openFileInFiles(tester, CodeFiles.threadsDoc);

      backend.tellWorktrees(Projects.kestrel.id, [
        for (final worktree in CodeFiles.worktrees)
          worktree.path == CodeFiles.kestrel
              ? FilesWorktree(
                  path: worktree.path,
                  name: worktree.name,
                  branch: worktree.branch,
                  main: true,
                  chats: [CodeWork.brief.id, CodeWork.designPages.id],
                  answers: CodeWork.brief.id,
                )
              : worktree,
      ]);
      await changeBlock(tester, web, 3, 3, yourParagraph);
      await saveUntilToast(tester);
      await tester.pump();

      expect(find.text("· Brief's agent is told what changed"), findsOneWidget);
    },
  );

  testWidgets(
    "Given kestrel, where Design pages wrote last, and its threads.md, which Optimizer last wrote, "
    'when its paragraph is changed in Edit and Save pressed, '
    "then the toast names Optimizer's agent, the one the server tells.",
    (tester) async {
      final web = FakePageWeb();
      final backend = filesBackend([threadsDoc])
        ..filesWriters[(CodeFiles.kestrel, CodeFiles.threadsDoc)] =
            CodeWork.optimizer.id;
      await showFilesOn(tester, backend, web);
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await changeBlock(tester, web, 3, 3, yourParagraph);

      await saveUntilToast(tester);

      expect(
        find.text("· Optimizer's agent is told what changed"),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given threads.md in kestrel's Files, in a worktree no chat works in, "
    'when its paragraph is changed in Edit and Save pressed, '
    "then the toast says Saved alone (A269's answer 1).",
    (tester) async {
      final web = FakePageWeb();
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: [
          for (final worktree in CodeFiles.worktrees)
            worktree.path == CodeFiles.kestrel
                ? FilesWorktree(
                    path: worktree.path,
                    name: worktree.name,
                    branch: worktree.branch,
                    main: true,
                  )
                : worktree,
        ],
        files: [...CodeFiles.files, threadsDoc],
      );
      await showFilesOn(tester, backend, web);
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await changeBlock(tester, web, 3, 3, yourParagraph);

      await saveUntilToast(tester);

      expect(find.textContaining('is told what changed'), findsNothing);
    },
  );

  group(
    "Given threads.md in kestrel's Files with your note on its line 3, a thread of Design pages',",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = filesBackend([threadsDoc], notes: [docNote]);
        web = FakePageWeb();
      });

      testWidgets(
        'when it opens, '
        "then it reads, the margin standing beside its page with the thread's card (A301).",
        (tester) async {
          await showFilesOn(tester, backend, web);

          await openFileInFiles(tester, CodeFiles.threadsDoc);

          expect(
            (
              raisedMode(tester),
              filesMargin.evaluate().length,
              noteCard.evaluate().length,
            ),
            (PageMode.read, 1, 1),
          );
        },
      );

      testWidgets(
        'when it opens and Threads in its head is pressed, '
        'then the margin is put away, Threads standing in the head, its 1 thread counted (A301\'s answer 3).',
        (tester) async {
          await showFilesOn(tester, backend, web);
          await openFileInFiles(tester, CodeFiles.threadsDoc);

          await tester.tap(threadsToggle);
          await letPageSettle(tester);

          final toggle = tester.widget<ThreadsToggle>(threadsToggle);
          expect(
            (filesMargin.evaluate().length, toggle.on, toggle.count),
            (0, false, 1),
          );
        },
      );

      testWidgets(
        "when its paragraph is changed in Edit, then the note's link in Design pages' Threads is clicked, "
        "then it reads, its page taken to the block of lines 3 to 3, the margin standing, its head counting 1 change (A301's answer 2; round 4's ruling).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          await openFileInFiles(tester, CodeFiles.threadsDoc);
          await changeBlock(tester, web, 3, 3, yourParagraph);

          await followFromThreads(
            tester,
            chat: CodeWork.designPages.id,
            note: docNote,
            link: 'docs/features/threads.md:3',
          );

          expect(
            (
              mode: raisedMode(tester),
              went: web.shown.wentToLines.lastOrNull,
              margin: filesMargin.evaluate().length,
              changes: inHead('1 change').evaluate().length,
            ),
            (
              mode: PageMode.read,
              went: (first: 3, last: 3),
              margin: 1,
              changes: 1,
            ),
          );
        },
      );

      testWidgets(
        "when its paragraph is changed in Edit, the note's link in Design pages' Threads clicked, then Edit chosen again and its paragraph clicked, "
        "then the paragraph opens with your words, still waiting (A301's answer 2; round 4's ruling).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          await openFileInFiles(tester, CodeFiles.threadsDoc);
          await changeBlock(tester, web, 3, 3, yourParagraph);
          await followFromThreads(
            tester,
            chat: CodeWork.designPages.id,
            note: docNote,
            link: 'docs/features/threads.md:3',
          );

          await chooseMode(tester, 'Edit');
          web.shown.clickBlock(3, 3);
          await letPageSettle(tester);

          expect(
            (
              opens: web.shown.open?.text,
              changes: inHead('1 change').evaluate().length,
            ),
            (opens: yourParagraph, changes: 1),
          );
        },
      );

      testWidgets(
        'when it opens and Threads in its head is pressed twice, '
        "then it still reads, the margin standing beside its page again (A301's answer 3).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          await openFileInFiles(tester, CodeFiles.threadsDoc);

          await tester.tap(threadsToggle);
          await letPageSettle(tester);
          await tester.tap(threadsToggle);
          await letPageSettle(tester);

          expect(
            (raisedMode(tester), filesMargin.evaluate().length),
            (PageMode.read, 1),
          );
        },
      );

      testWidgets(
        "when it opens in the owner's window, 1163.6 × 727.3, and its paragraph is changed in Edit, "
        "then its head holds Threads, 1 change, Save and its switch whole, in that order, over its page and its margin (A301's answer 3).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          setWindowSize(tester, const Size(1163.6, 727.3));
          await openFileInFiles(tester, CodeFiles.threadsDoc);

          await changeBlock(tester, web, 3, 3, yourParagraph);

          final tools = [
            threadsToggle,
            inHead('1 change'),
            inHead('Save'),
            inFilesCode(find.byType(Tabs<PageMode>)),
          ].map(tester.getRect).toList();
          expect(
            (
              inOrder: [
                for (var at = 1; at < tools.length; at++)
                  tools[at].left >= tools[at - 1].right,
              ].every((each) => each),
              inHead: tools.last.right <= tester.getRect(filesCode).right,
              overMargin: tools.last.right > tester.getRect(filesMargin).left,
            ),
            (inOrder: true, inHead: true, overMargin: true),
          );
        },
      );

      testWidgets(
        "when it opens in the owner's window, 1163.6 × 727.3, and its paragraph is changed in Edit, "
        "then its file's name reads from its start, Save and its switch whole in its head (the coordinator, 2026-12-12; page-bar/p1 A).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          setWindowSize(tester, const Size(1163.6, 727.3));
          await openFileInFiles(tester, CodeFiles.threadsDoc);

          await changeBlock(tester, web, 3, 3, yourParagraph);

          final head = fileHeadIn(tester);
          bool wholeIn(Finder finder) {
            final rect = tester.getRect(finder);
            return rect.left >= head.left && rect.right <= head.right;
          }

          expect(
            (
              nameFromStart:
                  tester.getRect(inHead('threads.md')).left >= head.left,
              save: wholeIn(inHead('Save')),
              modes: wholeIn(inFilesCode(find.byType(Tabs<PageMode>))),
            ),
            (nameFromStart: true, save: true, modes: true),
          );
        },
      );

      testWidgets(
        "when it opens in the owner's window, 1163.6 × 727.3, and its paragraph is changed in Edit, "
        "then Threads' words have folded, its folders having given way before them (the coordinator, 2026-12-12; A301's round 2).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          setWindowSize(tester, const Size(1163.6, 727.3));
          await openFileInFiles(tester, CodeFiles.threadsDoc);

          await changeBlock(tester, web, 3, 3, yourParagraph);

          expect(
            (
              threadsWords: inHead('Threads').hitTestable().evaluate().length,
              folders: inHead('features').evaluate().length,
            ),
            (threadsWords: 0, folders: 0),
          );
        },
      );

      testWidgets('when Files is taken to its line 3, as to a found line, '
          "then its lines show, the margin beside them (A269's answer 4).", (
        tester,
      ) async {
        await showFilesOn(tester, backend, web);
        await openFileInFiles(tester, CodeFiles.threadsDoc);

        await openFileInFiles(tester, CodeFiles.gateway);
        await openFileInFilesAt(tester, CodeFiles.threadsDoc, 3);

        expect(
          (
            filesLineText(paragraph).evaluate().length,
            filesMargin.evaluate().length,
          ),
          (1, 1),
        );
      });
    },
  );

  group(
    "Given how-a-thread-starts-and-where-its-answers-land.md, with your note on its line 3, in Brief's Code door's Files, docked in a window of 1440 × 840,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        // kestrel's work, Brief's among it, for its Code door.
        backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [...CodeFiles.files, longNamedDoc],
          notes: [longNamedNote],
          work: CodeWork.rows,
        );
        web = FakePageWeb();
      });

      testWidgets(
        'when it opens, the door at its drawn width, '
        "then its head holds its file's name whole and ⋯ alone, Threads and its switch folded into ⋯, nothing past its end (A301's round 2 answer).",
        (tester) async {
          await openInDocked(
            tester,
            backend,
            web,
            window: const Size(1440, 840),
            panel: SideWidths.drawnPanel,
          );

          final head = fileHeadIn(tester);
          bool inside(Rect rect) =>
              rect.left >= head.left && rect.right <= head.right;
          final name = inHead(longName);
          expect(
            (
              name: inside(tester.getRect(name)),
              nameCut: tester
                  .renderObject<RenderParagraph>(name)
                  .didExceedMaxLines,
              more: inside(tester.getRect(headMore)),
              threads: threadsToggle.evaluate().length,
              modes: inFilesCode(find.byType(Tabs<PageMode>)).evaluate().length,
            ),
            (name: true, nameCut: false, more: true, threads: 0, modes: 0),
          );
        },
      );

      testWidgets(
        "when it opens, the door at its drawn width, and its head's ⋯ is clicked, "
        "then ⋯ holds Threads, then Read, Edit and Markdown, Read checked (A301's round 2 answer).",
        (tester) async {
          await openInDocked(
            tester,
            backend,
            web,
            window: const Size(1440, 840),
            panel: SideWidths.drawnPanel,
          );

          await tester.tap(headMore);
          await letPageSettle(tester);

          expect(
            [
              for (final item in tester.widgetList<MenuItem>(
                find.byType(MenuItem),
              ))
                (item.label, item.chosen),
            ],
            [
              ('Threads', true),
              ('Read', true),
              ('Edit', false),
              ('Markdown', false),
            ],
          );
        },
      );

      testWidgets(
        'when it opens, the door dragged to its least, '
        "then its file's name is cut at its end, reading from its start, ⋯ beside it in its head (A301's round 2 answer).",
        (tester) async {
          await openInDocked(
            tester,
            backend,
            web,
            window: const Size(1440, 840),
            panel: SideWidths.panelLeast,
          );

          final head = fileHeadIn(tester);
          final name = inHead(longName);
          final more = tester.getRect(headMore);
          expect(
            (
              nameCut: tester
                  .renderObject<RenderParagraph>(name)
                  .didExceedMaxLines,
              fromStart: tester.getRect(name).left >= head.left,
              more:
                  more.left >= tester.getRect(name).right &&
                  more.right <= head.right,
            ),
            (nameCut: true, fromStart: true, more: true),
          );
        },
      );

      testWidgets(
        'when it opens, the door dragged to its least, and its paragraph is changed in Edit, chosen from ⋯, '
        "then its changes fold into ⋯ last, its name and ⋯ alone in its head, ⋯ carrying their dot (A301's round 2 answer).",
        (tester) async {
          await openInDocked(
            tester,
            backend,
            web,
            window: const Size(1440, 840),
            panel: SideWidths.panelLeast,
          );

          await changeBlockFromMore(tester, web, 3, 3, yourParagraph);

          final head = fileHeadIn(tester);
          final more = tester.getRect(headMore);
          expect(
            (
              changes: inHead('1 change').evaluate().length,
              more: more.left >= head.left && more.right <= head.right,
              dot: find.bySemanticsLabel(changesWaitInMore).evaluate().length,
            ),
            (changes: 0, more: true, dot: 1),
          );
        },
      );

      testWidgets(
        "when it opens, the door dragged to its least, its paragraph is changed in Edit, chosen from ⋯, and ⋯ is clicked again, "
        "then ⋯ holds 1 change, Discard and Save on the gold first, then Threads, checked as the margin stands, then Read, Edit and Markdown, Edit checked (A301's round 2 answer).",
        (tester) async {
          await openInDocked(
            tester,
            backend,
            web,
            window: const Size(1440, 840),
            panel: SideWidths.panelLeast,
          );
          await changeBlockFromMore(tester, web, 3, 3, yourParagraph);

          await tester.tap(headMore);
          await letPageSettle(tester);

          expect(
            [
              for (final item in tester.widgetList<MenuItem>(
                find.byType(MenuItem),
              ))
                (item.label, chosen: item.chosen, gold: item.gold),
            ],
            [
              ('1 change', chosen: false, gold: false),
              ('Discard', chosen: false, gold: false),
              ('Save', chosen: false, gold: true),
              ('Threads', chosen: true, gold: false),
              ('Read', chosen: false, gold: false),
              ('Edit', chosen: true, gold: false),
              ('Markdown', chosen: false, gold: false),
            ],
          );
        },
      );

      testWidgets(
        "when it opens, the door dragged to its least, its paragraph is changed in Edit, chosen from ⋯, and Save is clicked in ⋯, "
        "then Files reads it again, its view loading the text written as its next version, and ⋯ carries no dot (A301's round 2 answer).",
        (tester) async {
          await openInDocked(
            tester,
            backend,
            web,
            window: const Size(1440, 840),
            panel: SideWidths.panelLeast,
          );
          await changeBlockFromMore(tester, web, 3, 3, yourParagraph);

          await tester.tap(headMore);
          await letPageSettle(tester);
          await tester.tap(find.text('Save'));
          await letPageSettle(tester);
          await letPageSettle(tester);

          expect(
            [
              web.shown.loads,
              find.bySemanticsLabel(changesWaitInMore).evaluate().length,
            ],
            [
              [longNamedSecondDrawn],
              0,
            ],
          );
        },
      );
    },
  );

  group("Given threads.md in Brief's Code door's Files, as it reads,", () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      // kestrel's work, Brief's among it, for its Code door.
      backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: [...CodeFiles.files, threadsDoc],
        work: CodeWork.rows,
      );
      web = FakePageWeb();
    });

    /// Its door wide enough for its file's switch.
    Future<void> openThreadsDoc(WidgetTester tester) async {
      await startOnKestrel(
        tester,
        backend,
        web: web,
        frame: FakeFrame(sideWidths: const SideWidths(panel: 640)),
      );
      setWindowSize(tester, const Size(1440, 840));
      await openCodeDoor(tester, CodeWork.brief.id);
      await showDoorsFiles(tester);
      containerOf(
        tester,
      ).read(doorsFilesPlace.notifier).openFile(CodeFiles.threadsDoc);
      await letPageSettle(tester);
    }

    testWidgets(
      'when Ctrl is held and let go as the mouse rests on its paragraph, '
      'then the paragraph is outlined for as long as it is held, as a page is.',
      (tester) async {
        await openThreadsDoc(tester);
        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(textOfRead(paragraph)));

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await letPageSettle(tester);
        final held = notableOnRead(tester);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await letPageSettle(tester);

        expect(
          (held: held, letGo: notableOnRead(tester)),
          (held: paragraph, letGo: ''),
        );
      },
    );

    testWidgets(
      "when Edit is chosen, Ctrl held and the panel taken to Brief's Find, "
      'then its page is told that Ctrl was let go as it hides, as a page is (A672).',
      (tester) async {
        await openThreadsDoc(tester);
        await chooseMode(tester, 'Edit');

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        containerOf(
          tester,
        ).read(sidePanelProvider.notifier).openFind(CodeWork.brief.id);
        await letPageSettle(tester);

        expect(web.shown.ctrls, [true, false]);
      },
    );
  });

  group(
    "Given threads.md, a page of 120 berths, in Brief's Code door's Files, as it reads, your note on the 60th focused in its margin,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        // kestrel's work, Brief's among it, for its Code door.
        backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [...CodeFiles.files, berthsDoc],
          notes: [berthNote(60)],
          work: CodeWork.rows,
        );
        web = FakePageWeb();
      });

      testWidgets(
        "when the panel's Expand is clicked, "
        "then kestrel's Code's Files reads it, its page taken to the 60th berth, ringed, the thread's card focused (A301's answer 2).",
        (tester) async {
          await startOnKestrel(tester, backend, web: web);
          await openCodeDoor(tester, CodeWork.brief.id);
          await showDoorsFiles(tester);
          containerOf(tester).read(doorsFilesPlace.notifier)
            ..openFile(CodeFiles.threadsDoc)
            ..focus(berthNote(60).id);
          await letPageSettle(tester);

          await tester.tap(find.bySemanticsLabel('Expand'));
          await letPageSettle(tester);

          expect(
            (
              view: containerOf(tester).read(openPageProvider)?.$2,
              mode: raisedMode(tester),
              ringed: ringedOnRead(tester),
              focused: tester.widget<ThreadCard>(noteCard).focused,
            ),
            (
              view: ProjectPage.code,
              mode: PageMode.read,
              ringed: berth(60),
              focused: true,
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given threads.md in kestrel's Files, as it reads, "
    'when its paragraph is Ctrl-clicked, '
    "then a new note's card opens in the margin beside its page, level with the paragraph (A301).",
    (tester) async {
      await showFilesOn(tester, filesBackend([threadsDoc]), FakePageWeb());
      await openFileInFiles(tester, CodeFiles.threadsDoc);

      await clickRead(
        tester,
        paragraph,
        'thread',
        held: LogicalKeyboardKey.controlLeft,
      );

      expect(underRead(tester, newNoteCard, paragraph), 0);
    },
  );

  group(
    "Given threads.md in kestrel's Files, as it reads, its list's first item on line 5 and its second on line 6,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = filesBackend([threadsDoc]);
        web = FakePageWeb();
      });

      testWidgets(
        "when its list's first item is Ctrl-clicked, a note written and sent, and then Markdown chosen, "
        "then the note is on threads.md's line 5, its card level with that line in the code (A301).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          await openFileInFiles(tester, CodeFiles.threadsDoc);

          await clickRead(
            tester,
            firstItemReads,
            'chat',
            held: LogicalKeyboardKey.controlLeft,
          );
          await sendNote(tester, 'Say the title is optional.');
          await chooseMode(tester, 'Markdown');

          expect(
            (
              sent: backend.filesNotes
                  .map((note) => '${note.path} ${note.first}–${note.last}')
                  .join(),
              level:
                  (tester.getTopLeft(noteCard).dy -
                          tester.getTopLeft(filesLineText(firstItem)).dy)
                      .abs()
                      .round(),
            ),
            (sent: '${CodeFiles.threadsDoc} 5–5', level: 0),
          );
        },
      );

      testWidgets(
        "when the Note chip is pressed on words from its list's first item into its second, a note written and sent, and then Markdown chosen, "
        "then the note is on threads.md's lines 5 and 6, its card level with line 5 in the code (A301's answer 1).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          await openFileInFiles(tester, CodeFiles.threadsDoc);

          await dragRead(
            tester,
            block: firstItemReads,
            from: 'line',
            toBlock: secondItemReads,
            to: 'answer',
          );
          await tester.tap(inBar(noteWordsLabel));
          await letPageSettle(tester);
          await sendNote(tester, 'Both say where a thread starts.');
          await chooseMode(tester, 'Markdown');

          expect(
            (
              sent: backend.filesNotes
                  .map((note) => '${note.path} ${note.first}–${note.last}')
                  .join(),
              level:
                  (tester.getTopLeft(noteCard).dy -
                          tester.getTopLeft(filesLineText(firstItem)).dy)
                      .abs()
                      .round(),
            ),
            (sent: '${CodeFiles.threadsDoc} 5–6', level: 0),
          );
        },
      );
    },
  );

  group(
    "Given threads.md, a page of 120 berths, in kestrel's Files, as it reads, its 4th Ctrl-clicked for a new note,",
    () {
      late FakeBackend backend;

      setUp(() => backend = filesBackend([berthsDoc]));

      testWidgets(
        'when the page scrolls 36 points down, the 4th still in sight, '
        "then the new note's card stays level with it (A301's round 1).",
        (tester) async {
          await showFilesOn(tester, backend, FakePageWeb());
          await openFileInFiles(tester, CodeFiles.threadsDoc);
          await clickRead(
            tester,
            berth(4),
            'boat',
            held: LogicalKeyboardKey.controlLeft,
          );

          await readDownTo(tester, 36);

          expect(underRead(tester, newNoteCard, berth(4)), 0);
        },
      );
    },
  );

  group(
    "Given threads.md in kestrel's Files, its paragraph, line 3, made two lines in Edit and not saved, its list's first item, line 5 of the file, standing at line 6 of its page,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = filesBackend([threadsDoc]);
        web = FakePageWeb()..linePlaces[(first: 6, last: 6)] = itemBlock;
      });

      testWidgets(
        'when the item is Ctrl-clicked, a note written and sent, '
        "then the note is on threads.md's line 5, where the item stands in the file (A301's round 1).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          await openFileInFiles(tester, CodeFiles.threadsDoc);
          await changeBlock(
            tester,
            web,
            3,
            3,
            '$paragraph\nIts title optional.',
          );

          web.shown.noteOnLines(6, 6, at: itemBlock);
          await letPageSettle(tester);
          await sendNote(tester, 'Say what the chat shows.');

          expect(
            backend.filesNotes
                .map((note) => '${note.path} ${note.first}–${note.last}')
                .join(),
            '${CodeFiles.threadsDoc} 5–5',
          );
        },
      );
    },
  );

  group(
    "Given threads.md in kestrel's Files with your note on its line 6, its list's second item, which its page names line 7 once its paragraph, line 3, is two lines,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = filesBackend([threadsDoc], notes: [itemNote]);
        web = FakePageWeb()..linePlaces[(first: 7, last: 7)] = itemBlock;
      });

      testWidgets(
        'when its paragraph is made two lines in Edit and not saved, '
        "then the thread's card stands level with that item (A301's round 1).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          await openFileInFiles(tester, CodeFiles.threadsDoc);

          await changeBlock(
            tester,
            web,
            3,
            3,
            '$paragraph\nIts title optional.',
          );

          expect(
            (tester.getTopLeft(noteCard).dy - pageTopIn(tester) - itemBlock.top)
                .abs()
                .round(),
            0,
          );
        },
      );
    },
  );

  group(
    "Given threads.md in kestrel's Files, as it reads, your note on its line 3 focused,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = filesBackend([threadsDoc], notes: [docNote]);
        web = FakePageWeb();
      });

      testWidgets(
        "when Find's line 6 of it is clicked, "
        "then Files shows its lines, Markdown raised, as for a found line (A269's answer 4; A301's round 1).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          await openFileInFiles(tester, CodeFiles.threadsDoc);
          kestrelFilesPlace(tester).focus(docNote.id);
          await letPageSettle(tester);
          await findInFiles(tester, 'lands in the thread');

          await tester.tap(
            find.textContaining("The agent's answer", findRichText: true),
          );
          await letPageSettle(tester);

          expect(raisedMode(tester), PageMode.markdown);
        },
      );
    },
  );

  group(
    "Given threads.md, a page of 120 berths, in kestrel's Files, as it reads, your note on the 14th, by the foot of the page's window, holding Design pages' answer, longer than its card,",
    () {
      final note = berthNote(14);
      late FakeBackend backend;

      setUp(
        () =>
            backend = filesBackend([berthsDoc], notes: [note])
              ..writeToThread(note.id, [longDocAnswer]),
      );

      testWidgets(
        "when its card is clicked as the pointer comes on it, and Design pages' next answer comes in, "
        'then its card stays level with its berth, as tall as it stood (A337).',
        (tester) async {
          await showFilesOn(tester, backend, FakePageWeb());
          await openFileInFiles(tester, CodeFiles.threadsDoc);
          final mouse = await mouseIn(tester);
          await clickAt(tester, mouse, tester.getCenter(cardOf(note)));
          await letPageSettle(tester);
          final stood = tester.getSize(cardOf(note)).height;

          backend.writeToThread(note.id, [docAnswer]);
          await deliver(tester);
          await letPageSettle(tester);

          expect(
            underRead(tester, cardOf(note), berth(14)),
            moreOrLessEquals(0, epsilon: 1),
          );
          expect(
            tester.getSize(cardOf(note)).height,
            greaterThanOrEqualTo(stood),
          );
        },
      );
    },
  );

  group(
    "Given threads.md in kestrel's Files, as it reads, with your note on its line 3, Threads pressed to put its margin away,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = filesBackend([threadsDoc], notes: [docNote]);
        web = FakePageWeb();
      });

      testWidgets(
        "when Files goes to its line 3, your note's card focused, "
        "then the margin stands again, the note's card focused in it (A301's answer 2; round 1).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          await openFileInFiles(tester, CodeFiles.threadsDoc);
          await tester.tap(threadsToggle);
          await letPageSettle(tester);

          kestrelFilesPlace(tester)
            ..openFile(CodeFiles.threadsDoc, line: 3)
            ..focus(docNote.id);
          await letPageSettle(tester);

          expect(
            (
              margin: filesMargin.evaluate().length,
              focused: tester.widget<ThreadCard>(noteCard).focused,
            ),
            (margin: 1, focused: true),
          );
        },
      );
    },
  );

  group(
    "Given threads.md, a page of 120 berths, in kestrel's Files, in the desktop's window at its zoom, read 400 points down, with your notes on the 20th and the 21st, its card pushed down under the 20th's,",
    () {
      final second = berthNote(21);
      late FakeBackend backend;

      setUp(
        () =>
            backend = filesBackend([berthsDoc], notes: [berthNote(20), second]),
      );

      Future<void> readBerths(WidgetTester tester) async {
        await showFilesOn(tester, backend, FakePageWeb(), frame: FakeFrame());
        await openFileInFiles(tester, CodeFiles.threadsDoc);
        await readDownTo(tester, 400);
      }

      testWidgets(
        "when the 21st's card is clicked, "
        "then the 21st stands level with its card, which stayed where it stood (threads.md; A301's rounds 1 and 2).",
        (tester) async {
          await readBerths(tester);
          final stood = tester.getTopLeft(cardOf(second)).dy;
          final mouse = await mouseIn(tester);

          await clickAt(tester, mouse, tester.getCenter(cardOf(second)));
          await letPageSettle(tester);

          expect(
            tester.getTopLeft(cardOf(second)).dy,
            moreOrLessEquals(stood, epsilon: 1),
          );
          expect(
            underRead(tester, cardOf(second), berth(21)),
            moreOrLessEquals(0, epsilon: 1),
          );
        },
      );

      testWidgets(
        "when the wheel turns a notch up over the 21st's card, "
        "then the page scrolls up, as beside a page (threads.md; A301's round 1).",
        (tester) async {
          await readBerths(tester);

          await turnWheelOver(tester, cardOf(second), -40);
          await letPageSettle(tester);

          expect(depthOfRead(tester), lessThan(400));
        },
      );

      testWidgets(
        'when it opens, '
        "then its page shows no scrollbar of its own, the app's standing at the margin's end, as beside a page (L95; A301's round 1).",
        (tester) async {
          await readBerths(tester);

          expect(
            descendant(of: drawnPage, matching: find.byType(QuietScrollbar)),
            findsNothing,
          );
        },
      );
    },
  );

  group(
    "Given threads.md in kestrel's Files with your note on its line 6, its list's second item, as made in Markdown,",
    () {
      late FakeBackend backend;

      setUp(() => backend = filesBackend([threadsDoc], notes: [itemNote]));

      testWidgets(
        'when it opens, as it reads, '
        "then the thread's card stands in the margin level with that item (A301).",
        (tester) async {
          await showFilesOn(tester, backend, FakePageWeb());

          await openFileInFiles(tester, CodeFiles.threadsDoc);

          expect(underRead(tester, noteCard, secondItemReads), 0);
        },
      );
    },
  );

  group(
    "Given threads.md in kestrel's Files, its First and Second paragraphs at lines 3 and 5,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;
      late String drawnFirst;
      late String drawnWritten;

      setUp(() async {
        backend = filesBackend([draftDoc]);
        web = FakePageWeb();
        drawnFirst = await drawingOf(draftDoc);
        drawnWritten = await drawingOf(writtenDraftDoc);
      });

      testWidgets(
        'when it opens and its First paragraph is changed in Edit, its agent then writes a New paragraph before it, '
        'and Discard is pressed and line 3 clicked in Edit, '
        "then its view shows its drawing as it opened, and line 3 opens its First paragraph (round 1's finding 1).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          await openFileInFiles(tester, CodeFiles.threadsDoc);
          await changeBlock(tester, web, 3, 3, 'Temporary edit.');

          backend
            ..filesToldAfter = notToldYet
            ..tellFile(writtenDraftDoc);
          await tester.tap(inHead('Discard'));
          await letPageSettle(tester);
          web.shown.clickBlock(3, 3);
          await letPageSettle(tester);

          expect(
            (
              drawn: web.fileDrawnAt(web.shown.loads.last),
              opens: web.shown.open?.text,
            ),
            (drawn: drawnFirst, opens: 'First paragraph.'),
          );
        },
      );

      testWidgets(
        'when its agent writes a New paragraph before its First as the server draws it, then it opens and line 5 is clicked in Edit, '
        "then its view shows the drawing of the text written, and line 5 opens its First paragraph (round 1's finding 1).",
        (tester) async {
          await showFilesOn(tester, backend, web);

          backend.filesWrittenAsDrawn[(
                CodeFiles.kestrel,
                CodeFiles.threadsDoc,
              )] =
              writtenDraftDoc;
          await openFileInFiles(tester, CodeFiles.threadsDoc);
          await chooseMode(tester, 'Edit');
          web.shown.clickBlock(5, 5);
          await letPageSettle(tester);

          expect(
            (
              drawn: web.fileDrawnAt(web.shown.loads.last),
              opens: web.shown.open?.text,
            ),
            (drawn: drawnWritten, opens: 'First paragraph.'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given threads.md in kestrel's Files, its First and Second paragraphs at lines 3 and 5, its agent writing a New paragraph before its First as the server draws it, "
    'when it opens, Edit is chosen, and then Markdown, '
    "then the code view shows the New paragraph, the text its page draws (round 2's flag).",
    (tester) async {
      final web = FakePageWeb();
      final backend = filesBackend([draftDoc]);
      backend.filesWrittenAsDrawn[(CodeFiles.kestrel, CodeFiles.threadsDoc)] =
          writtenDraftDoc;
      await showFilesOn(tester, backend, web);

      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await chooseMode(tester, 'Edit');
      await chooseMode(tester, 'Markdown');

      expect(filesLineText('New paragraph.'), findsOneWidget);
    },
  );

  group(
    "Given threads.md in kestrel's Files, its First paragraph at line 3, which a save of yours there is refused,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = filesBackend([draftDoc])..refusesSaves = {(from: 3, to: 3)};
        web = FakePageWeb()..blocks[3] = (first: 3, last: 3);
      });

      testWidgets(
        'when its First paragraph is changed in Edit, its agent then rewrites it, Save pressed in Markdown and Markdown chosen again, '
        "then the code view shows its agent's line 3, as the file stands (A269's answer 3; round 2's finding).",
        (tester) async {
          await showFilesOn(tester, backend, web);
          await openFileInFiles(tester, CodeFiles.threadsDoc);
          await changeBlock(tester, web, 3, 3, 'Your rewrite.');

          backend.tellFile(
            CodeFiles.markdown(
              CodeFiles.threadsDoc,
              '# Draft\n\nIts agent rewrote it.\n\nSecond paragraph.\n',
            ),
          );
          await chooseMode(tester, 'Markdown');
          await tester.tap(inHead('Save'));
          await letPageSettle(tester);
          await chooseMode(tester, 'Markdown');

          expect(filesLineText('Its agent rewrote it.'), findsOneWidget);
        },
      );
    },
  );

  testWidgets("Given kestrel's Files, "
      'when socket_path.dart, its code, opens, '
      'then its head shows none of Read, Edit and Markdown (A269; BRIEF §3).', (
    tester,
  ) async {
    await showFilesOn(tester, filesBackend(const []), FakePageWeb());

    await openFileInFiles(tester, CodeFiles.socketPath);

    expect(
      [
        'Read',
        'Edit',
        'Markdown',
      ].map((mode) => inHead(mode).evaluate().length),
      [0, 0, 0],
    );
  });
}
