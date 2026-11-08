import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/phone/chat_screen.dart';
import 'package:command_flutter/src/phone/emergency_screen.dart';
import 'package:command_flutter/src/phone/home.dart';
import 'package:command_flutter/src/shell.dart';
import 'package:command_flutter/src/shell/composer.dart';
import 'package:command_flutter/src/shell/screen_view.dart';
import 'package:command_flutter/src/widgets/chips.dart';
import 'package:command_flutter/src/widgets/glyph.dart';
import 'package:command_flutter/src/widgets/popover.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'emergency_boundary_test.dart' show PendingScreens;
import 'push_test.dart' show chatLeft, onChat, rowOf;

/// A desktop window as tall as the phone's drawing, so that only its width
/// changes as it crosses the phone's.
const desktopWindow = Size(1280, 915);

/// Finds where you type on [view]: a chat's composer, the agent's screen on
/// the phone, or the desktop's screen view.
Finder typingOn(Type view) =>
    find.descendant(of: find.byType(view), matching: find.byType(EditableText));

/// What is typed on [view].
String typedOn(WidgetTester tester, Type view) =>
    tester.widget<EditableText>(typingOn(view)).controller.text;

/// How far from the screen's left the agent's screen stands.
double screenLeft(WidgetTester tester) =>
    tester.getTopLeft(find.byType(EmergencyScreen)).dx;

/// Finds the agent's screen as [text] on [view]: the agent's screen on the
/// phone, or the desktop's screen view.
Finder screenTextOn(Type view, String text) => find.descendant(
  of: find.byType(view),
  matching: find.byWidgetPredicate(
    (widget) => widget is RichText && widget.text.toPlainText() == text,
  ),
);

