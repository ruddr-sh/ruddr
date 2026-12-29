import 'dart:async' show Completer;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewPhoneCode;

import '../support/app.dart' show deliver;
import '../support/code_read.dart';
import '../support/decision_read.dart' show allAt, topsOf;
import '../support/files_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/reviews.dart' show lineTextReading;
import '../support/semantics.dart';
import 'files_test.dart' show inFileScreen, showFilesOnPhone;

// The line you read of a file on the phone keeps its place on the screen as
// another text of it takes the place of the one kept from before (A575), as
// the desktop's does (test/shell/file_stays_test.dart).

Finder get _code => inFileScreen(find.byType(ReviewPhoneCode));

/// The line reading [text] of the file's code.
Finder _line(String text) => inFileScreen(lineTextReading(text));

void main() {
  readsSemantics();

  group(
    "Given moorings.dart opened again in kestrel's Files on the phone, sixty lines written over its first since, its text from before showing while it's read again,",
    () {
      late FakeBackend backend;
      late Completer<void> read;

      setUp(() => backend = mooringsOnDisk(from: 60));

      Future<void> openAgain(WidgetTester tester, {int? line}) async {
        await showFilesOnPhone(tester, backend);
        await openFileInFiles(tester, mooringsPath);
        await tester.binding.handlePopRoute();
        await letPageSettle(tester);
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
        await readLineAt(tester, _code, mooring(100), under: 65);
        final stood = topOf(tester, _line(mooring(100)));

        read.complete();
        await deliver(tester);
        final tops = await topsOf(tester, _line(mooring(100)));

        expect(tops, allAt(stood));
      });

      testWidgets('and left at its top, '
          'when its text now comes, '
          'then the first line written shows where mooring 1 stood.', (
        tester,
      ) async {
        await openAgain(tester);
        final top = topOf(tester, _line(mooring(1)));

        read.complete();
        await deliver(tester);
        final tops = await topsOf(tester, _line(swell(1)));

        expect(tops, allAt(top));
      });

      testWidgets('and gone to its line 160, where mooring 100 was found, '
          'when its text now comes, '
          'then mooring 100 shows where the go landed.', (tester) async {
        await openAgain(tester, line: 160);
        final landed = topOf(tester, _line(mooring(160)));

        read.complete();
        await deliver(tester);
        final tops = await topsOf(tester, _line(mooring(100)));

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

          final view = codeViewIn(tester, _code);
          expect(
            topOf(tester, _line(mooring(180))),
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
          await readLineAt(tester, _code, mooring(100), under: 65);
          final stood = topOf(tester, _line(mooring(100)));

          read.complete();
          await deliver(tester);
          final tops = await topsOf(tester, _line(mooring(100)));

          expect(tops, allAt(stood));
        },
      );
    },
  );
}
