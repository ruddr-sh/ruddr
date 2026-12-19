import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/captures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_margin_test.dart' show n1Card, p9Card, twoNotesBackend, webWith;

// The line between a page and its margin, palette.line one pixel wide, as
// the side panel's lines are (L95), in every state the margin has, docked
// and given the window, and as it slides in and out (L102).

/// The rows of the margin's start, top to bottom, where palette.line
/// doesn't show over what is beside it, as runs of rows such as `40–800`:
/// none while the line stands the margin's whole height. Where the light
/// line from a card to its element crosses it, that line paints over it,
/// and those rows count for nothing.
Future<List<String>> rowsMissingTheLine(WidgetTester tester) async {
  final margin = tester.getRect(theMargin);
  final line = Palette.of(tester.element(theMargin)).line;
  // The line fills the whole pixel nearest the margin's start, the window
  // drawing one pixel a point, as PixelBorder lands it.
  final column = margin.left.roundToDouble();
  final crossed = _rowsCrossed(tester, column);
  final painted = await paintWindow(tester);
  final at = column + .5;
  final beside = column + 1.5;
  final runs = <String>[];
  int? from;
  void endRun(int to) {
    if (from case final start?) runs.add('$start–$to');
    from = null;
  }

  for (var row = margin.top.ceil(); row < margin.bottom.floor(); row++) {
    if (crossed.contains(row)) {
      endRun(row);
      continue;
    }
    final y = row + .5;
    final shows = _isOver(
      painted.at(Offset(at, y)),
      line,
      painted.at(Offset(beside, y)),
    );
    if (shows) {
      endRun(row);
    } else {
      from ??= row;
    }
  }
  endRun(margin.bottom.floor());
  return runs;
}

/// The rows where the light line from a card to its element, as it paints
/// now, passes near [column] and the pixel beside it, its end's dot included: none
/// while it paints none.
Set<int> _rowsCrossed(WidgetTester tester, double column) {
  final threadLine = find.byType(PageThreadLine);
  if (threadLine.evaluate().isEmpty) return const {};
  final origin = tester.getTopLeft(threadLine);
  final rows = <int>{};
  final drawn = paints
    ..something((method, arguments) {
      if (method == #drawPath) {
        for (final metric in (arguments[0] as Path).computeMetrics()) {
          for (var along = 0.0; along <= metric.length; along += .25) {
            final point = origin + metric.getTangentForOffset(along)!.position;
            // Its pixel and the one beside it, the stroke's edges smoothed
            // into the rows above and below.
            if ((point.dx - column - .5).abs() < 2.5) {
              final row = point.dy.floor();
              rows.addAll([row - 1, row, row + 1]);
            }
          }
        }
      }
      if (method == #drawCircle) {
        final centre = origin + (arguments[0] as Offset);
        final radius = arguments[1] as double;
        if ((centre.dx - column).abs() < radius + 2) {
          for (
            var row = (centre.dy - radius - 1).floor();
            row <= (centre.dy + radius + 1).floor();
            row++
          ) {
            rows.add(row);
          }
        }
        return true;
      }
      return false;
    });
  (drawn as Matcher).matches(threadLine, {});
  return rows;
}

/// Whether [pixel] is [line] laid over [under], within the rounding of a
/// pixel's channels.
bool _isOver(Color pixel, Color line, Color under) {
  final laid = Color.alphaBlend(line, under);
  int channel(double value) => (value * 255).round();
  return [
    (pixel.r, laid.r),
    (pixel.g, laid.g),
    (pixel.b, laid.b),
  ].every((each) => (channel(each.$1) - channel(each.$2)).abs() <= 2);
}

