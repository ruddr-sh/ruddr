import 'package:command_flutter/src/theme/palette.dart';
import 'package:command_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The colours the glyph on screen paints its marks in, in their order.
List<int> paintedColours(WidgetTester tester) {
  final painter = find.descendant(
    of: find.byType(Glyph),
    matching: find.byType(CustomPaint),
  );
  final canvas = TestRecordingCanvas();
  tester
      .widget<CustomPaint>(painter)
      .painter!
      .paint(canvas, tester.getSize(painter));
  return [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == #drawPath)
        (call.invocation.positionalArguments.last as Paint).color.toARGB32(),
  ];
}

void main() {
  final palette = Palette.light;

  testWidgets('Given the app\'s mark with an accent, '
      'when it is painted, '
      'then its square takes the glyph\'s colour, its r the ground\'s and its '
      'dot the accent.', (tester) async {
    await tester.pumpWidget(
      Center(
        child: Glyph(
          Glyphs.mark,
          color: palette.ink,
          ground: palette.page,
          accent: palette.accent,
        ),
      ),
    );

    expect(paintedColours(tester), [
      palette.ink.toARGB32(),
      palette.page.toARGB32(),
      palette.accent.toARGB32(),
    ]);
  });

  testWidgets('Given the app\'s mark with no accent, '
      'when it is painted, '
      'then its dot takes the ground\'s colour, as its r does.', (
    tester,
  ) async {
    await tester.pumpWidget(
      Center(
        child: Glyph(Glyphs.mark, color: palette.ink, ground: palette.page),
      ),
    );

    expect(paintedColours(tester), [
      palette.ink.toARGB32(),
      palette.page.toARGB32(),
      palette.page.toARGB32(),
    ]);
  });
}
