import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/pc_presence.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart'
    show FakePageWeb, letPageSettle, openPageExpanded, startWithPage;
import '../support/phone.dart';
import '../support/system.dart' show moveAppTo;

/// Observações's screen, a check for you, called behind the window.
final screenCheck = shownAs(CallsPage.screenCheck, CallShow.notification);

/// Retry fix's push, an Allow? for you, called behind the window.
final retryPush = shownAs(CallsPage.retryPush, CallShow.notification);

/// Starts the app on [backend] in [frame], a desktop window behind another
/// app, with Windows' [notifications], and opens Search's chat.
Future<void> readSearchBehind(
  WidgetTester tester,
  FakeBackend backend, {
  required FakeFrame frame,
  required FakeNotifications notifications,
}) =>
    startOnSearch(tester, backend, frame: frame, notifications: notifications);

/// Makes [call] to the app, and lets it reach Windows.
Future<void> callIn(WidgetTester tester, FakeBackend backend, Call call) =>
    deliverCall(tester, backend, call);

/// Brings [frame]'s window to the front on [chat].
Future<void> comeToFrontOn(
  WidgetTester tester,
  FakeFrame frame,
  ChatId chat,
) async {
  frame.focused.value = true;
  await showChat(tester, chat);
}

/// [chats] with [chat]'s last seen at [at], as the server tells it once you
/// saw it on any device.
List<Chat> seenAt(List<Chat> chats, ChatId chat, DateTime at) => [
  for (final each in chats) each.id == chat ? each.copyWith(seenAt: at) : each,
];

