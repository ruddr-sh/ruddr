import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/keys.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneStack;
import '../support/threads.dart' show restOn;
import 'new_page_test.dart' show drift, livePagesOf, testing;
import 'quick_note_test.dart' show noteDialog;
import 'staged_test.dart' show efforts, openSearch, searchStaging, serverStages;
import 'window_keys_test.dart'
    show
        clickComposer,
        narrowTo500,
        openDesignPages,
        openDrift,
        panelShows,
        withAllDoors;

// The app's keys on a Mac (A123): each that takes Ctrl on Windows takes ⌘,
// in the window, the composer and the note dialog alike, and its tips name
// ⌘. Ctrl there is the system's own, and does none of them.

/// A Mac, where ⌘ is the primary key.
final mac = TargetPlatformVariant.only(TargetPlatform.macOS);

/// Presses [key] with Alt held, waits out what it moves, and says whether
/// Ruddr took it: a key it leaves goes on to the system, which moves a box's
/// cursor by it.
Future<bool> pressWithAlt(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
  final taken = await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
  await letPageSettle(tester);
  return taken;
}

void main() {
  group(
    'Given Design pages open on a Mac\'s desktop, with its page, decisions and threads,',
    () {
      testWidgets('when ⌘N is pressed in its composer, '
          'then a new chat opens.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await clickComposer(tester);

        await pressKey(tester, LogicalKeyboardKey.keyN, command: true);
        await letPageSettle(tester);

        expect(inChatArea('New chat'), findsOneWidget);
      }, variant: mac);

      testWidgets('when Ctrl+N is pressed in its composer, '
          'then no new chat opens.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await clickComposer(tester);

        await pressKey(tester, LogicalKeyboardKey.keyN, ctrl: true);
        await letPageSettle(tester);

        expect(inChatArea('New chat'), findsNothing);
      }, variant: mac);

      testWidgets('when ⌘2 is pressed in its composer, '
          'then the panel opens on its decisions.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await clickComposer(tester);

        await pressKey(tester, LogicalKeyboardKey.digit2, command: true);
        await letPageSettle(tester);

        expect(panelShows(tester), (open: true, shows: PanelKind.decisions));
      }, variant: mac);

      testWidgets('when ⇧⌘N is pressed in its composer, '
          'then the note dialog opens.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await clickComposer(tester);

        await pressKey(
          tester,
          LogicalKeyboardKey.keyN,
          command: true,
          shift: true,
        );
        await letPageSettle(tester);

        expect(noteDialog, findsOneWidget);
      }, variant: mac);

      testWidgets("when the pointer rests on the rail's +, "
          'then its tip says New chat, naming ⌘N.', (tester) async {
        await openDesignPages(tester, withAllDoors());

        await restOn(tester, plusButton);

        expect(tipSays(plusButton, 'New chat', keys: '⌘N'), findsOneWidget);
      }, variant: mac);
    },
  );

  testWidgets(
    "Given Design pages open in a Mac's window narrowed to 500 points, its composer with the cursor, "
    'when ⌥← is pressed, '
    'then the key is left to the box, for the system to go back a word, and Design pages stays (A660).',
    (tester) async {
      await openDesignPages(tester, withAllDoors());
      await narrowTo500(tester);
      await clickComposer(tester);

      final taken = await pressWithAlt(tester, LogicalKeyboardKey.arrowLeft);

      expect(taken, isFalse);
      expect(phoneStack(tester), ['Home', 'ChatScreen']);
    },
    variant: mac,
  );

  group(
    "Given drift's page live beside Design pages on a Mac's desktop, gone on to Flutter's testing docs,",
    () {
      Future<void> openTesting(WidgetTester tester) async {
        final web = await openDrift(tester);
        web.shownSite.go(testing);
        await letPageSettle(tester);
      }

      testWidgets(
        'when ⌥← is pressed in the composer, '
        'then the key is left to the box, for the system to go back a word, and the page stays (A660).',
        (tester) async {
          await openTesting(tester);
          await clickComposer(tester);

          final taken = await pressWithAlt(
            tester,
            LogicalKeyboardKey.arrowLeft,
          );

          expect(taken, isFalse);
          expect(livePagesOf(tester), [testing]);
        },
        variant: mac,
      );

      testWidgets(
        'when ⌥← is pressed, no box with the cursor, and then ⌥→ in the composer, '
        "then the page went back to drift's, and the second key is left to the box, for the system to go on a word (A660).",
        (tester) async {
          await openTesting(tester);

          await pressWithAlt(tester, LogicalKeyboardKey.arrowLeft);
          final back = [...livePagesOf(tester)];
          await clickComposer(tester);
          final taken = await pressWithAlt(
            tester,
            LogicalKeyboardKey.arrowRight,
          );

          expect(taken, isFalse);
          expect(
            [back, livePagesOf(tester)],
            [
              [drift],
              [drift],
            ],
          );
        },
        variant: mac,
      );
    },
  );

  testWidgets(
    "Given Search open on a Mac's desktop, its box holding On the picker's card, keep the efforts on one row., "
    'when you press ⌘S, '
    "then its words go onto Search's staged list.",
    (tester) async {
      final backend = searchStaging();
      await openSearch(tester, backend, words: efforts);

      await pressKey(tester, LogicalKeyboardKey.keyS, command: true);
      await deliver(tester);

      expect(serverStages(backend), [efforts]);
    },
    variant: mac,
  );

  testWidgets('Given Design pages open on a Mac while its agent works, '
      'when you write a message and press ⌘Enter, '
      'then it goes to the agent and its stop key stays unpressed.', (
    tester,
  ) async {
    final backend = FakeBackend(chats: ChatState.chats);
    await pumpApp(tester, backend: backend, frame: FakeFrame());
    await showChat(tester, ChatState.designPages.id);

    await writeInComposer(tester, 'And the same in dark theme.');
    await pressKey(tester, LogicalKeyboardKey.enter, command: true);
    await tester.pump();

    expect(backend.sent, [
      (ChatState.designPages.id, 'And the same in dark theme.'),
    ]);
    expect(backend.interrupted, isEmpty);
  }, variant: mac);
}
