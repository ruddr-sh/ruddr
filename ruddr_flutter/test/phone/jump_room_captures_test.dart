import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart';

import '../shell/let_go_test.dart' show dragTheThumb, threeThousand;
import '../shell/scrollbar_test.dart' show holdTheThumb;
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart';
import 'let_go_test.dart' show openNearItsFoot, showTheThumb;

// Captures of a long chat on the phone, for the coordinator (A699): its two
// round buttons at the edge, and its thumb over them, scrolled up a little and
// by half, while the thumb shows and once it has gone.

/// A narrow phone.
const narrow = Size(320, 640);

/// Opens Search's 3,000 messages on a phone [size] big, and captures them as
/// [name]: scrolled up a little, its thumb showing and then gone, and by half,
/// the same. Returns the captures' sizes.
Future<Set<Size>> captureScrolled(
  WidgetTester tester,
  String name, {
  required Size size,
}) async {
  Future<void> rest() async {
    await tester.pump(QuietScrollbar.stays);
    await settle(tester);
  }

  await openNearItsFoot(
    tester,
    threeThousand(aPage: 1000, takes: Duration.zero),
    size: size,
  );
  final little = await captureWindow(tester, '$name.little');
  await rest();
  final littleRest = await captureWindow(tester, '$name.little-rest');

  await showTheThumb(tester, by: 40);
  final touch = await holdTheThumb(tester);
  await dragTheThumb(tester, touch, share: .5);
  await touch.up();
  await rest();
  await showTheThumb(tester, by: 40);
  final half = await captureWindow(tester, '$name.half');
  await rest();
  final halfRest = await captureWindow(tester, '$name.half-rest');
  return {little, littleRest, half, halfRest};
}

void main() {
  testWidgets(
    'Given Search open on the phone on 3,000 messages, in the light theme, '
    'when it is captured scrolled up a little and by half, its thumb showing and gone, '
    'then each capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      final sizes = await captureScrolled(
        tester,
        'a699/412.light',
        size: phoneDrawing,
      );

      expect(sizes, {phoneDrawing});
    },
  );

  testWidgets(
    'Given Search open on the phone on 3,000 messages, in the dark theme, '
    'when it is captured scrolled up a little and by half, its thumb showing and gone, '
    'then each capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      final sizes = await captureScrolled(
        tester,
        'a699/412.dark',
        size: phoneDrawing,
      );

      expect(sizes, {phoneDrawing});
    },
  );

  testWidgets(
    'Given Search open on a phone 320 px wide on 3,000 messages, in the light theme, '
    'when it is captured scrolled up a little and by half, its thumb showing and gone, '
    'then each capture is as large as that phone.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);

      final sizes = await captureScrolled(
        tester,
        'a699/320.light',
        size: narrow,
      );

      expect(sizes, {narrow});
    },
  );

  testWidgets(
    'Given Search open on a phone 320 px wide on 3,000 messages, in the dark theme, '
    'when it is captured scrolled up a little and by half, its thumb showing and gone, '
    'then each capture is as large as that phone.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);

      final sizes = await captureScrolled(
        tester,
        'a699/320.dark',
        size: narrow,
      );

      expect(sizes, {narrow});
    },
  );
}
