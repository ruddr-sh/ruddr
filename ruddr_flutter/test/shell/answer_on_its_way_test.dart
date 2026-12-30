import 'dart:async';

import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart'
    show BoxDraft, DraftPlace;
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart'
    show DecisionCardView;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/widgets/pending_dim.dart';

import '../support/app.dart';
import '../support/cut_off.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/motion.dart';
import '../support/semantics.dart';
import 'answer_unreached_test.dart'
    show alone, clickAnswer, p8A, pick, saysOnItsWay, showBesideItsCard;
import 'decision_press_test.dart' show cardDone, showObservacoes;
import 'page_notes_test.dart' show drawnAt;

// An answer or a note you send as the connection comes back is on its way
// until the server answers it, whatever the connection did meanwhile
// (A568): it never says its agent has it before that, it stands in its
// decision's thread from the press until the server takes it or refuses it,
// as the decision closes under it too, and it goes as the connection is
// back, never behind a call that hangs in the one that dropped.

/// What P8's box holds.
String boxOfP8(WidgetTester tester) =>
    tester.widget<EditableText>(decisionWords).controller.text;

/// [words] in the thread of the panel's decision.
Finder saidInThread(String words) =>
    inThread(find.text(words, findRichText: true));

/// Lets [after] pass, then the connection to [backend] come back, and what
/// that tells the window settle.
Future<void> backAfter(
  WidgetTester tester,
  FakeBackend backend,
  Duration after,
) async {
  await tester.pump(after);
  reachAgain(backend);
  await deliver(tester);
  await settle(tester);
}

/// What [reads] reads at each of the next frames, for as long as motion.md
/// lets anything move.
Future<List<T>> atEachFrame<T>(WidgetTester tester, T Function() reads) async {
  const frame = Duration(milliseconds: 16);
  final read = <T>[];
  for (var passed = Duration.zero; passed < motionLimit; passed += frame) {
    await tester.pump(frame);
    read.add(reads());
  }
  return read;
}

