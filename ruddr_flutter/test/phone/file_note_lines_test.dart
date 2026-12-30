import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/file_threads.dart' show NewFileNote;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;

import '../shell/files_markdown_test.dart'
    show changeBlock, draftDoc, filesBackend, writtenDraftDoc;
import '../support/app.dart' show deliver, showChat;
import '../support/code_read.dart';
import '../support/cut_off.dart';
import '../support/decision_panel.dart' show wordsIn;
import '../support/files_fixtures.dart';
import '../support/motion.dart';
import '../support/noted_lines.dart';
import '../support/keys.dart' show findTip;
import '../support/pages.dart' show FakePageWeb, doorTo, letPageSettle;
import '../support/phone.dart' show phoneDrawing, setWindowSize;
import '../support/phone_typing.dart' show tapInHead;
import '../support/read_page.dart'
    show clickRead, isReadInSight, ringedOnRead, textOfRead;
import '../support/reviews.dart' show lineTextReading;
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show inFileScreen, inFileSheet, showFilesOnPhone;

// A note on a file's lines stays on those lines, whatever its agent writes
// meanwhile, on the phone (A617), as on the desktop
// (test/shell/file_note_lines_test.dart).

const words = 'Is this one still in use?';

/// Shows moorings.dart on the phone, at mooring 100, with [overrides].
Future<void> openMooring100(
  WidgetTester tester,
  FakeBackend backend, {
  List<Override> overrides = const [],
}) async {
  await showFilesOnPhone(tester, backend, overrides: overrides);
  await openFileInFiles(tester, mooringsPath);
  await openFileInFilesAt(tester, mooringsPath, 100);
}

/// Long-presses mooring 100, and writes [words] on it.
Future<void> beginNote(WidgetTester tester, String words) async {
  await tester.longPress(inFileScreen(lineTextReading(mooring(100))));
  await letPageSettle(tester);
  await tester.enterText(inFileSheet(find.byType(EditableText)).last, words);
  await tester.pump();
}

/// Long-presses the block of the page that reads [block], and writes and sends
/// [words] on it.
Future<void> noteBlock(WidgetTester tester, String block, String words) async {
  await tester.longPress(textOfRead(block));
  await letPageSettle(tester);
  await _writeNote(tester, words);
}

/// Clicks the block of the page that reads [block] with Ctrl held, a mouse and a
/// keyboard at the phone, and writes and sends [words] on it: how one notes where
/// your changes wait, a long press selecting there.
Future<void> noteTyped(WidgetTester tester, String block, String words) async {
  await clickRead(tester, block, block, held: LogicalKeyboardKey.controlLeft);
  await _writeNote(tester, words);
}

Future<void> _writeNote(WidgetTester tester, String words) async {
  await tester.enterText(inFileSheet(find.byType(EditableText)).last, words);
  await tester.pump();
  await tapSend(tester);
}

/// Taps Threads in the head's ⋯, where it stands while your changes wait.
Future<void> tapThreadsInMore(WidgetTester tester) async {
  await tapInHead(tester, 'More');
  await tester.tap(find.widgetWithText(MenuItem, 'Threads'));
  await letPageSettle(tester);
}

