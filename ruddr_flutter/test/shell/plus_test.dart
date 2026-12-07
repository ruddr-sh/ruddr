import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/rail.dart' show RailPlus;
import 'package:ruddr_flutter/src/widgets/fold.dart' show Fold;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;

import '../support/app.dart';
import '../support/bring_in.dart' show bringInShown, letBringInCome;
import '../support/chat_menu.dart' show showAgentsPage;
import '../support/fixtures.dart';
import '../support/keys.dart' show pressKey, tipSays;
import '../support/motion.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/templates.dart' show chipSaying;
import '../support/threads.dart' show restOn;
import 'projects_rail_test.dart' show viewLink;

// One + per page (navigation.md, *One + per page*; design page 63; A233):
// in Chats, + makes a new chat at a click, in the open chat's project, with
// no menu, Bring in its own button beside it; in Projects, + is New
// project, Bring in folding away beside it as the view changes; and Ctrl+N
// opens a new chat on any page.

/// Starts the desktop on [chats] and opens [open].
Future<void> showChats(
  WidgetTester tester,
  List<Chat> chats, {
  required ChatId open,
}) => showAgentsPage(tester, FakeBackend(chats: chats), chat: open);

void main() {
  group(
    'Given Design pages in herdr, its latest at 14:20, open on the desktop, '
    'and Retry fix in pebble_sync, its latest at 14:30, the latest chat,',
    () {
      testWidgets(
        "when Chats' + is clicked, "
        "then a new chat opens in herdr, the open chat's project, with no menu.",
        (tester) async {
          await showChats(tester, [
            ChatState.retryFix.copyWith(
              latestAt: DateTime(2026, 11, 6, 14, 30),
            ),
            ChatState.designPages.copyWith(
              latestAt: DateTime(2026, 11, 6, 14, 20),
            ),
          ], open: ChatState.designPages.id);

          await tester.tap(plusButton);
          await settle(tester);

          expect(
            (
              herdr: chipSaying('herdr').evaluate().length,
              pebbleSync: chipSaying('pebble_sync').evaluate().length,
              menus: find.byType(MenuPanel).evaluate().length,
            ),
            (herdr: 1, pebbleSync: 0, menus: 0),
          );
        },
      );

      testWidgets('when Ctrl+N is pressed, '
          "then a new chat opens in herdr, the open chat's project.", (
        tester,
      ) async {
        await showChats(tester, [
          ChatState.retryFix.copyWith(latestAt: DateTime(2026, 11, 6, 14, 30)),
          ChatState.designPages.copyWith(
            latestAt: DateTime(2026, 11, 6, 14, 20),
          ),
        ], open: ChatState.designPages.id);

        await pressKey(tester, LogicalKeyboardKey.keyN, ctrl: true);
        await settle(tester);

        expect(
          (
            herdr: chipSaying('herdr').evaluate().length,
            pebbleSync: chipSaying('pebble_sync').evaluate().length,
          ),
          (herdr: 1, pebbleSync: 0),
        );
      });
    },
  );

  group('Given Design pages in herdr open on the desktop,', () {
    testWidgets("when Bring in beside Chats' + is clicked, "
        'then Bring in shows.', (tester) async {
      await showChats(tester, [
        ChatState.designPages,
      ], open: ChatState.designPages.id);

      await tester.tap(railBringIn);
      await letBringInCome(tester);

      expect(bringInShown, findsOneWidget);
    });

    testWidgets('when Projects opens and the pointer rests on its +, '
        'then its tip says New project, naming no key.', (tester) async {
      await showChats(tester, [
        ChatState.designPages,
      ], open: ChatState.designPages.id);
      await tester.tap(viewLink('Projects'));
      await settle(tester);

      await restOn(tester, plusButton);

      expect(tipSays(plusButton, 'New project'), findsOneWidget);
    });

    testWidgets('when Projects is clicked and half a short motion passes, '
        'then Bring in is folding away beside +, part of its width left.', (
      tester,
    ) async {
      await showChats(tester, [
        ChatState.designPages,
      ], open: ChatState.designPages.id);
      final whole = tester.getSize(railBringIn).width;

      await tester.tap(viewLink('Projects'));
      await tester.pump();
      await tester.pump(midMotion);

      final left = uncutOf(
        tester,
        railBringIn,
      ).intersect(tester.getRect(railBringIn)).width;
      expect(left > 0 && left < whole, isTrue);
    });

    testWidgets("when Projects is clicked and motion.md's limit passes, "
        'then Bring in is gone.', (tester) async {
      await showChats(tester, [
        ChatState.designPages,
      ], open: ChatState.designPages.id);

      await tester.tap(viewLink('Projects'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(railBringIn, findsNothing);
    });

    testWidgets("when Projects is clicked and motion.md's limit passes, "
        'then + stands where it stood.', (tester) async {
      await showChats(tester, [
        ChatState.designPages,
      ], open: ChatState.designPages.id);
      final stood = tester.getRect(plusButton);

      await tester.tap(viewLink('Projects'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(tester.getRect(plusButton), stood);
    });
  });

  testWidgets(
    'Given reduced motion, and Design pages in herdr open on the desktop, its agent at rest, '
    'when Projects is clicked and one frame passes, '
    'then Bring in has folded away to no width, and + stands where it stood.',
    (tester) async {
      setReducedMotion(tester);
      await showChats(tester, [
        ChatState.designPages.copyWith(state: AgentState.idle, running: false),
      ], open: ChatState.designPages.id);
      final stood = tester.getRect(plusButton);

      await tester.tap(viewLink('Projects'));
      await tester.pump();

      expect(
        (
          bringIn: railBringIn.evaluate().length,
          fold: tester
              .getSize(
                find.descendant(
                  of: find.byType(RailPlus),
                  matching: find.byType(Fold),
                ),
              )
              .width,
          plus: tester.getRect(plusButton),
        ),
        (bringIn: 0, fold: 0.0, plus: stood),
      );
    },
  );
}
