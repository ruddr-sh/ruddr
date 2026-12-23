import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/shell/decision_field.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glide_size.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/buttons.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart';

/// What the server took from the window, in order: each entry's kind, the
/// options it picked, what it is pinned to, the version it saw and its
/// words.
List<List<Object?>> takenBy(FakeBackend backend) => [
  for (final (_, entry) in backend.decided)
    [entry.kind, entry.options, entry.pin, entry.version, entry.text],
];

void main() {
  readsSemantics();

  group('Given P8 in the side panel, nothing picked or written,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend());

    testWidgets('when it shows, '
        'then its field asks for a note or a pick.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      expect(
        inFoot(find.text('Write a note, or pick an option to answer')),
        findsOneWidget,
      );
    });

    testWidgets('when it shows, '
        "then the field's Send can't be clicked.", (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      expect(
        tester.getSemantics(inFoot(find.text('Send'))),
        isSemantics(isButton: true, isEnabled: false),
      );
    });

    testWidgets('when it shows, '
        'then its chip pins a note to the question.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      expect(
        tester.getSemantics(pinChip),
        isSemantics(label: 'Pinned to question'),
      );
    });

    testWidgets('when it shows, '
        'then under the field it says Design pages waits for it.', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      expect(inFoot(find.text('Design pages waits for it')), findsOneWidget);
    });

    testWidgets('when A is clicked, '
        "then the field's button reads Answer A.", (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await tester.tap(inPanel(find.text('Docked, with Pop out')));
      await settle(tester);

      expect(footButton('Answer A'), findsOneWidget);
    });

    testWidgets('when A is clicked, '
        'then the pin chip folds away.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await tester.tap(inPanel(find.text('Docked, with Pop out')));
      await settle(tester);

      expect(pinChip, findsNothing);
    });

    testWidgets('when A is clicked, '
        'then halfway through the pin chip shows partly as it folds.', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      final open = foldShownAcross(tester, pinChip);

      await tester.tap(inPanel(find.text('Docked, with Pop out')));
      await tester.pump();
      await tester.pump(midMotion);

      expect(foldShownAcross(tester, pinChip), inExclusiveRange(0, open));
    });

    testWidgets(
      'when A is clicked, '
      "then halfway through the field's button is between Send's width and Answer A's, as it glides.",
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        // The glide around the field's button, not the field's own.
        final button = find
            .ancestor(
              of: inFoot(find.byType(Button)),
              matching: find.byType(GlideSize),
            )
            .first;
        final send = tester.getSize(button).width;

        await tester.tap(inPanel(find.text('Docked, with Pop out')));
        await tester.pump();
        await tester.pump(midMotion);
        final halfway = tester.getSize(button).width;
        await settle(tester);
        final answer = tester.getSize(button).width;

        expect(halfway, inExclusiveRange(send, answer));
      },
    );

    testWidgets('when A is clicked, '
        'then nothing moves any more within motion.md\'s limit.', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await tester.tap(inPanel(find.text('Docked, with Pop out')));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('when words are written, '
        "then the field's Send is in ink, as it sends a note alone.", (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await writeInDecision(tester, 'Which screen is primary?');

      final send = footButton('Send');
      expect(faceOf(tester, send), inkFace(paletteOf(tester, send)));
    });

    testWidgets('when words are written and Send is clicked, '
        'then a note on the question goes, on v1, with those words.', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await writeInDecision(tester, 'Which screen is primary?');
      await clickFoot(tester, 'Send');

      expect(takenBy(backend), [
        [
          DecisionEntryKind.note,
          <String>[],
          'q',
          1,
          'Which screen is primary?',
        ],
      ]);
    });

    testWidgets('when words are written and Ctrl+Enter is pressed, '
        'then a note on the question goes with them.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await writeInDecision(tester, 'Which screen is primary?');
      await ctrlEnter(tester);
      await deliver(tester);

      expect(takenBy(backend), [
        [
          DecisionEntryKind.note,
          <String>[],
          'q',
          1,
          'Which screen is primary?',
        ],
      ]);
    });

    testWidgets(
      'when words are written and Enter is pressed in a desktop window, '
      'then a note on the question goes with them.',
      (tester) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          frame: FakeFrame(),
        );

        await writeInDecision(tester, 'Which screen is primary?');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await deliver(tester);

        expect(takenBy(backend), [
          [
            DecisionEntryKind.note,
            <String>[],
            'q',
            1,
            'Which screen is primary?',
          ],
        ]);
      },
    );

    testWidgets(
      'when words are written and Shift+Enter is pressed in a desktop window, '
      'then nothing goes, as Shift+Enter starts a new line.',
      (tester) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          frame: FakeFrame(),
        );

        await writeInDecision(tester, 'Which screen');
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await deliver(tester);

        expect(backend.decided, isEmpty);
      },
    );

    testWidgets('when B is chosen in the chip\'s menu and a note sent, '
        'then the note goes pinned to B.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await tester.tap(pinChip);
      await settle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(MenuPanel),
          matching: find.text('B · Always its own window'),
        ),
      );
      await settle(tester);
      await writeInDecision(tester, 'Snapped to which side?');
      await clickFoot(tester, 'Send');

      expect(takenBy(backend), [
        [DecisionEntryKind.note, <String>[], 'B', 1, 'Snapped to which side?'],
      ]);
    });

    testWidgets("when the chip's menu opens, "
        'then it offers the question, each option and the captures shown.', (
      tester,
    ) async {
      setSystemBrightness(tester, Brightness.light);
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await tester.tap(pinChip);
      await settle(tester);

      expect(
        [
          for (final item in tester.widgetList<MenuItem>(
            find.descendant(
              of: find.byType(MenuPanel),
              matching: find.byType(MenuItem),
            ),
          ))
            item.label,
        ],
        [
          'The question',
          'A · Docked, with Pop out',
          'B · Always its own window',
          'a.desktop.2560.light',
          'b.desktop.2560.light',
        ],
      );
    });

    testWidgets("when a.desktop.2560.light is chosen in the chip's menu, "
        'then the chip pins the next note to that capture.', (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await tester.tap(pinChip);
      await settle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(MenuPanel),
          matching: find.text('a.desktop.2560.light'),
        ),
      );
      await settle(tester);

      expect(
        tester.getSemantics(pinChip),
        isSemantics(label: 'Pinned to a.desktop.2560.light'),
      );
    });
  });

  group('Given P8 in the side panel, A picked,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend());

    Future<void> showWithA(WidgetTester tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await tester.tap(inPanel(find.text('Docked, with Pop out')));
      await settle(tester);
    }

    testWidgets('when it shows, '
        "then the field's Answer A is gold, as it answers.", (tester) async {
      await showWithA(tester);

      final answer = footButton('Answer A');
      expect(faceOf(tester, answer), goldFace(paletteOf(tester, answer)));
    });

    testWidgets('when words are written and A is clicked again, '
        "then the field's Send is back in ink, for the note kept.", (
      tester,
    ) async {
      await showWithA(tester);

      await writeInDecision(tester, 'Which screen is primary?');
      await tester.tap(inPanel(find.text('Docked, with Pop out')));
      await settle(tester);

      final send = footButton('Send');
      expect(faceOf(tester, send), inkFace(paletteOf(tester, send)));
    });

    testWidgets('when A is clicked again, '
        'then A is no longer picked.', (tester) async {
      await showWithA(tester);

      await tester.tap(inPanel(find.text('Docked, with Pop out')));
      await settle(tester);

      expect(
        tester.getSemantics(optionOf('A. Docked, with Pop out')),
        isSemantics(isChecked: false),
      );
    });

    testWidgets('when A is clicked again, '
        "then the field's button reads Send again.", (tester) async {
      await showWithA(tester);

      await tester.tap(inPanel(find.text('Docked, with Pop out')));
      await settle(tester);

      expect(footButton('Send'), findsOneWidget);
    });

    testWidgets('when B is clicked, '
        'then B is picked in its place.', (tester) async {
      await showWithA(tester);

      await tester.tap(inPanel(find.text('Always its own window')));
      await settle(tester);

      expect(
        [
          for (final label in [
            'A. Docked, with Pop out',
            'B. Always its own window',
          ])
            tester.getSemantics(optionOf(label)),
        ],
        [isSemantics(isChecked: false), isSemantics(isChecked: true)],
      );
    });

    testWidgets('when Answer A is clicked, '
        'then your answer of A goes, on v1, with no words.', (tester) async {
      await showWithA(tester);

      await clickFoot(tester, 'Answer A');

      expect(takenBy(backend), [
        [
          DecisionEntryKind.answer,
          ['A'],
          null,
          1,
          null,
        ],
      ]);
    });

    testWidgets('when words are written and Answer A is clicked, '
        'then the answer of A goes with those words.', (tester) async {
      await showWithA(tester);

      await writeInDecision(tester, 'Expand is enough.');
      await clickFoot(tester, 'Answer A');

      expect(takenBy(backend), [
        [
          DecisionEntryKind.answer,
          ['A'],
          null,
          1,
          'Expand is enough.',
        ],
      ]);
    });

    testWidgets('when P3 opens in the panel and then P8 again, '
        'then A is still picked.', (tester) async {
      await showWithA(tester);

      openDecision(tester, DecisionsPage.p3.id);
      await settle(tester);
      openDecision(tester, DecisionsPage.p8.id);
      await settle(tester);

      expect(
        tester.getSemantics(optionOf('A. Docked, with Pop out')),
        isSemantics(isChecked: true),
      );
    });
  });

  group(
    'Given P8 in the side panel, A picked and words written, the server slow to take them,',
    () {
      late FakeBackend backend;
      late Completer<void> takes;

      setUp(() {
        takes = Completer();
        backend = DecisionsPage.backend()..decidedAfter = takes.future;
      });

      Future<void> showWithAAndWords(WidgetTester tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await tester.tap(inPanel(find.text('Docked, with Pop out')));
        await settle(tester);
        await writeInDecision(tester, 'Expand is enough.');
      }

      testWidgets('when Answer A is clicked, '
          'then the field is empty while the server has yet to take it.', (
        tester,
      ) async {
        await showWithAAndWords(tester);

        await tester.tap(footButton('Answer A'));
        await tester.pump();

        expect(tester.widget<EditableText>(decisionWords).controller.text, '');
      });

      testWidgets('when Answer A is clicked, '
          'then A is no longer picked while the server has yet to take it.', (
        tester,
      ) async {
        await showWithAAndWords(tester);

        await tester.tap(footButton('Answer A'));
        await tester.pump();

        expect(
          tester.getSemantics(optionOf('A. Docked, with Pop out')),
          isSemantics(isChecked: false),
        );
      });
    },
  );

  group(
    'Given P8 in the side panel, A picked and words written, the server refusing answers to it, as P8 settled meanwhile,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend()
          ..refusals[DecisionsPage.p8.id] =
              'shell/p8 is settled: it takes only notes, replies and links',
      );

      Future<void> showWithAAndWords(WidgetTester tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await tester.tap(inPanel(find.text('Docked, with Pop out')));
        await settle(tester);
        await writeInDecision(tester, 'Expand is enough.');
      }

      testWidgets('when Answer A is clicked, '
          'then your words come back to the field.', (tester) async {
        await showWithAAndWords(tester);

        await clickFoot(tester, 'Answer A');

        expect(
          tester.widget<EditableText>(decisionWords).controller.text,
          'Expand is enough.',
        );
      });

      testWidgets('when Answer A is clicked, '
          'then A is picked again.', (tester) async {
        await showWithAAndWords(tester);

        await clickFoot(tester, 'Answer A');
        await settle(tester);

        expect(
          tester.getSemantics(optionOf('A. Docked, with Pop out')),
          isSemantics(isChecked: true),
        );
      });

      testWidgets('when Answer A is clicked, '
          'then under the field it says why it was not sent.', (tester) async {
        await showWithAAndWords(tester);

        await clickFoot(tester, 'Answer A');
        await settle(tester);

        expect(
          inFoot(
            find.text(
              'Not sent: shell/p8 is settled: it takes only notes, replies and '
              'links',
            ),
          ),
          findsOneWidget,
        );
      });
    },
  );

  group('Given P3, of several choices, in the side panel, nothing ticked,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend());

    testWidgets('when it shows, '
        "then the field's button reads Answer none.", (tester) async {
      await showDecision(tester, backend, DecisionsPage.p3.id);

      expect(footButton('Answer none'), findsOneWidget);
    });

    testWidgets('when Answer none is clicked, '
        'then your answer of none of them goes.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p3.id);

      await clickFoot(tester, 'Answer none');

      expect(takenBy(backend), [
        [DecisionEntryKind.answer, <String>[], null, 1, null],
      ]);
    });

    testWidgets('when words are written, '
        "then the field's button reads Send, for a note.", (tester) async {
      await showDecision(tester, backend, DecisionsPage.p3.id);

      await writeInDecision(tester, 'Is the spike a day or a week?');
      await settle(tester);

      expect(footButton('Send'), findsOneWidget);
    });

    testWidgets('when 2 and then 1 are ticked, '
        "then the field's button reads Answer 1, 2.", (tester) async {
      await showDecision(tester, backend, DecisionsPage.p3.id);

      await tester.tap(inPanel(find.text('The B harness in Larch')));
      await tester.tap(
        inPanel(find.text('Captures and the live view in the app')),
      );
      await settle(tester);

      expect(footButton('Answer 1, 2'), findsOneWidget);
    });

    testWidgets(
      'when 1 and 2 are ticked, words written and Answer 1, 2 clicked, '
      'then your answer of 1 and 2 goes with those words.',
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p3.id);

        await tester.tap(
          inPanel(find.text('Captures and the live view in the app')),
        );
        await tester.tap(inPanel(find.text('The B harness in Larch')));
        await writeInDecision(tester, 'Not yet for the rfw spike.');
        await clickFoot(tester, 'Answer 1, 2');

        expect(takenBy(backend), [
          [
            DecisionEntryKind.answer,
            ['1', '2'],
            null,
            1,
            'Not yet for the rfw spike.',
          ],
        ]);
      },
    );

    testWidgets('when Enter is pressed in its empty field in a desktop window, '
        'then nothing goes, as an answer of none takes a click.', (
      tester,
    ) async {
      await showDecision(
        tester,
        backend,
        DecisionsPage.p3.id,
        frame: FakeFrame(),
      );

      await tester.tap(decisionWords);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await deliver(tester);

      expect(backend.decided, isEmpty);
    });

    testWidgets('when 2 is ticked and Enter is pressed in a desktop window, '
        'then your answer of 2 goes.', (tester) async {
      await showDecision(
        tester,
        backend,
        DecisionsPage.p3.id,
        frame: FakeFrame(),
      );

      await tester.tap(inPanel(find.text('The B harness in Larch')));
      await settle(tester);
      await tester.tap(decisionWords);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await deliver(tester);

      expect(takenBy(backend), [
        [
          DecisionEntryKind.answer,
          ['2'],
          null,
          1,
          null,
        ],
      ]);
    });
  });

  group("Given Observações's screen, a check, in the side panel,", () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend());

    testWidgets('when words are written and Done is clicked, '
        'then your answer goes, with no option and those words.', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.screenCheck.id);

      await writeInDecision(tester, 'Looks right to me.');
      await clickFoot(tester, 'Done');

      expect(takenBy(backend), [
        [DecisionEntryKind.answer, <String>[], null, 1, 'Looks right to me.'],
      ]);
    });

    testWidgets('when words are written and Send is clicked, '
        'then a note goes, and no answer.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.screenCheck.id);

      await writeInDecision(tester, 'Which build is it on?');
      await clickFoot(tester, 'Send');

      expect(takenBy(backend), [
        [DecisionEntryKind.note, <String>[], 'q', 1, 'Which build is it on?'],
      ]);
    });

    testWidgets(
      'when words are written and Enter is pressed in a desktop window, '
      'then a note goes, and no answer.',
      (tester) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.screenCheck.id,
          frame: FakeFrame(),
        );

        await writeInDecision(tester, 'Which build is it on?');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await deliver(tester);

        expect(takenBy(backend), [
          [DecisionEntryKind.note, <String>[], 'q', 1, 'Which build is it on?'],
        ]);
      },
    );

    testWidgets('when Enter is pressed in its empty field in a desktop window, '
        'then nothing goes, as Done takes a click.', (tester) async {
      await showDecision(
        tester,
        backend,
        DecisionsPage.screenCheck.id,
        frame: FakeFrame(),
      );

      await tester.tap(decisionWords);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await deliver(tester);

      expect(backend.decided, isEmpty);
    });

    testWidgets('when Done is clicked, '
        "then the field's Send is in ink, as it sends notes alone.", (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.screenCheck.id);

      await clickFoot(tester, 'Done');
      await settle(tester);

      final send = footButton('Send');
      expect(faceOf(tester, send), inkFace(paletteOf(tester, send)));
    });

    testWidgets('when it shows, '
        'then under the field it says it is not blocking.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.screenCheck.id);

      expect(inFoot(find.text('Not blocking')), findsOneWidget);
    });
  });

  testWidgets('Given P17, its agent going on with A, in the side panel, '
      'when it shows, '
      'then under the field it says Design pages goes on with A.', (
    tester,
  ) async {
    await showDecision(
      tester,
      DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(DecisionsPage.p17),
      ),
      DecisionsPage.p17.id,
    );

    expect(
      inFoot(find.text('Not blocking · Design pages goes on with A')),
      findsOneWidget,
    );
  });

  group('Given P8 waiting in the side panel,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend());

    testWidgets('when its agent settles it, '
        'then its field stays, asking for a note that reopens it (A383).', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      agentSettlesP8OnA(backend);
      await deliver(tester);
      await settle(tester);

      expect(inFoot(find.text('Write to reopen it')), findsOneWidget);
    });

    testWidgets(
      'when its agent settles it, '
      'then halfway through, the words under its field show partly as they fold away (A383).',
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        final words = inFoot(find.text('Design pages waits for it'));
        final open = foldShown(tester, words);

        agentSettlesP8OnA(backend);
        await deliver(tester);
        await tester.pump(midMotion);

        expect(foldShown(tester, words), inExclusiveRange(0, open));
      },
    );
  });

  testWidgets('Given reduced motion, P8 in the side panel, nothing picked, '
      'when A is clicked, '
      'then one frame folds the pin chip away and nothing moves.', (
    tester,
  ) async {
    setReducedMotion(tester);
    await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);

    await tester.tap(inPanel(find.text('Docked, with Pop out')));
    await tester.pump();

    expect(
      (pinChip.evaluate().length, tester.hasRunningAnimations),
      (0, false),
    );
  });

  testWidgets('Given the phone, P8 at v1 in a field, '
      'when words are written and Enter is pressed, '
      "then nothing goes, as the phone's Enter starts a new line.", (
    tester,
  ) async {
    final backend = DecisionsPage.backend();
    setPhoneDrawingSize(tester);
    await pumpFrame(
      tester,
      DecisionFoot(
        decision: DecisionsPage.p8,
        view: DecisionsPage.p8View,
        chat: DecisionsPage.designPages.name,
        shown: null,
      ),
      backend: backend,
    );

    await tester.enterText(
      find.byType(EditableText),
      'Which screen is primary?',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await deliver(tester);

    expect(backend.decided, isEmpty);
  });

  group('Given the phone, P8 open with its options, nothing picked,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend());

    Future<void> showOnPhone(WidgetTester tester) async {
      setPhoneDrawingSize(tester);
      await pumpFrame(
        tester,
        DecisionPane(id: DecisionsPage.p8.id),
        backend: backend,
      );
      await settle(tester);
    }

    // In the phone's frame, the phone's one foot (design page 108, A418).
    Finder inPhoneFoot(Finder finder) => find.descendant(
      of: inPanel(find.byType(PhoneDecisionFoot)),
      matching: finder,
    );

    /// The ground the box's ↑ stands on, as it rests.
    Color? arrowGround(WidgetTester tester) =>
        (tester
                    .widget<DecoratedBox>(
                      inPhoneFoot(
                        find.descendant(
                          of: find.byType(SendButton),
                          matching: find.byType(DecoratedBox),
                        ),
                      ),
                    )
                    .decoration
                as BoxDecoration)
            .color;

    /// Whether the box's ↑ is faded, as it is while it can't send.
    bool arrowFaded(WidgetTester tester) =>
        tester
            .widget<Opacity>(
              inPhoneFoot(
                find.descendant(
                  of: find.byType(SendButton),
                  matching: find.byType(Opacity),
                ),
              ).first,
            )
            .opacity <
        1;

    testWidgets('when words are written, '
        "then the box's ↑ is in ink, as it sends a note alone (L344, A418).", (
      tester,
    ) async {
      await showOnPhone(tester);

      await tester.enterText(
        inPhoneFoot(find.byType(EditableText)),
        'Which screen is primary?',
      );
      await tester.pump();

      expect(
        arrowGround(tester),
        paletteOf(tester, inPhoneFoot(find.byType(SendButton))).ink,
      );
    });

    testWidgets('when A is tapped, '
        'then Answer A is gold under the box, as it answers (A418).', (
      tester,
    ) async {
      await showOnPhone(tester);

      await tester.tap(inPanel(find.text('Docked, with Pop out')));
      await settle(tester);

      final answer = inPhoneFoot(find.widgetWithText(Button, 'Answer A'));
      expect(faceOf(tester, answer), goldFace(paletteOf(tester, answer)));
    });

    testWidgets(
      'when A is tapped, words are written and A is tapped again, '
      "then the box's ↑ is back in ink, for the note kept, and nothing answers (L344, A418).",
      (tester) async {
        await showOnPhone(tester);

        await tester.tap(inPanel(find.text('Docked, with Pop out')));
        await settle(tester);
        await tester.enterText(
          inPhoneFoot(find.byType(EditableText)),
          'Which screen is primary?',
        );
        await tester.pump();
        await tester.tap(inPanel(find.text('Docked, with Pop out')));
        await settle(tester);

        final arrow = inPhoneFoot(find.byType(SendButton));
        expect(
          (
            arrows: arrow.evaluate().length,
            ground: arrowGround(tester),
            faded: arrowFaded(tester),
            answers: inPhoneFoot(
              find.textContaining('Answer'),
            ).evaluate().length,
          ),
          (
            arrows: 1,
            ground: paletteOf(tester, arrow).ink,
            faded: false,
            answers: 0,
          ),
        );
      },
    );
  });
}
