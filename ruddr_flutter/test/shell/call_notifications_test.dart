import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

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
}) async {
  await pumpApp(
    tester,
    backend: backend,
    frame: frame,
    clock: drawingClock(CallsPage.at),
    overrides: [systemNotificationsProvider.overrideWithValue(notifications)],
  );
  await readDecisions(tester);
  await showChat(tester, ChatState.search.id);
}

/// Makes [call] to the app, and lets it reach Windows.
Future<void> callIn(WidgetTester tester, FakeBackend backend, Call call) async {
  backend.call(call);
  await deliver(tester);
}

/// Brings [frame]'s window to the front on [chat].
Future<void> comeToFrontOn(
  WidgetTester tester,
  FakeFrame frame,
  ChatId chat,
) async {
  frame.focused.value = true;
  await showChat(tester, chat);
}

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
    "Given two replies on Search's decision in Windows notifications, listed in Needs you, "
    'when the decision is settled elsewhere and leaves Needs you, '
    'then both notifications are taken down.',
    (tester) async {
      final backend = callsBackend();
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
