import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart' show RemoteMessage;
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/demo/demo_backend.dart';
import 'package:ruddr_flutter/src/demo/demo_world.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart' show PairedPc;
import 'package:ruddr_flutter/src/phone/chat_screen.dart' show ChatScreen;
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart' show DemoBand;
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/phone/phone_runtime.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart' show AgentValue;
import 'package:ruddr_flutter/src/shell/kept_at_start.dart';
import 'package:ruddr_flutter/src/shell/live_pages.dart' show livePagesProvider;
import 'package:ruddr_flutter/src/shell/message_text.dart'
    show launchLinkProvider;
import 'package:ruddr_flutter/src/shell/notifications_off.dart'
    show OffKept, OffLine;
import 'package:ruddr_flutter/src/shell/out_of_reach.dart' show PhoneFootAction;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart'
    show MenuItem, MenuPanel;
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart'
    show QuietScrollbar;
import 'package:ruddr_flutter/src/widgets/toggle_switch.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/android_notifications.dart';
import '../support/app.dart' show sendFromComposer, showChat, tapPlus;
import '../support/calls.dart';
import '../support/chat_filter.dart';
import '../support/fake_api.dart';
import '../support/firebase.dart';
import '../support/keychains.dart' show SlowKeychain;
import '../support/focus.dart' show chatRowOf;
import '../support/local_servers.dart';
import '../support/machine.dart' show onFoot;
import '../support/motion.dart';
import '../support/notifications_off.dart';
import '../support/pair_with_pc.dart';
import '../support/paired_runtime.dart';
import '../support/pc_tls.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/selection.dart' show inMenu, openToolbarRest;
import '../support/threads.dart' show iconNamed;
import '../shell/projects_rail_test.dart' show viewLink;
import 'thread_words_test.dart' show longPressWords;

// Try a demo, at Pair with your PC's foot (A391; stores-demo/p1 A to p3 A;
// design page 100; phone.md, *A demo*; A382's map, §4): it opens the demo
// in a root of its own, on the fake alone, Home rising on its made-up
// projects with the band at its foot; Leave goes back to Pair with your
// PC, in a fresh unpaired root; nothing it shows reaches outside the
// phone, opens a web page or keeps a file, and the handler behind the app
// drops what comes while it shows.

/// Try a demo, at Pair with your PC's foot.
Finder get tryDemo => find.text(
  '${PairWithPcScreen.noPcWords}${PairWithPcScreen.tryDemoLabel}',
  findRichText: true,
);

/// Pair with your PC's group: its mark, its words, Scan the code and Type
/// it instead.
Finder get pairingGroup => find
    .ancestor(of: find.text('Pair with your PC'), matching: find.byType(Column))
    .first;

/// Leave, on the demo's band.
Finder get leave => find.byWidgetPredicate(
  (widget) => widget is PhoneFootAction && widget.label == DemoBand.leaveLabel,
);

/// The phone's app over its roots, as [platform]'s phone, Android's
/// unless given, that holds no token launches it, [keep] its keychain, an
/// empty one unless given, its paired runtimes made with [starts], and each
/// root but the demo's starting from what [kept] reads, under [overrides]:
/// on Pair with your PC.
Future<PhoneRuntimes> openOnPairing(
  WidgetTester tester, {
  TargetPlatform platform = TargetPlatform.android,
  TokenKeep? keep,
  PairedStarts? starts,
  Future<List<Override>> Function()? kept,
  List<Override> overrides = const [],
}) async {
  final runtimes = await launchRoots(
    keep ?? MemoryTokens(),
    starts ?? startsOn(FakeApi()),
    platform: platform,
    kept: kept,
  );
  await showRoots(
    tester,
    runtimes,
    scanner: StillScanner(),
    overrides: overrides,
  );
  return runtimes;
}

