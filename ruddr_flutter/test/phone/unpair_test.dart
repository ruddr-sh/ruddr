import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart'
    show OutOfReach, Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show SheetSizes;

import '../support/ask_once.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/pair_with_pc.dart';
import '../support/system.dart';

// Unpair… on the phone (S574; phone.md, *On your own Wi-Fi*; design page
// 102, 5 to 7): beside the PC's name at Machine's head, it asks once, at the
// screen's centre over the whole screen dimmed, and ends this phone's own
// pairing, which goes back to Pair with your PC; a PC out of reach says so,
// and the phone stays paired.

/// Unpair… at Machine's head.
final unpairLink = inMachinePanel(find.text('Unpair…'));

/// Taps [finder], and lets what it moves come to rest.
Future<void> tapOnPhone(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// What stands of the phone: whether the question shows, whether Machine's
/// sheet does under it, how many times the phone asked to leave its PC, and
/// how it stands with it.
({bool asks, bool sheet, int leaves, AppPairing stand}) phoneNow(
  FakeBackend backend,
) => (
  asks: question.evaluate().isNotEmpty,
  sheet: machinePanel.evaluate().isNotEmpty,
  leaves: backend.leaves,
  stand: backend.pairing.value,
);

void main() {
  group("Given the phone paired with Studio-PC, Machine's sheet open,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: ChatState.atRest,
        machine: MachineDrawn.pc.copyWith(name: 'Studio-PC'),
      )..pairedPc.value = studioKept;
    });

    Future<void> openMachine(WidgetTester tester) async {
      await showPairingPhone(tester, backend, scanner: StillScanner());
      await openMachineSheet(tester);
    }

    testWidgets("when nothing is tapped in it, "
        "then Unpair… stands level with Studio-PC, at the head's end.", (
      tester,
    ) async {
      await openMachine(tester);

      final name = tester.getRect(
        inMachinePanel(find.textContaining('Studio-PC')),
      );
      final link = tester.getRect(unpairLink);
      final sheet = tester.getRect(machinePanel);
      expect(
        (
          level: (name.center.dy - link.center.dy).abs() < 2,
          after: link.left > name.left,
          atItsEnd:
              (sheet.right - link.right - SheetSizes.side * PhoneShell.zoom)
                  .abs() <
              1,
        ),
        (level: true, after: true, atItsEnd: true),
      );
    });

    testWidgets(
      'when Unpair… is tapped, '
      "then it asks whether to unpair from Studio-PC, at the screen's centre, over Machine's sheet, the phone still paired.",
      (tester) async {
        await openMachine(tester);

        await tapOnPhone(tester, unpairLink);

        expect(
          {
            'words': questionWords(tester),
            'centred': questionOffCentre(tester).distance < 1,
            'now': phoneNow(backend),
          },
          {
            'words': [
              'Unpair from Studio-PC?',
              "This phone can't reach it until you scan a new code there.",
              'Cancel',
              'Unpair',
            ],
            'centred': true,
            'now': (
              asks: true,
              sheet: true,
              leaves: 0,
              stand: AppPairing.paired,
            ),
          },
        );
      },
    );

    testWidgets(
      'when Unpair… is tapped, '
      'then the question fades in at the centre, growing at each frame to its size.',
      (tester) async {
        await openMachine(tester);

        await tester.tap(unpairLink);
        await tester.pump();
        final come = await eachFrame(
          tester,
          motionLimit,
          () => (
            opacity: drawnOpacityOf(tester, question),
            width: tester.getRect(questionBox).width,
          ),
        );

        expect(comes(come), (midway: true, back: false, whole: true));
      },
    );

    testWidgets('when Unpair… is tapped, then Cancel, '
        'then the question fades out, shrinking as it goes, as it came.', (
      tester,
    ) async {
      await openMachine(tester);
      await tapOnPhone(tester, unpairLink);
      final whole = tester.getRect(questionBox).width;

      await tester.tap(inQuestion(find.text('Cancel')));
      await tester.pump();
      final gone = await eachFrame(
        tester,
        midMotion,
        () => (
          opacity: drawnOpacityOf(tester, question),
          width: tester.getRect(questionBox).width,
        ),
      );

      expect(
        {
          'fades': gone.last.opacity < 1,
          'shrinks': gone.last.width < whole,
          'back': [
            for (final (index, each) in gone.indexed)
              if (index > 0 && each.opacity > gone[index - 1].opacity) each,
          ],
        },
        {
          'fades': true,
          'shrinks': true,
          'back': <({double opacity, double width})>[],
        },
      );
    });

    testWidgets('when Unpair… is tapped with animations off, '
        'then the question stands whole in the next frame.', (tester) async {
      setReducedMotion(tester);
      await openMachine(tester);

      await tester.tap(unpairLink);
      await tester.pump();
      await tester.pump();

      expect(drawnOpacityOf(tester, question), 1);
    });

    testWidgets(
      'when Unpair… is tapped, then Cancel, '
      "then the question goes, Machine's sheet still open, the phone still paired.",
      (tester) async {
        await openMachine(tester);
        await tapOnPhone(tester, unpairLink);

        await tapOnPhone(tester, inQuestion(find.text('Cancel')));

        expect(phoneNow(backend), (
          asks: false,
          sheet: true,
          leaves: 0,
          stand: AppPairing.paired,
        ));
      },
    );

    testWidgets(
      'when Unpair… is tapped, then Back, '
      "then the question goes, Machine's sheet still open, the phone still paired.",
      (tester) async {
        await openMachine(tester);
        await tapOnPhone(tester, unpairLink);

        await tester.binding.handlePopRoute();
        await settle(tester);

        expect(phoneNow(backend), (
          asks: false,
          sheet: true,
          leaves: 0,
          stand: AppPairing.paired,
        ));
      },
    );

    testWidgets(
      'when Unpair… is tapped, then the dimmed screen outside the question, '
      "then the question goes, Machine's sheet still open, the phone still paired.",
      (tester) async {
        await openMachine(tester);
        await tapOnPhone(tester, unpairLink);

        await tester.tapAt(
          tester.getRect(questionBox).bottomCenter + const Offset(0, 40),
        );
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.pump();

        expect(phoneNow(backend), (
          asks: false,
          sheet: true,
          leaves: 0,
          stand: AppPairing.paired,
        ));
      },
    );

    testWidgets(
      'when Unpair… is tapped, then Unpair, '
      'then Pair with your PC shows, naming Studio-PC, with nothing over it.',
      (tester) async {
        await openMachine(tester);
        await tapOnPhone(tester, unpairLink);

        await tester.tap(inQuestion(find.text('Unpair')));
        await settle(tester);

        expect(
          (
            now: phoneNow(backend),
            shows: find
                .byType(PairWithPcScreen)
                .hitTestable()
                .evaluate()
                .length,
            names: find.textContaining('On Studio-PC, ').evaluate().length,
          ),
          (
            now: (
              asks: false,
              sheet: false,
              leaves: 1,
              stand: AppPairing.unpaired,
            ),
            shows: 1,
            names: 1,
          ),
        );
      },
    );

    testWidgets(
      "when Studio-PC can't be reached, and Unpair… is tapped, then Unpair, "
      'then the question stays and says so, the phone still paired.',
      (tester) async {
        backend.leaveFails = const OutOfReach();
        await openMachine(tester);
        await tapOnPhone(tester, unpairLink);

        await tapOnPhone(tester, inQuestion(find.text('Unpair')));

        expect(
          {'words': questionWords(tester), 'now': phoneNow(backend)},
          {
            'words': [
              'Unpair from Studio-PC?',
              "This phone can't reach it until you scan a new code there.",
              "Studio-PC can't be reached",
              'Cancel',
              'Unpair',
            ],
            'now': (
              asks: true,
              sheet: true,
              leaves: 1,
              stand: AppPairing.paired,
            ),
          },
        );
      },
    );

    testWidgets(
      "when Studio-PC's server can't unpair one phone yet, and Unpair… is tapped, then Unpair, "
      'then the question stays with why, the phone still paired.',
      (tester) async {
        backend.leaveFails = const Refused(
          "This server can't unpair one phone yet",
        );
        await openMachine(tester);
        await tapOnPhone(tester, unpairLink);

        await tapOnPhone(tester, inQuestion(find.text('Unpair')));

        expect(
          (says: questionWords(tester)[2], stand: backend.pairing.value),
          (
            says: "This server can't unpair one phone yet",
            stand: AppPairing.paired,
          ),
        );
      },
    );

    testWidgets(
      'when Unpair… is tapped, then Unpair twice while Studio-PC has yet to answer, '
      'then it is asked once, the question waiting.',
      (tester) async {
        final answers = Completer<void>();
        backend.leaving = answers.future;
        await openMachine(tester);
        await tapOnPhone(tester, unpairLink);

        await tapOnPhone(tester, inQuestion(find.text('Unpair')));
        await tapOnPhone(tester, inQuestion(find.text('Unpair')));

        expect(phoneNow(backend), (
          asks: true,
          sheet: true,
          leaves: 1,
          stand: AppPairing.paired,
        ));
      },
    );

    group('and Unpair… tapped, then Unpair, Studio-PC having yet to answer,', () {
      /// Opens Machine and asks to unpair, Studio-PC answering once what
      /// this gives completes.
      Future<Completer<void>> asks(WidgetTester tester) async {
        final answers = Completer<void>();
        backend.leaving = answers.future;
        await openMachine(tester);
        await tapOnPhone(tester, unpairLink);
        await tapOnPhone(tester, inQuestion(find.text('Unpair')));
        return answers;
      }

      /// Has Studio-PC go out of reach, what it was asked, [answers],
      /// failing so.
      Future<void> goes(WidgetTester tester, Completer<void> answers) async {
        backend
          ..leaveFails = const OutOfReach()
          ..reach.value = ServerReach.lost(
            since: DateTime.utc(2026, 12, 21, 9),
          );
        answers.complete();
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.pump();
      }

      testWidgets(
        'when Studio-PC goes out of reach, '
        "then the question stays at the centre and says so, Machine's sheet gone from under it, the phone still paired.",
        (tester) async {
          final answers = await asks(tester);

          await goes(tester, answers);

          expect(
            {
              'words': questionWords(tester),
              'centred': questionOffCentre(tester).distance < 1,
              'now': phoneNow(backend),
            },
            {
              'words': [
                'Unpair from Studio-PC?',
                "This phone can't reach it until you scan a new code there.",
                "Studio-PC can't be reached",
                'Cancel',
                'Unpair',
              ],
              'centred': true,
              'now': (
                asks: true,
                sheet: false,
                leaves: 1,
                stand: AppPairing.paired,
              ),
            },
          );
        },
      );

      testWidgets(
        'when Studio-PC goes out of reach, comes back, and Unpair is tapped again, '
        'then Pair with your PC shows, with nothing over it.',
        (tester) async {
          final answers = await asks(tester);

          await goes(tester, answers);
          backend
            ..leaveFails = null
            ..reach.value = const ServerReach.reached();
          await tester.pump();

          await tester.tap(inQuestion(find.text('Unpair')));
          await settle(tester);

          expect(
            (
              now: phoneNow(backend),
              shows: find
                  .byType(PairWithPcScreen)
                  .hitTestable()
                  .evaluate()
                  .length,
            ),
            (
              now: (
                asks: false,
                sheet: false,
                leaves: 2,
                stand: AppPairing.unpaired,
              ),
              shows: 1,
            ),
          );
        },
      );
    });

    testWidgets('when its PC unpairs it, '
        "then Pair with your PC shows, Machine's sheet gone from over it.", (
      tester,
    ) async {
      await openMachine(tester);

      backend.pairing.value = AppPairing.unpaired;
      await settle(tester);

      expect(
        (
          shows: find.byType(PairWithPcScreen).hitTestable().evaluate().length,
          sheet: machinePanel.evaluate().length,
        ),
        (shows: 1, sheet: 0),
      );
    });
  });
}

/// How what was read at each frame [come]s: part of the way at some, never
/// back, and whole at the last, at its widest.
({bool midway, bool back, bool whole}) comes(
  List<({double opacity, double width})> come,
) => (
  midway: come.any((each) => each.opacity > 0 && each.opacity < 1),
  back: [
    for (final (index, each) in come.indexed)
      if (index > 0 &&
          (each.opacity < come[index - 1].opacity ||
              each.width < come[index - 1].width))
        each,
  ].isNotEmpty,
  whole: come.last.opacity == 1 && come.last.width > come.first.width,
);
