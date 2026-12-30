import 'package:flutter/widgets.dart' show AppLifecycleState, Offset;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show KeptList;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart' show moveAppTo;
import 'calls_push_test.dart' show startWithPush;

// What called on the phone you put down with Ruddr open (S838; calls/p4): as
// its screen goes off, what still waits for you stands as its notification,
// silent, since whoever read it is right there. Google is a stand-in.

/// The calls the app posted silent, by their rows on the server.
List<int?> silent(FakePush push) => [
  for (final (:item, words: _) in push.postedSilent) item.call,
];

/// Starts the app on the phone on Home, and puts it down, untouched for a
/// minute.
Future<void> putDown(
  WidgetTester tester,
  FakeBackend backend,
  FakePush push,
) async {
  addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
  await startWithPush(tester, backend, push);
  await tester.pump(const Duration(minutes: 1));
}

/// The phone's screen goes off.
Future<void> screenGoesOff(WidgetTester tester) async {
  await moveAppTo(tester, AppLifecycleState.paused);
  await deliver(tester);
}

/// A finger touches the screen, away from what acts.
Future<void> touch(WidgetTester tester) async {
  final finger = await tester.startGesture(const Offset(1, 1));
  await finger.up();
  await tester.pump(motionLimit);
}

void main() {
  testWidgets(
    "Given the phone put down on Home, Retry fix's Allow? in its toast, "
    'when its screen goes off, '
    "then the Allow?'s notification stands there, silent, in the words its push would say.",
    (tester) async {
      final push = FakePush();
      final backend = callsBackend();
      await putDown(tester, backend, push);
      await deliverCall(tester, backend, CallsPage.retryPush);

      await screenGoesOff(tester);

      final (:item, :words) = push.postedSilent.single;
      expect(item, pushedAs(CallsPage.retryPush.id, CallsPage.retryPush.item));
      expect(
        (words.title, words.body),
        (CallsPage.retryPush.heading, CallsPage.retryPush.title),
      );
      expect(push.posted, isEmpty);
    },
  );

  testWidgets(
    "Given the phone put down on Home, Retry fix's Allow? in its toast, "
    'when its screen goes off, '
    'then the server hears that nobody saw it, so that its gone reaches the phone.',
    (tester) async {
      final backend = callsBackend();
      await putDown(tester, backend, FakePush());
      await deliverCall(tester, backend, CallsPage.retryPush);

      await screenGoesOff(tester);

      final place = backend.places.last;
      expect(
        (place.front, place.shown.join(','), place.unseen.join(',')),
        (false, '', '${CallsPage.retryPush.id}'),
      );
    },
  );

  testWidgets(
    "Given the phone put down on Search's chat, its own decision called in there, "
    'when its screen goes off, '
    "then the decision's notification stands there, silent.",
    (tester) async {
      final push = FakePush();
      final backend = callsBackend();
      await putDown(tester, backend, push);
      await showChat(tester, ChatState.search.id);
      await tester.pump(const Duration(minutes: 1));
      await deliverCall(
        tester,
        backend,
        shownAs(CallsPage.searchDecision, CallShow.toast),
      );

      await screenGoesOff(tester);

      expect(silent(push), [CallsPage.searchDecision.id]);
    },
  );

  testWidgets(
    "Given the phone put down on Home, its line to the PC gone, Retry fix's Allow? in its toast by its push, "
    'when its screen goes off, '
    "then the Allow?'s notification stands there, silent.",
    (tester) async {
      final push = FakePush();
      await putDown(tester, callsBackend(), push);
      push.bring(CallsPage.retryPush);
      await deliver(tester);

      await screenGoesOff(tester);

      expect(silent(push), [CallsPage.retryPush.id]);
    },
  );

  testWidgets(
    "Given the phone put down on Home, its chats and decisions as it kept them, and Search's decision, asked since, in its toast by its push, "
    'when its screen goes off, its PC yet to answer, '
    "then the decision's notification stands there, silent (A674).",
    (tester) async {
      final push = FakePush();
      final backend = callsBackend(decisions: const [])
        ..asKept.value = const {KeptList.chats, KeptList.decisions};
      await putDown(tester, backend, push);
      push.bring(CallsPage.searchDecision);
      await deliver(tester);

      await screenGoesOff(tester);

      expect(silent(push), [CallsPage.searchDecision.id]);
    },
  );

  testWidgets(
    "Given the phone put down on Home, Retry fix's Allow? in its toast, "
    'when the server says it has gone, answered on the PC, and the screen goes off, '
    'then no notification stands there (A643).',
    (tester) async {
      final push = FakePush();
      final backend = callsBackend()..tellsGone = true;
      await putDown(tester, backend, push);
      await deliverCall(tester, backend, CallsPage.retryPush);

      backend.callsGone([CallsPage.retryPush.id]);
      await deliver(tester);
      await screenGoesOff(tester);

      expect(silent(push), isEmpty);
    },
  );

  testWidgets(
    "Given Retry fix's Allow? in the toast of the phone in your hand, "
    'when you touch the screen, and it goes off, '
    'then no notification stands there: you saw it.',
    (tester) async {
      final push = FakePush();
      final backend = callsBackend();
      await putDown(tester, backend, push);
      await deliverCall(tester, backend, CallsPage.retryPush);

      await tester.pump(const Duration(seconds: 1));
      await touch(tester);
      await screenGoesOff(tester);

      expect(silent(push), isEmpty);
    },
  );

  testWidgets(
    "Given the phone put down on Home, Retry fix's Allow? in its toast, "
    'when you answer it on the PC, and the screen goes off, '
    'then no notification stands there.',
    (tester) async {
      final push = FakePush();
      final backend = callsBackend();
      await putDown(tester, backend, push);
      await deliverCall(tester, backend, CallsPage.retryPush);

      backend.chats = [
        for (final chat in backend.chats)
          chat.id == ChatState.retryFix.id
              ? chat.copyWith(approvals: const [])
              : chat,
      ];
      await deliver(tester);
      await screenGoesOff(tester);

      expect(silent(push), isEmpty);
    },
  );

  testWidgets(
    "Given the phone put down on Home, Cadernos's finished turn in its toast, "
    'when its screen goes off, '
    'then no notification stands there: it only finished.',
    (tester) async {
      final push = FakePush();
      final backend = callsBackend();
      await putDown(tester, backend, push);
      await deliverCall(
        tester,
        backend,
        shownAs(CallsPage.cadernosFinished, CallShow.toast),
      );

      await screenGoesOff(tester);

      expect(silent(push), isEmpty);
    },
  );

  testWidgets(
    "Given Retry fix's Allow? that rang on the phone, its notification still there, and its toast then in Ruddr untouched, "
    'when the screen goes off, '
    'then it is not posted a second time.',
    (tester) async {
      final push = FakePush();
      final backend = callsBackend();
      final item = pushedAs(CallsPage.retryPush.id, CallsPage.retryPush.item);
      push.notifications.add((
        id: CallsPage.retryPush.id,
        tag: null,
        item: item,
        posted: CallsPage.at,
      ));
      await putDown(tester, backend, push);
      await deliverCall(tester, backend, CallsPage.retryPush);

      await screenGoesOff(tester);

      expect(silent(push), isEmpty);
    },
  );

  testWidgets(
    "Given the phone put down on Home, Retry fix's Allow? in its toast, "
    "when the phone's own shade comes over Ruddr, "
    'then no notification stands there yet.',
    (tester) async {
      final push = FakePush();
      final backend = callsBackend();
      await putDown(tester, backend, push);
      await deliverCall(tester, backend, CallsPage.retryPush);

      await moveAppTo(tester, AppLifecycleState.inactive);
      await deliver(tester);

      expect(silent(push), isEmpty);
    },
  );

  testWidgets(
    "Given Retry fix's Allow? silent on the phone, and the phone in your hand again, "
    'when FCM tells it stopped waiting on you, '
    'then its notification goes.',
    (tester) async {
      final push = FakePush();
      final backend = callsBackend();
      await putDown(tester, backend, push);
      await deliverCall(tester, backend, CallsPage.retryPush);
      await screenGoesOff(tester);
      final (:item, words: _) = push.postedSilent.single;
      push.notifications.add((
        id: item.call!,
        tag: null,
        item: item,
        posted: CallsPage.at,
      ));
      await moveAppTo(tester, AppLifecycleState.resumed);
      await deliver(tester);

      push.tellGone(item);
      await deliver(tester);

      expect(push.notifications, isEmpty);
    },
  );
}
