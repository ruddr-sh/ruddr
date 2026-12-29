import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewPhoneLine;

import '../support/code_read.dart';
import '../support/decision_read.dart' show allAt, topsOf;
import '../support/motion.dart' show settle;
import '../support/reviews.dart';
import '../support/semantics.dart';

// The line you read of the phone's code keeps its place on the screen,
// whatever changes around it (A575), as the desktop's does: the one under
// your finger first, then the one you tapped last, else the first whole in
// sight. The phone's threads stand in its sheet, out of its code.

/// Opens the review of the moorings on the phone, on their lines.
Future<void> _openMooringsOnPhone(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await openReviewOnPhone(tester, backend);
  await openOnPhone(tester, 'moorings.dart');
  await settle(tester);
}

/// The line reading [text] of the review's code.
Finder _line(String text) => inPhoneCode(
  find.byWidgetPredicate(
    (widget) => widget is ReviewPhoneLine && widget.row.line.text == text,
  ),
);

void main() {
  readsSemantics();

  group(
    'Given a change on the phone that takes out twelve ropes over mooring 41,',
    () {
      late FakeBackend backend;

      setUp(() => backend = mooringsBackend());

      testWidgets(
        'and the last three of them in sight over the lines you read, '
        'when you mark it reviewed on your PC, '
        'then mooring 41 stands where it stood in every frame as they fold away.',
        (tester) async {
          await _openMooringsOnPhone(tester, backend);
          await readLineAt(tester, phoneCode, rope(10), under: 0);
          final stood = topOf(tester, _line(mooring(41)));

          await reviewComes(
            tester,
            backend,
            mooringsReview(marked: {ropesOut}),
          );
          final tops = await topsOf(tester, _line(mooring(41)));

          expect(tops, allAt(stood));
        },
      );

      testWidgets(
        'and your finger down on mooring 43 under them, all in sight, '
        'when you mark it reviewed on your PC, '
        'then mooring 43 stands where it stood in every frame.',
        (tester) async {
          await _openMooringsOnPhone(tester, backend);
          await readLineAt(tester, phoneCode, mooring(36), under: -5);
          final finger = await tester.startGesture(
            tester.getCenter(_line(mooring(43))),
          );
          addTearDown(finger.cancel);
          final stood = topOf(tester, _line(mooring(43)));

          await reviewComes(
            tester,
            backend,
            mooringsReview(marked: {ropesOut}),
          );
          final tops = await topsOf(tester, _line(mooring(43)));

          expect(tops, allAt(stood));
        },
      );

      testWidgets('and mooring 43 tapped under them, all in sight, '
          'when you mark it reviewed on your PC, '
          'then mooring 43 stands where it stood in every frame.', (
        tester,
      ) async {
        await _openMooringsOnPhone(tester, backend);
        await readLineAt(tester, phoneCode, mooring(36), under: -5);
        await tester.tap(_line(mooring(43)));
        await settle(tester);
        final stood = topOf(tester, _line(mooring(43)));

        await reviewComes(tester, backend, mooringsReview(marked: {ropesOut}));
        final tops = await topsOf(tester, _line(mooring(43)));

        expect(tops, allAt(stood));
      });
    },
  );

  group('Given moorings.dart read in the review on the phone,', () {
    late FakeBackend backend;

    setUp(() => backend = mooringsBackend());

    testWidgets('and mooring 100 in sight, '
        "when an agent's commit writes sixty lines over its first line, "
        'then mooring 100 stands where it stood.', (tester) async {
      await _openMooringsOnPhone(tester, backend);
      await readLineAt(tester, phoneCode, mooring(100), under: 65);
      final stood = topOf(tester, _line(mooring(100)));

      await reviewComes(tester, backend, mooringsReview(swells: 60));

      expect(
        topOf(tester, _line(mooring(100))),
        moreOrLessEquals(stood, epsilon: .01),
      );
    });

    testWidgets(
      'and mooring 100 in sight, '
      "when an agent's commit writes sixty lines over its first line, its lines still on their way, its diff comes and then its text, "
      'then mooring 100 stands where it stood in every frame from its diff on.',
      (tester) async {
        await _openMooringsOnPhone(tester, backend);
        await readLineAt(tester, phoneCode, mooring(100), under: 65);
        final stood = topOf(tester, _line(mooring(100)));

        await reviewComes(
          tester,
          backend,
          mooringsReview(swells: 60, stage: CommitStage.coming),
        );
        await reviewComes(
          tester,
          backend,
          mooringsReview(swells: 60, stage: CommitStage.linesAlone),
        );
        final byDiff = await topsOf(tester, _line(mooring(100)));
        await reviewComes(tester, backend, mooringsReview(swells: 60));
        final byText = await topsOf(tester, _line(mooring(100)));

        expect([...byDiff, ...byText], allAt(stood));
      },
    );

    testWidgets('and its first lines in sight, the code at its top, '
        "when an agent's commit writes sixty lines over its first line, "
        'then the first line it wrote shows where mooring 1 stood.', (
      tester,
    ) async {
      await _openMooringsOnPhone(tester, backend);
      final top = topOf(tester, _line(mooring(1)));

      await reviewComes(tester, backend, mooringsReview(swells: 60));

      expect(
        topOf(tester, _line(swell(1))),
        moreOrLessEquals(top, epsilon: .01),
      );
    });

    testWidgets('and the code scrolled to its foot, its last line at the top, '
        "when an agent's commit writes sixty lines over its first line, "
        'then its last line stands where it stood, the code at its foot.', (
      tester,
    ) async {
      await _openMooringsOnPhone(tester, backend);
      await toFoot(tester, phoneCode);
      final stood = topOf(tester, _line(mooring(200)));

      await reviewComes(tester, backend, mooringsReview(swells: 60));

      expect(
        (
          by: (topOf(tester, _line(mooring(200))) - stood).round(),
          short: shortOfFoot(tester, phoneCode).round(),
        ),
        (by: 0, short: 0),
      );
    });
  });
}
