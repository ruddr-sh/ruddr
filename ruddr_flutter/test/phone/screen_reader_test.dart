import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentState;
import 'package:ruddr_flutter/src/phone/push.dart';

import '../shell/page_margin_test.dart' show twoNotesBackend, webWith;
import '../shell/projects_rail_test.dart' show viewLink;
import '../support/app.dart';
import '../support/calls.dart';
import '../support/edge_swipe.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/phone.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'agent_sheet_test.dart' show openSheet;
import 'frame_change_test.dart' show desktopWindow;
import 'home_test.dart' show rowOf;
import 'page_screen_test.dart' show n1OnPhone, n4OnPhone, pageBack;
import 'projects_test.dart' show tapAndSettle;

void main() {
  readsSemantics();

  testWidgets('Given Home lists Search, '
      'when you open Search and tap its Back arrow, '
      'then the screen reader follows Home, Search and Home again.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));

    final home = screenReaderLabels();
    await tapAndSettle(tester, rowOf('Search · Larch'));
    final chat = screenReaderLabels();
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pump();
    await tester.pump(midMotion);
    final leaving = screenReaderLabels();
    await settle(tester);
    final returned = screenReaderLabels();

    expect(home, readsScreen('Chats', hiding: ['Back']));
    expect(chat, readsScreen('Search', hiding: ['Chats']));
    expect(leaving, readsScreen('Chats', hiding: ['Back']));
    expect(returned, readsScreen('Chats', hiding: ['Back']));
  });

  testWidgets('Given Search kept after going back to Home, '
      'when you reopen Search from its row, '
      'then the screen reader reads Search again.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));
    await tapAndSettle(tester, rowOf('Search · Larch'));
    await tester.binding.handlePopRoute();
    await settle(tester);

    await tapAndSettle(tester, rowOf('Search · Larch'));

    expect(screenReaderLabels(), readsScreen('Search', hiding: ['Chats']));
  });

  testWidgets('Given Search open from Home on an iPhone, '
      'when you swipe it back from the edge, '
      'then the screen reader reads Home again.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));
    await showChat(tester, ChatState.search.id);

    final finger = await holdFromEdge(tester, from: 6, across: .7);
    await finger.up();
    await settle(tester);

    expect(screenReaderLabels(), readsScreen('Chats', hiding: ['Back']));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Given Search open from Home on Android, '
      'when you press Android Back, '
      'then the screen reader reads Home again.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));
    await showChat(tester, ChatState.search.id);

    await tester.binding.handlePopRoute();
    await settle(tester);

    expect(screenReaderLabels(), readsScreen('Chats', hiding: ['Back']));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('Given Home with Search kept after Back, '
      'when you switch Home to Projects, '
      'then the screen reader reads the project views.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));
    await showChat(tester, ChatState.search.id);
    await tester.binding.handlePopRoute();
    await settle(tester);

    await tapAndSettle(tester, viewLink('Projects'));

    expect(screenReaderLabels(), readsScreen('Overview', hiding: ['Back']));
  });

  testWidgets(
    "Given Retry fix open on the phone and Search's reviewer stopped while Search is paused, "
    "when you tap the reviewer's stop notification and go back twice, "
    'then the screen reader follows the reviewer, Search and Home.',
    (tester) async {
      final search = TeamState.search.copyWith(
        state: AgentState.idle,
        agentId: null,
        pausedAt: DateTime(2026, 11, 6, 14, 28),
      );
      final reviewer = ForwardState.stopped.copyWith(
        stopForward: 'Its coordinator is paused',
      );
      final push = FakePush(first: 'fcm-1');
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            for (final chat in TeamState.atRest)
              if (chat.id == search.id)
                search
              else if (chat.id == reviewer.id)
                reviewer
              else
                chat,
          ],
        ),
        overrides: [pushProvider.overrideWithValue(push)],
      );
      await showChat(tester, ChatState.retryFix.id);

      push.tap(CallItem(CallType.stopped, reviewer.id));
      await letPageSettle(tester);
      final member = screenReaderLabels();
      await tester.binding.handlePopRoute();
      await letPageSettle(tester);
      final coordinator = screenReaderLabels();
      await tester.binding.handlePopRoute();
      await letPageSettle(tester);
      final home = screenReaderLabels();

      expect(member, readsScreen('reviewer', hiding: ['Retry fix', 'Chats']));
      expect(coordinator, readsScreen('Search', hiding: ['reviewer', 'Chats']));
      expect(home, readsScreen('Chats', hiding: ['Back']));
    },
  );

  testWidgets('Given Design pages open with the decisions page in its chat, '
      'when you open the page from its card and go back, '
      'then the screen reader follows the page and returns to the chat.', (
    tester,
  ) async {
    await startPhoneWithPage(
      tester,
      twoNotesBackend(),
      webWith(n4: n4OnPhone, n1: n1OnPhone),
    );
    await showChat(tester, PagesPage.chat.id);

    await tester.tap(find.text('Open page'));
    await letPageSettle(tester);
    final page = screenReaderLabels();
    await tester.tap(pageBack);
    await letPageSettle(tester);
    final chat = screenReaderLabels();

    expect(page, readsScreen('The page', hiding: ['Open page']));
    expect(chat, readsScreen('Open page', hiding: ['The page']));
  });

  testWidgets("Given Search with its agent's sheet open, "
      'when you close the sheet with Back, '
      'then the screen reader returns to the chat.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));
    await showChat(tester, ChatState.search.id);
    await openSheet(tester);
    final sheet = screenReaderLabels();

    await tester.binding.handlePopRoute();
    await settle(tester);
    final chat = screenReaderLabels();

    expect(sheet, readsScreen('Agent', hiding: ['Back']));
    expect(chat, readsScreen('Back', hiding: ['Agent']));
  });

  testWidgets("Given Search open in the phone's layout, "
      "when the window widens to a desktop's width, "
      'then the screen reader reads the chat in the desktop layout.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: [ChatState.search]),
      frame: FakeFrame(),
    );
    await showChat(tester, ChatState.search.id);

    tester.view.physicalSize = desktopWindow;
    await settle(tester);

    expect(screenReaderLabels(), readsScreen('Search', hiding: ['Back']));
  });
}
