import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';

import '../shell/box_lists_test.dart' show clickSend;
import '../shell/box_typed_ahead_test.dart' show typeAhead;
import '../support/app.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/shortcuts.dart';

// A box takes what you typed on the phone as on the desktop (L699), from a
// keyboard of its own too.

void main() {
  readsSemantics();

  testWidgets(
    "Given Ruddr Coordinator's box on the phone, a keyboard joined to it, "
    r'when you type $te, which lists test, go on to $simplify and press Enter before the next frame, '
    'then simplify is picked.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await showCoordinator(tester, ShortcutsPage.backend());
      await typeInComposer(tester, r'$te');

      await typeAhead(tester, r'$simplify', [LogicalKeyboardKey.enter]);

      expect(picksIn(tester, composerField).join(), r'$simplify');
    },
  );

  testWidgets(
    "Given Ruddr Coordinator's box on the phone, its agent's lists still on their way, "
    'when you type /model and tap Send, '
    "then its agent's card opens, and nothing is sent.",
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = ShortcutsPage.backend()..shortcuts = {};
      await showCoordinator(tester, backend);
      await typeInComposer(tester, '/model');

      await clickSend(tester);

      expect(
        (find.byType(AgentCard).evaluate().length, backend.sent.length),
        (1, 0),
      );
    },
  );
}
