import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/calls.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/mac_notifications.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart'
    show openedPayload, systemNotificationsProvider;

import '../support/app.dart';
import '../support/calls.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/handed_view.dart' show closeRuddr;
import '../support/mac_notifications.dart';
import '../support/motion.dart';
import '../support/system.dart' show moveAppTo;

/// Every test here runs as on a Mac.
final onAMac = TargetPlatformVariant.only(TargetPlatform.macOS);

/// Observações's screen, a check for you, called behind the window.
final screenCheck = shownAs(CallsPage.screenCheck, CallShow.notification);

/// Observações's check, as its notification says it.
const screenCheckWords = ('Observações · Ready to check', 'Observações screen');

/// What [mac] shows, each as its title and its body.
List<(String?, String?)> wordsOn(FakeMacNotifications mac) => [
  for (final shown in mac.shown.values) (shown.title, shown.body),
];

/// The app on a Mac, as a test holds it.
typedef OnMac = ({
  FakeMacNotifications mac,
  FakeBackend backend,
  FakeFrame frame,
});

/// Starts the app on a Mac, in front or behind another app as [front] says,
/// on Search's chat; you have [allowed] its notifications, or not, or macOS
/// hasn't asked yet.
Future<OnMac> startOnMac(
  WidgetTester tester, {
  required bool front,
  required bool? allowed,
  FakePresence? presence,
}) async {
  final mac = FakeMacNotifications(
    tester.binding.defaultBinaryMessenger,
    allowed: allowed,
  );
  return startOn(tester, mac, front: front, presence: presence);
}

/// Starts the app on [mac], as [startOnMac] does.
Future<OnMac> startOn(
  WidgetTester tester,
  FakeMacNotifications mac, {
  required bool front,
  FakePresence? presence,
}) async {
  final backend = callsBackend();
  final frame = FakeFrame(focused: front, lights: 79);
  await startOnSearch(
    tester,
    backend,
    frame: frame,
    notifications: await MacNotifications.start(
      front: () => inFront(frame, presence),
    ),
    presence: presence,
  );
  return (mac: mac, backend: backend, frame: frame);
}

/// The Mac's app in front or behind, on Search's chat.
AppPlace onSearch({required bool front}) => AppPlace(
  platform: TargetPlatform.macOS,
  front: front,
  chat: ChatState.search.id,
  reads: [conversationNamed(ChatState.search.id.value)],
);

