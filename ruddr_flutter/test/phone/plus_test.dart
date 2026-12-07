import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;

import '../shell/projects_rail_test.dart' show viewLink;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/templates.dart' show chipSaying;

// One + per page on the phone (navigation.md, *One + per page*; design page
// 63's phone; A233): Home's + makes its page's thing at a tap, a new chat in
// Chats, with Bring in beside it there; in Projects, Bring in goes.

void main() {
  group(
    'Given Home on the phone, Retry fix in pebble_sync its latest chat,',
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: ChatState.atRest));

      testWidgets('when its + is tapped, '
          'then a new chat opens in pebble_sync, with no sheet.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        await tester.tap(plusButton);
        await settle(tester);

        expect(
          (
            pebbleSync: chipSaying('pebble_sync').evaluate().length,
            sheets: find.byType(MenuPanel).evaluate().length,
          ),
          (pebbleSync: 1, sheets: 0),
        );
      });

      testWidgets('when Projects shows, '
          'then its app bar holds +, with no Bring in.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        await tester.tap(viewLink('Projects'));
        await settle(tester);

        final head = find.byType(PhoneAppBar);
        expect(
          (
            plus: find
                .descendant(of: head, matching: plusButton)
                .evaluate()
                .length,
            bringIn: find
                .descendant(of: head, matching: railBringIn)
                .evaluate()
                .length,
          ),
          (plus: 1, bringIn: 0),
        );
      });
    },
  );
}
