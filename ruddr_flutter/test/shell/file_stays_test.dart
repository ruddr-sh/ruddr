import 'dart:async' show Completer;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart' show deliver;
import '../support/code_read.dart';
import '../support/decision_read.dart' show allAt, topsOf;
import '../support/files_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/reviews.dart' show wordIn;
import '../support/semantics.dart';
import 'files_peek_actions_test.dart' show filesPeek;
import 'files_test.dart' show showKestrelFiles;

// The line you read of a file in Files keeps its place on the screen as what
// stands open over it goes, and as another text of the file takes the place
// of the one kept from before (A575), by the one rule of the review's code
// (code_stays_test.dart).

void main() {
  readsSemantics();

  testWidgets(
    "Given moorings.dart open in kestrel's Files, mooring's definition open under line 60, its last 40 px in sight over the lines you read, "
    'when you press Escape, '
    'then mooring 62 stands where it stood in every frame as the definition folds.',
    (tester) async {
      await showKestrelFiles(tester, mooringsOnDisk(from: 60));
      await openFileInFiles(tester, mooringsPath);
      await readLineAt(tester, filesCode, mooring(55), under: 0);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.tapAt(wordIn(tester, filesLineText(mooring(60)), 'mooring'));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await letPageSettle(tester);
      await scrollPast(tester, filesCode, filesPeek, left: 40);
      final stood = topOf(tester, filesLineText(mooring(62)));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      final tops = await topsOf(tester, filesLineText(mooring(62)));

      expect(tops, allAt(stood));
    },
  );

  group(
    "Given moorings.dart opened again in kestrel's Files, sixty lines written over its first since, its text from before showing while it's read again,",
    () {
      late FakeBackend backend;
      late Completer<void> read;

      setUp(() => backend = mooringsOnDisk(from: 60));

      Future<void> openAgain(WidgetTester tester, {int? line}) async {
        await showKestrelFiles(tester, backend);
        await openFileInFiles(tester, mooringsPath);
        await openFileInFiles(tester, CodeFiles.socketPath);
        read = mooringsWritten(backend, swells: 60);
        if (line == null) {
          await openFileInFiles(tester, mooringsPath);
        } else {
          await openFileInFilesAt(tester, mooringsPath, line);
        }
      }

      testWidgets('and scrolled to mooring 100, '
          'when its text now comes, '
          'then mooring 100 stands where it stood in every frame.', (
        tester,
      ) async {
        await openAgain(tester);
        await readLineAt(tester, filesCode, mooring(100), under: 65);
        final stood = topOf(tester, filesLineText(mooring(100)));

        read.complete();
        await deliver(tester);
        final tops = await topsOf(tester, filesLineText(mooring(100)));

        expect(tops, allAt(stood));
      });

      testWidgets('and left at its top, '
          'when its text now comes, '
          'then the first line written shows where mooring 1 stood.', (
        tester,
      ) async {
        await openAgain(tester);
        final top = topOf(tester, filesLineText(mooring(1)));

        read.complete();
        await deliver(tester);
        final tops = await topsOf(tester, filesLineText(swell(1)));

        expect(tops, allAt(top));
      });

      testWidgets('and gone to its line 160, where mooring 100 was found, '
          'when its text now comes, '
          'then mooring 100 shows where the go landed.', (tester) async {
        await openAgain(tester, line: 160);
        final landed = topOf(tester, filesLineText(mooring(160)));

        read.complete();
        await deliver(tester);
        final tops = await topsOf(tester, filesLineText(mooring(100)));

        expect(tops, allAt(landed));
      });

      testWidgets(
        'and gone to its line 240, past the end of that text, where mooring 180 was found, '
        'when its text now comes, '
        'then mooring 180 shows a third down.',
        (tester) async {
          await openAgain(tester, line: 240);

          read.complete();
          await deliver(tester);
          await letPageSettle(tester);

          final view = codeViewIn(tester, filesCode);
          expect(
            topOf(tester, filesLineText(mooring(180))),
            moreOrLessEquals(view.top + view.height / 3, epsilon: 1),
          );
        },
      );

      testWidgets(
        'and gone to its line 240, past the end of that text, then scrolled to mooring 100, '
        'when its text now comes, '
        'then mooring 100 stands where it stood in every frame.',
        (tester) async {
          await openAgain(tester, line: 240);
          await readLineAt(tester, filesCode, mooring(100), under: 65);
          final stood = topOf(tester, filesLineText(mooring(100)));

          read.complete();
          await deliver(tester);
          final tops = await topsOf(tester, filesLineText(mooring(100)));

          expect(tops, allAt(stood));
        },
      );
    },
  );
}
