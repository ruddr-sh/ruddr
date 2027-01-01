import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show MessageBox;
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/buttons.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart' show startWithPage;
import '../support/phone.dart' show pumpFrame;
import '../support/semantics.dart';
import '../support/system.dart';
import 'decision_field_test.dart' show takenBy;
import 'page_answers_test.dart' show openP9, p9B;
import 'page_margin_test.dart' show webWith;

// A decision's one foot on the desktop (A424; design page 108, small-r3's
// desk): the box with the clip, the pin, your words and their ↑, and under
// it who waits at its start and what answers at its end, as wide as its
// words, in the side panel, beside a page and in the whole window. The
// phone's places are in test/phone/decision_foot_test.dart.

/// P8's options' titles, as its list has them.
const p8A = 'Docked, with Pop out';
const p8B = 'Always its own window';

/// The box at the panel decision's foot, round its field.
Finder get footBox => inFoot(find.byType(MessageBox));

/// How [answer] stands by the box: under it, its end on the box's, and
/// narrower than half of it, as a button as wide as its words is.
({bool under, double endsOff, bool narrow}) standOfAnswer(
  WidgetTester tester,
  String answer,
) {
  final box = tester.getRect(footBox);
  final button = tester.getRect(footButton(answer));
  return (
    under: button.top >= box.bottom,
    endsOff: button.right - box.right,
    narrow: button.width < box.width / 2,
  );
}

/// How an answer under its box stands on the desktop.
const atItsEnd = (under: true, endsOff: 0.0, narrow: true);

/// Clicks the panel decision's option titled [title].
Future<void> pick(WidgetTester tester, String title) async {
  await tester.tap(inPanel(find.text(title)));
  await settle(tester);
}

/// [decision] alone, [width] wide, in the desktop's frame.
Future<void> showNarrow(
  WidgetTester tester,
  FakeBackend backend,
  DecisionId decision, {
  required double width,
}) async {
  setDesktopDrawingSize(tester);
  await pumpFrame(
    tester,
    Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: width,
        child: DecisionPane(id: decision),
      ),
    ),
    backend: backend,
  );
  await settle(tester);
}

/// Chooses [item] in the pin's menu.
Future<void> pinTo(WidgetTester tester, String item) async {
  await tester.tap(footPin);
  await settle(tester);
  await tester.tap(
    find.descendant(of: find.byType(MenuPanel), matching: find.text(item)),
  );
  await settle(tester);
}

