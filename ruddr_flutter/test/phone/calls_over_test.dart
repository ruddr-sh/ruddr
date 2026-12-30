import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart' show RemoteMessage;
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/call.dart' show CallShow;
import 'package:ruddr_flutter/src/phone/push.dart';

import '../support/android_notifications.dart';
import '../support/app.dart';
import '../support/calls.dart';
import '../support/ios_notifications.dart';
import '../support/system.dart' show moveAppTo;
import 'calls_push_test.dart' show startWithPush;

// What calls you on the phone and you answered elsewhere, its gone never
// come (A650): as Ruddr opens, comes back in front or connects again, it
// asks the server which of its notifications' calls are over, on the calls'
// stream (A643), and those go.

final _android = TargetPlatformVariant.only(TargetPlatform.android);
final _iPhone = TargetPlatformVariant.only(TargetPlatform.iOS);

/// A PC whose Ruddr says which calls are over, those of [over] among them.
FakeBackend tellingBackend({Set<int> over = const {}}) => callsBackend()
  ..tellsGone = true
  ..over.addAll(over);

/// The phone's push as Ruddr starts it, over what its system shows by then.
Push phonePush() => InFrontPush(
  FirebasePush(
    const Stream<RemoteMessage>.empty(),
    CallNotifications(FlutterLocalNotificationsPlugin()),
    keep: MemoryTokens(),
  ),
);

/// Opens Ruddr on [backend], and lets it ask what it asks as it starts.
Future<void> openRuddr(WidgetTester tester, FakeBackend backend) async {
  await startWithPush(tester, backend, phonePush());
  await deliver(tester);
}

/// Leaves Ruddr for another app, and comes back once [meanwhile] ran.
Future<void> leaveAndComeBack(
  WidgetTester tester, {
  required FutureOr<void> Function() meanwhile,
}) async {
  await moveAppTo(tester, AppLifecycleState.paused);
  await meanwhile();
  await moveAppTo(tester, AppLifecycleState.resumed);
  await deliver(tester);
}

