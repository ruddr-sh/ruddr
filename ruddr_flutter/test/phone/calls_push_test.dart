import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart' show RemoteMessage;
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/push_note.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:serverpod_client/serverpod_client.dart'
    show SerializationManager;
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
import '../support/fake_api.dart';
import '../support/fixtures.dart';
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
  Stream<CallItem> get tapped => _push.tapped;

  @override
  Stream<CallItem> get gone => _push.gone;

  @override
  Stream<String> get codes => _push.codes;

  @override
  Future<List<PushedCall>> showing() => _push.showing();

  @override
  Future<void> remove(PushedCall call) => _push.remove(call);
}

/// A backend that never answers a call's read.
class SilentBackend extends FakeBackend {
  @override
  Future<Call?> readCall(CallItem item) => Completer<Call?>().future;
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
      await notifications.post(
        CallsPage.searchDecision.item,
        CallsPage.searchDecision,
        posted: CallsPage.at,
      );
      await notifications.post(
        CallsPage.retryPush.item,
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

  test('Given the phone\'s keychain holding "stored-token", '
      "when the phone reads Search's decision's call behind the app, "
      'then its read waits for "stored-token" from the keychain.', () async {
    final api = FakeApi();

    await readCallBehind(
      CallsPage.searchDecision.item,
      api: api,
      keep: MemoryTokens('stored-token'),
    );
    final carried = await api.pairedTokenRead;

    expect(carried, 'stored-token');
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

  test(
    "Given the server's call of Search's decision, its question naming chat 26, which it names Sync, come over the wire as its JSON, "
    "when the phone reads it behind the app and writes its notification, "
    'then its body names chat 26 as @Sync.',
    () async {
      final sent = wire.CallView(
        id: 42,
        type: wire.CallType.decision,
        chatId: ChatState.search.id.value,
        decisionId: DecisionsPage.search.id.value,
        at: CallsPage.at,
        chatName: 'Search',
        avatarSeed: 'search',
        title: 'Ask chat 26 for its empty state?',
        titleChats: {26: 'Sync'},
      );
      final api = FakeApi()
        ..callReads[(
          ChatState.search.id.value,
          wire.CallType.decision,
          DecisionsPage.search.id.value,
          null,
        )] = wire.Protocol().deserialize<wire.CallView>(
          jsonDecode(SerializationManager.encode(sent)),
        );

      final call = await readCallBehind(
        CallsPage.searchDecision.item,
        api: api,
        keep: MemoryTokens('stored-token'),
      );
      final words = pushedWords(CallsPage.searchDecision.item, call);

      expect(words.body, 'Ask @Sync for its empty state?');
    },
  );

  test(
    "Given the server's call of Search's decision, its question naming chat 26, which it lists with no name yet, come over the wire as its JSON, "
    "when the phone reads it behind the app and writes its notification, "
    'then its body names chat 26 as @New chat, as the rail does.',
    () async {
      final sent = wire.CallView(
        id: 42,
        type: wire.CallType.decision,
        chatId: ChatState.search.id.value,
        decisionId: DecisionsPage.search.id.value,
        at: CallsPage.at,
        chatName: 'Search',
        avatarSeed: 'search',
        title: 'Ask chat 26 for its empty state?',
        titleChats: {26: null},
      );
      final api = FakeApi()
        ..callReads[(
          ChatState.search.id.value,
          wire.CallType.decision,
          DecisionsPage.search.id.value,
          null,
        )] = wire.Protocol().deserialize<wire.CallView>(
          jsonDecode(SerializationManager.encode(sent)),
        );

      final call = await readCallBehind(
        CallsPage.searchDecision.item,
        api: api,
        keep: MemoryTokens('stored-token'),
      );
      final words = pushedWords(CallsPage.searchDecision.item, call);

      expect(words.body, 'Ask @New chat for its empty state?');
    },
  );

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
