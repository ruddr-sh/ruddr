import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart' show RemoteMessage;
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/push_note.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';

import '../support/android_notifications.dart';
import '../support/app.dart';
import '../support/calls.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart' show moveAppTo;

/// Starts the app on [backend] at the phone drawing's size, with [push],
/// and lets it read its lists.
Future<void> startWithPush(
  WidgetTester tester,
  FakeBackend backend,
  Push push,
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

/// FCM's push in front as [FirebasePush] hears it, its notifications
/// Android's, with no token of FCM's, as Firebase doesn't start in a test.
class _InFrontPush implements Push {
  _InFrontPush(this._push);

  final FirebasePush _push;

  @override
  Future<String?> token() async => null;

  @override
  Stream<String> get tokens => const Stream.empty();

  @override
  Future<void> askPermission() => _push.askPermission();

  @override
  Future<bool?> notifies() => _push.notifies();

  @override
  Future<bool> askAgain() => _push.askAgain();

  @override
  Stream<CallItem> get tapped => _push.tapped;

  @override
  Stream<CallItem> get gone => _push.gone;

  @override
  Stream<CallPushed> get called => _push.called;

  @override
  Future<void> notify(CallPushed call, {bool silent = false}) =>
      _push.notify(call, silent: silent);

  @override
  Stream<String> get codes => _push.codes;

  @override
  Future<List<PushedCall>> showing() => _push.showing();

  @override
  Future<void> remove(PushedCall call) => _push.remove(call);
}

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
      containerOf(tester).read(sidePanelProvider).decisionShown,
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
      ).read(sidePanelProvider.notifier).open(DecisionsPage.search.id);
      await deliver(tester);

      push.tap(CallsPage.retryPush.item);
      await deliver(tester);

      final container = containerOf(tester);
      expect(
        (
          container.read(openChatIdProvider),
          container.read(sidePanelProvider).decisionShown,
        ),
        (ChatState.retryFix.id, null),
      );
    },
  );

  testWidgets(
    "Given the phone app in front, with Search's decision's and Retry fix's Allow?'s notifications showing, "
    "when FCM tells it Search's decision stopped waiting on you, "
    "then Search's decision's notification is taken down and Retry fix's stays.",
    (tester) async {
      final push = FakePush(first: 'fcm-1');
      push.notifications.addAll([
        (
          id: 42,
          tag: null,
          item: CallsPage.searchDecision.item,
          posted: CallsPage.at.subtract(const Duration(minutes: 2)),
        ),
        (
          id: 43,
          tag: null,
          item: CallsPage.retryPush.item,
          posted: CallsPage.at.subtract(const Duration(minutes: 2)),
        ),
      ]);
      await startWithPush(tester, callsBackend(), push);

      push.tellGone(CallsPage.searchDecision.item);
      await deliver(tester);

      expect([for (final shown in push.notifications) shown.id], [43]);
    },
  );

  testWidgets(
    "Given the phone app in front, its note key in its keychain, with Search's decision's and Retry fix's Allow?'s notifications showing on Android, "
    "when FCM brings Search's decision's gone sealed to that key, "
    "then Search's decision's notification is taken down and Retry fix's stays (A311: a sealed gone takes it down in front, as behind).",
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      final android = FakeAndroidNotifications(
        tester.binding.defaultBinaryMessenger,
      );
      final phone = await KeychainTokens().noteKey();
      final notifications = CallNotifications(
        FlutterLocalNotificationsPlugin(),
      );
      await notifications.start();
      await postPushed(
        notifications,
        CallsPage.searchDecision,
        posted: CallsPage.at,
      );
      await postPushed(
        notifications,
        CallsPage.retryPush,
        posted: CallsPage.at,
      );
      final inFront = StreamController<RemoteMessage>();
      addTearDown(inFront.close);
      await startWithPush(
        tester,
        callsBackend(),
        _InFrontPush(
          FirebasePush(inFront.stream, notifications, keep: KeychainTokens()),
        ),
      );

      inFront.add(
        RemoteMessage(
          data: {
            'note': PushNote.seal({
              ...CallsPage.searchDecision.item.data,
              'gone': '1',
            }, phone.publicKey),
          },
        ),
      );
      await deliver(tester);

      expect(
        [for (final (_, id) in android.shown.keys) id],
        [CallsPage.retryPush.id],
      );
    },
  );

  testWidgets(
    "Given the phone app in front on Home, its note key in its keychain, its line to the PC gone as Search's decision called, "
    "when FCM brings the decision's push sealed to that key, "
    'then its toast names Search and the decision (S834).',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      FakeAndroidNotifications(tester.binding.defaultBinaryMessenger);
      final phone = await KeychainTokens().noteKey();
      final notifications = CallNotifications(
        FlutterLocalNotificationsPlugin(),
      );
      await notifications.start();
      final inFront = StreamController<RemoteMessage>();
      addTearDown(inFront.close);
      await startWithPush(
        tester,
        callsBackend(),
        _InFrontPush(
          FirebasePush(inFront.stream, notifications, keep: KeychainTokens()),
        ),
      );

      inFront.add(
        sealedPush({
          ...pushedAs(42, CallsPage.searchDecision.item).data,
          'heading': 'Search · Decision',
          'title': 'Search: empty state',
        }, phone),
      );
      await deliver(tester);
      await tester.pump(motionLimit);

      expect([
        onToast(find.text('Search · Larch', findRichText: true)),
        onToast(
          find.text('Decision · Search: empty state', findRichText: true),
        ),
      ], everyElement(findsOneWidget));
    },
  );

  testWidgets(
    "Given the phone app in front, with the notifications of Cadernos's two finished turns showing, calls 44 and 48, "
    'when FCM tells it call 44 stopped waiting on you, '
    "then call 44's notification is taken down and call 48's stays (S564).",
    (tester) async {
      final push = FakePush(first: 'fcm-1');
      push.notifications.addAll([
        (
          id: 44,
          tag: null,
          item: pushedAs(44, CallsPage.cadernosFinished.item),
          posted: CallsPage.at.subtract(const Duration(minutes: 2)),
        ),
        (
          id: 48,
          tag: null,
          item: pushedAs(48, CallsPage.cadernosFinished.item),
          posted: CallsPage.at.subtract(const Duration(minutes: 2)),
        ),
      ]);
      await startWithPush(tester, callsBackend(), push);

      push.tellGone(pushedAs(44, CallsPage.cadernosFinished.item));
      await deliver(tester);

      expect([for (final shown in push.notifications) shown.id], [48]);
    },
  );

  testWidgets(
    "Given the phone app in front, with Retry fix's Allow?'s notification showing alone, "
    "when FCM tells it Search's decision stopped waiting on you, "
    'then no notification is taken down.',
    (tester) async {
      final push = FakePush(first: 'fcm-1');
      push.notifications.add((
        id: 43,
        tag: null,
        item: CallsPage.retryPush.item,
        posted: CallsPage.at.subtract(const Duration(minutes: 2)),
      ));
      await startWithPush(tester, callsBackend(), push);

      push.tellGone(CallsPage.searchDecision.item);
      await deliver(tester);

      expect(push.removed, isEmpty);
    },
  );

  testWidgets(
    "Given Search's decision's and Cadernos's finished turn's notifications, posted before the app started, and the decision settled since, "
    'when the app starts in front, '
    'then neither is taken down.',
    (tester) async {
      final push = FakePush(first: 'fcm-1');
      push.notifications.addAll([
        (
          id: 42,
          tag: null,
          item: CallsPage.searchDecision.item,
          posted: CallsPage.at.subtract(const Duration(minutes: 2)),
        ),
        (
          id: 44,
          tag: null,
          item: CallsPage.cadernosFinished.item,
          posted: CallsPage.at.subtract(const Duration(minutes: 2)),
        ),
      ]);
      final backend = callsBackend(
        decisions: DecisionsPage.decisionsWith(
          DecisionsPage.search.copyWith(state: DecisionState.settled),
        ),
      );

      await startWithPush(tester, backend, push);

      expect(push.removed, isEmpty);
    },
  );

  testWidgets(
    "Given the phone app behind, Search's decision settled, with its notification, Cadernos's finished turn's and Retry fix's Allow?'s posted since its lists were read, "
    'when the app comes back to the front and reads them again, '
    'then no notification is taken down.',
    (tester) async {
      final push = FakePush(first: 'fcm-1');
      final backend = callsBackend();
      await startWithPush(tester, backend, push);
      await moveAppTo(tester, AppLifecycleState.paused);
      await tester.pump(const Duration(minutes: 1));
      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.search.copyWith(state: DecisionState.settled),
      );
      push.notifications.addAll([
        (
          id: 42,
          tag: null,
          item: CallsPage.searchDecision.item,
          posted: CallsPage.at.add(const Duration(seconds: 30)),
        ),
        (
          id: 44,
          tag: null,
          item: CallsPage.cadernosFinished.item,
          posted: CallsPage.at.add(const Duration(seconds: 30)),
        ),
        (
          id: 43,
          tag: null,
          item: CallsPage.retryPush.item,
          posted: CallsPage.at.add(const Duration(seconds: 30)),
        ),
      ]);

      await moveAppTo(tester, AppLifecycleState.resumed);
      await deliver(tester);
      await deliver(tester);

      expect(push.removed, isEmpty);
    },
  );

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

  group('Given a pairing code "C1" FCM brought before anything listened,', () {
    late HeldUntilHeard<String> codes;

    setUp(() {
      codes = HeldUntilHeard<String>()..add('C1');
    });

    test('when the window listens, then it hears "C1".', () async {
      final heard = <String>[];
      final listening = codes.stream.listen(heard.add);
      addTearDown(listening.cancel);
      await pumpEventQueue();

      expect(heard, ['C1']);
    });
  });

  group("Given a push's data (S269),", () {
    test('when it is a pairing code\'s, then its code is read.', () {
      expect(pairingCodeOf({'type': 'pairing', 'code': 'C1'}), 'C1');
    });

    test('when it is a call\'s, then it holds no pairing code.', () {
      expect(
        pairingCodeOf({'type': 'decision', 'chatId': '4', 'code': 'C1'}),
        isNull,
      );
    });

    test(
      'when it is a pairing code\'s with an empty code, then it holds none.',
      () {
        expect(pairingCodeOf({'type': 'pairing', 'code': ''}), isNull);
      },
    );
  });
}
