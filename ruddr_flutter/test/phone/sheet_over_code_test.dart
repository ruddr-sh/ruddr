import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewPhoneLine;
import 'package:ruddr_flutter/src/widgets/popover.dart' show SheetGrab;

import '../shell/review_note_in_sight_test.dart' show noteOnLine, reviewOfLines;
import '../support/builds.dart';
import '../support/files_fixtures.dart';
import '../support/motion.dart' show eachFrame, motionLimit;
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show raiseKeyboard;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show inFileScreen, inFileSheet, showFilesOnPhone;
import 'note_lines_in_sight_test.dart' show keyboard, lineReading;

// A600: the phone's code stands still under the sheet of its threads, in a
// review and in Files: as the sheet rises, as your finger draws it and as
// the keyboard lifts it, none of the code's lines builds (the owner,
// 2026-12-22: "a laggy page behind a sheet"). The lines you write on still
// come up over it, note_lines_in_sight_test.dart, and a finger that holds
// lines still scrolls the code on over it, code_hold_test.dart.

/// The grab of the sheet over the review's code, and over a file's in Files.
/// Read anew each time: a finder by its words needs a test's semantics.
Finder get reviewGrab => inReviewSheet(find.byType(SheetGrab));
Finder get fileGrab => inFileSheet(find.byType(SheetGrab));

/// How many of the code's lines built while [during] ran.
Future<int> linesBuilt(Future<void> Function() during) =>
    buildsOf<ReviewPhoneLine>(during);

/// Where the top of the sheet that holds [grab] stands in each frame as it
/// rises, from the first that shows it, until nothing moves any more.
Future<List<double>> topsAsItRises(WidgetTester tester, Finder grab) async {
  final tops = await eachFrame(
    tester,
    motionLimit,
    () => grab.evaluate().isEmpty ? null : topOf(tester, grab),
  );
  await letPageSettle(tester);
  return [...tops.nonNulls, topOf(tester, grab)];
}

/// Whether [tops] hold a frame of the rise between its first and its last.
bool seenOnItsWay(List<double> tops) =>
    tops.any((top) => top < tops.first && top > tops.last);

/// Draws the sheet by [grab], [by] points a frame, down when more than
/// zero, one frame each, and lets it go where it is, and waits out what that
/// moves: gives back the lowest its top stood under the finger.
Future<double> drawSheet(WidgetTester tester, Finder grab, List<int> by) async {
  final finger = await tester.startGesture(tester.getCenter(grab));
  var lowest = topOf(tester, grab);
  for (final step in by) {
    await finger.moveBy(Offset(0, step.toDouble()));
    await tester.pump();
    lowest = math.max(lowest, topOf(tester, grab));
  }
  await finger.up();
  await letPageSettle(tester);
  return lowest;
}

/// Where the top of the sheet that holds [grab] stands, by its grab.
double topOf(WidgetTester tester, Finder grab) => tester.getRect(grab).top;

/// Whether the sheet that holds [grab] stands where it did, at [top].
bool standsAt(WidgetTester tester, Finder grab, double top) =>
    (topOf(tester, grab) - top).abs() < precisionErrorTolerance;

/// Down 60 points, the first 20 past the slop, and back up 60.
const downAndBack = [20, 10, 10, 10, 10, -10, -10, -10, -10, -10, -10];