void main() {
  testWidgets(
    "Given a Mac still showing Observações's check, settled on the phone after Ruddr quit, "
    'when Ruddr starts again behind another app, '
    'then macOS no longer shows the check.',
    (tester) async {
      final app = await startOnMac(tester, front: false, allowed: true);
      await deliverCall(tester, app.backend, screenCheck);
      await closeRuddr(tester);
      final beforeReopen = wordsOn(app.mac);
      app.backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
      );

      await startOnSearch(
        tester,
        app.backend,
        frame: FakeFrame(focused: false),
        notifications: await MacNotifications.start(front: () => false),
      );
      await deliver(tester);

      expect(beforeReopen, [screenCheckWords]);
      expect(app.mac.shown, isEmpty);
    },
    variant: onAMac,
  );

  testWidgets('Given a Mac that never asked whether Ruddr may notify, '
      'when Ruddr starts behind another app, '
      'then macOS asks nothing.', (tester) async {
    final app = await startOnMac(tester, front: false, allowed: null);

    expect(app.mac.asked, 0);
  }, variant: onAMac);

  testWidgets('Given Ruddr in front on a Mac that never asked, '
      "when Observações's check calls in the window, "
      'then macOS asks nothing.', (tester) async {
    final app = await startOnMac(tester, front: true, allowed: null);

    await deliverCall(tester, app.backend, CallsPage.screenCheck);

    expect(app.mac.asked, 0);
  }, variant: onAMac);

  testWidgets('Given Ruddr behind another app on a Mac that never asked, '
      "when Observações's check calls, "
      'then macOS asks whether Ruddr may notify, and nothing shows yet.', (
    tester,
  ) async {
    final app = await startOnMac(tester, front: false, allowed: null);

    await deliverCall(tester, app.backend, screenCheck);

    expect(app.mac.asked, 1);
    expect(app.mac.shown, isEmpty);
  }, variant: onAMac);

  testWidgets('Given Ruddr behind another app on a Mac that never asked, '
      "when Observações's check and Search's decision call before you answer, "
      'then macOS asks once.', (tester) async {
    final app = await startOnMac(tester, front: false, allowed: null);

    await deliverCall(tester, app.backend, screenCheck);
    await deliverCall(tester, app.backend, CallsPage.searchDecision);

    expect(app.mac.asked, 1);
  }, variant: onAMac);

  testWidgets("Given macOS asking as Observações's check called, "
      'when you allow it, '
      'then the check shows, its chat and what it needs over its title.', (
    tester,
  ) async {
    final app = await startOnMac(tester, front: false, allowed: null);
    await deliverCall(tester, app.backend, screenCheck);

    app.mac.answer(allow: true);
    await deliver(tester);

    expect(wordsOn(app.mac), [screenCheckWords]);
  }, variant: onAMac);

  testWidgets("Given macOS asking as Observações's check called, "
      'when it is settled elsewhere before you allow it, '
      'then it never shows.', (tester) async {
    final app = await startOnMac(tester, front: false, allowed: null);
    await deliverCall(tester, app.backend, screenCheck);

    app.backend.decisions = DecisionsPage.decisionsWith(
      DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
    );
    await deliver(tester);
    app.mac.answer(allow: true);
    await deliver(tester);

    expect(app.mac.shown, isEmpty);
  }, variant: onAMac);

  testWidgets(
    "Given macOS asking as Observações's check called, "
    'when you come to Ruddr on Search and allow it there, '
    'then the check waits among the notifications, with no banner over the window.',
    (tester) async {
      final app = await startOnMac(tester, front: false, allowed: null);
      await deliverCall(tester, app.backend, screenCheck);

      app.frame.focused.value = true;
      await deliver(tester);
      app.mac.answer(allow: true);
      await deliver(tester);

      expect([for (final shown in app.mac.shown.values) shown.banner], [false]);
    },
    variant: onAMac,
  );

  testWidgets("Given macOS asking as Observações's check called, "
      "when you refuse it and Search's decision calls after, "
      'then nothing shows, and macOS asks no more.', (tester) async {
    final app = await startOnMac(tester, front: false, allowed: null);
    await deliverCall(tester, app.backend, screenCheck);

    app.mac.answer(allow: false);
    await deliver(tester);
    await deliverCall(tester, app.backend, CallsPage.searchDecision);

    expect(app.mac.asked, 1);
    expect(app.mac.shown, isEmpty);
  }, variant: onAMac);

  testWidgets('Given Ruddr behind another app on a Mac that allows it, '
      "when Observações's check calls, "
      'then it shows with no sound.', (tester) async {
    final app = await startOnMac(tester, front: false, allowed: true);

    await deliverCall(tester, app.backend, screenCheck);

    expect([for (final shown in app.mac.shown.values) shown.sound], [false]);
  }, variant: onAMac);

  testWidgets('Given Ruddr in front on a Mac that allows it, '
      "when Observações's check calls in the window, "
      'then it shows there alone.', (tester) async {
    final app = await startOnMac(tester, front: true, allowed: true);

    await deliverCall(tester, app.backend, CallsPage.screenCheck);

    expect(onToast(find.text('Ready to check · Observações screen')), findsOne);
    expect(app.mac.shown, isEmpty);
  }, variant: onAMac);

  testWidgets('Given Ruddr on top on a Mac that allows it, left for 5 minutes, '
      "when Observações's check calls, "
      'then it shows as a banner.', (tester) async {
    final app = await startOnMac(
      tester,
      front: true,
      allowed: true,
      presence: FakePresence(idle: awayAfter),
    );

    await deliverCall(tester, app.backend, screenCheck);

    expect([for (final shown in app.mac.shown.values) shown.banner], [true]);
  }, variant: onAMac);

  group("Given Observações's check in a Mac's notification,", () {
    /// Starts Ruddr behind another app, and has the check call.
    Future<OnMac> startCalled(WidgetTester tester) async {
      final app = await startOnMac(tester, front: false, allowed: true);
      await deliverCall(tester, app.backend, screenCheck);
      return app;
    }

    testWidgets('when you click it, '
        'then the window comes forward.', (tester) async {
      final app = await startCalled(tester);

      await app.mac.click(screenCheck);
      await settle(tester);

      expect(app.frame.calls, [FrameCall.bringForward]);
    }, variant: onAMac);

    testWidgets('when you click it, '
        "then Observações's chat opens with its check in the side panel.", (
      tester,
    ) async {
      final app = await startCalled(tester);

      await app.mac.click(screenCheck);
      await settle(tester);

      final container = containerOf(tester);
      expect(
        (
          container.read(openChatIdProvider),
          container.read(sidePanelProvider).decision,
        ),
        (ChatState.observacoes.id, DecisionsPage.screenCheck.id),
      );
    }, variant: onAMac);

    testWidgets('when you answer it on your phone, '
        'then it leaves.', (tester) async {
      final app = await startCalled(tester);

      app.backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);

      expect(app.mac.shown, isEmpty);
    }, variant: onAMac);

    testWidgets('when the window is closed and you answer it on your phone, '
        'then it leaves, with no frame drawn.', (tester) async {
      final app = await startCalled(tester);

      addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
      await moveAppTo(tester, AppLifecycleState.hidden);
      app.backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
      );
      await tester.idle();

      expect(app.mac.shown, isEmpty);
    }, variant: onAMac);
  });

  testWidgets(
    "Given Observações's check in a notification left from before you quit Ruddr, "
    'when you click it and Ruddr starts, '
    "then Observações's chat opens with its check in the side panel.",
    (tester) async {
      final mac = FakeMacNotifications(
        tester.binding.defaultBinaryMessenger,
        allowed: true,
      )..startedBy(openedPayload(screenCheck));

      await pumpApp(
        tester,
        backend: callsBackend(),
        frame: FakeFrame(lights: 79),
        overrides: [
          systemNotificationsProvider.overrideWithValue(
            await MacNotifications.start(front: () => true),
          ),
        ],
      );
      await readDecisions(tester);
      await settle(tester);

      final container = containerOf(tester);
      expect(
        (
          mac.asked,
          container.read(openChatIdProvider),
          container.read(sidePanelProvider).decision,
        ),
        (0, ChatState.observacoes.id, DecisionsPage.screenCheck.id),
      );
    },
    variant: onAMac,
  );

  testWidgets("Given Ruddr in front on a Mac in use, on Search's chat, "
      'when 5 minutes pass with no input, '
      'then it tells the server it is behind.', (tester) async {
    final presence = FakePresence();
    final app = await startOnMac(
      tester,
      front: true,
      allowed: true,
      presence: presence,
    );

    presence.idle = awayAfter;
    await tester.pump(presenceRead);
    await tester.idle();

    expect(app.backend.places.last, onSearch(front: false));
  }, variant: onAMac);

  testWidgets("Given Ruddr in front on a Mac in use, on Search's chat, "
      'when its screen locks, '
      'then it tells the server it is behind.', (tester) async {
    final presence = FakePresence();
    final app = await startOnMac(
      tester,
      front: true,
      allowed: true,
      presence: presence,
    );

    presence.locked = true;
    await tester.pump(presenceRead);
    await tester.idle();

    expect(app.backend.places.last, onSearch(front: false));
  }, variant: onAMac);

  testWidgets("Given Ruddr on Search's chat on a Mac left for over 5 minutes, "
      'when its input comes back, '
      'then it tells the server it is in front again.', (tester) async {
    final presence = FakePresence(idle: awayAfter + const Duration(minutes: 1));
    final app = await startOnMac(
      tester,
      front: true,
      allowed: true,
      presence: presence,
    );

    presence.idle = Duration.zero;
    await tester.pump(presenceRead);
    await tester.idle();

    expect(app.backend.places.last, onSearch(front: true));
  }, variant: onAMac);
}
