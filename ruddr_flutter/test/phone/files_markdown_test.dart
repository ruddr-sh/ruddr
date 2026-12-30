import 'dart:async' show Completer;
import 'dart:convert' show utf8;
import 'dart:typed_data' show Uint8List;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/files.dart' show FilesFile;
import 'package:ruddr_flutter/src/shell/code_wrap.dart' show CodeWrapButton;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/shell/files_view.dart' show FilesRow;
import 'package:ruddr_flutter/src/shell/page_edit.dart' show PageMode;
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewPhoneCode;
import 'package:ruddr_flutter/src/widgets/chips.dart' show Tabs;

import '../shell/files_markdown_test.dart' show paragraph, threadsDoc;
import '../support/app.dart' show mouseIn;
import '../support/calls.dart' show containerOf;
import '../support/file_links.dart' show docOnScreen;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart' show Projects;
import '../support/pages.dart';
import '../support/read_page.dart';
import '../support/reviews.dart' show lineTextReading;
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show inFileScreen, inFileSheet, showFilesOnPhone;
import 'tablet_test.dart' show becomes, tablet;

// A Markdown file in Files on the phone (A302; docs.md, *A Markdown file in
// Files*): it opens as it reads, its page drawn as the desktop's Files
// draws it, alone, with no switch and no Save; a go to a line of it shows
// its lines there, as for any file (A302's answer); a long press on a
// block notes its lines (A302's round 1 answer); and a file that isn't
// Markdown shows its code as before.

/// kestrel's Files holding [files] beside its code, and thread.png's
/// picture in docs/features.
FakeBackend docBackend(List<FilesFile> files) =>
    CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: [...CodeFiles.files, ...files],
      )
      ..filesPageFiles[(CodeFiles.kestrel, 'docs/features/thread.png')] =
          Uint8List.fromList(utf8.encode('a picture of a thread'));

/// picture.md, beside threads.md, whose text shows thread.png beside it.
final pictureDoc = CodeFiles.markdown(
  'docs/features/picture.md',
  '# A thread, drawn\n'
      '\n'
      '![A thread](thread.png)\n',
);

/// long.md, beside threads.md, whose line 81 reads The answer lands here.,
/// eighty lines down, far below its first screen.
final longDoc = CodeFiles.markdown(
  'docs/features/long.md',
  [
    '# A long page',
    for (var line = 2; line <= 80; line++) 'Line $line of the long page.',
    'The answer lands here.',
  ].join('\n'),
);

