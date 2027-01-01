import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';

import 'captures.dart' show windowAsItStands;

/// Every colour of the screen's pixels straight down the window at [x], from
/// [from] to [to], in the window's points, as its frames left them: where nothing
/// but the ground of some rows stands, the colours they stand on, and that of any
/// line between two of them.
Future<Set<Color>> groundsDown(
  WidgetTester tester, {
  required double x,
  required double from,
  required double to,
}) async {
  final ratio = tester.view.devicePixelRatio;
  final window = await windowAsItStands(tester);
  return {
    for (var y = (from * ratio).ceil(); y < (to * ratio).floor(); y++)
      window.at(Offset(x, (y + .5) / ratio)),
  };
}
