import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/bring_in_view.dart' show BringInView;
import 'package:ruddr_flutter/src/shell/mac_install.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart'
    show windowFrameProvider;

import '../support/app.dart' show FakeFrame, FrameCall;
import '../support/bring_in.dart' show BringInPage;
import '../support/calls.dart' show containerOf;
import '../support/desktop_roots.dart';
import '../support/first_minutes.dart';
import '../support/mac_install.dart';
import '../support/wsl.dart' show figuresDimmed, footSays;
import 'startup_test.dart' show loseServer;

// Opened on a Mac from anywhere but Applications, Ruddr offers to install
// itself before anything else (A408; startup.md, *The first minutes*;
// design page 107, *A Mac's first open*): Install, then the one in
// Applications opens and this one ends (mac_install_test.dart), or it says
// why it couldn't.

final mac = TargetPlatformVariant.only(TargetPlatform.macOS);

/// What the offer says, then what it offers to press.
const offered = [
  'Install Ruddr',
  'It goes into Applications and opens again from there.',
  'Install',
];

/// What the window was asked to do, in turn.
List<FrameCall> windowAsked(WidgetTester tester) =>
    (containerOf(tester).read(windowFrameProvider)! as FakeFrame).calls;

void main() {
  group(
    'Given Ruddr opened on a Mac from Downloads, its server not answering,',
    () {
      late FakeBackend backend;
      late HeldOffer offer;

      setUp(() {
        backend = notAnsweringYet();
        offer = HeldOffer();
      });

      testWidgets('when the window opens, '
          'then it offers to install itself.', (tester) async {
        await startFirst(
          tester,
          backend,
          overrides: [installOfferProvider.overrideWithValue(offer)],
        );

        expect(firstSays(tester), offered);
      }, variant: mac);

      testWidgets(
        'when the window opens, '
        "then its line stands with Ruddr the stop it's at, then An agent and Your first chat.",
        (tester) async {
          await startFirst(
            tester,
            backend,
            overrides: [installOfferProvider.overrideWithValue(offer)],
          );

          expect(lineStands(tester), [
            'Ruddr ●',
            'An agent',
            'Your first chat',
          ]);
        },
        variant: mac,
      );

      testWidgets('when its look for the server fails, '
          'then the foot says nothing of it, its figures as they are.', (
        tester,
      ) async {
        await startFirst(
          tester,
          backend,
          overrides: [installOfferProvider.overrideWithValue(offer)],
        );

        await loseServer(tester, backend);

        expect([footSays(tester), figuresDimmed(tester)], [null, false]);
      }, variant: mac);

      testWidgets('when Install is pressed, '
          "then it's installing, with nothing to press.", (tester) async {
        await startFirst(
          tester,
          backend,
          overrides: [installOfferProvider.overrideWithValue(offer)],
        );

        await tester.tap(firstButton('Install'));
        await tester.pump();

        expect(
          [firstSays(tester), offer.installs.length, windowAsked(tester)],
          [
            [...offered.take(2), 'Installing…'],
            1,
            isEmpty,
          ],
        );
      }, variant: mac);

      testWidgets('when Install is pressed and its install is done, '
          "then it's installing still, its window open, until the app ends.", (
        tester,
      ) async {
        await startFirst(
          tester,
          backend,
          overrides: [installOfferProvider.overrideWithValue(offer)],
        );

        await tester.tap(firstButton('Install'));
        offer.installs.single.complete();
        await tester.pump();

        expect(
          [firstSays(tester), windowAsked(tester)],
          [
            [...offered.take(2), 'Installing…'],
            isEmpty,
          ],
        );
      }, variant: mac);

      testWidgets('when Install is pressed and the disk is full, '
          'then it says so and offers to try again, the window still open.', (
        tester,
      ) async {
        await startFirst(
          tester,
          backend,
          overrides: [installOfferProvider.overrideWithValue(offer)],
        );

        await tester.tap(firstButton('Install'));
        offer.installs.single.completeError(
          const NotInstalled('No space left on device'),
        );
        await tester.pump();

        expect(
          [firstSays(tester), windowAsked(tester)],
          [
            [
              'Install Ruddr',
              "Ruddr couldn't be installed · No space left on device",
              'Try again',
            ],
            isEmpty,
          ],
        );
      }, variant: mac);

      testWidgets('when an install failed and Try again is pressed, '
          "then it's installing again, its failure gone.", (tester) async {
        await startFirst(
          tester,
          backend,
          overrides: [installOfferProvider.overrideWithValue(offer)],
        );
        await tester.tap(firstButton('Install'));
        offer.installs.single.completeError(
          const NotInstalled('No space left on device'),
        );
        await tester.pump();

        await tester.tap(firstButton('Try again'));
        await tester.pump();

        expect(
          [firstSays(tester), offer.installs.length],
          [
            [...offered.take(2), 'Installing…'],
            2,
          ],
        );
      }, variant: mac);
    },
  );

  group(
    'Given Ruddr opened on a Mac from Downloads, in the app that Try a demo opens over,',
    () {
      late HeldOffer offer;

      setUp(() => offer = HeldOffer());

      testWidgets('when the window opens, '
          'then it offers Try a demo beside Install.', (tester) async {
        await startFirstRoots(
          tester,
          notAnsweringYet(),
          overrides: [installOfferProvider.overrideWithValue(offer)],
        );

        expect(firstSays(tester), [...offered, 'Try a demo']);
      }, variant: mac);

      testWidgets('when Try a demo is clicked, '
          'then the demo shows, with no offer to install in it.', (
        tester,
      ) async {
        await startFirstRoots(
          tester,
          notAnsweringYet(),
          overrides: [installOfferProvider.overrideWithValue(offer)],
        );

        await tryTheDemo(tester);

        expect(
          (
            band: demoBand.evaluate().length,
            first: firstMinutes.evaluate().length,
          ),
          (band: 1, first: 0),
        );
      }, variant: mac);

      testWidgets(
        'when Install is pressed, Try a demo is clicked, the disk turns out full, and Leave is clicked, '
        'then it says so, and offers to try again beside Try a demo.',
        (tester) async {
          await startFirstRoots(
            tester,
            notAnsweringYet(),
            overrides: [installOfferProvider.overrideWithValue(offer)],
          );

          await tester.tap(firstButton('Install'));
          await tester.pump();
          await tryTheDemo(tester);
          offer.installs.single.completeError(
            const NotInstalled('No space left on device'),
          );
          await leaveTheDemo(tester);

          expect(firstSays(tester), [
            'Install Ruddr',
            "Ruddr couldn't be installed · No space left on device",
            'Try again',
            'Try a demo',
          ]);
        },
        variant: mac,
      );
    },
  );

  testWidgets(
    'Given Ruddr opened on a Mac from Downloads, its server running with an agent signed in and agents of yours running, '
    'when the window opens, '
    'then it offers to install itself, with your running agents left for after.',
    (tester) async {
      final backend = FakeBackend(
        described: FakeAgents.registry,
        found: BringInPage.found,
      )..machine = readingWith();
      await startFirst(
        tester,
        backend,
        later: true,
        overrides: [installOfferProvider.overrideWithValue(HeldOffer())],
      );
      await letItMove(tester);

      expect(
        [firstSays(tester), find.byType(BringInView).evaluate().length],
        [offered, 0],
      );
    },
    variant: mac,
  );
}
