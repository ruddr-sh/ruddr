import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/files.dart';
import 'package:ruddr_flutter/src/model/markdown_edits.dart';
import 'package:ruddr_flutter/src/shell/page_edit.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart' show Tabs;

import '../support/files_fixtures.dart';
import '../support/fixtures.dart' show Projects;
import '../support/pages.dart';
import '../support/work_fixtures.dart';

// A Markdown file in Files (docs.md, *A Markdown file in Files*; design
// page 73's #files-b to #files-d; A269): it opens as its page draws it, its
// lines in Markdown, edited and saved as a page is, written in the folder
// picked; and code shows no switch (BRIEF §3). The page itself is the
// stand-in's, as A268's tests have it.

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
const yourParagraph =
    'A thread starts from a message, or from nothing, its title optional.';

/// threads.md, as herdr holds it.
final threadsDoc = CodeFiles.markdown(
  CodeFiles.threadsDoc,
  CodeFiles.threadsDocText,
);

/// threads.md as herdr-optimizer holds it: titled apart, its paragraph
/// at line 3 as in herdr.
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
).filesPage(Projects.herdr.id, file.worktree, file.path);

/// Your note on threads.md's line 3, a thread of Design pages', which
/// works in herdr.
final docNote = ChatThread(
  id: const ChatThreadId(61),
  chat: CodeWork.designPages.id,
  number: 4,
  topic: 'Say the title is optional',
  openedAt: DateTime(2026, 11, 19, 15, 41),
  lastAt: DateTime(2026, 11, 19, 15, 41),
  yoursIn: true,
  lines: (
    folder: CodeFiles.herdr,
    path: CodeFiles.threadsDoc,
    first: 3,
    last: 3,
  ),
);

/// [text] in Files' file's head, as its switch and its changes say it.
Finder inHead(String text) => inFilesCode(find.text(text));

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

/// Presses Save and lets frames come until its toast shows.
Future<void> saveUntilToast(WidgetTester tester) async {
  await tester.tap(inHead('Save'));
  for (var frame = 0; find.text('Saved').evaluate().isEmpty; frame++) {
    if (frame == 6) throw StateError('no toast after Save');
    await tester.pump();
  }
}

/// herdr's Files holding [files] beside its code, with [notes] on their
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
  group('Given herdr\'s Files holding docs/features/threads.md, a Markdown file,', () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = filesBackend([threadsDoc]);
      web = FakePageWeb();
    });

    testWidgets(
      'when it opens, '
      'then its view loads its page as the server draws its text, as threads.md.html (A269; #files-b).',
      (tester) async {
        await showFilesOn(tester, backend, web);

        await openFileInFiles(tester, CodeFiles.threadsDoc);

        expect(web.shown.loads, [firstDrawn]);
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
      "then a toast says Saved, and that Design pages' agent, the one working in herdr, is told what changed (A269's answer 1).",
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
    "Given threads.md in herdr's Files, its agent having changed its line 3 since you opened it,",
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
    "Given threads.md in herdr and in herdr-optimizer, titled apart, in herdr's Files, "
    'when herdr-optimizer is picked, its threads.md opened, its paragraph changed in Edit and Save pressed, '
    "then herdr-optimizer's file is saved, the folder picked, on its text as it opened, with your line 3 (A269; round 1's finding 4).",
    (tester) async {
      final web = FakePageWeb();
      final backend = filesBackend([threadsDoc, optimizerDoc]);
      await showFilesOn(tester, backend, web);

      await tester.tap(worktreeChip);
      await letPageSettle(tester);
      await tester.tap(find.text('herdr-optimizer'));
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
    "Given threads.md in herdr's Files, Design pages working in herdr as it opens, "
    'when Brief writes in herdr, then its paragraph is changed in Edit and Save pressed, '
    "then the toast names Brief's agent, the one working there as the save writes it, which the server tells (A269's answer 1; round 1's finding 3).",
    (tester) async {
      final web = FakePageWeb();
      final backend = filesBackend([threadsDoc]);
      await showFilesOn(tester, backend, web);
      await openFileInFiles(tester, CodeFiles.threadsDoc);

      backend.tellWorktrees(Projects.herdr.id, [
        for (final worktree in CodeFiles.worktrees)
          worktree.path == CodeFiles.herdr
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
    "Given threads.md in herdr's Files, in a worktree no chat works in, "
    'when its paragraph is changed in Edit and Save pressed, '
    "then the toast says Saved alone (A269's answer 1).",
    (tester) async {
      final web = FakePageWeb();
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: [
          for (final worktree in CodeFiles.worktrees)
            worktree.path == CodeFiles.herdr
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
    "Given threads.md in herdr's Files with your note on its line 3, a thread of Design pages',",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = filesBackend([threadsDoc], notes: [docNote]);
        web = FakePageWeb();
      });

      testWidgets(
        'when it opens, '
        "then no margin stands beside its page, and its head offers its 1 thread (A269's answer 4).",
        (tester) async {
          await showFilesOn(tester, backend, web);

          await openFileInFiles(tester, CodeFiles.threadsDoc);

          expect(
            (
              filesMargin.evaluate().length,
              tester
                  .widget<Button>(
                    inFilesCode(find.widgetWithText(Button, 'Threads')),
                  )
                  .detail,
            ),
            (0, '1'),
          );
        },
      );

      testWidgets('when Threads is pressed in its head, '
          "then its lines show, the margin beside them (A269's answer 4).", (
        tester,
      ) async {
        await showFilesOn(tester, backend, web);
        await openFileInFiles(tester, CodeFiles.threadsDoc);

        await tester.tap(inFilesCode(find.widgetWithText(Button, 'Threads')));
        await letPageSettle(tester);

        expect(
          (
            filesLineText(paragraph).evaluate().length,
            filesMargin.evaluate().length,
          ),
          (1, 1),
        );
      });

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
    "Given threads.md in herdr's Files, its First and Second paragraphs at lines 3 and 5,",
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

          backend.tellFile(writtenDraftDoc);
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

          backend.filesWrittenAsDrawn[(CodeFiles.herdr, CodeFiles.threadsDoc)] =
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
    "Given threads.md in herdr's Files, its First and Second paragraphs at lines 3 and 5, its agent writing a New paragraph before its First as the server draws it, "
    'when it opens and Markdown is chosen, '
    "then the code view shows the New paragraph, the text its page draws (round 2's flag).",
    (tester) async {
      final web = FakePageWeb();
      final backend = filesBackend([draftDoc]);
      backend.filesWrittenAsDrawn[(CodeFiles.herdr, CodeFiles.threadsDoc)] =
          writtenDraftDoc;
      await showFilesOn(tester, backend, web);

      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await chooseMode(tester, 'Markdown');

      expect(filesLineText('New paragraph.'), findsOneWidget);
    },
  );

  group(
    "Given threads.md in herdr's Files, its First paragraph at line 3, which a save of yours there is refused,",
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

  testWidgets("Given herdr's Files, "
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