Future<void> tapSend(WidgetTester tester) async {
  await tester.tap(inFileSheet(find.bySemanticsLabel('Send')));
  await deliver(tester);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group("Given moorings.dart open at mooring 100 on the phone's Files,", () {
    late FakeBackend backend;

    setUp(() => backend = mooringsOnDisk(from: 60));

    testWidgets(
      'when its agent writes sixty lines at its top, and a note is sent on mooring 100 as it still shows, '
      'then it goes on mooring 100, on line 160 now, which its card says.',
      (tester) async {
        backend.filesToldAfter = notToldYet;
        await openMooring100(tester, backend);
        mooringsWritten(backend, swells: 60).complete();

        await beginNote(tester, words);
        await tapSend(tester);

        expect(
          (
            await notedOn(backend, saying: words),
            onIn(tester, inFileSheet(_anything)).single,
          ),
          ((line: 160, reads: mooring(100)), 'moorings.dart 160'),
        );
      },
    );

    testWidgets(
      'when its agent rewrites mooring 100, and a note is sent on it as it still shows, '
      "then its card says it's outdated, with the line as you read it.",
      (tester) async {
        backend.filesToldAfter = notToldYet;
        await openMooring100(tester, backend);
        mooring100Rewritten(backend);

        await beginNote(tester, words);
        await tapSend(tester);

        expect(
          (
            says: onIn(tester, inFileSheet(_anything)).single,
            quotes: inFileSheet(
              find.text(mooring(100), findRichText: true),
            ).evaluate().length,
          ),
          (says: 'moorings.dart 100 · outdated', quotes: 1),
        );
      },
    );

    testWidgets(
      'when a note is sent on mooring 100 with no connection, its agent writes sixty lines at the top, and the connection is back, '
      'then it goes on mooring 100, on line 160 now.',
      (tester) async {
        await openMooring100(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: SendsOnDevice()),
        );

        cutOff(backend);
        await beginNote(tester, words);
        await tapSend(tester);
        backend.tellFile(mooringsFile(swells: 60));
        reachAgain(backend);
        await settle(tester);
        await letPageSettle(tester);

        expect(await notedOn(backend, saying: words), (
          line: 160,
          reads: mooring(100),
        ));
      },
    );
  });

  testWidgets(
    "Given a note begun on mooring 100 on the phone's Files, and another file opened since, "
    'when its agent writes sixty lines at its top, and the file is opened again, '
    'then its card says line 160, where mooring 100 is.',
    (tester) async {
      final backend = mooringsOnDisk(from: 60);
      await openMooring100(tester, backend);
      await beginNote(tester, 'Is this one');
      await tester.pump(const Duration(seconds: 1));
      await openFileInFiles(tester, CodeFiles.socketPath);
      mooringsWritten(backend, swells: 60).complete();

      await openFileInFiles(tester, mooringsPath);
      await deliver(tester);
      await letPageSettle(tester);

      expect(
        onIn(tester, find.byType(NewFileNote)).single,
        'moorings.dart 160',
      );
    },
  );

  group(
    "Given your note on mooring 100 on the phone's Files, a thread of Design pages', and another file opened since,",
    () {
      late FakeBackend backend;

      Future<void> given(WidgetTester tester) async {
        backend = mooringsOnDisk(from: 60);
        await openMooring100(tester, backend);
        await beginNote(tester, words);
        await tapSend(tester);
        // Its sheet away, which its thread stands in.
        await tester.tap(inFileScreen(findTip('Threads')));
        await letPageSettle(tester);
        await openFileInFiles(tester, CodeFiles.socketPath);
      }

      testWidgets(
        "when its agent writes sixty lines at its top, and its file is opened from Design pages' Threads, "
        'then its screen shows mooring 100.',
        (tester) async {
          await given(tester);
          mooringsWritten(backend, swells: 60).complete();

          await showChat(tester, CodeWork.designPages.id);
          await letPageSettle(tester);
          await tester.tap(doorTo(PanelKind.threads));
          await letPageSettle(tester);
          await tester.tap(find.text('$mooringsPath:100'));
          await deliver(tester);
          await letPageSettle(tester);

          expect(
            inFileScreen(
              lineTextReading(mooring(100)),
            ).hitTestable().evaluate().length,
            1,
          );
        },
      );

      testWidgets(
        'when its agent rewrites mooring 100, the file is opened again, and Threads is tapped in its bar, '
        "then its row says it's outdated.",
        (tester) async {
          await given(tester);
          mooring100Rewritten(backend);

          await openFileInFiles(tester, mooringsPath);
          await deliver(tester);
          await tester.tap(inFileScreen(findTip('Threads')));
          await letPageSettle(tester);

          expect(
            wordsIn(tester, fileThreadRow(words)).join(' '),
            contains('moorings.dart 100 · outdated'),
          );
        },
      );
    },
  );

  group(
    "Given threads.md's page, its First and Second paragraphs on lines 3 and 5, your change to the Second waiting for Save as the window narrowed to the phone's, and another file opened since,",
    () {
      late FakeBackend backend;

      Future<void> given(WidgetTester tester) async {
        backend = filesBackend([draftDoc]);
        await showFilesOn(tester, backend, FakePageWeb());
        await openFileInFiles(tester, CodeFiles.threadsDoc);
        await changeBlock(
          tester,
          'Second paragraph.',
          'Second paragraph, changed.',
        );
        await openFileInFiles(tester, CodeFiles.socketPath);
        setWindowSize(tester, phoneDrawing);
        await letPageSettle(tester);
      }

      testWidgets(
        'when its agent writes a New paragraph above them, the file is opened again, and a note is sent on the First paragraph as its page still shows it, '
        'then it goes on the First paragraph, on line 5 now, which its card says.',
        (tester) async {
          await given(tester);
          backend.tellFile(writtenDraftDoc);

          await openFileInFiles(tester, CodeFiles.threadsDoc);
          await noteTyped(tester, 'First paragraph.', words);

          expect(
            (
              await notedOn(backend, saying: words),
              onIn(tester, inFileSheet(_anything)).single,
            ),
            ((line: 5, reads: 'First paragraph.'), 'threads.md 5'),
          );
        },
      );

      testWidgets(
        'when its agent writes a New paragraph above them, the file is opened again, a note is sent on the First paragraph, its sheet closed and opened again by Threads in its ⋯, and its row tapped, '
        'then its page goes to the First paragraph, and rings it.',
        (tester) async {
          await given(tester);
          backend.tellFile(writtenDraftDoc);

          await openFileInFiles(tester, CodeFiles.threadsDoc);
          await noteTyped(tester, 'First paragraph.', words);
          await tapThreadsInMore(tester);
          await tapThreadsInMore(tester);
          await tester.tap(fileThreadRow(words));
          await letPageSettle(tester);

          expect(
            (
              inSight: isReadInSight(tester, 'First paragraph.'),
              ringed: ringedOnRead(tester),
            ),
            (inSight: true, ringed: 'First paragraph.'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given threads.md's page on the phone's Files with nothing of yours waiting, a New paragraph its agent wrote above its First and Second since, which the app isn't told of yet, "
    'when a note is sent on the First paragraph as its page still shows it, '
    'then it goes on the First paragraph, on line 5 now, which its card says.',
    (tester) async {
      final backend = filesBackend([draftDoc])..filesToldAfter = notToldYet;
      await showFilesOnPhone(tester, backend);
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      backend.tellFile(writtenDraftDoc);

      await noteBlock(tester, 'First paragraph.', words);

      expect(
        (
          await notedOn(backend, saying: words),
          onIn(tester, inFileSheet(_anything)).single,
        ),
        ((line: 5, reads: 'First paragraph.'), 'threads.md 5'),
      );
    },
  );
}

final _anything = find.byWidgetPredicate((_) => true);
