import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/rail.dart' show PlusMenu;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/keys.dart';
import '../support/pages.dart';
import '../support/threads.dart' show iconNamed, restOn;
import 'quick_note_test.dart' show noteDialog;
import 'staged_test.dart' show efforts, openSearch, searchStaging, serverStages;
import 'window_keys_test.dart'
    show clickComposer, openDesignPages, panelShows, withAllDoors;

// The app's keys on a Mac (A123): each that takes Ctrl on Windows takes ⌘,
// in the window, the composer and the note dialog alike, and its tips name
// ⌘. Ctrl there is the system's own, and does none of them.

/// A Mac, where ⌘ is the primary key.
final mac = TargetPlatformVariant.only(TargetPlatform.macOS);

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
          'then its tip says New, naming ⌘N.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        final plus = find.descendant(
          of: find.byType(PlusMenu),
          matching: iconNamed('New'),
        );

        await restOn(tester, plus);

        expect(tipSays(plus, 'New', keys: '⌘N'), findsOneWidget);
      }, variant: mac);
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