void main() {
  testWidgets('Given Retry fix\'s agent\'s screen open in a desktop window, '
      'when the window narrows to a phone\'s width, '
      'then the screen shows in place over its chat, with nothing thrown.', (
    tester,
  ) async {
    setWindowSize(tester, desktopWindow);
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend, frame: FakeFrame());
    await tester.tap(rowOf('Retry fix · pebble_sync'));
    await settle(tester);
    await tester.tap(find.text('Open screen'));
    await settle(tester);

    tester.view.physicalSize = phoneDrawing;
    await tester.pump();
    final left = screenLeft(tester);
    await tester.pump(motionLimit);

    expect(left, 0);
    expect(find.byType(EmergencyScreen), findsOneWidget);
    expect(find.byType(ChatScreen), findsNothing);
    expect(find.byType(ChatScreen, skipOffstage: false), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Given Retry fix\'s agent\'s screen open in a desktop window, '
      'when the window narrows to a phone\'s width and Back is pressed, '
      'then its chat shows, with nothing thrown.', (tester) async {
    setWindowSize(tester, desktopWindow);
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend, frame: FakeFrame());
    await tester.tap(rowOf('Retry fix · pebble_sync'));
    await settle(tester);
    await tester.tap(find.text('Open screen'));
    await settle(tester);

    tester.view.physicalSize = phoneDrawing;
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(motionLimit);

    expect(find.byType(EmergencyScreen), findsNothing);
    expect(onChat(find.text('Open screen')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Given Retry fix\'s agent\'s screen open in a desktop window, '
      'when the window narrows to 800 px, still a desktop\'s width, '
      'then the chat area still shows the screen, with nothing thrown.', (
    tester,
  ) async {
    setWindowSize(tester, desktopWindow);
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend, frame: FakeFrame());
    await tester.tap(rowOf('Retry fix · pebble_sync'));
    await settle(tester);
    await tester.tap(find.text('Open screen'));
    await settle(tester);

    tester.view.physicalSize = const Size(800, 915);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(find.byType(ScreenView), findsOneWidget);
    expect(find.byType(EmergencyScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Given Retry fix\'s chat open in a desktop window, '
      'when the window narrows to a phone\'s width, '
      'then its chat shows in place over Home, with nothing thrown.', (
    tester,
  ) async {
    setWindowSize(tester, desktopWindow);
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend, frame: FakeFrame());
    await tester.tap(rowOf('Retry fix · pebble_sync'));
    await settle(tester);

    tester.view.physicalSize = phoneDrawing;
    await tester.pump();
    final left = chatLeft(tester);
    await tester.pump(motionLimit);

    expect(left, 0);
    expect(onChat(find.text('Open screen')), findsOneWidget);
    expect(find.byType(Home), findsNothing);
    expect(find.byType(Home, skipOffstage: false), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Given Retry fix\'s agent\'s screen open in a window as narrow as a phone, with status typed on it, '
    'when the window widens to a desktop\'s width, '
    'then the chat area shows the screen with status still typed, with nothing thrown.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await settle(tester);
      await tester.enterText(typingOn(EmergencyScreen), 'status');

      tester.view.physicalSize = desktopWindow;
      await tester.pump();
      await tester.pump(motionLimit);

      expect(typedOn(tester, ScreenView), 'status');
      expect(backend.pressed, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given Retry fix\'s agent\'s screen open in a window as narrow as a phone, with status typed on it, '
    'when the window widens to a desktop\'s width and narrows back, '
    'then the screen shows in place over its chat with status still typed, with nothing thrown.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await settle(tester);
      await tester.enterText(typingOn(EmergencyScreen), 'status');

      tester.view.physicalSize = desktopWindow;
      await tester.pump();
      await tester.pump(motionLimit);
      tester.view.physicalSize = phoneDrawing;
      await tester.pump();
      final left = screenLeft(tester);
      await tester.pump(motionLimit);

      expect(left, 0);
      expect(typedOn(tester, EmergencyScreen), 'status');
      expect(backend.pressed, isEmpty);
      expect(find.byType(ChatScreen), findsNothing);
      expect(find.byType(ChatScreen, skipOffstage: false), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given Retry fix\'s agent\'s screen open in a window as narrow as a phone, with status typed on it, '
    'when the window widens to a desktop\'s width, narrows back and Back is pressed, '
    'then its chat shows without status being pressed, with nothing thrown.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await settle(tester);
      await tester.enterText(typingOn(EmergencyScreen), 'status');

      tester.view.physicalSize = desktopWindow;
      await tester.pump();
      await tester.pump(motionLimit);
      tester.view.physicalSize = phoneDrawing;
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(motionLimit);

      expect(find.byType(EmergencyScreen), findsNothing);
      expect(onChat(find.text('Open screen')), findsOneWidget);
      expect(backend.pressed, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given a new chat in a desktop window, with a draft and its role menu open, '
    'when the window narrows to a phone\'s width, '
    'then the new chat shows in place with its draft and no sheet, with nothing thrown.',
    (tester) async {
      setWindowSize(tester, desktopWindow);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      await tester.tap(findGlyph(Glyphs.plus));
      await settle(tester);
      await tester.enterText(typingOn(Composer), 'Keep this draft.');
      await tester.tap(find.widgetWithText(HeaderChip, 'No role'));
      await settle(tester);

      tester.view.physicalSize = phoneDrawing;
      await tester.pump();
      final left = chatLeft(tester);
      await settle(tester);

      expect(left, 0);
      expect(typedOn(tester, ChatScreen), 'Keep this draft.');
      expect(find.byType(MenuPanel), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given a new chat in a desktop window, with a draft and its role menu open, '
    'when the window narrows to a phone\'s width and widens back, '
    'then the chat area shows the new chat with its draft and no menu, with nothing thrown.',
    (tester) async {
      setWindowSize(tester, desktopWindow);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      await tester.tap(findGlyph(Glyphs.plus));
      await settle(tester);
      await tester.enterText(typingOn(Composer), 'Keep this draft.');
      await tester.tap(find.widgetWithText(HeaderChip, 'No role'));
      await settle(tester);

      tester.view.physicalSize = phoneDrawing;
      await tester.pump();
      await settle(tester);
      tester.view.physicalSize = desktopWindow;
      await tester.pump();
      await settle(tester);

      expect(find.byType(Shell), findsOneWidget);
      expect(typedOn(tester, Composer), 'Keep this draft.');
      expect(find.byType(MenuPanel), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given a new chat in a window as narrow as a phone, with its folder sheet open, '
    'when the window widens to a desktop\'s width, '
    'then the chat area shows the new chat with no menu, with nothing thrown.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      await tester.tap(findGlyph(Glyphs.plus));
      await settle(tester);
      await tester.tap(find.widgetWithText(HeaderChip, 'pebble_sync'));
      await settle(tester);

      tester.view.physicalSize = desktopWindow;
      await tester.pump();
      await settle(tester);

      expect(find.byType(Shell), findsOneWidget);
      expect(find.widgetWithText(HeaderChip, 'pebble_sync'), findsOneWidget);
      expect(find.byType(MenuPanel), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given a new chat in a window as narrow as a phone, with its folder sheet open, '
    'when the window widens to a desktop\'s width, narrows back and Back is pressed, '
    'then Home shows without the new chat, with nothing thrown.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      await tester.tap(findGlyph(Glyphs.plus));
      await settle(tester);
      await tester.tap(find.widgetWithText(HeaderChip, 'pebble_sync'));
      await settle(tester);

      tester.view.physicalSize = desktopWindow;
      await tester.pump();
      await settle(tester);
      tester.view.physicalSize = phoneDrawing;
      await tester.pump();
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(find.byType(MenuPanel), findsNothing);
      expect(find.byType(ChatScreen), findsNothing);
      expect(find.byType(Home), findsOneWidget);
      expect(rowOf('New chat · pebble_sync'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given Retry fix\'s agent\'s screen open in a desktop window, showing its text, '
    'when the window narrows to a phone\'s width, '
    'then the phone\'s screen shows that text from its first frame.',
    (tester) async {
      setWindowSize(tester, desktopWindow);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await settle(tester);

      tester.view.physicalSize = phoneDrawing;
      await tester.pump();

      expect(screenTextOn(EmergencyScreen, FailedState.screen), findsOneWidget);
    },
  );

  testWidgets(
    'Given Retry fix\'s agent\'s screen open in a window as narrow as a phone, showing its text, '
    'when the window widens to a desktop\'s width, '
    'then the screen view shows that text from its first frame.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await settle(tester);

      tester.view.physicalSize = desktopWindow;
      await tester.pump();

      expect(screenTextOn(ScreenView, FailedState.screen), findsOneWidget);
    },
  );

  testWidgets(
    'Given Retry fix\'s agent\'s screen open in a desktop window, showing its text, and the agent\'s screen since changed, '
    'when the window narrows to a phone\'s width, '
    'then the phone\'s screen shows the text read last until its own read shows the new one in its place.',
    (tester) async {
      setWindowSize(tester, desktopWindow);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await settle(tester);
      backend.screens[ChatState.retryFix.id] = 'The push went through.';

      tester.view.physicalSize = phoneDrawing;
      await tester.pump();
      final first = screenTextOn(
        EmergencyScreen,
        FailedState.screen,
      ).evaluate().length;
      await tester.pump();

      expect(first, 1);
      expect(
        screenTextOn(EmergencyScreen, 'The push went through.'),
        findsOneWidget,
      );
      expect(screenTextOn(EmergencyScreen, FailedState.screen), findsNothing);
    },
  );

  testWidgets(
    'Given Retry fix\'s agent\'s screen read twice at the same server time in a phone window, with different text in the later reply, '
    'when the window widens to a desktop\'s width, '
    'then the screen view shows the later reply\'s text from its first frame.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = PendingScreens(
        chats: FailedState.atRest(FailedState.blocked),
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await tester.pump();
      backend.reads.last.complete(
        ScreenText(text: FailedState.screen, readAt: FailedState.drawnAt),
      );
      await settle(tester);
      await tester.pump(screenReadEvery);
      backend.reads.last.complete(
        ScreenText(text: 'The push went through.', readAt: FailedState.drawnAt),
      );
      await tester.pump();

      tester.view.physicalSize = desktopWindow;
      await tester.pump();

      expect(
        screenTextOn(ScreenView, 'The push went through.'),
        findsOneWidget,
      );
      expect(screenTextOn(ScreenView, FailedState.screen), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given Retry fix\'s agent\'s screen reopened in a window as narrow as a phone as it slid back to its chat, showing newer text than the read its leaving screen got back late, '
    'when the window widens to a desktop\'s width, '
    'then the screen view shows the newer text from its first frame.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = PendingScreens(
        chats: FailedState.atRest(FailedState.blocked),
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await tester.pump();
      backend.reads.last.complete(
        ScreenText(text: FailedState.screen, readAt: FailedState.drawnAt),
      );
      await settle(tester);
      await tester.pump(screenReadEvery);
      final older = backend.reads.last;
      await tester.binding.handlePopRoute();
      await tester.pump(Duration.zero);
      await tester.pump(midMotion);
      await tester.tap(onChat(find.text('Open screen')));
      await tester.pump();
      backend.reads.last.complete(
        ScreenText(
          text: 'The push went through.',
          readAt: FailedState.drawnAt.add(const Duration(seconds: 2)),
        ),
      );
      await tester.pump();
      older.complete(
        ScreenText(
          text: FailedState.screen,
          readAt: FailedState.drawnAt.add(const Duration(seconds: 1)),
        ),
      );
      await settle(tester);

      tester.view.physicalSize = desktopWindow;
      await tester.pump();

      expect(
        screenTextOn(ScreenView, 'The push went through.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given Retry fix\'s agent\'s screen reopened in a desktop window as it faded back to its chat, showing newer text than the read its leaving view got back late, '
    'when the window narrows to a phone\'s width, '
    'then the phone\'s screen shows the newer text from its first frame.',
    (tester) async {
      setWindowSize(tester, desktopWindow);
      final backend = PendingScreens(
        chats: FailedState.atRest(FailedState.blocked),
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open screen'));
      await tester.pump();
      backend.reads.last.complete(
        ScreenText(text: FailedState.screen, readAt: FailedState.drawnAt),
      );
      await settle(tester);
      await tester.pump(screenReadEvery);
      final older = backend.reads.last;
      await tester.tap(
        find.descendant(
          of: find.byType(ScreenView),
          matching: find.text('Chat'),
        ),
      );
      await tester.pump();
      await tester.pump(midMotion);
      await tester.tap(find.text('Open screen'));
      await tester.pump();
      backend.reads.last.complete(
        ScreenText(
          text: 'The push went through.',
          readAt: FailedState.drawnAt.add(const Duration(seconds: 2)),
        ),
      );
      await tester.pump();
      older.complete(
        ScreenText(
          text: FailedState.screen,
          readAt: FailedState.drawnAt.add(const Duration(seconds: 1)),
        ),
      );
      await settle(tester);

      tester.view.physicalSize = phoneDrawing;
      await tester.pump();

      expect(
        screenTextOn(EmergencyScreen, 'The push went through.'),
        findsOneWidget,
      );
    },
  );
}
