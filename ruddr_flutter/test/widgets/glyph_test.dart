import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart' show Theme;

import '../support/captures.dart' show paintWindow;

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

/// [path]'s outline's own bounds, read along it, rather than its control
/// points'.
Rect outlineOf(Path path) {
  Rect? bounds;
  for (final contour in path.computeMetrics()) {
    for (var step = 0; step <= 400; step++) {
      final point = contour
          .getTangentForOffset(contour.length * step / 400)!
          .position;
      final dot = Rect.fromLTWH(point.dx, point.dy, 0, 0);
      bounds = bounds?.expandToInclude(dot) ?? dot;
    }
  }
  return bounds!;
}

/// Where the glyph on screen paints its marks, in its own square: their
/// paths' bounds, as its canvas scales them.
Rect paintedBounds(WidgetTester tester) {
  final painter = find.descendant(
    of: find.byType(Glyph),
    matching: find.byType(CustomPaint),
  );
  final canvas = TestRecordingCanvas();
  tester
      .widget<CustomPaint>(painter)
      .painter!
      .paint(canvas, tester.getSize(painter));
  var scale = 1.0;
  Rect? bounds;
  for (final call in canvas.invocations) {
    final arguments = call.invocation.positionalArguments;
    if (call.invocation.memberName == #scale) {
      scale *= arguments.first as double;
    }
    if (call.invocation.memberName == #drawPath) {
      final painted = outlineOf(arguments.first as Path);
      final scaled = Rect.fromLTRB(
        painted.left * scale,
        painted.top * scale,
        painted.right * scale,
        painted.bottom * scale,
      );
      bounds = bounds?.expandToInclude(scaled) ?? scaled;
    }
  }
  return bounds!;
}

/// A point on the r of the app's [mark], on screen: along its stem's centre
/// line, halfway down from the r's middle to its foot.
Offset stemOf(WidgetTester tester, Finder mark) {
  final r = Glyphs.mark.marks[1].path.getBounds();
  final unit = tester.getSize(mark).width / Glyphs.mark.grid;
  return tester.getTopLeft(mark) +
      Offset(r.left, (r.center.dy + r.bottom) / 2) * unit;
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

  testWidgets(
    "Given the app's mark at 44 in the dark theme's ink, its ground not given, as Pair with your PC draws it (L415), "
    'when it is painted, '
    "then its r, along its stem's centre line, takes the dark page's colour, not the square's ink.",
    (tester) async {
      await tester.pumpWidget(
        Theme(
          data: AppTheme.dark,
          child: Center(
            child: Glyph(Glyphs.mark, size: 44, color: Palette.dark.ink),
          ),
        ),
      );

      final painted = await paintWindow(tester);
      expect(
        painted.at(stemOf(tester, find.byType(Glyph))).toARGB32(),
        Palette.dark.page.toARGB32(),
      );
    },
  );

  testWidgets(
    "Given the app's mark at 44 in the light theme's ink, its ground not given, as Pair with your PC draws it (L415), "
    'when it is painted, '
    "then its r, along its stem's centre line, takes the light page's colour, not the square's ink.",
    (tester) async {
      await tester.pumpWidget(
        Theme(
          data: AppTheme.light,
          child: Center(
            child: Glyph(Glyphs.mark, size: 44, color: Palette.light.ink),
          ),
        ),
      );

      final painted = await paintWindow(tester);
      expect(
        painted.at(stemOf(tester, find.byType(Glyph))).toARGB32(),
        Palette.light.page.toARGB32(),
      );
    },
  );

  testWidgets("Given Claude's own mark, on Simple Icons' 24-unit grid, "
      'when it is painted as the status bar draws it, '
      'then it fills its square from edge to edge, inside it.', (tester) async {
    await tester.pumpWidget(
      Center(child: Glyph(Glyphs.claude, size: 13, color: palette.ink2)),
    );

    final square = Offset.zero & tester.getSize(find.byType(Glyph));
    final painted = paintedBounds(tester);
    expect(square.inflate(.01).contains(painted.topLeft), isTrue);
    expect(square.inflate(.01).contains(painted.bottomRight), isTrue);
    expect(painted.width, closeTo(square.width, square.width / 12));
  });

  testWidgets("Given OpenAI's own mark, on Simple Icons' 24-unit grid, "
      'when it is painted as the status bar draws it, '
      'then it fills its square from edge to edge, inside it.', (tester) async {
    await tester.pumpWidget(
      Center(child: Glyph(Glyphs.codex, size: 13, color: palette.ink2)),
    );

    final square = Offset.zero & tester.getSize(find.byType(Glyph));
    final painted = paintedBounds(tester);
    expect(square.inflate(.01).contains(painted.topLeft), isTrue);
    expect(square.inflate(.01).contains(painted.bottomRight), isTrue);
    expect(painted.width, closeTo(square.width, square.width / 12));
  });
}