/// Lets what a tap just moved in the demo come and end: the root it swaps
/// to, its first frame, then the motion that follows. The demo's chats at
/// work move for as long as they work, so nothing waits for Home to rest.
Future<void> letTheDemoMove(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Taps Try a demo, and lets Home rise.
Future<void> tryTheDemo(WidgetTester tester) async {
  await tester.tap(tryDemo);
  await letTheDemoMove(tester);
}

/// Taps Leave on the demo's band, lets Pair with your PC fade in and rest,
/// and the fresh root take the demo's place.
Future<void> leaveTheDemo(WidgetTester tester) async {
  await tester.tap(leave);
  await letTheDemoMove(tester);
  await tester.pump(Motion.full.long);
  await tester.pump();
  await tester.pump();
  await tester.pump();
}

/// Taps the open chat's Back, and lets Home come back.
Future<void> backToHome(WidgetTester tester) async {
  await tester.tap(
    find.descendant(of: find.byType(ChatScreen), matching: iconNamed('Back')),
  );
  await letTheDemoMove(tester);
}

/// The agents the open new chat's card offers, as its Agent row drops them
/// down.
List<String> agentsOffered(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(
    find.descendant(
      of: find.byType(MenuPanel),
      matching: find.byType(MenuItem),
    ),
  ))
    item.label,
];

