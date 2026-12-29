import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart' show ProviderContainer;
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart' show newChatProvider;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/out_of_reach.dart' show unreachedPaint;
import 'package:ruddr_flutter/src/shell/pairing_state.dart'
    show appPairingProvider, pairHereProvider;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/app.dart' show deliver;
import '../backend/server_backend_test.dart' show backendOver;
import '../support/calls.dart' show containerOf;
import '../support/fake_api.dart';
import '../support/first_minutes.dart';
import '../support/fixtures.dart' show MadeUp;
import '../support/focus.dart' show chatRowOf;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/wsl.dart' show figuresDimmed, footSays;
import 'startup_test.dart' show clickOnFoot, loseServer, reachServer;
import 'waits_for_test.dart' show statusBarGround;

// An app on its server's own computer can always pair, with no terminal
// (A537; platform.md, *Answering as you*): where another app holds the
// computer's pairing, as after Ruddr is put in again there, a first start
// says so in Ruddr's stop, and any other window at its foot, each with Pair
// this app, one click. The list beside it says nothing until then, as
// nothing is read.

/// The stop's words where another app holds the pairing, on a PC.
const onThisPc = [
  'Ruddr is on this PC already',
  'Pair this app to go on with your chats.',
  'Pair this app',
];

final windows = TargetPlatformVariant.only(TargetPlatform.windows);

