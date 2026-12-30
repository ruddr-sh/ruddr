import 'dart:async' show Completer;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show EditableText, FocusManager;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadCard;

import '../support/app.dart' show deliver;
import '../support/chat_menu.dart' show inMenuToast;
import '../support/code_cursor.dart';
import '../support/code_read.dart';
import '../support/decision_read.dart' show allAt, topsOf;
import '../support/files_fixtures.dart';
import '../support/noted_lines.dart';
import '../support/pages.dart' show FakePageWeb, letPageSettle;
import '../support/read_page.dart';
import '../support/reviews.dart' show wordIn;
import '../support/semantics.dart';
import 'files_markdown_test.dart'
    show
        berthsDoc,
        changeBlock,
        draftDoc,
        filesBackend,
        inHead,
        writtenBerthsDoc,
        writtenDraftDoc;
import 'files_test.dart' show ctrlClickLine, showKestrelFiles;

// A file open in Files shows what an agent writes in it, and what you read,
// select, note and edit there stays (A625), on the desktop.

void main() {
  readsSemantics();

  group("Given moorings.dart open at mooring 100 in kestrel's Files,", () {
    late FakeBackend backend;

    Future<void> given(WidgetTester tester) async {
      backend = mooringsOnDisk(from: 60);
      await showKestrelFiles(tester, backend);
      await openFileInFiles(tester, mooringsPath);
      await readLineAt(tester, filesCode, mooring(100), under: 165);
    }

    testWidgets('when its agent writes sixty lines at its top, '
        'then it shows them, mooring 100 where it stood in every frame.', (
      tester,
    ) async {
      await given(tester);
      final stood = topOf(tester, filesLineText(mooring(100)));

      backend.tellFile(mooringsFile(swells: 60));
      await deliver(tester);
      final tops = await topsOf(tester, filesLineText(mooring(100)));

      expect(linesShownIn(tester, filesCode), mooringsCount + 60);
      expect(tops, allAt(stood));
    });

    testWidgets(
      'when it is gone to at mooring 150, and its agent writes sixty lines at its top, '
      'then mooring 150 stands where it stood in every frame.',
      (tester) async {
        await given(tester);
        await openFileInFilesAt(tester, mooringsPath, 150);
        final stood = topOf(tester, filesLineText(mooring(150)));

        backend.tellFile(mooringsFile(swells: 60));
        await deliver(tester);
        final tops = await topsOf(tester, filesLineText(mooring(150)));

        expect(tops, allAt(stood));
      },
    );

    testWidgets(
      'when it is opened again at mooring 150, is read again as it was, and its agent then writes sixty lines at its top, '
      'then mooring 150 stands where it stood in every frame.',
      (tester) async {
        await given(tester);
        await openFileInFiles(tester, CodeFiles.socketPath);
        final read = Completer<void>();
        backend.filesHeld[(CodeFiles.kestrel, mooringsPath)] = read.future;
        await openFileInFilesAt(tester, mooringsPath, 150);
        read.complete();
        await letPageSettle(tester);
        final stood = topOf(tester, filesLineText(mooring(150)));

        backend.tellFile(mooringsFile(swells: 60));
        await deliver(tester);
        final tops = await topsOf(tester, filesLineText(mooring(150)));

        expect(tops, allAt(stood));
      },
    );

    testWidgets(
      'when it is gone to at line 240, past its end, and its agent writes sixty lines at its top, '
      'then mooring 100 stands where it stood in every frame.',
      (tester) async {
        await given(tester);
        await openFileInFilesAt(tester, mooringsPath, 240);
        final stood = topOf(tester, filesLineText(mooring(100)));

        backend.tellFile(mooringsFile(swells: 60));
        await deliver(tester);
        final tops = await topsOf(tester, filesLineText(mooring(100)));

        expect(tops, allAt(stood));
      },
    );

    testWidgets(
      'when its agent writes sixty lines at its top, and its line 240 is gone to before Files is told of them, '
      'then mooring 180, on that line now, shows a third down.',
      (tester) async {
        await given(tester);
        backend
          ..filesToldAfter = notToldYet
          ..tellFile(mooringsFile(swells: 60));

        await openFileInFilesAt(tester, mooringsPath, 240);
        await letPageSettle(tester);

        expect(
          topOf(tester, filesLineText(mooring(180))),
          aThirdDown(tester, filesCode),
        );
      },
    );

    testWidgets(
      'when its agent writes sixty lines at its top, and its line 160 is gone to before Files is told of them, '
      'then mooring 100, on that line now, shows a third down.',
      (tester) async {
        await given(tester);
        backend
          ..filesToldAfter = notToldYet
          ..tellFile(mooringsFile(swells: 60));

        await openFileInFilesAt(tester, mooringsPath, 160);
        await letPageSettle(tester);

        expect(
          topOf(tester, filesLineText(mooring(100))),
          aThirdDown(tester, filesCode),
        );
      },
    );

    testWidgets(
      'when its line 240 is gone to, which its agent wrote after the read on its way back began, '
      'then mooring 180, on that line now, shows a third down.',
      (tester) async {
        await given(tester);
        final way = Completer<void>();
        backend
          ..filesOnTheWay[(CodeFiles.kestrel, mooringsPath)] = way.future
          ..tellFile(mooringsFile(swells: 10));
        await deliver(tester);
        backend
          ..filesToldAfter = notToldYet
          ..tellFile(mooringsFile(swells: 60));

        await openFileInFilesAt(tester, mooringsPath, 240);
        way.complete();
        await letPageSettle(tester);

        expect(
          topOf(tester, filesLineText(mooring(180))),
          aThirdDown(tester, filesCode),
        );
      },
    );

    testWidgets(
      'when its agent cuts it to eighty lines, and its line 160 is gone to before Files is told of that, '
      "then a toast says line 160 isn't in it, and mooring 80, its last, is in sight (A641).",
      (tester) async {
        await given(tester);
        backend
          ..filesToldAfter = notToldYet
          ..tellFile(mooringsFile(count: 80));

        await openFileInFilesAt(tester, mooringsPath, 160);
        await letPageSettle(tester);

        expect(
          (
            says: inMenuToast(
              find.text("Line 160 isn't in moorings.dart"),
            ).evaluate().length,
            last: filesLineText(mooring(80)).hitTestable().evaluate().length,
          ),
          (says: 1, last: 1),
        );
      },
    );

    testWidgets('when its line 240 is gone to, which it does not have, '
        'then a toast says so, mooring 100 where it stood.', (tester) async {
      await given(tester);
      final stood = topOf(tester, filesLineText(mooring(100)));

      await openFileInFilesAt(tester, mooringsPath, 240);

      expect(
        (
          says: inMenuToast(
            find.text("Line 240 isn't in moorings.dart"),
          ).evaluate().length,
          top: topOf(tester, filesLineText(mooring(100))),
        ),
        (says: 1, top: stood),
      );
    });

    testWidgets(
      'when its agent writes ten lines at its top, then fifty more before their code is read, '
      'then it shows them all.',
      (tester) async {
        await given(tester);
        backend
          ..filesTokensHeld[(CodeFiles.kestrel, mooringsPath)] = notToldYet
          ..tellFile(mooringsFile(swells: 10));
        await deliver(tester);
        await letPageSettle(tester);

        backend.tellFile(mooringsFile(swells: 60));
        await deliver(tester);
        await letPageSettle(tester);

        expect(linesShownIn(tester, filesCode), mooringsCount + 60);
      },
    );

    testWidgets(
      'when its agent writes it ten times on end, six lines more each time, '
      'then it shows the last of them, mooring 100 where it stood.',
      (tester) async {
        await given(tester);
        final stood = topOf(tester, filesLineText(mooring(100)));

        for (var time = 1; time <= 10; time++) {
          backend.tellFile(mooringsFile(swells: 6 * time));
        }
        await deliver(tester);
        await letPageSettle(tester);

        expect(
          (
            lines: linesShownIn(tester, filesCode),
            top: topOf(tester, filesLineText(mooring(100))),
          ),
          (lines: mooringsCount + 60, top: stood),
        );
      },
    );

    testWidgets(
      'when mooring 100 is selected to mooring 102, and its agent writes sixty lines at its top, '
      'then what was selected still is.',
      (tester) async {
        await given(tester);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.down(_wordOf(tester, 100));
        await mouse.moveTo(_wordOf(tester, 102));
        await mouse.up();
        await letPageSettle(tester);

        backend.tellFile(mooringsFile(swells: 60));
        await deliver(tester);
        await letPageSettle(tester);

        expect(
          (lines: linesShownIn(tester, filesCode), selected: _selects(tester)),
          (lines: mooringsCount + 60, selected: true),
        );
      },
    );

    testWidgets(
      'when its agent writes sixty lines at its top as mooring 100 is being selected to mooring 102, and the button is let go, '
      'then the moorings you dragged over are selected, and the lines written show.',
      (tester) async {
        await given(tester);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.down(_wordOf(tester, 100));
        await mouse.moveTo(_wordOf(tester, 101));

        backend.tellFile(mooringsFile(swells: 60));
        await deliver(tester);
        await mouse.moveTo(_wordOf(tester, 102));
        await mouse.up();
        await letPageSettle(tester);

        expect(
          (lines: linesShownIn(tester, filesCode), selected: _selects(tester)),
          (lines: mooringsCount + 60, selected: true),
        );
      },
    );

    testWidgets('when its agent rewrites mooring 100, which is selected, '
        'then nothing is selected, and the cursor stays on that line.', (
      tester,
    ) async {
      await given(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.down(_wordOf(tester, 100));
      await mouse.moveTo(_wordOf(tester, 102));
      await mouse.moveTo(_wordOf(tester, 100) + const Offset(60, 0));
      await mouse.up();
      await letPageSettle(tester);

      mooring100Rewritten(backend);
      await deliver(tester);
      await letPageSettle(tester);

      expect(
        (
          selected: selectedIn(tester, filesCode),
          cursor: caretIn(tester, filesCode)?.line,
        ),
        (selected: '', cursor: mooring100Since),
      );
    });

    testWidgets(
      'when a note is being written on mooring 100, and its agent writes sixty lines at its top, '
      'then the note keeps its words, the keys and its place beside mooring 100, and says line 160.',
      (tester) async {
        await given(tester);
        await ctrlClickLine(tester, mooring(100));
        await tester.enterText(newNoteBox, 'Is this one');
        await letPageSettle(tester);
        final stood = tester.getTopLeft(newNoteCard).dy;

        backend.tellFile(mooringsFile(swells: 60));
        await deliver(tester);
        await letPageSettle(tester);

        final box = tester.widget<EditableText>(newNoteBox);
        expect(
          (
            words: box.controller.text,
            keys: FocusManager.instance.primaryFocus == box.focusNode,
            top: tester.getTopLeft(newNoteCard).dy,
            says: onIn(tester, newNoteCard).single,
          ),
          (
            words: 'Is this one',
            keys: true,
            top: stood,
            says: 'moorings.dart 160',
          ),
        );
      },
    );

    testWidgets('when another file is opened in its place, '
        'then no write of it is asked of the server any more.', (tester) async {
      await given(tester);

      await openFileInFiles(tester, CodeFiles.socketPath);

      expect(backend.filesOpen, [(CodeFiles.kestrel, CodeFiles.socketPath)]);
    });

    testWidgets(
      'when its agent deletes it, writes it again with sixty lines more, and it is opened again, '
      'then it shows them.',
      (tester) async {
        await given(tester);
        backend.tellFileGone(CodeFiles.kestrel, mooringsPath);
        await deliver(tester);
        await letPageSettle(tester);

        backend.tellFile(mooringsFile(swells: 60));
        await deliver(tester);
        await openFileInFiles(tester, mooringsPath);
        await deliver(tester);

        expect(linesShownIn(tester, filesCode), mooringsCount + 60);
      },
    );
  });

  testWidgets(
    "Given threads.md's page of 120 berths in kestrel's Files, scrolled into the 3rd, "
    'when its agent writes a New paragraph over the first, '
    'then the 3rd stands where it stood, the page that much further down.',
    (tester) async {
      final backend = filesBackend([berthsDoc]);
      await showFilesOn(tester, backend, FakePageWeb());
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await readDownTo(tester, 100);
      final stood = tester.getTopLeft(textOfRead(berth(3))).dy;

      backend.tellFile(writtenBerthsDoc);
      await deliver(tester);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(textOfRead(berth(3))).dy,
        moreOrLessEquals(stood, epsilon: 1),
      );
      expect(depthOfRead(tester), greaterThan(100));
    },
  );

  group(
    "Given threads.md's page in kestrel's Files, its First and Second paragraphs on lines 3 and 5,",
    () {
      late FakeBackend backend;

      Future<void> given(WidgetTester tester) async {
        backend = filesBackend([draftDoc]);
        await showFilesOn(tester, backend, FakePageWeb());
        await openFileInFiles(tester, CodeFiles.threadsDoc);
      }

      testWidgets(
        'when a change of yours to its Second waits for Save, and its agent writes a New one above, '
        'then its page stays on the text your change is on, and the change waits.',
        (tester) async {
          await given(tester);
          await changeBlock(
            tester,
            'Second paragraph.',
            'Second paragraph, changed.',
          );

          backend.tellFile(writtenDraftDoc);
          await deliver(tester);
          await letPageSettle(tester);

          expect(
            (
              yours: readBlock('Second paragraph, changed.').evaluate().length,
              its: readBlock('New paragraph.').evaluate().length,
              waits: inHead('1 change').evaluate().length,
            ),
            (yours: 1, its: 0, waits: 1),
          );
        },
      );

      testWidgets(
        'when a note is sent on its First, and its agent writes a New one above, '
        "then the note's card stands level with the First, on line 5 of the page now.",
        (tester) async {
          await given(tester);
          await clickRead(
            tester,
            'First paragraph.',
            'First',
            held: LogicalKeyboardKey.controlLeft,
          );
          await tester.enterText(newNoteBox, 'Is this one still so?');
          await letPageSettle(tester);
          await tester.tap(
            find.descendant(
              of: newNoteCard,
              matching: find.bySemanticsLabel('Send'),
            ),
          );
          await letPageSettle(tester);

          backend.tellFile(writtenDraftDoc);
          await deliver(tester);
          await letPageSettle(tester);

          expect(
            (
              says: onIn(tester, filesMargin).single,
              under: underRead(
                tester,
                find.byType(ThreadCard),
                'First paragraph.',
              ),
            ),
            (says: 'threads.md 5', under: 0),
          );
        },
      );
    },
  );
}

/// Whether the code selects from mooring 100 to mooring 102, as a drag from
/// the one's word to the other's does.
bool _selects(WidgetTester tester) => RegExp(
  r'^\w*\(100\);\n  mooring\(101\);\n  \w*$',
).hasMatch(selectedIn(tester, filesCode));

/// The middle of the word mooring on mooring [n]'s line, in the window.
Offset _wordOf(WidgetTester tester, int n) =>
    wordIn(tester, filesLineText(mooring(n)), 'mooring');
