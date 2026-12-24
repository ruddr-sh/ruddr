import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/tail_fade.dart';

import '../support/builds.dart';

// A421: a line whose end fades draws the end as far as it shows and the rest
// whole, and a step of the fade only paints it.

const _name = 'Search ';
const _project = '· larch';
final _boundary = GlobalKey();

/// The line "Search · larch", its project showing as [shown] says.
Widget _line(Animation<double> shown) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: RepaintBoundary(
      key: _boundary,
      child: TailFade(
        shown: shown,
        from: _name.length,
        child: const Text(
          '$_name$_project',
          style: TextStyle(fontSize: 20, color: Color(0xFF000000)),
        ),
      ),
    ),
  ),
);

/// The most opaque ink drawn of the name, and of the project after it, from
/// 0 to 255.
Future<({int name, int project})> _inkOf(WidgetTester tester) async {
  final line = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  final text = tester.renderObject<RenderParagraph>(find.byType(RichText));
  final from = text
      .getBoxesForSelection(
        const TextSelection(
          baseOffset: _name.length,
          extentOffset: _name.length + 1,
        ),
      )
      .single
      .left;
  final (width, ink) = (await tester.runAsync(() async {
    final image = await line.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final wide = image.width;
    image.dispose();
    return (wide, bytes!);
  }))!;
  var name = 0;
  var project = 0;
  for (var at = 0; at < ink.lengthInBytes ~/ 4; at++) {
    final alpha = ink.getUint8(at * 4 + 3);
    if (at % width < from.floor()) {
      if (alpha > name) name = alpha;
    } else if (at % width > from.ceil()) {
      if (alpha > project) project = alpha;
    }
  }
  return (name: name, project: project);
}

void main() {
  testWidgets(
    'Given a line that names a chat and its project, the project shown a quarter, '
    'when it is drawn, '
    'then its name is whole and its project a quarter as opaque.',
    (tester) async {
      await tester.pumpWidget(_line(const AlwaysStoppedAnimation(.25)));

      final ink = await _inkOf(tester);

      expect(ink.name, 255);
      expect(ink.project, closeTo(255 / 4, 1));
    },
  );

  testWidgets(
    "Given a line that names a chat and its project, the project shown whole, "
    'when its project fades a step, '
    'then the line paints again, and nothing of it builds or lays out.',
    (tester) async {
      final shown = AnimationController(vsync: tester, value: 1);
      addTearDown(shown.dispose);
      await tester.pumpWidget(_line(shown));

      final work = await workUnder(find.byType(TailFade), () async {
        shown.value = .5;
        await tester.pump();
      });

      expect((work.built, work.laidOut), (0, 0));
      expect(work.painted, greaterThan(0));
    },
  );

  testWidgets(
    "Given a line partway through its project's fade in a row with a face, "
    'when its project fades a step more, '
    'then nothing of the row around the line paints.',
    (tester) async {
      final shown = AnimationController(vsync: tester, value: .5);
      addTearDown(shown.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              const ColoredBox(
                color: Color(0xFF008080),
                child: SizedBox(width: 20, height: 20),
              ),
              TailFade(
                shown: shown,
                from: _name.length,
                child: const Text('$_name$_project'),
              ),
            ],
          ),
        ),
      );

      final around = await workUnder(find.byType(Row), () async {
        shown.value = .4;
        await tester.pump();
      }, apart: find.byType(TailFade));

      expect(around.painted, 0);
    },
  );
}
