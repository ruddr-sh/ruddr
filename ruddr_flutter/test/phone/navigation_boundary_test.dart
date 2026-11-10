import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/title_bar.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'push_test.dart' show rowOf;

/// Delivers the same platform message as Android's back-gesture channel.
Future<void> backGesture(WidgetTester tester, MethodCall event) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.backGesture.name,
    SystemChannels.backGesture.codec.encodeMethodCall(event),
    (_) {},
  );
}

void main() {
  testWidgets('Given a new chat with its role sheet open and keyboard hidden, '
      'when Android Back is pressed twice, '
      'then it closes the sheet before it discards the chat.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await tester.tap(findGlyph(Glyphs.plus));
    await settle(tester);
    tester.testTextInput.hide();
    await tester.tap(find.widgetWithText(HeaderChip, 'Coordinator'));
    await settle(tester);

    await tester.binding.handlePopRoute();
    await settle(tester);
    final sheetAfterFirstBack = find.byType(MenuPanel).evaluate().length;
    final chatAfterFirstBack = find.byType(ChatScreen).evaluate().length;
    await tester.binding.handlePopRoute();
    await settle(tester);

    expect(sheetAfterFirstBack, 0);
    expect(chatAfterFirstBack, 1);
    expect(find.byType(ChatScreen), findsNothing);
    expect(find.byType(Home), findsOneWidget);
    expect(rowOf('New chat · pebble_sync'), findsNothing);
  });

  testWidgets('Given Search pushed over Home, '
      'when Android commits a left-edge back gesture, '
      'then Home returns.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await tester.tap(rowOf('Search · Larch'));
    await settle(tester);

    await backGesture(
      tester,
      const MethodCall('startBackGesture', {
        'touchOffset': [0.0, 300.0],
        'progress': 0.0,
        'swipeEdge': 0,
      }),
    );
    await backGesture(tester, const MethodCall('commitBackGesture'));
    await settle(tester);

    expect(find.byType(ChatScreen), findsNothing);
    expect(find.byType(Home), findsOneWidget);
  });

  testWidgets('Given Search pushed over Home, '
      'when Android cancels a left-edge back gesture, '
      'then its chat stays open.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await tester.tap(rowOf('Search · Larch'));
    await settle(tester);

    await backGesture(
      tester,
      const MethodCall('startBackGesture', {
        'touchOffset': [0.0, 300.0],
        'progress': 0.0,
        'swipeEdge': 0,
      }),
    );
    await backGesture(tester, const MethodCall('cancelBackGesture'));
    await settle(tester);

    expect(find.byType(ChatScreen), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
  });

  testWidgets('Given a pushed chat between status and gesture bars, '
      'when the keyboard covers the gesture bar, '
      'then the composer meets the keyboard without a second bottom inset.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 16);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await tester.tap(rowOf('Search · Larch'));
    await settle(tester);

    tester.view.padding = const FakeViewPadding(top: 24);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();

    expect(tester.getRect(find.byType(ChatScreen)).top, 24);
    expect(
      tester.getRect(find.byType(Composer)).bottom,
      phoneDrawing.height - 300,
    );
  });

  testWidgets(
    'Given a new chat with thirty projects in a narrow desktop window, '
    'when its project sheet opens, '
    'then its gap, at the phone\'s scale, starts below the desktop title bar and keeps the chip visible.',
    (tester) async {
      const window = Size(500, 700);
      setWindowSize(tester, window);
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
      await pumpApp(
        tester,
        backend: FakeBackend(chats: chats),
        frame: FakeFrame(),
      );
      await tester.tap(findGlyph(Glyphs.plus));
      await settle(tester);
      final chip = find.widgetWithText(HeaderChip, 'Folder 0');
      final titleBar = tester.getRect(find.byType(TitleBar));

      await tester.tap(chip);
      await settle(tester);

      final menu = tester.getRect(find.byType(MenuPanel));
      expect(
        menu.top - titleBar.bottom,
        moreOrLessEquals(72 * PhoneShell.zoom),
      );
      expect(menu.bottom, moreOrLessEquals(window.height));
      expect(tester.getRect(chip).bottom, lessThanOrEqualTo(menu.top));
    },
  );

  testWidgets('Given less sheet room than the keyboard and status gap consume, '
      'when a menu opens, '
      'then its height is zero without invalid layout constraints.', (
    tester,
  ) async {
    setWindowSize(tester, const Size(412, 80));
    tester.view.padding = const FakeViewPadding(top: 24);
    tester.view.viewInsets = const FakeViewPadding(bottom: 60);
    await pumpFrame(
      tester,
      Ground(
        child: Center(
          child: Popover(
            anchor: (context, toggle) =>
                HeaderChip(label: 'Choices', onTap: toggle),
            panel: (context, close) => MenuPanel(
              children: [MenuItem(label: 'One', onTap: close)],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.widgetWithText(HeaderChip, 'Choices'));
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(MenuPanel)).height, 0);
  });
}
