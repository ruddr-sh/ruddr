import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/files.dart';
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/hover_rest.dart';

import '../support/captures.dart' show desktopDrawing;
import '../support/files_fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'code_size_test.dart' show filesLine, longLine, openInFilesInWindow;

// The card a name in code shows as the pointer rests on it opens under the
// name, or over it where there's more room there, whole either way; it keeps
// its side while it stands, and the pointer reaches it on both (L714).

/// long.dart in kestrel's hc folder, 300 lines, each naming one variable.
const _path = 'ruddr_server/lib/src/hc/long.dart';

/// The name of long.dart's line [number], and where it is.
String _nameOn(int number) => 'line$number';
FilesPosition _at(int number) => (
  worktree: CodeFiles.kestrel,
  path: _path,
  line: number,
  start: 'final '.length,
);

/// kestrel's Files with long.dart, its language saying [paragraphs]
/// paragraphs of each line's name.
FakeBackend _longFile({required int paragraphs}) => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  files: [
    ...CodeFiles.files,
    CodeFiles.dart(
      _path,
      [for (var n = 1; n <= 300; n++) '${longLine(n)}\n'].join(),
    ),
  ],
  tokens: {
    ...CodeFiles.tokens,
    (CodeFiles.kestrel, _path): {
      for (var n = 1; n <= 300; n++)
        n: [CodeToken('final '.length, _nameOn(n).length, CodeKind.variable)],
    },
  },
  hovers: {
    for (var n = 1; n <= 300; n++)
      _at(n): [
        for (var each = 1; each <= paragraphs; each++)
          'What ${_nameOn(n)} is, paragraph $each.',
      ].join('\n\n'),
  },
);

/// Opens long.dart in kestrel's Files, in a desktop window.
Future<void> _openLong(WidgetTester tester, FakeBackend backend) =>
    openInFilesInWindow(tester, backend, [
      'ruddr_server',
      'lib',
      'hc',
      'long.dart',
    ]);

/// The last line of long.dart in sight whole, by its number.
int _lastInSight(WidgetTester tester) {
  final foot = tester.getRect(filesCode).bottom;
  return [
    for (var n = 1; n <= 300; n++)
      if (filesLine(longLine(n)).evaluate().isNotEmpty &&
          tester.getRect(filesLine(longLine(n))).bottom <= foot)
        n,
  ].last;
}

/// Where the name of line [number] stands, its middle.
Offset _nameAt(WidgetTester tester, int number) =>
    wordIn(tester, filesLineText(longLine(number)), _nameOn(number));

/// Rests a mouse on the name of line [number] for the hover's delay.
Future<TestGesture> _restOnLine(WidgetTester tester, int number) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(_nameAt(tester, number));
  await tester.pump(Motion.hoverDelay);
  await letPageSettle(tester);
  return mouse;
}

/// Where the card stands of line [number]'s row, and whether it's whole: in
/// the window, with nothing of its words to scroll to.
({bool over, bool under, bool whole}) _standsBy(
  WidgetTester tester,
  int number,
) {
  final card = tester.getRect(theHover);
  final row = tester.getRect(filesLine(longLine(number)));
  final window = Offset.zero & desktopDrawing;
  final scroll = tester
      .state<ScrollableState>(
        find.descendant(of: theHover, matching: find.byType(Scrollable)),
      )
      .position;
  return (
    over: card.bottom <= row.top,
    under: card.top >= row.bottom,
    whole:
        window.expandToInclude(card) == window && scroll.maxScrollExtent == 0,
  );
}

