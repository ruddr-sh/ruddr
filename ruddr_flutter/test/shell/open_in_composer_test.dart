import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'chat_list_test.dart' show rowOf;
import 'needs_you_test.dart' show needOf;

/// Whether the open chat's composer's field has the keys.
bool fieldHasKeys(WidgetTester tester) =>
    tester.widget<EditableText>(composerField).focusNode.hasFocus;

void main() {
  testWidgets("Given the chats in a desktop's window, "
      "when Search's row in the list is clicked, "
      "then Search opens with its composer's field taking the keys.", (
    tester,
  ) async {
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
    );

    await tester.tap(rowOf('Search · Larch'), kind: PointerDeviceKind.mouse);
    await settle(tester);

    expect(fieldHasKeys(tester), isTrue);
  });

  testWidgets("Given Retry fix's Allow? on its row in a desktop's window, "
      'when its row is clicked, '
      "then Retry fix opens with its composer's field taking the keys.", (
    tester,
  ) async {
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
    );

    await tester.tap(
      needOf('Allow? · git push origin fix/sync-retry'),
      kind: PointerDeviceKind.mouse,
    );
    await settle(tester);

    expect(fieldHasKeys(tester), isTrue);
  });

  testWidgets(
    "Given Search opened from its row in a desktop's window, its field left for a click on the thread, "
    'when its row is clicked again, '
    "then its composer's field takes the keys again.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      await tester.tap(rowOf('Search · Larch'), kind: PointerDeviceKind.mouse);
      await settle(tester);
      await tester.tap(find.byType(ThreadView), kind: PointerDeviceKind.mouse);
      await tester.pump();
      final leftBefore = !fieldHasKeys(tester);

      await tester.tap(rowOf('Search · Larch'), kind: PointerDeviceKind.mouse);
      await tester.pump();

      expect(leftBefore, isTrue);
      expect(fieldHasKeys(tester), isTrue);
    },
  );
}
