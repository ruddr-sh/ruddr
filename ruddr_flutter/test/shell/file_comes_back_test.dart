import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart' show PhoneShell;
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewPhoneCode;

import '../phone/files_test.dart' show inFileScreen;
import '../support/code_read.dart';
import '../support/files_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show setWindowSize;
import '../support/reviews.dart' show lineTextReading;
import '../support/semantics.dart';
import '../support/threads.dart' show iconNamed;
import '../support/work_fixtures.dart' show CodeWork, startOnKestrel;
import 'code_door_test.dart' show openCodeDoor, showDoorsFiles;
import 'files_test.dart' show showKestrelFiles;

// A file you come back to stands at the line you were reading, whichever way
// you left it (A641), as a review does (review_comes_back_test.dart); by
// another chat or a restart, start_code_place_test.dart.

/// The desktop's window, and one as narrow as the phone's frame.
const _wide = Size(1280, 800);
const _narrow = Size(500, 800);

Finder get _phoneCode => inFileScreen(find.byType(ReviewPhoneCode));

/// How far down the desktop's code, or the phone's, mooring [n] stands, in
/// the app's own points, which the phone's frame draws larger
/// ([PhoneShell.zoom]).
double _downTheDesktops(WidgetTester tester, int n) =>
    topOf(tester, filesLineText(mooring(n))) -
    codeViewIn(tester, filesCode).top;
double _downThePhones(WidgetTester tester, int n) =>
    (topOf(tester, inFileScreen(lineTextReading(mooring(n)))) -
        codeViewIn(tester, _phoneCode).top) /
    PhoneShell.zoom;

/// Sizes the window [size], and waits out what that moves.
Future<void> _sized(WidgetTester tester, Size size) async {
  setWindowSize(tester, size);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given moorings.dart read to mooring 100 in kestrel's Files, 65 px down its code, in a window 1280 wide,",
    () {
      Future<void> given(WidgetTester tester) async {
        await showKestrelFiles(tester, mooringsOnDisk(from: 60));
        await _sized(tester, _wide);
        await openFileInFiles(tester, mooringsPath);
        await readLineAt(tester, filesCode, mooring(100), under: 65);
      }

      testWidgets("when the window is made as narrow as the phone's frame, "
          'then mooring 100 stands 65 px down its code there (A641).', (
        tester,
      ) async {
        await given(tester);

        await _sized(tester, _narrow);

        expect(_downThePhones(tester, 100), moreOrLessEquals(65, epsilon: 1));
      });

      testWidgets(
        "when the window is made as narrow as the phone's frame, moorings.dart is read on to mooring 60 there, and the window is widened again, "
        'then mooring 60 stands as far down its code (A641).',
        (tester) async {
          await given(tester);

          await _sized(tester, _narrow);
          await readLineAt(tester, _phoneCode, mooring(60), under: 65);
          await _sized(tester, _wide);

          expect(
            _downTheDesktops(tester, 60),
            moreOrLessEquals(65, epsilon: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given kestrel-optimizer's moorings.dart read to mooring 100 at Optimizer's Code door, 65 px down its code, "
    'when Expand is clicked, '
    'then mooring 100 stands as far down its code given the window (A641).',
    (tester) async {
      final backend = CodeWork.backend(
        worktrees: CodeFiles.worktrees,
        files: [
          ...CodeFiles.files,
          mooringsFile(worktree: CodeFiles.optimizer),
        ],
      );
      await startOnKestrel(tester, backend);
      await openCodeDoor(tester, CodeWork.optimizer.id);
      await showDoorsFiles(tester);
      await openInTree(tester, ['lib', 'moorings.dart']);
      await readLineAt(tester, filesCode, mooring(100), under: 65);

      await tester.tap(iconNamed('Expand'));
      await letPageSettle(tester);

      expect(_downTheDesktops(tester, 100), moreOrLessEquals(65, epsilon: 1));
    },
  );
}
