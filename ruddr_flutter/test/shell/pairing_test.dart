import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/machine_state.dart'
    show machineProvider;
import 'package:ruddr_flutter/src/shell/menu_toast.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart';
import 'package:ruddr_flutter/src/shell/out_of_reach.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/app.dart' show deliver;
import '../support/calls.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/wsl.dart';
import 'waits_for_test.dart' show statusBarGround;

/// The machine page's PC, its server in WSL inside Windows, which
/// Machine's head names This PC.
final thisPc = MachineDrawn.pc;

/// [text] on Home's foot on the phone.
Finder onPhoneFoot(String text) =>
    find.descendant(of: find.byType(MachineFoot), matching: find.text(text));

/// [text] on the toast of words alone.
Finder onMenuToast(String text) =>
    find.descendant(of: find.byType(MenuToastLayer), matching: find.text(text));

/// What the app shows of its pairing (S269; platform.md, *Answering as
/// you*; the pairing page's What you'd see): the feet say when another
/// holds this app's claim, and the phone when its code is on its way; the
/// phone says once that it paired, and pairs by the code its server pushes.
void main() {
  group(
    'Given the window on the desktop, its server answering, and another app holding its claim,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(machine: thisPc)..pairing.value = AppPairing.held;
      });

      testWidgets(
        'when it shows, then the foot is painted and says this app isn\'t paired, naming ruddr pairing reset, its figures as they are.',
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
              says:
                  "This app isn't paired · in your own terminal, run ruddr "
                  'pairing reset',
              ground: unreachedPaint(palette, palette.surface).ground,
              dimmed: false,
            ),
          );
        },
      );

      testWidgets(
        'when it shows, and pairs again, as after a reset, then the foot says nothing.',
        (tester) async {
          await showDesktop(tester, backend);

          backend.pairing.value = AppPairing.paired;
          await deliver(tester);

          expect(footSays(tester), isNull);
        },
      );
    },
  );

  testWidgets(
    'Given the window on the desktop, its server answering and hc\'s core not, and another app holding its claim, when it shows, then the foot says this app isn\'t paired first.',
    (tester) async {
      final backend = FakeBackend(
        machine: MachinePage.drawn.copyWith(coreAnswers: false),
      )..pairing.value = AppPairing.held;

      await showDesktop(tester, backend);

      expect(footSays(tester), startsWith("This app isn't paired"));
    },
  );

  group(
    'Given Home on the phone, waiting for the code its server pushes it,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(machine: thisPc)
          ..pairing.value = AppPairing.waiting;
      });

      testWidgets(
        'when it has waited as long as a wait holds before it shows, then its foot says it is pairing with This PC, beside Ruddr\'s working face.',
        (tester) async {
          await showPhone(tester, backend);

          await tester.pump(onItsWayAfter);

          expect(
            (
              line: onPhoneFoot('Pairing with This PC…').evaluate().length,
              face: find
                  .descendant(
                    of: find.byType(MachineFoot),
                    matching: find.byType(WaitFace),
                  )
                  .evaluate()
                  .length,
            ),
            (line: 1, face: 1),
          );
        },
      );

      testWidgets('when it has waited as long, then its foot names no reset.', (
        tester,
      ) async {
        await showPhone(tester, backend);

        await tester.pump(onItsWayAfter);

        expect(find.textContaining('ruddr pairing reset').evaluate(), isEmpty);
      });
    },
  );

  testWidgets(
    'Given Home on the phone, another app holding its claim, when it shows, then its foot says this app isn\'t paired, naming ruddr pairing reset.',
    (tester) async {
      final backend = FakeBackend(machine: thisPc)
        ..pairing.value = AppPairing.held;

      await showPhone(tester, backend);

      expect(
        (
          words: onPhoneFoot("This app isn't paired").evaluate().length,
          detail: onPhoneFoot(
            'in your own terminal, run ruddr pairing reset',
          ).evaluate().length,
        ),
        (words: 1, detail: 1),
      );
    },
  );

  group(
    'Given the phone with push and FCM\'s token fcm-1, waiting for its code,',
    () {
      late FakeBackend backend;
      late FakePush push;

      setUp(() {
        backend = FakeBackend(machine: thisPc)
          ..pairing.value = AppPairing.waiting;
        push = FakePush(first: 'fcm-1');
      });

      testWidgets('when the app starts, then it registers nothing.', (
        tester,
      ) async {
        await showPhone(
          tester,
          backend,
          overrides: [pushProvider.overrideWithValue(push)],
        );

        expect(backend.devices, isEmpty);
      });

      testWidgets(
        'when FCM brings the app in front the code C1, then it pairs with C1.',
        (tester) async {
          await showPhone(
            tester,
            backend,
            overrides: [pushProvider.overrideWithValue(push)],
          );

          push.pushCode('C1');
          await deliver(tester);

          expect(backend.pairedWith, ['C1']);
        },
      );

      testWidgets(
        'when FCM brings the app in front the code C1, then, paired, it registers fcm-1.',
        (tester) async {
          await showPhone(
            tester,
            backend,
            overrides: [pushProvider.overrideWithValue(push)],
          );

          push.pushCode('C1');
          await deliver(tester);

          expect(backend.devices, ['fcm-1']);
        },
      );

      testWidgets(
        'when FCM brings the app in front the code C1, then a toast says Paired with This PC.',
        (tester) async {
          await showPhone(
            tester,
            backend,
            overrides: [pushProvider.overrideWithValue(push)],
          );

          push.pushCode('C1');
          // The pairing reaches the window, then its toast does.
          await deliver(tester);
          await deliver(tester);

          expect(onMenuToast('Paired with This PC'), findsOneWidget);
        },
      );

      testWidgets(
        'when FCM brings the app in front the code C1, then it records that it showed the pairing toast.',
        (tester) async {
          await showPhone(
            tester,
            backend,
            overrides: [pushProvider.overrideWithValue(push)],
          );

          push.pushCode('C1');
          await deliver(tester);

          expect(backend.toldPaired, isTrue);
        },
      );
    },
  );

  testWidgets(
    'Given the phone with push, paired by its code behind the app and not told yet, when the app starts, then a toast says Paired with This PC.',
    (tester) async {
      final backend = FakeBackend(machine: thisPc)..toldPaired = false;

      await showPhone(
        tester,
        backend,
        overrides: [pushProvider.overrideWithValue(FakePush(first: 'fcm-1'))],
      );
      await deliver(tester);

      expect(onMenuToast('Paired with This PC'), findsOneWidget);
    },
  );

  testWidgets(
    'Given the phone with push, paired by its code behind the app and not told yet, when the app starts and its window goes while it notes you were told, then the note is written and nothing fails.',
    (tester) async {
      final noting = Completer<void>();
      final backend = FakeBackend(machine: thisPc)
        ..toldPaired = false
        ..noting = noting.future;
      await showPhone(
        tester,
        backend,
        overrides: [pushProvider.overrideWithValue(FakePush(first: 'fcm-1'))],
      );
      await deliver(tester);

      await tester.pumpWidget(const SizedBox());
      noting.complete();
      await tester.pump();

      expect(
        (told: backend.toldPaired, failed: tester.takeException()),
        (told: true, failed: null),
      );
    },
  );

  testWidgets(
    'Given the phone with push, paired by its code behind the app and not told yet, its machine not read yet, when the app starts and reads its machine, then a toast says Paired with This PC.',
    (tester) async {
      final machine = StreamController<Machine>();
      addTearDown(machine.close);
      final backend = FakeBackend(machine: thisPc)..toldPaired = false;
      await showPhone(
        tester,
        backend,
        overrides: [
          pushProvider.overrideWithValue(FakePush(first: 'fcm-1')),
          machineProvider.overrideWith((ref) => machine.stream),
        ],
      );

      machine.add(thisPc);
      // The machine reaches the window, then its toast does.
      await deliver(tester);
      await deliver(tester);

      expect(onMenuToast('Paired with This PC'), findsOneWidget);
    },
  );

  testWidgets(
    'Given the phone with push, paired and told before, when the app starts, then no toast says it paired.',
    (tester) async {
      final backend = FakeBackend(machine: thisPc);

      await showPhone(
        tester,
        backend,
        overrides: [pushProvider.overrideWithValue(FakePush(first: 'fcm-1'))],
      );
      await deliver(tester);

      expect(onMenuToast('Paired with This PC'), findsNothing);
    },
  );
}
