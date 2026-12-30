import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart' show FakeAgents;
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart' show DecisionId;
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/phone/phone_runtime.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart';

import '../backend/server_backend_test.dart' show searchRow, snapshotOf;
import '../support/android_notifications.dart';
import '../support/anywhere_ways.dart';
import '../support/focus.dart' show chatRowOf;
import '../support/ios_notifications.dart';
import '../support/local_servers.dart';
import '../support/motion.dart';
import '../support/pair_with_pc.dart' show StillScanner;
import '../support/paired_runtime.dart';
import '../support/pc_tls.dart';
import '../support/threads.dart' show iconNamed;
import '../support/wire_fixtures.dart' show wireDescriptorOf;

// Ruddr opens on your phone at once (A614): its window's first frame waits
// for what the phone itself holds, its pairing, what you wrote and the
// notification that started it, never for a network nor for Firebase. The
// look for your PC, the push and the pairing's watch go on behind it, and
// what's asked for meanwhile goes once the PC is found.

/// A push that never starts, as with Firebase out of reach, which still has
/// the notification that started the app from the phone alone, as the
/// app's own does.
final class StuckPush implements PushStarts {
  StuckPush(TokenKeep keep, PushIdentity identity)
    : _phone = FirebasePushStarts(keep, identity);

  final PushStarts _phone;

  @override
  Future<CallItem?> startedBy() => _phone.startedBy();

  @override
  Future<Push?> start() => Completer<Push?>().future;

  @override
  Future<void> end() async {}

  @override
  Future<void> forgetOwed() async {}
}

/// Studio-PC, its one way in at the loopback's [port].
PairedPc studioAt(int port) => PairedPc(
  addresses: const ['127.0.0.1'],
  port: port,
  key: testPcKey,
  name: 'Studio-PC',
  endpointId: testServerId,
);

/// What Studio-PC says first on the watches a phone keeps beside its list's,
/// as any PC does: that it hears which calls its apps show (S834), and which
/// chats it lists (S154), Search's model not read yet.
final watches = <String, wire.SerializableModel>{
  'calls.watch': wire.CallEvent(kind: wire.CallEventKind.hearsShown),
  'chats.watchModels': wire.ChatModelEvent(
    kind: wire.ChatModelEventKind.listed,
    chatIds: [searchRow().chatId],
  ),
};

/// Opens Ruddr on the phone [keep] keeps the pairing of, through its own
/// launch and its own client, its push stuck and Anywhere [anywhere]: what
/// its window has drawn with no time passed.
Future<PhoneRuntimes> openRuddr(
  WidgetTester tester,
  TokenKeep keep,
  StandInAnywhere anywhere,
) async {
  // [closes] ends it, in the test's own zone.
  final https = HttpOverrides.current;
  addTearDown(() => HttpOverrides.global = https);
  final runtimes = await PhoneRuntimes.launch(
    keep: keep,
    built: null,
    platform: defaultTargetPlatform,
    starts: (
      push: StuckPush.new,
      anywhere: (_) => anywhere,
      api: ClientApi.local,
      moves: () => const Stream<PhoneMove>.empty(),
    ),
  );
  await showFirstFrame(tester, runtimes, scanner: StillScanner());
  return runtimes;
}

/// Lets the network move until [so] says so, the test's clock going on by
/// as much as that took; fails where it never does.
Future<void> untilSo(
  WidgetTester tester,
  bool Function() so, {
  required String what,
}) async {
  final waited = Stopwatch()..start();
  while (!so()) {
    if (waited.elapsed > const Duration(seconds: 30)) fail('Never came: $what');
    final from = waited.elapsed;
    await tester.runAsync(pumpEventQueue);
    await tester.pump(waited.elapsed - from);
  }
}

/// Lets the network move until [shows] finds something.
Future<void> untilThere(WidgetTester tester, Finder shows) =>
    untilSo(tester, () => shows.evaluate().isNotEmpty, what: '$shows');

/// Ends [runtimes]' runtime and what it still waits on, as a test's end
/// asks: in the test's own zone, before what it draws goes, so that a call
/// under way ends as any call's failure.
Future<void> closes(WidgetTester tester, PhoneRuntimes runtimes) async {
  if (runtimes.root.runtime case final runtime?) {
    var ended = false;
    unawaited(runtime.end().then((_) => ended = true));
    await untilSo(tester, () => ended, what: "the runtime's end");
  }
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(minutes: 2));
}

/// How many of what [finder] finds stand in sight.
int inSight(Finder finder) => finder.hitTestable().evaluate().length;

/// What the phone's notification of [item] keeps.
String keptOf(CallItem item) => payloadOf(item, DateTime(2026, 11, 6, 14, 30));

