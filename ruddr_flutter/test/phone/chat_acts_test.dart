import 'dart:io' show SocketException;

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/ask_once.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/standing_sheets.dart' show toastWords;
import '../shell/agent_card_test.dart' as card;
import '../shell/chat_acts_test.dart' show rowOfChat;
import '../shell/subscription_pick_test.dart' as subscriptions;
import '../support/agents_page_fixtures.dart';
import '../support/limits_fixtures.dart';
import '../support/picker_fixtures.dart';
import 'agent_sheet_test.dart' show openSheet;
import 'chat_name_test.dart' show appBarName, nameField;

// What you do to a chat on the phone shows as you do it, as on the desktop
// (A426): its name, a pause, Start fresh, an Allow? answered, a pick, a
// pin, Archive and Delete, in the frame of the press, the server held a
// while.

/// Starts the phone 360 wide on [backend], its clock at [now], and opens
/// the chat whose Home row reads [row].
Future<void> openNarrow(
  WidgetTester tester,
  FakeBackend backend, {
  required String row,
  DateTime? now,
}) async {
  setWindowSize(tester, narrowPhone);
  await pumpApp(
    tester,
    backend: backend,
    clock: now == null ? null : Clock.fixed(now),
  );
  await tester.tap(find.text(row));
  await settle(tester);
}

/// Opens the open chat's ⋮ and chooses [item], then draws the frame after.
Future<void> chooseInMenu(WidgetTester tester, String item) async {
  await tester.tap(headerMenu);
  await settle(tester);
  await tester.tap(menuItem(item));
  await tester.pump();
}

/// What reads [text] in the open chat's thread.
Finder inThreadOf(String text) => find.descendant(
  of: find.descendant(
    of: find.byType(ChatScreen),
    matching: find.byType(ThreadView),
  ),
  matching: find.text(text),
);

void main() {
  readsSemantics();

  testWidgets(
    'Given Search open on the phone 360 wide, the server holding what you do to a chat, '
    'when its name in the app bar is tapped and Search empty state kept, '
    'then in the frame you keep it the app bar reads Search empty state.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      holdChatActs(backend);
      await openNarrow(tester, backend, row: 'Search · Larch');
      await tester.tap(appBarName('Search'));
      await tester.pump();
      await tester.enterText(nameField, 'Search empty state');

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(appBarName('Search empty state'), findsOneWidget);
    },
  );

  testWidgets(
    'Given Search open on the phone 360 wide at rest with its team, the server holding what you do to a chat, '
    'when Pause… is chosen in its ⋮, '
    'then in the frame you choose it its ⋮ offers Pausing in its place.',
    (tester) async {
      final backend = FakeBackend(chats: PauseOneState.atRest);
      holdChatActs(backend);
      await openNarrow(tester, backend, row: 'Search · Larch');

      await chooseInMenu(tester, 'Pause…');
      await settle(tester);
      await tester.tap(headerMenu);
      await settle(tester);

      expect(
        (
          pausing: menuItem('Pausing').evaluate().length,
          pause: menuItem('Pause…').evaluate().length,
        ),
        (pausing: 1, pause: 0),
      );
    },
  );

  testWidgets(
    'Given Search open on the phone 360 wide, the server holding what you do to a chat, '
    'when Start fresh is chosen in its ⋮ and its menu has closed, '
    'then its thread ends in Starting fresh….',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      holdChatActs(backend);
      await openNarrow(tester, backend, row: 'Search · Larch');

      await chooseInMenu(tester, 'Start fresh');
      await settle(tester);

      expect(inThreadOf('Starting fresh…'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Retry fix's Allow? open on the phone 360 wide, the server holding what you do to a chat, "
    'when Allow is tapped and its card has moved, '
    'then its card is gone while the server holds the answer.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.asking),
        threads: {ChatState.retryFix.id: FailedState.thread},
      );
      holdChatActs(backend);
      await openNarrow(
        tester,
        backend,
        row: 'Retry fix · pebble_sync',
        now: FailedState.askedAt,
      );

      await tester.tap(inThreadOf('Allow'));
      await settle(tester);

      expect(inThreadOf('Deny'), findsNothing);
    },
  );

  testWidgets(
    'Given Design pages open at work on Opus · max on the phone 360 wide, its sheet open, the server holding what you do to a chat, '
    'when high is tapped in its sheet, '
    'then in the frame you tap it its sheet marks high.',
    (tester) async {
      final backend = PickerPage.backend(PickerPage.working);
      holdChatActs(backend);
      await openNarrow(
        tester,
        backend,
        row: 'Design pages · kestrel',
        now: PickerPage.now,
      );
      await openSheet(tester);

      await tester.tap(card.tabOf('high'));
      await tester.pump();

      expect(card.rowsOf(tester).last.chosen, 'high');
    },
  );

  testWidgets(
    'Given Design pages on Second, Main and Second with room, on the phone 360 wide, its sheet open, the server holding what you do to a chat, '
    'when its pin is tapped in its sheet, '
    'then in the frame you tap it its pin is on.',
    (tester) async {
      final backend = LimitsPin.backend(
        LimitsPin.designPagesOn('Second'),
        subscriptions: [LimitsPin.main, LimitsPin.second],
      );
      holdChatActs(backend);
      await openNarrow(
        tester,
        backend,
        row: 'Design pages · kestrel',
        now: LimitsPin.now,
      );
      await openSheet(tester);

      await tester.tap(subscriptions.pinButton);
      await tester.pump();

      expect(subscriptions.pinOn(tester), isTrue);
    },
  );

  group(
    "Given design page 17's chats on the phone 360 wide, Triage open, the server holding what you do to a chat,",
    () {
      late FakeBackend backend;

      setUp(() => backend = AgentsPage.backend());

      Future<void> open(WidgetTester tester) => showAgentsPage(
        tester,
        backend,
        chat: AgentsPage.triage.id,
        window: narrowPhone,
      );

      testWidgets('when Archive is chosen in its ⋮ and its motion ends, '
          "then Home's list has no Triage while the server holds it.", (
        tester,
      ) async {
        holdChatActs(backend);
        await open(tester);

        await chooseInMenu(tester, 'Archive');
        await settle(tester);

        expect(rowOfChat(AgentsPage.triage.id), findsNothing);
      });

      testWidgets(
        'when Delete… is chosen in its ⋮, Delete in its question, and its motion ends, '
        "then Home's list has no Triage while the server holds it.",
        (tester) async {
          holdChatActs(backend);
          await open(tester);

          await chooseInMenu(tester, 'Delete…');
          await settle(tester);
          await tester.tap(inQuestion(find.text('Delete')));
          await settle(tester);

          expect(rowOfChat(AgentsPage.triage.id), findsNothing);
        },
      );

      testWidgets(
        'when Delete… is chosen in its ⋮, Delete in its question, and the connection drops as the server answers, '
        "then the question goes for good, and Home's list has no Triage while its delete is on its way, with no toast (A426).",
        (tester) async {
          const dropped = SocketException('Connection reset by peer');
          backend.chatMenuRefusal = dropped;
          await open(tester);
          await chooseInMenu(tester, 'Delete…');
          await settle(tester);

          await tester.tap(inQuestion(find.text('Delete')));
          await settle(tester);

          expect(tester.takeException(), same(dropped));
          expect(
            {
              'asks': question.evaluate().length,
              'rows': rowOfChat(AgentsPage.triage.id).evaluate().length,
              'toast': toastWords(tester),
            },
            {'asks': 0, 'rows': 0, 'toast': <String>[]},
          );
        },
      );
    },
  );
}
