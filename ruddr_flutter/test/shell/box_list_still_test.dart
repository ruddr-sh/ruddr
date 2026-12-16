import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/floating.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/files_fixtures.dart';
import '../support/mention_fixtures.dart';
import '../support/mentions.dart';
import '../support/shortcuts.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'box_list_place_test.dart' show fillingLineBefore;
import 'box_lists_notes_test.dart'
    show optimizerOnCodex, pickToAnswer, typeInNote;
import 'files_test.dart' show ctrlClickLine, showKestrelFiles, socketPathRows;
import 'mention_picker_test.dart' show showDesignPages, writeAndSettle;

// The list a box opens at its mark stands still (A326): it moves only as
// its mark does, on whole pixels of the screen at the desktop's zoom, never
// with a box laying its words out again in place, as a box beside a ring
// that ticks does; and past the window's margin it moves left until it
// fits. That it draws no line at its ends is bar_lines_test's.

/// Sizes the test's window 1280 by 800 points, at [ratio] pixels of the
/// screen a point, as Windows draws at 125%, until the test ends.
void windowAt(WidgetTester tester, double ratio) {
  tester.view
    ..devicePixelRatio = ratio
    ..physicalSize = const Size(1280, 800) * ratio;
  addTearDown(tester.view.reset);
}

/// The list's box on the screen, in the screen's pixels.
Rect listOnScreen(WidgetTester tester) {
  final list = tester.renderObject<RenderBox>(mentionList);
  final ratio = tester.view.devicePixelRatio;
  final place = MatrixUtils.transformRect(
    list.getTransformTo(null),
    Offset.zero & list.size,
  );
  return Rect.fromLTRB(
    place.left * ratio,
    place.top * ratio,
    place.right * ratio,
    place.bottom * ratio,
  );
}

/// Whether [value], in the screen's pixels, is a whole one.
bool whole(double value) => (value - value.roundToDouble()).abs() < 1e-6;

/// Pumps [frames] frames a thirtieth of a second apart, [field]'s words laid
/// out again in place on every other one, as its box does when what stands
/// beside them changes, while its caret blinks; and gives every place the
/// list stood on the screen.
Future<Set<Rect>> placesOver(
  WidgetTester tester,
  Finder field, {
  required int frames,
}) async {
  final words = tester.state<EditableTextState>(field).renderEditable;
  final places = <Rect>{};
  for (var frame = 0; frame < frames; frame++) {
    if (frame.isOdd) words.markNeedsLayout();
    await tester.pump(const Duration(milliseconds: 33));
    places.add(listOnScreen(tester));
  }
  return places;
}

/// How the list stood over [places]: in how many places, and whether each
/// started on whole pixels of the screen.
({int places, bool whole}) stood(Set<Rect> places) => (
  places: places.length,
  whole: places.every((place) => whole(place.left) && whole(place.top)),
);