void main() {
  group(
    'Given Ruddr put in again on a Windows PC whose server holds a chat, Docs pass, and the pairing of the app before it,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = notAnsweringYet(chats: [MadeUp.docsPass])
          ..pairing.value = AppPairing.heldHere;
      });

      testWidgets(
        'when the window opens, '
        "then Ruddr's stop says Ruddr is on this PC already, with Pair this app to press.",
        (tester) async {
          await startFirst(tester, backend);
          await letItMove(tester);

          expect(firstSays(tester), onThisPc);
        },
        variant: windows,
      );

      testWidgets('when the window opens, '
          'then its foot says nothing of the pairing.', (tester) async {
        await startFirst(tester, backend);
        await letItMove(tester);

        expect(footSays(tester), isNull);
      }, variant: windows);

      testWidgets(
        'when the window has stood as long as a wait holds before it shows, '
        'then the list says neither that it reads your chats nor that there are none.',
        (tester) async {
          await startFirst(tester, backend);

          await tester.pump(onItsWayAfter);
          await letItMove(tester);

          expect(
            [
              find.textContaining('Reading your chats').evaluate().length,
              find.textContaining('No chats yet').evaluate().length,
            ],
            [0, 0],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when Pair this app is pressed, and the server is yet to answer, '
        "then Pairing… stands in the button's place.",
        (tester) async {
          final answer = Completer<void>();
          addTearDown(answer.complete);
          backend.claiming = answer.future;
          await startFirst(tester, backend);
          await letItMove(tester);

          await tester.tap(firstButton('Pair this app'));
          await letItMove(tester);

          expect(firstSays(tester), [...onThisPc.take(2), 'Pairing…']);
        },
        variant: windows,
      );

      testWidgets(
        "when Pair this app is pressed, and the server refuses it, Ruddr's server is updating., "
        'then the stop says so in its words, with Pair this app to press.',
        (tester) async {
          backend.pairingRefusal = "Ruddr's server is updating.";
          await startFirst(tester, backend);
          await letItMove(tester);

          await tester.tap(firstButton('Pair this app'));
          await letItMove(tester);

          expect(firstSays(tester), [
            'Ruddr is on this PC already',
            "Ruddr's server is updating.",
            'Pair this app',
          ]);
        },
        variant: windows,
      );

      testWidgets(
        'when Pair this app is pressed, and the server, paired with this app, lists its chats, '
        'then the window opens on them, the first minutes gone and no new chat open, and asks you to choose one.',
        (tester) async {
          await startFirst(tester, backend);
          await letItMove(tester);

          await tester.tap(firstButton('Pair this app'));
          await answerWith(tester, backend, readingWith());
          await letItMove(tester);

          expect(
            [
              chatRowOf('Docs pass').evaluate().length,
              firstMinutes.evaluate().length,
              containerOf(tester).read(newChatProvider),
              find.text('Choose a chat, or start a new one.').evaluate().length,
            ],
            [1, 0, null, 1],
          );
        },
        variant: windows,
      );

      testWidgets(
        'when its server is lost, '
        "then Ruddr's stop says it's setting up again, with nothing to press.",
        (tester) async {
          await startFirst(tester, backend);
          await letItMove(tester);

          await loseServer(tester, backend);
          await letItMove(tester);

          expect(firstSays(tester), [
            'Setting up Ruddr',
            'Its server, inside WSL. Then it looks for your agents.',
          ]);
        },
        variant: windows,
      );
    },
  );

  test(
    "Given the app's own pairing with its server, whose computer's pairing another app holds, "
    "when Pair this app is pressed, and the server gives it its token, its watch yet to say that it's paired, "
    'then the press is still on its way.',
    () async {
      final api = FakeApi();
      final backend = backendOver(api);
      await backend.startPairing(
        keep: MemoryTokens(),
        platform: TargetPlatform.windows,
        phone: false,
      );
      await pumpEventQueue();
      api.pairingWatches.last.states.add(
        wire.PairingState(stand: wire.PairingStand.held, pairsHere: true),
      );
      await pumpEventQueue();
      final window = ProviderContainer(
        overrides: [backendProvider.overrideWithValue(backend)],
      );
      addTearDown(window.dispose);
      window.listen(pairHereProvider, (_, _) {});
      api.claimAnswers.add('token-1');

      unawaited(window.read(pairHereProvider.notifier).pair());
      await pumpEventQueue();

      expect(
        (window.read(appPairingProvider), window.read(pairHereProvider)),
        (AppPairing.heldHere, (refused: null)),
      );
    },
  );

  testWidgets(
    'Given Ruddr put in again on a Mac whose server holds the pairing of the app before it, '
    'when the window opens, '
    "then Ruddr's stop says Ruddr is on this Mac already.",
    (tester) async {
      final backend = notAnsweringYet()..pairing.value = AppPairing.heldHere;

      await startFirst(tester, backend);
      await letItMove(tester);

      expect(firstSays(tester).first, 'Ruddr is on this Mac already');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  group(
    "Given the window on its server's own computer, past its first start, and another app holding the pairing,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(machine: MachineDrawn.pc)
          ..pairing.value = AppPairing.heldHere;
      });

      testWidgets(
        "when it shows, then the foot is painted and says this app isn't paired, with Pair this app, its figures as they are.",
        (tester) async {
          await showDesktop(tester, backend);

          final palette = Palette.of(tester.element(statusBar));
          expect(
            (
              says: footSays(tester),
              ground: statusBarGround(tester),
              dimmed: figuresDimmed(tester),
            ),
            (
              says: "This app isn't paired · Pair this app",
              ground: unreachedPaint(palette, palette.surface).ground,
              dimmed: false,
            ),
          );
        },
      );

      testWidgets(
        'when Pair this app is clicked at the foot, then this app is paired, and the foot says nothing.',
        (tester) async {
          await showDesktop(tester, backend);

          await clickOnFoot(tester, 'Pair this app');
          await deliver(tester);

          expect(
            (backend.pairing.value, footSays(tester)),
            (AppPairing.paired, null),
          );
        },
      );

      testWidgets(
        "when Pair this app is clicked at the foot, and the server refuses it, Ruddr's server is updating., then the foot says so in its words.",
        (tester) async {
          backend.pairingRefusal = "Ruddr's server is updating.";
          await showDesktop(tester, backend);

          await clickOnFoot(tester, 'Pair this app');
          await deliver(tester);

          expect(
            footSays(tester),
            "Couldn't pair this app · Ruddr's server is updating.",
          );
        },
      );

      testWidgets(
        'when the server refused it, and its words are clicked, then it is asked again.',
        (tester) async {
          backend.pairingRefusal = "Ruddr's server is updating.";
          await showDesktop(tester, backend);
          await clickOnFoot(tester, 'Pair this app');
          await deliver(tester);
          backend.pairingRefusal = null;

          await clickOnFoot(tester, "Couldn't pair this app");
          await deliver(tester);

          expect(
            (backend.pairing.value, footSays(tester)),
            (AppPairing.paired, null),
          );
        },
      );

      testWidgets(
        "when the server is lost and heard again, the machine read by no one, then the foot says this app isn't paired, with Pair this app.",
        (tester) async {
          backend.firstReading = Completer<void>().future;
          await showDesktop(tester, backend);

          await loseServer(tester, backend);
          await reachServer(tester, backend);

          expect(footSays(tester), "This app isn't paired · Pair this app");
        },
      );

      testWidgets(
        "when the window is as narrow as the phone's frame, its chats yet to be read, "
        "then its list doesn't say that it reads them.",
        (tester) async {
          backend.holdsChats = true;
          await showDesktop(tester, backend, window: const Size(500, 700));

          await tester.pump(onItsWayAfter);
          await letItMove(tester);

          expect(find.textContaining('Reading your chats').evaluate(), isEmpty);
        },
      );

      testWidgets(
        "when the window is narrowed to the phone's frame, then its foot offers Pair this app too.",
        (tester) async {
          await showDesktop(tester, backend, window: const Size(500, 700));

          expect(footSays(tester), "This app isn't paired · Pair this app");
        },
      );
    },
  );
}
