import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/file_threads.dart' show NewFileNote;
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewPhoneCode;

import '../shell/files_markdown_test.dart'
    show berthsDoc, filesBackend, writtenBerthsDoc;
import '../support/app.dart' show deliver;
import '../support/chat_menu.dart' show inMenuToast;
import '../support/code_read.dart';
import '../support/decision_read.dart' show allAt, topsOf;
import '../support/files_fixtures.dart';
import '../support/noted_lines.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/read_page.dart';
import '../support/reviews.dart' show lineTextReading;
import '../support/semantics.dart';
import 'file_note_lines_test.dart' show beginNote, openMooring100, tapSend;
import 'files_test.dart' show inFileScreen, inFileSheet, showFilesOnPhone;

// A file open in Files shows what an agent writes in it, and what you read,
// hold and note there stays (A625), on the phone, as on the desktop
// (test/shell/file_follows_test.dart).

void main() {
  readsSemantics();

  group("Given moorings.dart open at mooring 100 on the phone's Files,", () {
    late FakeBackend backend;

    setUp(() => backend = mooringsOnDisk(from: 60));

    testWidgets('when its agent writes sixty lines at its top, '
        'then it shows them, mooring 100 where it stood in every frame.', (
      tester,
    ) async {
      await openMooring100(tester, backend);
      final stood = topOf(tester, _line(100));

      backend.tellFile(mooringsFile(swells: 60));
      await deliver(tester);
      final tops = await topsOf(tester, _line(100));

      expect(linesShownIn(tester, inFileScreen(_code)), mooringsCount + 60);
      expect(tops, allAt(stood));
    });

    testWidgets(
      'when its agent writes sixty lines at its top, and its line 240 is gone to before Files is told of them, '
      'then mooring 180, on that line now, shows a third down.',
      (tester) async {
        await openMooring100(tester, backend);
        backend
          ..filesToldAfter = notToldYet
          ..tellFile(mooringsFile(swells: 60));

        await openFileInFilesAt(tester, mooringsPath, 240);
        await letPageSettle(tester);

        expect(topOf(tester, _line(180)), aThirdDown(tester, _code));
      },
    );

    testWidgets(
      'when its agent writes sixty lines at its top, and its line 160 is gone to before Files is told of them, '
      'then mooring 100, on that line now, shows a third down.',
      (tester) async {
        await openMooring100(tester, backend);
        await readLineAt(tester, _code, mooring(40), under: 65);
        backend
          ..filesToldAfter = notToldYet
          ..tellFile(mooringsFile(swells: 60));

        await openFileInFilesAt(tester, mooringsPath, 160);
        await letPageSettle(tester);

        expect(topOf(tester, _line(100)), aThirdDown(tester, _code));
      },
    );

    testWidgets(
      'when its agent cuts it to eighty lines, and its line 160 is gone to before Files is told of that, '
      "then a toast says line 160 isn't in it, and mooring 80, its last, is in sight (A641).",
      (tester) async {
        await openMooring100(tester, backend);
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
            last: _line(80).hitTestable().evaluate().length,
          ),
          (says: 1, last: 1),
        );
      },
    );

    testWidgets('when its line 240 is gone to, which it does not have, '
        'then a toast says so, mooring 100 where it stood.', (tester) async {
      await openMooring100(tester, backend);
      final stood = topOf(tester, _line(100));

      await openFileInFilesAt(tester, mooringsPath, 240);

      expect(
        (
          says: inMenuToast(
            find.text("Line 240 isn't in moorings.dart"),
          ).evaluate().length,
          top: topOf(tester, _line(100)),
        ),
        (says: 1, top: stood),
      );
    });

    testWidgets(
      'when its agent writes it ten times on end, six lines more each time, '
      'then it shows the last of them, mooring 100 where it stood.',
      (tester) async {
        await openMooring100(tester, backend);
        final stood = topOf(tester, _line(100));

        for (var time = 1; time <= 10; time++) {
          backend.tellFile(mooringsFile(swells: 6 * time));
        }
        await deliver(tester);
        await letPageSettle(tester);

        expect(
          (
            lines: linesShownIn(tester, inFileScreen(_code)),
            top: topOf(tester, _line(100)),
          ),
          (lines: mooringsCount + 60, top: stood),
        );
      },
    );

    testWidgets(
      'when its agent writes sixty lines at its top as a finger holds mooring 100, and a note is sent once it lifts, '
      'then the note goes on mooring 100, on line 160 now.',
      (tester) async {
        await openMooring100(tester, backend);
        final finger = await tester.startGesture(tester.getCenter(_line(100)));
        await tester.pump(const Duration(seconds: 1));

        backend.tellFile(mooringsFile(swells: 60));
        await deliver(tester);
        await finger.up();
        await letPageSettle(tester);
        await tester.enterText(
          inFileSheet(find.byType(EditableText)).last,
          _words,
        );
        await tester.pump();
        await tapSend(tester);

        expect(await notedOn(backend, saying: _words), (
          line: 160,
          reads: mooring(100),
        ));
      },
    );

    testWidgets(
      'when a note is being written on mooring 100, and its agent writes sixty lines at its top, '
      'then its sheet keeps your words, and says line 160.',
      (tester) async {
        await openMooring100(tester, backend);
        await beginNote(tester, 'Is this one');

        backend.tellFile(mooringsFile(swells: 60));
        await deliver(tester);
        await letPageSettle(tester);

        expect(
          (
            words: tester
                .widget<EditableText>(
                  inFileSheet(find.byType(EditableText)).last,
                )
                .controller
                .text,
            says: onIn(tester, find.byType(NewFileNote)).single,
          ),
          (words: 'Is this one', says: 'moorings.dart 160'),
        );
      },
    );

    testWidgets(
      'when its agent deletes it, writes it again with sixty lines more, and it is opened again, '
      'then it shows them.',
      (tester) async {
        await openMooring100(tester, backend);
        backend.tellFileGone(CodeFiles.kestrel, mooringsPath);
        await deliver(tester);
        await letPageSettle(tester);

        backend.tellFile(mooringsFile(swells: 60));
        await deliver(tester);
        await openFileInFiles(tester, mooringsPath);
        await deliver(tester);

        expect(linesShownIn(tester, inFileScreen(_code)), mooringsCount + 60);
      },
    );
  });

  testWidgets(
    "Given threads.md's page of 120 berths on the phone's Files, scrolled into the 3rd, "
    'when its agent writes a New paragraph over the first, '
    'then the 3rd stands where it stood, the page that much further down.',
    (tester) async {
      final backend = filesBackend([berthsDoc]);
      await showFilesOnPhone(tester, backend);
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
}

const _words = 'Is this one still in use?';

/// The phone's code of the file.
final _code = find.byType(ReviewPhoneCode);

/// Mooring [n]'s line on the phone.
Finder _line(int n) => inFileScreen(lineTextReading(mooring(n)));