void main() {
  testWidgets(
    'Given Design pages open on a screen of 1.25 pixels a point, its composer\'s line ending in Please ask @, the list open over it, '
    'when its words are laid out again on every other frame for three seconds while its caret blinks, '
    'then the list stands in one place in every frame, on whole pixels of the screen.',
    (tester) async {
      windowAt(tester, 1.25);
      await showDesignPages(tester, MentionsPage.backend());
      await writeAndSettle(
        tester,
        '${fillingLineBefore(tester, 'Please ask @')}Please ask @',
      );

      final places = await placesOver(tester, composerField, frames: 90);

      expect(stood(places), (places: 1, whole: true));
    },
  );

  testWidgets(
    "Given Ruddr Coordinator open on a screen of 1.25 pixels a point, Claude Code listing its skills, Use \$te written in its composer, the list open over it, "
    'when its words are laid out again on every other frame for three seconds while its caret blinks, '
    'then the list stands in one place in every frame, on whole pixels of the screen.',
    (tester) async {
      windowAt(tester, 1.25);
      await showCoordinator(tester, ShortcutsPage.backend());
      await typeInComposer(tester, r'Use $te');

      final places = await placesOver(tester, composerField, frames: 90);

      expect(stood(places), (places: 1, whole: true));
    },
  );

  testWidgets(
    "Given Ruddr Coordinator open on a screen of 1.25 pixels a point, ruddr's files on the machine, Read #term written in its composer, the list open over it, "
    'when its words are laid out again on every other frame for three seconds while its caret blinks, '
    'then the list stands in one place in every frame, on whole pixels of the screen.',
    (tester) async {
      windowAt(tester, 1.25);
      await showCoordinator(tester, ShortcutsPage.backend());
      await typeInComposer(tester, 'Read #term');

      final places = await placesOver(tester, composerField, frames: 90);

      expect(stood(places), (places: 1, whole: true));
    },
  );

  testWidgets(
    "Given kestrel's Files on a screen of 1.25 pixels a point, socket_path.dart open, a note on its line 4 answered by the Optimizer, Ask @Optim written in the note's box, the list open over it, "
    'when its words are laid out again on every other frame for three seconds while its caret blinks, '
    'then the list stands in one place in every frame, on whole pixels of the screen.',
    (tester) async {
      windowAt(tester, 1.25);
      await showKestrelFiles(
        tester,
        CodeFiles.backend(
          chats: [
            for (final chat in CodeWork.chats)
              chat.id == optimizerOnCodex.id ? optimizerOnCodex : chat,
          ],
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );
      await openInTree(tester, socketPathRows);
      await ctrlClickLine(
        tester,
        'String hcSocketPath(Map<String, String> environment) {',
      );
      await pickToAnswer(tester, 'Optimizer');
      await typeInNote(tester, 'Ask @Optim');

      final places = await placesOver(tester, newNoteBox, frames: 90);

      expect(stood(places), (places: 1, whole: true));
    },
  );

  testWidgets(
    "Given Design pages open on the desktop, its composer's line filled to its end, "
    'when Please ask @ ends that line, near the window\'s right edge, '
    "then the list's right edge stands the window's margin inside the window's, and its left edge left of the @.",
    (tester) async {
      await showDesignPages(tester, MentionsPage.backend());

      await writeAndSettle(
        tester,
        '${fillingLineBefore(tester, 'Please ask @')}Please ask @',
      );

      final list = tester.getRect(mentionList);
      final window = tester.view.physicalSize / tester.view.devicePixelRatio;
      final margin = tester
          .widget<Floating>(
            find.ancestor(of: composerField, matching: find.byType(Floating)),
          )
          .margin;
      final words = tester.widget<EditableText>(composerField).controller.text;
      final at = tester
          .state<EditableTextState>(composerField)
          .renderEditable
          .getLocalRectForCaret(TextPosition(offset: words.length - 1));
      final mark = tester
          .state<EditableTextState>(composerField)
          .renderEditable
          .localToGlobal(at.topLeft);
      expect(
        (
          margin: (window.width - list.right).toStringAsFixed(1),
          left: list.left < mark.dx,
        ),
        (margin: margin.toStringAsFixed(1), left: true),
      );
    },
  );

  testWidgets('Given Design pages open on the desktop in the light theme, '
      "when Ask the one who @ ends its composer's line, its @ past the window's middle, and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await showDesignPages(tester, MentionsPage.backend());
    await writeAndSettle(
      tester,
      '${fillingLineBefore(tester, 'Ask the one who @')}Ask the one who @',
    );

    final size = await captureWindow(tester, 'a326/list-at-mark.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages open on the desktop in the dark theme, '
      "when Ask the one who @ ends its composer's line, its @ past the window's middle, and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await showDesignPages(tester, MentionsPage.backend());
    await writeAndSettle(
      tester,
      '${fillingLineBefore(tester, 'Ask the one who @')}Ask the one who @',
    );

    final size = await captureWindow(tester, 'a326/list-at-mark.dark');

    expect(size, desktopDrawing);
  });
}