/// Has the page in [web] tell a click to note its rule, [top] points down
/// the page's window, as a click in note mode does, and waits out what that
/// moves.
Future<void> noteTheRule(
  WidgetTester tester,
  FakePageWeb web, {
  required double top,
}) async {
  web.shown.tell(
    PageNoteClick(
      path: PagesPage.rulePath,
      tag: 'li',
      text: PagesPage.ruleText,
      rect: Rect.fromLTWH(98, top, 592, 22),
      viewport: web.shown.sizes.last,
      address: '#d-card',
      name: 'From the card',
    ),
  );
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    'Given v1 given the window, its threads beside it, P9 and your two open notes,',
    () {
      late FakePageWeb web;

      setUp(() => web = webWith());

      Future<void> show(WidgetTester tester) async {
        await startWithPage(tester, twoNotesBackend(), web);
        await openPageExpanded(tester);
        await openThreads(tester);
      }

      testWidgets(
        'when it shows, '
        'then the line stands between the page and its margin, top to bottom.',
        (tester) async {
          await show(tester);

          expect(await rowsMissingTheLine(tester), isEmpty);
        },
      );

      testWidgets(
        "when n1's card is clicked, "
        'then the line stands between the page and its margin, top to bottom.',
        (tester) async {
          await show(tester);

          await tester.tap(n1Card);
          await letPageSettle(tester);

          expect(await rowsMissingTheLine(tester), isEmpty);
        },
      );

      testWidgets(
        "when P9's card is clicked, "
        'then the line stands between the page and its margin, top to bottom.',
        (tester) async {
          await show(tester);

          await tester.tap(p9Card);
          await letPageSettle(tester);

          expect(await rowsMissingTheLine(tester), isEmpty);
        },
      );

      testWidgets(
        'when the page tells a click to note the rule 200 points down, '
        'then the line stands between the page and its margin, top to bottom.',
        (tester) async {
          await show(tester);

          await noteTheRule(tester, web, top: 200);

          expect(await rowsMissingTheLine(tester), isEmpty);
        },
      );

      testWidgets(
        "when the margin's × is clicked, "
        'then halfway out the line stands between the page and its margin, top to bottom.',
        (tester) async {
          await show(tester);
          final rest = tester.getTopLeft(theMargin).dx;

          await tester.tap(inMargin(find.bySemanticsLabel('Back to the page')));
          await tester.pump();
          await tester.pump(midMotion);

          expect(
            tester.getTopLeft(theMargin).dx,
            inExclusiveRange(rest, desktopDrawing.width),
          );
          expect(await rowsMissingTheLine(tester), isEmpty);
        },
      );
    },
  );

  group(
    'Given v1 given the window, P9 and your two open notes, its threads put away,',
    () {
      testWidgets(
        'when Threads is clicked, '
        'then halfway in the line stands between the page and its margin, top to bottom.',
        (tester) async {
          await startWithPage(tester, twoNotesBackend(), webWith());
          await openPageExpanded(tester);

          await tester.tap(threadsButton);
          await tester.pump();
          await tester.pump(midMotion);
          final halfway = tester.getTopLeft(theMargin).dx;
          final missing = await rowsMissingTheLine(tester);
          await tester.pump(motionLimit);

          expect(
            halfway,
            inExclusiveRange(
              tester.getTopLeft(theMargin).dx,
              desktopDrawing.width,
            ),
          );
          expect(missing, isEmpty);
        },
      );
    },
  );

  group('Given v1 docked beside the chat, its threads beside it, '
      'P9 and your two open notes,', () {
    late FakePageWeb web;

    setUp(() => web = webWith());

    Future<void> show(WidgetTester tester) async {
      await startWithPage(tester, twoNotesBackend(), web);
      await openPageIn(tester);
      await openThreads(tester);
    }

    testWidgets(
      'when it shows, '
      'then the line stands between the page and its margin, top to bottom.',
      (tester) async {
        await show(tester);

        expect(await rowsMissingTheLine(tester), isEmpty);
      },
    );

    testWidgets(
      "when n1's card is clicked, "
      'then the line stands between the page and its margin, top to bottom.',
      (tester) async {
        await show(tester);

        await tester.tap(n1Card);
        await letPageSettle(tester);

        expect(await rowsMissingTheLine(tester), isEmpty);
      },
    );

    testWidgets(
      "when P9's card is clicked, "
      'then the line stands between the page and its margin, top to bottom.',
      (tester) async {
        await show(tester);

        await tester.tap(p9Card);
        await letPageSettle(tester);

        expect(await rowsMissingTheLine(tester), isEmpty);
      },
    );

    testWidgets(
      'when the page tells a click to note the rule 200 points down, '
      'then the line stands between the page and its margin, top to bottom.',
      (tester) async {
        await show(tester);

        await noteTheRule(tester, web, top: 200);

        expect(await rowsMissingTheLine(tester), isEmpty);
      },
    );
  });
}
