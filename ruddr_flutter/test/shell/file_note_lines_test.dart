import 'dart:async' show Completer;
import 'dart:ui' show Rect;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadCard;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../support/app.dart' show deliver, showChat;
import '../support/code_read.dart';
import '../support/files_fixtures.dart';
import '../support/noted_lines.dart';
import '../support/pages.dart' show FakePageWeb, doorTo, letPageSettle;
import '../support/read_page.dart' show clickRead;
import '../support/reviews.dart' show wordIn;
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'file_note_on_its_way_test.dart' show send;
import 'files_markdown_test.dart'
    show
        changeBlock,
        draftDoc,
        filesBackend,
        inHead,
        pageTopIn,
        writtenDraftDoc;
import 'files_test.dart' show ctrlClickLine, showKestrelFiles;

// A note on a file's lines stays on those lines, whatever its agent writes
// meanwhile, on the desktop (A617): as it goes, as it's begun and left, and
// once it's sent.

const words = 'Is this one still in use?';

void main() {
  readsSemantics();

  group("Given moorings.dart open at mooring 100 in kestrel's Files,", () {
    late FakeBackend backend;

    Future<void> given(WidgetTester tester) async {
      await showKestrelFiles(tester, backend);
      await openFileInFiles(tester, mooringsPath);
      await readLineAt(tester, filesCode, mooring(100), under: 165);
    }

    testWidgets(
      'when its agent writes sixty lines at its top, and a note is sent on mooring 100 as it still shows, '
      'then it goes on mooring 100, on line 160 now, its card level with it.',
      (tester) async {
        backend = mooringsOnDisk(from: 60)..filesToldAfter = notToldYet;
        await given(tester);
        mooringsWritten(backend, swells: 60).complete();

        await ctrlClickLine(tester, mooring(100));
        await send(tester, words);
        await readLineAt(tester, filesCode, mooring(100), under: 165);

        expect(
          (
            went: await notedOn(backend, saying: words),
            says: onIn(tester, filesMargin).single,
            level: _levelWith(tester, mooring(100)),
          ),
          (
            went: (line: 160, reads: mooring(100)),
            says: 'moorings.dart 160',
            level: true,
          ),
        );
      },
    );

    testWidgets(
      'when its agent takes out sixty lines above it, and a note is sent on mooring 100 as it still shows, '
      'then it goes on mooring 100, on line 100 now.',
      (tester) async {
        backend = mooringsOnDisk(from: 60)
          ..tellFile(mooringsFile(swells: 60))
          ..filesToldAfter = notToldYet;
        await given(tester);
        backend.tellFile(mooringsFile());

        await ctrlClickLine(tester, mooring(100));
        await send(tester, words);

        expect(
          (
            await notedOn(backend, saying: words),
            onIn(tester, filesMargin).single,
          ),
          ((line: 100, reads: mooring(100)), 'moorings.dart 100'),
        );
      },
    );

    testWidgets(
      'when its agent rewrites mooring 100, and a note is sent on it as it still shows, '
      "then its card says it's outdated, with the line as you read it.",
      (tester) async {
        backend = mooringsOnDisk(from: 60)..filesToldAfter = notToldYet;
        await given(tester);
        mooring100Rewritten(backend);

        await ctrlClickLine(tester, mooring(100));
        await send(tester, words);
        await readLineAt(tester, filesCode, mooring(200), under: 165);

        expect(
          (
            says: onIn(tester, filesMargin).single,
            quotes: _quoted(mooring(100)),
          ),
          (says: 'moorings.dart 100 · outdated', quotes: 1),
        );
      },
    );
  });

  group(
    "Given a note begun on mooring 100 in kestrel's Files, and another file opened since,",
    () {
      late FakeBackend backend;

      Future<void> given(WidgetTester tester) async {
        backend = mooringsOnDisk(from: 60);
        await showKestrelFiles(tester, backend);
        await openFileInFiles(tester, mooringsPath);
        await readLineAt(tester, filesCode, mooring(100), under: 165);
        await ctrlClickLine(tester, mooring(100));
        await tester.enterText(newNoteBox, 'Is this one');
        await tester.pump(const Duration(seconds: 1));
        await openFileInFiles(tester, CodeFiles.socketPath);
      }

      testWidgets(
        'when its agent writes sixty lines at its top, and the file is opened again, '
        'then its card says line 160, where mooring 100 is.',
        (tester) async {
          await given(tester);
          mooringsWritten(backend, swells: 60).complete();

          await openFileInFiles(tester, mooringsPath);
          await deliver(tester);
          await readLineAt(tester, filesCode, mooring(100), under: 165);

          expect(onIn(tester, newNoteCard).single, 'moorings.dart 160');
        },
      );

      testWidgets(
        'when its agent writes sixty lines at its top, the file is opened again, and the note is sent, '
        'then it goes on mooring 100.',
        (tester) async {
          await given(tester);
          mooringsWritten(backend, swells: 60).complete();

          await openFileInFiles(tester, mooringsPath);
          await deliver(tester);
          await readLineAt(tester, filesCode, mooring(100), under: 165);
          await send(tester, words);

          expect(await notedOn(backend, saying: words), (
            line: 160,
            reads: mooring(100),
          ));
        },
      );

      testWidgets(
        'when its agent rewrites mooring 100, and the file is opened again, '
        "then its card says it's outdated.",
        (tester) async {
          await given(tester);
          mooring100Rewritten(backend);

          await openFileInFiles(tester, mooringsPath);
          await deliver(tester);
          await readLineAt(tester, filesCode, mooring100Since, under: 165);

          expect(
            onIn(tester, newNoteCard).single,
            'moorings.dart 100 · outdated',
          );
        },
      );
    },
  );

  group(
    "Given your note on mooring 100 in kestrel's Files, a thread of Design pages', and another file opened since,",
    () {
      late FakeBackend backend;

      Future<void> given(WidgetTester tester) async {
        backend = mooringsOnDisk(from: 60);
        await showKestrelFiles(tester, backend);
        await openFileInFiles(tester, mooringsPath);
        await readLineAt(tester, filesCode, mooring(100), under: 165);
        await ctrlClickLine(tester, mooring(100));
        await send(tester, words);
        await openFileInFiles(tester, CodeFiles.socketPath);
      }

      testWidgets(
        'when its agent writes sixty lines at its top, and the file is opened again, '
        'then its card stands level with mooring 100, and says line 160.',
        (tester) async {
          await given(tester);
          mooringsWritten(backend, swells: 60).complete();

          await openFileInFiles(tester, mooringsPath);
          await deliver(tester);
          await readLineAt(tester, filesCode, mooring(100), under: 165);

          expect(
            (
              level: _levelWith(tester, mooring(100)),
              says: onIn(tester, filesMargin).single,
            ),
            (level: true, says: 'moorings.dart 160'),
          );
        },
      );

      testWidgets(
        'when its agent rewrites mooring 100, and the end of the file is read, '
        "then its card stands level with the file's last line, and says it's outdated.",
        (tester) async {
          await given(tester);
          mooring100Rewritten(backend);

          await openFileInFiles(tester, mooringsPath);
          await deliver(tester);
          await readLineAt(tester, filesCode, mooring(200), under: 165);

          expect(
            (
              level: _levelWith(tester, mooring(200)),
              says: onIn(tester, filesMargin).single,
            ),
            (level: true, says: 'moorings.dart 100 · outdated'),
          );
        },
      );

      testWidgets(
        "when its agent writes sixty lines at its top, and its file is opened from Design pages' Threads, "
        'then the code shows mooring 100.',
        (tester) async {
          await given(tester);
          mooringsWritten(backend, swells: 60).complete();

          await showChat(tester, CodeWork.designPages.id);
          await tester.tap(doorTo(PanelKind.threads));
          await letPageSettle(tester);
          await tester.tap(find.text('$mooringsPath:100'));
          await deliver(tester);
          await letPageSettle(tester);

          expect(
            filesLineText(mooring(100)).hitTestable().evaluate().length,
            1,
          );
        },
      );
    },
  );

  testWidgets(
    "Given threads.md's page in kestrel's Files, its First and Second paragraphs on lines 3 and 5, your change to the Second waiting for Save, and another file opened since, "
    'when its agent writes a New paragraph above them, the file is opened again, and a note is sent on the First paragraph as its page still shows it, '
    'then it goes on the First paragraph, on line 5 now, its card level with it on the page.',
    (tester) async {
      final backend = filesBackend([draftDoc]);
      final web = draftPages();
      await showFilesOn(tester, backend, web);
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await changeBlock(tester, web, 5, 5, 'Second paragraph, changed.');
      await openFileInFiles(tester, CodeFiles.socketPath);
      backend.tellFile(writtenDraftDoc);

      await openFileInFiles(tester, CodeFiles.threadsDoc);
      web.inSight.single.noteOnLines(3, 3, at: firstBlock);
      await letPageSettle(tester);
      await send(tester, words);

      expect(
        (
          went: await notedOn(backend, saying: words),
          says: onIn(tester, filesMargin).single,
          level: _levelWithBlock(tester, firstBlock),
        ),
        (
          went: (line: 5, reads: 'First paragraph.'),
          says: 'threads.md 5',
          level: true,
        ),
      );
    },
  );

  group(
    "Given your note on threads.md's First paragraph, on line 3 of its page in kestrel's Files, a thread of Design pages', your change to its Second, on line 5, waiting for Save, and another file opened since,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      Future<void> given(WidgetTester tester) async {
        backend = filesBackend([draftDoc]);
        web = draftPages();
        await showFilesOn(tester, backend, web);
        await openFileInFiles(tester, CodeFiles.threadsDoc);
        await clickRead(
          tester,
          'First paragraph.',
          'First',
          held: LogicalKeyboardKey.controlLeft,
        );
        await send(tester, words);
        await changeBlock(tester, web, 5, 5, 'Second paragraph, changed.');
        await openFileInFiles(tester, CodeFiles.socketPath);
      }

      testWidgets(
        'when its agent writes a New paragraph above them, and the file is opened again, '
        'then its card says line 5, and stands level with the First paragraph on the page that still shows it on line 3.',
        (tester) async {
          await given(tester);
          backend.tellFile(writtenDraftDoc);

          await openFileInFiles(tester, CodeFiles.threadsDoc);
          await deliver(tester);
          await letPageSettle(tester);

          expect(
            (
              says: onIn(tester, filesMargin).single,
              level: _levelWithBlock(tester, firstBlock),
            ),
            (says: 'threads.md 5', level: true),
          );
        },
      );

      testWidgets(
        "when its agent writes a New paragraph above them, and its file is opened from Design pages' Threads, "
        'then its page goes to the First paragraph, and rings it.',
        (tester) async {
          await given(tester);
          backend.tellFile(writtenDraftDoc);

          await showChat(tester, CodeWork.designPages.id);
          await tester.tap(doorTo(PanelKind.threads));
          await letPageSettle(tester);
          await tester.tap(find.text('${CodeFiles.threadsDoc}:3'));
          await deliver(tester);
          await letPageSettle(tester);

          expect(
            (
              went: web.inSight.single.wentToLines.last,
              ringed: web.inSight.single.layers.last.ringLines,
            ),
            (went: (first: 3, last: 3), ringed: (first: 3, last: 3)),
          );
        },
      );
    },
  );

  testWidgets(
    "Given threads.md's page in kestrel's Files, a save of yours that wrote its First paragraph as two lines and was refused its Second, now on line 6, and another file opened since, "
    'when its agent writes a New paragraph above them, the file is opened again, and a note is sent on the Second paragraph as its page still shows it, '
    'then it goes on the Second paragraph, on line 8 now.',
    (tester) async {
      final backend = filesBackend([draftDoc])
        ..refusesSaves = {(from: 5, to: 5)};
      final web = draftPages();
      await showFilesOn(tester, backend, web);
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await changeBlock(tester, web, 5, 5, 'Second paragraph, changed.');
      await changeBlock(
        tester,
        web,
        3,
        3,
        'First paragraph.\nIts second line.',
      );
      await tester.tap(inHead('Save'));
      await letPageSettle(tester);
      await openFileInFiles(tester, CodeFiles.socketPath);
      backend.tellFile(
        CodeFiles.markdown(
          CodeFiles.threadsDoc,
          '# Draft\n\nNew paragraph.\n\nFirst paragraph.\nIts second line.\n\n'
          'Second paragraph.\n',
        ),
      );

      await openFileInFiles(tester, CodeFiles.threadsDoc);
      web.inSight.single.noteOnLines(6, 6, at: secondBlock);
      await letPageSettle(tester);
      await send(tester, words);

      expect(await notedOn(backend, saying: words), (
        line: 8,
        reads: 'Second paragraph.',
      ));
    },
  );

  testWidgets(
    "Given threads.md's page in kestrel's Files, in Edit with nothing of yours waiting, a New paragraph its agent wrote above its First and Second since, and your note on the Second, which had Files read it again, its page not drawn anew yet, "
    'when a note is sent on the First paragraph as its page still shows it, '
    'then it goes on the First paragraph, on line 5 now, the Second on line 7.',
    (tester) async {
      final backend = filesBackend([draftDoc]);
      final web = draftPages();
      await showFilesOn(tester, backend, web);
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await chooseMode(tester, 'Edit');
      backend
        ..tellFile(writtenDraftDoc)
        ..filesPagesHeld[(CodeFiles.kestrel, CodeFiles.threadsDoc)] =
            Completer<void>().future;
      web.shown.noteOnLines(5, 5, at: secondBlock);
      await letPageSettle(tester);
      await send(tester, 'And this one?');

      web.shown.noteOnLines(3, 3, at: firstBlock);
      await letPageSettle(tester);
      await send(tester, words);

      expect(
        (
          went: await notedOn(backend, saying: words),
          says: onIn(tester, filesMargin).join(', '),
        ),
        (
          went: (line: 5, reads: 'First paragraph.'),
          says: 'threads.md 5, threads.md 7',
        ),
      );
    },
  );

  testWidgets(
    "Given lib/berths.dart in kestrel's Files, whose two berths both close with \"  close();\", "
    'when its agent takes the first berth out, and a note is sent on the second\'s "  close();" as it still shows, '
    "then it goes on the one that's left, on line 3 now.",
    (tester) async {
      final backend = mooringsOnDisk(from: 60)
        ..filesToldAfter = notToldYet
        ..tellFile(CodeFiles.dart(_berthsPath, '$_firstBerth$_secondBerth'));
      await showKestrelFiles(tester, backend);
      await openFileInFiles(tester, _berthsPath);
      backend.tellFile(CodeFiles.dart(_berthsPath, _secondBerth));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.tapAt(wordIn(tester, filesLineText('  close();').last, '('));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await letPageSettle(tester);
      await send(tester, words);

      expect(await notedOn(backend, saying: words), (
        line: 3,
        reads: '  close();',
      ));
    },
  );
}

const _berthsPath = 'lib/berths.dart';
const _firstBerth = 'void north() {\n  open(1);\n  close();\n}\n';
const _secondBerth = 'void south() {\n  open(2);\n  close();\n}\n';

/// Whether the margin's one card stands level with the line reading [text],
/// nearer to it than to the lines beside it.
bool _levelWith(WidgetTester tester, String text) =>
    underLine(
      tester,
      find.descendant(of: filesMargin, matching: find.byType(ThreadCard)),
      line: filesLineText(text),
    ).abs() <
    tester.getSize(filesLineText(text)).height;

/// Whether the margin's one card stands level with the block at [block] in
/// the window of the file's page.
bool _levelWithBlock(WidgetTester tester, Rect block) =>
    (tester
                .getTopLeft(
                  find.descendant(
                    of: filesMargin,
                    matching: find.byType(ThreadCard),
                  ),
                )
                .dy -
            pageTopIn(tester) -
            block.top)
        .abs()
        .round() ==
    0;

/// How many times the margin quotes [line] as it was.
int _quoted(String line) => find
    .descendant(of: filesMargin, matching: find.text(line, findRichText: true))
    .evaluate()
    .length;
