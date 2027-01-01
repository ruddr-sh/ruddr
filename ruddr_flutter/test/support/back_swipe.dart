import 'dart:math' as math;

import 'package:flutter/rendering.dart' show ClipRRectLayer, RRect, Radius;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'captures.dart';
import 'phone.dart';

// A finger's swipe back on Android, by the system's own messages (A587),
// mechanics only: each test says from which edge, how far, and how it ends.

/// Sends the app [method] of Android's back gesture, the finger [across] of
/// the screen's width from its edge, the [left] one or the right, and [down]
/// logical px from where it came down.
Future<void> _tell(
  WidgetTester tester,
  String method, {
  required bool left,
  double across = 0,
  double down = 0,
}) {
  final size = tester.view.physicalSize;
  final x = size.width * across;
  return _send(
    tester,
    MethodCall(method, {
      'touchOffset': [
        left ? x : size.width - x,
        size.height / 2 + down * tester.view.devicePixelRatio,
      ],
      'progress': across,
      'swipeEdge': left ? 0 : 1,
    }),
  );
}

Future<void> _send(WidgetTester tester, MethodCall call) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.backGesture.name,
      SystemChannels.backGesture.codec.encodeMethodCall(call),
      (_) {},
    );

/// Swipes back from the screen's [left] edge, or its right, [across] of its
/// width and [down] logical px, frame by frame, and holds there.
Future<void> holdBack(
  WidgetTester tester, {
  required bool left,
  required double across,
  double down = 0,
}) async {
  await _tell(tester, 'startBackGesture', left: left);
  await _goOn(tester, left: left, across: (0, across), down: down);
}

/// Moves the finger that [holdBack] holds [from] so far across on, or back,
/// [to] there, frame by frame, and holds there.
Future<void> goOnBack(
  WidgetTester tester, {
  required bool left,
  required double from,
  required double to,
}) => _goOn(tester, left: left, across: (from, to));

Future<void> _goOn(
  WidgetTester tester, {
  required bool left,
  required (double, double) across,
  double down = 0,
}) async {
  final (from, to) = across;
  for (var step = 1; step <= 4; step++) {
    await _tell(
      tester,
      'updateBackGestureProgress',
      left: left,
      across: from + (to - from) * step / 4,
      down: down * step / 4,
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// The finger lets go where Back goes.
Future<void> letGoBack(WidgetTester tester) async {
  await _send(tester, const MethodCall('commitBackGesture'));
  await tester.pump();
}

/// The finger went back to its edge and lets go there: you stay.
Future<void> letGoToStay(WidgetTester tester) async {
  await _send(tester, const MethodCall('cancelBackGesture'));
  await tester.pump();
}

/// Each time the app told Android whether Back does something in it, from
/// now on.
List<bool> hearTakingBack(WidgetTester tester) {
  final told = <bool>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
      told.add(call.arguments as bool);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return told;
}

/// Sizes the test's window as the phone's drawing, at four pixels per point,
/// for [cornersDrawn] to tell a corner's roundness to a point or so.
void setFinePhoneDrawing(WidgetTester tester) {
  tester.view.physicalSize = phoneDrawing * 4;
  tester.view.devicePixelRatio = 4;
  addTearDown(tester.view.reset);
}

/// How round each corner of [screen] is as the window was painted last, by its
/// radius in the window's points: its top left, top right, bottom right and
/// bottom left. 0 is square.
///
/// From where the corner would be were it square, a round one's own pixels
/// start further in along the diagonal the rounder it is. Its own are near the
/// colour that its edge has halfway between two corners, in the light theme.
/// In its place, what's behind it is of its own colour, and no pixel tells: it's
/// as round there as the layers it's drawn in cut it.
Future<List<double>> cornersDrawn(WidgetTester tester, Finder screen) async {
  final painted = await windowAsItStands(tester);
  final at = tester.getRect(screen);
  final pixel = 1 / tester.view.devicePixelRatio;

  double seen(Offset corner, Offset inward) {
    final own = painted.at(
      Offset(at.center.dx, corner.dy + inward.dy * pixel * 2),
    );
    var steps = 0;
    while (pixelsApart(
          [painted.at(corner + inward * (pixel * (steps + .5)))],
          [own],
        ) >
        _sameGround) {
      steps++;
      if (steps * pixel > at.width / 2) {
        fail('No pixel of the screen on the diagonal from $corner.');
      }
    }
    return steps * pixel / (1 - math.sqrt1_2);
  }

  double cut(Radius Function(RRect clip) corner) => [
    0.0,
    for (final layer in tester.layers.whereType<ClipRRectLayer>())
      if (layer.clipRRect case final clip?
          when (clip.width / clip.height - at.width / at.height).abs() < .001)
        corner(clip).x * at.width / clip.width,
  ].reduce(math.max);

  return [
    math.max(seen(at.topLeft, const Offset(1, 1)), cut((c) => c.tlRadius)),
    math.max(seen(at.topRight, const Offset(-1, 1)), cut((c) => c.trRadius)),
    math.max(
      seen(at.bottomRight, const Offset(-1, -1)),
      cut((c) => c.brRadius),
    ),
    math.max(seen(at.bottomLeft, const Offset(1, -1)), cut((c) => c.blRadius)),
  ];
}

/// How far apart, in levels from 0 to 255, two of a light screen's own grounds
/// can be, as its page's and its box's: what's behind it, dimmed, is further.
const _sameGround = 24;