void main() {
  readsSemantics();

  testWidgets(
    "Given long.dart open in kestrel's Files, its language saying four paragraphs of each name, "
    'when the pointer rests on the name on the last line in sight, '
    'then its card stands whole over that line (L714).',
    (tester) async {
      await _openLong(tester, _longFile(paragraphs: 4));
      final last = _lastInSight(tester);

      await _restOnLine(tester, last);

      expect(_standsBy(tester, last), (over: true, under: false, whole: true));
    },
  );

  testWidgets(
    "Given long.dart open in kestrel's Files, its language saying four paragraphs of each name, "
    'when the pointer rests on the name on line 3, '
    'then its card stands whole under that line.',
    (tester) async {
      await _openLong(tester, _longFile(paragraphs: 4));

      await _restOnLine(tester, 3);

      expect(_standsBy(tester, 3), (over: false, under: true, whole: true));
    },
  );

  testWidgets(
    "Given the card of the name on the last line in sight open over it in kestrel's Files, "
    'when the pointer moves up to the card, stopping between the two, over the line before, '
    'then the card stays, whole all the way (L714).',
    (tester) async {
      await _openLong(tester, _longFile(paragraphs: 4));
      final last = _lastInSight(tester);
      final mouse = await _restOnLine(tester, last);
      final name = _nameAt(tester, last);
      final row = tester.getRect(filesLine(longLine(last)));

      await mouse.moveTo(Offset(name.dx, row.top - 2));
      await tester.pump(HoverRest.leaveAfter * 2);
      await tester.pump(midMotion);
      final between = hoverOpacityOf(tester);
      await mouse.moveTo(tester.getCenter(theHover));
      await tester.pump(HoverRest.leaveAfter * 2);
      await letPageSettle(tester);

      expect(
        (between: between, within: hoverOpacityOf(tester)),
        (between: 1, within: 1),
      );
    },
  );

  testWidgets(
    "Given the card of the name on line 3 open under it in kestrel's Files, "
    'when the pointer moves down to the card, stopping between the two, over the line after, '
    'then the card stays, whole all the way (L714).',
    (tester) async {
      await _openLong(tester, _longFile(paragraphs: 4));
      final mouse = await _restOnLine(tester, 3);
      final name = _nameAt(tester, 3);
      final row = tester.getRect(filesLine(longLine(3)));

      await mouse.moveTo(Offset(name.dx, row.bottom + 2));
      await tester.pump(HoverRest.leaveAfter * 2);
      await tester.pump(midMotion);
      final between = hoverOpacityOf(tester);
      await mouse.moveTo(tester.getCenter(theHover));
      await tester.pump(HoverRest.leaveAfter * 2);
      await letPageSettle(tester);

      expect(
        (between: between, within: hoverOpacityOf(tester)),
        (between: 1, within: 1),
      );
    },
  );

  testWidgets(
    "Given long.dart open in kestrel's Files, the words of the name four lines over the last in sight on their way, its still bars alone fitting under it, "
    'when the pointer rests on it, and its four paragraphs come, '
    'then its card grows upward, over the line from the first, and stands whole (L714).',
    (tester) async {
      final backend = _longFile(paragraphs: 4);
      await _openLong(tester, backend);
      final line = _lastInSight(tester) - 4;
      final held = Completer<void>();
      backend.filesHoversHeld[_at(line)] = held.future;

      await _restOnLine(tester, line);
      final waiting = tester.getRect(theHover);
      held.complete();
      await letPageSettle(tester);

      final card = tester.getRect(theHover);
      expect(
        (
          foot: (card.bottom - waiting.bottom).abs() < 1,
          grew: card.top < waiting.top,
          stands: _standsBy(tester, line),
        ),
        (
          foot: true,
          grew: true,
          stands: (over: true, under: false, whole: true),
        ),
      );
    },
  );

  testWidgets(
    "Given the card of the name on the last line in sight open over it in kestrel's Files, "
    'when the code scrolls until that line is high up, '
    'then the card folds away over it still (L714).',
    (tester) async {
      await _openLong(tester, _longFile(paragraphs: 4));
      final last = _lastInSight(tester);
      await _restOnLine(tester, last);
      final code = codeScrollIn(tester, filesCode);

      code.jumpTo(code.pixels + code.viewportDimension * .7);
      await tester.pump();
      await tester.pump(midMotion);

      final opacity = hoverOpacityOf(tester);
      final card = tester.getRect(theHover);
      final row = tester.getRect(filesLine(longLine(last)));
      expect(
        (folding: opacity > 0 && opacity < 1, over: card.center.dy < row.top),
        (folding: true, over: true),
      );
    },
  );
}
