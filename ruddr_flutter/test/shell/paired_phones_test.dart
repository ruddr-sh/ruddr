import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/shell/paired_phones.dart';
import 'package:ruddr_flutter/src/widgets/wheel_glide.dart';

import '../support/app.dart' show drawingClock;
import '../support/ask_once.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pair_phone.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/templates.dart' show iconButtonSaying;
import '../support/unreached_head.dart' show serverGoes;

// The phones paired with this PC, under Pair a phone's code (S574; phone.md,
// *On your own Wi-Fi*; design page 102, 1 to 4): by their models, here now or
// when they were last here, each with its Unpair as the pointer rests on it,
// which asks once, in place.

/// The time the server and the window tell.
Clock halfPastTwo() => drawingClock(DateTime(2026, 12, 21, 14, 30));

/// A Pixel 9 last here a week before, and an iPhone here now.
final pixel = PairedPhone(
  id: 2,
  name: 'Pixel 9',
  here: false,
  lastHere: DateTime(2026, 12, 14, 18, 5),
);
const iPhone = PairedPhone(id: 3, name: 'iPhone', here: true);

/// This PC's network: its Wi-Fi's address.
final pcOnWiFi = TableNetwork([
  (address: '192.168.1.23', interface: 7),
], routed: 7);

/// A Mac's network: its Wi-Fi's address, which it calls the internet from.
const macOnWiFi = MacTable([
  (address: '192.168.1.23', name: 'en0', interface: 7),
], from: '192.168.1.23');

/// What [finder] finds in the list of phones.
Finder inPhones(Finder finder) =>
    find.descendant(of: find.byType(PairedPhones), matching: finder);

/// What the list scrolls in.
final listScroll = find.ancestor(
  of: find.byType(PairedPhones),
  matching: find.byType(GlideScrollView),
);

/// The words the list reads, in order; none while it lists none.
List<String> phonesWords(WidgetTester tester) => [
  for (final element in inPhones(find.byType(RichText)).evaluate())
    if ((element.widget as RichText).text.toPlainText() case final words
        when words.isNotEmpty)
      words,
];

