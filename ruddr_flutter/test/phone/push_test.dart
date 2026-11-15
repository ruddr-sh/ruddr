import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// Finds the row whose first line reads [line]: a chat's name and project.
Finder rowOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(ChatRow));

/// Finds what [finder] finds on the chat pushed over Home.
Finder onChat(Finder finder) =>
    find.descendant(of: find.byType(ChatScreen), matching: finder);

/// How far from the screen's left the chat pushed over Home stands.
double chatLeft(WidgetTester tester) =>
    tester.getTopLeft(find.byType(ChatScreen)).dx;

void main() {
  testWidgets('Given Home, '
      'when you tap a chat\'s row, '
      'then its chat is pushed, named in its app bar over its project.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await tester.tap(rowOf('Search · Larch'));
    await settle(tester);

    expect(chatLeft(tester), 0);
    expect(
      tester.getRect(onChat(find.text('Search'))).bottom,
      lessThanOrEqualTo(tester.getRect(onChat(find.text('Larch'))).top),
    );
  });

  testWidgets('Given Home, '
      'when you tap a chat\'s row, '
      'then its chat starts sliding in from the right.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await tester.tap(rowOf('Search · Larch'));
    await tester.pump();
    final moving = tester.hasRunningAnimations;
    await tester.pump(midMotion);

    expect(moving, isTrue);
    expect(chatLeft(tester), inExclusiveRange(0, phoneDrawing.width));
  });

  testWidgets('Given Home, '
      'when you tap a chat\'s row, '
      'then its chat is in place within motion.md\'s limit.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await tester.tap(rowOf('Search · Larch'));
    await tester.pump();
    await tester.pump(motionLimit);

    expect(tester.hasRunningAnimations, isFalse);
    expect(chatLeft(tester), 0);
  });

  testWidgets(
    'Given Android\'s status bar 24 px tall and its navigation bar 16 px tall, '
    'when you tap a chat\'s row on Home, '
    'then its chat is pushed between them.',
    (tester) async {
      setPhoneDrawingSize(tester);
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      await tester.tap(rowOf('Search · Larch'));
      await settle(tester);

      expect(
        tester.getRect(find.byType(ChatScreen)),
        rectMoreOrLessEquals(
          Rect.fromLTRB(0, 24, phoneDrawing.width, phoneDrawing.height - 16),
        ),
      );
    },
  );

  testWidgets('Given an Allow? in Needs you, '
      'when you tap its row, '
      'then its chat is pushed.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await tester.tap(find.text('git push origin fix/sync-retry'));
    await settle(tester);

    expect(onChat(find.text('Retry fix')), findsOneWidget);
  });

  group('Given Search\'s chat pushed over Home,', () {
    testWidgets('when you tap ←, '
        'then it starts sliding back out to the right.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await tester.tap(rowOf('Search · Larch'));
      await settle(tester);

      await tester.tap(onChat(findGlyph(Glyphs.back)));
      await tester.pump();
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(chatLeft(tester), inExclusiveRange(0, phoneDrawing.width));
    });

    testWidgets('when you tap ←, '
        'then Home is back within motion.md\'s limit.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await tester.tap(rowOf('Search · Larch'));
      await settle(tester);

      await tester.tap(onChat(findGlyph(Glyphs.back)));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(tester.hasRunningAnimations, isFalse);
      expect(find.byType(ChatScreen), findsNothing);
    });

    testWidgets('when you tap ←, '
        'then Home has no row selected.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await tester.tap(rowOf('Search · Larch'));
      await settle(tester);

      await tester.tap(onChat(findGlyph(Glyphs.back)));
      await settle(tester);

      expect(find.byType(RowSelection), findsNothing);
    });

    testWidgets('when Android\'s back is pressed, '
        'then Home is back.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await tester.tap(rowOf('Search · Larch'));
      await settle(tester);

      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(find.byType(ChatScreen), findsNothing);
      expect(find.byType(Home), findsOneWidget);
    });

    testWidgets('when the keyboard comes up, '
        'then the composer stands on it.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await tester.tap(rowOf('Search · Larch'));
      await settle(tester);

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();

      expect(
        tester.getRect(find.byType(Composer)).bottom,
        phoneDrawing.height - 300,
      );
    });

    testWidgets('when reduced motion turns on and you tap ←, '
        'then one frame shows Home and nothing moves.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await tester.tap(rowOf('Search · Larch'));
      await settle(tester);

      setReducedMotion(tester);
      await tester.pump();
      await tester.tap(onChat(findGlyph(Glyphs.back)));
      await tester.pump();

      expect(find.byType(ChatScreen), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets('Given reduced motion, '
      'when you tap a chat\'s row, '
      'then one frame pushes its chat and nothing moves.', (tester) async {
    setPhoneDrawingSize(tester);
    setReducedMotion(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await tester.tap(rowOf('Search · Larch'));
    await tester.pump();

    expect(chatLeft(tester), 0);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given Home, '
      'when you tap +, '
      'then a new chat is pushed, New chat over its project and role chips.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      seeds: () => 'as56',
    );

    await chooseNewChat(tester);
    await settle(tester);

    final title = tester.getRect(onChat(find.text('New chat')));
    for (final chip in ['pebble_sync', 'Coordinator']) {
      final rect = tester.getRect(
        onChat(find.widgetWithText(HeaderChip, chip)),
      );
      expect(rect.top, greaterThanOrEqualTo(title.bottom));
    }
  });

  group('Given a new chat pushed over Home,', () {
    testWidgets('when you go back without sending, '
        'then Home lists no new chat.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        seeds: () => 'as56',
      );
      await chooseNewChat(tester);
      await settle(tester);

      await tester.tap(onChat(findGlyph(Glyphs.back)));
      await settle(tester);

      expect(rowOf('New chat · pebble_sync'), findsNothing);
    });

    testWidgets('when you tap its role chip, '
        'then its menu rises as a sheet to the screen\'s foot.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        seeds: () => 'as56',
      );
      await chooseNewChat(tester);
      await settle(tester);

      await tester.tap(find.widgetWithText(HeaderChip, 'Coordinator'));
      await settle(tester);

      final menu = find.byType(MenuPanel);
      expect(Popover.inSheet(tester.element(menu)), isTrue);
      expect(tester.getRect(menu).bottom, phoneDrawing.height);
    });

    testWidgets('when you send its first message, '
        'then the same screen carries on with its thread.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        seeds: () => 'as56',
      );
      await chooseNewChat(tester);
      await settle(tester);
      final screen = tester.element(find.byType(ChatScreen));

      await tester.enterText(
        onChat(find.byType(EditableText)),
        'Next: the empty state for Search.',
      );
      await tester.tap(onChat(findGlyph(Glyphs.send)));
      // Its agent works from then on, and its avatar never comes to rest.
      final message = onChat(find.text('Next: the empty state for Search.'));
      for (var frame = 0; frame < 10 && message.evaluate().isEmpty; frame++) {
        await tester.pump();
      }

      expect(message, findsOneWidget);
      expect(tester.element(find.byType(ChatScreen)), same(screen));
      expect(
        onChat(find.text("Your first message starts this chat's coordinator.")),
        findsNothing,
      );
    });
  });

  group(
    'Given a new chat pushed over Home between a 24 px status bar and a 16 px navigation bar,',
    () {
      testWidgets('when you open its role menu, '
          'then its scrim covers the whole screen, bars and all.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
        setPhoneDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          seeds: () => 'as56',
        );
        await chooseNewChat(tester);
        await settle(tester);

        await tester.tap(find.widgetWithText(HeaderChip, 'Coordinator'));
        await settle(tester);

        expect(
          tester.getRect(
            find.descendant(
              of: find.byType(AnimatedModalBarrier),
              matching: find.byType(ModalBarrier),
            ),
          ),
          Offset.zero & phoneDrawing,
        );
      });

      testWidgets('when you open its role menu, '
          'then its menu\'s ground runs under the navigation bar.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
        setPhoneDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          seeds: () => 'as56',
        );
        await chooseNewChat(tester);
        await settle(tester);

        await tester.tap(find.widgetWithText(HeaderChip, 'Coordinator'));
        await settle(tester);

        expect(
          tester.getRect(find.byType(MenuPanel)).bottom,
          moreOrLessEquals(phoneDrawing.height),
        );
      });
    },
  );

  group(
    'Given a new chat pushed over Home under a 24 px status bar with more projects than its project menu has room for,',
    () {
      testWidgets(
        'when you open its project menu, '
        'then the menu stops under its project chip, in its row under the app bar, '
        "nearer it than Material's 72 px, at the phone's scale, would.",
        (tester) async {
          setPhoneDrawingSize(tester);
          tester.view.padding = const FakeViewPadding(top: 24);
          final chats = [
            ChatState.search,
            for (var index = 0; index < 30; index++)
              Chat(
                id: ChatId(100 + index),
                name: 'Task $index',
                project: 'Folder $index',
                projectId: ProjectId(100 + index),
                folder: '/scratch/Folder $index',
                latestAt: DateTime(
                  2026,
                  11,
                  7,
                ).subtract(Duration(minutes: index)),
              ),
          ];
          setPhoneDrawingSize(tester);
          await pumpApp(
            tester,
            backend: FakeBackend(chats: chats),
            seeds: () => 'as56',
          );
          await chooseNewChat(tester);
          await settle(tester);

          final chip = find.widgetWithText(HeaderChip, 'Folder 0');
          await tester.tap(chip);
          await settle(tester);

          expect(
            tester.getRect(find.byType(MenuPanel)).top -
                tester.getRect(chip).bottom,
            inExclusiveRange(0, 72 * PhoneShell.zoom),
          );
        },
      );

      testWidgets('when you open its project menu, '
          'then its project chip stays in sight above the menu.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        tester.view.padding = const FakeViewPadding(top: 24);
        final chats = [
          ChatState.search,
          for (var index = 0; index < 30; index++)
            Chat(
              id: ChatId(100 + index),
              name: 'Task $index',
              project: 'Folder $index',
              projectId: ProjectId(100 + index),
              folder: '/scratch/Folder $index',
              latestAt: DateTime(
                2026,
                11,
                7,
              ).subtract(Duration(minutes: index)),
            ),
        ];
        setPhoneDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: chats),
          seeds: () => 'as56',
        );
        await chooseNewChat(tester);
        await settle(tester);
        final chip = find.widgetWithText(HeaderChip, 'Folder 0');

        await tester.tap(chip);
        await settle(tester);

        expect(
          tester.getRect(chip).bottom,
          lessThanOrEqualTo(tester.getRect(find.byType(MenuPanel)).top),
        );
      });

      testWidgets(
        'when you open its project menu and tap where its project chip is, '
        'then the tap lands in the gap and dismisses the menu.',
        (tester) async {
          setPhoneDrawingSize(tester);
          tester.view.padding = const FakeViewPadding(top: 24);
          final chats = [
            ChatState.search,
            for (var index = 0; index < 30; index++)
              Chat(
                id: ChatId(100 + index),
                name: 'Task $index',
                project: 'Folder $index',
                projectId: ProjectId(100 + index),
                folder: '/scratch/Folder $index',
                latestAt: DateTime(
                  2026,
                  11,
                  7,
                ).subtract(Duration(minutes: index)),
              ),
          ];
          setPhoneDrawingSize(tester);
          await pumpApp(
            tester,
            backend: FakeBackend(chats: chats),
            seeds: () => 'as56',
          );
          await chooseNewChat(tester);
          await settle(tester);
          final chip = find.widgetWithText(HeaderChip, 'Folder 0');
          await tester.tap(chip);
          await settle(tester);

          final tap = tester.getCenter(chip);
          final menuTop = tester.getRect(find.byType(MenuPanel)).top;

          await tester.tapAt(tap);
          await settle(tester);

          expect(tap.dy, lessThan(menuTop));
          expect(find.byType(MenuPanel), findsNothing);
        },
      );
    },
  );
}
