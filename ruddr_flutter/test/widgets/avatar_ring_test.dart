import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// The ring around the mark on the avatar of the row whose first line reads
/// [line]: the ground the dot stands out from.
Color markRingOf(WidgetTester tester, String line) {
  final avatar = find.descendant(
    of: find.ancestor(of: find.text(line), matching: find.byType(ChatRow)),
    matching: find.byType(Avatar),
  );
  final palette = Palette.of(tester.element(avatar));
  final dot = tester.widget<DecoratedBox>(
    find.descendant(
      of: avatar,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).color == palette.accent,
      ),
    ),
  );
  return (dot.decoration as BoxDecoration).boxShadow!.single.color;
}

void main() {
  testWidgets(
    "Given Retry fix's row in the light theme, its avatar marked for its Allow?, "
    'when the mouse comes over the row, '
    "then midway the mark's ring is fading from the rail's ground to the row's.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: FakeBackend(chats: [ChatState.retryFix]));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);

      await mouse.moveTo(
        tester.getCenter(find.text('Retry fix · pebble_sync')),
      );
      await tester.pump();
      await tester.pump(midMotion);
      final midway = markRingOf(tester, 'Retry fix · pebble_sync');
      await tester.pump(motionLimit);

      expect(midway, isNot(Palette.light.surface));
      expect(midway, isNot(markRingOf(tester, 'Retry fix · pebble_sync')));
    },
  );
}
