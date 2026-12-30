import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/markdown_edits.dart';
import 'package:ruddr_flutter/src/shell/page_edits_kept.dart';
import 'package:ruddr_flutter/src/shell/window_place.dart' show writeWhole;

import '../support/files_fixtures.dart';
import '../support/page_field.dart' show SystemKeyboard;
import '../support/page_fixtures.dart';
import '../support/page_field.dart';
import '../support/pages.dart';
import '../support/phone_typing.dart';
import '../support/read_page.dart';
import '../support/semantics.dart';
import '../support/type_in_page.dart' show caretInRead;
import 'files_markdown_test.dart'
    show
        changeBlock,
        draftDoc,
        filesBackend,
        inHead,
        paragraph,
        threadsDoc,
        writtenDraftDoc,
        yourParagraph;
import 'page_edit_test.dart'
    show
        changeFirstItem,
        firstItemReads,
        openInEdit,
        publishV2,
        yourItem,
        yourItemReads,
        yours;

// Your changes to a Markdown page that wait for Save, through a restart (docs.md, *You
// type into the page*; A758).

/// Where the window keeps them in its tests: in memory, as the file holds them, for the
/// next window to start with.
class KeptPageEdits extends PageEditsFile {
  KeptPageEdits() : super(File('page_edits.json'));

  /// What it holds, as the file would.
  String? kept;

  @override
  Future<void> write(Map<String, KeptEdit> value) async =>
      kept = PageEditsFile.encode(value);

  /// A window's overrides, to start with what it holds and keep its own here.
  List<Override> get window => [
    pageEditsFileProvider.overrideWithValue(this),
    pageEditsAtStartProvider.overrideWithValue(
      kept == null ? const {} : PageEditsFile.decode(kept!),
    ),
  ];
}

/// Ends the window, its app with it.
Future<void> endWindow(WidgetTester tester) =>
    tester.pumpWidget(const SizedBox());

