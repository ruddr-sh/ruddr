import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;

import '../support/captures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of a review read in stages beside design page 37's What you see
// (A169): the list first, the open file's code on its way where it will
// stand; then its code bare; then its colours and its commit.

/// The lines of lib/review/stages.dart, 800 of Dart, each stage saying it
/// [shows]: too long to colour before they show.
///
/// The captures of its colours coming take lines of their own: a read of
/// colours a test leaves on its way answers no later test of its file, and
/// the grammars' thread joins a read of the same text to it.
List<String> stagesLines(String shows) => [
  for (var stage = 1; stage <= 160; stage++) ...[
    '/// The stage $stage of a review as it opens.',
    'final stage$stage = ReviewStage(',
    '  number: $stage,',
    "  shows: '$shows',",
    ');',
  ],
];

/// The review of the branch "stages", sent in stages: lib/review/stages.dart
/// adding [lines], lib/review/stages_view.dart and
/// test/review/stages_test.dart a few lines each, all by one commit, "feat:
/// Read a review in stages".
FakeBackend stagesBackend(List<String> lines) => stagedReview(
  [
    addedFile('lib/review/stages.dart', 's1', lines, by: ReviewPage.second),
    addedFile('lib/review/stages_view.dart', 's2', [
      "import 'stages.dart';",
      '',
      '/// The stages as the review draws them.',
      'final shown = [stage1, stage2, stage3];',
    ], by: ReviewPage.second),
    addedFile('test/review/stages_test.dart', 's3', [
      "import 'package:test/test.dart';",
      '',
      'void main() {',
      "  test('the list shows first', () {});",
      '}',
    ], by: ReviewPage.second),
  ],
  commits: [
    stagesCommit(ReviewPage.second, 'feat: Read a review in stages', [
      's1',
      's2',
      's3',
    ]),
  ],
);

/// The review given the window, lib/review/stages.dart adding [lines], the
/// server holding them until the line reading them shows; [held] lets them
/// go.
Future<void> showStagesList(
  WidgetTester tester,
  List<String> lines,
  Completer<void> held,
) async {
  final backend = stagesBackend(lines);
  backend.reviewChangesWait.add(held.future);
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await tester.pump(onItsWayAfter);
}

/// The review given the window, lib/review/stages.dart's [lines] come
/// after the line reading them showed, their colours still on their way.
Future<void> showStagesCode(WidgetTester tester, List<String> lines) async {
  final held = Completer<void>();
  await showStagesList(tester, lines, held);
  held.complete();
  await letPageSettle(tester);
}

/// The review given the window, lib/review/stages.dart's [lines] come, and
/// then their colours.
Future<void> showStagesColours(WidgetTester tester, List<String> lines) async {
  await showStagesCode(tester, lines);
  await codeThreadAnswered(tester);
  await letPageSettle(tester);
}

void main() {
  setUpAll(startCodeThread);

  testWidgets(
    'Given the review of the branch "stages", sent in stages, its file lib/review/stages.dart adding 800 lines, in the light theme, '
    'when its review opens given the window, the server holding the lines it reads first until the line reading them shows, and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      await showStagesList(
        tester,
        stagesLines('its list, then its code'),
        held,
      );

      final size = await captureWindow(tester, 'review-stages-list.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review of the branch "stages", sent in stages, its file lib/review/stages.dart adding 800 lines, in the dark theme, '
    'when its review opens given the window, the server holding the lines it reads first until the line reading them shows, and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      await showStagesList(
        tester,
        stagesLines('its list, then its code'),
        held,
      );

      final size = await captureWindow(tester, 'review-stages-list.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review of the branch "stages", sent in stages, its file lib/review/stages.dart adding 800 lines, in the light theme, '
    'when its review opens given the window, its lines come before their colours, and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showStagesCode(tester, stagesLines('its list, then its code'));

      final size = await captureWindow(tester, 'review-stages-code.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review of the branch "stages", sent in stages, its file lib/review/stages.dart adding 800 lines, in the dark theme, '
    'when its review opens given the window, its lines come before their colours, and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showStagesCode(tester, stagesLines('its list, then its code'));

      final size = await captureWindow(tester, 'review-stages-code.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review of the branch "stages", sent in stages, its file lib/review/stages.dart adding 800 lines, in the light theme, '
    'when its review opens given the window, its lines come and then their colours, and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showStagesColours(tester, stagesLines('then its colours'));

      final size = await captureWindow(tester, 'review-stages-colours.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review of the branch "stages", sent in stages, its file lib/review/stages.dart adding 800 lines, in the dark theme, '
    'when its review opens given the window, its lines come and then their colours, and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showStagesColours(tester, stagesLines('then its colours'));

      final size = await captureWindow(tester, 'review-stages-colours.dark');

      expect(size, desktopDrawing);
    },
  );
}