void main() {
  readsSemantics();

  group(
    'Given the review of helpers.dart, sixty lines long, open on the phone, your note on its eighth line,',
    () {
      late FakeBackend backend;

      setUp(() => backend = reviewOfLines(60, notes: [noteOnLine(8)]));

      Future<void> openCode(WidgetTester tester) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'helpers.dart');
      }

      testWidgets('when a tap on the line opens its thread, '
          "then none of the code's lines builds as the sheet rises (A600).", (
        tester,
      ) async {
        await openCode(tester);

        await tester.tap(lineReading('line8'));
        // The tap's own frame, which begins it.
        await tester.pump();
        late List<double> tops;
        final built = await linesBuilt(
          () async => tops = await topsAsItRises(tester, reviewGrab),
        );

        expect(
          (built: built, seenOnItsWay: seenOnItsWay(tops)),
          (built: 0, seenOnItsWay: true),
        );
      });

      group('its thread open in the sheet,', () {
        Future<void> openThread(WidgetTester tester) async {
          await openCode(tester);
          await tester.tap(lineReading('line8'));
          await letPageSettle(tester);
        }

        testWidgets(
          'when the sheet is drawn down 60 points, back up and let go, '
          "then it follows the finger down and stands where it did, and none of the code's lines built (A600).",
          (tester) async {
            await openThread(tester);
            final rested = topOf(tester, reviewGrab);

            late double lowest;
            final built = await linesBuilt(
              () async =>
                  lowest = await drawSheet(tester, reviewGrab, downAndBack),
            );

            expect(
              (
                built: built,
                followed: lowest > rested,
                back: standsAt(tester, reviewGrab, rested),
              ),
              (built: 0, followed: true, back: true),
            );
          },
        );

        testWidgets(
          'when its box is tapped and the keyboard comes up, '
          "then the sheet stands higher, and none of the code's lines built (A600).",
          (tester) async {
            await openThread(tester);
            final rested = topOf(tester, reviewGrab);

            await tester.tap(inReviewSheet(find.byType(EditableText)));
            final built = await linesBuilt(() async {
              await raiseKeyboard(tester, keyboard);
              await letPageSettle(tester);
            });

            expect(
              (built: built, higher: topOf(tester, reviewGrab) < rested),
              (built: 0, higher: true),
            );
          },
        );
      });
    },
  );

  group(
    "Given a file of sixty lines open in kestrel's Files on the phone, your note on its lines 7 to 13,",
    () {
      Future<void> openFile(WidgetTester tester) async {
        await showFilesOnPhone(
          tester,
          CodeFiles.backend(
            chats: CodeWork.chats,
            worktrees: CodeFiles.worktrees,
            files: [
              CodeFiles.dart(
                CodeFiles.socketPath,
                [for (var n = 1; n <= 60; n++) 'f$n();'].join('\n'),
              ),
            ],
            notes: [CodeFiles.macNote],
            said: {
              CodeFiles.macNote.id: [CodeFiles.macNoteWords],
            },
          ),
        );
        await openFileInFiles(tester, CodeFiles.socketPath);
      }

      testWidgets('when a tap on one of them opens its thread, '
          "then none of the code's lines builds as the sheet rises (A600).", (
        tester,
      ) async {
        await openFile(tester);

        await tester.tap(inFileScreen(lineReading('f8();')));
        // The tap's own frame, which begins it.
        await tester.pump();
        late List<double> tops;
        final built = await linesBuilt(
          () async => tops = await topsAsItRises(tester, fileGrab),
        );

        expect(
          (built: built, seenOnItsWay: seenOnItsWay(tops)),
          (built: 0, seenOnItsWay: true),
        );
      });

      testWidgets(
        'its thread open in the sheet, '
        'when the sheet is drawn down 60 points, back up and let go, '
        "then it follows the finger down and stands where it did, and none of the code's lines built (A600).",
        (tester) async {
          await openFile(tester);
          await tester.tap(inFileScreen(lineReading('f8();')));
          await letPageSettle(tester);
          // Its words come a frame after its sheet, which grows for them.
          await letPageSettle(tester);
          final rested = topOf(tester, fileGrab);

          late double lowest;
          final built = await linesBuilt(
            () async => lowest = await drawSheet(tester, fileGrab, downAndBack),
          );

          expect(
            (
              built: built,
              followed: lowest > rested,
              back: standsAt(tester, fileGrab, rested),
            ),
            (built: 0, followed: true, back: true),
          );
        },
      );
    },
  );
}