/// Lets [beats] of the demo's beats pass, and what they bring draw.
Future<void> letBeats(WidgetTester tester, int beats) async {
  for (var beat = 0; beat < beats; beat++) {
    await tester.pump(DemoBackend.beat);
  }
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  group('Given an Android phone that holds no token, on Pair with your PC,', () {
    testWidgets(
      'when it shows, '
      'then Try a demo stands at its foot, under Scan the code and Type it instead, which stand in the screen\'s middle (stores-demo/p3 A).',
      (tester) async {
        await openOnPairing(tester);

        final screen = tester.getRect(find.byType(PairWithPcScreen));
        final group = tester.getRect(pairingGroup);
        final typeIt = tester.getRect(find.text('Type it instead'));
        final foot = tester.getRect(tryDemo);
        expect(
          (
            middle: (group.center.dy - screen.center.dy).abs() < 1,
            under: foot.top > typeIt.bottom,
            inside: screen.contains(foot.bottomCenter),
          ),
          (middle: true, under: true, inside: true),
        );
      },
    );

    testWidgets(
      'when Try a demo is tapped, '
      "then Home shows the demo's chats, its band at its foot saying This is a demo with made-up data, with Leave (stores-demo/p1 A).",
      (tester) async {
        await openOnPairing(tester);

        await tryTheDemo(tester);

        expect(
          (
            home: find.byType(Home).evaluate().length,
            chat: chatRowOf('Docs pass').evaluate().length,
            band: find.text(DemoBand.words).evaluate().length,
            leave: leave.evaluate().length,
          ),
          (home: 1, chat: 1, band: 1, leave: 1),
        );
      },
    );

    testWidgets(
      'when Try a demo is tapped, '
      "then the demo's root takes the unpaired one's place drawing the same frame.",
      (tester) async {
        final runtimes = await openOnPairing(tester);

        final before = await lastFrameBeforeTheSwap(
          tester,
          runtimes,
          () => tester.tap(tryDemo),
        );

        await expectLater(
          find.byType(PhoneRoots),
          matchesReferenceImage(before),
        );
      },
    );

    testWidgets('when Try a demo is tapped, '
        "then Home rises in Pair with your PC's place, as after a pairing.", (
      tester,
    ) async {
      await openOnPairing(tester);

      await tester.tap(tryDemo);
      await tester.pump();
      await tester.pump();
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getTopLeft(find.byType(Home)).dy;
      await tester.pump(motionLimit);
      await tester.pump();

      expect(midway, greaterThan(tester.getTopLeft(find.byType(Home)).dy));
    });
    testWidgets(
      'when the phone turns on its side, 640 by 320, '
      'then Try a demo stands under Type it instead, apart from them (stores-demo/p3 A).',
      (tester) async {
        await openOnPairing(tester);

        setWindowSize(tester, const Size(640, 320));
        await tester.pump();

        expect(
          tester.getRect(tryDemo).top,
          greaterThan(tester.getRect(find.text('Type it instead')).bottom),
        );
      },
    );

    testWidgets(
      'when Try a demo is tapped, and Scan the code on the frame where Pair with your PC still shows, '
      'then Home rises on the demo, which opens no Scan and makes no pairing (A382\'s map, §4).',
      (tester) async {
        final runtimes = await openOnPairing(tester);

        await tester.tap(tryDemo);
        await tester.pump();
        await tester.tap(find.text('Scan the code'));
        await letTheDemoMove(tester);

        expect(
          (
            home: find.byType(Home).evaluate().length,
            scan: find.byType(ScanScreen).evaluate().length,
            demo: runtimes.root.demo != null,
            runtime: runtimes.root.runtime,
          ),
          (home: 1, scan: 0, demo: true, runtime: null),
        );
      },
    );
  });

  testWidgets(
    'Given an Android phone that holds no token, on Pair with your PC, the phone on its side, 640 by 320, scrolled down to Try a demo, '
    'when Try a demo is tapped, '
    "then the demo's root takes the unpaired one's place drawing the same frame.",
    (tester) async {
      final runtimes = await openOnPairing(tester);
      setWindowSize(tester, const Size(640, 320));
      await tester.pump();
      await tester.drag(
        find.descendant(
          of: find.byType(PairWithPcScreen),
          matching: find.byType(Scrollable),
        ),
        const Offset(0, -225),
      );
      // Its thumb gone, as it goes a second after the scroll stops.
      await tester.pump(QuietScrollbar.stays);
      await settle(tester);

      final before = await lastFrameBeforeTheSwap(
        tester,
        runtimes,
        () => tester.tap(tryDemo),
      );

      await expectLater(find.byType(PhoneRoots), matchesReferenceImage(before));
    },
  );

  testWidgets(
    'Given an Android phone that holds no token, a pushed pairing code\'s claim answered behind the app, its token still being written to the keychain, '
    'when Try a demo opens Home and the keychain then ends its write, '
    "then the keychain holds no token, as the demo pairs nothing (A382's map, §4, row 4).",
    (tester) async {
      final keep = SlowKeychain();
      await tester.runAsync(keep.phoneKey);
      await openOnPairing(tester, keep: keep);
      final api = FakeApi()..claimAnswers.add('token-1');
      keep.holdingWrites = true;
      final behind = pairBehind('KTF4QX', api: api, keep: keep);
      await tester.pump();
      final write = keep.heldWrites.single;

      await tryTheDemo(tester);
      write.complete();
      await behind;

      expect(await keep.read(), isNull);
    },
  );

  testWidgets(
    "Given an Android phone that holds no token, on Pair with your PC, what the device keeps read only slowly as a pairing's root is made, "
    "when Scan the code is tapped, and Try a demo before the pairing's root is made, "
    "then the demo stays, and the pairing's root never takes its place (A382's map, §4).",
    (tester) async {
      final reading = Completer<List<Override>>();
      var reads = 0;
      final runtimes = await openOnPairing(
        tester,
        kept: () async => ++reads == 1
            ? const []
            : await reading.future.timeout(const Duration(minutes: 1)),
      );

      await tester.tap(find.text('Scan the code'));
      await tester.pump();
      await tryTheDemo(tester);
      final demo = runtimes.root;
      reading.complete(const []);
      await tester.idle();
      await letTheDemoMove(tester);

      expect(
        (
          same: identical(runtimes.root, demo),
          home: find.byType(Home).evaluate().length,
          scan: find.byType(ScanScreen).evaluate().length,
        ),
        (same: true, home: 1, scan: 0),
      );
    },
  );

  testWidgets(
    'Given an Android phone paired, on Home in its paired runtime\'s root, '
    'when its PC resets its pairing, and Try a demo is tapped as Pair with your PC comes in there, '
    "then Home rises on the demo's chats, with its band (stores-demo/p3 A).",
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      FakeAndroidNotifications(tester.binding.defaultBinaryMessenger);
      FakeFirebase(tester.binding.defaultBinaryMessenger);
      final api = FakeApi();
      final runtimes = await launchRoots(
        MemoryTokens('token-1'),
        startsOn(api),
      );
      await showRoots(tester, runtimes, scanner: StillScanner());
      api.pairingWatches.last.states.add(
        wire.PairingState(stand: wire.PairingStand.paired),
      );
      await settle(tester);

      api.pairingWatches.last.states.add(
        wire.PairingState(stand: wire.PairingStand.open),
      );
      // Pair with your PC comes in over Home, its paired root still
      // showing until it rests there.
      await tester.pump();
      await tester.pump();
      await tester.pump(midMotion);
      await tester.tap(tryDemo);
      await letTheDemoMove(tester);

      expect(
        (
          demo: runtimes.root.demo != null,
          chat: chatRowOf('Docs pass').evaluate().length,
          band: find.text(DemoBand.words).evaluate().length,
        ),
        (demo: true, chat: 1, band: 1),
      );
    },
  );

  testWidgets(
    'Given a reset phone whose pushed pairing code went to its PC as the app was behind, its claim waiting on the PC, '
    'when Try a demo opens Home and the PC then answers the claim, '
    "then the keychain holds no token, as the demo pairs nothing (A382's map, §4, row 4).",
    (tester) async {
      reachLoopback();
      FlutterSecureStorage.setMockInitialValues({});
      final keep = KeychainTokens();
      // Made where the claim's server runs, outside the test's clock, so
      // that what completes them reaches what waits on them there.
      late Completer<void> claimed;
      late Completer<Object?> answer;
      await tester.runAsync(() async {
        claimed = Completer<void>();
        answer = Completer<Object?>();
        final port = (await fakeRuddr(
          0,
          secure: testPcSecurity(),
          calls: {
            '/pairing/claimWithKeys': (arguments) {
              claimed.complete();
              return answer.future;
            },
          },
        )).port;
        // The claim ends as the test does, answered or not.
        addTearDown(() {
          if (!answer.isCompleted) answer.complete(null);
        });
        await keep.writePaired(
          'token-0',
          PairedPc(
            addresses: const ['127.0.0.1'],
            port: port,
            key: testPcKey,
            name: 'Studio-PC',
          ),
        );
        await keep.clear();
      });
      await openOnPairing(tester, keep: keep);
      late Future<void> behind;
      await tester.runAsync(() async {
        behind = onPushBehind(
          const RemoteMessage(data: {'type': 'pairing', 'code': 'KTF4QX'}),
        );
        await claimed.future.timeout(const Duration(seconds: 8));
      });

      await tryTheDemo(tester);
      final token = await tester.runAsync(() async {
        answer.complete(wire.PairingToken(token: 'token-1').toJson());
        await behind;
        return keep.read();
      });

      expect(token, isNull);
    },
  );

  testWidgets(
    'Given an Android phone that holds no token and keeps Studio-PC, as after its PC reset its pairing, '
    'when Try a demo is tapped on Pair with your PC, '
    "then the demo's root takes the unpaired one's place drawing the same frame, Studio-PC named as it was.",
    (tester) async {
      final runtimes = await openOnPairing(
        tester,
        keep: MemoryTokens(null, studioKept),
      );
      final named = find
          .textContaining('On Studio-PC,', findRichText: true)
          .evaluate()
          .length;

      final before = await lastFrameBeforeTheSwap(
        tester,
        runtimes,
        () => tester.tap(tryDemo),
      );

      expect(named, 1);
      await expectLater(find.byType(PhoneRoots), matchesReferenceImage(before));
    },
  );

  group('Given an Android phone that holds no token, in the demo,', () {
    testWidgets(
      "when Projects is tapped in Home's head, "
      'then its band stands at its foot there too, with Leave (stores-demo/p1 A).',
      (tester) async {
        await openOnPairing(tester);
        await tryTheDemo(tester);

        await tester.tap(viewLink('Projects'));
        await letTheDemoMove(tester);

        expect(
          (
            band: find.text(DemoBand.words).evaluate().length,
            leave: leave.evaluate().length,
          ),
          (band: 1, leave: 1),
        );
      },
    );

    testWidgets(
      "when a door of the app opens a link in the browser, as a review's GitHub does, "
      'then the toast says the demo opens no web pages, and the door hears that nothing opened.',
      (tester) async {
        await openOnPairing(tester);
        await tryTheDemo(tester);

        final opened =
            await ProviderScope.containerOf(
              tester.element(find.byType(Home)),
            ).read(launchLinkProvider)(
              Uri.parse('https://harbor.example/pull/12'),
              mode: LaunchMode.externalApplication,
            );
        await letTheDemoMove(tester);

        expect(
          (
            toast: find.text(demoOpensNoWebWords).evaluate().length,
            opened: opened,
          ),
          (toast: 1, opened: false),
        );
      },
    );

    testWidgets(
      'when Leave is tapped, '
      "then once Pair with your PC has come in a fresh unpaired root takes the demo's place drawing the same frame.",
      (tester) async {
        final runtimes = await openOnPairing(tester);
        await tryTheDemo(tester);

        final before = await lastFrameBeforeTheSwap(
          tester,
          runtimes,
          () => tester.tap(leave),
        );

        await expectLater(
          find.byType(PhoneRoots),
          matchesReferenceImage(before),
        );
      },
    );

    testWidgets('when Leave is tapped, '
        'then Pair with your PC fades in from above, as after a reset.', (
      tester,
    ) async {
      await openOnPairing(tester);
      await tryTheDemo(tester);

      await tester.tap(leave);
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getTopLeft(find.byType(PairWithPcScreen)).dy;
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        midway,
        lessThan(tester.getTopLeft(find.byType(PairWithPcScreen)).dy),
      );
    });

    testWidgets(
      'when Leave is tapped, '
      'then Pair with your PC shows, with Try a demo, in a root on no demo and no runtime, the handler behind the app told it shows no more.',
      (tester) async {
        final runtimes = await openOnPairing(tester);
        await tryTheDemo(tester);

        await leaveTheDemo(tester);

        expect(
          (
            pairing: find.byType(PairWithPcScreen).evaluate().length,
            tryDemo: tryDemo.evaluate().length,
            demo: runtimes.root.demo,
            runtime: runtimes.root.runtime,
            shows: DemoShows.now,
          ),
          (pairing: 1, tryDemo: 1, demo: null, runtime: null, shows: false),
        );
      },
    );

    testWidgets(
      'when Leave is tapped and the app launches again, '
      'then it opens on Pair with your PC, the keychain holding no token and no PC.',
      (tester) async {
        final keep = MemoryTokens();
        await openOnPairing(tester, keep: keep);
        await tryTheDemo(tester);
        await leaveTheDemo(tester);

        await openOnPairing(tester, keep: keep);

        expect(
          (
            pairing: find.byType(PairWithPcScreen).evaluate().length,
            token: await keep.read(),
            pc: keep.pc,
          ),
          (pairing: 1, token: null, pc: null),
        );
      },
    );

    testWidgets('when New chat is tapped and its card\'s Agent row opened, '
        'then it offers Claude and Codex alone.', (tester) async {
      await openOnPairing(tester);
      await tryTheDemo(tester);

      await tapPlus(tester);
      await letTheDemoMove(tester);
      await tester.tap(find.byType(AgentValue));
      await letTheDemoMove(tester);

      expect(agentsOffered(tester), ['Claude', 'Codex']);
    });
  });

  testWidgets(
    "Given an Android phone that holds no token, the device's Home choices kept in a file of its own, as the app's launch keeps it for each root, in the demo, "
    "when Home's Group by project is turned, its sheet closed with Back, and Leave tapped, "
    'then nothing was written to that file.',
    (tester) async {
      final rail = KeptRailChoices();
      await openOnPairing(tester, kept: KeptAtStart(railChoices: rail).read);
      await tryTheDemo(tester);

      await tester.tap(filterButton);
      await letTheDemoMove(tester);
      await tester.tap(
        find.descendant(of: filterPanel, matching: find.byType(ToggleSwitch)),
      );
      await letTheDemoMove(tester);
      await tester.binding.handlePopRoute();
      await letTheDemoMove(tester);
      await leaveTheDemo(tester);

      expect(rail.wroteAny, isFalse);
    },
  );

  testWidgets(
    "Given the demo on an Android phone where you refused Ruddr's notifications twice, Ruddr keeping that Home's foot says so, "
    'when its Search calls you at 14:36 with Ruddr away and you open it at 14:41, '
    "then the demo's foot says nothing of them (A599).",
    (tester) async {
      final kept = KeptOff(const OffKept(line: OffLine.said));
      final runtimes = await openOnPairing(
        tester,
        kept: KeptAtStart(notificationsOff: kept).read,
      );
      FakeAndroidNotifications(
        tester.binding.defaultBinaryMessenger,
        permission: AndroidPermission(refusals: 2),
      );
      await tryTheDemo(tester);

      await putAway(tester);
      await callsYou(
        tester,
        runtimes.root.demo!,
        DemoWorld.searchId,
        at: DateTime(2026, 11, 6, 14, 36),
      );
      await tester.pump(const Duration(minutes: 10));
      await comeBack(tester);
      await letTheDemoMove(tester);

      expect(
        onFoot(find.textContaining('Notifications', findRichText: true)),
        findsNothing,
      );
    },
  );

  group(
    'Given an Android phone that holds no token, in the demo, Search\'s chat open,',
    () {
      testWidgets(
        'when you send a link and tap it, '
        'then the toast says the demo opens no web pages, and no live page opens.',
        (tester) async {
          await openOnPairing(tester);
          await tryTheDemo(tester);
          await showChat(tester, DemoWorld.searchId);
          await sendFromComposer(
            tester,
            'See https://harbor.example/docs please',
          );
          await letBeats(tester, 3);

          await tester.tap(
            find
                .descendant(
                  of: find.byType(ChatScreen),
                  matching: find.textContaining(
                    'harbor.example',
                    findRichText: true,
                  ),
                )
                .last,
          );
          await letTheDemoMove(tester);

          expect(
            (
              toast: find.text(demoOpensNoWebWords).evaluate().length,
              pages: ProviderScope.containerOf(
                tester.element(find.byType(ChatScreen)),
              ).read(livePagesProvider).pages.isEmpty,
            ),
            (toast: 1, pages: true),
          );
        },
      );

      testWidgets(
        'when you select words in a message and tap Search, '
        'then the toast says the demo opens no web pages, and no live page opens.',
        (tester) async {
          await openOnPairing(tester);
          await tryTheDemo(tester);
          await showChat(tester, DemoWorld.searchId);
          await sendFromComposer(tester, 'How fast is the search box now?');
          await letBeats(tester, 3);

          await longPressWords(
            tester,
            find
                .descendant(
                  of: find.byType(ChatScreen),
                  matching: find.textContaining(
                    'the search box',
                    findRichText: true,
                  ),
                )
                .last,
            'search box',
          );
          await openToolbarRest(tester, waits: letTheDemoMove);
          await tester.tap(inMenu('Search'));
          await letTheDemoMove(tester);

          expect(
            (
              toast: find.text(demoOpensNoWebWords).evaluate().length,
              pages: ProviderScope.containerOf(
                tester.element(find.byType(ChatScreen)),
              ).read(livePagesProvider).pages.isEmpty,
            ),
            (toast: 1, pages: true),
          );
        },
      );
    },
  );

  group(
    'Given an Android phone that holds no token and keeps Studio-PC, as after its PC reset its pairing, in the demo,',
    () {
      late Outside outside;
      late FakeAndroidNotifications android;

      Future<void> intoTheDemo(WidgetTester tester) async {
        reachLoopback();
        final messenger = tester.binding.defaultBinaryMessenger;
        FlutterSecureStorage.setMockInitialValues({});
        AndroidFlutterLocalNotificationsPlugin.registerWith();
        android = FakeAndroidNotifications(messenger);
        outside = (await tester.runAsync(() => Outside.stand(messenger)))!;
        final keep = KeychainTokens();
        await tester.runAsync(() async {
          await keep.writePaired('token-1', outside.studio);
          await keep.clear();
        });
        await openOnPairing(tester, keep: keep);
        await tryTheDemo(tester);
      }

      testWidgets(
        'when FCM brings a pairing code while the app is behind, '
        'then the handler looks for no PC and keeps no token (A382\'s map, §4, row 4).',
        (tester) async {
          await intoTheDemo(tester);

          await tester.runAsync(
            () => onPushBehind(
              const RemoteMessage(data: {'type': 'pairing', 'code': 'KTF4QX'}),
            ),
          );

          expect(
            (
              looks: outside.looks,
              token: await tester.runAsync(() => KeychainTokens().read()),
            ),
            (looks: 0, token: null),
          );
        },
      );

      testWidgets(
        "when FCM brings Search's decision's own push while the app is behind, "
        'then no notification is posted (A382\'s map, §4, row 4).',
        (tester) async {
          await intoTheDemo(tester);

          await tester.runAsync(
            () async => onPushBehind(
              sealedPush({
                ...pushedAs(42, CallsPage.searchDecision.item).data,
                'heading': 'Search · Decision',
                'title': 'Search: empty state',
              }, await KeychainTokens().noteKey()),
            ),
          );

          expect(android.shown, isEmpty);
        },
      );
    },
  );

  testWidgets(
    'Given an Android phone that holds no token, the PC\'s ways in, FCM, Anywhere and the server\'s API each stood in for, '
    'when Try a demo is tapped, Search is sent a message and answers, Home comes back, and Leave is tapped, '
    'then nothing reached outside the phone (A382\'s map, §4).',
    (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      standNotifications(TargetPlatform.android, messenger);
      final outside = (await tester.runAsync(() => Outside.stand(messenger)))!;
      await openOnPairing(tester, starts: outside.starts);

      await tryTheDemo(tester);
      await showChat(tester, DemoWorld.searchId);
      await sendFromComposer(tester, 'Is search fast enough?');
      await letBeats(tester, 3);
      await backToHome(tester);
      await leaveTheDemo(tester);

      expect(outside.reached, Outside.nothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Given an iPhone that holds no token, the PC\'s ways in, FCM, Anywhere and the server\'s API each stood in for, '
    'when Try a demo is tapped, Search is sent a message and answers, Home comes back, and Leave is tapped, '
    'then nothing reached outside the phone (A382\'s map, §4).',
    (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      standNotifications(TargetPlatform.iOS, messenger);
      final outside = (await tester.runAsync(() => Outside.stand(messenger)))!;
      await openOnPairing(
        tester,
        platform: TargetPlatform.iOS,
        starts: outside.starts,
      );

      await tryTheDemo(tester);
      await showChat(tester, DemoWorld.searchId);
      await sendFromComposer(tester, 'Is search fast enough?');
      await letBeats(tester, 3);
      await backToHome(tester);
      await leaveTheDemo(tester);

      expect(outside.reached, Outside.nothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
