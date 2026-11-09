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
    'Given a long project menu on the phone scrolled away from its top, '
    'when one pull crosses its top, '
    'then the sheet follows the remainder of that pull.',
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
      final risen = tester.getRect(menu);
      final scroll = tester
          .state<ScrollableState>(
            find.descendant(of: menu, matching: find.byType(Scrollable)),
          )
          .position;
      await tester.drag(menu, const Offset(0, -80));
      await settle(tester);
      final pull = await tester.startGesture(tester.getCenter(menu));
      await pull.moveBy(const Offset(0, 20));
      await tester.pump();
      // The menu scrolls in its own measure, the screen's over its zoom.
      final remaining = scroll.pixels * PhoneShell.zoom;

      await pull.moveBy(Offset(0, remaining + 40));
      await tester.pump();
      final after = tester.getRect(menu);
      final menuOffset = scroll.pixels;
      await pull.up();
      await settle(tester);

      expect(remaining, greaterThan(0));
      expect(
        after.top - risen.top,
        moreOrLessEquals(40),
        reason: 'The menu is at offset $menuOffset after reaching its top.',
      );
      expect(menuOffset, 0);
    },
  );

  testWidgets(
    'Given a long project menu on the phone pulled down from its top, '
    'when the same pull reverses and returns the sheet home, '
    'then it moves the sheet first and scrolls the menu only after it returns.',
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
      final risen = tester.getRect(menu);
      final scroll = tester
          .state<ScrollableState>(
            find.descendant(of: menu, matching: find.byType(Scrollable)),
          )
          .position;
      final pull = await tester.startGesture(tester.getCenter(menu));
      await pull.moveBy(const Offset(0, 20));
      await tester.pump();
      await pull.moveBy(const Offset(0, 60));
      await tester.pump();
      final lowered = tester.getRect(menu).top;

      await pull.moveBy(const Offset(0, -20));
      await tester.pump();
      final returning = tester.getRect(menu).top;
      final held = scroll.pixels;
      await pull.moveBy(const Offset(0, -60));
      await tester.pump();
      final home = tester.getRect(menu).top;
      await pull.moveBy(const Offset(0, -30));
      await tester.pump();
      final scrolled = scroll.pixels;
      await pull.up();
      await settle(tester);

      expect(lowered, greaterThan(risen.top));
      expect(returning, moreOrLessEquals(lowered - 20));
      expect(held, 0);
      expect(home, risen.top);
      expect(scrolled, greaterThan(0));
    },
  );

  testWidgets(
    'Given a long project sheet on the phone settling after a short pull, '
    'when a new upward pull catches it before it returns, '
    'then the sheet follows the finger before its menu scrolls.',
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
      final risen = tester.getRect(menu);
      final scroll = tester
          .state<ScrollableState>(
            find.descendant(of: menu, matching: find.byType(Scrollable)),
          )
          .position;
      final pull = await tester.startGesture(tester.getCenter(menu));
      await pull.moveBy(const Offset(0, 20));
      await tester.pump();
      await pull.moveBy(const Offset(0, 80));
      await tester.pump();
      await pull.up();
      await tester.pump();
      final next = await tester.startGesture(tester.getCenter(menu));
      await next.moveBy(const Offset(0, -20));
      await tester.pump();
      final before = tester.getRect(menu).top;

      await next.moveBy(const Offset(0, -10));
      await tester.pump();
      final after = tester.getRect(menu).top;
      final offset = scroll.pixels;
      await next.up();
      await settle(tester);

      expect(before, greaterThan(risen.top + 10));
      expect(
        after - before,
        moreOrLessEquals(-10),
        reason:
            'The menu scrolled to $offset while its sheet was below its place.',
      );
      expect(offset, 0);
    },
  );
}
