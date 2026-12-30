import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/phone_ways.dart' show PhoneMove;
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/shell/menu_toast.dart';

import '../support/android_notifications.dart';
import '../support/anywhere_ways.dart';
import '../support/fake_api.dart';
import '../support/local_servers.dart';
import '../support/motion.dart';
import '../support/pair_with_pc.dart' show StillScanner;
import '../support/paired_runtime.dart';
import '../support/pc_tls.dart';
import 'opens_at_once_test.dart'
    show StuckPush, android, closes, inSight, studioAt, untilSo, untilThere;

// A phone that holds its token asks for its list as its PC is found, before
// the PC said that it's paired (A616). Where it's paired no more, the PC's
// refusal of what it asked says nothing on the screen, and its word is taken
// as it comes.
void main() {
  group(
    'Given a phone paired with Studio-PC, which unpaired it while Ruddr was closed,',
    () {
      late MemoryTokens keep;
      late FakeApi api;

      setUp(() async {
        reachLoopback();
        final studio = await fakeRuddr(0, secure: testPcSecurity());
        keep = MemoryTokens('token-1', studioAt(studio.port));
        api = FakeApi();
      });

      testWidgets(
        'when Ruddr opens, and Studio-PC refuses its list, then says that the phone is paired no more, '
        "then Pair with your PC takes Home's place, with nothing said of the refusal.",
        (tester) async {
          AndroidFlutterLocalNotificationsPlugin.registerWith();
          FakeAndroidNotifications(tester.binding.defaultBinaryMessenger);
          final runtimes = await launchRoots(keep, (
            push: StuckPush.new,
            anywhere: (_) => StandInAnywhere(behind: 1, reaches: false),
            api: (_) => api,
            moves: () => const Stream<PhoneMove>.empty(),
          ));
          await showRoots(tester, runtimes, scanner: StillScanner());
          await untilSo(
            tester,
            () => api.paired,
            what: 'the look to find Studio-PC',
          );

          api.refuseList();
          await tester.pump();
          final homeFirst = inSight(find.byType(Home));
          api.pairingWatches.last.states.add(
            wire.PairingState(stand: wire.PairingStand.held),
          );
          await untilThere(tester, find.byType(PairWithPcScreen));
          await tester.pump(motionLimit);
          await tester.pump(motionLimit);
          final pairs = find.byType(PairWithPcScreen);
          final stands = (
            homeFirst: homeFirst,
            home: inSight(find.byType(Home)),
            pairs: inSight(pairs),
            said: ProviderScope.containerOf(
              tester.element(pairs),
            ).read(menuToastProvider)?.head,
          );
          await closes(tester, runtimes);

          expect(stands, (homeFirst: 1, home: 0, pairs: 1, said: null));
        },
        variant: android,
      );
    },
  );
}
