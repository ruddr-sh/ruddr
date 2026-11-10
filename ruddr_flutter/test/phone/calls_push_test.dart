import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/phone_decision.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';

/// Starts the app on [backend] at the phone drawing's size, with [push],
/// and lets it read its lists.
Future<void> startWithPush(
  WidgetTester tester,
  FakeBackend backend,
  FakePush push,
) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(CallsPage.at),
    overrides: [pushProvider.overrideWithValue(push)],
  );
  await readDecisions(tester);
}

/// A backend that never answers a call's read.
class SilentBackend extends FakeBackend {
  @override
  Future<Call?> readCall(CallItem item) => Completer<Call?>().future;
}

/// P10's item, a decision the decisions page's lists don't have.
final p10 = CallItem(
  CallType.decision,
  DecisionsPage.p10.chat,
  decision: DecisionsPage.p10.id,
);

void main() {
  testWidgets("Given the phone with push and FCM's token fcm-1, "
      'when the app starts, '
      'then it registers fcm-1 with the server.', (tester) async {
    final backend = callsBackend();

    await startWithPush(tester, backend, FakePush(first: 'fcm-1'));

    expect(backend.devices, ['fcm-1']);
  });

  testWidgets('Given the phone with push, '
      'when the app starts, '
      'then it asks Android once for its permission to notify.', (
    tester,
  ) async {
    final push = FakePush(first: 'fcm-1');

    await startWithPush(tester, callsBackend(), push);

    expect(push.asked, 1);
  });

  testWidgets('Given the phone with push and no token from FCM yet, '
      'when the app starts, '
      'then it registers nothing.', (tester) async {
    final backend = callsBackend();

    await startWithPush(tester, backend, FakePush());

    expect(backend.devices, isEmpty);
  });

  testWidgets('Given the phone app running with its token fcm-1 registered, '
      'when FCM gives it fcm-2 instead, '
      'then it registers fcm-2 too.', (tester) async {
    final backend = callsBackend();
    final push = FakePush(first: 'fcm-1');
    await startWithPush(tester, backend, push);

    push.refresh('fcm-2');
    await tester.pump();

    expect(backend.devices, ['fcm-1', 'fcm-2']);
  });

  testWidgets('Given the phone app with push, on Home, '
      "when you tap Search's decision's notification, "
      'then the decision opens on its own screen.', (tester) async {
    final push = FakePush(first: 'fcm-1');
    await startWithPush(tester, callsBackend(), push);

    push.tap(CallsPage.searchDecision.item);
    await tester.pump();

    expect(
      containerOf(tester).read(phoneDecisionProvider),
      DecisionsPage.search.id,
    );
  });

  testWidgets('Given the phone app with push, on Home, '
      "when you tap Retry fix's Allow?'s notification, "
      "then Retry fix's chat opens.", (tester) async {
    final push = FakePush(first: 'fcm-1');
    await startWithPush(tester, callsBackend(), push);

    push.tap(CallsPage.retryPush.item);
    await tester.pump();

    expect(containerOf(tester).read(openChatIdProvider), ChatState.retryFix.id);
  });

  testWidgets(
    "Given the phone app with push, Search's decision on its own screen, "
    "when you tap Retry fix's Allow?'s notification, "
    "then Retry fix's chat shows, with no decision over it.",
    (tester) async {
      final push = FakePush(first: 'fcm-1');
      await startWithPush(tester, callsBackend(), push);
      containerOf(
        tester,
      ).read(phoneDecisionProvider.notifier).open(DecisionsPage.search.id);
      await deliver(tester);

      push.tap(CallsPage.retryPush.item);
      await deliver(tester);

      final container = containerOf(tester);
      expect(
        (
          container.read(openChatIdProvider),
          container.read(phoneDecisionProvider),
        ),
        (ChatState.retryFix.id, null),
      );
    },
  );

  testWidgets(
    "Given Search's decision's notification, posted before the app started, and the decision settled since, "
    'when the app starts in front, '
    'then the notification is taken down.',
    (tester) async {
      final push = FakePush(first: 'fcm-1');
      push.notifications.add((
        id: 42,
        tag: null,
        item: CallsPage.searchDecision.item,
        posted: CallsPage.at.subtract(const Duration(minutes: 2)),
      ));
      final backend = callsBackend(
        decisions: DecisionsPage.decisionsWith(
          DecisionsPage.search.copyWith(state: DecisionState.settled),
        ),
      );

      await startWithPush(tester, backend, push);

      expect(push.removed, [42]);
    },
  );

  testWidgets(
    "Given Search's decision's notification, posted before the app started, and the decision still waiting, "
    'when the app starts in front, '
    'then the notification stays.',
    (tester) async {
      final push = FakePush(first: 'fcm-1');
      push.notifications.add((
        id: 42,
        tag: null,
        item: CallsPage.searchDecision.item,
        posted: CallsPage.at.subtract(const Duration(minutes: 2)),
      ));

      await startWithPush(tester, callsBackend(), push);

      expect(push.removed, isEmpty);
    },
  );

  testWidgets(
    "Given Cadernos's finished turn's notification, posted before the app started, "
    'when the app starts in front, '
    'then the notification is taken down.',
    (tester) async {
      final push = FakePush(first: 'fcm-1');
      push.notifications.add((
        id: 44,
        tag: null,
        item: CallsPage.cadernosFinished.item,
        posted: CallsPage.at.subtract(const Duration(minutes: 2)),
      ));

      await startWithPush(tester, callsBackend(), push);

      expect(push.removed, [44]);
    },
  );

  testWidgets(
    "Given the phone app behind, and P10's notification posted after its lists were last read, which don't have P10, "
    'when the app comes back to the front, '
    'then the notification stays.',
    (tester) async {
      final push = FakePush(first: 'fcm-1');
      await startWithPush(tester, callsBackend(), push);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(minutes: 1));
      push.notifications.add((
        id: 50,
        tag: null,
        item: p10,
        posted: CallsPage.at.add(const Duration(seconds: 30)),
      ));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await deliver(tester);

      expect(push.removed, isEmpty);
    },
  );

  testWidgets(
    "Given the phone app in front, with P10's notification posted after its lists were last read, which don't have P10, "
    'when the decisions are read again, still without P10, '
    'then the notification is taken down.',
    (tester) async {
      final push = FakePush(first: 'fcm-1');
      final backend = callsBackend();
      await startWithPush(tester, backend, push);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(minutes: 1));
      push.notifications.add((
        id: 50,
        tag: null,
        item: p10,
        posted: CallsPage.at.add(const Duration(seconds: 30)),
      ));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await deliver(tester);

      backend.decisions = DecisionsPage.decisions;
      await deliver(tester);

      expect(push.removed, [50]);
    },
  );

  testWidgets('Given a server that never answers, '
      "when the phone reads Search's decision's call for its notification, "
      'then it has none once its 4 seconds pass.', (tester) async {
    Call? call = CallsPage.searchDecision;
    var read = false;

    unawaited(
      readCallWithin(SilentBackend(), CallsPage.searchDecision.item).then((
        each,
      ) {
        call = each;
        read = true;
      }),
    );
    await tester.pump(readWithin);

    expect((read, call), (true, null));
  });

  test("Given Search's decision's call read from the server, "
      'when its notification is written, '
      'then it reads its chat and kind over its title.', () {
    final words = pushedWords(
      CallsPage.searchDecision.item,
      CallsPage.searchDecision,
    );

    expect(words, (title: 'Search · Decision', body: 'Search: empty state'));
  });

  test("Given Search's decision's call not read in time, "
      'when its notification is written, '
      'then it reads its kind alone.', () {
    final words = pushedWords(CallsPage.searchDecision.item, null);

    expect(words, (title: 'Decision', body: null));
  });

  test("Given Search's decision's notification posted at 14:31, "
      'when what it keeps is read back, '
      'then it is the same item, posted at 14:31.', () {
    final payload = payloadOf(CallsPage.searchDecision.item, CallsPage.at);

    final pushed = pushedOf(payload);

    expect(pushed, (item: CallsPage.searchDecision.item, posted: CallsPage.at));
  });

  test("Given a notification that isn't a call's, "
      'when what it keeps is read, '
      'then it names no call.', () {
    final pushed = pushedOf('{"type":"decision","chatId":"2"}');

    expect(pushed, isNull);
  });
}
