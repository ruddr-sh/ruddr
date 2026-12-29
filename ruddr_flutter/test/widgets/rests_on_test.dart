import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/still_read.dart';

import '../support/motion.dart';
import '../support/phone.dart';

// What hears where your finger rests on what you read takes no press from
// what's around it, as the hold that takes lines of code for a note (A575,
// A530), nor from what's behind it.

/// [read], 200 tall, heard as you rest on it, over [behind], in a box that
/// tells [onHold] of a long press.
Widget _box({
  required Widget read,
  Widget behind = const SizedBox.shrink(),
  VoidCallback? onHold,
}) => Center(
  child: GestureDetector(
    onLongPress: onHold,
    child: SizedBox(
      width: 200,
      height: 200,
      child: Stack(
        fit: StackFit.expand,
        children: [
          behind,
          RestsOn(
            onRests: (_) {},
            onPresses: () {},
            onLifts: ({required hovers}) {},
            onLeaves: () {},
            child: read,
          ),
        ],
      ),
    ),
  ),
);

void main() {
  testWidgets('Given words you read in a box that hears a long press, '
      'when you hold the words, '
      'then the box hears it.', (tester) async {
    var held = 0;
    await pumpFrame(
      tester,
      _box(read: const Text('int berths = 4;'), onHold: () => held++),
    );

    await tester.longPress(find.text('int berths = 4;'));
    await settle(tester);

    expect(held, 1);
  });

  testWidgets(
    'Given words you read at the top of their room, and a button behind that room, '
    'when you tap under the words, '
    'then the button takes the tap.',
    (tester) async {
      var tapped = 0;
      await pumpFrame(
        tester,
        _box(
          read: const Align(
            alignment: Alignment.topCenter,
            child: Text('int berths = 4;'),
          ),
          behind: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => tapped++,
          ),
        ),
      );

      await tester.tapAt(
        tester.getBottomLeft(find.byType(RestsOn)) + const Offset(20, -20),
      );
      await settle(tester);

      expect(tapped, 1);
    },
  );
}
