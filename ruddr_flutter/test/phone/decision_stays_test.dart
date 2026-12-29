import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart' show CaptureWell;

import '../support/app.dart';
import '../support/decision_read.dart';
import '../support/motion.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// What you read of a decision on the phone stays under your eyes as its
// agent changes it (A567), on its question's page, where its options stand
// in brief over its thread, and on an option's own.

/// The option titled [title], on the page shown.
Finder titled(String title) => onDecision(find.text(title));

/// The first words of its agent's reply [number].
Finder replied(int number) =>
    onDecision(find.textContaining('Reply $number, 1:', findRichText: true));

/// The decision's question.
final question = onDecision(
  find.textContaining('How are the lamps', findRichText: true),
);

void main() {
  readsSemantics();

  group(
    'Given the decision on its screen on the phone, its question scrolled to its option C, By quay, its context two paragraphs long over its options and a long thread under them,',
    () {
      final read = lampsView(
        context: 2,
        a: 1,
        b: 1,
        c: 1,
        talk: [lampsReply(2, long: 12)],
      );
      late FakeBackend backend;

      setUp(() => backend = lampsBackend(read));

      Future<double> show(WidgetTester tester) async {
        await showPhoneDecision(tester, backend, lamps.id);
        await readAt(tester, titled(byQuay), under: 30);
        return tester.getTopLeft(titled(byQuay)).dy;
      }

      testWidgets('when its agent patches its context to eight paragraphs, '
          'then C stays where it stands, frame by frame.', (tester) async {
        final stood = await show(tester);

        await agentPatches(
          tester,
          backend,
          'ctx',
          from: read,
          view: lampsView(
            version: 2,
            context: 8,
            a: 1,
            b: 1,
            c: 1,
            talk: read.thread,
          ),
        );
        final tops = await topsOf(tester, titled(byQuay));

        expect(tops, allAt(stood));
      });

      testWidgets('when its agent replies at length in the thread under it, '
          'then C stays where it stands, frame by frame.', (tester) async {
        final stood = await show(tester);

        backend.tellView(
          lamps.id,
          read.copyWith(thread: [...read.thread, lampsReply(3, long: 6)]),
        );
        await deliver(tester);
        final tops = await topsOf(tester, titled(byQuay));

        expect(tops, allAt(stood));
      });

      testWidgets(
        'when you begin words in its box and its agent patches its context to eight paragraphs, '
        'then C stays where it stands, frame by frame.',
        (tester) async {
          await show(tester);
          await tester.enterText(decisionField, 'What of those that moved?');
          await settle(tester);
          final stood = tester.getTopLeft(titled(byQuay)).dy;

          await agentPatches(
            tester,
            backend,
            'ctx',
            from: read,
            view: lampsView(
              version: 2,
              context: 8,
              a: 1,
              b: 1,
              c: 1,
              talk: read.thread,
            ),
          );
          final tops = await topsOf(tester, titled(byQuay));

          expect(tops, allAt(stood));
        },
      );
    },
  );

  testWidgets(
    "Given the decision on its screen on the phone, its question scrolled until its options stand whole under its context's last lines, eight paragraphs long, "
    'when its agent patches its context to one paragraph, '
    'then its options stay where they stand, frame by frame.',
    (tester) async {
      final read = lampsView(
        context: 8,
        a: 1,
        b: 1,
        c: 1,
        talk: [lampsReply(2, long: 12)],
      );
      final backend = lampsBackend(read);
      await showPhoneDecision(tester, backend, lamps.id);
      await readAt(tester, titled(bySize), under: 120);
      final stood = tester.getTopLeft(titled(bySize)).dy;

      await agentPatches(
        tester,
        backend,
        'ctx',
        from: read,
        view: lampsView(
          version: 2,
          context: 1,
          a: 1,
          b: 1,
          c: 1,
          talk: read.thread,
        ),
      );
      final tops = await topsOf(tester, titled(bySize));

      expect(tops, allAt(stood));
    },
  );

  testWidgets(
    "Given the decision on its screen on the phone, its question 60 short of its foot, its agent's third reply the first whole in sight, "
    'when its agent patches its context from one paragraph to eight, '
    'then the reply stays where it stands, frame by frame.',
    (tester) async {
      final read = lampsView(
        context: 1,
        a: 1,
        b: 1,
        c: 1,
        talk: [lampsReply(2, long: 8), lampsReply(3, long: 3)],
      );
      final backend = lampsBackend(read);
      await showPhoneDecision(tester, backend, lamps.id);
      await readNearFoot(tester, replied(2), short: 60);
      final stood = tester.getTopLeft(replied(3)).dy;

      await agentPatches(
        tester,
        backend,
        'ctx',
        from: read,
        view: lampsView(
          version: 2,
          context: 8,
          a: 1,
          b: 1,
          c: 1,
          talk: read.thread,
        ),
      );
      final tops = await topsOf(tester, replied(3));

      expect(tops, allAt(stood));
    },
  );

  testWidgets(
    "Given the decision on its screen on the phone, its question scrolled to its foot, its agent's reply there, "
    'when its agent patches its context from one paragraph to eight, '
    'then it stays at its foot.',
    (tester) async {
      final read = lampsView(
        context: 1,
        a: 1,
        b: 1,
        c: 1,
        talk: [lampsReply(2, long: 12)],
      );
      final backend = lampsBackend(read);
      await showPhoneDecision(tester, backend, lamps.id);
      await readNearFoot(tester, titled(byQuay), short: 0);

      await agentPatches(
        tester,
        backend,
        'ctx',
        from: read,
        view: lampsView(
          version: 2,
          context: 8,
          a: 1,
          b: 1,
          c: 1,
          talk: read.thread,
        ),
      );
      await settle(tester);

      final (:position, view: _) = scrollOf(tester, titled(byQuay));
      expect(position.pixels, position.maxScrollExtent);
    },
  );

  group(
    'Given the decision on its screen on the phone, its question at its top, its context one paragraph long over its options,',
    () {
      final read = lampsView(context: 1, a: 1, b: 1, c: 1);
      late FakeBackend backend;

      setUp(() => backend = lampsBackend(read));

      Future<void> agentLengthensContext(WidgetTester tester) => agentPatches(
        tester,
        backend,
        'ctx',
        from: read,
        view: lampsView(version: 2, context: 5, a: 1, b: 1, c: 1),
      );

      testWidgets(
        'when its agent patches its context to five paragraphs under your finger on C, '
        'then C stays under your finger, frame by frame.',
        (tester) async {
          await showPhoneDecision(tester, backend, lamps.id);
          final stood = tester.getTopLeft(titled(byQuay)).dy;
          final finger = await tester.startGesture(
            tester.getCenter(titled(byQuay)),
          );
          addTearDown(finger.cancel);
          await tester.pump();

          await agentLengthensContext(tester);
          final tops = await topsOf(tester, titled(byQuay));

          expect(tops, allAt(stood));
        },
      );

      testWidgets(
        'when its agent patches its context to five paragraphs with no finger on it, '
        'then its question stays at the top.',
        (tester) async {
          await showPhoneDecision(tester, backend, lamps.id);
          final stood = tester.getTopLeft(question).dy;

          await agentLengthensContext(tester);
          final tops = await topsOf(tester, question);

          expect(tops, allAt(stood));
        },
      );
    },
  );

  group(
    'Given the decision on its screen on the phone, D, By colour, not there yet,',
    () {
      final read = lampsView(
        context: 1,
        a: 1,
        b: 1,
        c: 2,
        talk: [lampsReply(2, long: 2), lampsReply(3, long: 12)],
      );
      late FakeBackend backend;

      setUp(() => backend = lampsBackend(read));

      Future<void> agentAddsD(WidgetTester tester) => agentPatches(
        tester,
        backend,
        'D',
        from: read,
        view: lampsView(
          version: 2,
          context: 1,
          a: 1,
          b: 1,
          c: 2,
          d: 2,
          talk: read.thread,
        ),
      );

      testWidgets(
        'when its agent adds D over the reply you scrolled to in its thread, '
        'then the reply stays where it stands, frame by frame.',
        (tester) async {
          await showPhoneDecision(tester, backend, lamps.id);
          await readAt(tester, replied(2), under: 30);
          final stood = tester.getTopLeft(replied(2)).dy;

          await agentAddsD(tester);
          final tops = await topsOf(tester, replied(2));

          expect(tops, allAt(stood));
        },
      );

      testWidgets("when its agent adds D while you are on C's own page, "
          'then C stays on its page where it stands, frame by frame.', (
        tester,
      ) async {
        await showPhoneDecision(tester, backend, lamps.id);
        await swipeToOption(tester, pages: 3);
        final stood = tester.getTopLeft(titled(byQuay)).dy;

        await agentAddsD(tester);
        final tops = await topsOf(tester, titled(byQuay));

        expect(tops, allAt(stood));
      });
    },
  );

  group(
    "Given the decision on its screen on the phone, its question's page scrolled 300 into its context, twelve paragraphs long over its options,",
    () {
      final read = lampsView(context: 12, a: 1, b: 1, c: 1);
      late FakeBackend backend;

      setUp(() => backend = lampsBackend(read));

      Future<double> show(WidgetTester tester) async {
        await showPhoneDecision(tester, backend, lamps.id);
        await readAt(tester, question, under: -300);
        return tester.getTopLeft(question).dy;
      }

      testWidgets(
        'when its agent patches the context to four paragraphs, '
        'then its top stays where it stands, under the question, frame by frame.',
        (tester) async {
          final stood = await show(tester);

          await agentPatches(
            tester,
            backend,
            'ctx',
            from: read,
            view: lampsView(version: 2, context: 4, a: 1, b: 1, c: 1),
          );
          final tops = await topsOf(tester, question);

          expect(tops, allAt(stood));
        },
      );

      testWidgets(
        'when its agent patches the context to twenty paragraphs, '
        'then its top stays where it stands, under the question, frame by frame.',
        (tester) async {
          final stood = await show(tester);

          await agentPatches(
            tester,
            backend,
            'ctx',
            from: read,
            view: lampsView(version: 2, context: 20, a: 1, b: 1, c: 1),
          );
          final tops = await topsOf(tester, question);

          expect(tops, allAt(stood));
        },
      );
    },
  );

  group(
    "Given the decision on its screen on the phone, C's own page read 300 down, twenty paragraphs long,",
    () {
      final read = lampsView(context: 1, a: 1, b: 1, c: 20);
      late FakeBackend backend;

      setUp(() => backend = lampsBackend(read));

      Future<double> show(WidgetTester tester) async {
        await showPhoneDecision(tester, backend, lamps.id);
        await swipeToOption(tester, pages: 3);
        await readAt(tester, titled(byQuay), under: -300);
        return tester.getTopLeft(titled(byQuay)).dy;
      }

      Future<void> agentMakesC(WidgetTester tester, {required int long}) =>
          agentPatches(
            tester,
            backend,
            'C',
            from: read,
            view: lampsView(version: 2, context: 1, a: 1, b: 1, c: long),
          );

      testWidgets('when its agent patches C to twelve paragraphs, '
          "then C's top stays where it stands, frame by frame.", (
        tester,
      ) async {
        final stood = await show(tester);

        await agentMakesC(tester, long: 12);
        final tops = await topsOf(tester, titled(byQuay));

        expect(tops, allAt(stood));
      });

      testWidgets('when its agent patches C to thirty paragraphs, '
          "then C's top stays where it stands, frame by frame.", (
        tester,
      ) async {
        final stood = await show(tester);

        await agentMakesC(tester, long: 30);
        final tops = await topsOf(tester, titled(byQuay));

        expect(tops, allAt(stood));
      });

      testWidgets(
        'when its agent patches C to one paragraph, none of it left in sight there, '
        "then C's title glides down into sight, whole within motion.md's limit.",
        (tester) async {
          final stood = await show(tester);

          await agentMakesC(tester, long: 1);
          final tops = await topsOf(tester, titled(byQuay));

          final onItsWay = {
            for (final top in tops)
              if (top > stood && top < tops.last) top,
          };
          expect(
            [
              tops,
              onItsWay.length,
              tops[tops.length - 2],
              drawnShareOf(tester, titled(byQuay)),
            ],
            [
              [...tops]..sort(),
              greaterThan(1),
              tops.last,
              1,
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion, the decision on its screen on the phone, C's own page read 300 down, twenty paragraphs long, "
    'when its agent patches C to one paragraph, none of it left in sight there, '
    "then one frame shows C's title whole.",
    (tester) async {
      setReducedMotion(tester);
      final read = lampsView(context: 1, a: 1, b: 1, c: 20);
      final backend = lampsBackend(read);
      await showPhoneDecision(tester, backend, lamps.id);
      await swipeToOption(tester, pages: 3);
      await readAt(tester, titled(byQuay), under: -300);
      final stood = tester.getTopLeft(titled(byQuay)).dy;

      await agentPatches(
        tester,
        backend,
        'C',
        from: read,
        view: lampsView(version: 2, context: 1, a: 1, b: 1, c: 1),
      );
      final tops = await topsOf(tester, titled(byQuay));

      expect(
        [tops.toSet(), drawnShareOf(tester, titled(byQuay))],
        [
          {stood, tops.last},
          1,
        ],
      );
    },
  );

  testWidgets(
    "Given the decision on its screen on the phone, C's own page, its picture over its words, twenty paragraphs long and read 100 down, "
    'when its agent patches C to four paragraphs, '
    "then C's top stays where it stands, frame by frame.",
    (tester) async {
      const picture = 'c.home.412.light.png';
      DecisionView pictured({int version = 1, required int c}) => lampsView(
        version: version,
        context: 1,
        a: 1,
        b: 1,
        c: c,
      ).copyWith(captures: const [picture]);
      final read = pictured(c: 20);
      final backend = lampsBackend(read)
        ..setCapture(lamps.id, picture, phoneCaptureOf(picture));
      await showPhoneDecision(tester, backend, lamps.id);
      await swipeToOption(tester, pages: 3);
      await readAt(tester, titled(byQuay), under: -100);
      final stood = tester.getTopLeft(titled(byQuay)).dy;

      await agentPatches(
        tester,
        backend,
        'C',
        from: read,
        view: pictured(version: 2, c: 4),
      );
      final tops = await topsOf(tester, titled(byQuay));

      expect(tops, allAt(stood));
    },
  );

  group(
    "Given the decision on its screen on the phone, C's own page twenty paragraphs long, with no picture,",
    () {
      const picture = 'c.home.412.light.png';
      final read = lampsView(context: 1, a: 1, b: 1, c: 20);
      late FakeBackend backend;

      setUp(
        () =>
            backend = lampsBackend(read)
              ..setCapture(lamps.id, picture, phoneCaptureOf(picture)),
      );

      Future<void> show(WidgetTester tester) async {
        await showPhoneDecision(tester, backend, lamps.id);
        await swipeToOption(tester, pages: 3);
      }

      Future<void> agentGivesCItsPicture(
        WidgetTester tester, {
        required int long,
      }) => agentPatches(
        tester,
        backend,
        'C',
        from: read,
        view: lampsView(
          version: 2,
          context: 1,
          a: 1,
          b: 1,
          c: long,
        ).copyWith(captures: const [picture]),
      );

      final pictured = onDecision(find.byType(CaptureWell));

      testWidgets(
        'when its agent gives C its first picture as you read 300 down, '
        "then C's words stay where they stand under it, frame by frame.",
        (tester) async {
          await show(tester);
          await readAt(tester, titled(byQuay), under: -300);
          final stood = tester.getTopLeft(titled(byQuay)).dy;

          await agentGivesCItsPicture(tester, long: 20);
          final tops = await topsOf(tester, titled(byQuay));

          expect([tops, drawnShareOf(tester, pictured)], [allAt(stood), 1]);
        },
      );

      testWidgets(
        'when its agent gives C its first picture and cuts it to twelve paragraphs as you read 300 down, '
        "then C's words stay where they stand under it, frame by frame.",
        (tester) async {
          await show(tester);
          await readAt(tester, titled(byQuay), under: -300);
          final stood = tester.getTopLeft(titled(byQuay)).dy;

          await agentGivesCItsPicture(tester, long: 12);
          final tops = await topsOf(tester, titled(byQuay));

          expect([tops, drawnShareOf(tester, pictured)], [allAt(stood), 1]);
        },
      );

      testWidgets(
        'when its agent gives C its first picture as you read its last lines, '
        "then C's words stay where they stand under it, frame by frame.",
        (tester) async {
          await show(tester);
          await readNearFoot(tester, titled(byQuay), short: 4);
          final stood = tester.getTopLeft(titled(byQuay)).dy;

          await agentGivesCItsPicture(tester, long: 20);
          final tops = await topsOf(tester, titled(byQuay));

          expect([tops, drawnShareOf(tester, pictured)], [allAt(stood), 1]);
        },
      );

      testWidgets(
        'when its agent gives C its first picture as you stand at its top, '
        "then C's title stands whole under the picture.",
        (tester) async {
          await show(tester);

          await agentGivesCItsPicture(tester, long: 20);
          await settle(tester);

          expect(
            [
              drawnShareOf(tester, titled(byQuay)),
              tester.getTopLeft(titled(byQuay)).dy,
            ],
            [1, greaterThan(tester.getBottomLeft(pictured).dy)],
          );
        },
      );
    },
  );
}
