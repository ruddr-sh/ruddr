import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/markdown_edits.dart';
import 'package:ruddr_flutter/src/shell/file_threads.dart' show FileThreadList;
import 'package:ruddr_flutter/src/shell/files_view.dart' show FilesRow;
import 'package:ruddr_flutter/src/shell/page_field.dart';

import '../shell/files_markdown_test.dart'
    show paragraph, saveUntilToast, threadsDoc;
import '../support/files_fixtures.dart';
import '../support/page_field.dart';
import '../support/pages.dart';
import '../support/phone_typing.dart';
import '../support/read_page.dart';
import '../support/semantics.dart';
import '../support/type_in_page.dart' show isCaretInRead;
import '../support/work_fixtures.dart' show CodeWork;
import 'files_markdown_test.dart' show docBackend, longDoc;
import 'files_test.dart' show inFileScreen, inFileSheet, showFilesOnPhone;
import 'page_screen_test.dart' show goBack;

// A Markdown file of Files' typed in on the phone, as a page is there (docs.md, *You
// type into the page*; A769): its pen, its head while your changes wait, and its Save.
// What typing itself does is page_typing_test's.

/// Opens threads.md from the tree of kestrel's Files on the phone, on [backend].
Future<void> _openThreads(WidgetTester tester, FakeBackend backend) async {
  await showFilesOnPhone(tester, backend);
  await openInTree(tester, ['docs', 'features', 'threads.md']);
}

void main() {
  readsSemantics();

  group("Given threads.md, a Markdown file of Files', open on the phone,", () {
    testWidgets('when its pen is tapped and its paragraph touched, '
        'then the caret stands where the finger did.', (tester) async {
      await _openThreads(tester, docBackend([threadsDoc]));

      await writeWithPen(tester, paragraph, before: 'message');

      expect(isCaretInRead(tester, paragraph), isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    });

    testWidgets('when it is read, '
        "then the server isn't asked which chat wrote it.", (tester) async {
      final backend = docBackend([threadsDoc]);

      await _openThreads(tester, backend);

      expect(readBlock(paragraph), findsOneWidget);
      expect(backend.filesWritersAsked, isEmpty);
    });

    testWidgets('when its paragraph is touched and its pen was not tapped, '
        'then it reads on, with no caret.', (tester) async {
      await _openThreads(tester, docBackend([threadsDoc]));

      await touchOn(tester, beforeLetter(tester, paragraph, 0));
      await letPageSettle(tester);

      expect(find.byKey(PageField.caret), findsNothing);
    });
  });

  testWidgets('Given long.md, whose line 81 reads The answer lands here., '
      'when that line is found from Files on the phone and tapped, '
      'then the file shows its lines, with no pen.', (tester) async {
    await showFilesOnPhone(tester, docBackend([longDoc]));

    await findInFiles(tester, 'The answer lands here');
    await tester.tap(find.widgetWithText(FilesRow, 'The answer lands here.'));
    await letPageSettle(tester);

    expect(inFileScreen(find.text('long.md')), findsOneWidget);
    expect(inPhoneHead(find.bySemanticsLabel('Edit')), findsNothing);
  });

  testWidgets(
    'Given threads.md on the phone, which Optimizer last wrote, in kestrel, where Design pages wrote last, '
    'when its paragraph is changed and Save tapped, '
    "then the toast names Optimizer's agent, the one the server tells.",
    (tester) async {
      final backend = docBackend([threadsDoc])
        ..filesWriters[(CodeFiles.kestrel, CodeFiles.threadsDoc)] =
            CodeWork.optimizer.id;
      await _openThreads(tester, backend);
      await writeWithPen(tester, paragraph, before: '.');
      await SystemKeyboard(tester).type(' again');
      await letPageSettle(tester);

      await saveUntilToast(tester, save: inPhoneHead(find.text('Save')));

      expect(
        find.text("· Optimizer's agent is told what changed"),
        findsOneWidget,
      );
    },
  );

  group(
    'Given threads.md on the phone with " again" typed at the end of its paragraph,',
    () {
      const reads = 'A thread starts from a message, or from nothing again.';
      late FakeBackend backend;

      setUp(() {
        backend = docBackend([threadsDoc]);
      });

      Future<void> type(WidgetTester tester) async {
        await _openThreads(tester, backend);
        await writeWithPen(tester, paragraph, before: '.');
        await SystemKeyboard(tester).type(' again');
        await letPageSettle(tester);
      }

      testWidgets('when Save is tapped, '
          'then the file is saved as you typed it.', (tester) async {
        await type(tester);

        await tester.tap(inPhoneHead(find.text('Save')));
        await letPageSettle(tester);

        final saved = backend.filesSaves.single;
        expect(saved.path, CodeFiles.threadsDoc);
        expect(saved.opened, CodeFiles.threadsDocText);
        expect(saved.changes, const [
          MarkdownEdit(from: 3, to: 3, lines: [reads]),
        ]);
      });

      testWidgets('when Save is tapped and then your words are touched, '
          'then you read them, with no caret and no keyboard.', (tester) async {
        await type(tester);

        await tester.tap(inPhoneHead(find.text('Save')));
        await letPageSettle(tester);
        await touchOn(tester, beforeLetter(tester, reads, 0));
        await letPageSettle(tester);

        expect(readBlock(reads), findsOneWidget);
        expect(find.byKey(PageField.caret), findsNothing);
        expect(tester.testTextInput.isVisible, isFalse);
      });

      testWidgets(
        'when Save is tapped and its agent had changed that paragraph, '
        'then the head says so, your words kept in the file.',
        (tester) async {
          backend.refusesSaves = {(from: 3, to: 3)};
          await type(tester);

          await tester.tap(inPhoneHead(find.text('Save')));
          await letPageSettle(tester);

          expect(
            inPhoneHead(find.textContaining('Changed since you opened it')),
            findsOneWidget,
          );
          expect(readBlock(reads), findsOneWidget);
        },
      );

      testWidgets('when Discard is chosen in ⋯ and answered, '
          'then the file reads as it stands, its pen back.', (tester) async {
        await type(tester);

        await tapInHead(tester, 'More');
        await tester.tap(find.text('Discard…'));
        await letPageSettle(tester);
        await tester.tap(find.text('Discard'));
        await letPageSettle(tester);

        expect(readBlock(paragraph), findsOneWidget);
        expect(inPhoneHead(find.bySemanticsLabel('Edit')), findsOneWidget);
      });

      testWidgets('when Threads is chosen in ⋯, '
          "then the sheet shows the file's threads.", (tester) async {
        await type(tester);

        await tapInHead(tester, 'More');
        await tester.tap(find.text('Threads'));
        await letPageSettle(tester);

        expect(inFileSheet(find.byType(FileThreadList)), findsOneWidget);
      });

      testWidgets('when ‹ is tapped and the file is opened again, '
          'then it is there as you typed it, yours to type in.', (
        tester,
      ) async {
        await type(tester);

        await goBack(tester, inPhoneHead(find.bySemanticsLabel('Back')));
        await tester.tap(find.widgetWithText(FilesRow, 'threads.md'));
        await letPageSettle(tester);
        await letPageSettle(tester);
        await touchOn(tester, beforeLetter(tester, reads, 0));

        expect(inPhoneHead(find.text('1 change')), findsOneWidget);
        expect(isCaretInRead(tester, reads), isTrue);
      });
    },
  );
}