final android = TargetPlatformVariant.only(TargetPlatform.android);
final iPhone = TargetPlatformVariant.only(TargetPlatform.iOS);

void main() {
  /// Android's notifications, the one that keeps [startedBy] having started
  /// the app.
  void standAndroid(WidgetTester tester, {String? startedBy}) {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    FakeAndroidNotifications(
      tester.binding.defaultBinaryMessenger,
      startedBy: startedBy,
    );
  }

  group(
    'Given a phone paired with Studio-PC, which takes every connection and never answers, Anywhere and Firebase as silent,',
    () {
      late MemoryTokens keep;
      late StandInAnywhere anywhere;

      setUp(() async {
        reachLoopback();
        keep = MemoryTokens('token-1', studioAt((await stalledServer(0)).port));
        anywhere = StandInAnywhere(
          behind: 1,
          answering: Completer<void>().future,
        );
      });

      testWidgets(
        'when Ruddr opens, '
        'then Home stands before any time passes, and nothing says that Studio-PC is out of reach.',
        (tester) async {
          standAndroid(tester);

          final runtimes = await openRuddr(tester, keep, anywhere);
          final stands = (
            home: inSight(find.byType(Home)),
            says: find.textContaining("Can't reach").evaluate().length,
          );
          await closes(tester, runtimes);

          expect(stands, (home: 1, says: 0));
        },
        variant: android,
      );

      testWidgets(
        "when Search's Finished is tapped on Android, which starts Ruddr, "
        "then the chat's place stands from the first frame, with ← and no Home before it.",
        (tester) async {
          standAndroid(
            tester,
            startedBy: keptOf(const CallItem(CallType.finished, ChatId(2))),
          );

          final runtimes = await openRuddr(tester, keep, anywhere);
          final stands = (
            back: iconNamed('Back').hitTestable().evaluate().length,
            home: inSight(find.byType(Home)),
          );
          await closes(tester, runtimes);

          expect(stands, (back: 1, home: 0));
        },
        variant: android,
      );

      testWidgets(
        "when Search's Finished is tapped on Android, which starts Ruddr, and a second passes, "
        "then Ruddr's face stands where the chat will.",
        (tester) async {
          standAndroid(
            tester,
            startedBy: keptOf(const CallItem(CallType.finished, ChatId(2))),
          );

          final runtimes = await openRuddr(tester, keep, anywhere);
          await tester.pump(const Duration(seconds: 1));
          final stands = (
            home: inSight(find.byType(Home)),
            face: find.byType(OnItsWayFace).evaluate().length,
          );
          await closes(tester, runtimes);

          expect(stands, (home: 0, face: 1));
        },
        variant: android,
      );

      testWidgets(
        "when Search's Finished is tapped, which starts Ruddr, and Back is pressed, "
        'then Home stands.',
        (tester) async {
          standAndroid(
            tester,
            startedBy: keptOf(const CallItem(CallType.finished, ChatId(2))),
          );

          final runtimes = await openRuddr(tester, keep, anywhere);
          // The shell takes Android's Back from its second frame on (A587).
          await tester.pump();
          await tester.binding.handlePopRoute();
          await tester.pump();
          await tester.pump(motionLimit);
          final home = inSight(find.byType(Home));
          await closes(tester, runtimes);

          expect(home, 1);
        },
        variant: android,
      );

      testWidgets(
        "when Search's Finished is tapped on an iPhone, which starts Ruddr, and ← is tapped, "
        'then Home stands.',
        (tester) async {
          IOSFlutterLocalNotificationsPlugin.registerWith();
          FakeIOSNotifications(
            tester.binding.defaultBinaryMessenger,
            startedBy: keptOf(const CallItem(CallType.finished, ChatId(2))),
          );

          final runtimes = await openRuddr(tester, keep, anywhere);
          await tester.tap(iconNamed('Back').hitTestable());
          await tester.pump();
          await tester.pump(motionLimit);
          final home = inSight(find.byType(Home));
          await closes(tester, runtimes);

          expect(home, 1);
        },
        variant: iPhone,
      );

      testWidgets(
        "when the decision of Search's that waits is tapped on an iPhone, which starts Ruddr, "
        "then its screen stands from Ruddr's first frame, with no Home before it.",
        (tester) async {
          IOSFlutterLocalNotificationsPlugin.registerWith();
          FakeIOSNotifications(
            tester.binding.defaultBinaryMessenger,
            startedBy: keptOf(
              const CallItem(
                CallType.decision,
                ChatId(2),
                decision: DecisionId(7),
              ),
            ),
          );

          final runtimes = await openRuddr(tester, keep, anywhere);
          final stands = (
            decision: inSight(find.byType(DecisionScreen)),
            home: inSight(find.byType(Home)),
          );
          await closes(tester, runtimes);

          expect(stands, (decision: 1, home: 0));
        },
        variant: iPhone,
      );

      testWidgets(
        "when Ruddr opens, and Studio-PC says meanwhile, through Anywhere, that it doesn't know the phone, "
        'then Pair with your PC takes the place of Home, and the phone holds no token.',
        (tester) async {
          standAndroid(tester);
          final runtimes = await openRuddr(tester, keep, anywhere);

          anywhere.refusedBy(testServerId);
          await untilThere(tester, find.byType(PairWithPcScreen));
          await tester.pump(motionLimit);
          await tester.pump(motionLimit);
          final stands = (
            pairs: inSight(find.byType(PairWithPcScreen)),
            home: inSight(find.byType(Home)),
            token: await keep.read(),
          );
          await closes(tester, runtimes);

          expect(stands, (pairs: 1, home: 0, token: null));
        },
        variant: android,
      );
    },
  );

  group(
    'Given a phone paired with Studio-PC, which tells its agents ahead of its list, Search in it, and never answers a call for them,',
    () {
      late MemoryTokens keep;

      setUp(() async {
        reachLoopback();
        trustTestPc();
        final studio = await fakeRuddr(
          0,
          secure: testPcSecurity(),
          pairing: wire.PairingStand.paired,
          calls: {
            '/projects/list': (_) => const <wire.ProjectView>[],
            '/agents/descriptors': (_) => Completer<Object?>().future,
          },
          tells: {
            ...watches,
            'chats.watchList': [
              wire.ChatListEvent(
                kind: wire.ChatListEventKind.agents,
                agents: [
                  for (final agent in FakeAgents.all.all)
                    wireDescriptorOf(agent),
                ],
              ),
              snapshotOf([searchRow()]),
            ],
          },
        );
        keep = MemoryTokens('token-1', studioAt(studio.port));
      });

      testWidgets('when Ruddr opens, '
          'then Search stands in the list (A621).', (tester) async {
        standAndroid(tester);
        final runtimes = await openRuddr(
          tester,
          keep,
          StandInAnywhere(behind: 1, reaches: false),
        );

        await untilThere(tester, chatRowOf('Search'));
        final listed = inSight(chatRowOf('Search'));
        await closes(tester, runtimes);

        expect(listed, 1);
      }, variant: android);
    },
  );

  group(
    'Given a phone paired with Studio-PC, which answers late, its list holding Search,',
    () {
      late Completer<void> answers;
      late MemoryTokens keep;
      late StandInAnywhere anywhere;

      setUp(() async {
        reachLoopback();
        trustTestPc();
        answers = Completer<void>();
        final studio = await fakeRuddr(
          0,
          secure: testPcSecurity(),
          pairing: wire.PairingStand.paired,
          takes: () => takenOnce(answers),
          // What the list waits for besides its own rows.
          calls: {
            '/projects/list': (_) => const <wire.ProjectView>[],
            '/agents/descriptors': (_) => [
              for (final agent in FakeAgents.all.all) wireDescriptorOf(agent),
            ],
          },
          tells: {
            ...watches,
            'chats.watchList': snapshotOf([searchRow()]),
          },
        );
        keep = MemoryTokens('token-1', studioAt(studio.port));
        anywhere = StandInAnywhere(behind: 1, reaches: false);
      });

      testWidgets('when Ruddr opens, and Studio-PC then answers, '
          'then Search stands in the list, with nothing tapped.', (
        tester,
      ) async {
        standAndroid(tester);
        final runtimes = await openRuddr(tester, keep, anywhere);

        answers.complete();
        await untilThere(tester, chatRowOf('Search'));
        await tester.pump(motionLimit);
        final rows = inSight(chatRowOf('Search'));
        await closes(tester, runtimes);

        expect(rows, 1);
      }, variant: android);

      testWidgets(
        "when Search's Finished is tapped, which starts Ruddr, and Studio-PC then answers, "
        "then Search's chat stands at once as the list has it, with no Home before it.",
        (tester) async {
          standAndroid(
            tester,
            startedBy: keptOf(const CallItem(CallType.finished, ChatId(2))),
          );
          final runtimes = await openRuddr(tester, keep, anywhere);

          answers.complete();
          await untilThere(tester, find.byType(ChatScreen));
          final chat = find.byType(ChatScreen);
          final stands = (
            chat: inSight(chat),
            left: tester.getTopLeft(chat).dx,
            home: inSight(find.byType(Home)),
          );
          await closes(tester, runtimes);

          expect(stands, (chat: 1, left: 0.0, home: 0));
        },
        variant: android,
      );
    },
  );
}