void main() {
  readsSemantics();

  group(
    'Given P8 alone, in the side panel beside its card in the chat, answered with A and "As today." with no connection, and a server slow to answer,',
    () {
      late FakeBackend backend;

      setUp(() => backend = alone(DecisionsPage.p8, DecisionsPage.p8Card));

      /// What the server takes the answer after, once it completes.
      Future<Completer<void>> answerIt(WidgetTester tester) async {
        final held = holdAnswers(backend);
        await showBesideItsCard(
          tester,
          backend,
          DecisionsPage.p8,
          overrides: cutOffStart(backend, sends: SendsOnDevice()),
        );
        cutOff(backend);
        await deliver(tester);
        await pick(tester, 'Docked, with Pop out');
        await writeInDecision(tester, 'As today.');
        await tester.tap(footButton('Answer A'));
        await tester.pump();
        return held;
      }

      testWidgets(
        'when the connection is back 0.2 s later, '
        'then its pill, its foot and its card still say it is on its way, and A is marked as your answer.',
        (tester) async {
          await answerIt(tester);

          await backAfter(tester, backend, const Duration(milliseconds: 200));

          expect(
            saysOnItsWay(
              tester,
              pill: 'Answered · on its way',
              card: 'Answered A · on its way',
              option: p8A,
            ),
            (pill: 1, foot: 1, option: 1, card: 1),
          );
        },
      );

      testWidgets(
        'when the connection is back 1.5 s later, '
        'then its pill, its foot and its card still say it is on its way, and A is marked as your answer.',
        (tester) async {
          await answerIt(tester);

          await backAfter(tester, backend, const Duration(milliseconds: 1500));

          expect(
            saysOnItsWay(
              tester,
              pill: 'Answered · on its way',
              card: 'Answered A · on its way',
              option: p8A,
            ),
            (pill: 1, foot: 1, option: 1, card: 1),
          );
        },
      );

      testWidgets(
        'when the connection is back 5 s later, '
        'then its pill, its foot and its card still say it is on its way, and A is marked as your answer.',
        (tester) async {
          await answerIt(tester);

          await backAfter(tester, backend, const Duration(seconds: 5));

          expect(
            saysOnItsWay(
              tester,
              pill: 'Answered · on its way',
              card: 'Answered A · on its way',
              option: p8A,
            ),
            (pill: 1, foot: 1, option: 1, card: 1),
          );
        },
      );

      testWidgets(
        'when the connection is back 1.5 s later and the server takes it, '
        'then the server has it once, and nothing says it is on its way.',
        (tester) async {
          final held = await answerIt(tester);

          await backAfter(tester, backend, const Duration(milliseconds: 1500));
          held.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            [
              for (final (_, entry) in backend.decided)
                (entry.kind, entry.options.join(', '), entry.text),
            ],
            [(DecisionEntryKind.answer, 'A', 'As today.')],
          );
          expect(
            find.textContaining('on its way', findRichText: true),
            findsNothing,
          );
        },
      );

      testWidgets('when nothing is heard of the server yet, '
          'then its words stand in its thread, dimmed as on their way.', (
        tester,
      ) async {
        await answerIt(tester);

        await settle(tester);

        expect(drawnAt(tester, saidInThread('As today.')), PendingDim.dim);
        expect(saidInThread('answered A'), findsOneWidget);
      });

      testWidgets(
        'when its agent withdraws it and the connection is back, '
        'then its words stand in its thread, dimmed, its box is empty, and its foot says it is on its way.',
        (tester) async {
          await answerIt(tester);

          agentWithdraws(
            backend,
            DecisionsPage.p8,
            view: DecisionsPage.p8View,
            reason: 'Asked twice.',
            at: DateTime(2026, 11, 6, 14, 41),
          );
          await backAfter(tester, backend, const Duration(milliseconds: 1500));

          expect(drawnAt(tester, saidInThread('As today.')), PendingDim.dim);
          expect(
            (
              box: boxOfP8(tester),
              foot: inFoot(find.text('On its way')).evaluate().length,
              pill: inPanel(find.text('Withdrawn')).evaluate().isNotEmpty,
            ),
            (box: '', foot: 1, pill: true),
          );
        },
      );

      testWidgets(
        'when its agent settles it on B and the connection is back, '
        'then its words stand in its thread, dimmed, its box is empty, and its foot says it is on its way.',
        (tester) async {
          await answerIt(tester);

          agentSettlesP8(backend, 'B');
          await backAfter(tester, backend, const Duration(milliseconds: 1500));

          expect(drawnAt(tester, saidInThread('As today.')), PendingDim.dim);
          expect(
            (
              box: boxOfP8(tester),
              foot: inFoot(find.text('On its way')).evaluate().length,
            ),
            (box: '', foot: 1),
          );
        },
      );

      testWidgets(
        'when its agent patches its question and its context and the connection is back, '
        'then its pill, its foot and its card still say it is on its way, and A is marked as your answer.',
        (tester) async {
          await answerIt(tester);

          backend
            ..tellView(DecisionsPage.p8.id, DecisionsPage.p8Reasked)
            ..decisions = [DecisionsPage.p8.copyWith(latestVersion: 3)];
          await backAfter(tester, backend, const Duration(milliseconds: 1500));

          expect(
            saysOnItsWay(
              tester,
              pill: 'Answered · on its way',
              card: 'Answered A · on its way',
              option: p8A,
            ),
            (pill: 1, foot: 1, option: 1, card: 1),
          );
        },
      );

      testWidgets(
        'when its agent withdraws it, the connection is back and the server refuses it, '
        'then its words stood in its thread or its box at every frame, and end in its box, with why.',
        (tester) async {
          final held = await answerIt(tester);

          agentWithdraws(
            backend,
            DecisionsPage.p8,
            view: DecisionsPage.p8View,
            reason: 'Asked twice.',
            at: DateTime(2026, 11, 6, 14, 41),
          );
          backend.refusals[DecisionsPage.p8.id] = 'shell/p8 is withdrawn';
          bool stands() =>
              boxOfP8(tester) == 'As today.' ||
              saidInThread('As today.').evaluate().isNotEmpty;
          final stood = [...await atEachFrame(tester, stands)];
          reachAgain(backend);
          stood.addAll(await atEachFrame(tester, stands));
          held.complete();
          stood.addAll(await atEachFrame(tester, stands));

          expect(stood, everyElement(isTrue));
          expect(
            (
              box: boxOfP8(tester),
              thread: saidInThread('As today.').evaluate().length,
              why: inFoot(
                find.text('Not sent · shell/p8 is withdrawn'),
              ).evaluate().length,
              foot: inFoot(find.text('On its way')).evaluate().length,
            ),
            (box: 'As today.', thread: 0, why: 1, foot: 0),
          );
        },
      );
    },
  );

  group(
    'Given P8 in the side panel, "Docked reads best." sent as a note with no connection, and a server slow to answer,',
    () {
      late FakeBackend backend;

      setUp(() => backend = alone(DecisionsPage.p8, DecisionsPage.p8Card));

      /// What the server takes the note after, once it completes.
      Future<Completer<void>> noteIt(WidgetTester tester) async {
        final held = holdAnswers(backend);
        await showBesideItsCard(
          tester,
          backend,
          DecisionsPage.p8,
          overrides: cutOffStart(backend, sends: SendsOnDevice()),
        );
        cutOff(backend);
        await deliver(tester);
        await writeInDecision(tester, 'Docked reads best.');
        await tester.tap(footSend);
        await tester.pump();
        return held;
      }

      testWidgets('when the connection is back 1.5 s later, '
          'then its foot still says it is on its way.', (tester) async {
        await noteIt(tester);

        await backAfter(tester, backend, const Duration(milliseconds: 1500));

        expect(inFoot(find.text('On its way')), findsOneWidget);
      });

      testWidgets(
        'when the connection is back 1.5 s later and the server takes it, '
        'then the server has it once, and its foot says it is on its way no more.',
        (tester) async {
          final held = await noteIt(tester);

          await backAfter(tester, backend, const Duration(milliseconds: 1500));
          held.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              took: [
                for (final (_, entry) in backend.decided) entry.text,
              ].join(' | '),
              foot: inFoot(find.text('On its way')).evaluate().length,
            ),
            (took: 'Docked reads best.', foot: 0),
          );
        },
      );
    },
  );

  group(
    'Given P8 in the side panel, "Docked reads best." sent as a note, its call hanging as the connection went and came back,',
    () {
      late FakeBackend backend;

      setUp(() => backend = alone(DecisionsPage.p8, DecisionsPage.p8Card));

      testWidgets(
        'when "As today." is written in its box, kept as its draft, and A answered with it, '
        "then the server has the note and the answer, though the note's first call never got there.",
        (tester) async {
          await showBesideItsCard(
            tester,
            backend,
            DecisionsPage.p8,
            overrides: cutOffStart(backend, sends: SendsOnDevice()),
          );
          backend.sendsWait.add(Completer<void>().future);
          await writeInDecision(tester, 'Docked reads best.');
          await tester.tap(footSend);
          await tester.pump();
          cutOff(backend);
          await deliver(tester);
          await backAfter(tester, backend, const Duration(milliseconds: 1500));

          await pick(tester, 'Docked, with Pop out');
          await writeInDecision(tester, 'As today.');
          await tester.pump(draftPause);
          await deliver(tester);
          await clickAnswer(tester, 'Answer A');

          expect(
            [
              for (final (_, entry) in backend.decided)
                (entry.kind, entry.options.join(', '), entry.text),
            ],
            [
              (DecisionEntryKind.note, '', 'Docked reads best.'),
              (DecisionEntryKind.answer, 'A', 'As today.'),
            ],
          );
        },
      );
    },
  );

  group(
    'Given P8 in the side panel, A picked, and "As today." written in its box, its draft\'s write hanging as the connection dropped,',
    () {
      late FakeBackend backend;

      setUp(() => backend = alone(DecisionsPage.p8, DecisionsPage.p8Card));

      testWidgets(
        "when you answer A and the connection is back at the streams' first try, "
        'then the server has your answer, though the write never got there (A517).',
        (tester) async {
          await showBesideItsCard(
            tester,
            backend,
            DecisionsPage.p8,
            overrides: cutOffStart(backend, sends: SendsOnDevice()),
          );
          await pick(tester, 'Docked, with Pop out');
          backend.boxDrafts.setsWait.add(Completer<void>().future);
          await writeInDecision(tester, 'As today.');
          await tester.pump(draftPause);
          dropsBriefly(backend);

          await tester.tap(footButton('Answer A'));
          await tester.pump(const Duration(milliseconds: 500));
          hearsAtItsFirstTry(backend);
          await deliver(tester);
          await settle(tester);

          expect(
            [
              for (final (_, entry) in backend.decided)
                (entry.kind, entry.options.join(', '), entry.text),
            ],
            [(DecisionEntryKind.answer, 'A', 'As today.')],
          );
        },
      );
    },
  );

  testWidgets(
    "Given P8 in the side panel, A answered, the answer's call hanging as the connection dropped, "
    "when the connection is back at the streams' first try, "
    'then the server has your answer, though its first call never got there (A517).',
    (tester) async {
      final backend = alone(DecisionsPage.p8, DecisionsPage.p8Card);
      await showBesideItsCard(
        tester,
        backend,
        DecisionsPage.p8,
        overrides: cutOffStart(backend, sends: SendsOnDevice()),
      );
      await pick(tester, 'Docked, with Pop out');
      backend.sendsWait.add(Completer<void>().future);
      await clickAnswer(tester, 'Answer A');
      dropsBriefly(backend);
      await tester.pump(const Duration(milliseconds: 500));
      final before = backend.decided.length;

      hearsAtItsFirstTry(backend);
      await deliver(tester);
      await settle(tester);

      expect(
        (
          before: before,
          after: [
            for (final (_, entry) in backend.decided)
              (entry.kind, entry.options.join(', ')),
          ].join(' | '),
        ),
        (before: 0, after: '(DecisionEntryKind.answer, A)'),
      );
    },
  );

  testWidgets(
    'Given "Check the margins." in P8\'s box, written there on another device, and no connection, '
    'when it is sent from here and the connection is back 1.5 s later, '
    'then the server has the one note, and the box holds nothing, here or there.',
    (tester) async {
      final backend = alone(DecisionsPage.p8, DecisionsPage.p8Card);
      final box = DraftPlace.decision(DecisionsPage.p8.id);
      backend.boxDrafts.write(box, const BoxDraft(text: 'Check the margins.'));
      await showBesideItsCard(
        tester,
        backend,
        DecisionsPage.p8,
        overrides: cutOffStart(backend, sends: SendsOnDevice()),
      );
      await deliver(tester);
      cutOff(backend);
      await deliver(tester);

      await tester.tap(footSend);
      await deliver(tester);
      await backAfter(tester, backend, const Duration(milliseconds: 1500));

      expect(
        (
          noted: [
            for (final (_, entry) in backend.decided) entry.text,
          ].join(' | '),
          here: boxOfP8(tester),
          there: backend.boxDrafts.heldAt(box)?.text,
        ),
        (noted: 'Check the margins.', here: '', there: null),
      );
    },
  );

  group(
    "Given Done clicked on Observações's check in its chat with no connection, and a server slow to answer,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          threads: {
            ChatState.observacoes.id: [DecisionsPage.screenCheckCard],
          },
        ),
      );

      testWidgets('when the connection is back 1.5 s later, '
          'then its card still says it is on its way.', (tester) async {
        holdAnswers(backend);
        await showObservacoes(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: SendsOnDevice()),
        );
        cutOff(backend);
        await deliver(tester);
        await tester.tap(cardDone);
        await tester.pump();

        await backAfter(tester, backend, const Duration(milliseconds: 1500));

        expect(
          find.descendant(
            of: find.byType(DecisionCardView),
            matching: find.text('Done · on its way'),
          ),
          findsOneWidget,
        );
      });
    },
  );

  group(
    'Given P8 in the side panel, A picked, and "As today." written in its box as the connection went, its draft\'s write hanging there,',
    () {
      late FakeBackend backend;

      setUp(() => backend = alone(DecisionsPage.p8, DecisionsPage.p8Card));

      /// What the draft's write reaches the server after, once it completes.
      Future<Completer<void>> writeIt(WidgetTester tester) async {
        final hangs = Completer<void>();
        await showBesideItsCard(
          tester,
          backend,
          DecisionsPage.p8,
          overrides: cutOffStart(backend, sends: SendsOnDevice()),
        );
        await pick(tester, 'Docked, with Pop out');
        backend.boxDrafts.setsWait.add(hangs.future);
        await writeInDecision(tester, 'As today.');
        await tester.pump(draftPause);
        cutOff(backend);
        await deliver(tester);
        return hangs;
      }

      testWidgets(
        'when you answer A and the connection is back 1.5 s later, '
        'then the server has your answer, though the write never got there.',
        (tester) async {
          await writeIt(tester);
          await tester.tap(footButton('Answer A'));
          await tester.pump();

          await backAfter(tester, backend, const Duration(milliseconds: 1500));

          expect(
            [
              for (final (_, entry) in backend.decided)
                (entry.kind, entry.options.join(', '), entry.text),
            ],
            [(DecisionEntryKind.answer, 'A', 'As today.')],
          );
        },
      );

      testWidgets(
        'when the connection is back and you answer A just after, '
        'then the server has your answer, though the write never got there.',
        (tester) async {
          await writeIt(tester);
          await backAfter(tester, backend, const Duration(milliseconds: 1500));

          await clickAnswer(tester, 'Answer A');

          expect(
            [
              for (final (_, entry) in backend.decided)
                (entry.kind, entry.options.join(', '), entry.text),
            ],
            [(DecisionEntryKind.answer, 'A', 'As today.')],
          );
        },
      );

      testWidgets(
        'when you answer A, the connection is back, and the write reaches the server after your answer, '
        'then the server holds nothing of it in the box.',
        (tester) async {
          final hangs = await writeIt(tester);
          await tester.tap(footButton('Answer A'));
          await tester.pump();
          await backAfter(tester, backend, const Duration(milliseconds: 1500));

          hangs.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            backend.boxDrafts.written.map((each) => each.$2.text),
            contains('As today.'),
          );
          expect(
            backend.boxDrafts.heldAt(DraftPlace.decision(DecisionsPage.p8.id)),
            isNull,
          );
        },
      );
    },
  );
}
