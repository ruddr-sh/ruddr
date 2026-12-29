import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/decision_read.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/semantics.dart';

// What you read of a decision on the desktop stays under your eyes as its
// agent changes it (A567): the option the pointer rests on, else the first
// one whole in sight, once you scrolled; and at the thread's foot, the foot.

/// The option titled [title], in the panel's decision.
Finder titled(String title) => inPanel(find.text(title));

/// The first words of its agent's reply [number].
Finder replied(int number) =>
    inThread(find.textContaining('Reply $number, 1:', findRichText: true));

/// Makes the window as short as still holds whole what [what] is read in, a
/// little at a time.
Future<void> fitWindowTo(WidgetTester tester, Finder what) async {
  const step = 8.0;
  final width = tester.view.physicalSize.width;
  var height = 1200.0;
  setWindowSize(tester, Size(width, height));
  await settle(tester);
  while (scrollOf(tester, what).position.maxScrollExtent == 0) {
    height -= step;
    setWindowSize(tester, Size(width, height));
    await settle(tester);
  }
  setWindowSize(tester, Size(width, height + step));
  await settle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given the decision read in the side panel where C, By quay, stands whole under B's last lines, A six paragraphs long over them, "
    'when its agent patches A to one paragraph, '
    'then C stays where it stands, frame by frame.',
    (tester) async {
      final read = lampsView(
        context: 1,
        a: 6,
        b: 3,
        c: 3,
        talk: [lampsReply(2, long: 6)],
      );
      final backend = lampsBackend(read);
      await showDecision(tester, backend, lamps.id);
      await readAt(tester, titled(byQuay), under: 60);
      final stood = tester.getTopLeft(titled(byQuay)).dy;

      await agentPatches(
        tester,
        backend,
        'A',
        from: read,
        view: lampsView(
          version: 2,
          context: 1,
          a: 1,
          b: 3,
          c: 3,
          talk: read.thread,
        ),
      );
      final tops = await topsOf(tester, titled(byQuay));

      expect(tops, allAt(stood));
    },
  );

  testWidgets(
    "Given the decision read in the side panel where B, By name, stands whole under A's last lines, A one paragraph long, "
    'when its agent patches A to six paragraphs, '
    'then B stays where it stands, frame by frame.',
    (tester) async {
      final read = lampsView(
        context: 1,
        a: 1,
        b: 3,
        c: 3,
        talk: [lampsReply(2, long: 6)],
      );
      final backend = lampsBackend(read);
      await showDecision(tester, backend, lamps.id);
      await readAt(tester, titled(byName), under: 60);
      final stood = tester.getTopLeft(titled(byName)).dy;

      await agentPatches(
        tester,
        backend,
        'A',
        from: read,
        view: lampsView(
          version: 2,
          context: 1,
          a: 6,
          b: 3,
          c: 3,
          talk: read.thread,
        ),
      );
      final tops = await topsOf(tester, titled(byName));

      expect(tops, allAt(stood));
    },
  );

  testWidgets(
    "Given the decision read in the side panel where B, By name, stands whole at the view's top, C under it, "
    'when its agent patches C from one paragraph to six, '
    'then B stays where it stands, frame by frame.',
    (tester) async {
      final read = lampsView(
        context: 1,
        a: 3,
        b: 3,
        c: 1,
        talk: [lampsReply(2, long: 6)],
      );
      final backend = lampsBackend(read);
      await showDecision(tester, backend, lamps.id);
      await readAt(tester, titled(byName), under: 30);
      final stood = tester.getTopLeft(titled(byName)).dy;

      await agentPatches(
        tester,
        backend,
        'C',
        from: read,
        view: lampsView(
          version: 2,
          context: 1,
          a: 3,
          b: 3,
          c: 6,
          talk: read.thread,
        ),
      );
      final tops = await topsOf(tester, titled(byName));

      expect(tops, allAt(stood));
    },
  );

  testWidgets(
    "Given the decision read in the side panel where C, By quay, three paragraphs long, stands whole at the view's top, "
    'when its agent patches C itself to six, '
    "then C's top stays where it stands, frame by frame.",
    (tester) async {
      final read = lampsView(
        context: 1,
        a: 3,
        b: 3,
        c: 3,
        talk: [lampsReply(2, long: 6)],
      );
      final backend = lampsBackend(read);
      await showDecision(tester, backend, lamps.id);
      await readAt(tester, titled(byQuay), under: 30);
      final stood = tester.getTopLeft(titled(byQuay)).dy;

      await agentPatches(
        tester,
        backend,
        'C',
        from: read,
        view: lampsView(
          version: 2,
          context: 1,
          a: 3,
          b: 3,
          c: 6,
          talk: read.thread,
        ),
      );
      final tops = await topsOf(tester, titled(byQuay));

      expect(tops, allAt(stood));
    },
  );

  group(
    'Given the decision read in the side panel 60 short of its foot, C, By quay, four paragraphs long, the first whole in sight,',
    () {
      final read = lampsView(
        context: 1,
        a: 1,
        b: 3,
        c: 4,
        talk: [lampsReply(2, long: 2)],
      );
      late FakeBackend backend;

      setUp(() => backend = lampsBackend(read));

      Future<void> show(WidgetTester tester) async {
        await showDecision(tester, backend, lamps.id);
        await readNearFoot(tester, titled(byQuay), short: 60);
      }

      testWidgets('when its agent patches A from one paragraph to six, '
          'then C stays where it stands, frame by frame.', (tester) async {
        await show(tester);
        final stood = tester.getTopLeft(titled(byQuay)).dy;

        await agentPatches(
          tester,
          backend,
          'A',
          from: read,
          view: lampsView(
            version: 2,
            context: 1,
            a: 6,
            b: 3,
            c: 4,
            talk: read.thread,
          ),
        );
        final tops = await topsOf(tester, titled(byQuay));

        expect(tops, allAt(stood));
      });

      testWidgets('when its agent patches C itself to one paragraph, '
          "then C's top stays where it stands, frame by frame.", (
        tester,
      ) async {
        await show(tester);
        final stood = tester.getTopLeft(titled(byQuay)).dy;

        await agentPatches(
          tester,
          backend,
          'C',
          from: read,
          view: lampsView(
            version: 2,
            context: 1,
            a: 1,
            b: 3,
            c: 1,
            talk: read.thread,
          ),
        );
        final tops = await topsOf(tester, titled(byQuay));

        expect(tops, allAt(stood));
      });

      testWidgets(
        'when its agent patches C itself to one paragraph and you scroll up and back down, '
        "then the room it left under the thread is gone, the thread's end at the view's foot.",
        (tester) async {
          await show(tester);
          final (:position, :view) = scrollOf(tester, titled(byQuay));
          double underEnd() =>
              view.bottom -
              tester.getBottomLeft(inPanel(find.byType(DecisionThread))).dy;
          final short = position.maxScrollExtent - position.pixels;
          final atFoot = underEnd() + short;

          await agentPatches(
            tester,
            backend,
            'C',
            from: read,
            view: lampsView(
              version: 2,
              context: 1,
              a: 1,
              b: 3,
              c: 1,
              talk: read.thread,
            ),
          );
          await settle(tester);
          final left = underEnd();
          await tester.dragFrom(view.center, const Offset(0, 1000));
          await settle(tester);
          await tester.dragFrom(view.center, const Offset(0, -2000));
          await settle(tester);

          expect(
            [left, underEnd()],
            [greaterThan(atFoot), moreOrLessEquals(atFoot)],
          );
        },
      );
    },
  );

  testWidgets(
    "Given the decision scrolled to its foot in the side panel, its agent's last words there, "
    'when its agent patches A from one paragraph to six, '
    "then its agent's last words stay at the foot, frame by frame.",
    (tester) async {
      final read = lampsView(
        context: 1,
        a: 1,
        b: 3,
        c: 3,
        talk: [lampsReply(2, long: 1)],
      );
      final backend = lampsBackend(read);
      await showDecision(tester, backend, lamps.id);
      await readNearFoot(tester, titled(byQuay), short: 0);
      final (:position, view: _) = scrollOf(tester, titled(byQuay));
      final fromFoot = <double>[];

      await agentPatches(
        tester,
        backend,
        'A',
        from: read,
        view: lampsView(
          version: 2,
          context: 1,
          a: 6,
          b: 3,
          c: 3,
          talk: read.thread,
        ),
      );
      fromFoot.add(position.maxScrollExtent - position.pixels);
      await settle(tester);
      fromFoot.add(position.maxScrollExtent - position.pixels);

      expect(fromFoot, allAt(0));
    },
  );

  testWidgets(
    "Given the decision read in the side panel where C, By quay, stands whole at the view's top, "
    'when its agent adds D, By colour, after it and patches A to six paragraphs in one version, '
    'then C stays where it stands, frame by frame.',
    (tester) async {
      final read = lampsView(
        context: 1,
        a: 1,
        b: 3,
        c: 3,
        talk: [lampsReply(2, long: 6)],
      );
      final backend = lampsBackend(read);
      await showDecision(tester, backend, lamps.id);
      await readAt(tester, titled(byQuay), under: 30);
      final stood = tester.getTopLeft(titled(byQuay)).dy;

      await agentPatches(
        tester,
        backend,
        'D',
        from: read,
        view: lampsView(
          version: 2,
          context: 1,
          a: 6,
          b: 3,
          c: 3,
          d: 2,
          talk: read.thread,
        ),
      );
      final tops = await topsOf(tester, titled(byQuay));

      expect(tops, allAt(stood));
    },
  );

  testWidgets(
    "Given its agent's second reply in its thread read in the side panel, D, By colour, not there yet, "
    'when its agent adds D over the thread, '
    'then the reply stays where it stands, frame by frame.',
    (tester) async {
      final read = lampsView(
        context: 1,
        a: 1,
        b: 3,
        c: 3,
        talk: [
          lampsReply(2, long: 1),
          lampsReply(3, long: 2),
          lampsReply(4, long: 6),
        ],
      );
      final backend = lampsBackend(read);
      await showDecision(tester, backend, lamps.id);
      await readAt(tester, replied(3), under: 30);
      final stood = tester.getTopLeft(replied(3)).dy;

      await agentPatches(
        tester,
        backend,
        'D',
        from: read,
        view: lampsView(
          version: 2,
          context: 1,
          a: 1,
          b: 3,
          c: 3,
          d: 2,
          talk: read.thread,
        ),
      );
      final tops = await topsOf(tester, replied(3));

      expect(tops, allAt(stood));
    },
  );

  testWidgets(
    "Given the decision read in the side panel where C, By quay, stands whole at the view's top over its thread, "
    'when its agent replies at length in the thread, '
    'then C stays where it stands, frame by frame.',
    (tester) async {
      final read = lampsView(
        context: 1,
        a: 1,
        b: 3,
        c: 3,
        talk: [lampsReply(2, long: 6)],
      );
      final backend = lampsBackend(read);
      await showDecision(tester, backend, lamps.id);
      await readAt(tester, titled(byQuay), under: 30);
      final stood = tester.getTopLeft(titled(byQuay)).dy;

      backend.tellView(
        lamps.id,
        read.copyWith(thread: [...read.thread, lampsReply(3, long: 4)]),
      );
      await deliver(tester);
      final tops = await topsOf(tester, titled(byQuay));

      expect(tops, allAt(stood));
    },
  );

  testWidgets(
    "Given words begun in the box at the side panel's foot, the decision over it read where C, By quay, stands whole at the view's top, "
    'when its agent patches A from one paragraph to six, '
    'then C and the box stay where they stand.',
    (tester) async {
      final read = lampsView(
        context: 1,
        a: 1,
        b: 3,
        c: 3,
        talk: [lampsReply(2, long: 6)],
      );
      final backend = lampsBackend(read);
      await showDecision(tester, backend, lamps.id);
      await writeInDecision(tester, 'What of the lamps that moved?');
      await readAt(tester, titled(byQuay), under: 30);
      (double, double) stands() => (
        tester.getTopLeft(titled(byQuay)).dy,
        tester.getTopLeft(decisionWords).dy,
      );
      final stood = stands();

      await agentPatches(
        tester,
        backend,
        'A',
        from: read,
        view: lampsView(
          version: 2,
          context: 1,
          a: 6,
          b: 3,
          c: 3,
          talk: read.thread,
        ),
      );
      await settle(tester);

      expect(stands(), stood);
    },
  );

  group(
    'Given the decision open at its top in the side panel, A one paragraph long over B and C,',
    () {
      final read = lampsView(context: 1, a: 1, b: 1, c: 1);
      late FakeBackend backend;

      setUp(() => backend = lampsBackend(read));

      Future<void> agentLengthensA(WidgetTester tester) => agentPatches(
        tester,
        backend,
        'A',
        from: read,
        view: lampsView(version: 2, context: 1, a: 6, b: 1, c: 1),
      );

      testWidgets(
        'when its agent patches A to six paragraphs, the pointer nowhere on it, '
        'then its question stays at the top.',
        (tester) async {
          await showDecision(tester, backend, lamps.id);
          final question = inPanel(
            find.textContaining('How are the lamps', findRichText: true),
          );
          final stood = tester.getTopLeft(question).dy;

          await agentLengthensA(tester);
          final tops = await topsOf(tester, question);

          expect(tops, allAt(stood));
        },
      );

      testWidgets(
        'when its agent replies in its thread at more length than the panel holds, '
        "then the reply's end is in sight.",
        (tester) async {
          await showDecision(tester, backend, lamps.id);

          backend.tellView(
            lamps.id,
            read.copyWith(thread: [lampsReply(2, long: 12)]),
          );
          await deliver(tester);
          await settle(tester);

          final end = inThread(
            find.textContaining('Reply 2, 12:', findRichText: true),
          );
          expect(drawnShareOf(tester, end), 1);
        },
      );

      testWidgets(
        'when its agent patches A to six paragraphs, the pointer at rest on C, '
        'then C stays under the pointer, frame by frame.',
        (tester) async {
          await showDecision(tester, backend, lamps.id);
          final stood = tester.getTopLeft(titled(byQuay)).dy;
          final mouse = await mouseIn(tester);
          await mouse.moveTo(tester.getCenter(titled(byQuay)));
          await settle(tester);

          await agentLengthensA(tester);
          final tops = await topsOf(tester, titled(byQuay));

          expect(tops, allAt(stood));
        },
      );

      testWidgets(
        'when its agent replies in its thread at more length than the panel holds, the pointer at rest on C, '
        'then C stays under the pointer, frame by frame.',
        (tester) async {
          await showDecision(tester, backend, lamps.id);
          final stood = tester.getTopLeft(titled(byQuay)).dy;
          final mouse = await mouseIn(tester);
          await mouse.moveTo(tester.getCenter(titled(byQuay)));
          await settle(tester);

          backend.tellView(
            lamps.id,
            read.copyWith(thread: [lampsReply(2, long: 12)]),
          );
          await deliver(tester);
          final tops = await topsOf(tester, titled(byQuay));

          expect(tops, allAt(stood));
        },
      );

      testWidgets(
        'when your answer comes from your other device, the pointer at rest on C, '
        'then C stays under the pointer, frame by frame.',
        (tester) async {
          await showDecision(tester, backend, lamps.id);
          final stood = tester.getTopLeft(titled(byQuay)).dy;
          final mouse = await mouseIn(tester);
          await mouse.moveTo(tester.getCenter(titled(byQuay)));
          await settle(tester);

          answeredElsewhere(backend, read, 'C');
          await deliver(tester);
          final tops = await topsOf(tester, titled(byQuay));

          expect(tops, allAt(stood));
        },
      );
    },
  );

  testWidgets(
    'Given the decision and a reply in its thread whole in the side panel, its window as short as holds them so, the pointer at rest on C, '
    'when you send a note and the server has yet to take it, '
    'then your note is whole in sight at its foot.',
    (tester) async {
      const note = 'Which quay comes first?';
      final backend = lampsBackend(
        lampsView(context: 1, a: 1, b: 1, c: 1, talk: [lampsReply(2, long: 1)]),
      );
      holdAnswers(backend);
      await showDecision(tester, backend, lamps.id);
      await fitWindowTo(tester, titled(byQuay));
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(titled(byQuay)));
      await settle(tester);

      await writeInDecision(tester, note);
      await clickFoot(tester, 'Send');
      await settle(tester);

      final sent = inThread(find.text(note, findRichText: true));
      expect(drawnShareOf(tester, sent), 1);
    },
  );

  testWidgets(
    'Given your answer of C to the decision on its way, the panel gone on to P10 and the decision opened again from there, at its top, the pointer at rest on C, '
    'when the server takes your answer, '
    'then the band that says you answered C shows whole over its question.',
    (tester) async {
      final backend = DecisionsPage.backend(
        decisions: [lamps, DecisionsPage.p10],
        views: {lamps.id: lampsView(context: 1, a: 1, b: 1, c: 1)},
      );
      final held = holdAnswers(backend);
      await showDecision(tester, backend, lamps.id);
      await tester.tap(titled(byQuay));
      await settle(tester);
      await clickFoot(tester, 'Answer C');
      await settle(tester);
      await tester.tap(inPanel(find.text('Open P8')));
      await settle(tester);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(titled(byQuay)));

      held.complete();
      await deliver(tester);
      await settle(tester);

      final band = inPanel(find.textContaining('You answered C'));
      expect(drawnShareOf(tester, band), 1);
    },
  );

  testWidgets(
    'Given the decision read in the side panel, B, By name, whole at the top and the pointer at rest on C under it, '
    'when its agent patches B from one paragraph to four, '
    'then C stays under the pointer, frame by frame.',
    (tester) async {
      final read = lampsView(
        context: 1,
        a: 3,
        b: 1,
        c: 3,
        talk: [lampsReply(2, long: 6)],
      );
      final backend = lampsBackend(read);
      await showDecision(tester, backend, lamps.id);
      await readAt(tester, titled(byName), under: 30);
      final stood = tester.getTopLeft(titled(byQuay)).dy;
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(titled(byQuay)));
      await settle(tester);

      await agentPatches(
        tester,
        backend,
        'B',
        from: read,
        view: lampsView(
          version: 2,
          context: 1,
          a: 3,
          b: 4,
          c: 3,
          talk: read.thread,
        ),
      );
      final tops = await topsOf(tester, titled(byQuay));

      expect(tops, allAt(stood));
    },
  );

  testWidgets(
    'Given C, By quay, twenty paragraphs long, read far down in the side panel, its head out of sight and a long thread under it, '
    'when its agent patches C to one paragraph, none of it left in sight there, '
    "then C's title stands whole at the view's top.",
    (tester) async {
      final read = lampsView(
        context: 1,
        a: 1,
        b: 1,
        c: 20,
        talk: [lampsReply(2, long: 12)],
      );
      final backend = lampsBackend(read);
      await showDecision(tester, backend, lamps.id);
      await readAt(tester, titled(byQuay), under: -400);

      await agentPatches(
        tester,
        backend,
        'C',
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
      await settle(tester);

      expect(
        [
          drawnShareOf(tester, titled(byQuay)),
          drawnShareOf(tester, titled(byName)),
        ],
        [1, 0],
      );
    },
  );

  testWidgets(
    'Given the decision expanded over a window 520 high, scrolled to its options side by side, '
    'when its agent patches its context from one paragraph to four, '
    'then its options stay where they stand, frame by frame.',
    (tester) async {
      final read = lampsView(context: 1, a: 4, b: 4, c: 6);
      final backend = lampsBackend(read);
      await showDecision(tester, backend, lamps.id, expanded: true);
      setWindowSize(tester, const Size(1280, 520));
      await settle(tester);
      await readAt(tester, titled(byQuay), under: 30);
      final stood = tester.getTopLeft(titled(byQuay)).dy;

      await agentPatches(
        tester,
        backend,
        'ctx',
        from: read,
        view: lampsView(version: 2, context: 4, a: 4, b: 4, c: 6),
      );
      final tops = await topsOf(tester, titled(byQuay));

      expect(tops, allAt(stood));
    },
  );
}