void main() {
  readsSemantics();

  group(
    "Given kestrel's Files on the phone holding docs/features/threads.md, a Markdown file, its paragraph at line 3, where Design pages works,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = docBackend([threadsDoc]);
        web = FakePageWeb();
      });

      testWidgets(
        'when threads.md is tapped in the tree, '
        'then the app draws its page from its text, with no web view (A302; A756).',
        (tester) async {
          await showFilesOnPhone(tester, backend, web: web);

          await openInTree(tester, ['docs', 'features', 'threads.md']);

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
        'when threads.md is tapped in the tree, '
        'then it reads alone: no switch, no Save, no wrap button, and its lines in no code view (A302).',
        (tester) async {
          await showFilesOnPhone(tester, backend, web: web);

          await openInTree(tester, ['docs', 'features', 'threads.md']);

          expect(
            (
              modes: inFileScreen(
                find.byType(Tabs<PageMode>),
              ).evaluate().length,
              save: inFileScreen(find.text('Save')).evaluate().length,
              wrap: inFileScreen(find.byType(CodeWrapButton)).evaluate().length,
              code: inFileScreen(
                find.byType(ReviewPhoneCode),
              ).evaluate().length,
            ),
            (modes: 0, save: 0, wrap: 0, code: 0),
          );
        },
      );

      testWidgets(
        "when threads.md is tapped in the tree and its paragraph's block long pressed, "
        "then the sheet holds a new note on threads.md 3 that Design pages answers: it works in this folder (A302's round 1 answer).",
        (tester) async {
          await showFilesOnPhone(tester, backend, web: web);
          await openInTree(tester, ['docs', 'features', 'threads.md']);

          await tester.longPress(textOfRead(paragraph));
          await letPageSettle(tester);

          expect(
            [
              for (final text in [
                'On “threads.md 3”',
                'Design pages',
                'answers: it works in this folder',
              ])
                inFileSheet(
                  find.text(text, findRichText: true),
                ).evaluate().length,
            ].join(' '),
            '1 1 1',
          );
        },
      );

      testWidgets(
        "when threads.md is tapped in the tree, its paragraph's block long pressed, and a note written and sent, "
        "then it goes to Design pages, the chat that answers in kestrel, on threads.md 3 (A302's round 1 answer).",
        (tester) async {
          await showFilesOnPhone(tester, backend, web: web);
          await openInTree(tester, ['docs', 'features', 'threads.md']);
          await tester.longPress(textOfRead(paragraph));
          await letPageSettle(tester);

          await tester.enterText(
            inFileSheet(find.byType(EditableText)).last,
            'Say the title is optional.',
          );
          await tester.pump();
          await tester.tap(inFileSheet(find.bySemanticsLabel('Send')));
          await letPageSettle(tester);

          expect(
            backend.filesNotes
                .map(
                  (note) =>
                      '${note.path} ${note.first}–${note.last} ${note.chat} '
                      '${note.text}',
                )
                .join(),
            '${CodeFiles.threadsDoc} 3–3 ${CodeWork.designPages.id} '
            'Say the title is optional.',
          );
        },
      );
    },
  );

  group(
    "Given docs/features/threads.md open in kestrel's Files on a tablet with a keyboard, as it reads,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = docBackend([threadsDoc]);
        web = FakePageWeb();
      });

      /// Opens threads.md as the tablet's screen has it.
      Future<void> openOnTablet(WidgetTester tester) async {
        await showFilesOnPhone(tester, backend, web: web);
        await becomes(tester, tablet);
        await openInTree(tester, ['docs', 'features', 'threads.md']);
      }

      testWidgets(
        'when Ctrl is held and let go as a mouse rests on its paragraph, '
        'then the paragraph is outlined for as long as it is held, as what a click would note (A689).',
        (tester) async {
          await openOnTablet(tester);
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
        "when Ctrl is held as a mouse rests on its paragraph, Brief's Find comes over it, Ctrl is let go, and Back takes Find off, "
        'then the paragraph is not outlined (A689).',
        (tester) async {
          await openOnTablet(tester);
          final mouse = await mouseIn(tester);
          await mouse.moveTo(tester.getCenter(textOfRead(paragraph)));

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          containerOf(
            tester,
          ).read(sidePanelProvider.notifier).openFind(CodeWork.brief.id);
          await letPageSettle(tester);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await tester.binding.handlePopRoute();
          await letPageSettle(tester);

          expect(
            (doc: docOnScreen(tester), noted: notableOnRead(tester)),
            (doc: 'threads.md', noted: ''),
          );
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's Files on the phone holding docs/features/threads.md, a Markdown file, its read held, "
    'when threads.md is tapped in the tree and its read refused, as its worktree is unavailable, '
    "then its screen says it couldn't read threads.md, and why (A302's round 1).",
    (tester) async {
      final read = Completer<void>();
      final backend = docBackend([threadsDoc]);
      backend.filesHeld[(CodeFiles.kestrel, CodeFiles.threadsDoc)] =
          read.future;
      await showFilesOnPhone(tester, backend);

      await openInTree(tester, ['docs', 'features', 'threads.md']);
      read.completeError(const Refused('The worktree is unavailable.'));
      await letPageSettle(tester);

      expect(
        [
          for (final text in [
            "Couldn't read threads.md",
            'The worktree is unavailable.',
          ])
            inFileScreen(find.textContaining(text)).evaluate().length,
        ].join(' '),
        '1 1',
      );
    },
  );

  testWidgets(
    "Given kestrel's Files on the phone holding docs/features/threads.md, a Markdown file, with no text it can read, "
    'when threads.md is tapped in the tree, '
    "then it no longer says it reads threads.md, and its code view stands, as for any file with no text, no page loading (A302's round 1).",
    (tester) async {
      final web = FakePageWeb();
      await showFilesOnPhone(
        tester,
        docBackend([
          FilesFile(
            worktree: CodeFiles.kestrel,
            path: CodeFiles.threadsDoc,
            full: threadsDoc.full,
            size: 18,
          ),
        ]),
        web: web,
      );

      await openInTree(tester, ['docs', 'features', 'threads.md']);

      expect(
        (
          reading: inFileScreen(
            find.textContaining('Reading threads.md'),
          ).evaluate().length,
          code: inFileScreen(find.byType(ReviewPhoneCode)).evaluate().length,
          pages: web.surfaces.length,
        ),
        (reading: 0, code: 1, pages: 0),
      );
    },
  );

  testWidgets(
    "Given kestrel's Files on the phone holding docs/features/picture.md, whose text shows thread.png beside it, thread.png's picture in docs/features, and the app serving Files' pages, "
    'when picture.md is tapped in the tree and thread.png fetched beside its page, as its view fetches it, '
    "then kestrel's docs/features/thread.png is served, as PNG (A302; S433).",
    (tester) async {
      final backend = docBackend([pictureDoc]);
      final web = await servingFile(
        tester,
        backend,
        project: Projects.kestrel.id,
        worktree: CodeFiles.kestrel,
        path: pictureDoc.path,
      );
      await showFilesOnPhone(tester, backend, web: web);

      await openInTree(tester, ['docs', 'features', 'picture.md']);
      await untilServedPageLoads(tester, web);
      final fetched = await tester.runAsync(
        () => fetch(web.shown.loads.last.resolve('thread.png')),
      );

      expect(fetched, (200, 'image/png', 'a picture of a thread'));
    },
  );

  testWidgets(
    "Given kestrel's Files on the phone holding docs/features/long.md, a Markdown file whose line 81 reads The answer lands here., far below its first screen, "
    "when 'The answer lands here' is found and its line tapped, "
    "then long.md's lines show, its line 81 in view, the wrap button in its bar (A302's answer).",
    (tester) async {
      await showFilesOnPhone(tester, docBackend([longDoc]));

      await findInFiles(tester, 'The answer lands here');
      await tester.tap(find.widgetWithText(FilesRow, 'The answer lands here.'));
      await letPageSettle(tester);

      expect(
        (
          line: inFileScreen(
            lineTextReading('The answer lands here.').hitTestable(),
          ).evaluate().length,
          wrap: inFileScreen(find.byType(CodeWrapButton)).evaluate().length,
        ),
        (line: 1, wrap: 1),
      );
    },
  );

  group(
    "Given kestrel's Files on the phone holding socket_path.dart, a Dart file,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = docBackend(const []);
        web = FakePageWeb();
      });

      testWidgets(
        'when socket_path.dart is tapped in the tree, '
        'then it shows its code, the wrap button in its bar, and no page loads (A302).',
        (tester) async {
          await showFilesOnPhone(tester, backend, web: web);

          await openInTree(tester, [
            'ruddr_server',
            'lib',
            'hc',
            'socket_path.dart',
          ]);

          expect(
            (
              code: inFileScreen(
                find.byType(ReviewPhoneCode),
              ).evaluate().length,
              wrap: inFileScreen(find.byType(CodeWrapButton)).evaluate().length,
              pages: web.surfaces.length,
            ),
            (code: 1, wrap: 1, pages: 0),
          );
        },
      );
    },
  );
}
