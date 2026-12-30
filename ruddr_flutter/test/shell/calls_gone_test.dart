import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/calls.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';

// A desktop's notification goes by the server's own word on its call (A643;
// SPEC §24, *Gone*): the app asks about those that stand, and takes down
// those the server says have gone. With a server from before it, the app goes
// on working it out (call_notifications_test.dart).

/// Observações's screen, a check for you, called behind the window.
final _check = shownAs(CallsPage.screenCheck, CallShow.notification);

/// Retry fix's push, an Allow? for you, called behind the window.
final _push = shownAs(CallsPage.retryPush, CallShow.notification);

/// Call [id] for a stop of Triage's agent, called behind the window.
Call _stop(int id) => Call(
  id: id,
  item: CallItem(CallType.stopped, ChatState.triage.id),
  at: CallsPage.at,
  showAs: CallShow.notification,
  chatName: ChatState.triage.name,
  avatarSeed: ChatState.triage.seed!,
  project: ChatState.triage.project,
);

/// The server, which says which of the calls the app asks about have gone.
FakeBackend _backend() => callsBackend()..tellsGone = true;

/// The calls the app asks the server about, by their ids.
List<int> _asked(FakeBackend backend) => backend.places.last.asks;

void main() {
  late FakeBackend backend;
  late FakeNotifications notifications;

  setUp(() {
    backend = _backend();
    notifications = FakeNotifications();
  });

  /// Starts the app behind another, on Search's chat.
  Future<void> startBehind(WidgetTester tester) => startOnSearch(
    tester,
    backend,
    frame: FakeFrame(focused: false),
    notifications: notifications,
  );

  testWidgets(
    "Given Retry fix's Allow? and Observações's check in Windows notifications, "
    'when the server says the Allow? has gone, '
    'then its notification alone is taken down (A643).',
    (tester) async {
      await startBehind(tester);
      await deliverCall(tester, backend, _push);
      await deliverCall(tester, backend, _check);
      final asked = _asked(backend).join(', ');

      backend.callsGone([_push.id]);
      await deliver(tester);

      expect(
        (
          asked: asked,
          removed: [
            for (final call in notifications.removed) call.id,
          ].join(','),
          stillAsked: _asked(backend).join(', '),
        ),
        (
          asked: '${_push.id}, ${_check.id}',
          removed: '${_push.id}',
          stillAsked: '${_check.id}',
        ),
      );
    },
  );

  testWidgets(
    "Given Retry fix's Allow? in a Windows notification, answered on the phone while the app was closed, "
    'when the app opens, '
    'then its notification is taken down (A643).',
    (tester) async {
      backend.over.add(_push.id);
      await notifications.show(_push);

      await startBehind(tester);
      await deliver(tester);

      expect([for (final call in notifications.removed) call.id], [_push.id]);
    },
  );

  testWidgets(
    "Given two stops of Triage's agent in Windows notifications, the first over and the second on you, "
    'when the server says the first has gone, '
    "then the first's notification is taken down, and the second's stays (A643).",
    (tester) async {
      backend.chats = [
        for (final chat in backend.chats)
          chat.id == ChatState.triage.id
              ? chat.copyWith(state: AgentState.stopped, stop: AgentStop.error)
              : chat,
      ];
      await startBehind(tester);
      await deliverCall(tester, backend, _stop(45));
      await deliverCall(tester, backend, _stop(46));

      backend.callsGone([45]);
      await deliver(tester);

      expect([for (final call in notifications.removed) call.id], [45]);
    },
  );

  testWidgets(
    "Given Observações's check in a Windows notification, listed in Not blocking, "
    'when the check leaves Not blocking, and the server says nothing of its call, '
    "then its notification stays: it goes by the server's word alone (A643).",
    (tester) async {
      await startBehind(tester);
      await deliverCall(tester, backend, _check);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);

      expect(notifications.removed, isEmpty);
    },
  );

  testWidgets(
    "Given Observações's check in a Windows notification, "
    "when the window comes to the front on Observações's chat, "
    'then its notification is taken down, and the app asks about it no more (A643).',
    (tester) async {
      final frame = FakeFrame(focused: false);
      await startOnSearch(
        tester,
        backend,
        frame: frame,
        notifications: notifications,
      );
      await deliverCall(tester, backend, _check);

      frame.focused.value = true;
      await showChat(tester, ChatState.observacoes.id);

      expect(
        (
          removed: [
            for (final call in notifications.removed) call.id,
          ].join(','),
          asked: _asked(backend).join(', '),
        ),
        (removed: '${_check.id}', asked: ''),
      );
    },
  );

  testWidgets(
    "Given Retry fix's Allow? in the desktop's toast, "
    'when the server says it has gone, and 5 minutes pass with no key or click, '
    'then the server hears of nothing shown to nobody (A643).',
    (tester) async {
      await startOnSearch(
        tester,
        backend,
        frame: FakeFrame(),
        presence: AgingPresence(),
      );
      await tester.pump(const Duration(seconds: 1));
      await deliverCall(tester, backend, CallsPage.retryPush);
      final asked = _asked(backend).join(', ');

      backend.callsGone([CallsPage.retryPush.id]);
      await deliver(tester);
      await tester.pump(awayAfter);
      await tester.pump(presenceRead);
      await deliver(tester);

      final place = backend.places.last;
      expect(
        (asked: asked, front: place.front, unseen: place.unseen.length),
        (asked: '${CallsPage.retryPush.id}', front: false, unseen: 0),
      );
    },
  );
}