/// Rests the pointer on the row of [name], and lets what shows on it come.
/// The panel never rests, its wait turning, so no motion is waited for to
/// its end.
Future<void> restOnPhone(WidgetTester tester, String name) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(inPhones(find.text(name))));
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Clicks [finder], and lets what it moves come to rest.
Future<void> click(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  late Clock clock;

  setUp(() => clock = halfPastTwo());

  testWidgets('Given this PC with no phone paired, '
      'when Pair a phone opens, '
      'then its panel lists none.', (tester) async {
    final backend = FakeBackend(chats: [ChatState.search], clock: clock);
    await startPairing(tester, backend, clock: clock, network: pcOnWiFi);

    await openPairPhone(tester);

    expect(phonesWords(tester), isEmpty);
  });

  testWidgets(
    'Given an Android phone paired and never here since, a Pixel 9 last here on December 14, a Galaxy S26 last here at 14:21 and an iPhone here now, at 14:30 on December 21, '
    'when Pair a phone opens, '
    'then its panel lists the iPhone here now, the Galaxy S26 last here 14:21, the Pixel 9 last here Dec 14, and the Android phone alone.',
    (tester) async {
      final backend = FakeBackend(chats: [ChatState.search], clock: clock)
        ..pairs([
          const PairedPhone(id: 1, name: 'Android phone', here: false),
          pixel,
          PairedPhone(
            id: 4,
            name: 'Galaxy S26',
            here: false,
            lastHere: DateTime(2026, 12, 21, 14, 21),
          ),
          iPhone,
        ]);
      await startPairing(tester, backend, clock: clock, network: pcOnWiFi);

      await openPairPhone(tester);

      expect(phonesWords(tester), [
        'Paired',
        'iPhone',
        'here now',
        'Galaxy S26',
        'last here 14:21',
        'Pixel 9',
        'last here Dec 14',
        'Android phone',
      ]);
    },
  );

  group(
    'Given a Pixel 9 last here on December 14 and an iPhone here now, paired with this PC, Pair a phone open,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: [ChatState.search], clock: clock)
          ..pairs([pixel, iPhone]);
      });

      Future<void> open(WidgetTester tester) async {
        await startPairing(tester, backend, clock: clock, network: pcOnWiFi);
        await openPairPhone(tester);
      }

      testWidgets('when the pointer rests on the Pixel 9, '
          'then its Unpair alone shows, fading in.', (tester) async {
        await open(tester);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);

        await mouse.moveTo(tester.getCenter(inPhones(find.text('Pixel 9'))));
        await tester.pump();
        final shown = await eachFrame(
          tester,
          motionLimit,
          () => drawnOpacityOf(tester, iconButtonSaying('Unpair Pixel 9')),
        );

        expect(
          {
            'midway': shown.any((each) => each > 0 && each < 1),
            'back': [
              for (final (index, each) in shown.indexed)
                if (index > 0 && each < shown[index - 1]) each,
            ],
            'whole': shown.last,
            'iPhone': iconButtonSaying('Unpair iPhone').evaluate().length,
          },
          {'midway': true, 'back': <double>[], 'whole': 1.0, 'iPhone': 0},
        );
      });

      testWidgets(
        "when the Pixel 9's Unpair is clicked, "
        'then it asks once, by its icon, whether to unpair it, the panel still open.',
        (tester) async {
          await open(tester);
          await restOnPhone(tester, 'Pixel 9');

          await click(tester, iconButtonSaying('Unpair Pixel 9'));

          final asked = tester.getRect(questionBox);
          final icon = tester.getRect(iconButtonSaying('Unpair Pixel 9'));
          expect(
            {
              'words': questionWords(tester),
              'byItsIcon': asked.right >= icon.left && asked.left < icon.left,
              'unpaired': backend.phonesUnpaired,
              'panel': pairPanel.evaluate().length,
            },
            {
              'words': [
                'Unpair Pixel 9?',
                "It can't reach Ruddr until it scans a new code.",
                'Cancel',
                'Unpair',
              ],
              'byItsIcon': true,
              'unpaired': <int>[],
              'panel': 1,
            },
          );
        },
      );

      testWidgets(
        "when the Pixel 9's Unpair is clicked, the server goes out of reach, and then Unpair, "
        "then the question stays and says This PC can't be reached, nothing asked of it (A570).",
        (tester) async {
          backend.machine = const Machine(vm: 'WSL');
          await open(tester);
          await restOnPhone(tester, 'Pixel 9');
          await click(tester, iconButtonSaying('Unpair Pixel 9'));
          await serverGoes(tester, backend, after: const Duration(hours: 1));

          await click(tester, inQuestion(find.text('Unpair')));

          expect(
            {'says': questionWords(tester)[2], 'asked': backend.phonesUnpaired},
            {'says': "This PC can't be reached", 'asked': <int>[]},
          );
        },
      );

      testWidgets("when the Pixel 9's Unpair is clicked, then Cancel, "
          'then the question goes, both phones still paired.', (tester) async {
        await open(tester);
        await restOnPhone(tester, 'Pixel 9');
        await click(tester, iconButtonSaying('Unpair Pixel 9'));

        await click(tester, inQuestion(find.text('Cancel')));

        expect(
          {
            'question': question.evaluate().length,
            'unpaired': backend.phonesUnpaired,
            'listed': phonesWords(tester),
          },
          {
            'question': 0,
            'unpaired': <int>[],
            'listed': [
              'Paired',
              'iPhone',
              'here now',
              'Pixel 9',
              'last here Dec 14',
            ],
          },
        );
      });

      testWidgets("when the Pixel 9's Unpair is clicked, then Esc is pressed, "
          'then the question alone goes, both phones still paired.', (
        tester,
      ) async {
        await open(tester);
        await restOnPhone(tester, 'Pixel 9');
        await click(tester, iconButtonSaying('Unpair Pixel 9'));

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.pump();

        expect(
          {
            'question': question.evaluate().length,
            'panel': pairPanel.evaluate().length,
            'unpaired': backend.phonesUnpaired,
          },
          {'question': 0, 'panel': 1, 'unpaired': <int>[]},
        );
      });

      testWidgets(
        "when the Pixel 9's Unpair is clicked, then Unpair in its question, "
        'then the Pixel 9 alone is unpaired, its row folding away and the iPhone listed still.',
        (tester) async {
          await open(tester);
          await restOnPhone(tester, 'Pixel 9');
          await click(tester, iconButtonSaying('Unpair Pixel 9'));
          final tall = tester.getSize(find.byType(PairedPhones)).height;

          await tester.tap(inQuestion(find.text('Unpair')));
          await tester.pump();
          final heights = await eachFrame(
            tester,
            motionLimit,
            () => tester.getSize(find.byType(PairedPhones)).height,
          );
          await tester.pump();

          expect(
            {
              'unpaired': backend.phonesUnpaired,
              'midway': heights.any(
                (each) => each < tall && each > heights.last,
              ),
              'shorter': heights.last < tall,
              'listed': phonesWords(tester),
            },
            {
              'unpaired': [2],
              'midway': true,
              'shorter': true,
              'listed': ['Paired', 'iPhone', 'here now'],
            },
          );
        },
      );

      testWidgets('when both are unpaired elsewhere, '
          'then the list folds away, the panel as it is with none paired.', (
        tester,
      ) async {
        await open(tester);

        backend.pairs([]);
        await tester.pump();
        final heights = await eachFrame(
          tester,
          motionLimit,
          () => tester.getSize(find.byType(PairedPhones)).height,
        );
        await tester.pump();

        expect(
          {
            'midway': heights.any((each) => each > 0 && each < heights.first),
            'last': heights.last,
            'listed': phonesWords(tester),
          },
          {'midway': true, 'last': 0.0, 'listed': <String>[]},
        );
      });
    },
  );

  group(
    'Given a Mac, a Pixel 9 last here on December 14 and an iPhone here now paired with it, Pair a phone open,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: [ChatState.search],
          clock: clock,
          machine: const Machine(name: 'studio', os: 'macOS 27'),
        )..pairs([pixel, iPhone]);
      });

      Future<void> open(WidgetTester tester) async {
        await startPairing(tester, backend, clock: clock, network: macOnWiFi);
        await openPairPhone(tester);
      }

      testWidgets(
        "when Can't scan? is clicked, "
        'then the QR turns over to its words, the list still the iPhone here now, then the Pixel 9 last here Dec 14.',
        (tester) async {
          await open(tester);

          await clickInPairPanel(tester, find.text("Can't scan?"));

          expect(
            {
              'turned': inPairPanel(find.text('Show the QR')).evaluate().length,
              'listed': phonesWords(tester),
            },
            {
              'turned': 1,
              'listed': [
                'Paired',
                'iPhone',
                'here now',
                'Pixel 9',
                'last here Dec 14',
              ],
            },
          );
        },
      );

      testWidgets("when the Pixel 9's Unpair is clicked, "
          "then it asks once whether to unpair it, in the PC's words.", (
        tester,
      ) async {
        await open(tester);
        await restOnPhone(tester, 'Pixel 9');

        await click(tester, iconButtonSaying('Unpair Pixel 9'));

        expect(questionWords(tester), [
          'Unpair Pixel 9?',
          "It can't reach Ruddr until it scans a new code.",
          'Cancel',
          'Unpair',
        ]);
      });

      testWidgets("when the Pixel 9's Unpair is clicked, then Cancel, "
          'then the question goes, both phones still paired.', (tester) async {
        await open(tester);
        await restOnPhone(tester, 'Pixel 9');
        await click(tester, iconButtonSaying('Unpair Pixel 9'));

        await click(tester, inQuestion(find.text('Cancel')));

        expect(
          {
            'question': question.evaluate().length,
            'unpaired': backend.phonesUnpaired,
            'listed': phonesWords(tester),
          },
          {
            'question': 0,
            'unpaired': <int>[],
            'listed': [
              'Paired',
              'iPhone',
              'here now',
              'Pixel 9',
              'last here Dec 14',
            ],
          },
        );
      });
    },
  );

  group('Given four phones paired with this PC, in a window 520 high,', () {
    /// Starts the app in that window, the four paired with its PC.
    Future<void> start(WidgetTester tester) async {
      setWindowSize(tester, const Size(1200, 520));
      final backend = FakeBackend(chats: [ChatState.search], clock: clock)
        ..pairs([
          iPhone,
          for (final (index, name) in const [
            'Pixel 9',
            'Galaxy S26',
            'Pixel 7a',
          ].indexed)
            PairedPhone(
              id: 10 + index,
              name: name,
              here: false,
              lastHere: DateTime(2026, 12, 14 - index, 18, 5),
            ),
        ]);
      await startPairing(tester, backend, clock: clock, network: pcOnWiFi);
    }

    testWidgets(
      'when Pair a phone opens, '
      'then its QR and Cancel stand whole in the window, the list between them.',
      (tester) async {
        await start(tester);

        await openPairPhone(tester);

        final window = Offset.zero & const Size(1200, 520);
        final code = tester.getRect(pairingQrCode);
        final list = tester.getRect(listScroll);
        final cancel = tester.getRect(inPairPanel(find.text('Cancel')));
        expect(
          {
            'whole': [
              code,
              cancel,
            ].every((each) => each.expandToInclude(window) == window),
            'between': code.bottom <= list.top && list.bottom <= cancel.top,
          },
          {'whole': true, 'between': true},
        );
      },
    );

    testWidgets(
      'when Pair a phone opens, and its list is scrolled to its end, '
      'then the last phone shows, its Unpair coming as the pointer rests on it.',
      (tester) async {
        await start(tester);
        await openPairPhone(tester);

        await tester.drag(listScroll, const Offset(0, -200));
        await tester.pump(motionLimit);
        await restOnPhone(tester, 'Pixel 7a');

        expect(
          {
            'last': find.text('Pixel 7a').hitTestable().evaluate().length,
            'unpair': iconButtonSaying(
              'Unpair Pixel 7a',
            ).hitTestable().evaluate().length,
          },
          {'last': 1, 'unpair': 1},
        );
      },
    );
  });
}
