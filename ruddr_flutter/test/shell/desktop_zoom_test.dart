import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart';
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/shell/title_bar.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';

void main() {
  testWidgets(
    'Given a desktop window 1280 px wide with its title bar, '
    'when the app starts, '
    'then the title bar draws across the window, laid out in the zoom\'s fewer points.',
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));

      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );

      final titleBar = find.byType(TitleBar);
      expect(tester.getRect(titleBar).width, 1280);
      expect(
        tester.getSize(titleBar).width,
        moreOrLessEquals(1280 / Shell.zoom),
      );
    },
  );

  testWidgets(
    'Given a phone turned sideways, 915 px wide with no window around it, '
    'when the app starts, '
    'then the desktop\'s shell is laid out across the window\'s own points, with no zoom.',
    (tester) async {
      setWindowSize(tester, const Size(915, 412));

      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      expect(tester.getSize(find.byType(Shell)), const Size(915, 412));
    },
  );

  testWidgets(
    'Given a phone\'s window 412 px wide, '
    'when the app starts, '
    'then its shell is laid out across the window\'s own points, with no desktop zoom.',
    (tester) async {
      setPhoneDrawingSize(tester);

      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      expect(tester.getSize(find.byType(PhoneShell)), phoneDrawing);
    },
  );
}
