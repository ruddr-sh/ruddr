@TestOn('linux')
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/calls.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/handed_view.dart' show closeRuddr;
import '../support/linux_desktop.dart';
import '../support/motion.dart';
import '../support/system.dart' show moveAppTo;

/// Every test here runs as on Linux.
final onLinux = TargetPlatformVariant.only(TargetPlatform.linux);

/// Observações's screen, a check for you, called behind the window.
final screenCheck = shownAs(CallsPage.screenCheck, CallShow.notification);

/// The app on a Linux desktop, as a test holds it.
typedef OnLinux = ({FakeBackend backend, FakeFrame frame});

/// Starts the app on [desktop], in front or behind another app as [front]
/// says, on Search's chat.
Future<OnLinux> startOn(
  WidgetTester tester,
  LinuxDesktop desktop, {
  required bool front,
}) async {
  final backend = callsBackend();
  final frame = FakeFrame(focused: front);
  await startOnSearch(
    tester,
    backend,
    frame: frame,
    notifications: desktop.notifications,
    presence: desktop.presence,
  );
  await desktop.answer();
  return (backend: backend, frame: frame);
}

/// Lets the app read [desktop]'s idle time and lock again.
Future<void> readAgain(WidgetTester tester, LinuxDesktop desktop) async {
  await tester.pump(presenceRead);
  await desktop.answer();
}

/// The Linux app in front or behind, on Search's chat.
AppPlace onSearch({required bool front}) => AppPlace(
  platform: TargetPlatform.linux,
  front: front,
  chat: ChatState.search.id,
  reads: [conversationNamed(ChatState.search.id.value)],
);

/// What the app's log says while [during] runs.
Future<List<String>> logged(Future<void> Function() during) async {
  final said = <String>[];
  final print = debugPrint;
  debugPrint = (message, {wrapWidth}) => said.add('$message');
  try {
    await during();
  } finally {
    debugPrint = print;
  }
  return said;
}