void main() {
  testWidgets("Given the desktop app behind another app, on Search's chat, "
      "when Observações's check calls in a notification, "
      'then Windows shows it.', (tester) async {
    final backend = callsBackend();
    final notifications = FakeNotifications();
    await readSearchBehind(
      tester,
      backend,
      frame: FakeFrame(focused: false),
      notifications: notifications,
    );

    await callIn(tester, backend, screenCheck);

    expect(notifications.shown, [screenCheck]);
  });

  testWidgets("Given the desktop app behind another app, on Search's chat, "
      "when Search's own decision calls in a notification, "
      'then Windows shows it, since nobody reads Search there.', (
    tester,
  ) async {
    final backend = callsBackend();
    final notifications = FakeNotifications();
    await readSearchBehind(
      tester,
      backend,
      frame: FakeFrame(focused: false),
      notifications: notifications,
    );

    await callIn(tester, backend, CallsPage.searchDecision);

    expect(notifications.shown, [CallsPage.searchDecision]);
  });

  testWidgets("Given Observações's check in a Windows notification, "
      'when you open it, '
      'then the window comes forward.', (tester) async {
    final backend = callsBackend();
    final frame = FakeFrame(focused: false);
    final notifications = FakeNotifications();
    await readSearchBehind(
      tester,
      backend,
      frame: frame,
      notifications: notifications,
    );
    await callIn(tester, backend, screenCheck);

    notifications.open(screenCheck);
    await tester.pump();

    expect(frame.calls, [FrameCall.bringForward]);
  });

  testWidgets("Given Observações's check in a Windows notification, "
      'when you open it, '
      "then Observações's chat opens with its check in the side panel.", (
    tester,
  ) async {
    final backend = callsBackend();
    final notifications = FakeNotifications();
    await readSearchBehind(
      tester,
      backend,
      frame: FakeFrame(focused: false),
      notifications: notifications,
    );
    await callIn(tester, backend, screenCheck);

    notifications.open(screenCheck);
    await tester.pump();
    await tester.pump(motionLimit);

    final container = containerOf(tester);
    expect(container.read(openChatIdProvider), ChatState.observacoes.id);
    expect(
      container.read(sidePanelProvider).decision,
      DecisionsPage.screenCheck.id,
    );
  });

  testWidgets(
    "Given Observações's check in a Windows notification, listed in Not blocking, "
    'when the check is settled elsewhere and leaves Not blocking, '
    'then its notification is taken down.',
    (tester) async {
      final backend = callsBackend();
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      await callIn(tester, backend, screenCheck);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);

      expect(notifications.removed, [screenCheck]);
    },
  );

  testWidgets(
    "Given Observações's check in a Windows notification, listed in Not blocking, with the window minimized, "
    'when the check is settled elsewhere and leaves Not blocking, '
    'then its notification is taken down.',
    (tester) async {
      final backend = callsBackend();
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      await callIn(tester, backend, screenCheck);
      addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
      await moveAppTo(tester, AppLifecycleState.hidden);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
      );
      await tester.idle();

      expect(notifications.removed, [screenCheck]);
    },
  );

  testWidgets(
    "Given Search's decision in a Windows notification, listed in Needs you, with the window minimized, "
    'when your note on the phone hands it back to its agent, '
    'then its notification is taken down.',
    (tester) async {
      final backend = callsBackend();
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      await callIn(tester, backend, CallsPage.searchDecision);
      addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
      await moveAppTo(tester, AppLifecycleState.hidden);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.search.copyWith(waitsOn: () => WaitsOn.agent),
      );
      await tester.idle();

      expect(notifications.removed, [CallsPage.searchDecision]);
    },
  );

  testWidgets(
    "Given a reply on Search's decision, unread, in a Windows notification, with the window minimized, "
    'when you read it on the phone, '
    'then its notification is taken down.',
    (tester) async {
      final backend = callsBackend(
        decisions: DecisionsPage.decisionsWith(
          DecisionsPage.search.copyWith(replyUnseen: true),
        ),
      );
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      await callIn(tester, backend, CallsPage.searchReply);
      addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
      await moveAppTo(tester, AppLifecycleState.hidden);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.search.copyWith(replyUnseen: false),
      );
      await tester.idle();

      expect(notifications.removed, [CallsPage.searchReply]);
    },
  );

  testWidgets(
    "Given Search's decision open in the side panel of a window behind another app, "
    'when a reply on it comes and calls in a notification, '
    'then its notification stays, as nobody read the reply there.',
    (tester) async {
      final backend = callsBackend();
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      openDecision(tester, DecisionsPage.search.id);
      await settle(tester);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.search.copyWith(replyUnseen: true),
      );
      await callIn(tester, backend, CallsPage.searchReply);
      await settle(tester);

      expect(notifications.shown, [CallsPage.searchReply]);
      expect(notifications.removed, isEmpty);
    },
  );

  testWidgets(
    "Given a reply on Search's decision in a Windows notification, the decision open in the side panel of the window behind another app, "
    'when the window comes to the front, '
    'then its notification is taken down, the reply read there.',
    (tester) async {
      final backend = callsBackend();
      final frame = FakeFrame(focused: false);
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: frame,
        notifications: notifications,
      );
      openDecision(tester, DecisionsPage.search.id);
      await settle(tester);
      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.search.copyWith(replyUnseen: true),
      );
      await callIn(tester, backend, CallsPage.searchReply);
      await settle(tester);

      frame.focused.value = true;
      await settle(tester);

      expect(notifications.removed, [CallsPage.searchReply]);
    },
  );

  testWidgets(
    "Given Cadernos's finished turn in a Windows notification, its chat last seen before it, with the window minimized, "
    'when you see its chat on the phone, '
    'then its notification is taken down.',
    (tester) async {
      final turn = CallsPage.cadernosFinished;
      final backend = callsBackend();
      backend.chats = seenAt(
        backend.chats,
        turn.chat!,
        turn.at.subtract(const Duration(hours: 1)),
      );
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      await callIn(tester, backend, turn);
      addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
      await moveAppTo(tester, AppLifecycleState.hidden);

      backend.chats = seenAt(
        backend.chats,
        turn.chat!,
        turn.at.add(const Duration(minutes: 1)),
      );
      await tester.idle();

      expect(notifications.removed, [turn]);
    },
  );

  testWidgets(
    "Given Cadernos's finished turn in a Windows notification, its chat last seen before it, "
    'when you see Retry fix on the phone, '
    'then its notification stays.',
    (tester) async {
      final turn = CallsPage.cadernosFinished;
      final backend = callsBackend();
      backend.chats = seenAt(
        backend.chats,
        turn.chat!,
        turn.at.subtract(const Duration(hours: 1)),
      );
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      await callIn(tester, backend, turn);

      backend.chats = seenAt(
        backend.chats,
        ChatState.retryFix.id,
        turn.at.add(const Duration(minutes: 1)),
      );
      await deliver(tester);

      expect(notifications.removed, isEmpty);
    },
  );

  testWidgets(
    "Given Observações's check in a Windows notification, listed in Not blocking, "
    'when Search, another decision, is settled elsewhere, '
    "then Observações's notification stays.",
    (tester) async {
      final backend = callsBackend();
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      await callIn(tester, backend, screenCheck);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.search.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);

      expect(notifications.removed, isEmpty);
    },
  );

  testWidgets(
    "Given Retry fix's Allow? in a Windows notification, listed in Needs you, "
    'when it is answered elsewhere and leaves Needs you, '
    'then its notification is taken down.',
    (tester) async {
      final backend = callsBackend();
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      await callIn(tester, backend, retryPush);

      backend.chats = [
        for (final chat in backend.chats)
          chat.id == ChatState.retryFix.id
              ? chat.copyWith(approvals: const [])
              : chat,
      ];
      await deliver(tester);

      expect(notifications.removed, [retryPush]);
    },
  );

  testWidgets(
    "Given two replies on Search's decision, unread, in Windows notifications, listed in Needs you, "
    'when the decision is settled elsewhere and leaves Needs you, '
    'then both notifications are taken down.',
    (tester) async {
      final backend = callsBackend(
        decisions: DecisionsPage.decisionsWith(
          DecisionsPage.search.copyWith(replyUnseen: true),
        ),
      );
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      await callIn(tester, backend, CallsPage.searchReply);
      await callIn(tester, backend, CallsPage.searchSecondReply);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.search.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);

      expect(
        notifications.removed,
        unorderedEquals([CallsPage.searchReply, CallsPage.searchSecondReply]),
      );
    },
  );

  testWidgets(
    "Given Observações's check expanded over the window, behind another app, and Retry fix's Allow? in a Windows notification, "
    'when you open the notification, '
    "then Retry fix's chat shows, with no panel over it.",
    (tester) async {
      final backend = callsBackend();
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      openDecision(tester, DecisionsPage.screenCheck.id, expanded: true);
      await tester.pump();
      await tester.pump(motionLimit);
      await callIn(tester, backend, retryPush);

      notifications.open(retryPush);
      await tester.pump();
      await settle(tester);

      expect(
        containerOf(tester).read(openChatIdProvider),
        ChatState.retryFix.id,
      );
      expect(find.byType(Composer).hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    "Given Observações's check docked in place of Search's chat, in a window snapped to half a screen behind another app, and Retry fix's Allow? in a Windows notification, "
    'when you open the notification, '
    "then Retry fix's chat shows, with no panel over it.",
    (tester) async {
      setWindowSize(tester, halfScreenWindow);
      final backend = callsBackend();
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      openDecision(tester, DecisionsPage.screenCheck.id);
      await tester.pump();
      await tester.pump(motionLimit);
      await callIn(tester, backend, retryPush);

      notifications.open(retryPush);
      await tester.pump();
      await settle(tester);

      expect(inChatArea('Retry fix').hitTestable(), findsOneWidget);
      expect(find.byType(SidePanelView), findsNothing);
    },
  );

  testWidgets(
    "Given Triage's agent stopped on an error, in a Windows notification, "
    'when it runs again and leaves Needs you, '
    'then its notification is taken down.',
    (tester) async {
      final stopped = ChatState.triage.copyWith(
        state: AgentState.stopped,
        stop: AgentStop.error,
      );
      final backend = callsBackend()
        ..chats = DecisionsPage.chats
            .map((chat) => chat.id == stopped.id ? stopped : chat)
            .toList();
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      final call = Call(
        id: 45,
        item: CallItem(CallType.stopped, stopped.id),
        at: CallsPage.at,
        showAs: CallShow.notification,
        chatName: stopped.name,
        avatarSeed: stopped.seed!,
        project: stopped.project,
      );
      await callIn(tester, backend, call);

      backend.chats = [
        for (final chat in backend.chats)
          chat.id == stopped.id
              ? chat.copyWith(state: AgentState.working)
              : chat,
      ];
      await deliver(tester);

      expect(notifications.removed, [call]);
    },
  );

  testWidgets("Given Observações's check in a Windows notification, "
      "when the window comes to the front on Observações's chat, "
      'then its notification is taken down.', (tester) async {
    final backend = callsBackend();
    final frame = FakeFrame(focused: false);
    final notifications = FakeNotifications();
    await readSearchBehind(
      tester,
      backend,
      frame: frame,
      notifications: notifications,
    );
    await callIn(tester, backend, screenCheck);

    await comeToFrontOn(tester, frame, ChatState.observacoes.id);

    expect(notifications.removed, [screenCheck]);
  });

  testWidgets("Given Observações's check in a Windows notification, "
      "when the window comes to the front on Search's chat, "
      "then Observações's notification stays.", (tester) async {
    final backend = callsBackend();
    final frame = FakeFrame(focused: false);
    final notifications = FakeNotifications();
    await readSearchBehind(
      tester,
      backend,
      frame: frame,
      notifications: notifications,
    );
    await callIn(tester, backend, screenCheck);

    await comeToFrontOn(tester, frame, ChatState.search.id);

    expect(notifications.removed, isEmpty);
  });

  testWidgets(
    "Given the desktop app behind another app on Observações's chat, with Observações's check in a Windows notification, "
    "when Search's decision is settled elsewhere, "
    "then Observações's notification stays.",
    (tester) async {
      final backend = callsBackend();
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      await showChat(tester, ChatState.observacoes.id);
      await callIn(tester, backend, screenCheck);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.search.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);

      expect(notifications.removed, isEmpty);
    },
  );

  testWidgets("Given Cadernos's finished turn in a Windows notification, "
      "when the window comes to the front on Cadernos's chat, "
      'then its notification is taken down.', (tester) async {
    final backend = callsBackend();
    final frame = FakeFrame(focused: false);
    final notifications = FakeNotifications();
    await readSearchBehind(
      tester,
      backend,
      frame: frame,
      notifications: notifications,
    );
    await callIn(tester, backend, CallsPage.cadernosFinished);

    await comeToFrontOn(tester, frame, ChatState.cadernos.id);

    expect(notifications.removed, [CallsPage.cadernosFinished]);
  });

  group(
    "Given Design pages' finished turn in a Windows notification, and its page over the whole window behind another app,",
    () {
      final finished = Call(
        id: 49,
        item: CallItem(CallType.finished, PagesPage.chat.id),
        at: CallsPage.at,
        showAs: CallShow.notification,
        chatName: PagesPage.chat.name,
        avatarSeed: 'design',
        title: 'The page is up.',
      );
      late FakeFrame frame;
      late FakeNotifications notifications;

      setUp(() {
        frame = FakeFrame(focused: false);
        notifications = FakeNotifications();
      });

      Future<void> startBehindItsPage(WidgetTester tester) async {
        final backend = PagesPage.backend();
        await startWithPage(
          tester,
          backend,
          FakePageWeb(),
          frame: frame,
          overrides: [
            systemNotificationsProvider.overrideWithValue(notifications),
            pcPresenceProvider.overrideWithValue(null),
          ],
        );
        await openPageExpanded(tester);
        await callIn(tester, backend, finished);
      }

      testWidgets('when the window comes to the front, '
          'then its notification stays, its thread under the page (A674).', (
        tester,
      ) async {
        await startBehindItsPage(tester);

        frame.focused.value = true;
        await settle(tester);

        expect(notifications.removed, isEmpty);
      });

      testWidgets('when the window comes to the front, and its page closes, '
          'then its notification is taken down (A674).', (tester) async {
        await startBehindItsPage(tester);

        frame.focused.value = true;
        await settle(tester);
        containerOf(tester).read(sidePanelProvider.notifier).close();
        await letPageSettle(tester);

        expect(notifications.removed, [finished]);
      });
    },
  );

  testWidgets(
    "Given Observações's check in a Windows notification before the app's lists had it, "
    'when the lists then have it in Not blocking, '
    'then its notification stays.',
    (tester) async {
      final backend = callsBackend(
        decisions: [
          for (final decision in DecisionsPage.decisions)
            if (decision.id != DecisionsPage.screenCheck.id) decision,
        ],
      );
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      await callIn(tester, backend, screenCheck);

      backend.decisions = DecisionsPage.decisions;
      await deliver(tester);

      expect(notifications.removed, isEmpty);
    },
  );

  testWidgets(
    "Given Observações's check in a Windows notification before the app's lists had it, and the lists have it since, "
    'when the check is settled elsewhere, '
    'then its notification is taken down.',
    (tester) async {
      final backend = callsBackend(
        decisions: [
          for (final decision in DecisionsPage.decisions)
            if (decision.id != DecisionsPage.screenCheck.id) decision,
        ],
      );
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      await callIn(tester, backend, screenCheck);
      backend.decisions = DecisionsPage.decisions;
      await deliver(tester);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);

      expect(notifications.removed, [screenCheck]);
    },
  );
}