void main() {
  readsSemantics();

  group('Given P8, a decision of one choice, in the side panel,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend());

    testWidgets(
      'when B is picked, '
      "then Answer B stands under the box at its end, in line with who waits, and the box's ↑ is gone (design page 108, 5).",
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await pick(tester, p8B);

        final waits = tester.getRect(
          inFoot(find.text('Design pages waits for it')),
        );
        expect(standOfAnswer(tester, 'Answer B'), atItsEnd);
        expect(
          (
            starts: waits.left,
            middle: waits.center.dy,
            sends: footSend.evaluate().length,
          ),
          (
            starts: tester.getRect(footBox).left,
            middle: tester.getRect(footButton('Answer B')).center.dy,
            sends: 0,
          ),
        );
      },
    );

    testWidgets(
      'when a note is pinned to B, '
      'then the pin names B in the box, its ↑ still at the end (design page 108, 6).',
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await pinTo(tester, 'B · $p8B');

        expect(wordsIn(tester, footPin), ['B']);
        expect(
          tester.getSemantics(footPin),
          isSemantics(label: 'Pinned to B', isButton: true),
        );
        expect(footSend, findsOneWidget);
      },
    );

    testWidgets(
      'when a note is pinned to B, '
      "then halfway through the pin's icon stands where it stood, B's room partly open.",
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        final icon = find.descendant(
          of: footPin,
          matching: find.byType(CustomPaint),
        );
        final stood = tester.getRect(icon.first);
        final alone = tester.getSize(footPin).width;

        await tester.tap(footPin);
        await settle(tester);
        await tester.tap(
          find.descendant(
            of: find.byType(MenuPanel),
            matching: find.text('B · $p8B'),
          ),
        );
        await tester.pump();
        await tester.pump(midMotion);
        final halfway = tester.getSize(footPin).width;
        final icons = tester.getRect(icon.first);
        await settle(tester);

        expect(icons, stood);
        expect(halfway, inExclusiveRange(alone, tester.getSize(footPin).width));
      },
    );

    testWidgets(
      'when a note is pinned to B, A picked and then unpicked, '
      "then the pin names nothing while A is picked, and B again after (small-r3, A424).",
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await pinTo(tester, 'B · $p8B');
        await pick(tester, p8A);
        final whilePicked = wordsIn(tester, footPin);
        await pick(tester, p8A);

        expect(
          [whilePicked, wordsIn(tester, footPin)],
          [
            <String>[],
            ['B'],
          ],
        );
      },
    );

    testWidgets('when words are written, B picked and then unpicked, '
        'then the box holds them throughout.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      String held() =>
          tester.widget<EditableText>(decisionWords).controller.text;

      await writeInDecision(tester, 'Over the list only.');
      await pick(tester, p8B);
      final picked = held();
      await pick(tester, p8B);

      expect([picked, held()], everyElement('Over the list only.'));
    });

    testWidgets(
      'when a note of twenty lines is written, '
      'then the box grew upward, its ↑ at its foot and who waits still under it (L122).',
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        final empty = tester.getRect(footBox);
        final waits = inFoot(find.text('Design pages waits for it'));
        final stood = tester.getRect(waits);

        await writeInDecision(
          tester,
          [for (var line = 1; line <= 20; line++) 'Line $line.'].join('\n'),
        );
        await settle(tester);

        final box = tester.getRect(footBox);
        final send = tester.getRect(footSend);
        expect(
          (
            grew: box.top < empty.top,
            foot: box.bottom,
            sendStands: box.bottom - send.bottom,
            waits: tester.getRect(waits),
          ),
          (
            grew: true,
            foot: empty.bottom,
            sendStands: box.right - send.right,
            waits: stood,
          ),
        );
      },
    );
  });

  testWidgets(
    'Given P8 in the side panel, B picked, and a server that refuses answers to it, as settled meanwhile, '
    'when Answer B is clicked, '
    'then why it was not sent stands under the box, over who waits and Answer B at its end.',
    (tester) async {
      final backend = DecisionsPage.backend()
        ..refusals[DecisionsPage.p8.id] = 'P8 is settled';
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await pick(tester, p8B);

      await clickFoot(tester, 'Answer B');
      await settle(tester);

      final box = tester.getRect(decisionWords);
      final why = tester.getRect(inFoot(find.text('Not sent · P8 is settled')));
      final waits = tester.getRect(
        inFoot(find.text('Design pages waits for it')),
      );
      expect(
        (
          underTheBox: why.top >= box.bottom,
          overWhoWaits: why.bottom <= waits.top,
          aligned: why.left == waits.left,
        ),
        (underTheBox: true, overWhoWaits: true, aligned: true),
      );
      expect(standOfAnswer(tester, 'Answer B'), atItsEnd);
    },
  );

  testWidgets(
    'Given P8 in the side panel, B picked, and a server slow to take answers, '
    'when Answer B is clicked, '
    'then it stands as it gave it and takes no click, the ↑ still gone (L197).',
    (tester) async {
      final takes = Completer<void>();
      addTearDown(takes.complete);
      final backend = DecisionsPage.backend()..decidedAfter = takes.future;
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await pick(tester, p8B);

      await tester.tap(footButton('Answer B'));
      await tester.pump();

      expect(
        (
          takes: tester.widget<Button>(footButton('Answer B')).onPressed,
          sends: footSend.evaluate().length,
        ),
        (takes: null, sends: 0),
      );
    },
  );

  testWidgets(
    'Given P8 in the side panel, A picked, and reduced motion turned on since, '
    'when B is picked, '
    'then one frame leaves Answer B alone, nothing running.',
    (tester) async {
      await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);
      await pick(tester, p8A);
      setReducedMotion(tester);
      await tester.pump();

      await tester.tap(inPanel(find.text(p8B)));
      await tester.pump();

      expect(
        (
          a: footButton('Answer A').evaluate().length,
          b: footButton('Answer B').evaluate().length,
          runs: tester.hasRunningAnimations,
        ),
        (a: 0, b: 1, runs: false),
      );
    },
  );

  testWidgets(
    'Given P8 answered A in the side panel, its options locked until Design pages replies, '
    'when it shows, '
    "then its foot is its box, for a note, over who has your answer, and nothing answers.",
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.p8.copyWith(
              waitsOn: () => WaitsOn.agent,
              answered: () => const [TitledOption('A', p8A)],
            ),
          ),
        ),
        DecisionsPage.p8.id,
      );

      expect(wordsIn(tester, decisionFoot), [
        'Add a note for Design pages',
        'Design pages has your answer',
      ]);
      expect(footSend, findsOneWidget);
    },
  );

  group(
    "Given Observações's release, a check to approve, in the side panel,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          decisions: [...DecisionsPage.decisions, DecisionsPage.releaseCheck],
          views: {
            DecisionsPage.releaseCheck.id: DecisionsPage.releaseCheckView,
          },
        ),
      );

      testWidgets(
        'when it shows, '
        'then Approve stands under the box at its end, in gold, the ↑ in the box off (design page 108, 4).',
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.releaseCheck.id);

          final approve = footButton('Approve');
          expect(standOfAnswer(tester, 'Approve'), atItsEnd);
          expect(faceOf(tester, approve), goldFace(paletteOf(tester, approve)));
          expect(sendFaceOf(tester).off, isTrue);
        },
      );

      testWidgets(
        'when words are written and Enter is pressed in a desktop window, '
        'then a note goes with them, and no approval.',
        (tester) async {
          await showDecision(
            tester,
            backend,
            DecisionsPage.releaseCheck.id,
            frame: FakeFrame(),
          );

          await writeInDecision(tester, 'Which build is it on?');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await deliver(tester);

          expect(takenBy(backend), [
            [
              DecisionEntryKind.note,
              <String>[],
              'q',
              1,
              'Which build is it on?',
            ],
          ]);
        },
      );
    },
  );

  testWidgets(
    'Given P3, of several choices, in the side panel, in the dark theme, '
    'when it shows with nothing ticked, '
    'then Answer none stands under the box at its end, in gold.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p3.id);

      final none = footButton('Answer none');
      expect(standOfAnswer(tester, 'Answer none'), atItsEnd);
      expect(faceOf(tester, none), goldFace(paletteOf(tester, none)));
    },
  );

  testWidgets(
    'Given P9 whole in the margin beside its page, '
    'when B is picked, '
    "then its foot is the side panel's: Answer B under the box at its end, in line with who waits, and no ↑.",
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(questions: [PagesPage.p9]),
        webWith(),
      );
      await openP9(tester);

      await pick(tester, p9B);

      expect(standOfAnswer(tester, 'Answer B'), atItsEnd);
      expect(
        (
          middle: tester
              .getRect(inFoot(find.text('Design pages waits for it')))
              .center
              .dy,
          sends: footSend.evaluate().length,
        ),
        (middle: tester.getRect(footButton('Answer B')).center.dy, sends: 0),
      );
    },
  );

  group('Given P8 given the whole window,', () {
    testWidgets(
      'when A is picked, '
      'then Answer A stands under the box at its end, at its reading width, no line saying who waits, as its head does.',
      (tester) async {
        await showDecision(
          tester,
          DecisionsPage.backend(),
          DecisionsPage.p8.id,
          expanded: true,
        );

        await tester.tap(inPanel(find.text(p8A)).first);
        await settle(tester);

        expect(standOfAnswer(tester, 'Answer A'), atItsEnd);
        expect(
          (
            // With more room left at its end than its place keeps at its
            // start.
            narrower:
                tester.getRect(decisionFoot).right -
                    tester.getRect(footBox).right >
                tester.getRect(footBox).left -
                    tester.getRect(decisionFoot).left,
            waits: inFoot(
              find.text('Design pages waits for it'),
            ).evaluate().length,
          ),
          (narrower: true, waits: 0),
        );
      },
    );

    testWidgets(
      'when A is picked and then unpicked, '
      'then halfway through Answer A folds away with its room, taking no click.',
      (tester) async {
        final backend = DecisionsPage.backend();
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          expanded: true,
        );
        await tester.tap(inPanel(find.text(p8A)).first);
        await settle(tester);
        final open = tester.getSize(decisionFoot).height;

        await tester.tap(inPanel(find.text(p8A)).first);
        await tester.pump();
        await tester.pump(midMotion);
        final halfway = tester.getSize(decisionFoot).height;
        await tester.tap(footButton('Answer A').first, warnIfMissed: false);
        await deliver(tester);
        await settle(tester);

        expect(
          halfway,
          inExclusiveRange(tester.getSize(decisionFoot).height, open),
        );
        expect(backend.decided, isEmpty);
      },
    );
  });

  group('Given P8 360 points wide in the desktop\'s frame,', () {
    testWidgets('when A is picked and a long note written, '
        'then its box, who waits and Answer A stand inside its foot, apart.', (
      tester,
    ) async {
      await showNarrow(
        tester,
        DecisionsPage.backend(),
        DecisionsPage.p8.id,
        width: 360,
      );

      await pick(tester, p8A);
      await writeInDecision(
        tester,
        "Yes, but only once the sheet is up. While it's down, the page takes "
        'the whole screen.',
      );
      await settle(tester);

      final foot = tester.getRect(decisionFoot);
      final waits = tester.getRect(
        inFoot(find.text('Design pages waits for it')),
      );
      expect(standOfAnswer(tester, 'Answer A'), atItsEnd);
      expect(
        (
          boxInside: foot.contains(tester.getRect(footBox).topLeft),
          apart: waits.right < tester.getRect(footButton('Answer A')).left,
        ),
        (boxInside: true, apart: true),
      );
    });

    testWidgets(
      'when all of eighteen options are ticked in a decision of several, '
      'then who waits and what answers with them stand inside its foot, apart, what answers cut short.',
      (tester) async {
        await showNarrow(
          tester,
          DecisionsPage.backend(
            views: {
              DecisionsPage.p3.id: DecisionView(
                version: 1,
                blocks: [
                  const DecisionBlock(id: 'q', text: 'What goes in it?'),
                  for (var number = 1; number <= 18; number++)
                    DecisionBlock(id: '$number', title: 'Choice $number'),
                ],
              ),
            },
          ),
          DecisionsPage.p3.id,
          width: 360,
        );

        for (var number = 1; number <= 18; number++) {
          final option = inPanel(find.text('Choice $number'));
          await tester.ensureVisible(option);
          await tester.pump();
          await tester.tap(option);
          await settle(tester);
        }

        final all = [for (var number = 1; number <= 18; number++) number];
        final answer = tester.getRect(footButton('Answer ${all.join(', ')}'));
        final waits = tester.getRect(
          inFoot(find.textContaining('waits for it')),
        );
        final box = tester.getRect(footBox);
        expect(
          (
            ends: answer.right - box.right,
            apart: waits.right < answer.left,
            waitsInside: waits.left >= box.left && waits.width > 0,
          ),
          (ends: 0.0, apart: true, waitsInside: true),
        );
      },
    );

    testWidgets(
      "when a note is pinned to a picture, "
      'then its name is cut short, leaving your words more than it takes, and its tip names it whole.',
      (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await showNarrow(
          tester,
          DecisionsPage.backend(),
          DecisionsPage.p8.id,
          width: 360,
        );

        await pinTo(tester, 'a.desktop.2560.light');

        expect(
          tester.getSemantics(footPin),
          isSemantics(label: 'Pinned to a.desktop.2560.light'),
        );
        expect(
          tester.getSize(decisionWords).width,
          greaterThan(tester.getSize(footPin).width),
        );
      },
    );
  });
}