void main() {
  testWidgets(
    "Given GNOME still showing Observações's check which Ruddr handed over as it reopened, "
    'when the check is settled on the phone, '
    'then GNOME takes the notification down.',
    (tester) async {
      final gnome = await LinuxDesktop.start(
        tester,
        notifies: true,
        idle: IdleTeller.gnome,
        tellsLock: true,
      );
      final app = await startOn(tester, gnome, front: false);
      await deliverCall(tester, app.backend, screenCheck);
      await gnome.answer();
      final handedOver =
          (gnome.notifications as HandsOverNotifications).handedOver;
      await closeRuddr(tester);
      await gnome.startsNext(startedWith: handedOver);
      final reopened = await startOn(tester, gnome, front: false);
      final beforeSettlement = gnome.shown.map((note) => note.body).toList();

      reopened.backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);
      await gnome.answer();

      expect(beforeSettlement, ['Observações screen']);
      expect(gnome.shown, isEmpty);
    },
    variant: onLinux,
  );

  testWidgets('Given Ruddr behind another app on GNOME, '
      "when Observações's check calls, "
      'then it shows, its chat and what it needs over its title.', (
    tester,
  ) async {
    final gnome = await LinuxDesktop.start(
      tester,
      notifies: true,
      idle: IdleTeller.gnome,
      tellsLock: true,
    );
    final app = await startOn(tester, gnome, front: false);

    await deliverCall(tester, app.backend, screenCheck);
    await gnome.answer();

    expect(gnome.shown, [
      (title: 'Observações · Ready to check', body: 'Observações screen'),
    ]);
  }, variant: onLinux);

  testWidgets('Given a desktop that reads markup in a notification, '
      "when a decision called Maps <T> & sets calls, "
      'then its title is written so that it reads as it is.', (tester) async {
    final gnome = await LinuxDesktop.start(
      tester,
      notifies: true,
      idle: IdleTeller.gnome,
      tellsLock: true,
    );
    final app = await startOn(tester, gnome, front: false);

    await deliverCall(
      tester,
      app.backend,
      Call(
        id: 71,
        item: CallsPage.searchDecision.item,
        at: CallsPage.at,
        showAs: CallShow.notification,
        chatName: ChatState.search.name,
        avatarSeed: ChatState.search.seed!,
        project: ChatState.search.project,
        decisionKind: DecisionKind.one,
        title: 'Maps <T> & sets',
      ),
    );
    await gnome.answer();

    expect(
      [for (final shown in gnome.shown) shown.body],
      ['Maps &lt;T&gt; &amp; sets'],
    );
  }, variant: onLinux);

  testWidgets('Given Ruddr in front on GNOME, '
      "when Observações's check calls in the window, "
      'then it shows there alone.', (tester) async {
    final gnome = await LinuxDesktop.start(
      tester,
      notifies: true,
      idle: IdleTeller.gnome,
      tellsLock: true,
    );
    final app = await startOn(tester, gnome, front: true);

    await deliverCall(tester, app.backend, CallsPage.screenCheck);
    await gnome.answer();

    expect(onToast(find.text('Ready to check · Observações screen')), findsOne);
    expect(gnome.shown, isEmpty);
  }, variant: onLinux);

  group("Given Observações's check in GNOME's notification,", () {
    /// Starts Ruddr behind another app on GNOME, and has the check call.
    Future<(LinuxDesktop, OnLinux)> startCalled(WidgetTester tester) async {
      final gnome = await LinuxDesktop.start(
        tester,
        notifies: true,
        idle: IdleTeller.gnome,
        tellsLock: true,
      );
      final app = await startOn(tester, gnome, front: false);
      await deliverCall(tester, app.backend, screenCheck);
      await gnome.answer();
      return (gnome, app);
    }

    testWidgets('when you click it, '
        "then the window comes forward, with the click's token.", (
      tester,
    ) async {
      final (gnome, app) = await startCalled(tester);

      await gnome.click(screenCheck, token: 'ruddr-1');
      await deliver(tester);

      expect(gnome.tokens, ['ruddr-1']);
      expect(app.frame.calls, [FrameCall.bringForward]);
    }, variant: onLinux);

    testWidgets('when you click it, '
        "then Observações's chat opens with its check in the side panel.", (
      tester,
    ) async {
      final (gnome, _) = await startCalled(tester);

      await gnome.click(screenCheck, token: 'ruddr-1');
      await settle(tester);

      final container = containerOf(tester);
      expect(
        (
          container.read(openChatIdProvider),
          container.read(sidePanelProvider).decision,
        ),
        (ChatState.observacoes.id, DecisionsPage.screenCheck.id),
      );
    }, variant: onLinux);

    testWidgets('when you answer it on your phone, '
        'then it leaves.', (tester) async {
      final (gnome, app) = await startCalled(tester);

      app.backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);
      await gnome.answer();

      expect(gnome.shown, isEmpty);
    }, variant: onLinux);

    testWidgets('when the window is minimized and you answer it on your phone, '
        'then it leaves, with no frame drawn.', (tester) async {
      final (gnome, app) = await startCalled(tester);

      addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
      await moveAppTo(tester, AppLifecycleState.hidden);
      app.backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
      );
      await gnome.answer();

      expect(gnome.shown, isEmpty);
    }, variant: onLinux);

    testWidgets('when its time runs out and you answer it on your phone, '
        "then it leaves the desktop's history.", (tester) async {
      final (gnome, app) = await startCalled(tester);

      await gnome.expire(screenCheck);
      app.backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);
      await gnome.answer();

      expect(gnome.shown, isEmpty);
    }, variant: onLinux);
  });

  testWidgets(
    'Given Ruddr behind another app on a desktop that shows no notifications, '
    "when Observações's check and Search's decision call, "
    "then the app says once in its log that it can't show them.",
    (tester) async {
      final bare = await LinuxDesktop.start(
        tester,
        notifies: false,
        idle: IdleTeller.gnome,
        tellsLock: true,
      );

      final said = await logged(() async {
        final app = await startOn(tester, bare, front: false);
        await deliverCall(tester, app.backend, screenCheck);
        await deliverCall(tester, app.backend, CallsPage.searchDecision);
        await bare.answer();
      });

      expect(said, [startsWith('This desktop shows no notifications')]);
    },
    variant: onLinux,
  );

  testWidgets(
    "Given Search's decision called on a desktop whose notifications aren't up yet, as you log in, "
    "when they come up and Observações's check calls, "
    'then the check shows.',
    (tester) async {
      final gnome = await LinuxDesktop.start(
        tester,
        notifies: false,
        idle: IdleTeller.gnome,
        tellsLock: true,
      );
      late OnLinux app;
      await logged(() async {
        app = await startOn(tester, gnome, front: false);
        await deliverCall(tester, app.backend, CallsPage.searchDecision);
        await gnome.answer();
      });

      await gnome.bringsUpNotifications();
      await deliverCall(tester, app.backend, screenCheck);
      await gnome.answer();

      expect(
        [for (final shown in gnome.shown) shown.title],
        ['Observações · Ready to check'],
      );
    },
    variant: onLinux,
  );

  testWidgets(
    "Given Search's decision called on a desktop that shows no notifications, "
    "when you come to Ruddr and Observações's check calls in the window, "
    'then the app goes on, and shows it there.',
    (tester) async {
      final bare = await LinuxDesktop.start(
        tester,
        notifies: false,
        idle: IdleTeller.gnome,
        tellsLock: true,
      );
      late OnLinux app;
      await logged(() async {
        app = await startOn(tester, bare, front: false);
        await deliverCall(tester, app.backend, CallsPage.searchDecision);
        await bare.answer();
      });

      app.frame.focused.value = true;
      await deliver(tester);
      await bare.answer();
      await deliverCall(tester, app.backend, CallsPage.screenCheck);

      expect(
        onToast(find.text('Ready to check · Observações screen')),
        findsOne,
      );
    },
    variant: onLinux,
  );

  testWidgets("Given Ruddr in front on GNOME in use, on Search's chat, "
      'when 5 minutes pass with no input, '
      'then it tells the server it is behind.', (tester) async {
    final gnome = await LinuxDesktop.start(
      tester,
      notifies: true,
      idle: IdleTeller.gnome,
      tellsLock: true,
    );
    final app = await startOn(tester, gnome, front: true);

    gnome.idle = awayAfter;
    await readAgain(tester, gnome);

    expect(app.backend.places.last, onSearch(front: false));
  }, variant: onLinux);

  testWidgets("Given Ruddr on Search's chat on GNOME, left for over 5 minutes, "
      'when its input comes back, '
      'then it tells the server it is in front again.', (tester) async {
    final gnome =
        await LinuxDesktop.start(
            tester,
            notifies: true,
            idle: IdleTeller.gnome,
            tellsLock: true,
          )
          ..idle = awayAfter + const Duration(minutes: 1);
    final app = await startOn(tester, gnome, front: true);
    final left = app.backend.places.last;

    gnome.idle = Duration.zero;
    await readAgain(tester, gnome);

    expect(
      [left, app.backend.places.last],
      [onSearch(front: false), onSearch(front: true)],
    );
  }, variant: onLinux);

  testWidgets("Given Ruddr in front on KDE in use, on Search's chat, "
      'when 5 minutes pass with no input, '
      'then it tells the server it is behind.', (tester) async {
    final kde = await LinuxDesktop.start(
      tester,
      notifies: true,
      idle: IdleTeller.kde,
      tellsLock: true,
    );
    final app = await startOn(tester, kde, front: true);

    kde.idle = awayAfter;
    await readAgain(tester, kde);

    expect(app.backend.places.last, onSearch(front: false));
  }, variant: onLinux);

  testWidgets(
    "Given Ruddr in front on KDE on Wayland, which refuses its idle time, on Search's chat, "
    'when its screen locks, '
    'then it tells the server it is behind.',
    (tester) async {
      final kde = await LinuxDesktop.start(
        tester,
        notifies: true,
        idle: IdleTeller.kdeOnWayland,
        tellsLock: true,
      );
      late OnLinux app;
      await logged(() async {
        app = await startOn(tester, kde, front: true);

        kde.locked = true;
        await readAgain(tester, kde);
      });

      expect(app.backend.places.last, onSearch(front: false));
    },
    variant: onLinux,
  );

  testWidgets(
    'Given Ruddr in front on a desktop that tells no idle time and no lock, '
    'when it is read twice, '
    'then you count as there, and its log says once what each lacks.',
    (tester) async {
      final bare = await LinuxDesktop.start(
        tester,
        notifies: true,
        idle: null,
        tellsLock: false,
      );
      late OnLinux app;

      final said = await logged(() async {
        app = await startOn(tester, bare, front: true);
        await readAgain(tester, bare);
      });

      expect(app.backend.places.last, onSearch(front: true));
      expect(
        said,
        unorderedEquals([
          "This desktop doesn't tell how long since your last input, so you "
              'count as at this PC while the window has the focus.',
          "This desktop doesn't tell whether the screen is locked.",
        ]),
      );
    },
    variant: onLinux,
  );
}