void main() {
  group(
    "Given an Android phone that shows Search's decision, call 42, and Cadernos's two finished turns, 44 and 48, which came with Ruddr ended,",
    () {
      late FakeAndroidNotifications android;

      List<int> shown() => [for (final (_, id) in android.shown.keys) id];

      setUp(() async {
        AndroidFlutterLocalNotificationsPlugin.registerWith();
        android = FakeAndroidNotifications(
          TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger,
        );
        final notifications = CallNotifications(
          FlutterLocalNotificationsPlugin(),
        );
        final secondTurn = shownAs(
          CallsPage.cadernosFinished,
          CallShow.notification,
          id: 48,
        );
        await notifications.start();
        for (final call in [
          CallsPage.searchDecision,
          CallsPage.cadernosFinished,
          secondTurn,
        ]) {
          await postPushed(notifications, call, posted: CallsPage.at);
        }
      });

      testWidgets(
        'when the decision was answered and the first turn seen on your PC, and Ruddr opens, '
        "then the second turn's alone shows.",
        (tester) async {
          final backend = tellingBackend(over: {42, 44});

          await openRuddr(tester, backend);

          expect(shown(), [48]);
        },
        variant: _android,
      );

      testWidgets(
        'when the decision was answered on your PC, and Ruddr opens with your PC out of reach, '
        'then all three show.',
        (tester) async {
          final backend = tellingBackend(over: {42})
            ..loseServer(after: const Duration(seconds: 3));

          await openRuddr(tester, backend);
          final offline = shown();
          backend.reachServer();
          await deliver(tester);

          expect(offline, [42, 44, 48]);
        },
        variant: _android,
      );

      testWidgets(
        'when the decision was answered on your PC, and Ruddr opens with your PC out of reach, then reaches it, '
        "then the two turns' alone show.",
        (tester) async {
          final backend = tellingBackend(over: {42})
            ..loseServer(after: const Duration(seconds: 3));
          await openRuddr(tester, backend);

          backend.reachServer();
          await deliver(tester);

          expect(shown(), [44, 48]);
        },
        variant: _android,
      );

      testWidgets(
        'when Ruddr is open and you leave it, answer the decision on your PC, and come back, '
        "then the two turns' alone show.",
        (tester) async {
          final backend = tellingBackend();
          await openRuddr(tester, backend);

          await leaveAndComeBack(
            tester,
            meanwhile: () => backend.callsGone([42]),
          );

          expect(shown(), [44, 48]);
        },
        variant: _android,
      );

      testWidgets(
        "when Ruddr is open and you leave it, Retry fix's Allow?, call 43, comes and is answered on your PC, its gone lost, and you come back, "
        'then the three it opened with show, and not that one.',
        (tester) async {
          final backend = tellingBackend(over: {43});
          await openRuddr(tester, backend);

          late List<int> behind;
          await leaveAndComeBack(
            tester,
            meanwhile: () async {
              await postPushed(
                CallNotifications(FlutterLocalNotificationsPlugin()),
                CallsPage.retryPush,
                posted: CallsPage.at,
              );
              behind = shown();
            },
          );

          expect(
            (behind.join(', '), shown().join(', ')),
            ('42, 44, 48, 43', '42, 44, 48'),
          );
        },
        variant: _android,
      );

      testWidgets(
        'when Ruddr is open and your phone loses its network, you answer the decision on your PC, and the network is back before your PC is found, '
        "then once your PC answers, the two turns' alone show.",
        (tester) async {
          final backend = tellingBackend();
          await openRuddr(tester, backend);

          backend.reach.offline();
          backend
            ..callsGone([42])
            ..loseServer(after: const Duration(seconds: 3));
          backend.reach.online();
          await deliver(tester);
          backend.reachServer();
          await deliver(tester);

          expect(shown(), [44, 48]);
        },
        variant: _android,
      );

      testWidgets(
        "when Ruddr opens, your PC's Ruddr from before it told which calls are over, "
        'then all three show.',
        (tester) async {
          await openRuddr(tester, callsBackend()..over.add(42));

          expect(shown(), [42, 44, 48]);
        },
        variant: _android,
      );
    },
  );

  testWidgets(
    "Given an Android phone that shows Search's decision from a push that named no call, as a server's from before S564, "
    'when the decision was answered on your PC, and Ruddr opens, '
    'then it still shows.',
    (tester) async {
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      final android = FakeAndroidNotifications(
        tester.binding.defaultBinaryMessenger,
      );
      final notifications = CallNotifications(
        FlutterLocalNotificationsPlugin(),
      );
      await notifications.start();
      await notifications.post(CallsPage.searchDecision.item, (
        title: 'Search · Decision',
        body: 'Search: empty state',
      ), posted: CallsPage.at);
      final shownBefore = [...android.shown.keys];

      await openRuddr(tester, tellingBackend(over: {42}));

      expect(shownBefore, hasLength(1));
      expect(android.shown.keys, shownBefore);
    },
    variant: _android,
  );

  group(
    "Given an iPhone that shows Search's decision, call 42, and Cadernos's two finished turns, 44 and 48, from pushes that came with Ruddr ended,",
    () {
      late FakeIOSNotifications iPhone;

      List<Object?> shown() => [
        for (final each in iPhone.shown.values) each['id'],
      ];

      setUp(() {
        IOSFlutterLocalNotificationsPlugin.registerWith();
        iPhone =
            FakeIOSNotifications(
                TestWidgetsFlutterBinding.ensureInitialized()
                    .defaultBinaryMessenger,
              )
              ..showFromPush(
                'apns-5f2c',
                id: 42,
                title: 'Search · Decision',
                body: 'Search: empty state',
                payload: payloadOf(
                  pushedAs(42, CallsPage.searchDecision.item),
                  CallsPage.at,
                ),
              )
              ..showFromPush(
                'apns-9b1e',
                id: 44,
                title: 'Cadernos · Finished',
                body: 'The first turn',
                payload: payloadOf(
                  pushedAs(44, CallsPage.cadernosFinished.item),
                  CallsPage.at,
                ),
              )
              ..showFromPush(
                'apns-c07d',
                id: 48,
                title: 'Cadernos · Finished',
                body: 'The second turn',
                payload: payloadOf(
                  pushedAs(48, CallsPage.cadernosFinished.item),
                  CallsPage.at,
                ),
              );
      });

      testWidgets(
        'when the decision was answered and the first turn seen on your PC, and Ruddr opens, '
        "then the second turn's alone shows.",
        (tester) async {
          final backend = tellingBackend(over: {42, 44});

          await openRuddr(tester, backend);

          expect(shown(), [48]);
        },
        variant: _iPhone,
      );

      testWidgets(
        'when the decision was answered on your PC, and Ruddr opens with your PC out of reach, '
        'then all three show.',
        (tester) async {
          final backend = tellingBackend(over: {42})
            ..loseServer(after: const Duration(seconds: 3));

          await openRuddr(tester, backend);
          final offline = shown();
          backend.reachServer();
          await deliver(tester);

          expect(offline, [42, 44, 48]);
        },
        variant: _iPhone,
      );

      testWidgets(
        'when the decision was answered on your PC, and Ruddr opens with your PC out of reach, then reaches it, '
        "then the two turns' alone show.",
        (tester) async {
          final backend = tellingBackend(over: {42})
            ..loseServer(after: const Duration(seconds: 3));
          await openRuddr(tester, backend);

          backend.reachServer();
          await deliver(tester);

          expect(shown(), [44, 48]);
        },
        variant: _iPhone,
      );

      testWidgets(
        'when Ruddr is open and you leave it, answer the decision on your PC, and come back, '
        "then the two turns' alone show.",
        (tester) async {
          final backend = tellingBackend();
          await openRuddr(tester, backend);

          await leaveAndComeBack(
            tester,
            meanwhile: () => backend.callsGone([42]),
          );

          expect(shown(), [44, 48]);
        },
        variant: _iPhone,
      );
    },
  );

  testWidgets(
    "Given an iPhone that shows Search's decision from a push that named no call, as a server's from before S564, "
    'when the decision was answered on your PC, and Ruddr opens, '
    'then it still shows.',
    (tester) async {
      IOSFlutterLocalNotificationsPlugin.registerWith();
      final iPhone = FakeIOSNotifications(tester.binding.defaultBinaryMessenger)
        ..showFromPush(
          'apns-5f2c',
          id: 1766286000,
          title: 'Search · Decision',
          body: 'Search: empty state',
          payload: payloadOf(CallsPage.searchDecision.item, CallsPage.at),
        );

      await openRuddr(tester, tellingBackend(over: {42}));

      expect(iPhone.shown.keys, ['apns-5f2c']);
    },
    variant: _iPhone,
  );
}
