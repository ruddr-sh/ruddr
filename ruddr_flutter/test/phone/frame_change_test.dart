import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/emergency_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/agent_card_test.dart' show agentMenu, openAgents;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/terminal.dart';
import 'push_test.dart' show chatLeft, onChat, rowOf;

/// A desktop window as tall as the phone's drawing, so that only its width
/// changes as it crosses the phone's.
const desktopWindow = Size(1280, 915);

/// Finds where you write in the chat's box on [view]: a chat's composer,
/// the agent's screen on the phone, or the desktop's screen view, once its
/// box slid up.
Finder typingOn(Type view) => find.descendant(
  of: find.byType(view),
  matching: find.descendant(
    of: find.byType(MessageBox),
    matching: find.byType(EditableText),
  ),
);

/// What is typed on [view].
String typedOn(WidgetTester tester, Type view) =>
    tester.widget<EditableText>(typingOn(view)).controller.text;

/// How far from the screen's left the agent's screen stands.
double screenLeft(WidgetTester tester) =>
    tester.getTopLeft(find.byType(EmergencyScreen)).dx;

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
    await tester.tap(find.text('Open its terminal'));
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
    await tester.tap(find.text('Open its terminal'));
    await settle(tester);

    tester.view.physicalSize = phoneDrawing;
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(motionLimit);

    expect(find.byType(EmergencyScreen), findsNothing);
    expect(onChat(find.text('Open its terminal')), findsOneWidget);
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
    await tester.tap(find.text('Open its terminal'));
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
    expect(onChat(find.text('Open its terminal')), findsOneWidget);
    expect(find.byType(Home), findsNothing);
    expect(find.byType(Home, skipOffstage: false), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Given Retry fix\'s agent\'s screen open in a window as narrow as a phone, status written in its box, '
    'when the window widens to a desktop\'s width and you click the screen\'s sliver, '
    'then the box slid up still holds status, with nothing thrown.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        onPhone: false,
      );
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open its terminal'));
      await settle(tester);
      await tester.enterText(typingOn(EmergencyScreen), 'status');

      tester.view.physicalSize = desktopWindow;
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.tap(find.byType(BoxSliver));
      await settle(tester);

      expect(typedOn(tester, ScreenView), 'status');
      expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given Retry fix\'s agent\'s screen open in a window as narrow as a phone, status written in its box, '
    'when the window widens to a desktop\'s width and narrows back, '
    'then the screen shows in place over its chat, its box still holding status, with nothing thrown.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        onPhone: false,
      );
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open its terminal'));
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
      expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
      expect(find.byType(ChatScreen), findsNothing);
      expect(find.byType(ChatScreen, skipOffstage: false), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given Retry fix\'s agent\'s screen open in a window as narrow as a phone, status written in its box, '
    'when the window widens to a desktop\'s width, narrows back and Back is pressed, '
    'then its chat shows without status being pressed, with nothing thrown.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        onPhone: false,
      );
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open its terminal'));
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
      expect(onChat(find.text('Open its terminal')), findsOneWidget);
      expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given a new chat in a desktop window, with a draft and the agents on its card open, '
    'when the window narrows to a phone\'s width, '
    'then the new chat shows in place with its draft and no sheet, with nothing thrown.',
    (tester) async {
      setWindowSize(tester, desktopWindow);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      await chooseNewChat(tester);
      await settle(tester);
      await tester.enterText(typingOn(Composer), 'Keep this draft.');
      await openAgents(tester);
      await settle(tester);

      tester.view.physicalSize = phoneDrawing;
      await tester.pump();
      final left = chatLeft(tester);
      await settle(tester);

      expect(left, 0);
      expect(typedOn(tester, ChatScreen), 'Keep this draft.');
      expect(agentMenu, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given a new chat in a desktop window, with a draft and the agents on its card open, '
    'when the window narrows to a phone\'s width and widens back, '
    'then the chat area shows the new chat with its draft and no menu, with nothing thrown.',
    (tester) async {
      setWindowSize(tester, desktopWindow);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
      );
      await chooseNewChat(tester);
      await settle(tester);
      await tester.enterText(typingOn(Composer), 'Keep this draft.');
      await openAgents(tester);
      await settle(tester);

      tester.view.physicalSize = phoneDrawing;
      await tester.pump();
      await settle(tester);
      tester.view.physicalSize = desktopWindow;
      await tester.pump();
      await settle(tester);

      expect(find.byType(Shell), findsOneWidget);
      expect(typedOn(tester, Composer), 'Keep this draft.');
      expect(agentMenu, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given a new chat in a window as narrow as a phone, with its project sheet open, '
    'when the window widens to a desktop\'s width, '
    'then the chat area shows the new chat with no menu, with nothing thrown.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        onPhone: false,
      );
      await chooseNewChat(tester);
      await settle(tester);
      await tester.tap(find.widgetWithText(HeaderChip, 'pebble_sync'));
      await settle(tester);

      tester.view.physicalSize = desktopWindow;
      await tester.pump();
      await settle(tester);

      expect(find.byType(Shell), findsOneWidget);
      expect(find.widgetWithText(HeaderChip, 'pebble_sync'), findsOneWidget);
      expect(floatingMenus, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Given a new chat in a window as narrow as a phone, with its project sheet open, '
    'when the window widens to a desktop\'s width, narrows back and Back is pressed, '
    'then Home shows without the new chat, with nothing thrown.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        onPhone: false,
      );
      await chooseNewChat(tester);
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
    'Given Retry fix\'s agent\'s screen open in a desktop window, its terminal showing the screen, '
    'when the window narrows to a phone\'s width, '
    'then the phone\'s screen shows its terminal from its first frame.',
    (tester) async {
      setWindowSize(tester, desktopWindow);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open its terminal'));
      await settle(tester);

      tester.view.physicalSize = phoneDrawing;
      await tester.pump();

      expect(
        terminalText(tester, find.byType(EmergencyScreen)),
        FailedState.screen,
      );
    },
  );

  testWidgets(
    'Given Retry fix\'s agent\'s screen open in a window as narrow as a phone, its terminal showing the screen, '
    'when the window widens to a desktop\'s width, '
    'then the screen view shows its terminal from its first frame.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        onPhone: false,
      );
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open its terminal'));
      await settle(tester);

      tester.view.physicalSize = desktopWindow;
      await tester.pump();

      expect(terminalText(tester, find.byType(ScreenView)), FailedState.screen);
    },
  );

  testWidgets(
    'Given Retry fix\'s agent\'s screen open in a desktop window, its agent having printed a line on its terminal since, '
    'when the window narrows to a phone\'s width, '
    'then the phone\'s screen shows the line from its first frame, the terminal watched once.',
    (tester) async {
      setWindowSize(tester, desktopWindow);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open its terminal'));
      await settle(tester);
      backend.printOnTerminal(
        ChatState.retryFix.id,
        '\r\nThe push went through.',
      );
      await tester.pump();
      await tester.pump();

      tester.view.physicalSize = phoneDrawing;
      await tester.pump();

      expect(
        (
          shows: terminalText(tester, find.byType(EmergencyScreen)),
          watches: backend.terminalWatches,
        ),
        (shows: '${FailedState.screen}\nThe push went through.', watches: 1),
      );
    },
  );

  testWidgets(
    'Given Retry fix\'s agent\'s screen open in a window as narrow as a phone, its agent having printed a line on its terminal since, '
    'when the window widens to a desktop\'s width, '
    'then the screen view shows the line from its first frame, the terminal watched once.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        onPhone: false,
      );
      await tester.tap(rowOf('Retry fix · pebble_sync'));
      await settle(tester);
      await tester.tap(find.text('Open its terminal'));
      await settle(tester);
      backend.printOnTerminal(
        ChatState.retryFix.id,
        '\r\nThe push went through.',
      );
      await tester.pump();
      await tester.pump();

      tester.view.physicalSize = desktopWindow;
      await tester.pump();

      expect(
        (
          shows: terminalText(tester, find.byType(ScreenView)),
          watches: backend.terminalWatches,
        ),
        (shows: '${FailedState.screen}\nThe push went through.', watches: 1),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
