import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart' show findGlyph;
import '../support/captures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/phone.dart';

// Home's foot on the phone spreads its parts evenly (L287): Claude's and
// Codex's figures, the line, then CPU's, RAM's and Disk's, each the same
// room from the next, the line too, as app.css's `.ph-stat` draws them,
// at the widths of two common phones, captured.

/// The line between the foot's two halves: the one thing on it a pixel
/// wide.
final footLine = onFoot(
  find.byWidgetPredicate((widget) => widget is SizedBox && widget.width == 1),
);

/// The room between each part of Home's foot and the next, from its left:
/// Claude's, Codex's, the line, CPU's, RAM's and Disk's.
List<double> footGaps(WidgetTester tester) {
  Rect part(GlyphData mark, String figure) => tester
      .getRect(onFoot(findGlyph(mark)))
      .expandToInclude(tester.getRect(onFoot(find.text(figure))));
  final parts = [
    part(claudeMark, '39%'),
    part(codexMark, '28%'),
    tester.getRect(footLine),
    part(Glyphs.cpu, '48%'),
    part(Glyphs.ram, '55%'),
    part(Glyphs.disk, '87%'),
  ];
  return [
    for (var at = 1; at < parts.length; at++)
      parts[at].left - parts[at - 1].right,
  ];
}

/// Opens Home on [backend] on a phone [width] wide, and captures its window
/// as [name].
Future<void> showFootAt(
  WidgetTester tester,
  FakeBackend backend, {
  required double width,
  required String name,
}) async {
  await showPhone(tester, backend);
  setWindowSize(tester, Size(width, phoneDrawing.height));
  await tester.pump();
  await captureWindow(tester, name);
}

void main() {
  group("Given the page's machine, with Claude's and Codex's figures,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(machine: MachinePage.drawn);
    });

    testWidgets(
      'when Home opens on a phone 390 wide and its window is captured, '
      'then each part of its foot stands the same room from the next, the line too.',
      (tester) async {
        await showFootAt(
          tester,
          backend,
          width: 390,
          name: 'machine-foot.390.light',
        );

        final gaps = footGaps(tester);
        expect(gaps, everyElement(closeTo(gaps.first, 0.01)));
      },
    );

    testWidgets(
      'when Home opens on a phone 412 wide and its window is captured, '
      'then each part of its foot stands the same room from the next, the line too.',
      (tester) async {
        await showFootAt(
          tester,
          backend,
          width: 412,
          name: 'machine-foot.412.light',
        );

        final gaps = footGaps(tester);
        expect(gaps, everyElement(closeTo(gaps.first, 0.01)));
      },
    );
  });
}