void main() {
  readsSemantics();

  group('Given the file your changes are kept in, in a folder of its own,', () {
    late PageEditsFile file;

    setUp(() async {
      final folder = await Directory.systemTemp.createTemp('page-edits');
      addTearDown(() => folder.delete(recursive: true));
      file = PageEditsFile(File('${folder.path}/page_edits.json'));
    });

    test(
      'when a change that was saved and one that was left out are kept, '
      'then it reads them so, over the text they were made on, its line ends too.',
      () async {
        const text = 'Tide\r\n\r\nHigh at ten.\r\nLow at four.\r\n';
        final edits = MarkdownEdits.of(3, text)
            .replaced(1, 1, ['Tides'])
            .replaced(3, 3, ['High at nine.'])
            .savedAs(saved: [(from: 1, to: 1)], refused: [(from: 3, to: 3)]);

        file.keep({'page 7': (edits: edits, text: text)});
        await file.written;
        final read = (await file.read())['page 7']!;

        expect(read.text, text);
        expect(read.edits.version, 3);
        expect(read.edits.changes, [
          const MarkdownEdit(from: 1, to: 1, lines: ['Tides'], saved: true),
          const MarkdownEdit(
            from: 3,
            to: 3,
            lines: ['High at nine.'],
            refused: true,
          ),
        ]);
        expect(read.edits.lines, [
          'Tides',
          '',
          'High at nine.',
          'Low at four.',
        ]);
      },
    );

    test(
      'when a change is kept, '
      "then it's written as any file of the app's is, with no program run to close it, as Windows and an iPhone have none.",
      () async {
        final edits = MarkdownEdits.of(3, 'Tide').replaced(1, 1, ['Tides']);
        final another = File('${file.file.parent.path}/another.json');

        file.keep({'page 7': (edits: edits, text: 'Tide')});
        await file.written;
        await writeWhole(another, '{}');
        final (kept, any) = (await file.file.stat(), await another.stat());

        expect(kept.modeString(), any.modeString());
      },
    );

    test('when they are let go of, '
        'then the file is gone.', () async {
      const text = 'High at ten.\n';
      file.keep({
        'page 7': (
          edits: MarkdownEdits.of(1, text).replaced(1, 1, ['High at nine.']),
          text: text,
        ),
      });
      await file.written;

      file.forget();
      await file.written;

      expect(file.file.existsSync(), isFalse);
    });

    test('when it holds what no Ruddr wrote, '
        'then it reads as no change.', () async {
      await file.file.writeAsString('{"pages": [1, 2');

      final read = await file.read();

      expect(read, isEmpty);
    });
  });

  group(
    "Given Design pages' Markdown page at v1, its list's first item changed in Edit as Ruddr ended,",
    () {
      late KeptPageEdits kept;

      setUp(() => kept = KeptPageEdits());

      testWidgets('when Ruddr starts again and the page opens, '
          'then it reads your words, and its head counts 1 change.', (
        tester,
      ) async {
        final backend = MarkdownPage.backend();
        await openInEdit(
          tester,
          backend,
          FakePageWeb(),
          overrides: kept.window,
        );
        await changeFirstItem(tester);
        await endWindow(tester);

        await startWithPage(
          tester,
          backend,
          FakePageWeb(),
          overrides: kept.window,
        );
        await openPageIn(tester);
        await letPageSettle(tester);

        expect(readBlock(yourItemReads), findsOneWidget);
        expect(inLiveHead(find.text('1 change')), findsOneWidget);
      });

      testWidgets(
        'when a letter more is typed there and Ruddr is quit at once, '
        'then its file has that letter.',
        (tester) async {
          await openInEdit(
            tester,
            MarkdownPage.backend(),
            FakePageWeb(),
            overrides: kept.window,
          );
          await caretInRead(tester, firstItemReads, before: '.');
          final keyboard = SystemKeyboard(tester);
          await keyboard.type(yours);
          await letPageSettle(tester);

          await keyboard.type('!');
          await tester.binding.handleRequestAppExit();
          final left = PageEditsFile.decode(kept.kept!).values.single;

          expect(left.edits.changes.single.lines, [
            yourItem.replaceFirst('$yours.', '$yours!.'),
          ]);
        },
      );

      testWidgets(
        'when its agent publishes v2 meanwhile, Ruddr starts again, the page opens and Save is pressed, '
        'then the server is sent your change to v1.',
        (tester) async {
          final backend = MarkdownPage.backend();
          await openInEdit(
            tester,
            backend,
            FakePageWeb(),
            overrides: kept.window,
          );
          await changeFirstItem(tester);
          await endWindow(tester);

          publishV2(backend);
          await startWithPage(
            tester,
            backend,
            FakePageWeb(),
            overrides: kept.window,
          );
          await openPageIn(tester);
          await letPageSettle(tester);
          await tester.tap(inLiveHead(find.text('Save as v3')));
          await letPageSettle(tester);

          final saved = backend.markdownSaves.single;
          expect(saved.version, 1);
          expect(saved.changes, [
            const MarkdownEdit(from: 5, to: 5, lines: [yourItem]),
          ]);
        },
      );

      testWidgets(
        'when it was dropped by Discard before, Ruddr starts again and the page opens, '
        'then it reads as v1 has it, and its head counts no change.',
        (tester) async {
          final backend = MarkdownPage.backend();
          await openInEdit(
            tester,
            backend,
            FakePageWeb(),
            overrides: kept.window,
          );
          await changeFirstItem(tester);
          await tester.tap(inLiveHead(find.text('Discard')));
          await letPageSettle(tester);
          await endWindow(tester);

          await startWithPage(
            tester,
            backend,
            FakePageWeb(),
            overrides: kept.window,
          );
          await openPageIn(tester);
          await letPageSettle(tester);

          expect(readBlock(firstItemReads), findsOneWidget);
          expect(inLiveHead(find.textContaining('change')), findsNothing);
        },
      );
    },
  );

  testWidgets(
    'Given a page typed in on the phone, " again" at the end of its words, as the phone ended Ruddr, '
    'when Ruddr starts again there and the page opens, '
    'then it reads your words, and its head counts 1 change.',
    (tester) async {
      const page = 'High water comes late today.\n';
      final kept = KeptPageEdits();
      await readOnPhone(tester, page, overrides: kept.window);
      await writeWithPen(tester, page.trim(), before: '.');
      await SystemKeyboard(tester).type(' again');
      await endWindow(tester);

      await readOnPhone(tester, page, overrides: kept.window);
      await letPageSettle(tester);

      expect(readBlock('High water comes late today again.'), findsOneWidget);
      expect(inPhoneHead(find.text('1 change')), findsOneWidget);
    },
  );

  group("Given threads.md in kestrel's Files, changed in Edit as Ruddr ended,", () {
    late KeptPageEdits kept;

    setUp(() => kept = KeptPageEdits());

    testWidgets('when Ruddr starts again and the file opens, '
        'then it reads your words, and its head counts 1 change.', (
      tester,
    ) async {
      final backend = filesBackend([threadsDoc]);
      await showFilesOn(tester, backend, FakePageWeb(), overrides: kept.window);
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await changeBlock(tester, paragraph, yourParagraph);
      await endWindow(tester);

      await showFilesOn(tester, backend, FakePageWeb(), overrides: kept.window);
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await letPageSettle(tester);

      expect(readBlock(yourParagraph), findsOneWidget);
      expect(inHead('1 change'), findsOneWidget);
    });

    testWidgets(
      'when its agent writes a paragraph over yours meanwhile, Ruddr starts again and the file opens, '
      'then it reads your words over the text you made them on, and its head counts 1 change.',
      (tester) async {
        await showFilesOn(
          tester,
          filesBackend([draftDoc]),
          FakePageWeb(),
          overrides: kept.window,
        );
        await openFileInFiles(tester, CodeFiles.threadsDoc);
        await changeBlock(tester, 'First paragraph.', 'Your rewrite.');
        await endWindow(tester);

        await showFilesOn(
          tester,
          filesBackend([writtenDraftDoc]),
          FakePageWeb(),
          overrides: kept.window,
        );
        await openFileInFiles(tester, CodeFiles.threadsDoc);
        await letPageSettle(tester);

        expect(readBlock('Your rewrite.'), findsOneWidget);
        expect(readBlock('New paragraph.'), findsNothing);
        expect(inHead('1 change'), findsOneWidget);
      },
    );
  });
}
