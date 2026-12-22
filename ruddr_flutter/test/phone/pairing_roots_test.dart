import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/local_network.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/phone/phone_runtime.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart';
import 'package:ruddr_flutter/src/shell/calls.dart';
import 'package:ruddr_flutter/src/shell/news.dart' show chatSeenProvider;
import 'package:ruddr_flutter/src/shell/thread_state.dart'
    show attentionsProvider;

import '../support/android_notifications.dart';
import '../support/fake_api.dart';
import '../support/firebase.dart';
import '../support/motion.dart';
import '../support/pair_with_pc.dart';
import '../support/paired_runtime.dart';
import '../support/semantics.dart';

// The phone's roots (A387): Scan or Type it opens a pairing's root in place
// of the unpaired one, a pairing left with nothing paired gives way to a
// fresh unpaired root once Scan has gone, and a reset to one once Pair
// with your PC has come in, each swap drawing the same frame either side;
// a pairing that works goes on in its own root, Home rising as Scan
// slides out.

/// The phone's ask of the Wi-Fi, answered once the test says.
final class HeldNetwork implements LocalNetwork {
  final answers = Completer<void>();

  @override
  Future<void> ask() => answers.future;
}

void main() {
  readsSemantics();

  testWidgets(
    'Given an Android phone that holds no token, '
    'when the app shows Pair with your PC, '
    'then its root runs none of the readers it keeps from the start: no Allow?s and stops kept, no chat\'s seen told and no calls watched (A382\'s map, §4, row 7).',
    (tester) async {
      final runtimes = await launchRoots(MemoryTokens(), startsOn(FakeApi()));

      await showRoots(tester, runtimes, scanner: StillScanner());

      final root = ProviderScope.containerOf(
        tester.element(find.byType(PhoneShell)),
      );
      expect(
        (
          attentions: root.read(attentionsProvider.exists),
          seen: root.read(chatSeenProvider.exists),
          calls: find.byType(Calls).evaluate().length,
        ),
        (attentions: false, seen: false, calls: 0),
      );
    },
  );

  testWidgets(
    'Given an Android phone that holds no token, Type it open in its pairing\'s root, an address typed, the phone still asking for the local network, '
    'when Back is tapped and the phone\'s ask is then answered, '
    'then nothing starts and nothing fails: no exception, and no pairing\'s watch.',
    (tester) async {
      final network = HeldNetwork();
      final api = FakeApi();
      final runtimes = await launchRoots(MemoryTokens(), startsOn(api));
      await showRoots(
        tester,
        runtimes,
        scanner: StillScanner(),
        network: network,
      );
      await tester.tap(find.text('Type it instead'));
      await settle(tester);
      await typeIn(tester, 'Address', '127.0.0.1:8744');

      await tester.tap(find.bySemanticsLabel('Back'));
      await settle(tester);
      network.answers.complete();
      await settle(tester);

      expect(
        (failed: tester.takeException(), watches: api.pairingWatches.length),
        (failed: null, watches: 0),
      );
    },
  );

  testWidgets(
    'Given an Android phone that holds no token, on Pair with your PC, '
    'when Scan the code is tapped, '
    'then the pairing\'s root takes the unpaired one\'s place drawing the same frame.',
    (tester) async {
      final runtimes = await launchRoots(MemoryTokens(), startsOn(FakeApi()));
      await showRoots(tester, runtimes, scanner: StillScanner());

      final before = await lastFrameBeforeTheSwap(
        tester,
        runtimes,
        () => tester.tap(find.text('Scan the code')),
      );

      await expectLater(find.byType(PhoneRoots), matchesReferenceImage(before));
    },
  );

  testWidgets(
    'Given an Android phone that holds no token, Scan open in its pairing\'s root, '
    'when Back is tapped, '
    'then once Scan has gone a fresh unpaired root takes its place drawing the same frame.',
    (tester) async {
      final runtimes = await launchRoots(MemoryTokens(), startsOn(FakeApi()));
      await showRoots(tester, runtimes, scanner: StillScanner());
      await tester.tap(find.text('Scan the code'));
      await settle(tester);

      final before = await lastFrameBeforeTheSwap(
        tester,
        runtimes,
        () => tester.tap(find.bySemanticsLabel('Back')),
      );

      await expectLater(find.byType(PhoneRoots), matchesReferenceImage(before));
    },
  );

  testWidgets(
    'Given an Android phone that holds no token, Scan open in its pairing\'s root, '
    'when the pairing works, its claim answering with its token and its watch saying paired, and Scan leaves, '
    'then Scan slides out as Home rises, in the same root, its runtime going on.',
    (tester) async {
      final api = FakeApi()..claimAnswers.add('token-1');
      final runtimes = await launchRoots(MemoryTokens(), startsOn(api));
      await showRoots(tester, runtimes, scanner: StillScanner());
      await tester.tap(find.text('Scan the code'));
      await settle(tester);
      final pairing = runtimes.root;
      final scanAt = tester.getTopLeft(find.byType(ScanScreen)).dx;

      // As a code pushed in front claims, which reaches no socket here.
      await pairing.backend.pairWith('KTF4QX');
      api.pairingWatches.last.states.add(
        wire.PairingState(stand: wire.PairingStand.paired),
      );
      await tester.pump();
      ProviderScope.containerOf(
        tester.element(find.byType(ScanScreen)),
      ).read(pairScreenProvider.notifier).leave();
      await tester.pump();
      await tester.pump(midMotion);
      final midway = (
        scan: tester.getTopLeft(find.byType(ScanScreen)).dx,
        home: tester.getTopLeft(find.byType(Home)).dy,
      );
      await settle(tester);

      expect(
        (
          scanSliding: midway.scan > scanAt,
          homeRising: midway.home > tester.getTopLeft(find.byType(Home)).dy,
          sameRoot: identical(runtimes.root, pairing),
          goesOn: !pairing.runtime!.ended,
        ),
        (scanSliding: true, homeRising: true, sameRoot: true, goesOn: true),
      );
    },
  );

  testWidgets(
    'Given an Android phone that holds no token, Back taken from Scan in its pairing\'s root, the unpaired root that takes its place still reading what the device keeps, '
    'when Scan the code, shown again, is tapped, and the read then ends, '
    'then Scan opens in a fresh pairing\'s root, its runtime going on.',
    (tester) async {
      final unpairedReads = Completer<List<Override>>();
      var reads = 0;
      final runtimes = await launchRoots(
        MemoryTokens(),
        startsOn(FakeApi()),
        // The launch's, Scan's, then Back's unpaired root's, held.
        kept: () async => ++reads == 3 ? unpairedReads.future : const [],
      );
      await showRoots(tester, runtimes, scanner: StillScanner());
      await tester.tap(find.text('Scan the code'));
      await settle(tester);
      final left = runtimes.root.runtime!;
      await tester.tap(find.bySemanticsLabel('Back'));
      await settle(tester);
      await tester.pump(motionLimit);
      await settle(tester);

      await tester.tap(find.text('Scan the code'));
      await tester.pump();
      unpairedReads.complete(const []);
      await settle(tester);

      expect(
        (
          scan: find.byType(ScanScreen).evaluate().length,
          fresh: !identical(runtimes.root.runtime, left),
          goesOn: runtimes.root.runtime?.ended,
        ),
        (scan: 1, fresh: true, goesOn: false),
      );
    },
  );

  testWidgets(
    'Given an Android phone paired, on Home in its paired runtime\'s root, '
    'when its PC resets its pairing, '
    'then once Pair with your PC has come in a fresh unpaired root takes its place drawing the same frame.',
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

      final before = await lastFrameBeforeTheSwap(
        tester,
        runtimes,
        () async => api.pairingWatches.last.states.add(
          wire.PairingState(stand: wire.PairingStand.open),
        ),
      );

      await expectLater(find.byType(PhoneRoots), matchesReferenceImage(before));
    },
  );
}
