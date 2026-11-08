import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/widgets/popover.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/new_chat_test.dart' show chip;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'sideways_test.dart';

// Kept in its own file to open the first menu in a fresh app runtime.
void main() {
  testWidgets(
    'Given the first folder menu opened with reduced motion on a sideways phone above a 200 px keyboard, '
    'when the status bar moves its chip down in the following frame, '
    'then that frame already keeps the menu above the keyboard.',
    (tester) async {
      setSideways(tester);
      setReducedMotion(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      openChat(tester, ChatState.search.id);
      await settle(tester);
      await tapPlus(tester);
      await settle(tester);
      setKeyboard(tester, 200);
      await tester.pump();
      await tester.tap(chip('Larch'));
      await tester.pump();
      final before = tester.getRect(find.byType(MenuPanel));
      final movingBefore = tester.hasRunningAnimations;

      tester.view.viewPadding = const FakeViewPadding(
        top: 64,
        left: 48,
        bottom: 20,
      );
      setKeyboard(tester, 200);
      await tester.pump();
      final after = tester.getRect(find.byType(MenuPanel));

      expect(movingBefore, isFalse);
      expect(after.top, greaterThan(before.top));
      expect(after.bottom, lessThanOrEqualTo(sideways.height - 200));
      expect(tester.takeException(), isNull);
    },
  );
}
