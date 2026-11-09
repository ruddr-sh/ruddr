import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/motion.dart';
import '../support/phone.dart';

void main() {
  testWidgets(
    "Given a long project sheet on the phone pulled 40 px down from its menu's top, "
    'when the same pull goes back up 70 px in one move, '
    'then the sheet is back in its place and its menu has scrolled the other 30 px.',
    (tester) async {
      final chats = [
        for (var index = 0; index < 30; index++)
          Chat(
            id: ChatId(100 + index),
            name: 'Task $index',
            project: 'Folder $index',
            projectId: ProjectId(100 + index),
            folder: '/scratch/Folder $index',
            latestAt: DateTime(2026, 11, 7).subtract(Duration(minutes: index)),
          ),
      ];
      setPhoneDrawingSize(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: chats),
        seeds: () => 'as56',
      );
      await tester.tap(findGlyph(Glyphs.plus));
      await settle(tester);
      await tester.tap(find.widgetWithText(HeaderChip, 'Folder 0'));
      await settle(tester);
      final menu = find.byType(MenuPanel);
      final risen = tester.getRect(menu).top;
      final scroll = tester
          .state<ScrollableState>(
            find.descendant(of: menu, matching: find.byType(Scrollable)),
          )
          .position;
      final pull = await tester.startGesture(tester.getCenter(menu));
      // The touch slop, which moves nothing.
      await pull.moveBy(const Offset(0, 20));
      await tester.pump();
      await pull.moveBy(const Offset(0, 40));
      await tester.pump();
      final lowered = tester.getRect(menu).top;

      await pull.moveBy(const Offset(0, -70));
      await tester.pump();
      final back = tester.getRect(menu).top;
      // The menu scrolls in its own measure, the screen's over its zoom.
      final scrolled = scroll.pixels * PhoneShell.zoom;
      await pull.up();
      await settle(tester);

      expect(lowered, moreOrLessEquals(risen + 40));
      expect(back, risen);
      expect(scrolled, moreOrLessEquals(30));
    },
  );
}
